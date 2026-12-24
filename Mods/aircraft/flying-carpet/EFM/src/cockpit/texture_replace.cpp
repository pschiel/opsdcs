/*
 * texture_replace.cpp - replaces a signature texture with window capture frames (TV
 * channels 8/9).
 *
 * MinHook hooks on ID3D11Device::CreateTexture2D / CreateShaderResourceView and
 * ID3D11DeviceContext::PSSetShaderResources find the 512x512 signature texture (corner
 * pixels 17,34,51 / 68,85,102 / 119,136,153 / 170,187,204) and bind a CPU-updated
 * replacement fed by window_capture.cpp instead.
 *
 * Parameters: CAPTURE_SOURCE (read, 1 Discord, 2 Browser), CAPTURE_LIVE (written).
 * Lua counterpart: Cockpit/Scripts/Displays/TV/device/TV.lua; signature texture source:
 * Cockpit/Resources/IndicationTextures/build_tv_draw_signature.py.
 */

#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <d3d11.h>
#include <MinHook.h>

#include <algorithm>
#include <atomic>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <vector>

namespace flying_carpet::texture_replace
{
namespace
{
using namespace dcs;

constexpr char LOG_CATEGORY[] = "FlyingCarpet.TextureReplace";
constexpr UINT DRAW_TEXTURE_WIDTH = 512;
constexpr UINT DRAW_TEXTURE_HEIGHT = 512;
constexpr std::size_t FRAME_BYTES = DRAW_TEXTURE_WIDTH * DRAW_TEXTURE_HEIGHT * 4;

using CreateTexture2DFn = HRESULT(STDMETHODCALLTYPE*)(
    ID3D11Device*, const D3D11_TEXTURE2D_DESC*, const D3D11_SUBRESOURCE_DATA*, ID3D11Texture2D**);
using CreateShaderResourceViewFn = HRESULT(STDMETHODCALLTYPE*)(
    ID3D11Device*, ID3D11Resource*, const D3D11_SHADER_RESOURCE_VIEW_DESC*, ID3D11ShaderResourceView**);
using PSSetShaderResourcesFn = void(STDMETHODCALLTYPE*)(
    ID3D11DeviceContext*, UINT, UINT, ID3D11ShaderResourceView* const*);

CreateTexture2DFn original_create_texture_2d{};
CreateShaderResourceViewFn original_create_shader_resource_view{};
PSSetShaderResourcesFn original_ps_set_shader_resources{};

std::atomic<bool> shutting_down{false};
std::atomic<ID3D11Texture2D*> draw_source_texture{};
std::atomic<ID3D11ShaderResourceView*> draw_source_srv{};
std::atomic<ID3D11Texture2D*> draw_replacement_texture{};
std::atomic<ID3D11ShaderResourceView*> draw_replacement_srv{};
std::atomic<std::uint64_t> live_tick{}; // last draw that showed a window frame
std::mutex resource_mutex;
std::vector<std::uint32_t> pixels;
constexpr std::uint32_t BLACK = 0xff000000u; // RGBA and BGRA alike
DXGI_FORMAT draw_format = DXGI_FORMAT_UNKNOWN;
void* texture_hook_target{};
void* view_hook_target{};
void* bind_hook_target{};
bool owns_minhook = false;
bool hooks_installed = false;
int displayed_source = 0;
std::vector<std::uint32_t> native_frame(FRAME_BYTES / 4);
std::uint32_t native_sequence = 0;

int selected_source()
{
    const double value = parameter_number(parameter_handle("CAPTURE_SOURCE"));
    return value >= 0.5 && value < 1.5 ? 1 : (value >= 1.5 && value < 2.5 ? 2 : 0);
}

// Copies a BGRA frame into pixels in the replacement texture's format.
void store_bgra(const std::uint8_t* frame)
{
    if (draw_format == DXGI_FORMAT_B8G8R8A8_UNORM || draw_format == DXGI_FORMAT_B8G8R8A8_UNORM_SRGB)
    {
        std::memcpy(pixels.data(), frame, FRAME_BYTES);
        return;
    }
    auto* target = reinterpret_cast<std::uint8_t*>(pixels.data());
    for (std::size_t offset = 0; offset < FRAME_BYTES; offset += 4)
    {
        target[offset] = frame[offset + 2];
        target[offset + 1] = frame[offset + 1];
        target[offset + 2] = frame[offset];
        target[offset + 3] = frame[offset + 3];
    }
}

bool supports_cpu_pixels(DXGI_FORMAT format)
{
    return format == DXGI_FORMAT_R8G8B8A8_UNORM ||
        format == DXGI_FORMAT_R8G8B8A8_UNORM_SRGB ||
        format == DXGI_FORMAT_B8G8R8A8_UNORM ||
        format == DXGI_FORMAT_B8G8R8A8_UNORM_SRGB;
}

bool pixel_matches(
    const D3D11_SUBRESOURCE_DATA& data,
    DXGI_FORMAT format,
    UINT x,
    UINT y,
    std::uint8_t red,
    std::uint8_t green,
    std::uint8_t blue)
{
    if (!data.pSysMem || data.SysMemPitch < DRAW_TEXTURE_WIDTH * 4) return false;
    const auto* pixel = static_cast<const std::uint8_t*>(data.pSysMem) +
        static_cast<std::size_t>(y) * data.SysMemPitch + static_cast<std::size_t>(x) * 4;
    if (format == DXGI_FORMAT_B8G8R8A8_UNORM || format == DXGI_FORMAT_B8G8R8A8_UNORM_SRGB) {
        return pixel[0] == blue && pixel[1] == green && pixel[2] == red && pixel[3] == 255;
    }
    return pixel[0] == red && pixel[1] == green && pixel[2] == blue && pixel[3] == 255;
}

bool matches_draw_texture(
    const D3D11_TEXTURE2D_DESC& description,
    const D3D11_SUBRESOURCE_DATA* initial_data)
{
    if (description.Width != DRAW_TEXTURE_WIDTH || description.Height != DRAW_TEXTURE_HEIGHT ||
        (description.BindFlags & D3D11_BIND_SHADER_RESOURCE) == 0 || !initial_data ||
        !supports_cpu_pixels(description.Format)) return false;

    const bool normal_orientation =
        pixel_matches(initial_data[0], description.Format, 0, 0, 17, 34, 51) &&
        pixel_matches(initial_data[0], description.Format, DRAW_TEXTURE_WIDTH - 1, 0, 68, 85, 102) &&
        pixel_matches(initial_data[0], description.Format, 0, DRAW_TEXTURE_HEIGHT - 1, 119, 136, 153) &&
        pixel_matches(initial_data[0], description.Format, DRAW_TEXTURE_WIDTH - 1,
            DRAW_TEXTURE_HEIGHT - 1, 170, 187, 204);
    const bool flipped_orientation =
        pixel_matches(initial_data[0], description.Format, 0, 0, 119, 136, 153) &&
        pixel_matches(initial_data[0], description.Format, DRAW_TEXTURE_WIDTH - 1, 0, 170, 187, 204) &&
        pixel_matches(initial_data[0], description.Format, 0, DRAW_TEXTURE_HEIGHT - 1, 17, 34, 51) &&
        pixel_matches(initial_data[0], description.Format, DRAW_TEXTURE_WIDTH - 1,
            DRAW_TEXTURE_HEIGHT - 1, 68, 85, 102);
    return normal_orientation || flipped_orientation;
}

HRESULT STDMETHODCALLTYPE hook_create_texture_2d(
    ID3D11Device* device,
    const D3D11_TEXTURE2D_DESC* description,
    const D3D11_SUBRESOURCE_DATA* initial_data,
    ID3D11Texture2D** texture)
{
    const HRESULT result = original_create_texture_2d(device, description, initial_data, texture);
    if (FAILED(result) || !description || !texture || !*texture || shutting_down.load()) return result;

    // The DLL stays loaded across mission restarts, and each new cockpit
    // creates the signature texture again: always follow the newest one.
    if (matches_draw_texture(*description, initial_data)) {
        std::lock_guard<std::mutex> lock(resource_mutex);
        (*texture)->AddRef();
        if (ID3D11Texture2D* old = draw_source_texture.exchange(*texture)) old->Release();
        if (ID3D11ShaderResourceView* old = draw_source_srv.exchange(nullptr)) old->Release();
        if (draw_format != description->Format) {
            // A replacement in another format cannot serve the new texture.
            if (ID3D11ShaderResourceView* view = draw_replacement_srv.exchange(nullptr)) view->Release();
            if (ID3D11Texture2D* replacement = draw_replacement_texture.exchange(nullptr)) replacement->Release();
        }
        draw_format = description->Format;
        displayed_source = 0;
        log(LOG_CATEGORY, "signature texture captured");
    }
    return result;
}

HRESULT STDMETHODCALLTYPE hook_create_shader_resource_view(
    ID3D11Device* device,
    ID3D11Resource* resource,
    const D3D11_SHADER_RESOURCE_VIEW_DESC* description,
    ID3D11ShaderResourceView** view)
{
    const HRESULT result = original_create_shader_resource_view(device, resource, description, view);
    if (FAILED(result) || !resource || !view || !*view || shutting_down.load() ||
        resource != draw_source_texture.load()) return result;

    // DCS draws with the first view of each signature texture; later views of
    // the same texture are not bound for the TV page.
    std::lock_guard<std::mutex> lock(resource_mutex);
    if (draw_source_srv.load()) return result;
    (*view)->AddRef();
    draw_source_srv.store(*view);

    if (draw_replacement_srv.load() || !supports_cpu_pixels(draw_format)) {
        return result;
    }

    pixels.assign(static_cast<std::size_t>(DRAW_TEXTURE_WIDTH) * DRAW_TEXTURE_HEIGHT, BLACK);

    D3D11_TEXTURE2D_DESC replacement_description{};
    replacement_description.Width = DRAW_TEXTURE_WIDTH;
    replacement_description.Height = DRAW_TEXTURE_HEIGHT;
    replacement_description.MipLevels = 1;
    replacement_description.ArraySize = 1;
    replacement_description.Format = draw_format;
    replacement_description.SampleDesc = {1, 0};
    replacement_description.Usage = D3D11_USAGE_DEFAULT;
    replacement_description.BindFlags = D3D11_BIND_SHADER_RESOURCE;

    D3D11_SUBRESOURCE_DATA replacement_data{};
    replacement_data.pSysMem = pixels.data();
    replacement_data.SysMemPitch = DRAW_TEXTURE_WIDTH * sizeof(std::uint32_t);

    ID3D11Texture2D* replacement_texture{};
    HRESULT replacement_result = original_create_texture_2d(
        device, &replacement_description, &replacement_data, &replacement_texture);
    if (FAILED(replacement_result)) {
        return result;
    }

    ID3D11ShaderResourceView* replacement_view{};
    replacement_result = original_create_shader_resource_view(device, replacement_texture, nullptr, &replacement_view);
    if (FAILED(replacement_result)) {
        replacement_texture->Release();
        return result;
    }

    draw_replacement_texture.store(replacement_texture);
    draw_replacement_srv.store(replacement_view);
    log(LOG_CATEGORY, "replacement texture ready");
    return result;
}

void STDMETHODCALLTYPE hook_ps_set_shader_resources(
    ID3D11DeviceContext* context,
    UINT start_slot,
    UINT view_count,
    ID3D11ShaderResourceView* const* views)
{
    ID3D11ShaderResourceView* source = draw_source_srv.load();
    ID3D11ShaderResourceView* replacement = draw_replacement_srv.load();
    if (shutting_down.load() || !source || !replacement || !views || view_count == 0) {
        original_ps_set_shader_resources(context, start_slot, view_count, views);
        return;
    }

    bool found = false;
    for (UINT index = 0; index < view_count; ++index) {
        if (views[index] == source) found = true;
    }
    if (!found) {
        original_ps_set_shader_resources(context, start_slot, view_count, views);
        return;
    }

    std::vector<ID3D11ShaderResourceView*> substituted(views, views + view_count);
    for (ID3D11ShaderResourceView*& view : substituted) {
        if (view == source) view = replacement;
    }

    std::lock_guard<std::mutex> lock(resource_mutex);
    const auto now = GetTickCount64();
    const int requested = selected_source();
    window_capture::request(requested);
    bool changed = false;
    // Copy the full frame again whenever the displayed window changes.
    if (displayed_source != requested) native_sequence = 0;
    const bool captured = requested != 0 &&
        window_capture::copy_frame(requested, native_frame.data(), native_sequence, changed);
    if (changed) store_bgra(reinterpret_cast<const std::uint8_t*>(native_frame.data()));
    const int display = captured ? requested : 0;
    if (captured) live_tick.store(now);
    if (!captured && displayed_source != 0) {
        // Black while no window frame exists; TV.lua covers it with static.
        std::fill(pixels.begin(), pixels.end(), BLACK);
        context->UpdateSubresource(draw_replacement_texture.load(), 0, nullptr, pixels.data(),
            DRAW_TEXTURE_WIDTH * sizeof(std::uint32_t), 0);
    } else if (captured && (changed || displayed_source != display)) {
        context->UpdateSubresource(draw_replacement_texture.load(), 0, nullptr, pixels.data(),
            DRAW_TEXTURE_WIDTH * sizeof(std::uint32_t), 0);
    }
    displayed_source = display;
    original_ps_set_shader_resources(context, start_slot, view_count, substituted.data());
}

void remove_hooks()
{
    if (bind_hook_target) { MH_DisableHook(bind_hook_target); MH_RemoveHook(bind_hook_target); bind_hook_target = nullptr; }
    if (view_hook_target) { MH_DisableHook(view_hook_target); MH_RemoveHook(view_hook_target); view_hook_target = nullptr; }
    if (texture_hook_target) { MH_DisableHook(texture_hook_target); MH_RemoveHook(texture_hook_target); texture_hook_target = nullptr; }
    hooks_installed = false;
    if (owns_minhook) { MH_Uninitialize(); owns_minhook = false; }
}

bool install_hooks()
{
    ID3D11Device* device{};
    ID3D11DeviceContext* context{};
    D3D_FEATURE_LEVEL feature_level{};
    const HRESULT result = D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr,
        D3D11_CREATE_DEVICE_BGRA_SUPPORT, nullptr, 0, D3D11_SDK_VERSION,
        &device, &feature_level, &context);
    if (FAILED(result)) {
        return false;
    }

    void** device_vtable = *reinterpret_cast<void***>(device);
    void** context_vtable = *reinterpret_cast<void***>(context);
    MH_STATUS hook_status = MH_Initialize();
    owns_minhook = hook_status == MH_OK;
    if (hook_status != MH_OK && hook_status != MH_ERROR_ALREADY_INITIALIZED) {
        context->Release();
        device->Release();
        return false;
    }

    texture_hook_target = device_vtable[5];
    view_hook_target = device_vtable[7];
    bind_hook_target = context_vtable[8];
    const MH_STATUS texture_status = MH_CreateHook(texture_hook_target, hook_create_texture_2d,
        reinterpret_cast<void**>(&original_create_texture_2d));
    const MH_STATUS srv_status = MH_CreateHook(view_hook_target, hook_create_shader_resource_view,
        reinterpret_cast<void**>(&original_create_shader_resource_view));
    const MH_STATUS ps_srv_status = MH_CreateHook(bind_hook_target, hook_ps_set_shader_resources,
        reinterpret_cast<void**>(&original_ps_set_shader_resources));
    if (texture_status != MH_OK || srv_status != MH_OK || ps_srv_status != MH_OK) {
        if (texture_status != MH_OK) texture_hook_target = nullptr;
        if (srv_status != MH_OK) view_hook_target = nullptr;
        if (ps_srv_status != MH_OK) bind_hook_target = nullptr;
        remove_hooks();
        context->Release();
        device->Release();
        return false;
    }
    const bool enabled = MH_EnableHook(texture_hook_target) == MH_OK &&
        MH_EnableHook(view_hook_target) == MH_OK && MH_EnableHook(bind_hook_target) == MH_OK;

    context->Release();
    device->Release();

    if (!enabled) { remove_hooks(); return false; }
    hooks_installed = true;
    return hooks_installed;
}

}

bool install()
{
    shutting_down.store(false);
    if (hooks_installed) return true;
    const bool ready = install_hooks();
    log(LOG_CATEGORY, ready ? "ready" : "disabled: hook installation failed");
    if (ready) window_capture::start();
    return ready;
}

// Simulation thread: CAPTURE_LIVE = 1 while channel 8/9 recently drew a
// window frame; TV.lua shows static otherwise.
void update(double)
{
    const std::uint64_t last = live_tick.load();
    set_parameter_number(parameter_handle("CAPTURE_LIVE"), last != 0 && GetTickCount64() - last < 300 ? 1.0 : 0.0);
}

// DCS exit (module_release). The hooks stay installed and only pass through: another DLL (Debug Mod's
// radar_texture.cpp) can hook the same D3D11 functions, and MinHook instances unhooked in another order than the
// reverse of hooking restore stale jumps into freed code; the render thread still calls D3D11 after the plugins
// are released. Pinning the DLL here, before DCS frees it, keeps the detours valid. The D3D11 objects stay alive
// too: a detour on the render thread can still hold them; the process exit frees them.
void remove()
{
    shutting_down.store(true);
    if (hooks_installed) {
        HMODULE self{};
        GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
            reinterpret_cast<LPCWSTR>(&hook_ps_set_shader_resources), &self);
    }
    window_capture::stop();
}
}

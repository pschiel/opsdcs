/*
 * cockpit/radar_texture.cpp - shows CPU pictures on cockpit indicators through a D3D11 texture swap.
 * Category "DebugMod.RadarTexture".
 *
 * The radar MFD pages (Cockpit/Scripts/Displays/MFD/Pages/ground_radar.lua, air_radar_*.lua) draw placeholder
 * textures from Cockpit/Textures/build_radar_signatures.py on a ceTexPoly. MinHook hooks on
 * ID3D11Device::CreateTexture2D / CreateShaderResourceView recognize them by their four corner pixels (the blue of
 * the bottom right one is 34 + slot), and the hook on ID3D11DeviceContext::PSSetShaderResources binds a texture of
 * our own in their place, updated from submit(slot, ...).
 * Uses no DCS internals: only the D3D11 interfaces (vtable layout fixed by the D3D11 ABI).
 * Same technique as Flying Carpet's texture_replace.cpp.
 */

#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <d3d11.h>
#include <MinHook.h>

#include <atomic>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <vector>

namespace debug_mod::radar_texture
{
namespace
{
using namespace dcs;

constexpr char LOG_CATEGORY[] = "DebugMod.RadarTexture";
constexpr UINT WIDTH = SIZE, HEIGHT = SIZE;
constexpr std::size_t PIXELS = static_cast<std::size_t>(SIZE) * SIZE;

// Corner pixels of the placeholders (RGB), as in build_radar_signatures.py; bottom right blue = 34 + slot.
struct Rgb { std::uint8_t r, g, b; };
constexpr Rgb TOP_LEFT{23, 46, 69}, TOP_RIGHT{92, 115, 138}, BOTTOM_LEFT{161, 184, 207};
constexpr std::uint8_t BOTTOM_RIGHT_R = 230, BOTTOM_RIGHT_G = 11, BOTTOM_RIGHT_B0 = 34;

using CreateTexture2DFn = HRESULT(STDMETHODCALLTYPE*)(ID3D11Device*, const D3D11_TEXTURE2D_DESC*, const D3D11_SUBRESOURCE_DATA*, ID3D11Texture2D**);
using CreateShaderResourceViewFn = HRESULT(STDMETHODCALLTYPE*)(ID3D11Device*, ID3D11Resource*, const D3D11_SHADER_RESOURCE_VIEW_DESC*, ID3D11ShaderResourceView**);
using PSSetShaderResourcesFn = void(STDMETHODCALLTYPE*)(ID3D11DeviceContext*, UINT, UINT, ID3D11ShaderResourceView* const*);

CreateTexture2DFn original_create_texture_2d{};
CreateShaderResourceViewFn original_create_shader_resource_view{};
PSSetShaderResourcesFn original_ps_set_shader_resources{};
void* texture_hook_target{};
void* view_hook_target{};
void* bind_hook_target{};
bool owns_minhook = false;
bool hooks_installed = false;
std::atomic<bool> shutting_down{false};

struct Slot
{
    std::atomic<ID3D11Texture2D*> source_texture{};
    std::atomic<ID3D11ShaderResourceView*> source_view{};
    std::atomic<ID3D11Texture2D*> replacement_texture{};
    std::atomic<ID3D11ShaderResourceView*> replacement_view{};
    std::atomic<std::uint64_t> last_bind_tick{};
    DXGI_FORMAT format = DXGI_FORMAT_UNKNOWN;
    bool flipped = false; // placeholder stored bottom row first
    std::vector<std::uint32_t> frame = std::vector<std::uint32_t>(PIXELS, 0xff000000u); // RGBA8, top row first
    std::uint64_t frame_sequence = 0;
    std::uint64_t uploaded_sequence = 0;
};

Slot slots[SLOTS];
std::mutex mutex; // guards the slots' frames, formats and texture creation
std::vector<std::uint32_t> upload(PIXELS);

bool is_bgra(DXGI_FORMAT f) { return f == DXGI_FORMAT_B8G8R8A8_UNORM || f == DXGI_FORMAT_B8G8R8A8_UNORM_SRGB; }
bool is_rgba(DXGI_FORMAT f) { return f == DXGI_FORMAT_R8G8B8A8_UNORM || f == DXGI_FORMAT_R8G8B8A8_UNORM_SRGB; }

const std::uint8_t* pixel(const D3D11_SUBRESOURCE_DATA& data, UINT x, UINT y)
{
    return static_cast<const std::uint8_t*>(data.pSysMem) + static_cast<std::size_t>(y) * data.SysMemPitch + x * 4u;
}

bool pixel_is(const D3D11_SUBRESOURCE_DATA& data, DXGI_FORMAT f, UINT x, UINT y, Rgb c)
{
    const auto* p = pixel(data, x, y);
    return is_bgra(f) ? p[0] == c.b && p[1] == c.g && p[2] == c.r : p[0] == c.r && p[1] == c.g && p[2] == c.b;
}

// Slot of the placeholder at (x, y) if its color is a bottom-right signature, else -1.
int slot_at(const D3D11_SUBRESOURCE_DATA& data, DXGI_FORMAT f, UINT x, UINT y)
{
    const auto* p = pixel(data, x, y);
    const std::uint8_t r = is_bgra(f) ? p[2] : p[0], g = p[1], b = is_bgra(f) ? p[0] : p[2];
    if (r != BOTTOM_RIGHT_R || g != BOTTOM_RIGHT_G || b < BOTTOM_RIGHT_B0 || b >= BOTTOM_RIGHT_B0 + SLOTS) return -1;
    return b - BOTTOM_RIGHT_B0;
}

// Slot of a placeholder texture, or -1; flipped = stored bottom row first.
int match_signature(const D3D11_TEXTURE2D_DESC& d, const D3D11_SUBRESOURCE_DATA* data, bool& flipped)
{
    if (d.Width != WIDTH || d.Height != HEIGHT || !(d.BindFlags & D3D11_BIND_SHADER_RESOURCE) || !data ||
        !data[0].pSysMem || data[0].SysMemPitch < WIDTH * 4 || !(is_rgba(d.Format) || is_bgra(d.Format))) return -1;
    const auto& s = data[0];
    const UINT r = WIDTH - 1, b = HEIGHT - 1;
    if (pixel_is(s, d.Format, 0, 0, TOP_LEFT) && pixel_is(s, d.Format, r, 0, TOP_RIGHT) && pixel_is(s, d.Format, 0, b, BOTTOM_LEFT)) {
        flipped = false;
        return slot_at(s, d.Format, r, b);
    }
    if (pixel_is(s, d.Format, 0, 0, BOTTOM_LEFT) && pixel_is(s, d.Format, 0, b, TOP_LEFT) && pixel_is(s, d.Format, r, b, TOP_RIGHT)) {
        flipped = true;
        return slot_at(s, d.Format, r, 0);
    }
    return -1;
}

void release_textures(Slot& slot)
{
    if (auto* v = slot.replacement_view.exchange(nullptr)) v->Release();
    if (auto* t = slot.replacement_texture.exchange(nullptr)) t->Release();
    if (auto* v = slot.source_view.exchange(nullptr)) v->Release();
    if (auto* t = slot.source_texture.exchange(nullptr)) t->Release();
}

HRESULT STDMETHODCALLTYPE hook_create_texture_2d(ID3D11Device* device, const D3D11_TEXTURE2D_DESC* description,
    const D3D11_SUBRESOURCE_DATA* initial_data, ID3D11Texture2D** texture)
{
    const HRESULT result = original_create_texture_2d(device, description, initial_data, texture);
    if (FAILED(result) || !description || !texture || !*texture || shutting_down.load()) return result;
    bool flipped = false;
    const int index = match_signature(*description, initial_data, flipped);
    if (index < 0) return result;
    // Every new cockpit loads the placeholder again: follow the newest one.
    std::lock_guard<std::mutex> lock(mutex);
    Slot& slot = slots[index];
    release_textures(slot);
    (*texture)->AddRef();
    slot.source_texture.store(*texture);
    slot.format = description->Format;
    slot.flipped = flipped;
    log(LOG_CATEGORY, "slot %d: placeholder texture found (%s, %s)", index, is_bgra(slot.format) ? "BGRA" : "RGBA",
        flipped ? "bottom row first" : "top row first");
    return result;
}

HRESULT STDMETHODCALLTYPE hook_create_shader_resource_view(ID3D11Device* device, ID3D11Resource* resource,
    const D3D11_SHADER_RESOURCE_VIEW_DESC* description, ID3D11ShaderResourceView** view)
{
    const HRESULT result = original_create_shader_resource_view(device, resource, description, view);
    if (FAILED(result) || !resource || !view || !*view || shutting_down.load()) return result;
    for (int index = 0; index < SLOTS; ++index) {
        Slot& slot = slots[index];
        if (resource != slot.source_texture.load()) continue;
        std::lock_guard<std::mutex> lock(mutex);
        if (slot.source_view.load()) return result; // DCS binds the first view of the texture
        (*view)->AddRef();
        slot.source_view.store(*view);

        D3D11_TEXTURE2D_DESC d{};
        d.Width = WIDTH;
        d.Height = HEIGHT;
        d.MipLevels = 1;
        d.ArraySize = 1;
        d.Format = slot.format;
        d.SampleDesc = {1, 0};
        d.Usage = D3D11_USAGE_DEFAULT;
        d.BindFlags = D3D11_BIND_SHADER_RESOURCE;
        std::vector<std::uint32_t> black(PIXELS, 0xff000000u);
        D3D11_SUBRESOURCE_DATA data{black.data(), WIDTH * 4, 0};
        ID3D11Texture2D* texture{};
        ID3D11ShaderResourceView* srv{};
        if (FAILED(original_create_texture_2d(device, &d, &data, &texture))) return result;
        if (FAILED(original_create_shader_resource_view(device, texture, nullptr, &srv))) {
            texture->Release();
            return result;
        }
        slot.replacement_texture.store(texture);
        slot.replacement_view.store(srv);
        slot.uploaded_sequence = 0;
        log(LOG_CATEGORY, "slot %d: replacement texture ready", index);
        return result;
    }
    return result;
}

// Uploads a newer frame of the slot; called with mutex held.
void upload_frame(ID3D11DeviceContext* context, Slot& slot)
{
    if (slot.frame_sequence == slot.uploaded_sequence || !slot.replacement_texture.load()) return;
    for (UINT y = 0; y < HEIGHT; ++y) {
        const std::uint32_t* src = slot.frame.data() + static_cast<std::size_t>(slot.flipped ? HEIGHT - 1 - y : y) * WIDTH;
        std::uint32_t* dst = upload.data() + static_cast<std::size_t>(y) * WIDTH;
        if (is_bgra(slot.format)) {
            for (UINT x = 0; x < WIDTH; ++x) {
                const std::uint32_t p = src[x]; // swap R and B
                dst[x] = (p & 0xff00ff00u) | ((p & 0xffu) << 16) | ((p >> 16) & 0xffu);
            }
        } else {
            std::memcpy(dst, src, WIDTH * 4);
        }
    }
    context->UpdateSubresource(slot.replacement_texture.load(), 0, nullptr, upload.data(), WIDTH * 4, 0);
    slot.uploaded_sequence = slot.frame_sequence;
}

// Render thread: swaps placeholders for their replacements and uploads newer frames first.
void STDMETHODCALLTYPE hook_ps_set_shader_resources(ID3D11DeviceContext* context, UINT start_slot, UINT count,
    ID3D11ShaderResourceView* const* views)
{
    if (shutting_down.load() || !views || count == 0 || count > 32) {
        original_ps_set_shader_resources(context, start_slot, count, views);
        return;
    }
    ID3D11ShaderResourceView* substituted[32];
    bool found = false;
    for (UINT i = 0; i < count; ++i) {
        substituted[i] = views[i];
        if (!views[i]) continue;
        for (int index = 0; index < SLOTS; ++index) {
            Slot& slot = slots[index];
            ID3D11ShaderResourceView* replacement = slot.replacement_view.load();
            if (views[i] != slot.source_view.load() || !replacement) continue;
            substituted[i] = replacement;
            found = true;
            slot.last_bind_tick.store(GetTickCount64());
            std::lock_guard<std::mutex> lock(mutex);
            upload_frame(context, slot);
        }
    }
    original_ps_set_shader_resources(context, start_slot, count, found ? substituted : views);
}

void remove_hooks()
{
    for (void** target : {&bind_hook_target, &view_hook_target, &texture_hook_target}) {
        if (*target) {
            MH_DisableHook(*target);
            MH_RemoveHook(*target);
            *target = nullptr;
        }
    }
    hooks_installed = false;
    if (owns_minhook) {
        MH_Uninitialize();
        owns_minhook = false;
    }
}

bool install_hooks()
{
    // A throwaway device gives the vtables of DCS's device and context (same D3D11 runtime).
    ID3D11Device* device{};
    ID3D11DeviceContext* context{};
    if (FAILED(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr, D3D11_CREATE_DEVICE_BGRA_SUPPORT, nullptr, 0,
            D3D11_SDK_VERSION, &device, nullptr, &context))) return false;
    void** device_vtable = *reinterpret_cast<void***>(device);
    void** context_vtable = *reinterpret_cast<void***>(context);
    const MH_STATUS init = MH_Initialize();
    owns_minhook = init == MH_OK;
    bool ok = init == MH_OK || init == MH_ERROR_ALREADY_INITIALIZED;
    if (ok) {
        texture_hook_target = device_vtable[5];  // ID3D11Device::CreateTexture2D
        view_hook_target = device_vtable[7];     // ID3D11Device::CreateShaderResourceView
        bind_hook_target = context_vtable[8];    // ID3D11DeviceContext::PSSetShaderResources
        ok = MH_CreateHook(texture_hook_target, hook_create_texture_2d, reinterpret_cast<void**>(&original_create_texture_2d)) == MH_OK &&
             MH_CreateHook(view_hook_target, hook_create_shader_resource_view, reinterpret_cast<void**>(&original_create_shader_resource_view)) == MH_OK &&
             MH_CreateHook(bind_hook_target, hook_ps_set_shader_resources, reinterpret_cast<void**>(&original_ps_set_shader_resources)) == MH_OK &&
             MH_EnableHook(texture_hook_target) == MH_OK && MH_EnableHook(view_hook_target) == MH_OK &&
             MH_EnableHook(bind_hook_target) == MH_OK;
    }
    context->Release();
    device->Release();
    if (!ok) {
        remove_hooks(); // targets without a hook only return MH_ERROR_NOT_CREATED
        return false;
    }
    hooks_installed = true;
    return true;
}
}

bool install()
{
    shutting_down.store(false);
    if (hooks_installed) return true;
    const bool ready = install_hooks();
    log(LOG_CATEGORY, ready ? "ready" : "disabled: hook installation failed");
    return ready;
}

// DCS exit (module_release). The hooks stay installed and only pass through: another DLL (Flying Carpet's
// texture_replace.cpp) can hook the same D3D11 functions, and MinHook instances unhooked in another order than the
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
}

void submit(int slot, const std::uint32_t* rgba)
{
    if (slot < 0 || slot >= SLOTS) return;
    std::lock_guard<std::mutex> lock(mutex);
    std::memcpy(slots[slot].frame.data(), rgba, PIXELS * 4);
    ++slots[slot].frame_sequence;
}

bool visible(int slot)
{
    if (slot < 0 || slot >= SLOTS) return false;
    const std::uint64_t last = slots[slot].last_bind_tick.load();
    return last != 0 && GetTickCount64() - last < 500;
}
}

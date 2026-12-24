/*
 * window_capture.cpp - native Windows Graphics Capture for TV channels 8 (Browser) and
 * 9 (Discord).
 *
 * A worker thread captures only the window the TV currently shows, on its own D3D11
 * device, and downscales each frame on the CPU into a 512x512 BGRA buffer.
 * texture_replace.cpp pulls that buffer; without a live capture TV.lua shows static.
 */

#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <d3d11.h>
#include <dwmapi.h>
#include <dxgi.h>
#include <Windows.Graphics.Capture.Interop.h>
#include <windows.graphics.directx.direct3d11.interop.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Graphics.Capture.h>
#include <winrt/Windows.Graphics.DirectX.Direct3D11.h>
#include <winrt/Windows.Security.Authorization.AppCapabilityAccess.h>

#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace flying_carpet::window_capture
{
namespace
{
namespace wgc = winrt::Windows::Graphics::Capture;
namespace wd3d = winrt::Windows::Graphics::DirectX::Direct3D11;

constexpr int SIZE = FRAME_SIZE;
constexpr std::uint64_t REQUEST_TIMEOUT_MS = 1000; // TV page no longer drawn
constexpr std::uint64_t RETRY_MS = 2000;
constexpr auto POLL_INTERVAL = std::chrono::milliseconds(33);

const wchar_t* process_for_source(int source)
{
    return source == 1 ? L"discord.exe" : (source == 2 ? L"firefox.exe" : nullptr);
}

std::atomic<int> requested_source{0};
std::atomic<std::uint64_t> requested_tick{0};
std::atomic<bool> stopping{false};
std::thread worker_thread;
std::mutex wake_mutex;
std::condition_variable wake;

std::mutex frame_mutex;
std::vector<std::uint32_t> latest_frame(static_cast<std::size_t>(SIZE) * SIZE);
int latest_source = 0;            // 0 while no native capture is live
std::uint32_t latest_sequence = 0; // global counter, never reset

constexpr char LOG_CATEGORY[] = "FlyingCarpet.WindowCapture";

struct FindContext
{
    const wchar_t* process;
    HWND best;
    long long best_area;
};

bool process_matches(DWORD pid, const wchar_t* name)
{
    HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!process) return false;
    wchar_t path[MAX_PATH];
    DWORD length = MAX_PATH;
    const bool ok = QueryFullProcessImageNameW(process, 0, path, &length) != 0;
    CloseHandle(process);
    if (!ok) return false;
    const wchar_t* base = std::wcsrchr(path, L'\\');
    return _wcsicmp(base ? base + 1 : path, name) == 0;
}

bool window_capturable(HWND hwnd)
{
    if (!IsWindow(hwnd) || !IsWindowVisible(hwnd) || IsIconic(hwnd)) return false;
    DWORD cloaked = 0;
    if (SUCCEEDED(DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED, &cloaked, sizeof(cloaked))) && cloaked)
        return false;
    return true;
}

BOOL CALLBACK visit_window(HWND hwnd, LPARAM parameter)
{
    auto& context = *reinterpret_cast<FindContext*>(parameter);
    if (!window_capturable(hwnd) || GetWindow(hwnd, GW_OWNER)) return TRUE;
    RECT rect{};
    if (!GetWindowRect(hwnd, &rect)) return TRUE;
    const long long width = rect.right - rect.left, height = rect.bottom - rect.top;
    if (width < 300 || height < 200 || width * height <= context.best_area) return TRUE;
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    if (!process_matches(pid, context.process)) return TRUE;
    context.best = hwnd;
    context.best_area = width * height;
    return TRUE;
}

HWND find_window(const wchar_t* process)
{
    FindContext context{process, nullptr, 0};
    EnumWindows(visit_window, reinterpret_cast<LPARAM>(&context));
    return context.best;
}

// Box-filter the content rectangle of a mapped BGRA staging texture to SIZE x SIZE.
void downscale(const std::uint8_t* source, UINT pitch, int width, int height, std::vector<std::uint32_t>& target)
{
    std::vector<int> x_start(SIZE + 1);
    for (int x = 0; x <= SIZE; ++x) x_start[x] = static_cast<int>(static_cast<long long>(x) * width / SIZE);
    for (int ty = 0; ty < SIZE; ++ty)
    {
        const int y0 = static_cast<int>(static_cast<long long>(ty) * height / SIZE);
        const int y1 = std::max(y0 + 1, static_cast<int>(static_cast<long long>(ty + 1) * height / SIZE));
        for (int tx = 0; tx < SIZE; ++tx)
        {
            const int x0 = x_start[tx];
            const int x1 = std::max(x0 + 1, x_start[tx + 1]);
            std::uint32_t b = 0, g = 0, r = 0;
            for (int y = y0; y < y1; ++y)
            {
                const std::uint8_t* pixel = source + static_cast<std::size_t>(y) * pitch + static_cast<std::size_t>(x0) * 4;
                for (int x = x0; x < x1; ++x, pixel += 4) { b += pixel[0]; g += pixel[1]; r += pixel[2]; }
            }
            const std::uint32_t count = static_cast<std::uint32_t>((y1 - y0) * (x1 - x0));
            target[static_cast<std::size_t>(ty) * SIZE + tx] =
                0xff000000u | ((r / count) << 16) | ((g / count) << 8) | (b / count);
        }
    }
}

class Capture
{
public:
    Capture(winrt::com_ptr<ID3D11Device> device, winrt::com_ptr<ID3D11DeviceContext> context, wd3d::IDirect3DDevice winrt_device)
        : device_(std::move(device)), context_(std::move(context)), winrt_device_(std::move(winrt_device)),
          scaled_(static_cast<std::size_t>(SIZE) * SIZE) {}

    ~Capture() { close(); }

    bool active() const { return session_ != nullptr; }
    int source() const { return source_; }

    bool healthy() const { return active() && !closed_.load() && window_capturable(hwnd_); }

    void open(int source, HWND hwnd)
    {
        auto interop = winrt::get_activation_factory<wgc::GraphicsCaptureItem, IGraphicsCaptureItemInterop>();
        wgc::GraphicsCaptureItem item{nullptr};
        winrt::check_hresult(interop->CreateForWindow(hwnd, winrt::guid_of<wgc::GraphicsCaptureItem>(), winrt::put_abi(item)));
        size_ = item.Size();
        pool_ = wgc::Direct3D11CaptureFramePool::CreateFreeThreaded(
            winrt_device_, winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized, 2, size_);
        session_ = pool_.CreateCaptureSession(item);
        try { session_.IsCursorCaptureEnabled(false); } catch (...) {}
        try { session_.IsBorderRequired(false); } catch (...) {}
        closed_.store(false);
        closed_revoker_ = item.Closed(winrt::auto_revoke, [this](auto&&, auto&&) { closed_.store(true); });
        item_ = item;
        hwnd_ = hwnd;
        source_ = source;
        session_.StartCapture();
    }

    void close()
    {
        closed_revoker_.revoke();
        if (session_) { try { session_.Close(); } catch (...) {} session_ = nullptr; }
        if (pool_) { try { pool_.Close(); } catch (...) {} pool_ = nullptr; }
        item_ = nullptr;
        staging_ = nullptr;
        hwnd_ = nullptr;
        source_ = 0;
        std::lock_guard<std::mutex> lock(frame_mutex);
        latest_source = 0;
    }

    // Takes the newest pending frame, if any, and publishes it.
    void poll()
    {
        wgc::Direct3D11CaptureFrame frame{nullptr};
        for (auto next = pool_.TryGetNextFrame(); next; next = pool_.TryGetNextFrame()) frame = next;
        if (!frame) return;

        const auto content = frame.ContentSize();
        if (content.Width != size_.Width || content.Height != size_.Height)
        {
            size_ = content;
            pool_.Recreate(winrt_device_, winrt::Windows::Graphics::DirectX::DirectXPixelFormat::B8G8R8A8UIntNormalized, 2, size_);
        }

        auto access = frame.Surface().as<::Windows::Graphics::DirectX::Direct3D11::IDirect3DDxgiInterfaceAccess>();
        winrt::com_ptr<ID3D11Texture2D> texture;
        winrt::check_hresult(access->GetInterface(IID_PPV_ARGS(texture.put())));
        D3D11_TEXTURE2D_DESC description{};
        texture->GetDesc(&description);
        const UINT width = std::min<UINT>(description.Width, static_cast<UINT>(std::max(content.Width, 1)));
        const UINT height = std::min<UINT>(description.Height, static_cast<UINT>(std::max(content.Height, 1)));

        if (!staging_ || staging_width_ != description.Width || staging_height_ != description.Height)
        {
            D3D11_TEXTURE2D_DESC staging = description;
            staging.Usage = D3D11_USAGE_STAGING;
            staging.BindFlags = 0;
            staging.CPUAccessFlags = D3D11_CPU_ACCESS_READ;
            staging.MiscFlags = 0;
            staging.MipLevels = 1;
            staging.ArraySize = 1;
            staging_ = nullptr;
            winrt::check_hresult(device_->CreateTexture2D(&staging, nullptr, staging_.put()));
            staging_width_ = description.Width;
            staging_height_ = description.Height;
        }
        D3D11_BOX box{0, 0, 0, width, height, 1};
        context_->CopySubresourceRegion(staging_.get(), 0, 0, 0, 0, texture.get(), 0, &box);
        frame.Close();

        D3D11_MAPPED_SUBRESOURCE mapped{};
        winrt::check_hresult(context_->Map(staging_.get(), 0, D3D11_MAP_READ, 0, &mapped));
        downscale(static_cast<const std::uint8_t*>(mapped.pData), mapped.RowPitch,
            static_cast<int>(width), static_cast<int>(height), scaled_);
        context_->Unmap(staging_.get(), 0);

        std::lock_guard<std::mutex> lock(frame_mutex);
        latest_frame.swap(scaled_);
        latest_source = source_;
        ++latest_sequence;
        if (latest_sequence == 0) latest_sequence = 1;
    }

private:
    winrt::com_ptr<ID3D11Device> device_;
    winrt::com_ptr<ID3D11DeviceContext> context_;
    wd3d::IDirect3DDevice winrt_device_;
    wgc::GraphicsCaptureItem item_{nullptr};
    wgc::Direct3D11CaptureFramePool pool_{nullptr};
    wgc::GraphicsCaptureSession session_{nullptr};
    wgc::GraphicsCaptureItem::Closed_revoker closed_revoker_;
    std::atomic<bool> closed_{false};
    winrt::Windows::Graphics::SizeInt32 size_{};
    winrt::com_ptr<ID3D11Texture2D> staging_;
    UINT staging_width_ = 0, staging_height_ = 0;
    HWND hwnd_{};
    int source_ = 0;
    std::vector<std::uint32_t> scaled_;
};

void run_worker()
{
    winrt::init_apartment(winrt::apartment_type::multi_threaded);
    try
    {
        if (!wgc::GraphicsCaptureSession::IsSupported())
        {
            dcs::log(LOG_CATEGORY, "disabled: Windows Graphics Capture unsupported");
            winrt::uninit_apartment();
            return;
        }
        try
        {
            // Unpackaged apps may disable the yellow capture border on Windows 11.
            wgc::GraphicsCaptureAccess::RequestAccessAsync(wgc::GraphicsCaptureAccessKind::Borderless).get();
        }
        catch (...) {}

        winrt::com_ptr<ID3D11Device> device;
        winrt::com_ptr<ID3D11DeviceContext> context;
        winrt::check_hresult(D3D11CreateDevice(nullptr, D3D_DRIVER_TYPE_HARDWARE, nullptr,
            D3D11_CREATE_DEVICE_BGRA_SUPPORT, nullptr, 0, D3D11_SDK_VERSION, device.put(), nullptr, context.put()));
        auto dxgi_device = device.as<IDXGIDevice>();
        winrt::com_ptr<::IInspectable> inspectable;
        winrt::check_hresult(CreateDirect3D11DeviceFromDXGIDevice(dxgi_device.get(), inspectable.put()));
        auto winrt_device = inspectable.as<wd3d::IDirect3DDevice>();

        Capture capture(device, context, winrt_device);
        std::uint64_t retry_tick = 0;
        int failed_source = 0;
        dcs::log(LOG_CATEGORY, "ready");

        while (!stopping.load())
        {
            // Read the request tick first: the render thread may store a tick
            // newer than a previously read "now", which would underflow.
            const std::uint64_t request_tick = requested_tick.load();
            const std::uint64_t now = GetTickCount64();
            const int want = now - request_tick <= REQUEST_TIMEOUT_MS ? requested_source.load() : 0;
            if (capture.active() && (capture.source() != want || !capture.healthy()))
            {
                capture.close();
                retry_tick = now + 250;
            }
            if (!capture.active() && want != 0 && now >= retry_tick)
            {
                retry_tick = now + RETRY_MS;
                if (HWND hwnd = find_window(process_for_source(want)))
                {
                    try
                    {
                        capture.open(want, hwnd);
                        failed_source = 0;
                        dcs::log(LOG_CATEGORY, "capturing %s", want == 1 ? "Discord" : "Browser");
                    }
                    catch (const winrt::hresult_error& error)
                    {
                        capture.close();
                        if (failed_source != want)
                            dcs::log(LOG_CATEGORY, "cannot capture %s (0x%08lx)", want == 1 ? "Discord" : "Browser",
                                static_cast<long>(error.code().value));
                        failed_source = want;
                    }
                }
            }
            if (capture.active())
            {
                try { capture.poll(); }
                catch (const winrt::hresult_error& error)
                {
                    dcs::log(LOG_CATEGORY, "frame failed (0x%08lx)", static_cast<long>(error.code().value));
                    capture.close();
                    retry_tick = now + RETRY_MS;
                }
            }
            std::unique_lock<std::mutex> lock(wake_mutex);
            wake.wait_for(lock, POLL_INTERVAL, [] { return stopping.load(); });
        }
        capture.close();
    }
    catch (const winrt::hresult_error& error)
    {
        dcs::log(LOG_CATEGORY, "disabled: native capture unavailable (0x%08lx)", static_cast<long>(error.code().value));
    }
    catch (...)
    {
        dcs::log(LOG_CATEGORY, "disabled: native capture unavailable");
    }
    {
        std::lock_guard<std::mutex> lock(frame_mutex);
        latest_source = 0;
    }
    winrt::uninit_apartment();
}
}

void start()
{
    if (worker_thread.joinable()) return;
    stopping.store(false);
    worker_thread = std::thread(run_worker);
}

void stop()
{
    stopping.store(true);
    wake.notify_all();
    if (worker_thread.joinable()) worker_thread.join();
}

void request(int source)
{
    requested_source.store(source);
    requested_tick.store(GetTickCount64());
}

bool copy_frame(int source, std::uint32_t* bgra, std::uint32_t& sequence, bool& changed)
{
    changed = false;
    std::lock_guard<std::mutex> lock(frame_mutex);
    if (source == 0 || latest_source != source) return false;
    if (latest_sequence != sequence)
    {
        std::memcpy(bgra, latest_frame.data(), latest_frame.size() * sizeof(std::uint32_t));
        sequence = latest_sequence;
        changed = true;
    }
    return true;
}
}

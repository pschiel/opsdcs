/*
 * cockpit/canvas.h - monochrome raster for the native radar pictures (radar_texture.cpp): brightness 0..255 per
 * pixel, lines and arcs in page pixels (x right, y down), green phosphor colors for radar_texture::submit.
 */

#pragma once

#include "cockpit/cockpit.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>

namespace debug_mod
{
// Green phosphor: brightness 0..255 -> RGBA8 (red in the low byte).
inline const std::uint32_t* phosphor_palette()
{
    static std::uint32_t palette[256] = {};
    if (palette[255] == 0) {
        for (int v = 0; v < 256; ++v) {
            const double t = v / 255.0;
            const auto r = static_cast<std::uint32_t>(std::clamp(255.0 * std::pow(t, 2.2) * 0.55, 0.0, 255.0));
            const auto g = static_cast<std::uint32_t>(std::clamp(255.0 * t, 0.0, 255.0));
            const auto b = static_cast<std::uint32_t>(std::clamp(255.0 * std::pow(t, 2.2) * 0.35, 0.0, 255.0));
            palette[v] = 0xff000000u | (b << 16) | (g << 8) | r;
        }
    }
    return palette;
}

class Canvas
{
public:
    static constexpr int N = radar_texture::SIZE;

    void clear() { std::fill(value_.begin(), value_.end(), std::uint8_t{0}); }

    // Brightest value wins, so symbols and returns do not erase each other.
    void plot(int x, int y, int v)
    {
        if (x < 0 || y < 0 || x >= N || y >= N) return;
        std::uint8_t& p = value_[static_cast<std::size_t>(y) * N + x];
        p = static_cast<std::uint8_t>(std::max<int>(p, std::clamp(v, 0, 255)));
    }

    // dash > 0: pixels on and off in runs of dash.
    void line(double x0, double y0, double x1, double y1, int v, int dash = 0)
    {
        const int steps = static_cast<int>(std::max(std::fabs(x1 - x0), std::fabs(y1 - y0))) + 1;
        for (int i = 0; i <= steps; ++i) {
            if (dash > 0 && (i / dash) % 2) continue;
            const double t = static_cast<double>(i) / steps;
            plot(static_cast<int>(std::lround(x0 + (x1 - x0) * t)), static_cast<int>(std::lround(y0 + (y1 - y0) * t)), v);
        }
    }

    // Arc around (cx, cy); angles in radians clockwise from up (screen north).
    void arc(double cx, double cy, double r, double from, double to, int v, int dash = 0)
    {
        const int steps = std::max(8, static_cast<int>(r * std::fabs(to - from)));
        for (int i = 0; i <= steps; ++i) {
            if (dash > 0 && (i / dash) % 2) continue;
            const double a = from + (to - from) * i / steps;
            plot(static_cast<int>(std::lround(cx + r * std::sin(a))), static_cast<int>(std::lround(cy - r * std::cos(a))), v);
        }
    }

    void rect(double x0, double y0, double x1, double y1, int v, int dash = 0)
    {
        line(x0, y0, x1, y0, v, dash);
        line(x1, y0, x1, y1, v, dash);
        line(x1, y1, x0, y1, v, dash);
        line(x0, y1, x0, y0, v, dash);
    }

    void fill(double cx, double cy, int half, int v)
    {
        const int x = static_cast<int>(std::lround(cx)), y = static_cast<int>(std::lround(cy));
        for (int dy = -half; dy <= half; ++dy)
            for (int dx = -half; dx <= half; ++dx) plot(x + dx, y + dy, v);
    }

    void diamond(double cx, double cy, double r, int v)
    {
        line(cx, cy - r, cx + r, cy, v);
        line(cx + r, cy, cx, cy + r, v);
        line(cx, cy + r, cx - r, cy, v);
        line(cx - r, cy, cx, cy - r, v);
    }

    void submit(int slot)
    {
        const std::uint32_t* palette = phosphor_palette();
        for (std::size_t i = 0; i < value_.size(); ++i) rgba_[i] = palette[value_[i]];
        radar_texture::submit(slot, rgba_.data());
    }

private:
    std::vector<std::uint8_t> value_ = std::vector<std::uint8_t>(static_cast<std::size_t>(N) * N);
    std::vector<std::uint32_t> rgba_ = std::vector<std::uint32_t>(static_cast<std::size_t>(N) * N);
};
}

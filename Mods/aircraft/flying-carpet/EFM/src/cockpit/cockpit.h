/*
 * cockpit/cockpit.h - entry points of the Flying Carpet native cockpit parts.
 *
 * aircraft.cpp registers the factories from module_initialize (before device_init.lua
 * runs), updates the per-frame parts from simulate and releases them on FM and module release.
 */

#pragma once

#include <cstdint>

// bake_indicator.cpp: FlyingCarpet::ccBakeIndicator renders its Lua page into its render
// target (here the TV page into mfd0).
namespace flying_carpet::bake_indicator
{
bool register_factory();
void unregister_factory();
}

// indicator_touch.cpp: mouse clicks on an indicator (called by bake_indicator.cpp).
namespace flying_carpet::indicator_touch
{
void attach(void* indicator);
void detach(void* indicator);
}

// camera.cpp: FlyingCarpet::avCamera / ccCamera, avTVSensor view in a render target
// (TV channels 3-5).
namespace flying_carpet::camera
{
bool register_factories();
void unregister_factories();
}

// moving_map.cpp: FlyingCarpet::avMap / ccMap, moving map in a render target
// (TV channel 2).
namespace flying_carpet::moving_map
{
bool register_factories();
void unregister_factories();
}

// texture_replace.cpp: replaces a signature texture with window capture frames
// (TV channels 8/9).
namespace flying_carpet::texture_replace
{
bool install();
void remove();
void update(double dt); // every FM frame
}

// link16.cpp: receive-only datalink terminals on the player aircraft; passes received
// messages to LINK16_MSG_* for Cockpit/Scripts/Radio/Link16.lua.
namespace flying_carpet::link16
{
void update(double dt); // every FM frame
void release();         // before the aircraft goes away
}

// window_capture.cpp: Windows Graphics Capture frames for texture_replace.cpp.
// Source 1 Discord, 2 Browser.
namespace flying_carpet::window_capture
{
constexpr int FRAME_SIZE = 512;

void start();
void stop();
// Called while the TV draws a capture channel; capture stops ~1 s after calls stop.
void request(int source);
// Copies the newest 512x512 BGRA frame when a capture of source is live.
// Returns false without a live frame; changed reports a new sequence.
bool copy_frame(int source, std::uint32_t* bgra, std::uint32_t& sequence, bool& changed);
}

/*
 * cockpit/cockpit.h - entry points of the native cockpit parts, called from aircraft.cpp.
 */

#pragma once

#include <cstdint>

namespace debug_mod
{
// cockpit/radio.cpp: radio power wiring, power switches, transmit selection, push-to-talk,
// ground-crew wire. Category "DebugMod.Radio".
namespace radio
{
void reset();                           // every start and release; touches no cockpit object
void update();                          // ed_fm_simulate
bool command(int command, float value); // 1591/1592 push-to-talk
}

// cockpit/radar_texture.cpp: D3D11 swap of the radar placeholder textures. Category "DebugMod.RadarTexture".
namespace radar_texture
{
inline constexpr int SIZE = 512; // pixels per side
inline constexpr int SLOTS = 4;  // placeholders: Cockpit/Textures/build_radar_signatures.py
inline constexpr int GROUND_MAP = 0, AIR_AZ_EL = 1, AIR_SA = 2, AIR_SIDE = 3;
bool install();                                   // ed_module_initialize
void remove();                                    // ed_module_release
void submit(int slot, const std::uint32_t* rgba); // SIZE x SIZE RGBA8 (red in the low byte), top row first; any thread
bool visible(int slot);                           // the slot's placeholder was drawn in the last 0.5 s
}

// cockpit/air_radar_pages.cpp: AZ/EL, SA and side view of the avSimpleRadar returns. Category "DebugMod.AirRadar".
namespace air_radar_pages
{
void reset();                           // every start
void update(double dt);                 // ed_fm_simulate
}

// cockpit/ground_radar.cpp: real-beam ground map radar. Category "DebugMod.GroundRadar".
namespace ground_radar
{
void reset();                                                     // every start
void set_state(double x, double y, double z, double heading_rad); // before update; world m, heading from north
bool command(int command, float value);                           // 3193 range next, 3194 MAP/GMT
void update(double dt);                                           // ed_fm_simulate
void release();                                                   // ed_fm_release, ed_module_release
}

// cockpit/sync_device.cpp: DebugMod::avSyncDevice factory. Category "DebugMod.Sync".
namespace sync_device
{
bool register_factory();   // ed_module_initialize
void unregister_factory(); // ed_module_release
}
}

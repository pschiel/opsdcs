/*
 * cockpit/cockpit.h - entry points of the KITT native cockpit parts.
 *
 * aircraft.cpp registers the factories from module_initialize (before device_init.lua runs) and removes them on
 * module release.
 */

#pragma once

// bake_indicator.cpp: KITT::ccBakeIndicator renders its Lua page into its render target (the TV pages into mfd0 and
// mfd1).
namespace kitt::bake_indicator
{
bool register_factory();
void unregister_factory();
}

// camera.cpp: KITT::avCamera1..3/ccCamera1..3, the TV cameras (render targets 5, 6 and 8)
namespace kitt::camera
{
bool register_factories();
void unregister_factories();
}

// moving_map.cpp: KITT::avMap/ccMap, the moving map (render target 7), centred on KITT plus an offset
namespace kitt::moving_map
{
bool register_factories();
void unregister_factories();
}

// music.cpp: the music player, plays files from the disk through Windows MCI (KITT_MUSIC_*; Systems/Music_Player.lua)
namespace kitt::music
{
void update();  // every simulation step: commands, heartbeat (pauses the music while the simulation stops), outputs
void reset();   // at each aircraft start: stops the music, the next request counts
void stop();
void release(); // stops the music and its worker thread (aircraft release, module release)
}

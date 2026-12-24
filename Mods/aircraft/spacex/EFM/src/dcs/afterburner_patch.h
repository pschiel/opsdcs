/*
 * dcs/afterburner_patch.h - per-nozzle afterburner flames: each engines_nozzles entry of this aircraft
 * gets its own flame level instead of the shared draw arguments 28/29.
 */

#pragma once

#include <cstddef>

namespace super_heavy::afterburner_patch
{
inline constexpr char LOG_CATEGORY[] = "SuperHeavy.AfterburnerPatch";
inline constexpr std::size_t MAX_NOZZLES = 64;

// true: redirect the flame-level read of DCS to this EFM (ed_fm_configure); false: restore (ed_fm_release).
void set(bool enable);

// Every frame from draw_args: the exterior argument buffer of this aircraft (identifies it) and the flame
// level 0..1 of each engines_nozzles entry, in descriptor order.
void update(const float* args, const float* levels, std::size_t count);
}

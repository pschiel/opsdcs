/*
 * dcs/speed_patch.h - TEMPORARY removal of the FMBase.dll 1000 m/s speed limit.
 */

#pragma once

namespace super_heavy::speed_patch
{
inline constexpr char LOG_CATEGORY[] = "SuperHeavy.SpeedPatch";

// true: NOP the speed branch (ed_fm_configure); false: restore it (ed_fm_release).
void set(bool enable);
}

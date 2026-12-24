/*
 * fm/tunable.h - KITT: tuning values as cockpit parameters KITT_EFM_<NAME>. Their values are in
 * Cockpit/Scripts/efm_settings.lua; Cockpit/Scripts/Systems/EFM_Settings.lua writes them while the mission loads. The EFM
 * only reads them, every step: change one live from the Export environment, e.g.
 * get_param_handle("KITT_EFM_ASSIST"):set(0), or in efm_settings.lua and restart the mission.
 */

#pragma once

#include "dcs/dcs.h"

#include <cmath>

namespace kitt
{
class Tunable
{
public:
    constexpr explicit Tunable(const char* name) : param_(name) {}
    double value() const
    {
        const double v = param_.get(0.0);
        return std::isfinite(v) ? v : 0.0;
    }

private:
    dcs::Param param_;
};

// KITT_EFM_SETTINGS: 1 once efm_settings.lua is written (Systems/EFM_Settings.lua)
inline bool settings_loaded()
{
    static const dcs::Param loaded{"KITT_EFM_SETTINGS"};
    return loaded.get(0.0) > 0.5;
}
}

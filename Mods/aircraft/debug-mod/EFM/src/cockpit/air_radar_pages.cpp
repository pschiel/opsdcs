/*
 * cockpit/air_radar_pages.cpp - AZ/EL, SA (top down) and side view of the avSimpleRadar returns, drawn natively.
 * Category "DebugMod.AirRadar".
 *
 * Reads what Sensors/Radar.lua's avSimpleRadar publishes (export_prefix "DEBUG_MOD_"): the returns
 * RADAR_CONTACT_nn_RANGE / AZIMUTH / ELEVATION / TIME, the scan zone, the cursor (TDC) and the tracked target (STT).
 * Draws each view into its own texture slot of radar_texture.cpp while its MFD page is visible (pages
 * Displays/MFD/Pages/air_radar_azel.lua, air_radar_sa.lua, air_radar_side.lua); the pages add only the labels.
 * Returns fade out over FADE seconds of their age (TIME). SA and side view range: DEBUG_MOD_AIR_RADAR_RANGE (km),
 * set by Radar.lua from the front panel range switch.
 */

#include "cockpit/canvas.h"
#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <cmath>
#include <cstdio>
#include <iterator>

namespace debug_mod::air_radar_pages
{
namespace
{
using namespace dcs;

constexpr char LOG_CATEGORY[] = "DebugMod.AirRadar";
constexpr double PI = 3.14159265358979323846;
constexpr double DEG = PI / 180.0;
constexpr int CONTACTS = 128;           // Radar.lua contact_count
constexpr double DEFAULT_RANGE = 60000.0; // m, until Radar.lua publishes DEBUG_MOD_AIR_RADAR_RANGE
constexpr double FADE = 4.0;            // s until a return is gone
constexpr double FRAME_INTERVAL = 0.05; // s between drawn frames
constexpr int N = Canvas::N;

// AZ/EL: azimuth +-60 deg across, elevation +-30 deg up.
constexpr double AZEL_AZ = 60.0 * DEG, AZEL_EL = 30.0 * DEG, AZEL_HALF = 240.0;
// SA: own aircraft near the bottom, heading up.
constexpr double SA_X = N * 0.5, SA_Y = N - 80.0, SA_PIXELS = 400.0; // display range in pixels
// Side: own aircraft left centre, horizontal range right, height difference up.
constexpr double SIDE_X = 48.0, SIDE_Y = N * 0.5, SIDE_PIXELS = N - SIDE_X - 12.0;

enum Field { RANGE, AZIMUTH, ELEVATION, TIME, FIELDS };
constexpr const char* FIELD_NAMES[FIELDS] = {"RANGE", "AZIMUTH", "ELEVATION", "TIME"};

enum Value
{
    MODE, ORIGIN_AZ, ORIGIN_EL, VOLUME_AZ, VOLUME_EL, TDC_RANGE, TDC_AZ, STT_RANGE, STT_AZ, STT_EL, VALUES
};
constexpr const char* VALUE_NAMES[VALUES] = {
    "DEBUG_MOD_RADAR_MODE", "DEBUG_MOD_SCAN_ZONE_ORIGIN_AZIMUTH", "DEBUG_MOD_SCAN_ZONE_ORIGIN_ELEVATION",
    "DEBUG_MOD_SCAN_ZONE_VOLUME_AZIMUTH", "DEBUG_MOD_SCAN_ZONE_VOLUME_ELEVATION", "DEBUG_MOD_RADAR_TDC_RANGE",
    "DEBUG_MOD_RADAR_TDC_AZIMUTH", "DEBUG_MOD_RADAR_STT_RANGE", "DEBUG_MOD_RADAR_STT_AZIMUTH", "DEBUG_MOD_RADAR_STT_ELEVATION"};

struct Return
{
    double range, azimuth, elevation, age;
};

// Parameter handles, looked up again after each dcs::reset_parameters().
void* contact_handles[CONTACTS][FIELDS] = {};
void* value_handles[VALUES] = {};
unsigned handle_generation = 0;

double values[VALUES] = {};
Return returns[CONTACTS];
int return_count = 0;

Canvas canvas;
double sim_time = 0.0;
double next_frame = 0.0;
double next_log = 10.0;

// Display range of the SA and side views (Radar.lua: DEBUG_MOD_AIR_RADAR_RANGE, km). Labels for the pages, in km:
// _SA_RING_1 / _SA_RING_2 (SA rings at 1/4 and 1/2), _SIDE_TICK_1 / _2 / _4 (side view ticks every 1/6).
const Param range_param("DEBUG_MOD_AIR_RADAR_RANGE");
double range_m = DEFAULT_RANGE;
const Param range_labels[] = {Param("DEBUG_MOD_AIR_RADAR_SIDE_TICK_1"), Param("DEBUG_MOD_AIR_RADAR_SA_RING_1"),
                              Param("DEBUG_MOD_AIR_RADAR_SIDE_TICK_2"), Param("DEBUG_MOD_AIR_RADAR_SA_RING_2"),
                              Param("DEBUG_MOD_AIR_RADAR_SIDE_TICK_4")};
constexpr double RANGE_LABEL_SIXTHS[] = {1.0, 1.5, 2.0, 3.0, 4.0};

double display_range() { return range_m; }
double sa_scale() { return SA_PIXELS / display_range(); }
double side_scale() { return SIDE_PIXELS / display_range(); }

// Reads the range from Radar.lua and publishes the labels derived from it.
void publish_range()
{
    const double km = range_param.get();
    range_m = km > 0.0 ? km * 1000.0 : DEFAULT_RANGE;
    for (std::size_t i = 0; i < std::size(range_labels); ++i) range_labels[i].set(display_range() / 6000.0 * RANGE_LABEL_SIXTHS[i]);
}

void read_radar()
{
    if (handle_generation != parameter_generation()) {
        char name[96];
        for (int i = 0; i < CONTACTS; ++i)
            for (int f = 0; f < FIELDS; ++f) {
                std::snprintf(name, sizeof(name), "DEBUG_MOD_RADAR_CONTACT_%02d_%s", i + 1, FIELD_NAMES[f]);
                contact_handles[i][f] = parameter_handle(name);
            }
        for (int v = 0; v < VALUES; ++v) value_handles[v] = parameter_handle(VALUE_NAMES[v]);
        if (value_handles[MODE]) handle_generation = parameter_generation();
    }
    for (int v = 0; v < VALUES; ++v) values[v] = parameter_number(value_handles[v]);
    return_count = 0;
    for (int i = 0; i < CONTACTS; ++i) {
        const double range = parameter_number(contact_handles[i][RANGE]);
        const double age = parameter_number(contact_handles[i][TIME], -1.0);
        if (range <= 0.0 || age < 0.0 || age > FADE) continue;
        returns[return_count++] = {range, parameter_number(contact_handles[i][AZIMUTH]),
                                   parameter_number(contact_handles[i][ELEVATION]), age};
    }
}

// Newest returns bright and larger, older ones fade.
void blip(double x, double y, double age)
{
    const int brightness = static_cast<int>(255.0 * (1.0 - 0.8 * age / FADE));
    canvas.fill(x, y, age < 0.5 ? 2 : 1, brightness);
}

bool tracking() { return std::lround(values[MODE]) == 3; }

// AZ/EL ---------------------------------------------------------------------------------------

double azel_x(double azimuth) { return N * 0.5 + azimuth / AZEL_AZ * AZEL_HALF; }
double azel_y(double elevation) { return N * 0.5 - elevation / AZEL_EL * AZEL_HALF; }

void draw_azel()
{
    canvas.clear();
    for (int deg = -60; deg <= 60; deg += 10) {
        const double x = azel_x(deg * DEG);
        canvas.line(x, azel_y(AZEL_EL), x, azel_y(-AZEL_EL), deg == 0 ? 70 : 35, 3);
    }
    for (int deg = -30; deg <= 30; deg += 10) {
        const double y = azel_y(deg * DEG);
        canvas.line(azel_x(-AZEL_AZ), y, azel_x(AZEL_AZ), y, deg == 0 ? 90 : 35, deg == 0 ? 6 : 3);
    }
    // Scan zone
    const double az0 = values[ORIGIN_AZ] - values[VOLUME_AZ] * 0.5, az1 = values[ORIGIN_AZ] + values[VOLUME_AZ] * 0.5;
    const double el0 = values[ORIGIN_EL] - values[VOLUME_EL] * 0.5, el1 = values[ORIGIN_EL] + values[VOLUME_EL] * 0.5;
    canvas.rect(azel_x(az0), azel_y(el1), azel_x(az1), azel_y(el0), 140);
    // Cursor: azimuth ticks at the top and bottom edge
    const double tdc = azel_x(values[TDC_AZ]);
    canvas.line(tdc, azel_y(AZEL_EL), tdc, azel_y(AZEL_EL) + 24, 220);
    canvas.line(tdc, azel_y(-AZEL_EL), tdc, azel_y(-AZEL_EL) - 24, 220);
    for (int i = 0; i < return_count; ++i) blip(azel_x(returns[i].azimuth), azel_y(returns[i].elevation), returns[i].age);
    if (tracking()) canvas.diamond(azel_x(values[STT_AZ]), azel_y(values[STT_EL]), 9, 255);
    canvas.submit(radar_texture::AIR_AZ_EL);
}

// SA ------------------------------------------------------------------------------------------

void sa_point(double range, double azimuth, double& x, double& y)
{
    x = SA_X + range * std::sin(azimuth) * sa_scale();
    y = SA_Y - range * std::cos(azimuth) * sa_scale();
}

void draw_sa()
{
    canvas.clear();
    for (int ring = 1; ring <= 4; ++ring)
        canvas.arc(SA_X, SA_Y, SA_PIXELS * ring / 4.0, -PI, PI, ring == 4 ? 110 : 55, ring == 4 ? 0 : 4);
    // Scan wedge
    for (double edge : {values[ORIGIN_AZ] - values[VOLUME_AZ] * 0.5, values[ORIGIN_AZ] + values[VOLUME_AZ] * 0.5}) {
        double x, y;
        sa_point(display_range(), edge, x, y);
        canvas.line(SA_X, SA_Y, x, y, 120);
    }
    // Own aircraft: arrow up
    canvas.line(SA_X, SA_Y - 12, SA_X - 7, SA_Y + 6, 255);
    canvas.line(SA_X, SA_Y - 12, SA_X + 7, SA_Y + 6, 255);
    canvas.line(SA_X - 7, SA_Y + 6, SA_X + 7, SA_Y + 6, 255);
    // Cursor: cross
    double x, y;
    sa_point(values[TDC_RANGE], values[TDC_AZ], x, y);
    canvas.line(x - 10, y, x - 4, y, 230);
    canvas.line(x + 4, y, x + 10, y, 230);
    canvas.line(x, y - 10, x, y - 4, 230);
    canvas.line(x, y + 4, x, y + 10, 230);
    for (int i = 0; i < return_count; ++i) {
        const Return& r = returns[i];
        sa_point(r.range * std::cos(r.elevation), r.azimuth, x, y);
        blip(x, y, r.age);
    }
    if (tracking()) {
        sa_point(values[STT_RANGE] * std::cos(values[STT_EL]), values[STT_AZ], x, y);
        canvas.diamond(x, y, 9, 255);
    }
    canvas.submit(radar_texture::AIR_SA);
}

// Side view -----------------------------------------------------------------------------------

void side_point(double range, double elevation, double& x, double& y)
{
    x = SIDE_X + range * std::cos(elevation) * side_scale();
    y = SIDE_Y - range * std::sin(elevation) * side_scale();
}

void draw_side()
{
    canvas.clear();
    // Horizon with a tick every sixth of the range, height lines at the same spacing
    canvas.line(SIDE_X, SIDE_Y, N, SIDE_Y, 80, 6);
    for (int tick = 1; tick <= 6; ++tick) {
        const double x = SIDE_X + SIDE_PIXELS * tick / 6.0;
        canvas.line(x, SIDE_Y - 6, x, SIDE_Y + 6, 110);
    }
    for (int tick = -3; tick <= 3; ++tick) {
        if (tick == 0) continue;
        const double y = SIDE_Y - SIDE_PIXELS * tick / 6.0;
        canvas.line(SIDE_X, y, N, y, 30, 3);
    }
    // Elevation scan cone and the maximum range
    double x, y;
    for (double edge : {values[ORIGIN_EL] - values[VOLUME_EL] * 0.5, values[ORIGIN_EL] + values[VOLUME_EL] * 0.5}) {
        side_point(display_range(), edge, x, y);
        canvas.line(SIDE_X + 8, SIDE_Y, x, y, 130);
    }
    {
        const double el0 = values[ORIGIN_EL] - values[VOLUME_EL] * 0.5, el1 = values[ORIGIN_EL] + values[VOLUME_EL] * 0.5;
        const int steps = 32;
        for (int i = 0; i < steps; ++i) {
            double xa, ya, xb, yb;
            side_point(display_range(), el0 + (el1 - el0) * i / steps, xa, ya);
            side_point(display_range(), el0 + (el1 - el0) * (i + 1) / steps, xb, yb);
            canvas.line(xa, ya, xb, yb, 90);
        }
    }
    // Own aircraft in profile, nose right
    canvas.line(SIDE_X - 30, SIDE_Y, SIDE_X + 4, SIDE_Y, 255);         // fuselage
    canvas.line(SIDE_X - 30, SIDE_Y, SIDE_X - 34, SIDE_Y - 12, 255);   // fin
    canvas.line(SIDE_X - 34, SIDE_Y - 12, SIDE_X - 24, SIDE_Y, 255);
    canvas.line(SIDE_X - 14, SIDE_Y + 1, SIDE_X - 6, SIDE_Y + 1, 255); // wing
    for (int i = 0; i < return_count; ++i) {
        const Return& r = returns[i];
        side_point(r.range, r.elevation, x, y);
        blip(x, y, r.age);
    }
    if (tracking()) {
        side_point(values[STT_RANGE], values[STT_EL], x, y);
        canvas.diamond(x, y, 9, 255);
    }
    canvas.submit(radar_texture::AIR_SIDE);
}
}

void reset()
{
    sim_time = 0.0;
    next_frame = 0.0;
    next_log = 10.0;
    return_count = 0;
    range_m = DEFAULT_RANGE;
}

void update(double dt)
{
    sim_time += dt;
    publish_range();
    if (sim_time < next_frame) return;
    const bool azel = radar_texture::visible(radar_texture::AIR_AZ_EL);
    const bool sa = radar_texture::visible(radar_texture::AIR_SA);
    const bool side = radar_texture::visible(radar_texture::AIR_SIDE);
    if (!azel && !sa && !side) return;
    next_frame = sim_time + FRAME_INTERVAL;
    read_radar();
    if (azel) draw_azel();
    if (sa) draw_sa();
    if (side) draw_side();
    if (sim_time >= next_log) {
        next_log = sim_time + 10.0;
        log(LOG_CATEGORY, "mode %.0f, %d returns, scan origin %.1f/%.1f deg volume %.1f/%.1f deg, pages %d%d%d", values[MODE],
            return_count, values[ORIGIN_AZ] / DEG, values[ORIGIN_EL] / DEG, values[VOLUME_AZ] / DEG, values[VOLUME_EL] / DEG,
            azel, sa, side);
    }
}
}

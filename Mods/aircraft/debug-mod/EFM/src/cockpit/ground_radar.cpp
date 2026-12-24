/*
 * cockpit/ground_radar.cpp - real-beam ground map radar, drawn natively into an MFD texture.
 * Category "DebugMod.GroundRadar".
 *
 * Model: PPI sector scan +-60 deg at 60 deg/s, ranges 10/20/40/80 km (device_commands.EFM.GROUND_RADAR.RANGE_NEXT).
 * MAP: every azimuth line samples the terrain in range bins: shadowed where the depression angle does not exceed the
 * steepest one closer in, otherwise brightness from the incidence angle, surface type and speckle that changes from
 * sweep to sweep, limited below the target brightness. Ground units, ships and statics from a volume search paint
 * saturated spots when in line of sight and stay from sweep to sweep. GMT (device_commands.EFM.GROUND_RADAR.MODE):
 * no terrain, only targets with a radial speed above GMT_MIN_RADIAL (velocity from consecutive searches). Mode for
 * the page: DEBUG_MOD_GROUND_RADAR_MODE (0 MAP, 1 GMT). The picture goes to
 * cockpit/radar_texture.cpp; the MFD page (Displays/MFD/Pages/ground_radar.lua) shows it and adds text from the
 * parameters DEBUG_MOD_GROUND_RADAR_RANGE and DEBUG_MOD_GROUND_RADAR_CONTACTS. Runs only while the page is visible.
 *
 * DCS access through exported functions and data only; no hard-coded vtable slots, offsets into code or patches:
 *   edObjects.dll    viObjectManager::instance, viObjectManager::GetBoxList (volume search with a
 *                    callback and a viObject type mask)
 *   WorldGeneral.dll MovingObject::getName / Type / Coalition / State / GetLastPosition
 *   Inter.dll        edterrain::ITerrain::GetDefaultTerrain
 *   edterrain4.dll   ITerrainImpl4::getPointOnSurface / intersection, called on the default terrain after
 *                    checking that its vtable holds these exports
 * viObject -> MovingObject goes through RTTI (dynamic_cast compares type names across modules).
 * Layout assumption: wPosition3<float> (GetLastPosition) is 4x4 floats with the position in the last row.
 *
 * Do not use edGetHeight / edIntersection (edterrain4 C exports): they crash DCS.
 */

#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

// Names only: RTTI matches classes by their decorated names (.?AVviObject@@, .?AVMovingObject@@).
class viObject
{
public:
    virtual void rtti_anchor_viObject();
};
class MovingObject
{
public:
    virtual void rtti_anchor_MovingObject();
};

namespace debug_mod::ground_radar
{
namespace
{
using namespace dcs;

constexpr char LOG_CATEGORY[] = "DebugMod.GroundRadar";
constexpr double PI = 3.14159265358979323846;
constexpr double DEG = PI / 180.0;

// Radar
constexpr double SCAN_LIMIT = 60.0 * DEG;    // +- azimuth
constexpr double SCAN_RATE = 60.0 * DEG;     // rad/s
constexpr double LINE_STEP = 0.5 * DEG;      // azimuth resolution
constexpr int LINES = 241;                   // -60..+60 in 0.5 deg
constexpr int BINS = 200;                    // range bins per line
constexpr double RANGES_KM[] = {10.0, 20.0, 40.0, 80.0};
constexpr int DEFAULT_RANGE = 2;
constexpr double MAX_AIRBORNE_HEIGHT = 30.0; // m above the terrain: higher objects are not ground returns
constexpr int RANGE_NEXT_COMMAND = 3193;     // device_commands.EFM.GROUND_RADAR.RANGE_NEXT
constexpr int MODE_COMMAND = 3194;           // device_commands.EFM.GROUND_RADAR.MODE: MAP <> GMT
constexpr double CLUTTER_MAX = 170.0;        // terrain brightness limit (0..255); targets paint at 255
constexpr double GMT_MIN_RADIAL = 2.5;       // m/s: GMT shows targets moving faster than this along the beam
constexpr double VISIBLE_HOLD = 2.0;         // s the radar keeps running after the page was last drawn

// Display: PPI sector, apex at the bottom centre, filling the display; the square edge clips its sides.
constexpr int SIZE = radar_texture::SIZE;
constexpr double APEX_X = SIZE * 0.5, APEX_Y = SIZE - 4.0, RADIUS = SIZE - 10.0;
constexpr double FRAME_INTERVAL = 1.0 / 25.0; // s between composed frames

// Surface type bits of edterrain::PointOnSurface::types.
constexpr std::uint64_t ST_WATER = 0x00f0, ST_ROAD = 0x0100, ST_VEGETATION = 0x0400;

// viObject type bit of units, ships and statics (search mask).
constexpr unsigned VI_WORLD_HEAVY = 0x20;

constexpr int TERRAIN_VTABLE_SLOTS = 96; // searched for the exported terrain methods

struct Vec3d { double x, y, z; };
struct Vec3f { float x, y, z; };
// wPosition3<float>: rows x (forward), y (up), z (right), p (position), each padded to 4 floats.
struct Vec4f { float x, y, z, w; };
struct Position3f { Vec4f x, y, z, p; };

// edterrain::PointOnSurface returned by value; the buffer is larger than the struct.
struct PointOnSurface
{
    const void* terrain;
    Vec3d point;
    Vec3d normal;
    std::uint64_t types; // ~0 = no surface (intersection: no hit)
    double extra[2];
    double height;       // terrain height
    std::uint8_t reserve[0x200];
};

// Terrain lookup cache, reused along one azimuth line.
struct SurfaceCache
{
    std::int32_t index[3] = {-1, -1, -1};
    std::uint8_t reserve[0x40] = {};
};

using SearchHandler = bool (*)(viObject*, void* search, void* data);
using GetBoxListFn = int (*)(void* manager, const Vec3f* min, const Vec3f* max, SearchHandler handler, void* data, unsigned mask);
using TypeFn = const std::uint8_t* (*)(const MovingObject*);
using LastPositionFn = const Position3f* (*)(const MovingObject*);
using DefaultTerrainFn = void* (*)();
using PointOnSurfaceFn = PointOnSurface* (*)(const void* terrain, PointOnSurface* out, const Vec3d* query, SurfaceCache* cache);
using SurfaceIntersectionFn = PointOnSurface* (*)(const void* terrain, PointOnSurface* out, const Vec3d* from, const Vec3d* to);

struct Api
{
    void** object_manager = nullptr; // &viObjectManager::instance
    GetBoxListFn get_box_list = nullptr;
    TypeFn type = nullptr;
    LastPositionFn last_position = nullptr;
    DefaultTerrainFn default_terrain = nullptr;
    PointOnSurfaceFn point_on_surface = nullptr;
    SurfaceIntersectionFn intersection = nullptr;
};

struct Target
{
    Vec3d position;
    int size;             // half size in bins
    bool painted = false; // seen in this sweep
    const void* object = nullptr; // identity across consecutive searches only
    Vec3d velocity{};     // m/s, from the position change since the previous search
    bool velocity_known = false;
};

Api api;
bool resolved = false;
bool available = false;
void* terrain = nullptr; // checked default terrain, per mission

// Aircraft
Vec3d own{};
double heading = 0.0; // rad, clockwise from north (world x north, z east)

// Radar state
int range_index = DEFAULT_RANGE;
double antenna = -SCAN_LIMIT; // rad, positive right
int scan_direction = 1;
int next_line = 0;            // next azimuth line to process in the scan direction
std::vector<std::uint8_t> polar(LINES * BINS);
std::vector<Target> targets;
std::vector<Target> previous_targets;
double search_time = 0.0;
bool gmt = false;   // ground moving target mode: terrain blanked, only movers
unsigned sweep = 0; // speckle changes from sweep to sweep (scintillation); targets stay
int targets_in_view = 0;
double sim_time = 0.0;
double last_visible = -1e9;
double next_frame = 0.0;

// Display
std::vector<std::int32_t> pixel_cell;  // per pixel: line * BINS + bin, -1 outside the sector
std::vector<std::uint8_t> overlay;     // per pixel: symbology brightness
std::vector<std::uint32_t> picture;    // RGBA8 for radar_texture::submit
std::uint32_t palette[256];

// Statistics, logged every 10 s
double stats_time = 0.0;
long long stats_ticks = 0;
int stats_lines = 0;
int stats_samples = 0;

const Param range_param("DEBUG_MOD_GROUND_RADAR_RANGE");
const Param contacts_param("DEBUG_MOD_GROUND_RADAR_CONTACTS");
const Param mode_param("DEBUG_MOD_GROUND_RADAR_MODE"); // 0 MAP, 1 GMT

bool resolve_api()
{
    if (resolved) return available;
    HMODULE objects = module(L"edObjects.dll"), world = module(L"WorldGeneral.dll"), inter = module(L"Inter.dll"),
            terrain_dll = module(L"edterrain4.dll");
    if (!objects || !world || !inter || !terrain_dll) return false; // retried until loaded
    resolved = true;
    bool ok = true;
    ok &= resolve(api.object_manager, objects, "?instance@viObjectManager@@2PEAV1@EA", LOG_CATEGORY);
    ok &= resolve(api.get_box_list, objects,
        "?GetBoxList@viObjectManager@@QEAAHAEBVVec3f@osg@@0P6A_NPEAVviObject@@PEAVviSearch@@PEAX@Z3I@Z", LOG_CATEGORY);
    ok &= resolve(api.type, world, "?Type@MovingObject@@QEBAAEBVwsType@@XZ", LOG_CATEGORY);
    ok &= resolve(api.last_position, world, "?GetLastPosition@MovingObject@@QEBAAEBV?$wPosition3@M@@XZ", LOG_CATEGORY);
    ok &= resolve(api.default_terrain, inter, "?GetDefaultTerrain@ITerrain@edterrain@@SAPEAV12@XZ", LOG_CATEGORY);
    ok &= resolve(api.point_on_surface, terrain_dll,
        "?getPointOnSurface@ITerrainImpl4@@UEBA?AUPointOnSurface@edterrain@@AEBVVec3d@osg@@PEAUInternalCache@23@@Z", LOG_CATEGORY);
    ok &= resolve(api.intersection, terrain_dll,
        "?intersection@ITerrainImpl4@@UEBA?AUPointOnSurface@edterrain@@AEBVVec3d@osg@@0@Z", LOG_CATEGORY);
    available = ok;
    log(LOG_CATEGORY, ok ? "ready" : "disabled: exports missing");
    return ok;
}

// vtable slot of fn in object's primary vtable, or -1.
int vtable_slot(const void* object, const void* fn)
{
    const void* const* table = *static_cast<const void* const* const*>(object);
    for (int slot = 0; slot < TERRAIN_VTABLE_SLOTS; ++slot)
        if (table[slot] == fn) return slot;
    return -1;
}

// Default terrain, once its vtable is confirmed to hold the exported ITerrainImpl4 methods.
void* checked_terrain()
{
    void* current = api.default_terrain();
    if (current == terrain) return terrain;
    terrain = nullptr;
    if (!current) return nullptr;
    const int point_slot = vtable_slot(current, reinterpret_cast<const void*>(api.point_on_surface));
    const int intersection_slot = vtable_slot(current, reinterpret_cast<const void*>(api.intersection));
    if (point_slot < 0 || intersection_slot < 0) {
        log(LOG_CATEGORY, "disabled: default terrain is not ITerrainImpl4");
        available = false;
        return nullptr;
    }
    log(LOG_CATEGORY, "terrain ready");
    terrain = current;
    return terrain;
}

bool line_of_sight(const Vec3d& from, const Vec3d& to)
{
    PointOnSurface hit{};
    api.intersection(terrain, &hit, &from, &to);
    return hit.types == ~std::uint64_t{0};
}

// SEH-guarded RTTI cast: nullptr if the object has no RTTI or is not a MovingObject.
MovingObject* as_moving_object(viObject* object)
{
    __try {
        return dynamic_cast<MovingObject*>(object);
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return nullptr;
    }
}

double range() { return RANGES_KM[range_index] * 1000.0; }

// Search callback: ground units, ships and statics (MovingObject, close to the terrain), not the aircraft itself.
bool on_object(viObject* object, void*, void*)
{
    MovingObject* moving = as_moving_object(object);
    if (!moving) return false;
    const Vec4f& p = api.last_position(moving)->p;
    const Vec3d position{p.x, p.y, p.z};
    const double dx = position.x - own.x, dz = position.z - own.z;
    if (dx * dx + dz * dz < 25.0) return false; // the aircraft itself
    PointOnSurface surface{};
    SurfaceCache cache;
    api.point_on_surface(terrain, &surface, &position, &cache);
    if (position.y - surface.height > MAX_AIRBORNE_HEIGHT) return false;
    const std::uint8_t level1 = api.type(moving)[0]; // wsType: 2 ground, 3 ship
    Target target{position, level1 == 3 ? 3 : 1};
    target.object = moving;
    targets.push_back(target);
    return false; // keep nothing in viSearch's own store
}

void search_targets()
{
    previous_targets.swap(targets);
    targets.clear();
    void* manager = *api.object_manager;
    if (!manager) return;
    const float r = static_cast<float>(range());
    const Vec3f min{static_cast<float>(own.x) - r, -500.0f, static_cast<float>(own.z) - r};
    const Vec3f max{static_cast<float>(own.x) + r, 9000.0f, static_cast<float>(own.z) + r};
    api.get_box_list(manager, &min, &max, on_object, nullptr, VI_WORLD_HEAVY);
    // Velocity from the position change since the previous search (one sweep, about 2 s).
    const double interval = sim_time - search_time;
    search_time = sim_time;
    if (interval <= 0.1) return;
    for (Target& target : targets) {
        for (const Target& old : previous_targets) {
            if (old.object != target.object) continue;
            target.velocity = {(target.position.x - old.position.x) / interval, (target.position.y - old.position.y) / interval,
                               (target.position.z - old.position.z) / interval};
            target.velocity_known = true;
            break;
        }
    }
}

double line_azimuth(int line) { return -SCAN_LIMIT + line * LINE_STEP; }

std::uint32_t hash(std::uint32_t x)
{
    x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16;
    return x;
}

// One azimuth line: terrain returns with shadows, then targets in line of sight.
void process_line(int line)
{
    std::uint8_t* out = polar.data() + static_cast<std::size_t>(line) * BINS;
    const double azimuth = heading + line_azimuth(line);
    const double north = std::cos(azimuth), east = std::sin(azimuth);
    const double bin_size = range() / BINS;
    const double speckle_seed = std::floor(own.x / 50.0) * 7919.0 + std::floor(own.z / 50.0) + sweep * 104729.0;
    SurfaceCache cache;
    if (gmt) std::fill(out, out + BINS, std::uint8_t{0}); // Doppler filter: no terrain returns
    double steepest = -PI; // elevation angle of the terrain seen so far (negative = below the aircraft)
    for (int bin = 0; bin < BINS && !gmt; ++bin) {
        const double ground_range = (bin + 0.5) * bin_size;
        const Vec3d query{own.x + north * ground_range, own.y, own.z + east * ground_range};
        PointOnSurface surface{};
        api.point_on_surface(terrain, &surface, &query, &cache);
        ++stats_samples;
        const double dy = surface.height - own.y;
        const double elevation = std::atan2(dy, ground_range);
        if (elevation <= steepest) {
            out[bin] = 0; // radar shadow
            continue;
        }
        steepest = elevation;
        // Incidence: terrain normal against the direction back to the aircraft.
        const double slant = std::sqrt(ground_range * ground_range + dy * dy);
        const double to_x = -north * ground_range / slant, to_y = -dy / slant, to_z = -east * ground_range / slant;
        const double incidence = std::max(0.0, surface.normal.x * to_x + surface.normal.y * to_y + surface.normal.z * to_z);
        // Relief: incidence against that of flat terrain at this range (range-normalized, like STC and AGC).
        const double flat = std::max(50.0, own.y - surface.height) / slant;
        const double relief = std::pow(incidence / std::max(flat, 0.02), 0.8);
        double reflectivity = 1.0;
        if (surface.types & ST_WATER) reflectivity = 0.05;
        else if (surface.types & ST_ROAD) reflectivity = 1.3;
        else if (surface.types & ST_VEGETATION) reflectivity = 1.2;
        // Speckle: exponential intensity distribution (mean 1).
        const std::uint32_t noise = hash(static_cast<std::uint32_t>(line * 7349 + bin * 131 + static_cast<std::int64_t>(speckle_seed)));
        const double speckle = -std::log(((noise & 0xffff) + 1) / 65537.0);
        const double value = 255.0 * 0.2 * reflectivity * relief * (0.4 + 0.6 * speckle);
        // Soft limit below the target brightness.
        out[bin] = static_cast<std::uint8_t>(CLUTTER_MAX * (1.0 - std::exp(-value / CLUTTER_MAX)));
    }

    // Targets within one line step of this line's azimuth: painted on about two lines.
    const double half = LINE_STEP;
    for (Target& target : targets) {
        const double dx = target.position.x - own.x, dz = target.position.z - own.z;
        const double ground_range = std::sqrt(dx * dx + dz * dz);
        double relative = std::atan2(dz, dx) - heading;
        relative = std::remainder(relative, 2.0 * PI);
        if (ground_range >= range() || std::fabs(relative - line_azimuth(line)) > half) continue;
        if (gmt) { // radial speed along the beam; world velocity, so the aircraft's own motion is compensated
            if (!target.velocity_known || ground_range < 1.0) continue;
            const double radial = (target.velocity.x * dx + target.velocity.z * dz) / ground_range;
            if (std::fabs(radial) < GMT_MIN_RADIAL) continue;
        }
        if (!line_of_sight(own, Vec3d{target.position.x, target.position.y + 2.0, target.position.z})) continue;
        const int center = static_cast<int>(ground_range / bin_size);
        for (int bin = std::max(0, center - target.size); bin <= std::min(BINS - 1, center + target.size); ++bin) {
            out[bin] = 255;
        }
        if (!target.painted) ++targets_in_view;
        target.painted = true;
    }
    ++stats_lines;
}

// Moves the antenna by dt and processes the lines it passes; a new search at each end of the scan.
void scan(double dt)
{
    antenna += scan_direction * SCAN_RATE * dt;
    const int last = static_cast<int>(std::floor((std::clamp(antenna, -SCAN_LIMIT, SCAN_LIMIT) + SCAN_LIMIT) / LINE_STEP + 0.5));
    while (scan_direction > 0 ? next_line <= last && next_line < LINES : next_line >= last && next_line >= 0) {
        process_line(next_line);
        next_line += scan_direction;
    }
    if (std::fabs(antenna) >= SCAN_LIMIT) {
        antenna = std::clamp(antenna, -SCAN_LIMIT, SCAN_LIMIT);
        scan_direction = -scan_direction;
        next_line = scan_direction > 0 ? 0 : LINES - 1;
        ++sweep;
        contacts_param.set(static_cast<double>(targets_in_view));
        targets_in_view = 0;
        search_targets();
    }
}

void build_display()
{
    pixel_cell.assign(static_cast<std::size_t>(SIZE) * SIZE, -1);
    overlay.assign(static_cast<std::size_t>(SIZE) * SIZE, 0);
    picture.assign(static_cast<std::size_t>(SIZE) * SIZE, 0xff000000u);
    for (int y = 0; y < SIZE; ++y) {
        for (int x = 0; x < SIZE; ++x) {
            const double dx = x + 0.5 - APEX_X, dy = APEX_Y - (y + 0.5);
            const double r = std::sqrt(dx * dx + dy * dy) / RADIUS;
            const double azimuth = std::atan2(dx, dy);
            if (r >= 1.0 || std::fabs(azimuth) > SCAN_LIMIT + LINE_STEP * 0.5) continue;
            const int line = std::clamp(static_cast<int>(std::floor((azimuth + SCAN_LIMIT) / LINE_STEP + 0.5)), 0, LINES - 1);
            const int bin = std::min(BINS - 1, static_cast<int>(r * BINS));
            pixel_cell[static_cast<std::size_t>(y) * SIZE + x] = line * BINS + bin;
            // Range arcs at 1/4, 1/2, 3/4 and the sector edge; azimuth lines every 30 deg.
            const double rp = r * RADIUS;
            std::uint8_t mark = 0;
            for (double arc : {0.25, 0.5, 0.75}) if (std::fabs(rp - arc * RADIUS) < 0.8) mark = 110;
            if (rp > RADIUS - 1.6) mark = 160;
            for (double line_azimuth_deg : {-60.0, -30.0, 0.0, 30.0, 60.0})
                if (std::fabs(rp * std::sin(azimuth - line_azimuth_deg * DEG)) < 0.7) mark = std::max<std::uint8_t>(mark, line_azimuth_deg == 0.0 ? 70 : 110);
            overlay[static_cast<std::size_t>(y) * SIZE + x] = mark;
        }
    }
    // Green phosphor, slight bloom at the top.
    for (int v = 0; v < 256; ++v) {
        const double t = v / 255.0;
        const auto r = static_cast<std::uint32_t>(std::clamp(255.0 * std::pow(t, 2.2) * 0.55, 0.0, 255.0));
        const auto g = static_cast<std::uint32_t>(std::clamp(255.0 * t, 0.0, 255.0));
        const auto b = static_cast<std::uint32_t>(std::clamp(255.0 * std::pow(t, 2.2) * 0.35, 0.0, 255.0));
        palette[v] = 0xff000000u | (b << 16) | (g << 8) | r;
    }
}

void compose()
{
    const double antenna_line = (antenna + SCAN_LIMIT) / LINE_STEP;
    for (std::size_t i = 0; i < picture.size(); ++i) {
        const std::int32_t cell = pixel_cell[i];
        if (cell < 0) {
            picture[i] = 0xff000000u;
            continue;
        }
        int value = overlay[i] ? std::max<int>(overlay[i], polar[static_cast<std::size_t>(cell)] / 2 + 60) : polar[static_cast<std::size_t>(cell)];
        // Antenna marker: a short bright tick on the sector edge, and a faint line along the beam.
        const int line = cell / BINS, bin = cell % BINS;
        if (std::fabs(line - antenna_line) < 0.6) value = std::max(value, bin > BINS - 8 ? 255 : 45);
        picture[i] = palette[value];
    }
    radar_texture::submit(radar_texture::GROUND_MAP, picture.data());
}

void clear_picture()
{
    std::fill(polar.begin(), polar.end(), std::uint8_t{0});
}

void log_stats()
{
    if (sim_time - stats_time < 10.0) return;
    const double span = sim_time - stats_time;
    LARGE_INTEGER frequency;
    QueryPerformanceFrequency(&frequency);
    log(LOG_CATEGORY, "%.0f lines/s, %.0f terrain samples/s, %.1f ms CPU per s, %zu targets in range, heading %.1f",
        stats_lines / span, stats_samples / span, 1000.0 * stats_ticks / frequency.QuadPart / span, targets.size(), heading / DEG);
    char speeds[512] = "";
    for (const Target& target : targets) {
        if (!target.velocity_known) continue;
        const double dx = target.position.x - own.x, dz = target.position.z - own.z;
        const double ground_range = std::max(1.0, std::sqrt(dx * dx + dz * dz));
        std::snprintf(speeds + std::strlen(speeds), sizeof(speeds) - std::strlen(speeds), " %.1f/%.1f",
            std::sqrt(target.velocity.x * target.velocity.x + target.velocity.z * target.velocity.z),
            (target.velocity.x * dx + target.velocity.z * dz) / ground_range);
    }
    log(LOG_CATEGORY, "%s, target speed/radial m/s:%s", gmt ? "GMT" : "MAP", speeds);
    stats_time = sim_time;
    stats_ticks = 0;
    stats_lines = stats_samples = 0;
}
}

void reset()
{
    sim_time = 0.0;
    last_visible = -1e9;
    next_frame = 0.0;
    stats_time = 0.0;
    stats_ticks = 0;
    stats_lines = stats_samples = 0;
    terrain = nullptr;
    range_index = DEFAULT_RANGE;
    antenna = -SCAN_LIMIT;
    scan_direction = 1;
    next_line = 0;
    gmt = false;
    sweep = 0;
    search_time = 0.0;
    targets.clear();
    previous_targets.clear();
    clear_picture();
}

void set_state(double x, double y, double z, double heading_rad)
{
    own = {x, y, z};
    heading = heading_rad;
}

bool command(int command, float)
{
    if (command == RANGE_NEXT_COMMAND) {
        range_index = (range_index + 1) % static_cast<int>(std::size(RANGES_KM));
        targets.clear(); // the next search covers the new range; velocities need two searches
        previous_targets.clear();
        log(LOG_CATEGORY, "range %.0f km", RANGES_KM[range_index]);
    } else if (command == MODE_COMMAND) {
        gmt = !gmt;
        log(LOG_CATEGORY, "mode %s", gmt ? "GMT" : "MAP");
    } else {
        return false;
    }
    clear_picture();
    return true;
}

void update(double dt)
{
    sim_time += dt;
    range_param.set(RANGES_KM[range_index]);
    mode_param.set(gmt ? 1.0 : 0.0);
    if (radar_texture::visible(radar_texture::GROUND_MAP)) last_visible = sim_time;
    if (sim_time - last_visible > VISIBLE_HOLD || dt <= 0.0) return;
    if (!resolve_api() || !checked_terrain()) return;
    if (pixel_cell.empty()) build_display();

    LARGE_INTEGER start, end;
    QueryPerformanceCounter(&start);
    scan(dt);
    if (sim_time >= next_frame) {
        next_frame = sim_time + FRAME_INTERVAL;
        compose();
    }
    QueryPerformanceCounter(&end);
    stats_ticks += end.QuadPart - start.QuadPart;
    log_stats();
}

void release()
{
    terrain = nullptr;
    targets.clear();
}
}

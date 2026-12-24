// Classes: KITT::avMap, KITT::ccMap
/*
 * moving_map.cpp - KITT's moving map (from the Flying Carpet's moving_map.cpp).
 *
 * The device (avMap) owns an avMovingMap camera and the map indicator (ccMap) owns the ccMovingMap page that supplies
 * its native terrain scene; render target 7 (mfd6), shown by the TV page Displays/TV/Pages/map.lua.
 * The map is centred on KITT plus an offset in the world (panning).
 *
 * Parameters: KITT_MAP_ACTIVE, KITT_MAP_VOLUME_METERS (zoom), KITT_MAP_ROTATION_RAD, KITT_MAP_OFFSET_X and _Z (m north
 * and east of KITT: the centre of the map), KITT_MAP_CHART_LEVEL, KITT_MAP_SCREEN_CONDITION, KITT_MAP_CHART_TYPE.
 * Lua: Cockpit/Scripts/Displays/Moving_Map/ (device script, control.lua for zoom and panning).
 */

#include "cockpit/cockpit.h"
#include "dcs/cockpit_classes.h"

#include <cmath>
#include <cstddef>
#include <cstdlib>
#include <cstring>
#include <mutex>

namespace kitt::moving_map
{
namespace
{
using namespace dcs;
using namespace dcs::cockpit;

constexpr char LOG_CATEGORY[] = "KITT.MovingMap";

constexpr std::size_t AV_MOVING_MAP_SIZE = 0x330;
constexpr std::size_t CC_MOVING_MAP_SIZE = 0xD8;
constexpr std::size_t AV_MOVING_MAP_VTABLE_SLOTS = 7;
constexpr std::size_t INDICATOR_HALF_WIDTH_OFFSET = 0x464;
constexpr std::size_t INDICATOR_HALF_HEIGHT_OFFSET = 0x468;
constexpr std::size_t INDICATOR_VIEW_DISTANCE_OFFSET = 0x5FC;
constexpr std::size_t CAMERA_POSITION_OFFSET = 0x260;
constexpr std::size_t INDICATOR_DRAW_SLOT = 5;
constexpr std::size_t INDICATOR_UPDATE_SLOT = 11;
constexpr std::size_t INDICATOR_GET_SCREEN_PARAMS_SLOT = 24;
// Sentinel bytes: any mismatch disables the map. Recheck after DCS updates.
constexpr std::size_t CAMERA_ASSIGN_CALL_OFFSET = 0x18;
constexpr unsigned char MAP_ASSIGN_CODE[] = {
    0x48, 0x89, 0x5C, 0x24, 0x08, 0x57, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x8B, 0xDA, 0x48, 0x8B, 0xF9,
    0x48, 0x83, 0xC2, 0x08, 0x48, 0x83, 0xC1, 0x08, 0xE8};
constexpr unsigned char MAP_ASSIGN_AFTER_CALL[] = {0x48, 0x8B, 0x83, 0x18, 0x03, 0x00, 0x00};
constexpr unsigned char CAMERA_ASSIGN_CODE[] = {
    0x8B, 0x02, 0x4C, 0x8D, 0x82, 0xC0, 0x01, 0x00, 0x00, 0x89, 0x01, 0x4C, 0x8D, 0x89, 0xC0, 0x01, 0x00, 0x00};
constexpr double FALLBACK_VOLUME_METERS = 10000.0;
constexpr int FALLBACK_SCREEN_CONDITION = 5;
constexpr char DEVICE_CLASS[] = "KITT::avMap";
constexpr char INDICATOR_CLASS[] = "KITT::ccMap";
constexpr char DEVICE_NAME[] = "class KITT::avMap";
constexpr char INDICATOR_NAME[] = "class KITT::ccMap";
constexpr char ACTIVE_PARAM[] = "KITT_MAP_ACTIVE";
constexpr char VOLUME_PARAM[] = "KITT_MAP_VOLUME_METERS";
constexpr char ROTATION_PARAM[] = "KITT_MAP_ROTATION_RAD";
constexpr char CHART_LEVEL_PARAM[] = "KITT_MAP_CHART_LEVEL";
constexpr char SCREEN_CONDITION_PARAM[] = "KITT_MAP_SCREEN_CONDITION";
constexpr char CHART_TYPE_PARAM[] = "KITT_MAP_CHART_TYPE";
constexpr char OFFSET_X_PARAM[] = "KITT_MAP_OFFSET_X";
constexpr char OFFSET_Z_PARAM[] = "KITT_MAP_OFFSET_Z";

struct Vec3f
{
    float x;
    float y;
    float z;
};

struct DynamicParamBuffer
{
    void* data;
    std::int32_t size;
    std::int32_t capacity;
};

struct DeviceExtension
{
    alignas(16) std::uint8_t moving_map[AV_MOVING_MAP_SIZE];
    void* active_handle;
    void* volume_handle;
    void* rotation_handle;
    void* chart_level_handle;
    void* screen_condition_handle;
    void* chart_type_handle;
    void* offset_x_handle;
    void* offset_z_handle;
    double volume_meters;
    double offset_x; // m north of KITT: the centre of the map
    double offset_z; // m east
    double rotation_radians;
    unsigned chart_level;
    bool moving_map_constructed;
};

struct IndicatorExtension
{
    alignas(16) std::uint8_t moving_map_page[CC_MOVING_MAP_SIZE];
    void* page;
    bool page_constructed;
    bool page_initialized;
};

using IndicatorLevelFn = void (*)(void*, std::uint8_t);
using IndicatorGetCameraFn = const void* (*)(void*);
using MovingMapGetCameraFn = const void* (*)(void*, bool, float, float, float, float);
using CameraAssignFn = void* (*)(void*, const void*);
using PageInitializeFn = void (*)(void*, const void*, bool);
using PageUpdateFn = void (*)(void*);
using PageSetParentFn = void (*)(void*, void*);
using PageSetSizeFn = void (*)(void*, float, float);
using PageSetViewDistanceFn = void (*)(void*, float);
using SetCurrentLevelFn = void (*)(void*, unsigned);
using SetMapAvailabilityFn = void (*)(void*, bool);
using CheckAvailabilityFn = bool (*)(const void*, unsigned);
using GetSelfCoordinatesFn = void (*)(double&, double&, double&);

// nullptr when a sentinel does not match.
CameraAssignFn find_camera_assign(HMODULE cockpit_base, const unsigned char* map_assign)
{
    const unsigned char* call_end = map_assign + CAMERA_ASSIGN_CALL_OFFSET + 5;
    if (std::memcmp(map_assign, MAP_ASSIGN_CODE, sizeof(MAP_ASSIGN_CODE)) != 0 ||
        std::memcmp(call_end, MAP_ASSIGN_AFTER_CALL, sizeof(MAP_ASSIGN_AFTER_CALL)) != 0)
        return nullptr;
    std::int32_t displacement = 0;
    std::memcpy(&displacement, call_end - sizeof(displacement), sizeof(displacement));

    const auto* base = reinterpret_cast<const unsigned char*>(cockpit_base);
    const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
    const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
    const std::ptrdiff_t rva = call_end - base + displacement;
    if (rva <= 0 || rva + sizeof(CAMERA_ASSIGN_CODE) > nt->OptionalHeader.SizeOfImage) return nullptr;
    const unsigned char* target = base + rva;
    if (std::memcmp(target, CAMERA_ASSIGN_CODE, sizeof(CAMERA_ASSIGN_CODE)) != 0) return nullptr;
    return reinterpret_cast<CameraAssignFn>(const_cast<unsigned char*>(target));
}

struct MovingMapApi
{
    IndicatorLevelFn draw_indicator{};
    IndicatorLevelFn update_indicator{};
    IndicatorGetCameraFn get_indicator_camera{};
    BaseConstructorFn construct_moving_map{};
    BaseDestructorFn destroy_moving_map{};
    MovingMapGetCameraFn get_moving_map_camera{};
    CameraAssignFn assign_camera{};
    BaseConstructorFn construct_moving_map_page{};
    BaseDestructorFn destroy_moving_map_page{};
    PageInitializeFn initialize_page{};
    PageUpdateFn update_page{};
    PageSetParentFn set_page_parent{};
    PageSetSizeFn set_page_size{};
    PageSetViewDistanceFn set_page_view_distance{};
    SetCurrentLevelFn set_current_level{};
    SetMapAvailabilityFn set_map_availability{};
    CheckAvailabilityFn check_availability{};
    GetSelfCoordinatesFn get_self_coordinates{};

    // nullptr when ready, else the reason.
    const char* resolve()
    {
        HMODULE cockpit_base = module(L"CockpitBase.dll");
        if (!cockpit_base) return "CockpitBase.dll not loaded";

        bool ok = true;
        ok &= dcs::resolve(draw_indicator, cockpit_base, "?draw@ccIndicator@cockpit@@UEAAXE@Z", LOG_CATEGORY);
        ok &= dcs::resolve(update_indicator, cockpit_base, "?update@ccIndicator@cockpit@@UEAAXE@Z", LOG_CATEGORY);
        ok &= dcs::resolve(get_indicator_camera, cockpit_base, "?get_camera@ccIndicator@cockpit@@UEAAAEBVCamera@Graphics@@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(construct_moving_map, cockpit_base, "??0avMovingMap@cockpit@@QEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(destroy_moving_map, cockpit_base, "??1avMovingMap@cockpit@@UEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(get_moving_map_camera, cockpit_base, "?get_camera@avMovingMap@cockpit@@QEAAAEBVCamera@Graphics@@_NMMMM@Z", LOG_CATEGORY);
        ok &= dcs::resolve(construct_moving_map_page, cockpit_base, "??0ccMovingMap@cockpit@@QEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(destroy_moving_map_page, cockpit_base, "??1ccMovingMap@cockpit@@UEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(initialize_page, cockpit_base, "?initialize@ccIndicatorPage@cockpit@@UEAAXAEBV?$basic_string@D@ed@@_N@Z", LOG_CATEGORY);
        ok &= dcs::resolve(update_page, cockpit_base, "?update@ccIndicatorPage@cockpit@@UEAAXXZ", LOG_CATEGORY);
        ok &= dcs::resolve(set_page_parent, cockpit_base, "?setParent@ccIndicatorPage@cockpit@@UEAAXPEAVccDrawable@2@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(set_page_size, cockpit_base, "?setSize@ccIndicatorPage@cockpit@@UEAAXMM@Z", LOG_CATEGORY);
        ok &= dcs::resolve(set_page_view_distance, cockpit_base, "?setViewDistance@ccIndicatorPage@cockpit@@UEAAXM@Z", LOG_CATEGORY);
        ok &= dcs::resolve(set_current_level, cockpit_base, "?set_current_level@ccMovingMap@cockpit@@QEAAXI@Z", LOG_CATEGORY);
        ok &= dcs::resolve(set_map_availability, cockpit_base, "?set_map_availability@ccMovingMap@cockpit@@QEAAX_N@Z", LOG_CATEGORY);
        ok &= dcs::resolve(check_availability, cockpit_base, "?check_availability@ccMovingMap@cockpit@@QEBA_NI@Z", LOG_CATEGORY);
        ok &= dcs::resolve(get_self_coordinates, cockpit_base, "ed_cockpit_get_self_coordinates", LOG_CATEGORY);
        if (!ok) return "export missing";

        const unsigned char* map_assign = nullptr;
        if (!dcs::resolve(map_assign, cockpit_base, "??4avMovingMap@cockpit@@QEAAAEAV01@AEBV01@@Z", LOG_CATEGORY))
            return "export missing";
        assign_camera = find_camera_assign(cockpit_base, map_assign);
        if (!assign_camera) return "CockpitBase.dll code mismatch";
        return nullptr;
    }
};

NativeApi api{};
MovingMapApi map_api{};
bool api_ready = false;
bool factories_registered = false;
void* active_map_device = nullptr;
Identifier device_identifier{};
Identifier indicator_identifier{};
IdentifierNode device_sentinel{};
IdentifierNode indicator_sentinel{};
std::once_flag moving_map_vtable_once;
std::once_flag device_vtable_once;
std::once_flag indicator_vtable_once;
void* moving_map_vtable[AV_MOVING_MAP_VTABLE_SLOTS + 1]{};
void* device_vtable[AV_LUA_DEVICE_VTABLE_SLOTS + 1]{};
void* indicator_vtable[CC_INDICATOR_VTABLE_SLOTS + 1]{};
void** original_device_vptr = nullptr;
void** original_indicator_vptr = nullptr;

DeviceExtension* device_extension(void* device)
{
    return at<DeviceExtension>(device, AV_LUA_DEVICE_SIZE);
}

const DeviceExtension* moving_map_extension(const void* moving_map)
{
    return reinterpret_cast<const DeviceExtension*>(moving_map);
}

IndicatorExtension* indicator_extension(void* indicator)
{
    return at<IndicatorExtension>(indicator, CC_INDICATOR_SIZE);
}

void* indicator_controller(void* indicator)
{
    return *at<void*>(indicator, INDICATOR_CONTROLLER_OFFSET);
}

double clamp_value(double value, double minimum, double maximum)
{
    return value < minimum ? minimum : value > maximum ? maximum : value;
}

// Device -------------------------------------------------------------------------------

void* moving_map_deleting_destructor(void* moving_map, unsigned int)
{
    map_api.destroy_moving_map(moving_map);
    return moving_map;
}

bool moving_map_get_rotation(const void* moving_map, double* result)
{
    *result = moving_map_extension(moving_map)->rotation_radians;
    return true;
}

double moving_map_get_volume_size(const void* moving_map)
{
    return moving_map_extension(moving_map)->volume_meters;
}

// The centre of the map: KITT plus the offset (panning)
Vec3f* moving_map_get_camera_point(const void* moving_map, Vec3f* result)
{
    double x = 0.0;
    double y = 0.0;
    double z = 0.0;
    map_api.get_self_coordinates(x, y, z);
    const DeviceExtension* extension = moving_map_extension(moving_map);
    result->x = static_cast<float>(x + extension->offset_x);
    result->y = static_cast<float>(y);
    result->z = static_cast<float>(z + extension->offset_z);
    return result;
}

void moving_map_camera_check(void*)
{
}

void install_moving_map_vtable(void* moving_map)
{
    auto** original = *at<void**>(moving_map);
    std::call_once(moving_map_vtable_once, [original]() {
        std::memcpy(moving_map_vtable, original - 1, sizeof(moving_map_vtable));
        moving_map_vtable[1] = reinterpret_cast<void*>(&moving_map_deleting_destructor);
        moving_map_vtable[2] = reinterpret_cast<void*>(&moving_map_get_rotation);
        moving_map_vtable[3] = reinterpret_cast<void*>(&moving_map_get_volume_size);
        moving_map_vtable[5] = reinterpret_cast<void*>(&moving_map_get_camera_point);
        moving_map_vtable[6] = reinterpret_cast<void*>(&moving_map_camera_check);
        moving_map_vtable[7] = reinterpret_cast<void*>(&moving_map_camera_check);
    });
    *at<void**>(moving_map) = &moving_map_vtable[1];
}

void update_device(void* device)
{
    DeviceExtension* extension = device_extension(device);
    if (!extension->volume_handle)
    {
        extension->active_handle = parameter_handle(ACTIVE_PARAM);
        extension->volume_handle = parameter_handle(VOLUME_PARAM);
        extension->rotation_handle = parameter_handle(ROTATION_PARAM);
        extension->chart_level_handle = parameter_handle(CHART_LEVEL_PARAM);
        extension->screen_condition_handle = parameter_handle(SCREEN_CONDITION_PARAM);
        extension->chart_type_handle = parameter_handle(CHART_TYPE_PARAM);
        extension->offset_x_handle = parameter_handle(OFFSET_X_PARAM);
        extension->offset_z_handle = parameter_handle(OFFSET_Z_PARAM);
    }

    extension->volume_meters = clamp_value(
        parameter_number(extension->volume_handle, FALLBACK_VOLUME_METERS), 100.0, 500000.0);
    extension->rotation_radians = parameter_number(extension->rotation_handle, 0.0);
    extension->offset_x = parameter_number(extension->offset_x_handle, 0.0);
    extension->offset_z = parameter_number(extension->offset_z_handle, 0.0);
    extension->chart_level = static_cast<unsigned>(clamp_value(
        parameter_number(extension->chart_level_handle, 0.0), 0.0, 31.0));
}

void install_device_vtable(void* device)
{
    auto** original = *at<void**>(device);
    std::call_once(device_vtable_once, [original]() {
        original_device_vptr = original;
        std::memcpy(device_vtable, original - 1, sizeof(device_vtable));
        device_vtable[DEVICE_UPDATE_SLOT + 1] = reinterpret_cast<void*>(&update_device);
    });
    *at<void**>(device) = &device_vtable[1];
}

// Indicator ----------------------------------------------------------------------------

bool map_active(void*)
{
    if (!active_map_device) return false;
    DeviceExtension* extension = device_extension(active_map_device);
    return parameter_number(extension->active_handle, 0.0) > 0.5;
}

bool update_camera(void* indicator)
{
    if (!active_map_device) return false;
    DeviceExtension* device = device_extension(active_map_device);
    if (!device->moving_map_constructed) return false;

    const float half_width = *at<float>(indicator, INDICATOR_HALF_WIDTH_OFFSET);
    const float half_height = *at<float>(indicator, INDICATOR_HALF_HEIGHT_OFFSET);
    const float aspect = std::abs(half_width) > 1.0e-6f ? half_height / half_width : 1.0f;
    const void* camera = map_api.get_moving_map_camera(
        device->moving_map, true, -1.0f, 1.0f, -aspect, aspect);
    if (!camera) return false;

    map_api.assign_camera(at<std::uint8_t>(indicator, RENDER_CAMERA_OFFSET), camera);
    return true;
}

const void* get_camera(void* indicator)
{
    update_camera(indicator);
    return at<std::uint8_t>(indicator, RENDER_CAMERA_OFFSET);
}

Vec3d* get_camera_point(void* indicator, Vec3d* result)
{
    if (!update_camera(indicator))
    {
        result->x = 0.0;
        result->y = 0.0;
        result->z = 0.0;
        return result;
    }

    const auto* position = at<const float>(indicator, RENDER_CAMERA_OFFSET + CAMERA_POSITION_OFFSET);
    result->x = position[0];
    result->y = position[1];
    result->z = position[2];
    return result;
}

int get_screen_condition(void* indicator)
{
    if (!map_active(indicator) || !update_camera(indicator)) return 0;

    auto* indicator_bytes = at<std::uint8_t>(indicator);
    indicator_bytes[INDICATOR_CAMERA_VALID_OFFSET] = 1;

    DeviceExtension* extension = device_extension(active_map_device);
    const int condition = static_cast<int>(clamp_value(
        parameter_number(extension->screen_condition_handle, FALLBACK_SCREEN_CONDITION), 0.0, 255.0));
    *at<int>(indicator, INDICATOR_SCREEN_CONDITION_OFFSET) = condition;
    return condition;
}

void get_screen_params(void*, DynamicParamBuffer* params)
{
    if (!params || !params->data || params->size <= 0) return;
    if (!active_map_device) return;
    DeviceExtension* extension = device_extension(active_map_device);
    *static_cast<float*>(params->data) = static_cast<float>(
        parameter_number(extension->chart_type_handle, 0.0));
}

void initialize_indicator(void* indicator, void* controller, std::uint8_t id, const void* script)
{
    api.initialize_indicator(indicator, controller, id, script);
    api.set_parser_colored(at<std::uint8_t>(indicator, INDICATOR_RENDER_PARSER_OFFSET), true);

    IndicatorExtension* extension = indicator_extension(indicator);
    if (!extension->page_constructed) return;

    const float half_width = *at<float>(indicator, INDICATOR_HALF_WIDTH_OFFSET);
    const float half_height = *at<float>(indicator, INDICATOR_HALF_HEIGHT_OFFSET);
    const float view_distance = *at<float>(indicator, INDICATOR_VIEW_DISTANCE_OFFSET);
    map_api.set_page_parent(extension->page, indicator);
    map_api.set_page_size(extension->page, half_width, half_height);
    map_api.set_page_view_distance(extension->page, view_distance);
    map_api.initialize_page(extension->page, script, false);
    map_api.update_page(extension->page);
    map_api.set_map_availability(extension->page, true);
    map_api.set_current_level(extension->page, 0);
    extension->page_initialized = true;

    const bool available = map_api.check_availability(extension->page, 0);
    log(LOG_CATEGORY, available ? "initialize_indicator: moving-map level 0 available" :
                                  "initialize_indicator: moving-map level 0 has no chart content");
}

void update_indicator(void* indicator, std::uint8_t level)
{
    IndicatorExtension* extension = indicator_extension(indicator);
    if (map_active(indicator) && extension->page_initialized)
    {
        void* controller = indicator_controller(indicator);
        DeviceExtension* device = controller ? device_extension(controller) : nullptr;
        map_api.set_current_level(extension->page, device ? device->chart_level : 0);
        update_camera(indicator);
    }
    map_api.update_indicator(indicator, level);
}

void draw_indicator(void* indicator, std::uint8_t level)
{
    map_api.draw_indicator(indicator, level);
}

void install_indicator_vtable(void* indicator)
{
    auto** original = *at<void**>(indicator);
    std::call_once(indicator_vtable_once, [original]() {
        original_indicator_vptr = original;
        std::memcpy(indicator_vtable, original - 1, sizeof(indicator_vtable));
        indicator_vtable[INDICATOR_INITIALIZE_SLOT + 1] = reinterpret_cast<void*>(&initialize_indicator);
        indicator_vtable[INDICATOR_DRAW_SLOT + 1] = reinterpret_cast<void*>(&draw_indicator);
        indicator_vtable[INDICATOR_UPDATE_SLOT + 1] = reinterpret_cast<void*>(&update_indicator);
        indicator_vtable[INDICATOR_GET_CAMERA_SLOT + 1] = reinterpret_cast<void*>(&get_camera);
        indicator_vtable[INDICATOR_GET_CAMERA_POINT_SLOT + 1] = reinterpret_cast<void*>(&get_camera_point);
        indicator_vtable[INDICATOR_GET_SCREEN_CONDITION_SLOT + 1] = reinterpret_cast<void*>(&get_screen_condition);
        indicator_vtable[INDICATOR_GET_SCREEN_PARAMS_SLOT + 1] = reinterpret_cast<void*>(&get_screen_params);
    });
    *at<void**>(indicator) = &indicator_vtable[1];
}

// Factory ------------------------------------------------------------------------------

void* create_device(Factory*, const Identifier* identifier)
{
    if (!api_ready || !identifier) return nullptr;
    void* object = std::calloc(1, AV_LUA_DEVICE_SIZE + sizeof(DeviceExtension));
    if (!object)
    {
        log(LOG_CATEGORY, "%s: create failed: out of memory", DEVICE_CLASS);
        return nullptr;
    }

    try
    {
        api.construct_device(object);
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        DeviceExtension* extension = device_extension(object);
        map_api.construct_moving_map(extension->moving_map);
        extension->moving_map_constructed = true;
        extension->volume_meters = FALLBACK_VOLUME_METERS;
        active_map_device = object;
        install_moving_map_vtable(extension->moving_map);
        install_device_vtable(object);
        log(LOG_CATEGORY, "%s: created", DEVICE_CLASS);
        return object;
    }
    catch (...)
    {
        log(LOG_CATEGORY, "%s: create failed: constructor threw", DEVICE_CLASS);
        std::free(object);
        return nullptr;
    }
}

void destroy_device(Factory*, void* object)
{
    if (!object) return;
    if (active_map_device == object) active_map_device = nullptr;
    DeviceExtension* extension = device_extension(object);
    if (extension->moving_map_constructed)
    {
        map_api.destroy_moving_map(extension->moving_map);
        extension->moving_map_constructed = false;
    }
    if (*at<void**>(object) == &device_vtable[1]) *at<void**>(object) = original_device_vptr;
    api.destroy_device(object);
    std::free(object);
    log(LOG_CATEGORY, "%s: destroyed", DEVICE_CLASS);
}

void* create_indicator(Factory*, const Identifier* identifier)
{
    if (!api_ready || !identifier) return nullptr;
    void* object = std::calloc(1, CC_INDICATOR_SIZE + sizeof(IndicatorExtension));
    if (!object)
    {
        log(LOG_CATEGORY, "%s: create failed: out of memory", INDICATOR_CLASS);
        return nullptr;
    }

    try
    {
        api.construct_indicator(object);
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        IndicatorExtension* extension = indicator_extension(object);
        extension->page = extension->moving_map_page;
        map_api.construct_moving_map_page(extension->page);
        extension->page_constructed = true;
        install_indicator_vtable(object);
        log(LOG_CATEGORY, "%s: created", INDICATOR_CLASS);
        return object;
    }
    catch (...)
    {
        log(LOG_CATEGORY, "%s: create failed: constructor threw", INDICATOR_CLASS);
        std::free(object);
        return nullptr;
    }
}

void destroy_indicator(Factory*, void* object)
{
    if (!object) return;
    IndicatorExtension* extension = indicator_extension(object);
    if (extension->page_constructed)
    {
        map_api.destroy_moving_map_page(extension->page);
        extension->page_constructed = false;
    }
    if (*at<void**>(object) == &indicator_vtable[1]) *at<void**>(object) = original_indicator_vptr;
    api.destroy_indicator(object);
    std::free(object);
    log(LOG_CATEGORY, "%s: destroyed", INDICATOR_CLASS);
}

const FactoryVtable device_factory_vtable = {
    factory_final_release,
    factory_deleting_destructor,
    create_device,
    destroy_device,
};
const FactoryVtable indicator_factory_vtable = {
    factory_final_release,
    factory_deleting_destructor,
    create_indicator,
    destroy_indicator,
};
Factory device_factory{&device_factory_vtable};
Factory indicator_factory{&indicator_factory_vtable};

void log_registration_failed(const char* reason)
{
    log(LOG_CATEGORY, "%s: factory registration failed: %s", DEVICE_CLASS, reason);
    log(LOG_CATEGORY, "%s: factory registration failed: %s", INDICATOR_CLASS, reason);
}
}

bool register_factories()
{
    if (factories_registered) return true;
    if (!api_ready)
    {
        const char* failure = api.resolve(LOG_CATEGORY);
        if (!failure) failure = map_api.resolve();
        api_ready = !failure;
        if (failure)
        {
            log(LOG_CATEGORY, "disabled: %s", failure);
            log_registration_failed(failure);
            return false;
        }
        log(LOG_CATEGORY, "ready");
    }

    api.construct_identifier(&device_identifier, DEVICE_NAME);
    api.construct_identifier(&indicator_identifier, INDICATOR_NAME);
    initialize_identifier_list(device_factory, device_sentinel);
    initialize_identifier_list(indicator_factory, indicator_sentinel);
    api.add_identifier(&device_factory, &device_identifier);
    api.add_identifier(&indicator_factory, &indicator_identifier);

    void* registry = nullptr;
    api.get_registry(&registry);
    if (!registry)
    {
        log_registration_failed("factory registry unavailable");
        api.remove_identifier(&indicator_factory, &indicator_identifier);
        api.remove_identifier(&device_factory, &device_identifier);
        return false;
    }

    api.add_factory(registry, &device_factory);
    api.add_factory(registry, &indicator_factory);
    factories_registered = true;
    log(LOG_CATEGORY, "%s: factory registered", DEVICE_CLASS);
    log(LOG_CATEGORY, "%s: factory registered", INDICATOR_CLASS);
    return true;
}

void unregister_factories()
{
    if (!factories_registered || !api_ready) return;

    void* registry = nullptr;
    api.get_registry(&registry);
    if (registry)
    {
        api.remove_factory(registry, &indicator_factory);
        api.remove_factory(registry, &device_factory);
    }
    api.remove_identifier(&indicator_factory, &indicator_identifier);
    api.remove_identifier(&device_factory, &device_identifier);
    factories_registered = false;
    log(LOG_CATEGORY, "%s: factory unregistered", INDICATOR_CLASS);
    log(LOG_CATEGORY, "%s: factory unregistered", DEVICE_CLASS);
}
}

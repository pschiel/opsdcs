// Classes: FlyingCarpet::avCamera, FlyingCarpet::ccCamera
/*
 * camera.cpp - minimal device/indicator example for avTVSensor.
 *
 * device_init.lua creates an avLuaDevice-based controller (avCamera) that owns an
 * avTVSensor and a ccIndicator-based display (ccCamera) that supplies its camera to the
 * renderer. The camera indicator renders into its own render target; the carpet shows it
 * on the TV page (channels 3-5).
 *
 * Parameters: CAM_POS_X/Y/Z, CAM_PITCH_DEG, CAM_YAW_DEG, CAM_FOV_DEG, CAM_COLORED,
 * CAM_ACTIVE, CAM_FLIR, CAM_WORLD_FIXED, CAM_WORLD_X/Y/Z, CAM_WORLD_{FORWARD,UP,RIGHT}_X/Y/Z.
 * Lua counterpart: Cockpit/Scripts/Sensors/Camera/device/Camera.lua.
 */

#include "cockpit/cockpit.h"
#include "dcs/cockpit_classes.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <mutex>

namespace flying_carpet::camera
{
namespace
{
using namespace dcs;
using namespace dcs::cockpit;

constexpr char LOG_CATEGORY[] = "FlyingCarpet.Camera";

constexpr int CAMERA_SCENE_CONDITION = 1; // DCS screen condition for rendering a camera scene.
constexpr int FALLBACK_FLIR_CONDITION = 7; // avTVSensor::preffered_IR_effect default.
constexpr double FALLBACK_CAMERA_X = 0.0; // Local mount X without a valid Lua value.
constexpr double FALLBACK_CAMERA_Y = -5.0; // Local mount Y without a valid Lua value.
constexpr double FALLBACK_CAMERA_Z = 0.0; // Local mount Z without a valid Lua value.
constexpr double FALLBACK_CAMERA_PITCH_DEG = 20.0; // Fallback mount pitch.
constexpr double FALLBACK_CAMERA_YAW_DEG = 0.0; // Initial/fallback mount yaw.
constexpr double FALLBACK_CAMERA_FOV_DEG = 30.0; // FOV used without a valid Lua value.
constexpr double DEG_TO_RAD = 0.017453292519943295; // Degrees-to-radians multiplier.

// These names connect the native device to values set by Sensors/Camera/device/Camera.lua.
constexpr char POSITION_X_PARAM[] = "CAM_POS_X";
constexpr char POSITION_Y_PARAM[] = "CAM_POS_Y";
constexpr char POSITION_Z_PARAM[] = "CAM_POS_Z";
constexpr char PITCH_PARAM[] = "CAM_PITCH_DEG";
constexpr char YAW_PARAM[] = "CAM_YAW_DEG";
constexpr char FOV_PARAM[] = "CAM_FOV_DEG";
constexpr char COLORED_PARAM[] = "CAM_COLORED";
constexpr char ACTIVE_PARAM[] = "CAM_ACTIVE";
constexpr char FLIR_PARAM[] = "CAM_FLIR"; // 1 renders the FLIR technique instead of the TV scene
constexpr char WORLD_FIXED_PARAM[] = "CAM_WORLD_FIXED";
constexpr char WORLD_POSITION_PARAMS[][15] = { "CAM_WORLD_X", "CAM_WORLD_Y", "CAM_WORLD_Z" };
constexpr char WORLD_FORWARD_PARAMS[][23] = { "CAM_WORLD_FORWARD_X", "CAM_WORLD_FORWARD_Y", "CAM_WORLD_FORWARD_Z" };
constexpr char WORLD_UP_PARAMS[][18] = { "CAM_WORLD_UP_X", "CAM_WORLD_UP_Y", "CAM_WORLD_UP_Z" };
constexpr char WORLD_RIGHT_PARAMS[][21] = { "CAM_WORLD_RIGHT_X", "CAM_WORLD_RIGHT_Y", "CAM_WORLD_RIGHT_Z" };
constexpr std::size_t CAMERA_FORWARD_OFFSET = 0x230;
constexpr std::size_t CAMERA_UP_OFFSET = 0x240;
constexpr std::size_t CAMERA_RIGHT_OFFSET = 0x250;
constexpr std::size_t CAMERA_POSITION_OFFSET = 0x260;

// Class names requested by device_init.lua after we register the factories.
constexpr char DEVICE_CLASS[] = "FlyingCarpet::avCamera";
constexpr char INDICATOR_CLASS[] = "FlyingCarpet::ccCamera";
constexpr char DEVICE_NAME[] = "class FlyingCarpet::avCamera";
constexpr char INDICATOR_NAME[] = "class FlyingCarpet::ccCamera";

// Extra state carried after each DCS-constructed avLuaDevice base object.
struct DeviceExtension
{
    alignas(16) std::uint8_t sensor[AV_TV_SENSOR_SIZE];
    void* position_x_handle;
    void* position_y_handle;
    void* position_z_handle;
    void* pitch_handle;
    void* yaw_handle;
    void* fov_handle;
    bool sensor_constructed;
    bool carrier_bound;
};

// Resolved DCS entry points.
NativeApi api{};
bool api_ready = false;

// Device and indicator factory registration state.
bool factories_registered = false;
Identifier device_identifier{};
Identifier indicator_identifier{};
IdentifierNode device_sentinel{};
IdentifierNode indicator_sentinel{};

// Shared vtables used by all camera objects; each copy is built and patched once.
// The copied table includes the RTTI entry, so virtual slot indices use a +1 array offset.
std::once_flag device_vtable_once;
std::once_flag indicator_vtable_once;
void* device_vtable[AV_LUA_DEVICE_VTABLE_SLOTS + 1]{};
void* indicator_vtable[CC_INDICATOR_VTABLE_SLOTS + 1]{};
void** original_device_vptr = nullptr;
void** original_indicator_vptr = nullptr;
std::uint8_t camera_valid_state = 0;
void* active_handle = nullptr;
void* flir_handle = nullptr;
void* world_fixed_handle = nullptr;
void* world_position_handles[3]{};
void* world_axis_handles[3][3]{};

// Returns the camera state stored directly after the DCS base device.
DeviceExtension* device_extension(void* device)
{
    return at<DeviceExtension>(device, AV_LUA_DEVICE_SIZE);
}

// Returns the controller device assigned to this indicator via device_init.lua.
void* indicator_controller(void* indicator)
{
    return *at<void*>(indicator, INDICATOR_CONTROLLER_OFFSET);
}

// Device -------------------------------------------------------------------------------

// Builds the camera mount in aircraft-local coordinates from position/angle inputs.
Position3d camera_mount(double x, double y, double z, double pitch_degrees, double yaw_degrees)
{
    const double pitch = pitch_degrees * DEG_TO_RAD;
    const double yaw = yaw_degrees * DEG_TO_RAD;
    const double pitch_cosine = std::cos(pitch);
    const double pitch_sine = std::sin(pitch);
    const double yaw_cosine = std::cos(yaw);
    const double yaw_sine = std::sin(yaw);
    Position3d position{};
    position.x[0] = yaw_cosine * pitch_cosine;
    position.x[1] = -pitch_sine;
    position.x[2] = yaw_sine * pitch_cosine;
    position.y[0] = yaw_cosine * pitch_sine;
    position.y[1] = pitch_cosine;
    position.y[2] = yaw_sine * pitch_sine;
    position.z[0] = -yaw_sine;
    position.z[2] = yaw_cosine;
    position.p[0] = x;
    position.p[1] = y;
    position.p[2] = z;
    position.p[3] = 1.0;
    return position;
}

// avLuaDevice update callback for mount parameters and sensor simulation.
void update_device(void* device)
{
    DeviceExtension* extension = device_extension(device);
    if (!extension->carrier_bound) return;

    if (!extension->position_x_handle)
    {
        extension->position_x_handle = parameter_handle(POSITION_X_PARAM);
        extension->position_y_handle = parameter_handle(POSITION_Y_PARAM);
        extension->position_z_handle = parameter_handle(POSITION_Z_PARAM);
        extension->pitch_handle = parameter_handle(PITCH_PARAM);
        extension->yaw_handle = parameter_handle(YAW_PARAM);
        extension->fov_handle = parameter_handle(FOV_PARAM);
    }
    Position3d local_position = camera_mount(
        parameter_number(extension->position_x_handle, FALLBACK_CAMERA_X),
        parameter_number(extension->position_y_handle, FALLBACK_CAMERA_Y),
        parameter_number(extension->position_z_handle, FALLBACK_CAMERA_Z),
        parameter_number(extension->pitch_handle, FALLBACK_CAMERA_PITCH_DEG),
        parameter_number(extension->yaw_handle, FALLBACK_CAMERA_YAW_DEG));
    // The mount write applies Lua changes; update_sensor advances the world transform used by rendering.
    api.set_platform_initial_position(extension->sensor, &local_position);
    api.update_sensor(extension->sensor, 0.01);
}

// Replaces only the device update slot and leaves the base vtable intact.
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

// Refreshes the indicator's render camera from the device-owned TV sensor.
bool update_camera(void* indicator)
{
    auto* indicator_bytes = at<std::uint8_t>(indicator);

    // The indicator gets its sensor through the controller set in device_init.lua.
    void* controller = indicator_controller(indicator);
    if (!controller) return false;
    DeviceExtension* extension = device_extension(controller);
    if (!extension->sensor_constructed || !extension->carrier_bound) return false;

    auto* camera = indicator_bytes + RENDER_CAMERA_OFFSET;

    // Copy the sensor view into the render camera.
    api.fill_platform_camera(extension->sensor, camera);

    // Channel 5 replaces the indicator camera's complete world pose. Leave the
    // carrier-mounted sensor alone: channels 3/4 use it without a mount switch.
    const bool world_fixed = parameter_number(world_fixed_handle, 0.0) > 0.5;
    if (world_fixed)
    {
        const std::size_t axis_offsets[] = { CAMERA_FORWARD_OFFSET, CAMERA_UP_OFFSET, CAMERA_RIGHT_OFFSET };
        for (int axis = 0; axis < 3; ++axis)
        {
            float* target = at<float>(camera, axis_offsets[axis]);
            for (int component = 0; component < 3; ++component)
                target[component] = static_cast<float>(parameter_number(world_axis_handles[axis][component], target[component]));
        }
        float* point = at<float>(camera, CAMERA_POSITION_OFFSET);
        for (int component = 0; component < 3; ++component)
            point[component] = static_cast<float>(parameter_number(world_position_handles[component], point[component]));
        *at<std::uint8_t>(camera, CAMERA_DIRTY_OFFSET) = 1;
    }

    // Override the sensor's horizontal FOV from Lua.
    const double fov_degrees = std::clamp(parameter_number(extension->fov_handle, FALLBACK_CAMERA_FOV_DEG), 1.0, 170.0);
    const float horizontal_fov = static_cast<float>(fov_degrees * DEG_TO_RAD);
    *at<float>(camera, CAMERA_HORIZONTAL_FOV_OFFSET) = horizontal_fov;
    if (world_fixed)
    {
        const float aspect = *at<float>(camera, CAMERA_ASPECT_OFFSET);
        if (aspect > 0.01f)
            *at<float>(camera, CAMERA_VERTICAL_FOV_OFFSET) = 2.0f * std::atan(std::tan(horizontal_fov * 0.5f) / aspect);
    }

    return true;
}

// ccIndicator callback that supplies the camera used for the scene render.
const void* get_camera(void* indicator)
{
    update_camera(indicator);
    return at<std::uint8_t>(indicator, RENDER_CAMERA_OFFSET);
}

// ccIndicator callback that supplies the camera's world-space origin (the sensor world position).
Vec3d* get_camera_point(void* indicator, Vec3d* result)
{
    result->x = 0.0;
    result->y = 0.0;
    result->z = 0.0;
    void* controller = indicator_controller(indicator);
    if (!controller) return result;
    DeviceExtension* extension = device_extension(controller);
    if (parameter_number(world_fixed_handle, 0.0) > 0.5)
    {
        result->x = parameter_number(world_position_handles[0], 0.0);
        result->y = parameter_number(world_position_handles[1], 0.0);
        result->z = parameter_number(world_position_handles[2], 0.0);
        return result;
    }
    if (extension->sensor_constructed && extension->carrier_bound)
    {
        const Position3d* world_position = api.get_platform_position(extension->sensor);
        result->x = world_position->p[0];
        result->y = world_position->p[1];
        result->z = world_position->p[2];
    }

    return result;
}

// ccIndicator callback that selects the TV render path.
// This value enables the scene render pass.
// CAM_FLIR selects DCS's FLIR technique (GET_FLIR_TECHNIQUE) instead of the TV scene.
int get_screen_condition(void* indicator)
{
    if (parameter_number(active_handle, 0.0) <= 0.5) return 0;
    int condition = CAMERA_SCENE_CONDITION;
    if (parameter_number(flir_handle, 0.0) > 0.5)
        condition = api.get_flir_technique ? api.get_flir_technique() : FALLBACK_FLIR_CONDITION;
    *at<std::uint8_t>(indicator, INDICATOR_CAMERA_VALID_OFFSET) = camera_valid_state;
    *at<int>(indicator, INDICATOR_SCREEN_CONDITION_OFFSET) = condition;
    return condition;
}

// Initializes the indicator and binds its controller's sensor to the aircraft.
void initialize_indicator(void* indicator, void* controller, std::uint8_t id, const void* script)
{
    api.initialize_indicator(indicator, controller, id, script);
    camera_valid_state = *at<std::uint8_t>(indicator, INDICATOR_CAMERA_VALID_OFFSET);
    active_handle = parameter_handle(ACTIVE_PARAM);
    flir_handle = parameter_handle(FLIR_PARAM);
    world_fixed_handle = parameter_handle(WORLD_FIXED_PARAM);
    const char* axis_params[3][3] = {
        { WORLD_FORWARD_PARAMS[0], WORLD_FORWARD_PARAMS[1], WORLD_FORWARD_PARAMS[2] },
        { WORLD_UP_PARAMS[0], WORLD_UP_PARAMS[1], WORLD_UP_PARAMS[2] },
        { WORLD_RIGHT_PARAMS[0], WORLD_RIGHT_PARAMS[1], WORLD_RIGHT_PARAMS[2] },
    };
    for (int component = 0; component < 3; ++component)
    {
        world_position_handles[component] = parameter_handle(WORLD_POSITION_PARAMS[component]);
        for (int axis = 0; axis < 3; ++axis)
            world_axis_handles[axis][component] = parameter_handle(axis_params[axis][component]);
    }
    const bool colored = parameter_number(parameter_handle(COLORED_PARAM), 1.0) > 0.5;
    // Color mode is sampled once because parser configuration occurs during indicator initialization.
    api.set_parser_colored(at<std::uint8_t>(indicator, INDICATOR_RENDER_PARSER_OFFSET), colored);

    void* context = api.get_context(indicator);
    void* carrier_link = context ? *at<void*>(context, CONTEXT_CARRIER_LINK_OFFSET) : nullptr;
    void* carrier = carrier_link ? at<std::uint8_t>(carrier_link) - CARRIER_LINK_BASE_OFFSET : nullptr;
    DeviceExtension* extension = controller ? device_extension(controller) : nullptr;
    if (carrier && extension && extension->sensor_constructed)
    {
        // Bind the sensor to its carrier.
        api.set_platform_carrier(extension->sensor, carrier);
        extension->carrier_bound = true;
        log(LOG_CATEGORY, "initialize_indicator: device sensor carrier-bound");
    }
    else
    {
        log(LOG_CATEGORY, "initialize_indicator: aircraft carrier unavailable");
    }
}

// Installs the four indicator callbacks used by the camera render path.
void install_indicator_vtable(void* indicator)
{
    auto** original = *at<void**>(indicator);
    std::call_once(indicator_vtable_once, [original]() {
        original_indicator_vptr = original;
        std::memcpy(indicator_vtable, original - 1, sizeof(indicator_vtable));
        indicator_vtable[INDICATOR_INITIALIZE_SLOT + 1] = reinterpret_cast<void*>(&initialize_indicator);
        indicator_vtable[INDICATOR_GET_CAMERA_SLOT + 1] = reinterpret_cast<void*>(&get_camera);
        indicator_vtable[INDICATOR_GET_CAMERA_POINT_SLOT + 1] = reinterpret_cast<void*>(&get_camera_point);
        indicator_vtable[INDICATOR_GET_SCREEN_CONDITION_SLOT + 1] = reinterpret_cast<void*>(&get_screen_condition);
    });
    *at<void**>(indicator) = &indicator_vtable[1];
}

// Factory ------------------------------------------------------------------------------

// Factory callback that constructs the controller and its embedded TV sensor.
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
        // The base constructor leaves its runtime type key here.
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        DeviceExtension* extension = device_extension(object);
        api.construct_platform(extension->sensor);
        extension->sensor_constructed = true;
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

// Factory callback that releases the sensor before the controller base object.
void destroy_device(Factory*, void* object)
{
    if (!object) return;

    DeviceExtension* extension = device_extension(object);
    if (extension->sensor_constructed)
    {
        api.destroy_platform(extension->sensor);
        extension->sensor_constructed = false;
    }
    if (*at<void**>(object) == &device_vtable[1]) *at<void**>(object) = original_device_vptr;
    api.destroy_device(object);
    std::free(object);
    log(LOG_CATEGORY, "%s: destroyed", DEVICE_CLASS);
}

// Factory callback that constructs the native camera indicator.
void* create_indicator(Factory*, const Identifier* identifier)
{
    if (!api_ready || !identifier) return nullptr;

    void* object = std::calloc(1, CC_INDICATOR_SIZE);
    if (!object)
    {
        log(LOG_CATEGORY, "%s: create failed: out of memory", INDICATOR_CLASS);
        return nullptr;
    }

    try
    {
        api.construct_indicator(object);
        // The base constructor leaves its runtime type key here.
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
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

// Factory callback that restores and destroys the indicator base object.
void destroy_indicator(Factory*, void* object)
{
    if (!object) return;

    if (*at<void**>(object) == &indicator_vtable[1]) *at<void**>(object) = original_indicator_vptr;
    api.destroy_indicator(object);
    std::free(object);
    log(LOG_CATEGORY, "%s: destroyed", INDICATOR_CLASS);
}

// Factories turn class names from device_init.lua into native objects made here.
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

// Adds both factories to DCS's global registry.
bool register_factories()
{
    if (factories_registered) return true;
    if (!api_ready)
    {
        const char* failure = api.resolve(LOG_CATEGORY);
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
        api.remove_identifier(&device_factory, &device_identifier);
        api.remove_identifier(&indicator_factory, &indicator_identifier);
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

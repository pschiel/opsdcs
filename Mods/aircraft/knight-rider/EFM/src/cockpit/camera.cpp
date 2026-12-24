// Classes: KITT::avCamera1, KITT::ccCamera1, KITT::avCamera2, KITT::ccCamera2, KITT::avCamera3, KITT::ccCamera3
/*
 * camera.cpp - KITT's three TV cameras (the TV pages camera1 to camera3, Cockpit/Scripts/Displays/TV/Pages).
 *
 * Each camera is an avLuaDevice-based controller (avCamera*) that owns an avTVSensor on the car, and a
 * ccIndicator-based display (ccCamera*) that renders the sensor's view into its own render target
 * (Cockpit/Scripts/device_init.lua). Ported from Mods/aircraft/flying-carpet/EFM/src/cockpit/camera.cpp, with one
 * factory pair and one set of parameters per camera, and a chase mode instead of the fixed world pose.
 *
 * Parameters, KITT_CAM<1|2|3>_<name> (Lua sets their positions from Cockpit/Scripts/Common/camera_presets.lua):
 *   POS_X/Y/Z: mount on the car, m (body axes: x forward, y up, z right); PITCH: degrees down; YAW: degrees right;
 *   FOV: horizontal degrees; ACTIVE: 1 renders the picture (a TV shows the page).
 *   CHASE_BACK, CHASE_HEIGHT: above 0, the camera flies behind the car instead: CHASE_BACK m behind it along its level
 *   heading, CHASE_HEIGHT m above it, looking at the point CHASE_LOOK m above the car (the mount stays at POS);
 *   CHASE_YAW: degrees around the car, + = towards its right side (90 = beside it on the right).
 *   WORLD: 1 = the camera is at EYE_X/Y/Z and looks at TARGET_X/Y/Z, world metres (x north, y up, z east), set from
 *   outside (Scripts/kitt-cam-tv-target.lua follows another unit with it); before the chase mode.
 *   IR: 1 = the FLIR picture (hot white), 0 = the TV scene in color. Switching it during a mission leaves both
 *   cameras half gray until the mission restarts: set it before the start.
 * Lua counterparts: Cockpit/Scripts/Sensors/Camera/device/Camera1.lua to Camera3.lua.
 */

#include "cockpit/cockpit.h"
#include "dcs/cockpit_classes.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <mutex>

namespace kitt::camera
{
namespace
{
using namespace dcs;
using namespace dcs::cockpit;

constexpr char LOG_CATEGORY[] = "KITT.Camera";

constexpr int CAMERA_SCENE_CONDITION = 1;      // DCS screen condition for rendering a camera scene
constexpr int FLIR_CONDITION = 2;              // ... for the FLIR picture (hot white)
constexpr double FALLBACK_FOV_DEG = 60.0;
constexpr double DEG_TO_RAD = 0.017453292519943295;
constexpr std::size_t CAMERA_FORWARD_OFFSET = 0x230;
constexpr std::size_t CAMERA_UP_OFFSET = 0x240;
constexpr std::size_t CAMERA_RIGHT_OFFSET = 0x250;
constexpr std::size_t CAMERA_POSITION_OFFSET = 0x260;

const FactoryVtable* device_factory_vtable();
const FactoryVtable* indicator_factory_vtable();

// One camera: its class names, parameters and factories
struct Camera
{
    const char* device_class;
    const char* indicator_class;
    const char* device_name; // "class <device_class>", as DCS keys the factories
    const char* indicator_name;
    Param pos_x, pos_y, pos_z, pitch, yaw, fov, active, chase_back, chase_height, chase_look, chase_yaw, ir;
    Param world, eye_x, eye_y, eye_z, target_x, target_y, target_z;
    Identifier device_identifier{};
    Identifier indicator_identifier{};
    IdentifierNode device_sentinel{};
    IdentifierNode indicator_sentinel{};
    Factory device_factory{device_factory_vtable()};
    Factory indicator_factory{indicator_factory_vtable()};
};

#define KITT_CAMERA(NAME, PREFIX)                                                                                     \
    Camera                                                                                                            \
    {                                                                                                                 \
        "KITT::avCamera" NAME, "KITT::ccCamera" NAME, "class KITT::avCamera" NAME, "class KITT::ccCamera" NAME,       \
            Param{PREFIX "POS_X"}, Param{PREFIX "POS_Y"}, Param{PREFIX "POS_Z"}, Param{PREFIX "PITCH"},               \
            Param{PREFIX "YAW"}, Param{PREFIX "FOV"}, Param{PREFIX "ACTIVE"}, Param{PREFIX "CHASE_BACK"},             \
            Param{PREFIX "CHASE_HEIGHT"}, Param{PREFIX "CHASE_LOOK"}, Param{PREFIX "CHASE_YAW"},                      \
            Param{PREFIX "IR"}, Param{PREFIX "WORLD"}, Param{PREFIX "EYE_X"}, Param{PREFIX "EYE_Y"},                 \
            Param{PREFIX "EYE_Z"}, Param{PREFIX "TARGET_X"}, Param{PREFIX "TARGET_Y"}, Param { PREFIX "TARGET_Z" }     \
    }

Camera cameras[] = {KITT_CAMERA("1", "KITT_CAM1_"), KITT_CAMERA("2", "KITT_CAM2_"), KITT_CAMERA("3", "KITT_CAM3_")};

// Extra state carried after each DCS-constructed avLuaDevice base object
struct DeviceExtension
{
    alignas(16) std::uint8_t sensor[AV_TV_SENSOR_SIZE];
    Camera* camera;
    Vec3d eye;                  // world position of the chase camera, last frame
    std::uint8_t valid_state;   // the indicator's camera-valid byte after its initialization
    bool sensor_constructed;
    bool carrier_bound;
    bool chasing;
};

NativeApi api{};
bool api_ready = false;
bool factories_registered = false;

std::once_flag device_vtable_once;
std::once_flag indicator_vtable_once;
void* device_vtable[AV_LUA_DEVICE_VTABLE_SLOTS + 1]{};
void* indicator_vtable[CC_INDICATOR_VTABLE_SLOTS + 1]{};
void** original_device_vptr = nullptr;
void** original_indicator_vptr = nullptr;

DeviceExtension* device_extension(void* device) { return at<DeviceExtension>(device, AV_LUA_DEVICE_SIZE); }

// The controller device of an indicator (device_init.lua), with its camera state
DeviceExtension* indicator_extension(void* indicator)
{
    void* controller = *at<void*>(indicator, INDICATOR_CONTROLLER_OFFSET);
    if (!controller) return nullptr;
    DeviceExtension* extension = device_extension(controller);
    return extension->camera && extension->sensor_constructed && extension->carrier_bound ? extension : nullptr;
}

// Device -------------------------------------------------------------------------------

// Camera mount in car coordinates: position, pitch (degrees down) and yaw (degrees right)
Position3d camera_mount(double x, double y, double z, double pitch_degrees, double yaw_degrees)
{
    const double pitch = pitch_degrees * DEG_TO_RAD;
    const double yaw = yaw_degrees * DEG_TO_RAD;
    const double pc = std::cos(pitch), ps = std::sin(pitch), yc = std::cos(yaw), ys = std::sin(yaw);
    Position3d position{};
    position.x[0] = yc * pc;
    position.x[1] = -ps;
    position.x[2] = ys * pc;
    position.y[0] = yc * ps;
    position.y[1] = pc;
    position.y[2] = ys * ps;
    position.z[0] = -ys;
    position.z[2] = yc;
    position.p[0] = x;
    position.p[1] = y;
    position.p[2] = z;
    position.p[3] = 1.0;
    return position;
}

// avLuaDevice update: mount from the parameters, then the sensor's world transform
void update_device(void* device)
{
    DeviceExtension* extension = device_extension(device);
    if (!extension->carrier_bound || !extension->camera) return;
    const Camera& camera = *extension->camera;
    Position3d mount = camera_mount(camera.pos_x.get(), camera.pos_y.get(), camera.pos_z.get(), camera.pitch.get(),
                                    camera.yaw.get());
    api.set_platform_initial_position(extension->sensor, &mount);
    api.update_sensor(extension->sensor, 0.01);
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

void normalize(double v[3])
{
    const double length = std::sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    if (length > 1e-9) for (int i = 0; i < 3; ++i) v[i] /= length;
}

void cross(const double a[3], const double b[3], double out[3])
{
    out[0] = a[1] * b[2] - a[2] * b[1];
    out[1] = a[2] * b[0] - a[0] * b[2];
    out[2] = a[0] * b[1] - a[1] * b[0];
}

// Chase pose: behind the car along its level heading and above it, looking at it. Writes the render camera's world
// axes and position; false if the car points straight up or down.
bool chase(DeviceExtension* extension, std::uint8_t* camera)
{
    const Camera& config = *extension->camera;
    const Position3d* car = api.get_platform_position(extension->sensor); // the mount, at POS on the car
    double heading[3] = {car->x[0], 0.0, car->x[2]};
    if (std::hypot(heading[0], heading[2]) < 1e-6) return false;
    normalize(heading);
    const double back = std::max(0.0, config.chase_back.get()), height = config.chase_height.get();
    // From the car to the camera: backwards along the heading, turned CHASE_YAW degrees to the car's right
    const double yaw = config.chase_yaw.get() * DEG_TO_RAD;
    const double out[2] = {-heading[0] * std::cos(yaw) - heading[2] * std::sin(yaw),
                           -heading[2] * std::cos(yaw) + heading[0] * std::sin(yaw)};
    const double eye[3] = {car->p[0] + out[0] * back, car->p[1] + height, car->p[2] + out[1] * back};
    double forward[3] = {car->p[0] - eye[0], car->p[1] + config.chase_look.get() - eye[1], car->p[2] - eye[2]};
    normalize(forward);
    const double world_up[3] = {0.0, 1.0, 0.0};
    double right[3], up[3];
    cross(forward, world_up, right);
    normalize(right);
    cross(right, forward, up);
    const double* axes[] = {forward, up, right};
    const std::size_t offsets[] = {CAMERA_FORWARD_OFFSET, CAMERA_UP_OFFSET, CAMERA_RIGHT_OFFSET};
    for (int axis = 0; axis < 3; ++axis) {
        float* target = at<float>(camera, offsets[axis]);
        for (int i = 0; i < 3; ++i) target[i] = static_cast<float>(axes[axis][i]);
    }
    float* point = at<float>(camera, CAMERA_POSITION_OFFSET);
    for (int i = 0; i < 3; ++i) point[i] = static_cast<float>(eye[i]);
    *at<std::uint8_t>(camera, CAMERA_DIRTY_OFFSET) = 1;
    extension->eye = {eye[0], eye[1], eye[2]};
    return true;
}

// World pose: at EYE, looking at TARGET (parameters, world metres). False if they are the same point.
bool world_pose(DeviceExtension* extension, std::uint8_t* camera)
{
    const Camera& config = *extension->camera;
    const double eye[3] = {config.eye_x.get(), config.eye_y.get(), config.eye_z.get()};
    double forward[3] = {config.target_x.get() - eye[0], config.target_y.get() - eye[1],
                         config.target_z.get() - eye[2]};
    if (std::sqrt(forward[0] * forward[0] + forward[1] * forward[1] + forward[2] * forward[2]) < 1e-3) return false;
    normalize(forward);
    const double world_up[3] = {0.0, 1.0, 0.0};
    double right[3], up[3];
    cross(forward, world_up, right);
    if (std::sqrt(right[0] * right[0] + right[1] * right[1] + right[2] * right[2]) < 1e-6) return false;
    normalize(right);
    cross(right, forward, up);
    const double* axes[] = {forward, up, right};
    const std::size_t offsets[] = {CAMERA_FORWARD_OFFSET, CAMERA_UP_OFFSET, CAMERA_RIGHT_OFFSET};
    for (int axis = 0; axis < 3; ++axis) {
        float* target = at<float>(camera, offsets[axis]);
        for (int i = 0; i < 3; ++i) target[i] = static_cast<float>(axes[axis][i]);
    }
    float* point = at<float>(camera, CAMERA_POSITION_OFFSET);
    for (int i = 0; i < 3; ++i) point[i] = static_cast<float>(eye[i]);
    *at<std::uint8_t>(camera, CAMERA_DIRTY_OFFSET) = 1;
    extension->eye = {eye[0], eye[1], eye[2]};
    return true;
}

// The indicator's render camera from the device's TV sensor, or the world or chase pose
bool update_camera(void* indicator)
{
    DeviceExtension* extension = indicator_extension(indicator);
    if (!extension) return false;
    auto* camera = at<std::uint8_t>(indicator, RENDER_CAMERA_OFFSET);
    api.fill_platform_camera(extension->sensor, camera);
    const Camera& config = *extension->camera;
    if (config.world.get() > 0.5)
        extension->chasing = world_pose(extension, camera);
    else
        extension->chasing =
            (config.chase_back.get() > 0.0 || config.chase_height.get() > 0.0) && chase(extension, camera);

    const double fov_degrees = std::clamp(config.fov.get(FALLBACK_FOV_DEG), 1.0, 170.0);
    const float horizontal_fov = static_cast<float>(fov_degrees * DEG_TO_RAD);
    *at<float>(camera, CAMERA_HORIZONTAL_FOV_OFFSET) = horizontal_fov;
    if (extension->chasing) {
        const float aspect = *at<float>(camera, CAMERA_ASPECT_OFFSET);
        if (aspect > 0.01f)
            *at<float>(camera, CAMERA_VERTICAL_FOV_OFFSET) = 2.0f * std::atan(std::tan(horizontal_fov * 0.5f) / aspect);
    }
    return true;
}

const void* get_camera(void* indicator)
{
    update_camera(indicator);
    return at<std::uint8_t>(indicator, RENDER_CAMERA_OFFSET);
}

// The camera's world position (the sensor world position)
Vec3d* get_camera_point(void* indicator, Vec3d* result)
{
    *result = {};
    DeviceExtension* extension = indicator_extension(indicator);
    if (!extension) return result;
    if (extension->chasing) {
        *result = extension->eye;
        return result;
    }
    const Position3d* world = api.get_platform_position(extension->sensor);
    *result = {world->p[0], world->p[1], world->p[2]};
    return result;
}

// The TV scene (or FLIR with IR) while ACTIVE, else nothing (a black target)
int get_screen_condition(void* indicator)
{
    DeviceExtension* extension = indicator_extension(indicator);
    if (!extension || extension->camera->active.get() <= 0.5) return 0;
    const int condition = extension->camera->ir.get() > 0.5 ? FLIR_CONDITION : CAMERA_SCENE_CONDITION;
    *at<std::uint8_t>(indicator, INDICATOR_CAMERA_VALID_OFFSET) = extension->valid_state;
    *at<int>(indicator, INDICATOR_SCREEN_CONDITION_OFFSET) = condition;
    return condition;
}

// Binds the controller's sensor to the car
void initialize_indicator(void* indicator, void* controller, std::uint8_t id, const void* script)
{
    api.initialize_indicator(indicator, controller, id, script);
    void* context = api.get_context(indicator);
    void* carrier_link = context ? *at<void*>(context, CONTEXT_CARRIER_LINK_OFFSET) : nullptr;
    void* carrier = carrier_link ? at<std::uint8_t>(carrier_link) - CARRIER_LINK_BASE_OFFSET : nullptr;
    DeviceExtension* extension = controller ? device_extension(controller) : nullptr;
    api.set_parser_colored(at<std::uint8_t>(indicator, INDICATOR_RENDER_PARSER_OFFSET), true);
    if (carrier && extension && extension->sensor_constructed && extension->camera) {
        extension->valid_state = *at<std::uint8_t>(indicator, INDICATOR_CAMERA_VALID_OFFSET);
        api.set_platform_carrier(extension->sensor, carrier);
        extension->carrier_bound = true;
        log(LOG_CATEGORY, "%s: sensor on the car", extension->camera->indicator_class);
    } else {
        log(LOG_CATEGORY, "initialize_indicator: car or controller unavailable");
    }
}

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

// Factories ----------------------------------------------------------------------------

Camera* camera_of_device_factory(Factory* factory)
{
    for (Camera& camera : cameras)
        if (&camera.device_factory == factory) return &camera;
    return nullptr;
}

Camera* camera_of_indicator_factory(Factory* factory)
{
    for (Camera& camera : cameras)
        if (&camera.indicator_factory == factory) return &camera;
    return nullptr;
}

void* create_device(Factory* factory, const Identifier* identifier)
{
    Camera* camera = camera_of_device_factory(factory);
    if (!api_ready || !identifier || !camera) return nullptr;
    void* object = std::calloc(1, AV_LUA_DEVICE_SIZE + sizeof(DeviceExtension));
    if (!object) {
        log(LOG_CATEGORY, "%s: create failed: out of memory", camera->device_class);
        return nullptr;
    }
    try {
        api.construct_device(object);
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        DeviceExtension* extension = device_extension(object);
        extension->camera = camera;
        api.construct_platform(extension->sensor);
        extension->sensor_constructed = true;
        install_device_vtable(object);
        log(LOG_CATEGORY, "%s: created", camera->device_class);
        return object;
    } catch (...) {
        log(LOG_CATEGORY, "%s: create failed: constructor threw", camera->device_class);
        std::free(object);
        return nullptr;
    }
}

void destroy_device(Factory*, void* object)
{
    if (!object) return;
    DeviceExtension* extension = device_extension(object);
    if (extension->sensor_constructed) {
        api.destroy_platform(extension->sensor);
        extension->sensor_constructed = false;
    }
    if (*at<void**>(object) == &device_vtable[1]) *at<void**>(object) = original_device_vptr;
    api.destroy_device(object);
    std::free(object);
}

void* create_indicator(Factory* factory, const Identifier* identifier)
{
    Camera* camera = camera_of_indicator_factory(factory);
    if (!api_ready || !identifier || !camera) return nullptr;
    void* object = std::calloc(1, CC_INDICATOR_SIZE);
    if (!object) {
        log(LOG_CATEGORY, "%s: create failed: out of memory", camera->indicator_class);
        return nullptr;
    }
    try {
        api.construct_indicator(object);
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        install_indicator_vtable(object);
        log(LOG_CATEGORY, "%s: created", camera->indicator_class);
        return object;
    } catch (...) {
        log(LOG_CATEGORY, "%s: create failed: constructor threw", camera->indicator_class);
        std::free(object);
        return nullptr;
    }
}

void destroy_indicator(Factory*, void* object)
{
    if (!object) return;
    if (*at<void**>(object) == &indicator_vtable[1]) *at<void**>(object) = original_indicator_vptr;
    api.destroy_indicator(object);
    std::free(object);
}

const FactoryVtable device_vtable_of_factories = {factory_final_release, factory_deleting_destructor, create_device,
                                                  destroy_device};
const FactoryVtable indicator_vtable_of_factories = {factory_final_release, factory_deleting_destructor,
                                                     create_indicator, destroy_indicator};
const FactoryVtable* device_factory_vtable() { return &device_vtable_of_factories; }
const FactoryVtable* indicator_factory_vtable() { return &indicator_vtable_of_factories; }
}

bool register_factories()
{
    if (factories_registered) return true;
    if (!api_ready) {
        const char* failure = api.resolve(LOG_CATEGORY);
        api_ready = !failure;
        if (failure) {
            log(LOG_CATEGORY, "disabled: %s", failure);
            return false;
        }
    }
    void* registry = nullptr;
    api.get_registry(&registry);
    if (!registry) {
        log(LOG_CATEGORY, "factory registration failed: registry unavailable");
        return false;
    }
    for (Camera& camera : cameras) {
        api.construct_identifier(&camera.device_identifier, camera.device_name);
        api.construct_identifier(&camera.indicator_identifier, camera.indicator_name);
        initialize_identifier_list(camera.device_factory, camera.device_sentinel);
        initialize_identifier_list(camera.indicator_factory, camera.indicator_sentinel);
        api.add_identifier(&camera.device_factory, &camera.device_identifier);
        api.add_identifier(&camera.indicator_factory, &camera.indicator_identifier);
        api.add_factory(registry, &camera.device_factory);
        api.add_factory(registry, &camera.indicator_factory);
        log(LOG_CATEGORY, "%s, %s: factories registered", camera.device_class, camera.indicator_class);
    }
    factories_registered = true;
    return true;
}

void unregister_factories()
{
    if (!factories_registered || !api_ready) return;
    void* registry = nullptr;
    api.get_registry(&registry);
    for (Camera& camera : cameras) {
        if (registry) {
            api.remove_factory(registry, &camera.indicator_factory);
            api.remove_factory(registry, &camera.device_factory);
        }
        api.remove_identifier(&camera.indicator_factory, &camera.indicator_identifier);
        api.remove_identifier(&camera.device_factory, &camera.device_identifier);
    }
    factories_registered = false;
    log(LOG_CATEGORY, "factories unregistered");
}
}

/*
 * dcs/cockpit_classes.h - layouts for native cockpit classes (avLuaDevice, ccIndicator,
 * avTVSensor) registered through the edCore factory registry.
 *
 * Current-build object sizes, vtable slots, field offsets and factory records. Recheck
 * after DCS updates.
 */

#pragma once

#include "dcs/dcs.h"

namespace dcs::cockpit
{
inline constexpr std::size_t AV_LUA_DEVICE_SIZE = 0xC0;
inline constexpr std::size_t CC_INDICATOR_SIZE = 0x660;
inline constexpr std::size_t AV_TV_SENSOR_SIZE = 0x6F0;
inline constexpr std::size_t AV_LUA_DEVICE_VTABLE_SLOTS = 16;
inline constexpr std::size_t CC_INDICATOR_VTABLE_SLOTS = 41;
inline constexpr std::size_t RUNTIME_TYPE_KEY_OFFSET = 0x10;
inline constexpr std::size_t INDICATOR_CONTROLLER_OFFSET = 0x38;
inline constexpr std::size_t RENDER_CAMERA_OFFSET = 0x90;
inline constexpr std::size_t CAMERA_TYPE_OFFSET = 0x00;
inline constexpr std::size_t CAMERA_HORIZONTAL_FOV_OFFSET = 0x2B0;
inline constexpr std::size_t CAMERA_VERTICAL_FOV_OFFSET = 0x2B4;
inline constexpr std::size_t CAMERA_ASPECT_OFFSET = 0x2B8;
inline constexpr std::size_t CAMERA_NEAR_OFFSET = 0x2BC;
inline constexpr std::size_t CAMERA_FAR_OFFSET = 0x2C0;
inline constexpr std::size_t CAMERA_DIRTY_OFFSET = 0x308;
inline constexpr std::size_t INDICATOR_CAMERA_VALID_OFFSET = 0x398;
inline constexpr std::size_t INDICATOR_SCREEN_CONDITION_OFFSET = 0x3A0;
inline constexpr std::size_t INDICATOR_RENDER_PARSER_OFFSET = 0x478;
inline constexpr std::size_t CONTEXT_CARRIER_LINK_OFFSET = 0x28;
inline constexpr std::size_t CARRIER_LINK_BASE_OFFSET = 0x100;
inline constexpr std::size_t INDICATOR_DELETING_DESTRUCTOR_SLOT = 1;
inline constexpr std::size_t INDICATOR_INITIALIZE_SLOT = 2;
inline constexpr std::size_t INDICATOR_DRAW_TO_VIEWPORT_SLOT = 8;
inline constexpr std::size_t INDICATOR_DRAW_TO_RENDER_TARGET_SLOT = 9;
inline constexpr std::size_t INDICATOR_GET_CAMERA_SLOT = 21;
inline constexpr std::size_t INDICATOR_GET_CAMERA_POINT_SLOT = 22;
inline constexpr std::size_t INDICATOR_GET_SCREEN_CONDITION_SLOT = 23;
inline constexpr std::size_t INDICATOR_GET_INITPOS_SLOT = 35;
inline constexpr std::size_t DEVICE_UPDATE_SLOT = 6;

// Class identifier and factory records used by the edCore factory registry.
struct Identifier
{
    void* token;
};

struct IdentifierNode
{
    IdentifierNode* next;
    IdentifierNode* previous;
    void* token;
};

struct FactoryVtable;

struct Factory
{
    const FactoryVtable* vtable;
    std::uint32_t reference_count;
    std::uint32_t padding;
    IdentifierNode* sentinel;
    std::uint64_t identifier_count;
};

struct FactoryVtable
{
    void (*final_release)(Factory*);
    void* (*deleting_destructor)(Factory*, unsigned int);
    void* (*create)(Factory*, const Identifier*);
    void (*destroy)(Factory*, void*);
};

static_assert(sizeof(Identifier) == 0x08);
static_assert(sizeof(IdentifierNode) == 0x18);
static_assert(sizeof(Factory) == 0x20);

// DCS expects an empty circular identifier list before add_identifier().
inline void initialize_identifier_list(Factory& factory, IdentifierNode& sentinel)
{
    sentinel.next = &sentinel;
    sentinel.previous = &sentinel;
    sentinel.token = nullptr;
    factory.reference_count = 0;
    factory.padding = 0;
    factory.sentinel = &sentinel;
    factory.identifier_count = 0;
}

// FactoryVtable entries for a static factory object: nothing to release or free.
inline void factory_final_release(Factory*)
{
}

inline void* factory_deleting_destructor(Factory* factory, unsigned int)
{
    return factory;
}

// Double-precision 3D vector.
struct Vec3d
{
    double x;
    double y;
    double z;
};

// Position and orientation as a 4x4 transform matrix.
struct Position3d
{
    double x[4];
    double y[4];
    double z[4];
    double p[4];
};

// Signatures of edCore/CockpitBase exports.
using IdentifierConstructorFn = void* (*)(Identifier*, const char*);
using AddIdentifierFn = void (*)(Factory*, const Identifier*);
using RemoveIdentifierFn = void (*)(Factory*, const Identifier*);
using GetRegistryFn = void (*)(void**);
using AddFactoryFn = void (*)(void*, Factory*);
using RemoveFactoryFn = void (*)(void*, Factory*);
using BaseConstructorFn = void* (*)(void*);
using BaseDestructorFn = void (*)(void*);
using IndicatorInitializeFn = void (*)(void*, void*, std::uint8_t, const void*);
using DeviceUpdateFn = void (*)(void*);
using GetContextFn = void* (*)(const void*);
using SetParserColoredFn = void (*)(void*, bool);
using PlatformSetCarrierFn = void (*)(void*, void*);
using PlatformSetInitialPositionFn = void (*)(void*, const Position3d*);
using PlatformUpdateFn = void (*)(void*);
using PlatformFillCameraFn = void (*)(const void*, void*);
using PlatformGetPositionFn = const Position3d* (*)(const void*);
using SensorInitializeFn = void (*)(void*);
using SensorUpdateFn = void (*)(void*, double);
using SensorSetPowerFn = void (*)(void*, bool);
using GetFlirTechniqueFn = int (*)();

// Resolved entry points for native avLuaDevice/ccIndicator/avTVSensor subclasses.
struct NativeApi
{
    IdentifierConstructorFn construct_identifier{};
    AddIdentifierFn add_identifier{};
    RemoveIdentifierFn remove_identifier{};
    GetRegistryFn get_registry{};
    AddFactoryFn add_factory{};
    RemoveFactoryFn remove_factory{};
    BaseConstructorFn construct_device{};
    BaseDestructorFn destroy_device{};
    DeviceUpdateFn update_device{};
    BaseConstructorFn construct_indicator{};
    BaseDestructorFn destroy_indicator{};
    IndicatorInitializeFn initialize_indicator{};
    GetContextFn get_context{};
    SetParserColoredFn set_parser_colored{};
    BaseConstructorFn construct_platform{};
    BaseDestructorFn destroy_platform{};
    PlatformSetCarrierFn set_platform_carrier{};
    PlatformSetInitialPositionFn set_platform_initial_position{};
    PlatformUpdateFn update_platform{};
    PlatformFillCameraFn fill_platform_camera{};
    PlatformGetPositionFn get_platform_position{};
    SensorInitializeFn initialize_sensor{};
    SensorUpdateFn update_sensor{};
    SensorSetPowerFn set_sensor_power{};
    // Optional: returns avTVSensor::preffered_IR_effect, the TVScreenCondition of the
    // FLIR render (default 7). Camera screen condition 1 is the visible-light TV scene.
    GetFlirTechniqueFn get_flir_technique{};

    // Resolves every export and logs each missing one under category; nullptr when
    // ready, else the reason.
    const char* resolve(const char* category)
    {
        HMODULE ed_core = module(L"edCore.dll");
        HMODULE cockpit_base = module(L"CockpitBase.dll");
        if (!ed_core || !cockpit_base) return "CockpitBase.dll not loaded";

        bool ok = true;
        ok &= dcs::resolve(construct_identifier, ed_core, "??0Identifier@Common@@QEAA@PEBD@Z", category);
        ok &= dcs::resolve(add_identifier, ed_core, "?addIdentifier@Factory@Common@@QEAAXAEBVIdentifier@2@@Z", category);
        ok &= dcs::resolve(remove_identifier, ed_core, "?removeIdentifier@Factory@Common@@QEAAXAEBVIdentifier@2@@Z", category);
        ok &= dcs::resolve(get_registry, ed_core, "?getRegistry@@YAXPEAPEAVFactoryManager@Common@@@Z", category);
        ok &= dcs::resolve(add_factory, ed_core, "?addFactory@FactoryManager@Common@@IEAAXPEAVFactory@2@@Z", category);
        ok &= dcs::resolve(remove_factory, ed_core, "?removeFactory@FactoryManager@Common@@QEAAXPEAVFactory@2@@Z", category);
        ok &= dcs::resolve(construct_device, cockpit_base, "??0avLuaDevice@cockpit@@QEAA@XZ", category);
        ok &= dcs::resolve(destroy_device, cockpit_base, "??1avLuaDevice@cockpit@@UEAA@XZ", category);
        ok &= dcs::resolve(update_device, cockpit_base, "?update@avLuaDevice@cockpit@@UEAAXXZ", category);
        ok &= dcs::resolve(construct_indicator, cockpit_base, "??0ccIndicator@cockpit@@QEAA@XZ", category);
        ok &= dcs::resolve(destroy_indicator, cockpit_base, "??1ccIndicator@cockpit@@UEAA@XZ", category);
        ok &= dcs::resolve(initialize_indicator, cockpit_base, "?initialize@ccIndicator@cockpit@@UEAAXPEAVavDevice@2@EAEBV?$basic_string@D@ed@@@Z", category);
        ok &= dcs::resolve(get_context, cockpit_base, "?get_context@ccContextRelatedObject@cockpit@@QEBAPEAVccCockpitContext@2@XZ", category);
        ok &= dcs::resolve(set_parser_colored, cockpit_base, "?set_colored@ccIndicationRenderParser@cockpit@@QEAAX_N@Z", category);
        ok &= dcs::resolve(construct_platform, cockpit_base, "??0avTVSensor@cockpit@@QEAA@XZ", category);
        ok &= dcs::resolve(destroy_platform, cockpit_base, "??1avTVSensor@cockpit@@UEAA@XZ", category);
        ok &= dcs::resolve(set_platform_carrier, cockpit_base, "?set_carrier@avPlatform@cockpit@@UEAAXPEAVMovingObject@@@Z", category);
        ok &= dcs::resolve(set_platform_initial_position, cockpit_base, "?setPlatformInitialLocalPosition@avPlatform@cockpit@@UEAAXAEBV?$wPosition3@N@@@Z", category);
        ok &= dcs::resolve(update_platform, cockpit_base, "?update_platform_position@avPlatform@cockpit@@QEAAXXZ", category);
        ok &= dcs::resolve(fill_platform_camera, cockpit_base, "?fill_camera@avTVSensor@cockpit@@UEBAXAEAVCamera@Graphics@@@Z", category);
        ok &= dcs::resolve(get_platform_position, cockpit_base, "?getPlatformPosition@avPlatform@cockpit@@QEBAAEBV?$wPosition3@N@@XZ", category);
        ok &= dcs::resolve(initialize_sensor, cockpit_base, "?initialize@avTVSensor@cockpit@@UEAAXXZ", category);
        ok &= dcs::resolve(update_sensor, cockpit_base, "?update@avTVSensor@cockpit@@UEAAXN@Z", category);
        ok &= dcs::resolve(set_sensor_power, cockpit_base, "?setElecPower@avTVSensor@cockpit@@UEAAX_N@Z", category);
        get_flir_technique = import<GetFlirTechniqueFn>(cockpit_base, "?GET_FLIR_TECHNIQUE@cockpit@@YA?AW4TVScreenCondition@@XZ");
        // Parameter access goes through dcs::parameter_*.
        if (!cockpit_parameter_api().ready()) ok = false;
        return ok ? nullptr : "export missing";
    }
};
}

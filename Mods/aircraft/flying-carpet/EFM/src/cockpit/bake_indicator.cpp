// Classes: FlyingCarpet::ccBakeIndicator
/*
 * bake_indicator.cpp - renders a Lua indicator page into its render target.
 *
 * This class reports INDICATION_ONLY and draws the page over the whole active render
 * target, so DCS fills it. The page then appears in runtime
 * texture mfd(K - 1) for device_init.lua geometry target K; the cockpit livery maps
 * that texture onto the TV screen material.
 *
 * Lua counterpart: Cockpit/Scripts/Displays/TV/indicator/ (render target 1, mfd0).
 */

#include "cockpit/cockpit.h"
#include "dcs/cockpit_classes.h"

#include <cstdlib>
#include <cstring>
#include <mutex>

namespace flying_carpet::bake_indicator
{
namespace
{
using namespace dcs;
using namespace dcs::cockpit;

constexpr char LOG_CATEGORY[] = "FlyingCarpet.BakeIndicator";
constexpr char CLASS_NAME[] = "FlyingCarpet::ccBakeIndicator";
constexpr char INDICATOR_NAME[] = "class FlyingCarpet::ccBakeIndicator";
constexpr int INDICATION_ONLY = 6; // TVScreenCondition: indication without terrain/world.

// Viewport passed to ccIndicator::draw_to_viewport, in target pixels.
struct IndicatorViewport
{
    double x;
    double y;
    double width;
    double height;
};

using ActiveTargetSizeFn = int* (*)(int*); // osg::Vec2i returned through a hidden result pointer
using GetRenderPurposeFn = int (*)(const void*, bool);
using PushPurposeFn = void (*)(void*, int);
using PopPurposeFn = void (*)(void*);
using DrawToViewportFn = void (*)(void*, const IndicatorViewport*);
using DeletingDestructorFn = void* (*)(void*, unsigned int);

struct Api
{
    IdentifierConstructorFn construct_identifier{};
    AddIdentifierFn add_identifier{};
    RemoveIdentifierFn remove_identifier{};
    GetRegistryFn get_registry{};
    AddFactoryFn add_factory{};
    RemoveFactoryFn remove_factory{};
    BaseConstructorFn construct_indicator{};
    BaseDestructorFn destroy_indicator{};
    ActiveTargetSizeFn active_target_size{};
    GetRenderPurposeFn get_render_purpose{};
    PushPurposeFn push_purpose{};
    PopPurposeFn pop_purpose{};

    // nullptr when ready, else the reason.
    const char* resolve()
    {
        HMODULE ed_core = module(L"edCore.dll");
        HMODULE cockpit_base = module(L"CockpitBase.dll");
        if (!ed_core || !cockpit_base) return "CockpitBase.dll not loaded";

        bool ok = true;
        ok &= dcs::resolve(construct_identifier, ed_core, "??0Identifier@Common@@QEAA@PEBD@Z", LOG_CATEGORY);
        ok &= dcs::resolve(add_identifier, ed_core, "?addIdentifier@Factory@Common@@QEAAXAEBVIdentifier@2@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(remove_identifier, ed_core, "?removeIdentifier@Factory@Common@@QEAAXAEBVIdentifier@2@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(get_registry, ed_core, "?getRegistry@@YAXPEAPEAVFactoryManager@Common@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(add_factory, ed_core, "?addFactory@FactoryManager@Common@@IEAAXPEAVFactory@2@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(remove_factory, ed_core, "?removeFactory@FactoryManager@Common@@QEAAXPEAVFactory@2@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(construct_indicator, cockpit_base, "??0ccIndicator@cockpit@@QEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(destroy_indicator, cockpit_base, "??1ccIndicator@cockpit@@UEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(active_target_size, cockpit_base, "?active_target_size@MultiThreading@cockpit@@YA?AVVec2i@osg@@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(get_render_purpose, cockpit_base, "?get_render_purpose@ccIndicator@cockpit@@IEBAH_N@Z", LOG_CATEGORY);
        ok &= dcs::resolve(push_purpose, cockpit_base, "?push_purpose@ccIndicator@cockpit@@UEAAXH@Z", LOG_CATEGORY);
        ok &= dcs::resolve(pop_purpose, cockpit_base, "?pop_purpose@ccIndicator@cockpit@@UEAAXXZ", LOG_CATEGORY);
        return ok ? nullptr : "export missing";
    }
};

Api api{};
bool api_ready = false;
bool factory_registered = false;
Identifier indicator_identifier{};
IdentifierNode indicator_sentinel{};
std::once_flag indicator_vtable_once;
void* indicator_vtable[CC_INDICATOR_VTABLE_SLOTS + 1]{};
void** original_indicator_vptr = nullptr;

// Indicator ----------------------------------------------------------------------------

// Enables the target pass for this indicator.
int get_screen_condition(void* indicator)
{
    *at<int>(indicator, INDICATOR_SCREEN_CONDITION_OFFSET) = INDICATION_ONLY;
    return INDICATION_ONLY;
}

// Draws the page over the whole active render target.
void draw_to_render_target(void* indicator)
{
    int size[2]{};
    api.active_target_size(size);
    const IndicatorViewport viewport{0.0, 0.0, static_cast<double>(size[0]), static_cast<double>(size[1])};
    api.push_purpose(indicator, api.get_render_purpose(indicator, true));
    reinterpret_cast<DrawToViewportFn>(original_indicator_vptr[INDICATOR_DRAW_TO_VIEWPORT_SLOT])(indicator, &viewport);
    api.pop_purpose(indicator);
}

// DCS can delete the indicator through this virtual instead of the factory.
void* deleting_destructor(void* indicator, unsigned int flags)
{
    indicator_touch::detach(indicator);
    log(LOG_CATEGORY, "%s: destroyed", CLASS_NAME);
    return reinterpret_cast<DeletingDestructorFn>(original_indicator_vptr[INDICATOR_DELETING_DESTRUCTOR_SLOT])(indicator, flags);
}

// Per-class vtable copy (including the RTTI entry) with the overrides.
void install_indicator_vtable(void* indicator)
{
    auto** original = *at<void**>(indicator);
    std::call_once(indicator_vtable_once, [original]() {
        original_indicator_vptr = original;
        std::memcpy(indicator_vtable, original - 1, sizeof(indicator_vtable));
        indicator_vtable[INDICATOR_DELETING_DESTRUCTOR_SLOT + 1] = reinterpret_cast<void*>(&deleting_destructor);
        indicator_vtable[INDICATOR_DRAW_TO_RENDER_TARGET_SLOT + 1] = reinterpret_cast<void*>(&draw_to_render_target);
        indicator_vtable[INDICATOR_GET_SCREEN_CONDITION_SLOT + 1] = reinterpret_cast<void*>(&get_screen_condition);
    });
    *at<void**>(indicator) = &indicator_vtable[1];
}

// Factory ------------------------------------------------------------------------------

void* create_indicator(Factory*, const Identifier* identifier)
{
    if (!api_ready || !identifier) return nullptr;

    void* object = std::calloc(1, CC_INDICATOR_SIZE);
    if (!object)
    {
        log(LOG_CATEGORY, "%s: create failed: out of memory", CLASS_NAME);
        return nullptr;
    }

    try
    {
        api.construct_indicator(object);
        std::memcpy(at<std::uint8_t>(object, RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        install_indicator_vtable(object);
        indicator_touch::attach(object);
        log(LOG_CATEGORY, "%s: created", CLASS_NAME);
        return object;
    }
    catch (...)
    {
        log(LOG_CATEGORY, "%s: create failed: constructor threw", CLASS_NAME);
        std::free(object);
        return nullptr;
    }
}

void destroy_indicator(Factory*, void* object)
{
    if (!object) return;
    indicator_touch::detach(object);
    if (*at<void**>(object) == &indicator_vtable[1]) *at<void**>(object) = original_indicator_vptr;
    api.destroy_indicator(object);
    std::free(object);
    log(LOG_CATEGORY, "%s: destroyed", CLASS_NAME);
}

const FactoryVtable indicator_factory_vtable = {
    factory_final_release,
    factory_deleting_destructor,
    create_indicator,
    destroy_indicator,
};
Factory indicator_factory{&indicator_factory_vtable};
}

bool register_factory()
{
    if (factory_registered) return true;
    if (!api_ready)
    {
        const char* failure = api.resolve();
        api_ready = !failure;
        if (failure)
        {
            log(LOG_CATEGORY, "disabled: %s", failure);
            log(LOG_CATEGORY, "%s: factory registration failed: %s", CLASS_NAME, failure);
            return false;
        }
        log(LOG_CATEGORY, "ready");
    }

    api.construct_identifier(&indicator_identifier, INDICATOR_NAME);
    initialize_identifier_list(indicator_factory, indicator_sentinel);
    api.add_identifier(&indicator_factory, &indicator_identifier);

    void* registry = nullptr;
    api.get_registry(&registry);
    if (!registry)
    {
        log(LOG_CATEGORY, "%s: factory registration failed: factory registry unavailable", CLASS_NAME);
        api.remove_identifier(&indicator_factory, &indicator_identifier);
        return false;
    }

    api.add_factory(registry, &indicator_factory);
    factory_registered = true;
    log(LOG_CATEGORY, "%s: factory registered", CLASS_NAME);
    return true;
}

void unregister_factory()
{
    if (!factory_registered || !api_ready) return;

    void* registry = nullptr;
    api.get_registry(&registry);
    if (registry) api.remove_factory(registry, &indicator_factory);
    api.remove_identifier(&indicator_factory, &indicator_identifier);
    factory_registered = false;
    log(LOG_CATEGORY, "%s: factory unregistered", CLASS_NAME);
}
}

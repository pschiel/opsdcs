// Classes: KITT::ccBakeIndicator
/*
 * bake_indicator.cpp - renders a Lua indicator page into its render target.
 *
 * This class reports INDICATION_ONLY and draws the page over the whole active render
 * target, so DCS fills it. The page then appears in runtime
 * texture mfd(K - 1) for device_init.lua geometry target K; the liveries map
 * that texture onto the TV screen material.
 *
 * Lua counterpart: Cockpit/Scripts/Displays/TV/ (left TV: render target 1, mfd0; right TV: target 2, mfd1).
 * Ported from Mods/aircraft/flying-carpet/EFM/src/cockpit/bake_indicator.cpp, without the touch input.
 *
 * Camera pictures: a page element named tv_camera_<n> draws the render target of TV camera n with DCS's MFD material
 * ("render_target_<K>", tv.camera in Displays/TV/TV_helpers.lua). That material takes color or black and white,
 * negative, brightness and contrast from the element on every draw; without them it shows a washed-out gray. Every
 * frame, the indicator gives these elements the camera's parameters: KITT_CAM<n>_COLOR (1 = color, 0 = black and
 * white), _INVERT (1 = negative), _BRIGHTNESS and _CONTRAST (0..1, 0.5 = unchanged;
 * Sensors/Camera/device/Camera<n>.lua).
 */

#include "cockpit/cockpit.h"
#include "dcs/cockpit_classes.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>

namespace kitt::bake_indicator
{
namespace
{
using namespace dcs;
using namespace dcs::cockpit;

constexpr char LOG_CATEGORY[] = "KITT.BakeIndicator";
constexpr char CLASS_NAME[] = "KITT::ccBakeIndicator";
constexpr char INDICATOR_NAME[] = "class KITT::ccBakeIndicator";
constexpr int INDICATION_ONLY = 6; // TVScreenCondition: indication without terrain/world.

// Pages and elements of a ccIndicator: *(indicator + PAGES) points to the vector of its pages (begin, end); each page
// has the vector of its elements at ELEMENTS (begin, end)
constexpr std::size_t INDICATOR_PAGES_OFFSET = 0x68;
constexpr std::size_t PAGE_ELEMENTS_OFFSET = 0x50;
constexpr std::size_t MAX_ELEMENTS = 20000; // a sanity limit while scanning
constexpr int CAMERAS = 3;
constexpr int ELEMENTS_PER_CAMERA = 4;

// Viewport passed to ccIndicator::draw_to_viewport, in target pixels.
struct IndicatorViewport
{
    double x;
    double y;
    double width;
    double height;
};

// ed::basic_string<char> (MSVC layout): 16 bytes of text or a pointer, then the size and the capacity
struct EdString
{
    union {
        char text[16];
        const char* pointer;
    };
    std::size_t size;
    std::size_t capacity;
    const char* c_str() const { return capacity > 15 ? pointer : text; }
};

using ActiveTargetSizeFn = int* (*)(int*); // osg::Vec2i returned through a hidden result pointer
using GetRenderPurposeFn = int (*)(const void*, bool);
using PushPurposeFn = void (*)(void*, int);
using PopPurposeFn = void (*)(void*);
using DrawToViewportFn = void (*)(void*, const IndicatorViewport*);
using DeletingDestructorFn = void* (*)(void*, unsigned int);
using GetNameFn = const EdString* (*)(const void*);
using SetMfdParamsFn = void (*)(void*, bool, bool, float, float, float); // colored, inverted, brightness, contrast, -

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
    GetNameFn get_name{};
    SetMfdParamsFn set_mfd_params{};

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
        ok &= dcs::resolve(get_name, cockpit_base, "?getName@ceSimple@cockpit@@UEBAAEBV?$basic_string@D@ed@@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(set_mfd_params, cockpit_base, "?set_custom_mfd_material_params@ceSimple@cockpit@@QEAAX_N0MMM@Z",
                           LOG_CATEGORY);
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

// Camera pictures ----------------------------------------------------------------------

// The picture parameters of one camera (Sensors/Camera/device/Camera<n>.lua)
struct CameraParams
{
    Param color, invert, brightness, contrast;
};
const CameraParams camera_params[CAMERAS] = {
    {Param{"KITT_CAM1_COLOR"}, Param{"KITT_CAM1_INVERT"}, Param{"KITT_CAM1_BRIGHTNESS"}, Param{"KITT_CAM1_CONTRAST"}},
    {Param{"KITT_CAM2_COLOR"}, Param{"KITT_CAM2_INVERT"}, Param{"KITT_CAM2_BRIGHTNESS"}, Param{"KITT_CAM2_CONTRAST"}},
    {Param{"KITT_CAM3_COLOR"}, Param{"KITT_CAM3_INVERT"}, Param{"KITT_CAM3_BRIGHTNESS"}, Param{"KITT_CAM3_CONTRAST"}},
};

// Extra state after each indicator: its camera picture elements, found once on its first draw
struct Extension
{
    bool scanned;
    void* cameras[CAMERAS][ELEMENTS_PER_CAMERA];
    int counts[CAMERAS];
};

Extension* extension(void* indicator) { return at<Extension>(indicator, CC_INDICATOR_SIZE); }

// Finds the elements named tv_camera_<n> on the indicator's pages
void scan_cameras(void* indicator)
{
    Extension* state = extension(indicator);
    state->scanned = true;
    void** pages = *at<void**>(indicator, INDICATOR_PAGES_OFFSET);
    if (!pages) return;
    char names[CAMERAS][16];
    for (int n = 0; n < CAMERAS; ++n) std::snprintf(names[n], sizeof(names[n]), "tv_camera_%d", n + 1);
    int found = 0;
    for (void** page = static_cast<void**>(pages[0]); page && page != pages[1]; ++page) {
        void** begin = *at<void**>(*page, PAGE_ELEMENTS_OFFSET);
        void** end = *at<void**>(*page, PAGE_ELEMENTS_OFFSET + 8);
        if (!begin || end < begin || static_cast<std::size_t>(end - begin) > MAX_ELEMENTS) continue;
        for (void** element = begin; element != end; ++element) {
            if (!*element) continue;
            const EdString* name = api.get_name(*element);
            if (!name || name->size >= 16) continue;
            for (int n = 0; n < CAMERAS; ++n) {
                if (std::strcmp(name->c_str(), names[n]) == 0 && state->counts[n] < ELEMENTS_PER_CAMERA) {
                    state->cameras[n][state->counts[n]++] = *element;
                    ++found;
                }
            }
        }
    }
    log(LOG_CATEGORY, "%s: %d camera picture elements", CLASS_NAME, found);
}

// Every frame: the camera parameters into their picture elements
void apply_cameras(void* indicator)
{
    Extension* state = extension(indicator);
    if (!state->scanned) scan_cameras(indicator);
    for (int n = 0; n < CAMERAS; ++n) {
        const CameraParams& p = camera_params[n];
        const bool color = p.color.get(1.0) > 0.5;
        const bool invert = p.invert.get(0.0) > 0.5;
        const float brightness = static_cast<float>(p.brightness.get(0.5));
        const float contrast = static_cast<float>(p.contrast.get(0.5));
        for (int i = 0; i < state->counts[n]; ++i) api.set_mfd_params(state->cameras[n][i], color, invert, brightness, contrast, 0.0f);
    }
}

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
    apply_cameras(indicator);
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

    void* object = std::calloc(1, CC_INDICATOR_SIZE + sizeof(Extension));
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

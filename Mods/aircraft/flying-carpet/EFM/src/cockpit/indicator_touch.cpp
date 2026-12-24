/*
 * indicator_touch.cpp - mouse clicks on the TV screen indicator, published as cockpit
 * parameters. bake_indicator.cpp attaches it to each ccBakeIndicator.
 *
 * Parameters:
 *   TOUCH_X, TOUCH_Y   hit point, -1..1 across the screen (right, up)
 *   TOUCH_BUTTON       gui::MouseButton value of the click
 *   TOUCH_COUNT        incremented after the others on every hit
 * Lua counterpart: Cockpit/Scripts/Systems/Atari.lua.
 *
 * The cursor ray is intersected with the indicator's plane (local X = 0). Desktop
 * only: clicks are ignored while a headset is active.
 */

#include "cockpit/cockpit.h"
#include "dcs/cockpit_classes.h"

namespace flying_carpet::indicator_touch
{
namespace
{
using namespace dcs;

constexpr char LOG_CATEGORY[] = "FlyingCarpet.IndicatorTouch";
constexpr std::size_t VISUALIZER_CURSOR_RAY_SLOT = 22; // smSceneManager: cursor pixel -> ray

// Height of the visible picture's centre above the indicator origin, in metres.
constexpr double SCREEN_CENTER_HEIGHT = 0.0225;

// wPosition3<float>: rotation rows at +0x00/+0x10/+0x20, translation at +0x30.
struct Position
{
    float m[16];
};

// Cursor ray relative to the camera. Larger than the two vectors in case the producer writes more.
struct CursorRay
{
    double origin[3];
    double direction[3];
    double reserved[10];
};

struct Listener
{
    const void* const* vtable;
    void* indicator;
};

using GetContextFn = void* (*)(void*);
using RenderPositionFn = Position* (*)(void*, Position*);
using HalfSizeFn = float (*)(const void*);
using GetGuiFn = void* (*)();
using GuiListenerFn = void (*)(void*, Listener*);
using IsHmdActiveFn = bool (*)();
using GetInitPosFn = const Position* (*)(void*);
using CursorRayFn = bool (*)(void*, float, float, CursorRay*);

struct Api
{
    GetContextFn get_context{};
    RenderPositionFn render_position{};
    HalfSizeFn half_width{};
    HalfSizeFn half_height{};
    GetGuiFn get_gui{};
    GuiListenerFn add_listener{};
    GuiListenerFn remove_listener{};
    IsHmdActiveFn is_hmd_active{};
    void*** visualizer{};

    // nullptr when ready, else the reason; modules_loaded false means retry later.
    const char* resolve(bool& modules_loaded)
    {
        HMODULE cockpit_base = module(L"CockpitBase.dll");
        HMODULE dxgui = module(L"dxgui.dll");
        HMODULE visualizer_dll = module(L"Visualizer.dll");
        HMODULE inter = module(L"Inter.dll");
        modules_loaded = cockpit_base && dxgui && visualizer_dll && inter;
        if (!modules_loaded) return "CockpitBase.dll, dxgui.dll, Visualizer.dll or Inter.dll not loaded";

        bool ok = true;
        ok &= dcs::resolve(get_context, cockpit_base, "?get_context@ccContextRelatedObject@cockpit@@QEBAPEAVccCockpitContext@2@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(render_position, cockpit_base, "?get_cockpit_render_position@ccCockpitContext@cockpit@@QEAA?AV?$wPosition3@M@@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(half_width, cockpit_base, "?GetHalfWidth@ccIndicator@cockpit@@QEBAMXZ", LOG_CATEGORY);
        ok &= dcs::resolve(half_height, cockpit_base, "?GetHalfHeight@ccIndicator@cockpit@@QEBAMXZ", LOG_CATEGORY);
        ok &= dcs::resolve(get_gui, dxgui, "?get@GUI@gui@@SAPEAV12@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(add_listener, dxgui, "?addMouseListener@GUI@gui@@QEAAXPEAVMouseListener@12@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(remove_listener, dxgui, "?removeMouseListener@GUI@gui@@QEAAXPEAVMouseListener@12@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(is_hmd_active, visualizer_dll, "?isActive@HMD@@SA_NXZ", LOG_CATEGORY);
        ok &= dcs::resolve(visualizer, inter, "?visualizer@@3PEAVsmSceneManager@@EA", LOG_CATEGORY);
        return ok ? nullptr : "export missing";
    }
};

Api api{};
enum class ApiState { Unresolved, Ready, Disabled };
ApiState api_state = ApiState::Unresolved;
bool waiting_logged = false;
Listener listener{};
int touch_count = 0;

// Resolves once the modules are loaded; logs ready or disabled once.
bool api_ready()
{
    if (api_state != ApiState::Unresolved) return api_state == ApiState::Ready;
    bool modules_loaded = false;
    const char* failure = api.resolve(modules_loaded);
    if (!modules_loaded)
    {
        if (!waiting_logged) log(LOG_CATEGORY, "disabled: %s", failure);
        waiting_logged = true;
        return false;
    }
    api_state = failure ? ApiState::Disabled : ApiState::Ready;
    if (failure) log(LOG_CATEGORY, "disabled: %s", failure);
    else log(LOG_CATEGORY, "ready");
    return !failure;
}

void set_parameter(const char* name, double value)
{
    set_parameter_number(parameter_handle(name), value);
}

// Camera-relative point -> cockpit space -> indicator space.
void to_indicator(const double point[3], const Position& cockpit, const Position& indicator, double out[3])
{
    float cockpit_local[3];
    const float dx = static_cast<float>(point[0]) - cockpit.m[12];
    const float dy = static_cast<float>(point[1]) - cockpit.m[13];
    const float dz = static_cast<float>(point[2]) - cockpit.m[14];
    for (int row = 0; row < 3; ++row)
    {
        const float* r = &cockpit.m[row * 4];
        cockpit_local[row] = r[0] * dx + r[1] * dy + r[2] * dz - indicator.m[12 + row];
    }
    for (int row = 0; row < 3; ++row)
    {
        const float* r = &indicator.m[row * 4];
        out[row] = r[0] * cockpit_local[0] + r[1] * cockpit_local[1] + r[2] * cockpit_local[2];
    }
}

void on_mouse_down(Listener* self, int x, int y, int button)
{
    if (api.is_hmd_active()) return;

    void* scene = *api.visualizer;
    if (!scene) return;
    auto cursor_ray = vcall<CursorRayFn>(scene, VISUALIZER_CURSOR_RAY_SLOT);
    CursorRay ray{};
    if (!cursor_ray(scene, static_cast<float>(x), static_cast<float>(y), &ray)) return;

    void* indicator = self->indicator;
    Position cockpit;
    api.render_position(api.get_context(indicator), &cockpit);
    auto get_initpos = vcall<GetInitPosFn>(indicator, dcs::cockpit::INDICATOR_GET_INITPOS_SLOT);
    const Position& placement = *get_initpos(indicator);

    const double end_point[3] = {
        ray.origin[0] + ray.direction[0], ray.origin[1] + ray.direction[1], ray.origin[2] + ray.direction[2]};
    double start[3], end[3];
    to_indicator(ray.origin, cockpit, placement, start);
    to_indicator(end_point, cockpit, placement, end);

    const double slope = end[0] - start[0];
    if (slope == 0.0) return;
    const double t = -start[0] / slope;
    const double vertical = start[1] + (end[1] - start[1]) * t - SCREEN_CENTER_HEIGHT;
    const double horizontal = start[2] + (end[2] - start[2]) * t;
    const float half_width = api.half_width(indicator);
    const float half_height = api.half_height(indicator);
    const bool hit = t > 0.0 && half_width > 0.0f && half_height > 0.0f &&
        horizontal >= -half_width && horizontal <= half_width &&
        vertical >= -half_height && vertical <= half_height;

    log(LOG_CATEGORY, "pixel %d,%d button %d t %.3f local %.4f,%.4f half %.4f,%.4f %s",
        x, y, button, t, horizontal, vertical, half_width, half_height, hit ? "hit" : "miss");
    if (!hit) return;

    // Indicator local Z points to the screen's left.
    set_parameter("TOUCH_X", -horizontal / half_width);
    set_parameter("TOUCH_Y", vertical / half_height);
    set_parameter("TOUCH_BUTTON", button);
    set_parameter("TOUCH_COUNT", ++touch_count);
}

void* listener_deleting_destructor(Listener* self, unsigned int)
{
    return self;
}

void on_mouse_move(Listener*, int, int)
{
}

void on_mouse_button(Listener*, int, int, int)
{
}

// gui::GUI::MouseListener virtuals: destructor, move, down, up, wheel, double click.
const void* const listener_vtable[] = {
    reinterpret_cast<const void*>(&listener_deleting_destructor),
    reinterpret_cast<const void*>(&on_mouse_move),
    reinterpret_cast<const void*>(&on_mouse_down),
    reinterpret_cast<const void*>(&on_mouse_button),
    reinterpret_cast<const void*>(&on_mouse_button),
    reinterpret_cast<const void*>(&on_mouse_button),
};
}

void attach(void* indicator)
{
    void* gui = api_ready() ? api.get_gui() : nullptr;
    if (!gui)
    {
        log(LOG_CATEGORY, "unavailable");
        return;
    }
    if (listener.indicator) api.remove_listener(gui, &listener);
    listener.vtable = listener_vtable;
    listener.indicator = indicator;
    api.add_listener(gui, &listener);
    log(LOG_CATEGORY, "listener added");
}

void detach(void* indicator)
{
    if (api_state != ApiState::Ready || listener.indicator != indicator) return;
    void* gui = api.get_gui();
    if (gui) api.remove_listener(gui, &listener);
    listener.indicator = nullptr;
}
}

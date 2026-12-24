/*
 * sound/sounder.cpp - KITT: own values and events for the Lua sounder, see sounder.h.
 */

#include "sound/sounder.h"

#include "dcs/cockpit_classes.h"
#include "dcs/dcs.h"

namespace kitt::sounder
{
namespace
{
constexpr const char* LOG_CATEGORY = "KITT.Sounder";

// ed_api.dll: the sounder interface (ed::ISounderAPI). The vtable slots below depend on the DCS version.
using ApiFn = void* (*)();
using BindFn = void* (*)(void* api, const char* name);
using SetParamFn = bool (*)(void* api, void* sounder, void* param, double value);
using SendEventFn = bool (*)(void* api, void* sounder, void* event, std::size_t count, const double* args);
constexpr std::size_t BIND_PARAM = 3, SET_PARAM = 4, BIND_EVENT = 5, SEND_EVENT = 6;

// The player's aircraft: the first cockpit context with a carrier (CockpitBase.dll ccCockpitContext::contexts_ptr);
// its sounder: WorldGeneral.dll MovingObject::getSounderRef()
constexpr std::size_t COCKPIT_CONTEXTS = 3;
using SounderRefFn = void** (*)(void* moving_object);

void* api = nullptr;
void* const* cockpit_contexts = nullptr;
SounderRefFn sounder_ref = nullptr;
bool resolved = false, ready = false;
void* sounder = nullptr; // of the player's aircraft, nullptr until found

void resolve()
{
    resolved = true;
    const auto get = dcs::import<ApiFn>(dcs::module(L"ed_api.dll"), "ED_SounderAPI_v1");
    api = get ? get() : nullptr;
    if (!api) dcs::log(LOG_CATEGORY, "export missing: ED_SounderAPI_v1");
    bool ok = api != nullptr;
    ok &= dcs::resolve(cockpit_contexts, dcs::module(L"CockpitBase.dll"),
                       "?contexts_ptr@ccCockpitContext@cockpit@@0PAPEAV12@A", LOG_CATEGORY);
    ok &= dcs::resolve(sounder_ref, dcs::module(L"WorldGeneral.dll"),
                       "?getSounderRef@MovingObject@@QEAAAEAVSounderRef@ed@@XZ", LOG_CATEGORY);
    ready = ok;
    dcs::log(LOG_CATEGORY, ok ? "ready" : "disabled: exports missing");
}

void* find_carrier()
{
    __try {
        for (std::size_t i = 0; i < COCKPIT_CONTEXTS; ++i) {
            void* context = cockpit_contexts[i];
            void* link = context ? *dcs::at<void*>(context, dcs::cockpit::CONTEXT_CARRIER_LINK_OFFSET) : nullptr;
            if (link) return dcs::at<std::uint8_t>(link) - dcs::cockpit::CARRIER_LINK_BASE_OFFSET;
        }
    } __except (EXCEPTION_EXECUTE_HANDLER) {
    }
    return nullptr;
}

void* carrier_sounder(void* carrier)
{
    __try {
        void** ref = sounder_ref(carrier);
        return ref ? *ref : nullptr;
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        return nullptr;
    }
}
}

void reset() { sounder = nullptr; }

void update()
{
    if (!resolved) resolve();
    if (!ready || sounder) return;
    void* carrier = find_carrier();
    sounder = carrier ? carrier_sounder(carrier) : nullptr;
    if (sounder) dcs::log(LOG_CATEGORY, "sounder found");
}

void Value::set(double value) const
{
    if (!sounder) return;
    if (!handle_) handle_ = dcs::vcall<BindFn>(api, BIND_PARAM)(api, name_);
    if (handle_) dcs::vcall<SetParamFn>(api, SET_PARAM)(api, sounder, handle_, value);
}

void Event::send(const double* args, std::size_t count) const
{
    if (!sounder) return;
    if (!handle_) handle_ = dcs::vcall<BindFn>(api, BIND_EVENT)(api, name_);
    if (handle_) dcs::vcall<SendEventFn>(api, SEND_EVENT)(api, sounder, handle_, count, args);
}
}

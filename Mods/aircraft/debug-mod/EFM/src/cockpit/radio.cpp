/*
 * cockpit/radio.cpp - radio setup that cockpit Lua cannot do (CockpitBase exports):
 * - Wire each radio's power input to a DC bus of avSimpleElectricSystem (once per spawn):
 *   avUHF_ARC_164::connect_electric / avVHF_ARC_186::connect_electric.
 * - Radio power switch: avBaseRadio::setElecPower follows the radio's cockpit parameter
 *   (DEBUG_MOD_<UHF1|UHF2|UHF_GUARD|VHF_AM|VHF_FM>_POWER). DCS switches the radio's
 *   communicator on only while the radio has bus power and its switch is on.
 * - Transmit selector: avCommunicator::setAsCurrent on the radio named by DEBUG_MOD_RADIO_SELECT
 *   (device ID). One communicator is current per cockpit.
 * - Push-to-talk (1591/1592): avIntercom::pushToTalk (opens the radio menu; required airborne with
 *   Easy Comms off). The pending transmit selection is applied first.
 * - Ground-crew wire: the intercom's telephone (HumanRadiosKeeper::telephone), line and microphone
 *   together, is on while DEBUG_MOD_POWER_BUS is powered and the DEBUG_MOD_GROUND_INTERCOM switch is on.
 *   The telephone is off by default; with it on, the ground crew hears the pilot with the canopy closed.
 *   Without it only an open canopy reaches the crew.
 *
 * Parameters: DEBUG_MOD_<radio>_POWER, DEBUG_MOD_RADIO_SELECT, DEBUG_MOD_POWER_BUS,
 * DEBUG_MOD_GROUND_INTERCOM.
 * Lua: Systems/Electrics.lua (buses), Radio/UHF_Radio.lua and
 * Radio/VHF_Radio.lua (GUI, start frequency), Radio/Intercom.lua, Systems/Front_Panel.lua
 * (power switches, transmit selector and ground intercom parameters). Device IDs: devices.lua.
 */

#include "cockpit/cockpit.h"

#include "dcs/dcs.h"

#include <cmath>

namespace debug_mod::radio
{
namespace
{
constexpr char LOG_CATEGORY[] = "DebugMod.Radio";

// Layout ---------------------------------------------------------------------------------

constexpr unsigned ELECTRIC_DEVICE_ID = 2;
constexpr unsigned INTERCOM_DEVICE_ID = 3;
// Offset of the radio's power component; each radio checks it against its class's exported vtable
// before use (depends on the DCS version).
constexpr std::size_t RADIO_ELECTRIC_OFFSET = 0xb8;
// Fallback when the HumanRadiosKeeper::telephone export is missing: avIntercom's embedded avTelephone.
constexpr std::size_t INTERCOM_TELEPHONE_OFFSET = 0xa0;

// Imports --------------------------------------------------------------------------------

using ConnectFn = void (*)(void*, void*); // <class>::connect_electric(EagleFM::Elec::ItemBase&)

enum RadioClass { UHF_ARC_164, VHF_ARC_186, RADIO_CLASS_COUNT };

struct RadioClassExports
{
    const char* connect_name;
    const char* vtable_name; // <class> avBasicElectric vtable (data export)
};

constexpr RadioClassExports radio_class_exports[RADIO_CLASS_COUNT] = {
    { "?connect_electric@avUHF_ARC_164@cockpit@@IEAAXAEAVItemBase@Elec@EagleFM@@@Z",
      "??_7avUHF_ARC_164@cockpit@@6BavBasicElectric@1@@" },
    { "?connect_electric@avVHF_ARC_186@cockpit@@IEAAXAEAVItemBase@Elec@EagleFM@@@Z",
      "??_7avVHF_ARC_186@cockpit@@6BavBasicElectric@1@@" },
};

struct Api
{
    HMODULE module = nullptr;
    void* (*context)() = nullptr;
    void* (*device)(void*, unsigned) = nullptr;
    void* (*get_dc_bus)(void*, int) = nullptr;
    void* (*get_communicator)(void*) = nullptr;
    void (*set_as_current)(void*) = nullptr;
    // Per radio class; a radio with a missing export is skipped.
    ConnectFn connect[RADIO_CLASS_COUNT] = {};
    const void* vtable[RADIO_CLASS_COUNT] = {};
    // Optional features.
    void** keeper_telephone = nullptr; // HumanRadiosKeeper::telephone; fallback intercom+0xa0
    void (*telephone_on_off)(void*, bool) = nullptr;
    void (*microphone_on_off)(void*, bool) = nullptr;
    void (*push_to_talk)(void*, bool) = nullptr;

    bool ok() const { return context && device && get_dc_bus && get_communicator && set_as_current; }
};

// Resolved once CockpitBase.dll is loaded; nullptr until then and when a required export is missing.
const Api* api()
{
    static Api a;
    static bool ok = false;
    if (!a.module) {
        HMODULE module = dcs::module(L"CockpitBase.dll");
        if (!module) return nullptr;
        a.module = module;
        dcs::resolve(a.context, module, "?binding_context@cockpit@@YAPEAVccCockpitContext@1@XZ", LOG_CATEGORY);
        dcs::resolve(a.device, module, "?get_wide_device@ccCockpitContext@cockpit@@QEAAPEAVavDevice@2@I@Z", LOG_CATEGORY);
        dcs::resolve(a.get_dc_bus, module, "?getDCbus@avSimpleElectricSystem@cockpit@@QEAAAEAVWire@Elec@EagleFM@@H@Z", LOG_CATEGORY);
        dcs::resolve(a.get_communicator, module, "?getCommunicator@avBaseRadio@cockpit@@QEAAAEAVavCommunicator@2@XZ", LOG_CATEGORY);
        dcs::resolve(a.set_as_current, module, "?setAsCurrent@avCommunicator@cockpit@@QEAAXXZ", LOG_CATEGORY);
        for (int c = 0; c < RADIO_CLASS_COUNT; ++c) {
            dcs::resolve(a.connect[c], module, radio_class_exports[c].connect_name, LOG_CATEGORY);
            dcs::resolve(a.vtable[c], module, radio_class_exports[c].vtable_name, LOG_CATEGORY);
        }
        dcs::resolve(a.keeper_telephone, module, "?telephone@HumanRadiosKeeper@cockpit@@0PEAVavTelephone@2@EA", LOG_CATEGORY);
        dcs::resolve(a.telephone_on_off, module, "?setOnOff@avTelephone@cockpit@@QEAAX_N@Z", LOG_CATEGORY);
        dcs::resolve(a.microphone_on_off, module, "?setMicrophoneOnOff@avTelephone@cockpit@@QEAAX_N@Z", LOG_CATEGORY);
        dcs::resolve(a.push_to_talk, module, "?pushToTalk@avIntercom@cockpit@@IEAAX_N@Z", LOG_CATEGORY);
        ok = a.ok();
        dcs::log(LOG_CATEGORY, ok ? "ready" : "disabled: CockpitBase exports missing");
    }
    return ok ? &a : nullptr;
}

// Radios ---------------------------------------------------------------------------------

dcs::Param radio_select("DEBUG_MOD_RADIO_SELECT");
dcs::Param power_bus("DEBUG_MOD_POWER_BUS");
dcs::Param ground_intercom("DEBUG_MOD_GROUND_INTERCOM");

struct Radio
{
    const char* name;
    unsigned device_id;      // devices.lua
    RadioClass radio_class;
    dcs::Param power_param;  // 0/1
    int dc_bus;              // avSimpleElectricSystem::getDCbus index
    // Runtime state, cleared by reset().
    int state;               // 0 unchecked, 1 ready, -1 unusable (logged once)
    int power;               // last applied switch state: -1 unknown, 0 off, 1 on
};

Radio radios[] = {
    { "UHF1", 4, UHF_ARC_164, dcs::Param("DEBUG_MOD_UHF1_POWER"), 2, 0, -1 },
    { "UHF2", 21, UHF_ARC_164, dcs::Param("DEBUG_MOD_UHF2_POWER"), 2, 0, -1 },
    { "UHF G", 24, UHF_ARC_164, dcs::Param("DEBUG_MOD_UHF_GUARD_POWER"), 2, 0, -1 },
    { "VHF AM", 22, VHF_ARC_186, dcs::Param("DEBUG_MOD_VHF_AM_POWER"), 2, 0, -1 },
    { "VHF FM", 23, VHF_ARC_186, dcs::Param("DEBUG_MOD_VHF_FM_POWER"), 2, 0, -1 },
};

int selected_radio = -1; // last applied transmit radio device ID
int wire_powered = -1;   // last applied ground-crew wire state

// Numeric parameter value; false while the parameter is unavailable.
bool read_param(const dcs::Param& param, double& value)
{
    value = param.get(NAN);
    return !std::isnan(value);
}

void set_radio_power(void* radio, bool on)
{
    void* electric = dcs::at<std::uint8_t>(radio, RADIO_ELECTRIC_OFFSET);
    dcs::vcall<void (*)(void*, bool)>(electric, 0)(electric, on);
}

// Once per spawn: check the power-component vtable, then wire the radio to its DC bus.
void prepare_radio(const Api& a, Radio& r, void* radio, void* electric)
{
    const void* expected = a.vtable[r.radio_class];
    const void* actual = *dcs::at<const void*>(radio, RADIO_ELECTRIC_OFFSET);
    const ConnectFn connect = a.connect[r.radio_class];
    if (!expected || actual != expected || !connect) {
        r.state = -1;
        dcs::log(LOG_CATEGORY, "%s (device %u): %s; radio not powered", r.name, r.device_id,
                 !connect ? "connect_electric export missing" : "power component check failed");
        return;
    }
    void* bus = a.get_dc_bus(electric, r.dc_bus);
    if (!bus) return; // retry next update
    connect(radio, bus);
    r.state = 1;
    dcs::log(LOG_CATEGORY, "%s (device %u) wired to DC bus %d", r.name, r.device_id, r.dc_bus);
}

// Transmit selector: make the selected radio's communicator current when the selection changed.
void apply_selection(const Api& a, void* cockpit)
{
    double value = 0.0;
    if (!read_param(radio_select, value)) return;
    const int id = static_cast<int>(value + 0.5);
    if (id <= 0 || id == selected_radio) return;
    void* target = a.device(cockpit, static_cast<unsigned>(id));
    void* communicator = target ? a.get_communicator(target) : nullptr;
    if (!communicator) return;
    a.set_as_current(communicator);
    selected_radio = id;
    dcs::log(LOG_CATEGORY, "transmit radio=%d", id);
}

void push_to_talk(bool pressed)
{
    const Api* a = api();
    if (!a || !a->push_to_talk) return;
    void* cockpit = a->context();
    if (!cockpit) return;
    if (pressed) apply_selection(*a, cockpit);
    void* intercom = a->device(cockpit, INTERCOM_DEVICE_ID);
    if (intercom) a->push_to_talk(intercom, pressed);
}
}

// Entry points ---------------------------------------------------------------------------

void reset()
{
    for (Radio& r : radios) { r.state = 0; r.power = -1; }
    selected_radio = -1;
    wire_powered = -1;
}

void update()
{
    const Api* a = api();
    if (!a) return;
    void* cockpit = a->context();
    if (!cockpit) return;
    void* electric = a->device(cockpit, ELECTRIC_DEVICE_ID);
    if (!electric) return;

    // Radios: wiring once per spawn, then the power switch.
    double value = 0.0;
    for (Radio& r : radios) {
        if (r.state < 0) continue;
        void* radio = a->device(cockpit, r.device_id);
        if (!radio) continue;
        if (r.state == 0) prepare_radio(*a, r, radio, electric);
        if (r.state != 1 || !read_param(r.power_param, value)) continue;
        const int on = value > 0.5 ? 1 : 0;
        if (on == r.power) continue;
        set_radio_power(radio, on != 0);
        r.power = on;
        dcs::log(LOG_CATEGORY, "%s power switch=%d", r.name, on);
    }

    // Ground-crew wire: telephone and microphone follow the DC bus and the ground intercom switch.
    double switch_value = 0.0;
    if (a->telephone_on_off && a->microphone_on_off && read_param(power_bus, value)
        && read_param(ground_intercom, switch_value)) {
        void* telephone = a->keeper_telephone ? *a->keeper_telephone : nullptr;
        const bool from_keeper = telephone != nullptr;
        if (!telephone) {
            void* intercom = a->device(cockpit, INTERCOM_DEVICE_ID);
            if (intercom) telephone = dcs::at<std::uint8_t>(intercom, INTERCOM_TELEPHONE_OFFSET);
        }
        const int powered = value > 0.0 && switch_value > 0.5 ? 1 : 0;
        if (telephone && powered != wire_powered) {
            a->telephone_on_off(telephone, powered != 0);
            a->microphone_on_off(telephone, powered != 0);
            wire_powered = powered;
            dcs::log(LOG_CATEGORY, "ground-crew wire=%d (telephone from %s)",
                     powered, from_keeper ? "HumanRadiosKeeper" : "intercom");
        }
    }

    apply_selection(*a, cockpit);
}

bool command(int command, float)
{
    switch (command) {
    case 1591: push_to_talk(true); return true;
    case 1592: push_to_talk(false); return true;
    default: return false;
    }
}
}

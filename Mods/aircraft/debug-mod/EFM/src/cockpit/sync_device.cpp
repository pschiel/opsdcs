// Classes: DebugMod::avSyncDevice
/*
 * cockpit/sync_device.cpp - DebugMod::avSyncDevice: an avLuaDevice with a cockpit::avSyncable that
 * shares cockpit state between the crew clients of one aircraft (multicrew).
 *
 * C++ (network, timing):
 * - Sends and receives listed commands (messages) and parameters (values); avSyncable sends a
 *   snapshot of all values to a joining crew member.
 * - Writes every synced parameter once per update (gauges extrapolate between writes).
 * - Publishes SYNC_FM_MASTER (1 on the client with aircraft control).
 * - Does not send a command when the script set SYNC_SUPPRESS.
 * Parameters: SYNC_CONFIG ("c:<cmd>,...|p:<param>,<min>,<max>,<resolution>|..."), SYNC_SUPPRESS,
 * SYNC_FM_MASTER, and every listed parameter.
 * Lua (Cockpit/Scripts/Common/sync.lua, Systems/Sync.lua, cockpit logic):
 * - Declares what is shared in SYNC_CONFIG.
 * - Runs commands on the target device, moves switches, filters the switch echo, replays
 *   commands for a late joiner, writes owned values.
 *
 * Experimental: object size, vtable slots and avSyncable ABI are current-build values.
 */

#include "cockpit/cockpit.h"

#include "dcs/cockpit_classes.h"
#include "dcs/dcs.h"

#include <cstdlib>
#include <cstring>
#include <functional>
#include <mutex>
#include <string>
#include <vector>

namespace debug_mod::sync_device
{
namespace
{
constexpr char LOG_CATEGORY[] = "DebugMod.Sync";

// Layout ---------------------------------------------------------------------------------

// Registry key: RTTI-style type name; device_init.lua uses it without the "class " prefix.
constexpr char DEVICE_NAME[] = "class DebugMod::avSyncDevice";
constexpr char CLASS_NAME[] = "DebugMod::avSyncDevice";
constexpr char CONFIG_PARAM[] = "SYNC_CONFIG";
constexpr char SUPPRESS_PARAM[] = "SYNC_SUPPRESS";   // script sets 1 in SetCommand: run locally, do not send
constexpr char FM_MASTER_PARAM[] = "SYNC_FM_MASTER"; // 1 on the client that has aircraft control
constexpr std::uint16_t MESSAGE_COMMAND = 1;

// ed::span<const T>: {data, size}, passed by value (hidden pointer on x64).
struct SpanU32 { const std::uint32_t* data; std::size_t size; };
using EntityHandler = std::function<void(std::uint32_t, float)>;
using MessageHandler = std::function<void(std::uint16_t, SpanU32)>;

// Imports --------------------------------------------------------------------------------

struct Api
{
    dcs::FactoryRegistryApi registry;
    void* (*construct_device)(void*) = nullptr;
    void (*destroy_device)(void*) = nullptr;
    // cockpit::avSyncable
    void* (*sync_construct)(void*) = nullptr;
    void (*sync_destruct)(void*) = nullptr;
    void (*sync_add_entity)(void*, std::uint32_t, float, float, std::uint32_t, EntityHandler) = nullptr;
    void (*sync_update_entity)(void*, std::uint32_t, float, bool) = nullptr;
    void (*sync_send_message)(void*, std::uint16_t, SpanU32) = nullptr;
    void (*sync_set_message_handler)(void*, MessageHandler) = nullptr;
    bool (*sync_net_sync)(void*, std::uint8_t, std::uint8_t, void*) = nullptr;
    void (*sync_handle_connect_events)(void*, const void*, const void*) = nullptr;
    void (*sync_listen_events)(void*) = nullptr;
    void (*sync_ready)(void*) = nullptr;
    bool (*sync_is_syncing_now)(const void*) = nullptr;
    unsigned (*sync_num_slot)() = nullptr;
    bool (*sync_is_fm_master)() = nullptr;

    // nullptr when every export resolved, otherwise the reason.
    const char* resolve()
    {
        HMODULE ed_core = dcs::module(L"edCore.dll");
        HMODULE cockpit = dcs::module(L"CockpitBase.dll");
        if (!ed_core) return "edCore.dll not loaded";
        if (!cockpit) return "CockpitBase.dll not loaded";
        bool ok = true;
        ok &= dcs::resolve(registry.construct_identifier, ed_core, dcs::IDENTIFIER_CONSTRUCTOR, LOG_CATEGORY);
        ok &= dcs::resolve(registry.add_identifier, ed_core, dcs::FACTORY_ADD_IDENTIFIER, LOG_CATEGORY);
        ok &= dcs::resolve(registry.remove_identifier, ed_core, dcs::FACTORY_REMOVE_IDENTIFIER, LOG_CATEGORY);
        ok &= dcs::resolve(registry.get_registry, ed_core, dcs::GET_REGISTRY, LOG_CATEGORY);
        ok &= dcs::resolve(registry.add_factory, ed_core, dcs::REGISTRY_ADD_FACTORY, LOG_CATEGORY);
        ok &= dcs::resolve(registry.remove_factory, ed_core, dcs::REGISTRY_REMOVE_FACTORY, LOG_CATEGORY);
        ok &= dcs::resolve(construct_device, cockpit, dcs::AV_LUA_DEVICE_CONSTRUCTOR, LOG_CATEGORY);
        ok &= dcs::resolve(destroy_device, cockpit, dcs::AV_LUA_DEVICE_DESTRUCTOR, LOG_CATEGORY);
        ok &= dcs::resolve(sync_construct, cockpit, "??0avSyncable@cockpit@@QEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(sync_destruct, cockpit, "??1avSyncable@cockpit@@UEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(sync_add_entity, cockpit, "?add_entity@avSyncable@cockpit@@QEAAXIMMIV?$function@$$A6AXIM@Z@std@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_update_entity, cockpit, "?update_entity@avSyncable@cockpit@@QEAAXIM_N@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_send_message, cockpit, "?send_message@avSyncable@cockpit@@QEAAXGV?$span@$$CBI$0?0@ed@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_set_message_handler, cockpit, "?set_message_handler@avSyncable@cockpit@@QEAAXV?$function@$$A6AXGV?$span@$$CBI$0?0@ed@@@Z@std@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_net_sync, cockpit, "?net_sync@avSyncable@cockpit@@QEAA_NEEAEAVStream@Mail@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_handle_connect_events, cockpit, "?handle_connect_events@avSyncable@cockpit@@QEAAXAEBV?$basic_string@D@ed@@AEBV?$HeapVector@UDynamicParam@Graphics@@@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_listen_events, cockpit, "?listen_multicrew_events@avSyncable@cockpit@@SAXPEAVavDevice@2@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(sync_ready, cockpit, "?ready_to_sync@avSyncable@cockpit@@QEAAXXZ", LOG_CATEGORY);
        ok &= dcs::resolve(sync_is_syncing_now, cockpit, "?is_syncing_now@avSyncable@cockpit@@QEBA_NXZ", LOG_CATEGORY);
        ok &= dcs::resolve(sync_num_slot, cockpit, "?num_slot@avSyncable@cockpit@@SAIXZ", LOG_CATEGORY);
        ok &= dcs::resolve(sync_is_fm_master, cockpit, "?is_fm_master@avSyncable@cockpit@@SA_NXZ", LOG_CATEGORY);
        return ok ? nullptr : "exports missing";
    }
};

Api api;
bool api_ready = false;
bool registered = false;

// Device class ---------------------------------------------------------------------------

struct SyncedParam
{
    std::string name;
    void* handle = nullptr;
    double last = 0.0;
    bool has_received = false; // received value waits for the next update
    double received = 0.0;
};

// Device state after the avLuaDevice object (heap members live in State).
struct State
{
    std::vector<int> commands;
    std::vector<SyncedParam> params;
    void* suppress_handle = nullptr; // SUPPRESS_PARAM: the script handled a command locally only
    void* fm_master_handle = nullptr;
    int fm_master = -1;
};

struct alignas(16) Extension
{
    alignas(16) std::uint8_t sync[0x10]; // cockpit::avSyncable
    bool sync_constructed;
    State* state;
};

Extension* extension(void* device) { return dcs::at<Extension>(device, dcs::AV_LUA_DEVICE_SIZE); }

void** original_vptr = nullptr;
void* device_vtable[dcs::AV_LUA_DEVICE_VTABLE_SLOTS + 1]{};
std::once_flag vtable_once;

template <typename Fn> Fn original(std::size_t slot) { return reinterpret_cast<Fn>(original_vptr[slot]); }

double read_number(void* handle)
{
    return dcs::parameter_number(handle, 0.0);
}

bool listed(const State* s, int command)
{
    for (int c : s->commands) if (c == command) return true;
    return false;
}

// "c:1,2|p:NAME,min,max,res|p:..." -> commands and entities.
void configure(Extension* e)
{
    char text[4096];
    void* handle = dcs::parameter_handle(CONFIG_PARAM);
    if (!dcs::parameter_string(handle, text, sizeof(text)) || !text[0])
    {
        dcs::log(LOG_CATEGORY, "configure: %s empty; nothing synced", CONFIG_PARAM);
        return;
    }
    State* s = e->state;
    char* save = nullptr;
    for (char* part = strtok_s(text, "|", &save); part; part = strtok_s(nullptr, "|", &save))
    {
        if (part[0] == 'c' && part[1] == ':')
        {
            char* save2 = nullptr;
            for (char* id = strtok_s(part + 2, ",", &save2); id; id = strtok_s(nullptr, ",", &save2))
                s->commands.push_back(std::atoi(id));
        }
        else if (part[0] == 'p' && part[1] == ':')
        {
            char name[256];
            float min = 0, max = 1;
            unsigned resolution = 256;
            if (std::sscanf(part + 2, "%255[^,],%f,%f,%u", name, &min, &max, &resolution) < 1 || !(min < max) || resolution < 2)
            {
                dcs::log(LOG_CATEGORY, "configure: bad param entry '%s'", part);
                continue;
            }
            SyncedParam p;
            p.name = name;
            p.handle = dcs::parameter_handle(name);
            p.last = read_number(p.handle);
            s->params.push_back(p);
            std::uint32_t id = static_cast<std::uint32_t>(s->params.size());
            api.sync_add_entity(e->sync, id, min, max, resolution, [s](std::uint32_t entity, float value) {
                if (entity == 0 || entity > s->params.size()) return;
                SyncedParam& p = s->params[entity - 1];
                p.received = value;
                p.has_received = true;
            });
            api.sync_update_entity(e->sync, id, static_cast<float>(p.last), true);
            dcs::log(LOG_CATEGORY, "configure: param %u %s [%g, %g] x%u", id, name, min, max, resolution);
        }
    }
    dcs::log(LOG_CATEGORY, "configure: %zu commands, %zu params", s->commands.size(), s->params.size());
}

// Overrides of avLuaDevice slots.

void set_command(void* self, int command, float value)
{
    Extension* e = extension(self);
    State* s = e->state;
    bool syncing = api.sync_is_syncing_now(e->sync);
    if (!syncing && s->suppress_handle) dcs::set_parameter_number(s->suppress_handle, 0.0);
    original<void (*)(void*, int, float)>(dcs::DEVICE_SET_COMMAND_SLOT)(self, command, value);
    if (!listed(s, command) || syncing) return;
    if (s->suppress_handle && read_number(s->suppress_handle) != 0.0) return; // script: do not send
    std::uint32_t words[2] = {static_cast<std::uint32_t>(command), 0};
    std::memcpy(&words[1], &value, sizeof(value));
    api.sync_send_message(e->sync, MESSAGE_COMMAND, SpanU32{words, 2});
}

void on_cockpit_event(void* self, const void* name, const void* params)
{
    api.sync_handle_connect_events(extension(self)->sync, name, params);
    original<void (*)(void*, const void*, const void*)>(dcs::DEVICE_ON_COCKPIT_EVENT_SLOT)(self, name, params);
}

void update(void* self)
{
    original<void (*)(void*)>(dcs::DEVICE_UPDATE_SLOT)(self);
    Extension* e = extension(self);
    State* s = e->state;
    // Each param is written exactly once per update: gauges extrapolate a param from its last
    // two writes, so irregular writes overshoot and a value that stops changing drifts.
    for (std::size_t i = 0; i < s->params.size(); ++i)
    {
        SyncedParam& p = s->params[i];
        if (!p.handle) continue;
        double value = read_number(p.handle);
        if (p.has_received)
        {
            p.has_received = false;
            dcs::set_parameter_number(p.handle, p.received);
            p.last = read_number(p.handle);
        }
        else if (value != p.last) // written by a script in this update: send it
        {
            p.last = value;
            api.sync_update_entity(e->sync, static_cast<std::uint32_t>(i + 1), static_cast<float>(value), false);
        }
        else
            dcs::set_parameter_number(p.handle, value);
    }
    int fm_master = api.sync_is_fm_master() ? 1 : 0;
    if (fm_master != s->fm_master)
    {
        s->fm_master = fm_master;
        dcs::log(LOG_CATEGORY, "seat %u aircraft control=%d", api.sync_num_slot(), fm_master);
    }
    if (s->fm_master_handle) dcs::set_parameter_number(s->fm_master_handle, fm_master);
}

void post_initialize(void* self)
{
    original<void (*)(void*)>(dcs::DEVICE_POST_INITIALIZE_SLOT)(self);
    Extension* e = extension(self);
    e->state->fm_master_handle = dcs::parameter_handle(FM_MASTER_PARAM);
    e->state->suppress_handle = dcs::parameter_handle(SUPPRESS_PARAM);
    configure(e);
    api.sync_set_message_handler(e->sync, MessageHandler([self](std::uint16_t id, SpanU32 words) {
        if (id != MESSAGE_COMMAND || words.size < 2) return;
        float value;
        std::memcpy(&value, &words.data[1], sizeof(value));
        set_command(self, static_cast<int>(words.data[0]), value);
    }));
    api.sync_listen_events(self);
    api.sync_ready(e->sync);
    dcs::log(LOG_CATEGORY, "post_initialize: seat %u", api.sync_num_slot());
}

bool net_stream(void* self, std::uint8_t peer, std::uint8_t flag, void* stream)
{
    return api.sync_net_sync(extension(self)->sync, peer, flag, stream);
}

void install_vtable(void* device)
{
    auto** current = *dcs::at<void**>(device, 0);
    std::call_once(vtable_once, [current]() {
        original_vptr = current;
        std::memcpy(device_vtable, current - 1, sizeof(device_vtable));
        device_vtable[dcs::DEVICE_SET_COMMAND_SLOT + 1] = reinterpret_cast<void*>(&set_command);
        device_vtable[dcs::DEVICE_ON_COCKPIT_EVENT_SLOT + 1] = reinterpret_cast<void*>(&on_cockpit_event);
        device_vtable[dcs::DEVICE_UPDATE_SLOT + 1] = reinterpret_cast<void*>(&update);
        device_vtable[dcs::DEVICE_POST_INITIALIZE_SLOT + 1] = reinterpret_cast<void*>(&post_initialize);
        device_vtable[dcs::DEVICE_NET_STREAM_SLOT + 1] = reinterpret_cast<void*>(&net_stream);
    });
    *dcs::at<void**>(device, 0) = &device_vtable[1];
}

// Factory --------------------------------------------------------------------------------

void factory_final_release(dcs::Factory*) {}
void* factory_deleting_destructor(dcs::Factory* factory, unsigned int) { return factory; }

void* create_device(dcs::Factory*, const dcs::Identifier* identifier)
{
    if (!api_ready || !identifier)
    {
        dcs::log(LOG_CATEGORY, "%s: create failed: %s", CLASS_NAME, !api_ready ? "exports missing" : "no identifier");
        return nullptr;
    }
    void* object = std::calloc(1, dcs::AV_LUA_DEVICE_SIZE + sizeof(Extension));
    if (!object)
    {
        dcs::log(LOG_CATEGORY, "%s: create failed: out of memory", CLASS_NAME);
        return nullptr;
    }
    try
    {
        api.construct_device(object);
        std::memcpy(dcs::at<std::uint8_t>(object, dcs::RUNTIME_TYPE_KEY_OFFSET), identifier, sizeof(*identifier));
        Extension* e = extension(object);
        e->state = new State();
        api.sync_construct(e->sync);
        e->sync_constructed = true;
        install_vtable(object);
        dcs::log(LOG_CATEGORY, "%s: created", CLASS_NAME);
        return object;
    }
    catch (...)
    {
        dcs::log(LOG_CATEGORY, "%s: create failed: constructor threw", CLASS_NAME);
        std::free(object);
        return nullptr;
    }
}

void destroy_device(dcs::Factory*, void* object)
{
    if (!object) return;
    Extension* e = extension(object);
    if (e->sync_constructed)
    {
        api.sync_destruct(e->sync);
        e->sync_constructed = false;
    }
    delete e->state;
    e->state = nullptr;
    if (*dcs::at<void**>(object, 0) == &device_vtable[1]) *dcs::at<void**>(object, 0) = original_vptr;
    api.destroy_device(object);
    std::free(object);
    dcs::log(LOG_CATEGORY, "%s: destroyed", CLASS_NAME);
}

const dcs::FactoryVtable factory_vtable = {factory_final_release, factory_deleting_destructor, create_device, destroy_device};
dcs::Factory factory{&factory_vtable};
dcs::Identifier identifier{};
dcs::IdentifierNode sentinel{};
}

// Entry points ---------------------------------------------------------------------------

bool register_factory()
{
    if (registered) return true;
    const char* failure = api.resolve();
    api_ready = !failure;
    if (failure)
    {
        dcs::log(LOG_CATEGORY, "disabled: %s", failure);
        return false;
    }
    dcs::log(LOG_CATEGORY, "ready");
    api.registry.construct_identifier(&identifier, DEVICE_NAME);
    sentinel.next = sentinel.previous = &sentinel;
    factory.sentinel = &sentinel;
    api.registry.add_identifier(&factory, &identifier);
    void* registry = nullptr;
    api.registry.get_registry(&registry);
    if (!registry)
    {
        api.registry.remove_identifier(&factory, &identifier);
        dcs::log(LOG_CATEGORY, "%s: factory registration failed: registry unavailable", CLASS_NAME);
        return false;
    }
    api.registry.add_factory(registry, &factory);
    registered = true;
    dcs::log(LOG_CATEGORY, "%s: factory registered", CLASS_NAME);
    return true;
}

void unregister_factory()
{
    if (!registered) return;
    void* registry = nullptr;
    api.registry.get_registry(&registry);
    if (registry) api.registry.remove_factory(registry, &factory);
    api.registry.remove_identifier(&factory, &identifier);
    registered = false;
    dcs::log(LOG_CATEGORY, "%s: factory unregistered", CLASS_NAME);
}
}

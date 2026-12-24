/*
 * l39_smoke_light.cpp - Lua C module l39_smoke_light: smoke generator state of the player
 * aircraft. Lua counterpart: Cockpit/Scripts/Systems/Smoke_Light.lua.
 *
 *   is_on() -> bool | nil, error   any smoke generator on (index 0xFF)
 *
 * The query is a virtual method of the player payload interface (cockpit::c_payload,
 * CockpitBase.dll); its vtable slot is found at run time by code pattern (is_smoke_slot).
 */

#include "dcs/dcs.h"

#include <cstdint>
#include <cstring>

extern "C" {
#include "lua.h"
#include "lauxlib.h"
}

namespace l39_smoke_light
{
inline constexpr char LOG_CATEGORY[] = "L39SmokeLight";

namespace
{
using CPayloadFn = void* (*)();
using IsOnFn = bool (*)(void* self, unsigned index);

constexpr char c_payload_export[] = "?c_payload@cockpit@@YAPEAVIwHumanPayload@@XZ";
constexpr unsigned any_generator = 0xFF;
constexpr int max_slots = 400;

CPayloadFn c_payload = nullptr;
bool c_payload_tried = false;
int smoke_slot = -1;
const char* last_error = "not resolved";
bool status_logged = false; // ready or disabled, once per module load

// Records the failure returned to Lua; logs "disabled: <reason>" once.
void fail(const char* reason)
{
    last_error = reason;
    if (!status_logged) dcs::log(LOG_CATEGORY, "disabled: %s", reason);
    status_logged = true;
}

bool readable(const void* p, size_t n)
{
    MEMORY_BASIC_INFORMATION mbi{};
    if (!VirtualQuery(p, &mbi, sizeof(mbi)) || mbi.State != MEM_COMMIT) return false;
    const DWORD ok = PAGE_READONLY | PAGE_READWRITE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE;
    if (!(mbi.Protect & ok) || (mbi.Protect & PAGE_GUARD)) return false;
    auto end = static_cast<const uint8_t*>(mbi.BaseAddress) + mbi.RegionSize;
    return static_cast<const uint8_t*>(p) + n <= end;
}

bool is_getter(const uint8_t* g)
{
    if (!readable(g, 16)) return false;
    if (g[0] != 0x4C || g[1] != 0x8B || g[2] != 0x81) return false;
    if (g[7] != 0x8B || g[8] != 0xC2) return false;
    if (g[9] != 0x48 || g[10] != 0x8B || g[11] != 0x91) return false;
    int32_t a, b;
    std::memcpy(&a, g + 3, 4);
    std::memcpy(&b, g + 12, 4);
    return b == a + 8;
}

bool is_smoke_slot(const void* fn)
{
    auto p = static_cast<const uint8_t*>(fn);
    if (!readable(p, 9)) return false;
    if (p[0] != 0x48 || p[1] != 0x8B || p[2] != 0x49 || p[3] != 0x08 || p[4] != 0xE9) return false;
    int32_t rel;
    std::memcpy(&rel, p + 5, 4);
    return is_getter(p + 9 + rel);
}

// Player payload interface, or nullptr with last_error set.
void* payload()
{
    if (!c_payload) {
        HMODULE cockpit_base = dcs::module(L"CockpitBase.dll");
        if (!cockpit_base) { fail("CockpitBase.dll not loaded"); return nullptr; }
        if (!c_payload_tried)
            dcs::resolve(c_payload, cockpit_base, c_payload_export, LOG_CATEGORY);
        c_payload_tried = true;
        if (!c_payload) { fail("cockpit::c_payload not exported"); return nullptr; }
    }
    void* p = c_payload();
    if (!p) fail("no player payload");
    return p;
}

// Smoke query of payload p; the slot is searched once and kept for the process.
IsOnFn resolve(void* p)
{
    if (smoke_slot < 0) {
        auto vtbl = *static_cast<void* const* const*>(p);
        for (int i = 0; i < max_slots && readable(vtbl + i, sizeof(void*)); ++i) {
            if (is_smoke_slot(vtbl[i])) { smoke_slot = i; break; }
        }
        if (smoke_slot < 0) { fail("smoke query not found in payload interface"); return nullptr; }
    }
    if (!status_logged) dcs::log(LOG_CATEGORY, "ready");
    status_logged = true;
    return dcs::vcall<IsOnFn>(p, smoke_slot);
}

int push_error(lua_State* L)
{
    lua_pushnil(L);
    lua_pushstring(L, last_error);
    return 2;
}

int l_is_on(lua_State* L)
{
    void* p = payload();
    if (!p) return push_error(L);
    IsOnFn fn = resolve(p);
    if (!fn) return push_error(L);
    lua_pushboolean(L, fn(p, any_generator) ? 1 : 0);
    return 1;
}

const luaL_Reg functions[] = {
    {"is_on", l_is_on},
    {nullptr, nullptr},
};
}
}

extern "C" __declspec(dllexport) int luaopen_l39_smoke_light(lua_State* L)
{
    using namespace l39_smoke_light;
    status_logged = false;
    dcs::log(LOG_CATEGORY, "loaded");
    luaL_register(L, "l39_smoke_light", functions);
    return 1;
}

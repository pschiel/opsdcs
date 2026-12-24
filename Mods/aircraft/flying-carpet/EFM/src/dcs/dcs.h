/*
 * dcs/dcs.h - bridge to DCS for native mod code: exports, object access, dcs.log, cockpit parameters, Lua files.
 *
 * The same file in every mod (EFM/src/dcs/dcs.h). A mod drops sections it does not use and keeps
 * order and names, so a diff between two mods shows only added or removed sections.
 *
 * Log checkpoints, same wording in every mod (category "<Mod>.<Part>", e.g. "DebugMod.Radio"):
 *   loaded                                   ed_module_initialize, or the first FM callback
 *   configure: <path>                        ed_fm_configure
 *   cold start | hot start | air start       ed_fm_cold_start / ed_fm_hot_start / ed_fm_hot_start_in_air
 *   release                                  ed_fm_release
 *   module release                           ed_module_release
 *   export missing: <name>                   resolve() failed; the feature stays off
 *   ready | disabled: <reason>               a part after its exports and checks
 *   <class>: factory registered | <class>: factory registration failed: <reason>
 *   <class>: created | <class>: create failed: <reason> | <class>: destroyed
 *   <class>: factory unregistered
 * Failures contain "failed", "missing" or "disabled", so `rg "failed|missing|disabled" dcs.log` lists them.
 */

#pragma once

#define WIN32_LEAN_AND_MEAN
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <Windows.h>

#include <cmath>
#include <cstdarg>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace dcs
{
// Exports and object access ------------------------------------------------------------

// Loaded DCS module (e.g. L"CockpitBase.dll"), or nullptr.
inline HMODULE module(const wchar_t* name)
{
    return GetModuleHandleW(name);
}

// Typed exported function or data, or nullptr.
template <typename T>
T import(HMODULE module, const char* name)
{
    return module ? reinterpret_cast<T>(GetProcAddress(module, name)) : nullptr;
}

// Typed pointer to a field at a byte offset within a DCS object.
template <typename T>
T* at(void* object, std::size_t offset = 0)
{
    return reinterpret_cast<T*>(static_cast<std::uint8_t*>(object) + offset);
}

template <typename T>
const T* at(const void* object, std::size_t offset = 0)
{
    return reinterpret_cast<const T*>(static_cast<const std::uint8_t*>(object) + offset);
}

// Virtual method of an object by vtable slot index (byte offset / 8).
template <typename Fn>
Fn vcall(const void* object, std::size_t slot)
{
    return reinterpret_cast<Fn>((*static_cast<void* const* const*>(object))[slot]);
}

// dcs.log --------------------------------------------------------------------------------

inline constexpr int ED_LOG_INFO = 1 << 6;
using EdLogFn = void (*)(const char*, int, const char*);

// One INFO line "<category> (Main): <message>" in dcs.log; printf-style format.
inline void log(const char* category, const char* format, ...)
{
    static EdLogFn ed_log = nullptr;
    if (!ed_log) ed_log = import<EdLogFn>(module(L"edCore.dll"), "ed_log");
    if (!ed_log) return;
    char message[512];
    va_list args;
    va_start(args, format);
    std::vsnprintf(message, sizeof(message), format, args);
    va_end(args);
    ed_log(category, ED_LOG_INFO, message);
}

// Resolves an export into fn; logs "export missing: <name>" under category when absent.
template <typename T>
bool resolve(T& fn, HMODULE module, const char* name, const char* category)
{
    fn = import<T>(module, name);
    if (!fn) log(category, "export missing: %s", name);
    return fn != nullptr;
}

// Cockpit parameters (CockpitBase.dll, API/include/Cockpit/ccParametersAPI.h) ----------

struct CockpitParameterApi
{
    void* (*get_handle)(const char*) = nullptr;
    bool (*to_number)(const void*, double&, bool) = nullptr;
    bool (*to_string)(const void*, char*, unsigned int) = nullptr;
    void (*set_number)(void*, double) = nullptr;
    void (*set_string)(void*, const char*) = nullptr;

    // Resolves once CockpitBase.dll is loaded; retried until then.
    bool ready()
    {
        if (get_handle) return true;
        HMODULE cockpit_base = module(L"CockpitBase.dll");
        if (!cockpit_base) return false;
        to_number = import<decltype(to_number)>(cockpit_base, "ed_cockpit_parameter_value_to_number");
        to_string = import<decltype(to_string)>(cockpit_base, "ed_cockpit_parameter_value_to_string");
        set_number = import<decltype(set_number)>(cockpit_base, "ed_cockpit_update_parameter_with_number");
        set_string = import<decltype(set_string)>(cockpit_base, "ed_cockpit_update_parameter_with_string");
        if (to_number && to_string && set_number && set_string)
            get_handle = import<decltype(get_handle)>(cockpit_base, "ed_cockpit_get_parameter_handle");
        return get_handle != nullptr;
    }
};

inline CockpitParameterApi& cockpit_parameter_api()
{
    static CockpitParameterApi api;
    return api;
}

// Handle of a cockpit parameter, created on first use; nullptr without a cockpit.
inline void* parameter_handle(const char* name)
{
    auto& api = cockpit_parameter_api();
    return api.ready() ? api.get_handle(name) : nullptr;
}

// Finite numeric value, or fallback.
inline double parameter_number(const void* handle, double fallback = 0.0)
{
    auto& api = cockpit_parameter_api();
    double value = fallback;
    return handle && api.ready() && api.to_number(handle, value, false) && std::isfinite(value) ? value : fallback;
}

// String value into buffer; false and an empty buffer when unavailable.
inline bool parameter_string(const void* handle, char* buffer, unsigned int buffer_size)
{
    if (!buffer || buffer_size == 0) return false;
    buffer[0] = '\0';
    auto& api = cockpit_parameter_api();
    return handle && api.ready() && api.to_string(handle, buffer, buffer_size);
}

inline void set_parameter_number(void* handle, double value)
{
    auto& api = cockpit_parameter_api();
    if (handle && api.ready()) api.set_number(handle, value);
}

inline void set_parameter_string(void* handle, const char* value)
{
    auto& api = cockpit_parameter_api();
    if (handle && value && api.ready()) api.set_string(handle, value);
}

// DCS recreates the cockpit and its parameters for every mission: call from every start
// callback so each Param looks its handle up again.
inline unsigned& parameter_generation()
{
    static unsigned generation = 1;
    return generation;
}

inline void reset_parameters()
{
    ++parameter_generation();
}

// Cockpit parameter by name; the handle is looked up on first use after each reset_parameters().
class Param
{
public:
    explicit constexpr Param(const char* name) : name_(name) {}

    const char* name() const { return name_; }
    void* handle() const
    {
        if (generation_ != parameter_generation()) {
            handle_ = parameter_handle(name_);
            if (handle_) generation_ = parameter_generation();
        }
        return handle_;
    }
    double get(double fallback = 0.0) const { return parameter_number(handle(), fallback); }
    bool get(char* buffer, unsigned int buffer_size) const { return parameter_string(handle(), buffer, buffer_size); }
    void set(double value) const { set_parameter_number(handle(), value); }
    void set(const char* value) const { set_parameter_string(handle(), value); }

private:
    const char* name_;
    mutable void* handle_ = nullptr;
    mutable unsigned generation_ = 0;
};

// Lua files (edCore.dll ED_lua_*, lua.dll) -----------------------------------------------

// Runs a Lua file in a Lua state of its own, the way DCS reads its own config files, and reads numbers
// from the globals the file sets. No Lua headers or libraries needed. The state has the standard Lua libraries, no DCS globals.
//   dcs::LuaFile config(path);                                    // e.g. the path from ed_fm_configure
//   double y;
//   if (config.number("DEBUG_MOD_FM.center_of_mass.2", y)) ...   // numbers in the path index arrays
class LuaFile
{
public:
    explicit LuaFile(const char* path)
    {
        HMODULE core = module(L"edCore.dll"), lua = module(L"lua.dll");
        open_ = import<decltype(open_)>(core, "ED_lua_open");
        openlibs_ = import<decltype(openlibs_)>(core, "ED_lua_openlibs");
        load_ = import<decltype(load_)>(core, "ED_lua_loadfile");
        pcall_ = import<decltype(pcall_)>(core, "ED_lua_pcall");
        close_ = import<decltype(close_)>(core, "ED_lua_close");
        getfield_ = import<decltype(getfield_)>(lua, "lua_getfield");
        rawgeti_ = import<decltype(rawgeti_)>(lua, "lua_rawgeti");
        type_ = import<decltype(type_)>(lua, "lua_type");
        tonumber_ = import<decltype(tonumber_)>(lua, "lua_tonumber");
        tolstring_ = import<decltype(tolstring_)>(lua, "lua_tolstring");
        settop_ = import<decltype(settop_)>(lua, "lua_settop");
        if (!open_ || !openlibs_ || !load_ || !pcall_ || !close_ || !getfield_ || !rawgeti_ || !type_ || !tonumber_ ||
            !tolstring_ || !settop_) {
            std::snprintf(error_, sizeof(error_), "Lua exports missing");
            return;
        }
        if (!path || !*path) {
            std::snprintf(error_, sizeof(error_), "no path");
            return;
        }
        state_ = open_("dcs::LuaFile");
        if (!state_) {
            std::snprintf(error_, sizeof(error_), "no Lua state");
            return;
        }
        openlibs_(state_);
        ok_ = load_(state_, path) == 0 && pcall_(state_, 0, 0, 0) == 0;
        if (!ok_) {
            const char* message = tolstring_(state_, -1, nullptr);
            std::snprintf(error_, sizeof(error_), "%s", message ? message : "unknown error");
        }
    }
    ~LuaFile()
    {
        if (state_) close_(state_);
    }
    LuaFile(const LuaFile&) = delete;
    LuaFile& operator=(const LuaFile&) = delete;

    bool ok() const { return ok_; }
    const char* error() const { return error_; } // load or run error, "" when ok()

    // Number at a dotted path of globals and table keys; false if a part is missing or not a number.
    bool number(const char* path, double& value) const
    {
        if (!ok_ || !path) return false;
        int pushed = 0;
        bool found = true;
        char key[64];
        for (const char* p = path; *p && found;) {
            const std::size_t length = std::strcspn(p, ".");
            if (length == 0 || length >= sizeof(key) || (pushed > 0 && type_(state_, -1) != LUA_TTABLE)) {
                found = false;
                break;
            }
            std::memcpy(key, p, length);
            key[length] = '\0';
            p += p[length] ? length + 1 : length;
            char* end = nullptr;
            const long index = std::strtol(key, &end, 10);
            if (pushed > 0 && *end == '\0') rawgeti_(state_, -1, static_cast<int>(index));
            else getfield_(state_, pushed > 0 ? -1 : LUA_GLOBALSINDEX, key);
            ++pushed;
        }
        found = found && pushed > 0 && type_(state_, -1) == LUA_TNUMBER;
        if (found) value = tonumber_(state_, -1);
        settop_(state_, -pushed - 1);
        return found;
    }

private:
    static constexpr int LUA_GLOBALSINDEX = -10002, LUA_TNUMBER = 3, LUA_TTABLE = 5;

    void* (*open_)(const char*) = nullptr;
    void (*openlibs_)(void*) = nullptr;
    int (*load_)(void*, const char*) = nullptr;
    int (*pcall_)(void*, int, int, int) = nullptr;
    void (*close_)(void*) = nullptr;
    void (*getfield_)(void*, int, const char*) = nullptr;
    void (*rawgeti_)(void*, int, int) = nullptr;
    int (*type_)(void*, int) = nullptr;
    double (*tonumber_)(void*, int) = nullptr;
    const char* (*tolstring_)(void*, int, std::size_t*) = nullptr;
    void (*settop_)(void*, int) = nullptr;
    void* state_ = nullptr;
    bool ok_ = false;
    char error_[256] = "";
};
}

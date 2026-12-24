/*
 * dcs/dcs.h - bridge to DCS for native mod code: exports, object access, dcs.log, cockpit parameters.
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
}

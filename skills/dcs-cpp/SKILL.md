---
name: dcs-cpp
description: |
  Load to write, build, install or fix C++ code for DCS: EFM DLLs (ed_fm_*, ED's ExternalFMTemplate), Lua C modules (luaopen_*, require), cockpit parameters from C++ (ccParametersAPI.h), draw arguments of AI and player aircraft from C++ (ed_object_access.h), ed_log, MSVC/CMake builds, DLLs that do not load. Also what Lua alone cannot do (radio power and push-to-talk, multicrew sync, camera and map displays), what has no official API, and examples for it. Has small buildable example projects.
---

# Skill: dcs-cpp

## Model

Native code for DCS is a 64-bit Windows DLL that runs inside the DCS process. Try Lua first: an `avLuaDevice`, parameters, gauges, indicators and clickables cover most cockpits (`dcs-cockpit`, `dcs-device`, `dcs-indicator`). Use C++ for:

| Task | DLL | Loaded by |
| --- | --- | --- |
| Own flight model | [EFM DLL](#efm-dll): exports `ed_fm_*` | plugin `binaries`, selected by the `make_flyable` `fm` table |
| Read and write cockpit parameters | any plugin DLL, usually the EFM: [cockpit parameters](#cockpit-parameters) | plugin `binaries` |
| Move model arguments of own aircraft types, also AI | [object API DLL](#object-api): exports `ed_setup_object_api` and `ed_on_object_*` | plugin `binaries` with `load_immediately` |
| Functions for Lua: fast code, Windows or library access | [Lua module](#lua-module): exports `luaopen_<name>` | `require` or `package.loadlib` in Lua |
| Functions without an official API | [Without an official API](#without-an-official-api) | plugin `binaries`; from Lua: `require` or `package.loadlib` |

- The official interface is `$DCS_GAME_ROOT/API/` (headers and the EFM template). Everything else that DCS DLLs contain is internal and can change with every update.
- This skill covers the code, the build and loading. What the `ed_fm_*` functions mean: `dcs-fm`. Registration: `dcs-plugin`.

## Official files

In `$DCS_GAME_ROOT/API/`. Include them from there or copy them, but do not edit the installed files:

| File | Content |
| --- | --- |
| `ExternalFMTemplate/` | EFM example project of ED (Visual Studio) |
| `include/FM/wHumanCustomPhysicsAPI.h` | `ed_fm_*` types, parameters, events and documentation |
| `include/FM/wHumanCustomPhysicsAPI_ImplementationDeclare.h` | declarations of the `ed_fm_*` functions |
| `include/Cockpit/ccParametersAPI.h` | cockpit parameters |
| `include/ed_object_access.h` | object API |

## Build and install

Requirements: Visual Studio 2022 (or its Build Tools) with the x64 C++ tools, and CMake. If `cmake` is not on `PATH`, use the one in Visual Studio: `Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe` in its folder.

A `CMakeLists.txt` for a plugin DLL:

```cmake
cmake_minimum_required(VERSION 3.21)
project(my_efm LANGUAGES CXX)
add_library(my_efm SHARED my_efm.cpp)
target_compile_features(my_efm PRIVATE cxx_std_17)
if(NOT EXISTS "$ENV{DCS_GAME_ROOT}/API/include")
    message(FATAL_ERROR "Set the environment variable DCS_GAME_ROOT to the DCS folder")
endif()
target_include_directories(my_efm PRIVATE "$ENV{DCS_GAME_ROOT}/API/include")
```

```text
cmake -S . -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release
```

1. Copy `build/Release/my_efm.dll` into `bin/` of the mod in Saved Games. Exit DCS first if it has loaded the old DLL: Windows locks the file. A mission restart does not load a new DLL, a DCS restart does.
2. Register the DLL in `entry.lua` without `.dll`: `binaries = { "my_efm" }` in `declare_plugin`. A plugin can list several DLLs.
3. **Without `load_immediately = true`, DCS loads `binaries` when the module is first used,** for example when a player flies its aircraft, or another aircraft whose `fm[1]` names this plugin. Set it in `declare_plugin` if the DLL must be there from the start of DCS, for example for AI aircraft or a plugin without a player aircraft.
4. Check that it is loaded, in PowerShell: `(Get-Process DCS).Modules | Where-Object ModuleName -eq "my_efm.dll"`.

Lua modules are installed differently: [Lua module](#lua-module).

**Exports:** DCS finds the functions by their plain names. Every exported function needs `extern "C" __declspec(dllexport)`, at its definition or in an earlier matching declaration. Write it at the definition in your own code: then the compiler also finds wrong parameters if there is a declaration. **If it is missing in both places, there is no build error, but DCS does not find the function.** List the exports with `dumpbin /exports my_efm.dll`, for example in the x64 Native Tools Command Prompt.

**Optional exports for setup and cleanup:** DCS calls `void ed_module_initialize()` when it loads a plugin DLL, and `void ed_module_release()` when DCS exits. The repository DLLs also export `void* ed_module_get_interface()`, which returns `nullptr`. These functions and `ed_log` below are not in the official headers: the mod must also work without the log.

**Log:** write the start, the DCS callbacks and errors to `dcs.log` with `ed_log` from `edCore.dll` (`GetModuleHandleW`, `GetProcAddress`; check both results). Function: `void ed_log(const char *subsystem, int level, const char *message)`. Level `1 << 6` writes the INFO line `<subsystem> (Main): <message>`. If a message has the same text as the line before it, also from another subsystem, DCS only writes `N duplicate message(s) skipped`. So the same text from several mods (such as `module release` at exit) is only visible once. Example: `dcs::log` in `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/dcs/dcs.h`.

## EFM DLL

1. Start from one of these:

| Start | Use |
| --- | --- |
| `$DCS_GAME_ROOT/API/ExternalFMTemplate/` | ED's example, see below |
| `$OPSDCS_ROOT/Mods/aircraft/skycrane/EFM/` | smallest EFM project in the repository |
| `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/` | larger: three gear contacts, logs, Lua config. `README.md` has every step from the build to Saved Games |

2. Include `FM/wHumanCustomPhysicsAPI.h` and add the `ed_fm_*` functions that your flight model needs, with the signatures of the installed headers. Neither the template nor the headers have a list of required functions. Meaning, axes and units: `dcs-fm`.
3. Build and install the DLL ([Build and install](#build-and-install)).
4. Select it in the `fm` table of `make_flyable`: `[1]` is the plugin id, `[2]` the name in `binaries` (`dcs-fm`, `dcs-flyable`). Debug Mod: `entry.lua` and `FM/config.lua`.

**Let the compiler check the signatures:**

```cpp
#define EXPORT_ED_FM_PHYSICS_IMP extern "C" __declspec(dllexport)
#include "FM/wHumanCustomPhysicsAPI_ImplementationDeclare.h"

EXPORT_ED_FM_PHYSICS_IMP void ed_fm_simulate(double dt) {}
```

With the macro at the definition, a wrong parameter type gives error C2733. **Without it, the wrong function compiles as another C++ overload and is not exported.**

**ED's template:** copy the complete `API/` folder to your project folder: the template includes `../../include/FM/...`. The project is from Visual Studio 2010. Build it without changing it, in the Developer PowerShell for Visual Studio 2022, in the folder that contains the copied `API` folder:

```text
msbuild API/ExternalFMTemplate/ED_FM_Template/ED_FM_Template.vcxproj /p:Configuration=Release /p:Platform=x64 /p:PlatformToolset=v143 /p:WindowsTargetPlatformVersion=10.0 "/p:OutDir=$PWD/out/"
```

The result is `out/ED_FM_Template.dll`. `ED_FM_Template.h` declares the exports. **The template is only a start: its flight model has errors.** Check it against `dcs-fm` before you use its code.

**Source layout** of the EFMs in the repository (`Mods/aircraft/*/EFM/src/`):

| File | Content |
| --- | --- |
| `exports.cpp` | all `ed_fm_*` and `ed_module_*` functions. They only store inputs or call `aircraft` |
| `aircraft.h`, `aircraft.cpp` | inputs from DCS (`aircraft::state`), starts, simulation order, commands, outputs |
| `cockpit/` | only in EFMs with native cockpit code, one `.cpp` per feature; `cockpit/cockpit.h` has the functions that `aircraft.cpp` calls |
| `dcs/dcs.h` | log, cockpit parameters (`dcs::Param`), Lua files (`dcs::LuaFile`) and access to DCS functions; the same file in every EFM |
| `dcs/cockpit_classes.h` | shared values for native cockpit classes, [depend on the DCS version](#without-an-official-api); the feature files have more |

**Lua configuration:** `ed_fm_configure` receives the path of the FM config file, not the Lua state of `entry.lua`. To read values from a Lua file, run it again in a Lua state of its own, the way DCS reads its own config files, with exports of `edCore.dll` that are not in the official headers: `lua_State* ED_lua_open(const char* name)` (empty state, `name` only labels it), `void ED_lua_openlibs(lua_State*)` (standard Lua libraries), `int ED_lua_loadfile(lua_State*, const char* path)`, `int ED_lua_pcall(lua_State*, int nargs, int nresults, int errfunc)` (0 = success, otherwise the error message is on the stack) and `void ED_lua_close(lua_State*)`. Read the globals with `lua_getfield`, `lua_rawgeti`, `lua_type` and `lua_tonumber` of `lua.dll`. Get all of them with `GetProcAddress`; no Lua headers or libraries are needed. The state has no plugin or cockpit functions. Example: `dcs::LuaFile` in `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/dcs/dcs.h`, used in `aircraft.cpp` (`log_lua_config`).

## Cockpit parameters

`ccParametersAPI.h` reads and writes the same parameters as `get_param_handle` in cockpit Lua. Use them to exchange data between C++ and cockpit devices, gauges and indicators.

- `ed_get_cockpit_param_api()` gets the functions from `CockpitBase.dll`: get a handle by name, write a number or string, read a number or string. `ed_cockpit_compare_parameters` has a type in the header, but is not in the returned struct.
- Check that `CockpitBase.dll` is loaded and that all function pointers are valid before you use them. If the DLL is not loaded yet, try again later.
- DCS creates the cockpit parameters again for every mission, but the DLL stays loaded. Get the handles again after every cold, hot and air start. DCS calls these start functions only in the selected EFM, so the EFM is the simplest place for this code. Another DLL must notice a new cockpit in its own way.
- **The header does not compile in a Unicode project** (error C2664): it calls `GetModuleHandle` with a normal string. ED's EFM template is a Unicode project. CMake projects are not Unicode by default. In a Unicode project, get the functions yourself with `GetModuleHandleW` and `GetProcAddress`.
- Example for both kinds of projects: `dcs::Param` in `$OPSDCS_ROOT/Mods/aircraft/debug-mod/EFM/src/dcs/dcs.h`. Call `dcs::reset_parameters()` in every start callback.

## Object API

With `ed_object_access.h`, DCS calls a DLL for every AI and player **aircraft** whose type its plugin declares. The DLL can read and write the aircraft's draw arguments. Static objects and stationary ground units get no calls; do not rely on it for other object types. Example with build and installation: `examples/object-api/`.

| Export | Called |
| --- | --- |
| `void ed_setup_object_api(const ed_object_api_entry *api)` | once, after the DLL is loaded. Keep the pointer: it has the functions below |
| `void ed_on_object_create(ED_OBJECT_HANDLE handle, uint64_t &cookie)` | when the aircraft is created |
| `void ed_on_object_simulate(ED_OBJECT_HANDLE handle, uint64_t &cookie, double t)` | about 50 times per second of model time; `t` = model time in seconds |
| `void ed_on_object_destroy(ED_OBJECT_HANDLE handle, uint64_t &cookie)` | before the aircraft is removed, also at a mission restart |

| Function in `ed_object_api_entry` | Use |
| --- | --- |
| `ed_get_object_id(handle)` | same number as the object's `id_` in mission scripts |
| `ed_get_object_args(handle)` | read-only pointer to the arguments (`data`) and their number (`size`) |
| `ed_set_single_arg(handle, index, value)` | write one argument; `getDrawArgumentValue` in mission scripts returns it |
| `ed_copy_to_object_args(handle, source, offset, count)` | write several arguments, starting at `offset`; copies the memory directly |

- Only use indexes from 0 to `size - 1`. For `ed_copy_to_object_args`, `offset` and `count` must not be negative, and `offset + count` must not be larger than `size`.
- Set `load_immediately = true`: otherwise the DLL is not loaded if only AI aircraft use the plugin.
- A wrong parameter, for example `uint64_t cookie` without `&`, is exported without an error. Compare each function with its type in the header, as the `static_assert` lines in the example do.
- `cookie` is a reference to a 64-bit value for your own data per aircraft, for example a pointer. Create the data in `ed_on_object_create` and delete it in `ed_on_object_destroy`.
- **All DLLs of a plugin share one cookie per aircraft: export the `ed_on_object_*` functions from only one of them.** If two DLLs keep their own pointers there, one uses or deletes the data of the other, which corrupts memory.
- Include `<cstdint>` before `ed_object_access.h`, otherwise it does not compile.
- Choose arguments that nothing else writes: `../dcs-edm/references/argument-writers.md`.

## Lua module

A Lua 5.1 C module adds functions to a Lua state that can use `require` and load DLLs. It is separate from plugin `binaries`.

- Export `extern "C" __declspec(dllexport) int luaopen_<name>(lua_State *L)`. Return one value, normally a table of functions. `<name>` is the name in `require` and of the DLL.
- `require` passes the existing Lua state: do not create or close one.
- Add the DLL to `package.cpath`, then call `require`. Each Lua environment has its own `package.cpath` (`dcs-lua`). `gui`, hooks, Export, `server` and `config` can load DLLs. Mission scripts need `require` and `package`, so the mission environment must be desanitized (`dcs-sse`).
- With a full path instead of `package.cpath`: `local open, err = package.loadlib(path, "luaopen_<name>")`. If `open` is not `nil`, `open()` returns the module. Example, a cockpit device that loads the DLL from the `bin/` of its mod: `$OPSDCS_ROOT/Mods/tech/l39-smoke-light/Cockpit/Scripts/Systems/Smoke_Light.lua`. Its plugin needs no `binaries`.
- Project, build, installation and use from a hook: `examples/lua-hello/`.

### Lua headers

DCS has no Lua headers. Download [`lua5_1_4_Win64_dll8_lib.zip`](https://sourceforge.net/projects/luabinaries/files/5.1.4/Windows%20Libraries/lua5_1_4_Win64_dll8_lib.zip/download) (LuaBinaries, 5.1.4, Windows Libraries). Set `LUA_INCLUDE_DIR` to its `include/` folder (`lua.h`, `luaconf.h`, `lauxlib.h`, `lualib.h`).

**Use only its headers, and link to the `lua.dll` of DCS.** Do not link its libraries or install its DLLs. The `lua.def` file of the project lists the Lua functions that you use; CMake makes an x64 import library for `lua.dll` from it. If you call another Lua function, add it to `lua.def`. Example: `examples/lua-hello/`.

## Without an official API

DCS DLLs export more than the official headers declare: internal C++ functions and data under mangled names, found with `GetProcAddress`. Native code can use them, and object layouts, for what Lua and the official API cannot do. The best-known public example is A-4E-C: `include/Cockpit/ccParametersAPI.h` in `$USERPROFILE/Saved Games/DCS/Mods/aircraft/A-4E-C/ExternalFM/` extends ED's header with the CockpitBase exports for radio power, communicators, intercom push-to-talk, DC/AC buses and the ILS.

| Feature | Example in `$OPSDCS_ROOT/Mods/` |
| --- | --- |
| Radio power, transmit selection, push-to-talk, ground-crew wire | `aircraft/debug-mod/EFM/src/cockpit/radio.cpp` |
| Multicrew sync of cockpit commands and parameters | `aircraft/debug-mod/EFM/src/cockpit/sync_device.cpp` |
| Lua indicator page, camera image, moving map, D3D11 image in a cockpit texture, Link 16 | `aircraft/flying-carpet/EFM/src/cockpit/` (overview: `EFM/README.md`) |
| Smoke generator state, from a Lua module | `tech/l39-smoke-light/native/` |

- Any DCS update can break this code. Exports can disappear. Offsets, vtable slots and code patterns can be silently wrong and crash DCS or corrupt data. Check every result, log failures, turn the feature off, and test again after updates.
- Keep it in its own files. The repository keeps version-dependent values in `dcs/cockpit_classes.h` and in the feature files.
- Native cockpit classes (`av*` devices, `cc*` indicators) must be registered by the DLL in `ed_module_initialize`; `binaries` only loads it. Wiring: `aircraft/flying-carpet/entry.lua` and `Cockpit/Scripts/device_init.lua`. Lua still configures them (`dcs-device`, `dcs-indicator`).
- Radio from native code: power each radio from a DC bus of `avSimpleElectricSystem`, make the selected radio's communicator current, and drive the intercom's push-to-talk. Bind `iCommandPlane_P_51_PTT_on`/`_off` (1591/1592) without `cockpit_device_id`; the EFM receives them in `ed_fm_set_command`. With Easy Comms off, this is the only way to transmit in the air.

## Routing

- `ed_fm_*` behavior, FM table, frames and fuel: `dcs-fm`. Selection of the FM: `dcs-flyable`. Gear contacts: `dcs-suspension`.
- `declare_plugin`, `binaries`: `dcs-plugin`. Lua environments, `package.cpath`: `dcs-lua`. Sanitization: `dcs-sse`.
- Cockpit files, devices and displays: `dcs-cockpit`, `dcs-device`, `dcs-indicator`. Native sounder events: `dcs-sound`. Model arguments: `dcs-edm`.

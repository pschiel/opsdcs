# Lua-loadable C++ module

A Lua module in C++ with one function, `hello.say()`. `hello.cpp` exports `luaopen_hello`, which DCS Lua calls in `require("hello")` with its existing `lua_State *`. The module does not create or close a Lua state.

## Build

With Visual Studio 2022 and CMake, from the repository root:

```text
cmake -S skills/dcs-cpp/examples/lua-hello -B skills/dcs-cpp/examples/lua-hello/build -G "Visual Studio 17 2022" -A x64 -DLUA_INCLUDE_DIR="<lua>/include"
cmake --build skills/dcs-cpp/examples/lua-hello/build --config Release
```

This makes `build/hello.dll`. Set `LUA_INCLUDE_DIR` to your folder with the Lua 5.1 headers. The [LuaBinaries 5.1.4 Win64 Windows Libraries archive](https://sourceforge.net/projects/luabinaries/files/5.1.4/Windows%20Libraries/lua5_1_4_Win64_dll8_lib.zip/download) has them in `include/`. Do not install its DLLs or link its libraries: CMake makes an x64 import library for the `lua.dll` of DCS from `lua.def`. If you use more Lua functions, add their names to `lua.def`.

## Use

In any environment that can use `require` and load DLLs. Mission scripts need a desanitized mission environment.

From the build folder:

```lua
package.cpath = package.cpath .. ";" .. os.getenv("OPSDCS_ROOT") .. "/skills/dcs-cpp/examples/lua-hello/build/?.dll"
local hello = require("hello")
return hello.say()
```

From Saved Games, for example in a hook or the `gui` environment, with the DLL in `Saved Games/DCS/Scripts/dcs-cpp-test/hello.dll`:

```lua
package.cpath = package.cpath .. ";" .. lfs.writedir():gsub("\\", "/") .. "Scripts/dcs-cpp-test/?.dll"
local hello = require("hello")
return hello.say()
```

Both return `hello world from DCS C++ module`. Exit DCS before you replace a DLL that it has loaded.

To try it in a running DCS: `python skills/dcs/scripts/dcs_control.py lua --env gui --file <file with the Lua code>`.

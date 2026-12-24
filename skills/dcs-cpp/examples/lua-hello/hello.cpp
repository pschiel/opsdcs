// Minimal C++ module loaded into an existing DCS Lua state by require("hello").
// Build setup: skills/dcs-cpp/examples/lua-hello/CMakeLists.txt
extern "C" {
#include <lua.h>
#include <lauxlib.h>
}

namespace {
int say(lua_State *L) {
    lua_pushstring(L, "hello world from DCS C++ module");
    return 1;
}
}

extern "C" __declspec(dllexport) int luaopen_hello(lua_State *L) {
    static const luaL_Reg functions[] = {
        {"say", say},
        {nullptr, nullptr},
    };
    lua_newtable(L);
    luaL_register(L, nullptr, functions);
    return 1;
}

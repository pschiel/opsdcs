cmake_minimum_required(VERSION 3.21)
project(l39_smoke_light LANGUAGES CXX)

set(LUA_INCLUDE_DIR "$ENV{LUA_INCLUDE_DIR}" CACHE PATH "Directory containing Lua 5.1 headers")
if(NOT EXISTS "${LUA_INCLUDE_DIR}/lua.h" OR NOT EXISTS "${LUA_INCLUDE_DIR}/lauxlib.h")
    message(FATAL_ERROR "Set LUA_INCLUDE_DIR to the Lua 5.1 include directory")
endif()

# Import library for DCS's lua.dll; no separate Lua runtime is linked or shipped.
set(LUA_IMPORT_LIB "${CMAKE_CURRENT_BINARY_DIR}/lua-dcs.lib")
add_custom_command(
    OUTPUT "${LUA_IMPORT_LIB}"
    COMMAND "${CMAKE_AR}" /nologo "/def:${CMAKE_CURRENT_SOURCE_DIR}/lua.def" "/out:${LUA_IMPORT_LIB}" /machine:x64
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/lua.def"
    VERBATIM)
add_custom_target(lua_dcs_import DEPENDS "${LUA_IMPORT_LIB}")

add_library(l39_smoke_light SHARED l39_smoke_light.cpp)
add_dependencies(l39_smoke_light lua_dcs_import)
target_compile_features(l39_smoke_light PRIVATE cxx_std_17)
target_include_directories(l39_smoke_light PRIVATE "${LUA_INCLUDE_DIR}")
target_link_libraries(l39_smoke_light PRIVATE "${LUA_IMPORT_LIB}")
set_property(TARGET l39_smoke_light PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded")
set_target_properties(l39_smoke_light PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_CURRENT_SOURCE_DIR}/../bin")

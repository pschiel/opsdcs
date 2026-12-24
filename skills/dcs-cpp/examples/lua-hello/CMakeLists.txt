cmake_minimum_required(VERSION 3.21)
project(lua_hello LANGUAGES CXX)

set(LUA_INCLUDE_DIR "$ENV{LUA_INCLUDE_DIR}" CACHE PATH "Directory containing Lua 5.1 headers")
if(NOT EXISTS "${LUA_INCLUDE_DIR}/lua.h" OR NOT EXISTS "${LUA_INCLUDE_DIR}/lauxlib.h" OR NOT EXISTS "${LUA_INCLUDE_DIR}/luaconf.h")
    message(FATAL_ERROR "Set LUA_INCLUDE_DIR to the Lua 5.1 include directory")
endif()

set(LUA_IMPORT_LIB "${CMAKE_CURRENT_BINARY_DIR}/lua-dcs.lib")
add_custom_command(
    OUTPUT "${LUA_IMPORT_LIB}"
    COMMAND "${CMAKE_AR}" /nologo "/def:${CMAKE_CURRENT_SOURCE_DIR}/lua.def" "/out:${LUA_IMPORT_LIB}" /machine:x64
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/lua.def"
    VERBATIM)
add_custom_target(lua_dcs_import DEPENDS "${LUA_IMPORT_LIB}")

add_library(hello SHARED hello.cpp)
add_dependencies(hello lua_dcs_import)
target_compile_features(hello PRIVATE cxx_std_17)
target_include_directories(hello PRIVATE "${LUA_INCLUDE_DIR}")
target_link_libraries(hello PRIVATE "${LUA_IMPORT_LIB}")
set_target_properties(hello PROPERTIES RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_CURRENT_BINARY_DIR}")

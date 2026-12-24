cmake_minimum_required(VERSION 3.21)
project(object_api LANGUAGES CXX)

set(DCS_GAME_ROOT "$ENV{DCS_GAME_ROOT}" CACHE PATH "DCS World installation root")
if(NOT EXISTS "${DCS_GAME_ROOT}/API/include/ed_object_access.h")
    message(FATAL_ERROR "Set DCS_GAME_ROOT to a DCS World installation containing API/include")
endif()

add_library(object_api SHARED object_api.cpp)
target_compile_features(object_api PRIVATE cxx_std_17)
target_include_directories(object_api PRIVATE "${DCS_GAME_ROOT}/API/include")
set_target_properties(object_api PROPERTIES RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_CURRENT_BINARY_DIR}")

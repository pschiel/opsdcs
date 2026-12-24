cmake_minimum_required(VERSION 3.21)
project(curtiss_f_efm LANGUAGES CXX)

set(DCS_GAME_ROOT "$ENV{DCS_GAME_ROOT}" CACHE PATH "DCS World installation root")
if(NOT EXISTS "${DCS_GAME_ROOT}/API/include/FM/wHumanCustomPhysicsAPI.h")
    message(FATAL_ERROR "Set DCS_GAME_ROOT to a DCS World installation containing API/include/FM")
endif()

add_library(curtiss_f_efm SHARED
    src/exports.cpp
    src/aircraft.cpp)
target_include_directories(curtiss_f_efm PRIVATE src)
target_compile_features(curtiss_f_efm PRIVATE cxx_std_17)
target_include_directories(curtiss_f_efm PRIVATE "${DCS_GAME_ROOT}/API/include")
install(TARGETS curtiss_f_efm RUNTIME DESTINATION bin)

cmake_minimum_required(VERSION 3.21)
project(kitt_efm LANGUAGES CXX)

set(DCS_GAME_ROOT "$ENV{DCS_GAME_ROOT}" CACHE PATH "DCS World installation root")
if(NOT EXISTS "${DCS_GAME_ROOT}/API/include/FM/wHumanCustomPhysicsAPI.h")
    message(FATAL_ERROR "Set DCS_GAME_ROOT to a DCS World installation containing API/include/FM")
endif()

add_library(kitt_efm SHARED
    src/exports.cpp
    src/aircraft.cpp
    src/fm/chassis.cpp
    src/fm/flight.cpp
    src/fm/jet.cpp
    src/fm/suspension_log.cpp
    src/fm/turbo.cpp
    src/fm/ski.cpp
    src/cockpit/bake_indicator.cpp
    src/cockpit/camera.cpp
    src/cockpit/moving_map.cpp
    src/cockpit/music.cpp
    src/sound/sounder.cpp)
target_include_directories(kitt_efm PRIVATE src)
target_compile_features(kitt_efm PRIVATE cxx_std_17)
target_include_directories(kitt_efm PRIVATE "${DCS_GAME_ROOT}/API/include")
target_link_libraries(kitt_efm PRIVATE winmm)
install(TARGETS kitt_efm RUNTIME DESTINATION bin)

cmake_minimum_required(VERSION 3.21)
project(debug_mod_efm LANGUAGES C CXX)

set(DCS_GAME_ROOT "$ENV{DCS_GAME_ROOT}" CACHE PATH "DCS World installation root")
if(NOT EXISTS "${DCS_GAME_ROOT}/API/include/FM/wHumanCustomPhysicsAPI.h")
    message(FATAL_ERROR "Set DCS_GAME_ROOT to a DCS World installation containing API/include/FM")
endif()

# MinHook for the D3D11 texture swap of the radar pictures (src/cockpit/radar_texture.cpp).
include(FetchContent)
FetchContent_Declare(minhook
    EXCLUDE_FROM_ALL # no MinHook files in cmake --install
    GIT_REPOSITORY https://github.com/TsudaKageyu/minhook.git
    GIT_TAG v1.3.4)
FetchContent_MakeAvailable(minhook)

add_library(debug_efm SHARED
    src/exports.cpp
    src/aircraft.cpp
    src/cockpit/air_radar_pages.cpp
    src/cockpit/ground_radar.cpp
    src/cockpit/radar_texture.cpp
    src/cockpit/radio.cpp
    src/cockpit/sync_device.cpp)
target_include_directories(debug_efm PRIVATE src)
target_compile_features(debug_efm PRIVATE cxx_std_17)
target_include_directories(debug_efm PRIVATE "${DCS_GAME_ROOT}/API/include")
target_link_libraries(debug_efm PRIVATE minhook d3d11)
install(TARGETS debug_efm RUNTIME DESTINATION bin)

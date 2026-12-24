cmake_minimum_required(VERSION 3.28)
project(flying_carpet_efm LANGUAGES C CXX)

set(DCS_GAME_ROOT "$ENV{DCS_GAME_ROOT}" CACHE PATH "DCS World installation root")
if(NOT EXISTS "${DCS_GAME_ROOT}/API/include/FM/wHumanCustomPhysicsAPI.h")
    message(FATAL_ERROR "Set DCS_GAME_ROOT to a DCS World installation containing API/include/FM")
endif()

# EFM callbacks plus the native cockpit classes registered from ed_module_initialize:
# Bake indicator and touch input, camera and moving map, texture replacement and window capture.
include(FetchContent)
FetchContent_Declare(minhook
    EXCLUDE_FROM_ALL # no MinHook files in cmake --install
    GIT_REPOSITORY https://github.com/TsudaKageyu/minhook.git
    GIT_TAG v1.3.4)
FetchContent_MakeAvailable(minhook)

add_library(flying_carpet_efm SHARED
    src/exports.cpp
    src/aircraft.cpp
    src/cockpit/bake_indicator.cpp
    src/cockpit/indicator_touch.cpp
    src/cockpit/texture_replace.cpp
    src/cockpit/window_capture.cpp
    src/cockpit/camera.cpp
    src/cockpit/moving_map.cpp
    src/cockpit/link16.cpp)
target_include_directories(flying_carpet_efm PRIVATE src)
target_compile_features(flying_carpet_efm PRIVATE cxx_std_17)
target_include_directories(flying_carpet_efm PRIVATE "${DCS_GAME_ROOT}/API/include")
# cockpit/window_capture.cpp: Windows Graphics Capture through C++/WinRT (Windows SDK).
target_compile_options(flying_carpet_efm PRIVATE $<$<CXX_COMPILER_ID:MSVC>:/EHsc /bigobj>)
target_link_libraries(flying_carpet_efm PRIVATE minhook d3d11 dxgi dwmapi windowsapp)

# Optional extra FM source file, given by path; normal builds leave it empty. It defines
# flying_carpet_local_fm_extension(bool), called on configure (true) and release (false).
set(FLYING_CARPET_LOCAL_FM_EXTENSION "" CACHE FILEPATH "Optional extra FM source file")
if(FLYING_CARPET_LOCAL_FM_EXTENSION)
    if(NOT EXISTS "${FLYING_CARPET_LOCAL_FM_EXTENSION}")
        message(FATAL_ERROR "FM extension source not found: ${FLYING_CARPET_LOCAL_FM_EXTENSION}")
    endif()
    target_sources(flying_carpet_efm PRIVATE "${FLYING_CARPET_LOCAL_FM_EXTENSION}")
    target_compile_definitions(flying_carpet_efm PRIVATE FLYING_CARPET_LOCAL_FM_EXTENSION)
endif()
install(TARGETS flying_carpet_efm RUNTIME DESTINATION bin)

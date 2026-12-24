// Moves a draw argument of every aircraft whose type the plugin declares, through the official object API.
// Build and installation: README.md. Callbacks and types: $DCS_GAME_ROOT/API/include/ed_object_access.h.
#include <cmath>
#include <cstdint>  // ed_object_access.h uses uint64_t without including it
#include <type_traits>

#include "ed_object_access.h"

#define EXPORT extern "C" __declspec(dllexport)

namespace {
constexpr int ARGUMENT = 383;  // choose one that nothing else writes
const ed_object_api_entry *api = nullptr;

// Own data of one aircraft. DCS keeps the pointer in its cookie between the calls.
struct Aircraft {
    double created = -1.0;
};
}

// Called once after DCS has loaded the DLL, before the first object exists.
EXPORT void ed_setup_object_api(const ed_object_api_entry *entry) { api = entry; }

EXPORT void ed_on_object_create(ED_OBJECT_HANDLE, uint64_t &cookie) {
    cookie = reinterpret_cast<uint64_t>(new Aircraft);
}

// Called for each aircraft about 50 times per second of model time. t is the model time in seconds.
EXPORT void ed_on_object_simulate(ED_OBJECT_HANDLE handle, uint64_t &cookie, double t) {
    auto *aircraft = reinterpret_cast<Aircraft *>(cookie);
    if (!api || !aircraft) return;
    if (aircraft->created < 0.0) aircraft->created = t;
    const double age = t - aircraft->created;
    if (static_cast<size_t>(ARGUMENT) < api->ed_get_object_args(handle).size)
        api->ed_set_single_arg(handle, ARGUMENT, static_cast<float>(0.5 - 0.5 * std::cos(age)));
}

EXPORT void ed_on_object_destroy(ED_OBJECT_HANDLE, uint64_t &cookie) {
    delete reinterpret_cast<Aircraft *>(cookie);
    cookie = 0;
}

// Wrong signatures would also be exported. These checks turn them into build errors.
static_assert(std::is_same_v<decltype(&ed_setup_object_api), PFN_ED_SETUP_OBJECT_API>);
static_assert(std::is_same_v<decltype(&ed_on_object_create), PFN_ED_ON_OBJECT_CREATE>);
static_assert(std::is_same_v<decltype(&ed_on_object_simulate), PFN_ED_ON_OBJECT_SIMULATE>);
static_assert(std::is_same_v<decltype(&ed_on_object_destroy), PFN_ED_ON_OBJECT_DESTROY>);

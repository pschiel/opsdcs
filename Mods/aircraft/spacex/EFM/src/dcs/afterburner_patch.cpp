/*
 * dcs/afterburner_patch.cpp - per-nozzle afterburner flames.
 *
 * DCS draws one afterburner flame per engines_nozzles entry and reads its level from draw argument 29
 * (engine 1) or 28 (engine 2) through one call in DCS.exe. That call is redirected through a small stub
 * to hook(): for this aircraft it returns the level of the nozzle being drawn, for every other aircraft
 * the original value. Depends on the DCS.exe code and object layout: the call site must match the
 * signature exactly once and its target the getter prefix, otherwise nothing is patched and the flames
 * follow 28/29 as before. set(false) restores the call; the stub page stays allocated for reuse.
 */

#include "dcs/afterburner_patch.h"

#include "dcs/dcs.h"

#include <atomic>
#include <cstdint>
#include <cstring>

namespace super_heavy::afterburner_patch
{
namespace
{
constexpr int ANY = -1;
// Call of the flame level getter, at call_offset.
constexpr int site_signature[] = {
    0x8B, 0x8E, 0x58, 0x01, 0x00, 0x00, 0x41, 0x0F, 0xB6, 0x90, 0x19, 0x08, 0x00, 0x00, 0x80, 0xFA,
    0x03, 0x73, 0x07, 0x85, 0xC9, 0x0F, 0x95, 0xC2, 0xEB, 0x0D, 0x8D, 0x42, 0xFF, 0x99, 0x2B, 0xC2,
    0xD1, 0xF8, 0x3B, 0xC8, 0x0F, 0x9F, 0xC2, 0x49, 0x8B, 0xC8, 0xE8, ANY, ANY, ANY, ANY, 0x48,
    0x8B, 0x4E, 0x08, 0x44, 0x0F, 0x28, 0xF8,
};
constexpr std::size_t site_size = sizeof(site_signature) / sizeof(site_signature[0]);
constexpr std::size_t call_offset = 42;
// Start of the getter.
constexpr int getter_signature[] = {
    0x80, 0xB9, 0x19, 0x08, 0x00, 0x00, 0x02, 0x73, ANY, 0x4C, 0x8B, 0x81, 0x58, 0x07, 0x00, 0x00,
};
constexpr std::size_t getter_size = sizeof(getter_signature) / sizeof(getter_signature[0]);
// Aircraft object: argument buffer pointer, vector of nozzle objects (begin, end) in descriptor order.
constexpr std::size_t ARGS_OFFSET = 0x758;
constexpr std::size_t NOZZLES_BEGIN = 0x1400;
constexpr std::size_t NOZZLES_END = 0x1408;

using Getter = float (*)(void* object, bool second);

Getter original = nullptr;
unsigned char* call_site = nullptr;   // the call while redirected
std::int32_t original_rel = 0;
unsigned char* stub = nullptr;

std::atomic<const float*> own_args{nullptr};
std::atomic<std::size_t> level_count{0};
float levels[MAX_NOZZLES] = {};
std::atomic<bool> identified{false};

float hook(void* object, bool second, void* nozzle)
{
    const float value = original(object, second);
    const float* own = own_args.load(std::memory_order_relaxed);
    if (!own || !object) return value;
    auto* base = static_cast<unsigned char*>(object);
    if (*reinterpret_cast<const float* const*>(base + ARGS_OFFSET) != own) return value;
    void* const* begin = *reinterpret_cast<void* const* const*>(base + NOZZLES_BEGIN);
    void* const* end = *reinterpret_cast<void* const* const*>(base + NOZZLES_END);
    const std::size_t count = level_count.load(std::memory_order_relaxed);
    for (std::size_t i = 0; i < count && begin + i < end; ++i) {
        if (begin[i] != nozzle) continue;
        if (!identified.exchange(true)) {
            dcs::log(LOG_CATEGORY, "afterburner patch: own aircraft found, %lld nozzles",
                     static_cast<long long>(end - begin));
        }
        return levels[i];
    }
    return value;
}

bool matches(const unsigned char* code, const int* signature, std::size_t size)
{
    for (std::size_t i = 0; i < size; ++i) {
        if (signature[i] != ANY && code[i] != signature[i]) return false;
    }
    return true;
}

bool text_section(unsigned char* base, unsigned char*& begin, std::size_t& size)
{
    auto* dos = reinterpret_cast<IMAGE_DOS_HEADER*>(base);
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) return false;
    auto* nt = reinterpret_cast<IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE) return false;
    IMAGE_SECTION_HEADER* section = IMAGE_FIRST_SECTION(nt);
    for (WORD i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++section) {
        if (std::memcmp(section->Name, ".text", 6) == 0) {
            begin = base + section->VirtualAddress;
            size = section->Misc.VirtualSize;
            return true;
        }
    }
    return false;
}

// The call instruction, or nullptr unless exactly one site matches and its target is the getter.
unsigned char* find_call(unsigned char* base)
{
    unsigned char* text = nullptr;
    std::size_t text_size = 0;
    if (!text_section(base, text, text_size) || text_size < site_size) {
        dcs::log(LOG_CATEGORY, "afterburner patch: no .text section in DCS.exe");
        return nullptr;
    }
    unsigned char* found = nullptr;
    int count = 0;
    for (std::size_t i = 0; i + site_size <= text_size; ++i) {
        if (!matches(text + i, site_signature, site_size)) continue;
        found = text + i + call_offset;
        ++count;
    }
    if (count != 1) {
        dcs::log(LOG_CATEGORY, "afterburner patch: %d matching sites in DCS.exe, not patching", count);
        return nullptr;
    }
    std::int32_t rel = 0;
    std::memcpy(&rel, found + 1, sizeof(rel));
    unsigned char* target = found + 5 + rel;
    if (target < text || target + getter_size > text + text_size ||
        !matches(target, getter_signature, getter_size)) {
        dcs::log(LOG_CATEGORY, "afterburner patch: call target is not the flame getter, not patching");
        return nullptr;
    }
    return found;
}

// An executable page within rel32 reach below `anchor`.
unsigned char* allocate_stub(unsigned char* anchor)
{
    SYSTEM_INFO info{};
    GetSystemInfo(&info);
    const std::uintptr_t granularity = info.dwAllocationGranularity;
    const std::uintptr_t from = reinterpret_cast<std::uintptr_t>(anchor) & ~(granularity - 1);
    const std::uintptr_t limit = from > 0x7FF00000u ? from - 0x7FF00000u : granularity;
    for (std::uintptr_t address = from - granularity; address > limit; address -= granularity) {
        MEMORY_BASIC_INFORMATION region{};
        if (!VirtualQuery(reinterpret_cast<void*>(address), &region, sizeof(region))) break;
        if (region.State != MEM_FREE) continue;
        void* page = VirtualAlloc(reinterpret_cast<void*>(address), 4096, MEM_RESERVE | MEM_COMMIT,
                                  PAGE_EXECUTE_READWRITE);
        if (page) return static_cast<unsigned char*>(page);
    }
    return nullptr;
}

bool write_rel(unsigned char* call, std::int32_t rel)
{
    DWORD old_protect = 0;
    if (!VirtualProtect(call + 1, sizeof(rel), PAGE_EXECUTE_READWRITE, &old_protect)) {
        dcs::log(LOG_CATEGORY, "afterburner patch: VirtualProtect failed");
        return false;
    }
    std::memcpy(call + 1, &rel, sizeof(rel));
    VirtualProtect(call + 1, sizeof(rel), old_protect, &old_protect);
    FlushInstructionCache(GetCurrentProcess(), call, 5);
    return true;
}
}

void set(bool enable)
{
    if (enable == (call_site != nullptr)) return;
    if (!enable) {
        own_args.store(nullptr);
        if (write_rel(call_site, original_rel)) {
            dcs::log(LOG_CATEGORY, "afterburner patch: restored");
            call_site = nullptr;
        }
        return;
    }
    auto* base = reinterpret_cast<unsigned char*>(GetModuleHandleW(nullptr));
    if (!base) return;
    unsigned char* call = find_call(base);
    if (!call) return;
    if (!stub) stub = allocate_stub(base);
    if (!stub) {
        dcs::log(LOG_CATEGORY, "afterburner patch: no stub memory near DCS.exe, not patching");
        return;
    }
    // mov r8, rsi (the nozzle object as third argument); mov rax, hook; jmp rax
    const auto target = reinterpret_cast<std::uint64_t>(&hook);
    unsigned char code[16] = {0x4C, 0x8B, 0xC6, 0x48, 0xB8};
    std::memcpy(code + 5, &target, sizeof(target));
    code[13] = 0xFF;
    code[14] = 0xE0;
    std::memcpy(stub, code, 15);
    FlushInstructionCache(GetCurrentProcess(), stub, 15);

    std::memcpy(&original_rel, call + 1, sizeof(original_rel));
    original = reinterpret_cast<Getter>(call + 5 + original_rel);
    const std::int64_t rel = stub - (call + 5);
    if (rel < INT32_MIN || rel > INT32_MAX) {
        dcs::log(LOG_CATEGORY, "afterburner patch: stub out of rel32 reach, not patching");
        return;
    }
    identified.store(false);
    if (write_rel(call, static_cast<std::int32_t>(rel))) {
        call_site = call;
        dcs::log(LOG_CATEGORY, "afterburner patch: applied");
    }
}

void update(const float* args, const float* values, std::size_t count)
{
    if (count > MAX_NOZZLES) count = MAX_NOZZLES;
    for (std::size_t i = 0; i < count; ++i) levels[i] = values[i];
    level_count.store(count, std::memory_order_relaxed);
    own_args.store(args, std::memory_order_relaxed);
}
}

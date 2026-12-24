/*
 * dcs/speed_patch.cpp - TEMPORARY removal of the 1000 m/s speed limit of FMBase.dll, in memory.
 * Affects every aircraft in this DCS process. Located by code pattern, patched only on exactly one
 * match, restored on release.
 */

#include "dcs/speed_patch.h"

#include "dcs/dcs.h"

#include <cstdint>
#include <cstring>

namespace super_heavy::speed_patch
{
namespace
{
constexpr int ANY = -1;
// The patched branch is the last two bytes.
constexpr int signature[] = {
    0xF2, 0x0F, 0x59, 0xC9, 0xF2, 0x0F, 0x58, 0xD0, 0x0F, 0x57, 0xC0, 0xF2, 0x0F, 0x58, 0xD1, 0x66,
    0x0F, 0x2E, 0xC2, 0x77, 0x06, 0x66, 0x0F, 0x51, 0xC2, 0xEB, 0x08, 0x0F, 0x28, 0xC2, 0xE8, ANY,
    ANY, ANY, ANY, 0x66, 0x0F, 0x2F, 0x05, ANY, ANY, ANY, ANY, 0x77, ANY,
};
constexpr std::size_t signature_size = sizeof(signature) / sizeof(signature[0]);
constexpr std::size_t compare_offset = signature_size - 10;
constexpr std::size_t branch_offset = signature_size - 2;
constexpr double LIMIT = 1000.0;

unsigned char* patched = nullptr;   // the branch while patched
unsigned char original[2] = {};

bool matches(const unsigned char* code)
{
    for (std::size_t i = 0; i < signature_size; ++i) {
        if (signature[i] != ANY && code[i] != signature[i]) return false;
    }
    return true;
}

// The .text section of a loaded module, from its PE headers.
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

// The ja of the speed check, or nullptr unless exactly one site matches.
unsigned char* find_check(unsigned char* base, std::size_t image_size)
{
    unsigned char* text = nullptr;
    std::size_t text_size = 0;
    if (!text_section(base, text, text_size) || text_size < signature_size) {
        dcs::log(LOG_CATEGORY, "speed patch: no .text section in FMBase.dll");
        return nullptr;
    }
    unsigned char* found = nullptr;
    int count = 0;
    for (std::size_t i = 0; i + signature_size <= text_size; ++i) {
        unsigned char* code = text + i;
        if (!matches(code)) continue;
        std::int32_t disp = 0;
        std::memcpy(&disp, code + compare_offset + 4, sizeof(disp));
        unsigned char* constant = code + compare_offset + 8 + disp;
        if (constant < base || constant + sizeof(double) > base + image_size) continue;
        double value = 0.0;
        std::memcpy(&value, constant, sizeof(value));
        if (value != LIMIT) continue;
        found = code + branch_offset;
        ++count;
    }
    if (count != 1) {
        dcs::log(LOG_CATEGORY, "speed patch: %d matching sites in FMBase.dll, not patching", count);
        return nullptr;
    }
    return found;
}

bool write_code(unsigned char* target, const unsigned char bytes[2])
{
    DWORD old_protect = 0;
    if (!VirtualProtect(target, 2, PAGE_EXECUTE_READWRITE, &old_protect)) {
        dcs::log(LOG_CATEGORY, "speed patch: VirtualProtect failed");
        return false;
    }
    target[0] = bytes[0];
    target[1] = bytes[1];
    VirtualProtect(target, 2, old_protect, &old_protect);
    FlushInstructionCache(GetCurrentProcess(), target, 2);
    return true;
}
}

void set(bool enable)
{
    if (enable == (patched != nullptr)) return;
    if (!enable) {
        if (write_code(patched, original)) {
            dcs::log(LOG_CATEGORY, "speed patch: restored");
            patched = nullptr;
        }
        return;
    }
    auto* base = reinterpret_cast<unsigned char*>(dcs::module(L"FMBase.dll"));
    if (!base) {
        dcs::log(LOG_CATEGORY, "speed patch: FMBase.dll not loaded");
        return;
    }
    auto* nt = reinterpret_cast<IMAGE_NT_HEADERS*>(base + reinterpret_cast<IMAGE_DOS_HEADER*>(base)->e_lfanew);
    unsigned char* ja = find_check(base, nt->OptionalHeader.SizeOfImage);
    if (!ja) return;
    original[0] = ja[0];
    original[1] = ja[1];
    const unsigned char nops[2] = {0x90, 0x90};
    if (write_code(ja, nops)) {
        patched = ja;
        dcs::log(LOG_CATEGORY, "speed patch: applied");
    }
}
}

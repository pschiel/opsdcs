/*
 * dcs/cockpit_classes.h - layouts for native cockpit classes registered through the edCore
 * factory registry: object sizes, vtable slots, factory records and export signatures.
 *
 * Current-build values. Recheck after DCS updates.
 */

#pragma once

#include <cstddef>
#include <cstdint>

namespace dcs
{
// cockpit::avLuaDevice ---------------------------------------------------------------------

inline constexpr std::size_t AV_LUA_DEVICE_SIZE = 0xC0;
inline constexpr std::size_t AV_LUA_DEVICE_VTABLE_SLOTS = 16;
inline constexpr std::size_t RUNTIME_TYPE_KEY_OFFSET = 0x10; // Identifier copied in by the factory
inline constexpr std::size_t DEVICE_SET_COMMAND_SLOT = 4;
inline constexpr std::size_t DEVICE_ON_COCKPIT_EVENT_SLOT = 5;
inline constexpr std::size_t DEVICE_UPDATE_SLOT = 6;
inline constexpr std::size_t DEVICE_POST_INITIALIZE_SLOT = 7;
inline constexpr std::size_t DEVICE_NET_STREAM_SLOT = 12;

// edCore factory registry ------------------------------------------------------------------

// Class identifier; the registry key is the RTTI-style type name ("class <Namespace>::<Class>").
struct Identifier
{
    void* token;
};

struct IdentifierNode
{
    IdentifierNode* next;
    IdentifierNode* previous;
    void* token;
};

struct FactoryVtable;

struct Factory
{
    const FactoryVtable* vtable;
    std::uint32_t reference_count;
    std::uint32_t padding;
    IdentifierNode* sentinel;
    std::uint64_t identifier_count;
};

struct FactoryVtable
{
    void (*final_release)(Factory*);
    void* (*deleting_destructor)(Factory*, unsigned int);
    void* (*create)(Factory*, const Identifier*);
    void (*destroy)(Factory*, void*);
};

static_assert(sizeof(Identifier) == 0x08);
static_assert(sizeof(IdentifierNode) == 0x18);
static_assert(sizeof(Factory) == 0x20);

// edCore exports for factory registration.
struct FactoryRegistryApi
{
    void* (*construct_identifier)(Identifier*, const char*) = nullptr;
    void (*add_identifier)(Factory*, const Identifier*) = nullptr;
    void (*remove_identifier)(Factory*, const Identifier*) = nullptr;
    void (*get_registry)(void**) = nullptr;
    void (*add_factory)(void*, Factory*) = nullptr;
    void (*remove_factory)(void*, Factory*) = nullptr;
};

inline constexpr char IDENTIFIER_CONSTRUCTOR[] = "??0Identifier@Common@@QEAA@PEBD@Z";
inline constexpr char FACTORY_ADD_IDENTIFIER[] = "?addIdentifier@Factory@Common@@QEAAXAEBVIdentifier@2@@Z";
inline constexpr char FACTORY_REMOVE_IDENTIFIER[] = "?removeIdentifier@Factory@Common@@QEAAXAEBVIdentifier@2@@Z";
inline constexpr char GET_REGISTRY[] = "?getRegistry@@YAXPEAPEAVFactoryManager@Common@@@Z";
inline constexpr char REGISTRY_ADD_FACTORY[] = "?addFactory@FactoryManager@Common@@IEAAXPEAVFactory@2@@Z";
inline constexpr char REGISTRY_REMOVE_FACTORY[] = "?removeFactory@FactoryManager@Common@@QEAAXPEAVFactory@2@@Z";
inline constexpr char AV_LUA_DEVICE_CONSTRUCTOR[] = "??0avLuaDevice@cockpit@@QEAA@XZ";
inline constexpr char AV_LUA_DEVICE_DESTRUCTOR[] = "??1avLuaDevice@cockpit@@UEAA@XZ";
}

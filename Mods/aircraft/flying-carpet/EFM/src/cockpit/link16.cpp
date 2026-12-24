/*
 * link16.cpp - receive-only datalink terminals for an EFM aircraft.
 *
 * Builds one receiver per datalink frequency on the player aircraft, reads the messages
 * that arrive each frame and passes them on unparsed through a ring of cockpit parameters.
 * The Lua device Cockpit/Scripts/Radio/Link16.lua parses them.
 * aircraft.cpp calls link16::update from simulate and link16::release on FM and module release.
 * AI units transmit only with EPLRS on; an AWACS sends surveillance tracks only with its
 * AWACS task. In multiplayer, remote units are received like local ones.
 *
 * Parameters:
 *   LINK16_STATUS     0 no terminal, 1 receiving
 *   LINK16_MSG_SEQ    number of messages received so far
 *   LINK16_MSG_nn     message seq is in slot ((seq - 1) % LINK16_MESSAGE_RING) + 1, as
 *                     "<terminal type>,<sender object id>,<message text>"
 */

#include "cockpit/cockpit.h"
#include "dcs/dcs.h"

#include <malloc.h>

#include <algorithm>
#include <cstdio>
#include <cstring>
#include <string>

namespace flying_carpet::link16
{
namespace
{
using namespace dcs;

constexpr char LOG_CATEGORY[] = "FlyingCarpet.Link16";

// Message ring size; must match MESSAGE_RING in Radio/Link16.lua.
constexpr int LINK16_MESSAGE_RING = 64;

// Receivers, one per datalink type. Frequency and bandwidth must match the senders'.
struct TerminalSetup
{
    int type;
    double frequency;
    double bandwidth;
};
constexpr TerminalSetup LINK16_TYPES[] = {
    { 1, 422750000.0, 20000.0 },    // EPLRS/SADL band: J2.2, J13.2, K05.01
    { 2, 1092500000.0, 3000000.0 }, // Link 16 band: TADIL J,16 / J,23 / J,60
};
constexpr unsigned LINK16_COMM_NET = 0x400;       // datalink traffic class; senders transmit on it
constexpr double MIDS_POWER = 100.0;              // W, as the F-16's MIDS
constexpr double MIDS_SENSITIVITY = 0.0000025;    // V/m, as the F-16's MIDS
constexpr double MIDS_FREQUENCY_ACCURACY = 100.0; // Hz, as the F-16's MIDS

// Object sizes and offsets in the current DCS build; recheck after updates.
constexpr std::size_t TRANSIVER_OWNER_SIZE = 0x2B8; // radio
constexpr std::size_t COMMUNICATOR_SIZE = 0x340;    // datalink terminal
constexpr std::size_t DESC_BUFFER_SIZE = 0x100;     // radio performance data, generous
constexpr std::size_t LINK_BUFFER_SIZE = 0x40;      // owner reference, generous
constexpr std::size_t LINK_HOST_OFFSET = 0x100;     // aircraft -> its reference target
constexpr std::size_t COCKPIT_CONTEXTS = 3;         // cockpit contexts searched for the aircraft
constexpr std::size_t CONTEXT_HOST_OFFSET = 0x28;   // cockpit context -> aircraft reference target
constexpr std::size_t QUEUE_HEAD_OFFSET = 0x2F0;    // terminal -> received message list
constexpr std::size_t NODE_SENDER_OFFSET = 0x10;    // list entry -> sender object id
constexpr std::size_t NODE_TEXT_OFFSET = 0x88;      // list entry -> message text
// Radio settings (vtable slots).
constexpr std::size_t TRX_SET_BODY = 0x18 / 8, TRX_SET_FREQUENCY = 0x80 / 8, TRX_SET_BANDWIDTH = 0x90 / 8,
    TRX_SET_MODULATION = 0x98 / 8, TRX_SET_RECEIVER_ON = 0xD8 / 8, TRX_SET_DEVICES = 0x110 / 8,
    TRX_SET_FREQ_SELECTIVITY = 0x118 / 8;

constexpr std::size_t MAX_QUEUE_READ = 128;       // the terminal keeps at most 100 messages
constexpr std::size_t MAX_TEXT = 192;

// Short text (up to 15 characters) in the string form DCS expects.
struct EdString
{
    char buffer[16];
    std::size_t size;
    std::size_t capacity;
};

using VoidMethodFn = void (*)(void*);
using DescCtorFn = void* (*)(void*, const EdString*, double, double, const void*);
using CommCtorFn = void* (*)(void*, void*, unsigned, unsigned, void*, int, void*);
using SetBitsFn = void (*)(void*, const std::uint32_t*);
using LinkSetFn = void (*)(void*, void*);

// DCS functions to find the aircraft and build the terminals.
struct Api
{
    VoidMethodFn transiver_ctor{}, transiver_dtor{}, link_ctor{};
    DescCtorFn tx_desc_ctor{}, rx_desc_ctor{};
    CommCtorFn comm_ctor{};
    SetBitsFn set_receiver_bits{};
    LinkSetFn link_set{};
    void* const* cockpit_contexts{}; // player cockpit contexts

    // Resolves once wRadio.dll, edCore.dll and CockpitBase.dll are loaded; false
    // (and modules_loaded false) before.
    bool resolve(bool& modules_loaded)
    {
        HMODULE radio = module(L"wRadio.dll");
        HMODULE core = module(L"edCore.dll");
        HMODULE cockpit = module(L"CockpitBase.dll");
        modules_loaded = radio && core && cockpit;
        if (!modules_loaded) return false;
        bool ok = true;
        ok &= dcs::resolve(transiver_ctor, radio, "??_FwTransiverOwner@@QEAAXXZ", LOG_CATEGORY);
        ok &= dcs::resolve(transiver_dtor, radio, "??1wTransiverOwner@@UEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(tx_desc_ctor, radio, "??0TransmitterDesc@@QEAA@AEBV?$basic_string@D@ed@@NNPEBVwRadioAntenna@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(rx_desc_ctor, radio, "??0ReceiverDesc@@QEAA@AEBV?$basic_string@D@ed@@NNPEBVwRadioAntenna@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(comm_ctor, radio, "??0wDatalinkCommunicator@@QEAA@V?$cPointerTemplate@VMovingObject@@@@IIPEAVIwTransiver@@W4DatalinkTypes@@PEAVNetSendTransiverStatus@0@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(set_receiver_bits, radio, "?setEnabledReceiverBits@wDatalinkCommunicator@@UEAAXAEBV?$bitset@$0CA@@std@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(link_ctor, core, "??0LinkBase@@QEAA@XZ", LOG_CATEGORY);
        ok &= dcs::resolve(link_set, core, "?Set@LinkBase@@IEAAXPEAVLinkHost@@@Z", LOG_CATEGORY);
        ok &= dcs::resolve(cockpit_contexts, cockpit, "?contexts_ptr@ccCockpitContext@cockpit@@0PAPEAV12@A", LOG_CATEGORY);
        return ok;
    }
};

// Copy of one received message.
struct QueuedMessage
{
    const void* node;
    std::uint32_t sender;
    char text[MAX_TEXT];
};

// One receive terminal per datalink type.
struct Terminal
{
    int type;
    double frequency;
    double bandwidth;
    void* transiver = nullptr;    // radio
    void* communicator = nullptr; // datalink terminal with the received message list
    const void* last_node = nullptr; // last processed queue message
    std::string last_text;
};

Api api{};
enum class ApiState { Unresolved, Ready, Disabled };
ApiState api_state = ApiState::Unresolved;
void* carrier = nullptr; // the player aircraft
Terminal terminals[] = {
    { LINK16_TYPES[0].type, LINK16_TYPES[0].frequency, LINK16_TYPES[0].bandwidth },
    { LINK16_TYPES[1].type, LINK16_TYPES[1].frequency, LINK16_TYPES[1].bandwidth },
};
bool build_failed = false;                          // stop retrying after a fault
alignas(16) std::uint8_t tx_desc[DESC_BUFFER_SIZE]; // transmitter performance, shared
alignas(16) std::uint8_t rx_desc[DESC_BUFFER_SIZE]; // receiver performance, shared
bool descs_built = false;

QueuedMessage queue_copy[MAX_QUEUE_READ];  // messages of one terminal, read this frame

// Message ring parameters.
bool handles_ready = false;
void* status_handle = nullptr;
void* sequence_handle = nullptr;
void* ring_handles[LINK16_MESSAGE_RING]{};
double sequence = 0;                       // messages published so far

EdString short_string(const char* text)
{
    EdString s{};
    s.size = std::min<std::size_t>(std::strlen(text), 15);
    std::memcpy(s.buffer, text, s.size);
    s.capacity = 15;
    return s;
}

// The player aircraft: the first cockpit context with an aircraft, or nullptr.
void* find_carrier()
{
    __try
    {
        for (std::size_t i = 0; i < COCKPIT_CONTEXTS; ++i)
        {
            void* context = api.cockpit_contexts[i];
            void* host = context ? *at<void*>(context, CONTEXT_HOST_OFFSET) : nullptr;
            if (host) return static_cast<std::uint8_t*>(host) - LINK_HOST_OFFSET;
        }
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
    }
    return nullptr;
}

// Terminal ---------------------------------------------------------------------------

// Builds the radio and the datalink terminal of one type on the aircraft.
void build_terminal_unsafe(Terminal& terminal, void* owner)
{
    void*& transiver = terminal.transiver;
    void*& communicator = terminal.communicator;
    if (!descs_built)
    {
        const EdString name = short_string("Carpet MIDS");
        api.tx_desc_ctor(tx_desc, &name, MIDS_POWER, MIDS_FREQUENCY_ACCURACY, nullptr);
        api.rx_desc_ctor(rx_desc, &name, MIDS_SENSITIVITY, MIDS_FREQUENCY_ACCURACY, nullptr);
        descs_built = true;
    }

    // Radio, carried by the aircraft.
    transiver = _aligned_malloc(TRANSIVER_OWNER_SIZE, 16);
    std::memset(transiver, 0, TRANSIVER_OWNER_SIZE);
    api.transiver_ctor(transiver);
    vcall<void (*)(void*, void*)>(transiver, TRX_SET_BODY)(transiver, owner);

    // Owner reference for the terminal; the terminal takes over this copy.
    alignas(16) std::uint8_t link[LINK_BUFFER_SIZE]{};
    api.link_ctor(link);
    api.link_set(link, static_cast<std::uint8_t*>(owner) + LINK_HOST_OFFSET);
    // Terminal on that radio: receive only (transmit 0, receive the datalink traffic class).
    communicator = _aligned_malloc(COMMUNICATOR_SIZE, 16);
    std::memset(communicator, 0, COMMUNICATOR_SIZE);
    api.comm_ctor(communicator, link, 0, LINK16_COMM_NET, transiver, terminal.type, nullptr);

    // Tune the radio and switch the receiver on.
    vcall<void (*)(void*, const void*, const void*)>(transiver, TRX_SET_DEVICES)(transiver, tx_desc, rx_desc);
    vcall<void (*)(void*, double)>(transiver, TRX_SET_FREQUENCY)(transiver, terminal.frequency);
    vcall<void (*)(void*, double)>(transiver, TRX_SET_BANDWIDTH)(transiver, terminal.bandwidth);
    vcall<void (*)(void*, int)>(transiver, TRX_SET_MODULATION)(transiver, 0);
    vcall<void (*)(void*, bool, bool)>(transiver, TRX_SET_FREQ_SELECTIVITY)(transiver, false, false);
    vcall<void (*)(void*, bool)>(transiver, TRX_SET_RECEIVER_ON)(transiver, true);

    // Accept messages on all receivers of the terminal.
    const std::uint32_t all_receivers = 0xFFFFFFFFu;
    api.set_receiver_bits(communicator, &all_receivers);
}

// Builds a terminal; false when DCS faulted (wrong build/offsets).
bool build_terminal(Terminal& terminal, void* owner)
{
    __try
    {
        build_terminal_unsafe(terminal, owner);
        return true;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return false;
    }
}

// Removes the terminal and its radio and frees them.
void destroy_terminal(Terminal& terminal)
{
    __try
    {
        if (terminal.communicator)
        {
            vcall<void* (*)(void*, unsigned)>(terminal.communicator, 0)(terminal.communicator, 0); // destructor without delete
            _aligned_free(terminal.communicator);
        }
        if (terminal.transiver)
        {
            vcall<void (*)(void*, void*)>(terminal.transiver, TRX_SET_BODY)(terminal.transiver, nullptr);
            api.transiver_dtor(terminal.transiver);
            _aligned_free(terminal.transiver);
        }
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        log(LOG_CATEGORY, "terminal destroy faulted");
    }
    terminal.communicator = nullptr;
    terminal.transiver = nullptr;
    terminal.last_node = nullptr;
    terminal.last_text.clear();
}

void destroy_terminals()
{
    bool any = false;
    for (Terminal& terminal : terminals)
    {
        any = any || terminal.communicator;
        destroy_terminal(terminal);
    }
    if (any) log(LOG_CATEGORY, "terminals destroyed");
}

// True once the terminals are built.
bool terminals_ready()
{
    return terminals[0].communicator != nullptr;
}

// Queue ------------------------------------------------------------------------------

// Copies node, sender and text of every queued message, oldest first. The terminal keeps
// the newest 100 and drops the oldest; new messages follow the last one processed.
std::size_t copy_queue(void* communicator)
{
    std::size_t count = 0;
    __try
    {
        auto* head = *at<std::uint8_t*>(communicator, QUEUE_HEAD_OFFSET);
        if (!head) return 0;
        for (auto* node = *reinterpret_cast<std::uint8_t**>(head); node && node != head && count < MAX_QUEUE_READ;
             node = *reinterpret_cast<std::uint8_t**>(node))
        {
            QueuedMessage& out = queue_copy[count];
            out.node = node;
            out.sender = *reinterpret_cast<std::uint32_t*>(node + NODE_SENDER_OFFSET);
            const std::uint8_t* text = node + NODE_TEXT_OFFSET;
            const std::size_t size = *reinterpret_cast<const std::size_t*>(text + 0x10);
            const std::size_t capacity = *reinterpret_cast<const std::size_t*>(text + 0x18);
            const char* data = capacity >= 16 ? *reinterpret_cast<const char* const*>(text) : reinterpret_cast<const char*>(text);
            const std::size_t n = std::min(size, MAX_TEXT - 1);
            std::memcpy(out.text, data, n);
            out.text[n] = '\0';
            ++count;
        }
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
    return count;
}

// Parameters -------------------------------------------------------------------------

void resolve_handles()
{
    status_handle = parameter_handle("LINK16_STATUS");
    sequence_handle = parameter_handle("LINK16_MSG_SEQ");
    char name[32];
    for (int i = 0; i < LINK16_MESSAGE_RING; ++i)
    {
        std::snprintf(name, sizeof(name), "LINK16_MSG_%02d", i + 1);
        ring_handles[i] = parameter_handle(name);
    }
    handles_ready = true;
}

// Writes one message into the next ring slot.
void publish_message(int type, const QueuedMessage& message)
{
    char value[MAX_TEXT + 32];
    std::snprintf(value, sizeof(value), "%d,%u,%s", type, message.sender, message.text);
    void* slot = ring_handles[static_cast<long long>(sequence) % LINK16_MESSAGE_RING];
    set_parameter_string(slot, value);
    sequence += 1;
}

// Publishes the messages queued at one terminal since the last update.
void read_terminal(Terminal& terminal)
{
    const std::size_t count = copy_queue(terminal.communicator);
    // Resume after the last processed message; all are new when it left the queue.
    std::size_t first = 0;
    for (std::size_t i = count; i-- > 0;)
    {
        if (queue_copy[i].node == terminal.last_node && terminal.last_text == queue_copy[i].text)
        {
            first = i + 1;
            break;
        }
    }
    for (std::size_t i = first; i < count; ++i)
    {
        publish_message(terminal.type, queue_copy[i]);
    }
    if (count > 0)
    {
        terminal.last_node = queue_copy[count - 1].node;
        terminal.last_text = queue_copy[count - 1].text;
    }
}

// Resolves once the modules are loaded; logs ready or disabled once.
bool api_ready()
{
    if (api_state != ApiState::Unresolved) return api_state == ApiState::Ready;
    bool modules_loaded = false;
    const bool ok = api.resolve(modules_loaded);
    if (!modules_loaded) return false;
    api_state = ok ? ApiState::Ready : ApiState::Disabled;
    log(LOG_CATEGORY, ok ? "ready" : "disabled: export missing");
    return ok;
}
} // namespace

// Aircraft goes away: remove the terminals before it does.
void release()
{
    destroy_terminals();
    carrier = nullptr;
    build_failed = false;
}

// Every FM frame: follow the player aircraft, build terminals once, then pass new
// messages to the ring.
void update(double)
{
    if (!api_ready()) return;
    void* current = find_carrier();
    if (current != carrier)
    {
        destroy_terminals(); // new aircraft: rebuild terminals and parameter handles
        carrier = current;
        build_failed = false;
        handles_ready = false;
        sequence = 0;
    }
    if (!carrier) return;
    if (!handles_ready) resolve_handles();
    if (!terminals_ready() && !build_failed)
    {
        for (Terminal& terminal : terminals)
        {
            if (!build_terminal(terminal, carrier))
            {
                build_failed = true;
                terminal.communicator = nullptr; // leaked on a fault; never touched again
                terminal.transiver = nullptr;
                log(LOG_CATEGORY, "terminal build faulted");
                break;
            }
        }
        if (terminals_ready() && !build_failed)
        {
            char line[128];
            int length = std::snprintf(line, sizeof(line), "terminals ready:");
            for (const Terminal& terminal : terminals)
                length += std::snprintf(line + length, sizeof(line) - length, " %.2f MHz", terminal.frequency / 1e6);
            log(LOG_CATEGORY, "%s", line);
        }
    }
    for (Terminal& terminal : terminals)
        if (terminal.communicator) read_terminal(terminal);
    set_parameter_number(status_handle, terminals_ready() ? 1.0 : 0.0);
    set_parameter_number(sequence_handle, sequence);
}
}

/*
 * sound/sounder.h - KITT: own values and events for KITT's Lua sounder (Sounds/Sounders/Aircraft/Planes/KITT.lua).
 *
 * DCS passes an EFM only engine values to the sounder (ed_fm_get_param). Through DCS's sounder interface (ed_api.dll
 * ED_SounderAPI_v1, not in the official headers) the EFM sends named values and events to the sounder of the player's
 * aircraft (WorldGeneral.dll MovingObject::getSounderRef, the aircraft from the cockpit context):
 *   const sounder::Value wings{"kitt_wings"};   wings.set(1.0);       -> onUpdate(params): params.kitt_wings
 *   const sounder::Event boost{"kittBoost"};    boost.send(1.0, 2.0); -> onEvent_kittBoost(1, 2)
 * A value keeps its last setting until it is set again. Before the sounder is found (the first steps) and when an
 * export is missing (logged once, category KITT.Sounder), nothing is sent. AI-flown KITTs get none of these.
 */

#pragma once

#include <cstddef>

namespace kitt::sounder
{
void reset();  // at each aircraft start: find the sounder again
void update(); // every simulation step, before the values are set: finds the sounder

// A named value; its handle is bound on first use
class Value
{
public:
    explicit constexpr Value(const char* name) : name_(name) {}
    void set(double value) const;

private:
    const char* name_;
    mutable void* handle_ = nullptr;
};

// A named event, with up to 6 numbers
class Event
{
public:
    explicit constexpr Event(const char* name) : name_(name) {}
    void send() const { send(nullptr, 0); }
    void send(double a) const { send(&a, 1); }
    void send(double a, double b) const
    {
        const double args[] = {a, b};
        send(args, 2);
    }
    void send(const double* args, std::size_t count) const;

private:
    const char* name_;
    mutable void* handle_ = nullptr;
};
}

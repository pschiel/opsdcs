/*
 * aircraft.cpp - KITT: flight model of a car. Gravity, springs, tire grip, brakes and ground contact come from DCS
 * (FM/config.lua); the drive force, the air and the stability help from chassis.cpp. It carries the fuel, keeps the
 * wheels down, and logs the suspension and the forces (suspension_log.h). It also registers the native cockpit
 * classes (cockpit/cockpit.h).
 * Driver input: it gets the steering and pedal axes, moves the steering wheel and the pedals, steers the front
 * wheels (the angle gets smaller with speed, chassis.h) and brakes all four (front more than rear). The engine starts
 * and stops with ENGINE_START_STOP; it starts only with power (KITT_POWER) and stops when the power goes off. From
 * CATCH_TIME on, the RPM follows the gas pedal from idle. In a gear, the drivetrain couples the RPM to the speed of
 * the car and asks the chassis for the drive force. The sounder gets the engine on engine 1 (param()). Readings for
 * the dashboard bars (readings_simulate): outside temperature, fuel and damage from DCS, engine values from simple
 * models; the engine burns the fuel. Flying mode (wings fully open, KITT_AIR_MODE): flight.h, with the pitch axis;
 * the jet: jet.h. In the air (flying mode, no rear wheel down) the drive engine is declutched and idles; after
 * JET_ONLY_DELAY it stops (jet only, KITT_JET_ONLY), and once KITT is down again it starts by itself.
 * TURBO BOOST: turbo.h. Hot starts: the engine runs at idle from the first step (engine_hot); air starts: jet only,
 * the jet at idle.
 */

#include "aircraft.h"

#include "FM/wHumanCustomPhysicsAPI.h"
#include "fm/chassis.h"
#include "cockpit/cockpit.h"
#include "dcs/dcs.h"
#include "fm/flight.h"
#include "fm/jet.h"
#include "fm/ski.h"
#include "fm/suspension_log.h"
#include "fm/tunable.h"
#include "fm/turbo.h"
#include "sound/sounder.h"

#include <algorithm>
#include <cmath>
#include <iterator>

namespace kitt::aircraft
{
State state;

namespace
{
// Same position as fuel_x in FM/config.lua: above the rear axle.
constexpr Vec3 fuel_tank{-1.3882, 0.35, 0.0}; // m

// Fuel that DCS already counts in the mass. Only release() resets it: DCS can ask for mass changes before
// the start callbacks, and a reset there would add the fuel twice.
double reported_fuel = 0.0;

// Driver input ---------------------------------------------------------------------------

// Commands: device_commands.EFM in Cockpit/Scripts/command_defs.lua (axes, -1..1)
constexpr int STEERING_AXIS = 3017;
constexpr int GAS_AXIS = 3018;
constexpr int BRAKE_AXIS = 3019;
constexpr int PEDALS_AXIS = 3020; // both pedals on one axis: above 0 = gas, below 0 = brake
// ENGINE_START_STOP values: the key toggles; the cockpit (Systems/Electrics.lua) sends start or stop. A track records
// what cockpit Lua dispatches and replays it while the replayed cockpit dispatches it again: start and stop arrive
// twice there and must not toggle.
constexpr int ENGINE_START_STOP = 3030;
constexpr double ENGINE_TOGGLE = 1.0, ENGINE_START = 2.0, ENGINE_STOP = 3.0;
constexpr int HANDBRAKE = 3035;         // key: 1 while held, 0 on release
constexpr int PITCH_AXIS = 3036;        // flying mode: + = pull (nose up)

// Arguments: arguments.WHEEL.STEERING, arguments.PEDALS, arguments.WHEEL.PITCH in Cockpit/Scripts/argument_defs.lua
constexpr size_t STEERING_ARG = 644;
constexpr size_t GAS_ARG = 645;
constexpr size_t BRAKE_ARG = 646;
constexpr size_t PITCH_ARG = 655; // the steering wheel slides out (flight.h)

// Front wheel angle: chassis::steer_angle() (35 deg at full steering when slow)
constexpr unsigned STEERED_WHEELS = 2; // suspension posts 0 and 1: front left, front right

constexpr double AXIS_MOVED = 0.02; // a pedal axis counts after it has moved this far from its first value

// A pedal with its own axis. A released pedal is -1, but an axis without an assignment can report 0, which would
// be half gas: the first value does not count, only a movement away from it.
struct Pedal
{
    double position = 0.0; // 0..1
    double first = 0.0;
    bool seen = false;
    bool active = false;

    void input(double value)
    {
        if (!seen) { first = value; seen = true; }
        active = active || std::abs(value - first) > AXIS_MOVED;
        if (active) position = std::clamp((value + 1.0) / 2.0, 0.0, 1.0);
    }
};

Pedal gas_pedal, brake_pedal;
double shared_pedals = 0.0; // -1..1, PEDALS_AXIS
double steering = 0.0;      // -1 = left, 1 = right
double pitch = 0.0;         // -1 = push, 1 = pull; only in the flying mode
bool handbrake = false;     // locks the rear wheels and cuts the drive (drifts, handbrake turns)

// Flying mode: Systems/Wings.lua writes 1 while the wings are fully open (flight.h)
const dcs::Param air_mode_param{"KITT_AIR_MODE"};

// Struts: DCS writes the physical travel (FM/config.lua physics_travel) to the physics arguments; the model's strut
// arguments get the same position in metres, up to the model's travel (travel in FM/config.lua)
constexpr size_t STRUT_ARGS[] = {1, 351, 6, 4};                  // arguments.DCS.STRUT_*: FL, FR, RL, RR
constexpr double PHYSICS_TRAVEL[] = {0.180, 0.180, 0.200, 0.200}; // m
constexpr double MODEL_TRAVEL[] = {0.100, 0.100, 0.128, 0.128};   // m

// Immortal: DCS calls ed_fm_set_immortal (Options > Gameplay > Immortal, or SSE SetImmortal); logged and written to
// KITT_IMMORTAL
const dcs::Param immortal_param{"KITT_IMMORTAL"}; // 1 = DCS has KITT immortal
bool immortal = false;
// Unlimited fuel: DCS calls ed_fm_unlimited_fuel (mission or Options > Gameplay); the fuel then stays, the readings
// (fuel flow, mileage, range) still run
bool unlimited_fuel = false;

// Auto cruise (Cockpit/Scripts/Systems/Auto_Cruise.lua) instead of the driver's axes:
//   KITT_CRUISE_ACTIVE 1, flying mode: pitch, roll (the steering axis) and gas from KITT_CRUISE_PITCH, _ROLL (-1..1),
//   _GAS (0..1)
//   KITT_CRUISE_ACTIVE 2, not flying: steering, gas and brake from KITT_CRUISE_STEER (-1..1), _GAS, _BRAKE (0..1)
const dcs::Param cruise_active_param{"KITT_CRUISE_ACTIVE"};
const dcs::Param cruise_pitch_param{"KITT_CRUISE_PITCH"};
const dcs::Param cruise_roll_param{"KITT_CRUISE_ROLL"};
const dcs::Param cruise_gas_param{"KITT_CRUISE_GAS"};
const dcs::Param cruise_steer_param{"KITT_CRUISE_STEER"};
const dcs::Param cruise_brake_param{"KITT_CRUISE_BRAKE"};
bool cruise = false;        // auto cruise flies, this step
bool ground_cruise = false; // auto cruise drives, this step
double shown_steering = 0.0; // the steering wheel: the driver's axis, or the cruise's roll input while it flies
constexpr double WHEEL_TURN_SPEED = 3.0; // per second: the drawn steering wheel follows at most this fast (no snaps)

double gas()
{
    if (cruise || ground_cruise) return std::clamp(cruise_gas_param.get(), 0.0, 1.0);
    return std::max(gas_pedal.position, shared_pedals);
}
double brake()
{
    if (ground_cruise) return std::clamp(cruise_brake_param.get(), 0.0, 1.0);
    return std::max(brake_pedal.position, -shared_pedals);
}
// The steering for the wheels: the driver's axis, or the cruise's while it drives
double drive_steering() { return ground_cruise ? std::clamp(cruise_steer_param.get(), -1.0, 1.0) : steering; }

// For the cockpit and Export
const dcs::Param steering_param{"KITT_STEERING"}; // -1 = left, 1 = right
const dcs::Param pitch_param{"KITT_PITCH"};       // -1 = push, 1 = pull (the axis, also outside the flying mode)
const dcs::Param gas_param{"KITT_GAS"};           // 0..1
const dcs::Param brake_param{"KITT_BRAKE"};       // 0..1

// Engine (no forces yet) -----------------------------------------------------------------

constexpr double IDLE_RPM = 1050.0; // as the idle of the engine sound (Sounds/Sources/make_engine_loops.py)
constexpr double MAX_RPM = 9000.0;  // the highest engine loop is 8500 rpm
// s until 63% of a change of the gas pedal, up and down: 9000 rpm takes about 3 x RPM_UP_TIME
constexpr double RPM_UP_TIME = 1.5;
constexpr double RPM_DOWN_TIME = 1.0;

// The start and stop follow the RPM of the engine sounds engine-start.ogg (6.0 s) and engine-stop.ogg (1.8 s)
struct Point { double time, rpm; };
constexpr Point START_RPM[] = {{0.0, 0.0}, {0.3, 1400.0}, {0.6, 1530.0}, {1.0, 1320.0}, {1.5, 1190.0},
                               {2.0, 1140.0}, {3.0, 1090.0}, {6.0, IDLE_RPM}};
constexpr double START_TIME = 6.0;
constexpr double CATCH_TIME = 1.0; // s: the engine has caught and takes gas; its idle settles until START_TIME
constexpr double STOP_TIME = 1.8;
constexpr double SPIN_DOWN_TIME = 0.8; // s until 63% of the way to 0: ignition off above idle, before the stop

// SPINNING_DOWN: ignition off above idle, the engine slows down without combustion until idle; then STOPPING
enum class Engine { OFF, STARTING, RUNNING, SPINNING_DOWN, STOPPING };
Engine engine = Engine::OFF;
double engine_time = 0.0; // s since the engine started or stopped
double stop_rpm = 0.0;    // RPM when it stopped
double rpm = 0.0;

const dcs::Param rpm_param{"KITT_ENGINE_RPM"}; // the tachometer shows it (Systems/Tachometer.lua)
const dcs::Param power_param{"KITT_POWER"};    // Electrics.lua: 1 with power; the ignition needs it

bool powered() { return power_param.get() > 0.5; }
bool engine_on() { return engine == Engine::STARTING || engine == Engine::RUNNING; }

double start_rpm(double time)
{
    for (size_t i = 1; i < std::size(START_RPM); ++i) {
        if (time <= START_RPM[i].time) {
            const Point& a = START_RPM[i - 1];
            const Point& b = START_RPM[i];
            return a.rpm + (b.rpm - a.rpm) * (time - a.time) / (b.time - a.time);
        }
    }
    return IDLE_RPM;
}

// Hot and air starts: the engine runs at idle from the first step. The cockpit switches the power on a moment later
// (Systems/Electrics.lua); until the power has come once, its absence does not stop the engine.
bool waiting_for_power = false;

void engine_hot()
{
    engine = Engine::RUNNING;
    engine_time = START_TIME; // the idle has settled
    rpm = IDLE_RPM;
    waiting_for_power = true;
    jet::hot();
}

// Starts only with power and fuel
void engine_start_stop()
{
    const bool on = engine_on();
    if (!on && (!powered() || state.fuel <= 0.0)) return;
    engine = !on ? Engine::STARTING : rpm > IDLE_RPM ? Engine::SPINNING_DOWN : Engine::STOPPING;
    engine_time = 0.0;
    stop_rpm = rpm;
}

// free: no gear (N); in a gear, drivetrain_simulate sets the RPM while the engine runs
void engine_simulate(double dt, double gas, bool free)
{
    if (powered()) waiting_for_power = false;
    if (engine_on() && !powered() && !waiting_for_power) engine_start_stop(); // power off: ignition off
    engine_time += dt;
    switch (engine) {
    case Engine::OFF: rpm = 0.0; break;
    case Engine::STARTING:
        rpm = start_rpm(engine_time);
        if (engine_time >= CATCH_TIME) engine = Engine::RUNNING;
        break;
    case Engine::RUNNING: {
        if (!free) break;
        // Until START_TIME, the idle still settles as in engine-start.ogg
        const double idle = engine_time < START_TIME ? start_rpm(engine_time) : IDLE_RPM;
        const double target = idle + gas * (MAX_RPM - idle);
        const double time = target > rpm ? RPM_UP_TIME : RPM_DOWN_TIME;
        rpm += (target - rpm) * (1.0 - std::exp(-dt / time));
        break;
    }
    case Engine::SPINNING_DOWN:
        rpm *= std::exp(-dt / SPIN_DOWN_TIME);
        if (rpm <= IDLE_RPM) {
            engine = Engine::STOPPING;
            engine_time = 0.0;
            stop_rpm = rpm;
        }
        break;
    case Engine::STOPPING:
        rpm = stop_rpm * std::max(0.0, 1.0 - engine_time / STOP_TIME);
        if (engine_time >= STOP_TIME) engine = Engine::OFF;
        break;
    }
}

// Drivetrain -----------------------------------------------------------------------------
// The engine drives the rear wheels through a simple torque converter and the gear (R, D, 2, 1): at standstill it
// can rev to KITT_EFM_STALL_RPM, and the slip fades smoothly as the wheels speed up (at speed the wheels hold it, also
// when it brakes the car without gas). The chassis applies the drive force, limited by the grip of the rear tires
// (chassis.cpp). The speed is the real one: the longitudinal speed of the car (chassis.h). In N the engine revs
// freely (engine_simulate) and the car does not move. D shifts 1 > 2 > 3 by itself. At standstill without drive,
// the brakes hold the car (hold).

constexpr double GEARS[] = {2.6, 1.6, 1.0}; // 1st, 2nd, 3rd: at 9000 rpm about 115, 187 and 300 mph
constexpr double REVERSE = 2.6;
constexpr double AXLE = 2.3;
constexpr double TIRE_RADIUS = 0.3175;      // m, wheel_radius in FM/config.lua
constexpr double TORQUE = 1200.0;           // Nm at the crankshaft, at any RPM below the limit (a turbine, as KITT's)
constexpr double ENGINE_BRAKE = 150.0;      // Nm at MAX_RPM without gas, less at lower RPM
// Torque converter: with the wheels held, the engine revs to KITT_EFM_STALL_RPM at full gas; it blends smoothly into
// the wheel RPM as the car speeds up (Cockpit/Scripts/efm_settings.lua)
Tunable stall_rpm{"KITT_EFM_STALL_RPM"};
constexpr double COUPLE_TIME = 0.15;        // s: the engine follows the wheels (smooths gear changes)
constexpr double STANDSTILL = 0.5;          // m/s: below this, without drive, the brakes hold the car
constexpr double HOLD_GAS = 0.02;           // gas below this counts as none for the hold
constexpr double SPIN_SPEED = 12.0;         // m/s the rear wheels turn faster than the car at full wheelspin
// PURSUIT (KITT_DRIVE_MODE 3, Systems/Drive.lua): more torque, and more traction so it reaches the road
constexpr double PURSUIT_TORQUE = 2.0;      // x TORQUE
constexpr double PURSUIT_TRACTION = 2.0;    // x KITT_EFM_TRACTION: about 1.3 g with traction control
constexpr int PURSUIT = 3;
const dcs::Param drive_mode_param{"KITT_DRIVE_MODE"};
bool pursuit() { return std::lround(drive_mode_param.get()) == PURSUIT; }
// D: shifts up above SHIFT_UP + gas * SHIFT_UP_GAS rpm, down below SHIFT_DOWN + gas * SHIFT_DOWN_GAS rpm
constexpr double SHIFT_UP = 6000.0, SHIFT_UP_GAS = 2300.0;     // light gas 6000, full gas 8300
constexpr double SHIFT_DOWN = 3500.0, SHIFT_DOWN_GAS = 1500.0; // without gas 3500, full gas 5000
// The RPM after an upshift (the upshift RPM / 1.63) must stay above the downshift point, else D shifts back and forth:
// the upshift needs at least 1.63 x the downshift RPM at every gas
constexpr double MPH = 2.23694;             // miles per hour in 1 m/s

const dcs::Param gear_param{"KITT_GEAR"};       // Gear_Selector.lua: -1 = R, 0 = N, 1 = D, 2 = 2, 3 = 1
const dcs::Param speed_param{"KITT_SPEED_MPH"}; // the speedometer shows it (Systems/Speedometer.lua)

double speed = 0.0;       // m/s, longitudinal speed of the car (wheels), negative backwards
bool declutched = false;   // in the air: the wheels do not drive, the engine idles (simulate())
double drive_force = 0.0; // N along body X for the chassis, negative in R
bool hold = true;         // brakes held at standstill
int auto_gear = 1;        // gear of D, 1..3

int gear() { return static_cast<int>(std::lround(gear_param.get())); }

// Engine RPM at this speed (in the direction of the gear) and gear ratio; 0 when rolling the other way
double wheel_rpm(double ratio, double along)
{
    return std::max(0.0, along) / TIRE_RADIUS * 60.0 / (2.0 * 3.14159265358979) * ratio * AXLE;
}

// Ratio of the selected gear, 0 in N (D shifts here)
double gear_ratio(double gas, double along)
{
    switch (gear()) {
    case -1: return REVERSE;
    case 1: {
        const double rpm_now = wheel_rpm(GEARS[auto_gear - 1], along);
        if (auto_gear < 3 && rpm_now > SHIFT_UP + gas * SHIFT_UP_GAS) ++auto_gear;
        else if (auto_gear > 1 && rpm_now < SHIFT_DOWN + gas * SHIFT_DOWN_GAS) --auto_gear;
        return GEARS[auto_gear - 1];
    }
    case 2: return GEARS[1];
    case 3: return GEARS[0];
    default: return 0.0;
    }
}

// Drive force for the chassis; in a gear with the engine running, it also sets the RPM (else engine_simulate does)
void drivetrain_simulate(double dt, double gas)
{
    speed = state.velocity.x;
    const bool reverse = gear() == -1;
    const double along = reverse ? -speed : speed; // speed in the direction of the gear
    const double ratio = declutched ? 0.0 : gear_ratio(gas, along);
    drive_force = 0.0;
    if (ratio > 0.0 && engine == Engine::RUNNING) {
        const double idle = engine_time < START_TIME ? start_rpm(engine_time) : IDLE_RPM;
        const double wheels = wheel_rpm(ratio, along);
        // Spinning rear wheels turn faster than the car moves: the engine revs up with them (only the RPM; the
        // limiter and D shift on the road speed, else the limiter cuts the drive before D shifts up)
        const double spinning = wheel_rpm(ratio, along + chassis::wheel_spin() * SPIN_SPEED);
        // Converter slip: the stall RPM at standstill, blending smoothly into the wheel RPM as the car speeds up
        // (sqrt(stall^2 + wheels^2): no switch point, the RPM climbs faster gradually)
        const double stall = idle + gas * (std::max(idle, stall_rpm.value()) - idle);
        const double coupled = std::min(MAX_RPM, std::hypot(stall, spinning));
        rpm += (coupled - rpm) * (1.0 - std::exp(-dt / COUPLE_TIME));
        const double max_torque = pursuit() ? PURSUIT_TORQUE * TORQUE : TORQUE;
        const double torque = wheels >= MAX_RPM ? 0.0 : gas * max_torque; // the limiter cuts the drive
        const double braking = wheels > idle ? (1.0 - gas) * ENGINE_BRAKE * wheels / MAX_RPM : 0.0;
        drive_force = (torque - braking) * ratio * AXLE / TIRE_RADIUS;
        if (reverse) drive_force = -drive_force;
    }
    if (ratio == 0.0) auto_gear = 1; // N: D starts in 1st again
    if (handbrake) drive_force = 0.0; // the locked rear wheels take no drive
    // Hold: slow and nothing drives it (no gas, N, or the engine off). Revving in N keeps the car standing.
    hold = std::abs(speed) < STANDSTILL && (gas < HOLD_GAS || drive_force == 0.0);
    speed_param.set(std::abs(speed) * MPH);
}

// True while the drivetrain sets the RPM (a gear, the engine running, not declutched in the air)
bool coupled() { return engine == Engine::RUNNING && gear() != 0 && !declutched; }

// Jet only -------------------------------------------------------------------------------
// In the air for JET_ONLY_DELAY, the drive engine stops and only the jet runs (KITT_JET_ONLY 1). Down again (a rear
// wheel on the ground or the flying mode off) for LANDED_TIME, the drive engine starts by itself. ENGINE_START_STOP
// while jet only stops it all; so do no power and no fuel.
constexpr double JET_ONLY_DELAY = 2.0; // s
constexpr double LANDED_TIME = 0.3;    // s
const dcs::Param jet_only_param{"KITT_JET_ONLY"};
bool jet_only = false;
double airborne_time = 0.0, landed_time = 0.0;

// KITT's ignition: the drive engine runs (or starts), or jet only
bool ignition() { return engine_on() || jet_only; }
// The engine power is there for gadgets that need it (turbo boost, ski mode)
bool running() { return engine == Engine::RUNNING || jet_only; }

void jet_only_simulate(double dt, bool flying)
{
    airborne_time = flying ? airborne_time + dt : 0.0;
    landed_time = flying ? 0.0 : landed_time + dt;
    if (jet_only && ((!powered() && !waiting_for_power) || state.fuel <= 0.0)) {
        jet_only = false;
        dcs::log(LOG_CATEGORY, "jet only: off");
    }
    if (!jet_only && flying && engine == Engine::RUNNING && airborne_time >= JET_ONLY_DELAY) {
        jet_only = true;
        engine_start_stop(); // the drive engine stops
        dcs::log(LOG_CATEGORY, "jet only: on");
    } else if (jet_only && landed_time >= LANDED_TIME) {
        jet_only = false;
        if (!engine_on()) engine_start_stop(); // the drive engine starts
        dcs::log(LOG_CATEGORY, "jet only: landed, drive engine starts");
    }
    jet_only_param.set(jet_only ? 1.0 : 0.0);
}
// Readings for the bars of the dashboard (Sensors/Sensors.lua) ----------------------------
// Read: outside temperature, output shaft speed, fuel, damage. Simple models from the RPM, the gas and the air: mass
// flow, oil pressure, E.G.T., compressor temperature and fuel flow; the engine burns the fuel and stops without it.

constexpr double KG_PER_GALLON = 3.0;                     // turbine fuel (kerosene)
constexpr double FUEL_FLOW_IDLE = 30.0, FUEL_FLOW_MAX = 200.0; // gal/h: idle, full work
constexpr double MASS_FLOW_IDLE = 60.0, MASS_FLOW_MAX = 200.0; // lb/s at sea level: idle, MAX_RPM
constexpr double SEA_LEVEL_DENSITY = 1.225;                // kg/m^3
constexpr double OIL_IDLE = 10.0, OIL_MAX = 30.0;          // psi: idle, MAX_RPM
constexpr double EGT_IDLE = 900.0, EGT_MAX = 1900.0;       // F: idle, full work
constexpr double COMPRESSOR_IDLE = 100.0, COMPRESSOR_MAX = 400.0; // F above the outside air: idle, MAX_RPM
constexpr double OIL_TIME = 0.5, EGT_TIME = 3.0, COMPRESSOR_TIME = 10.0, COOL_TIME = 30.0; // s, to 63%
// Range: fuel x the trip mileage (miles / gallons since the start), which starts as MILEAGE_START over START_GALLONS
constexpr double MILEAGE_START = 3.0, START_GALLONS = 5.0;
constexpr double MILEAGE_MAX = 60.0;
constexpr double DAMAGE_PER_CELL = 0.1;                    // integrity lost per fully destroyed damage cell

const dcs::Param outside_temp_param{"KITT_OUTSIDE_TEMP"};       // F
const dcs::Param mass_flow_param{"KITT_MASS_FLOW"};             // lb/s
const dcs::Param free_turbine_param{"KITT_FREE_TURBINE"};       // rpm of the output shaft (wheels x axle)
const dcs::Param oil_param{"KITT_OIL_PRESSURE"};                // psi
const dcs::Param egt_param{"KITT_EGT"};                         // F
const dcs::Param compressor_param{"KITT_COMPRESSOR_TEMP"};      // F
const dcs::Param fuel_flow_param{"KITT_FUEL_FLOW"};             // gal/h
const dcs::Param fuel_param{"KITT_FUEL_GALLONS"};
const dcs::Param mileage_param{"KITT_MILEAGE"};                 // mi/gal now
const dcs::Param range_param{"KITT_RANGE"};                     // miles with the fuel at the trip mileage
const dcs::Param integrity_param{"KITT_INTEGRITY"};             // 1 = intact, 0 = destroyed

bool readings_fresh = true; // the temperatures start at the outside temperature
double oil = 0.0, egt = 0.0, compressor = 0.0;
double trip_miles = MILEAGE_START * START_GALLONS, trip_gallons = START_GALLONS;
double damage_cells[1024] = {}; // [cell] = integrity lost, 0..1

double fahrenheit(double kelvin) { return (kelvin - 273.15) * 1.8 + 32.0; }
double approach(double value, double target, double dt, double time) { return value + (target - value) * (1.0 - std::exp(-dt / time)); }
// at_idle at IDLE_RPM, at_max at MAX_RPM, falling to 0 below idle
double by_rpm(double at_idle, double at_max)
{
    if (rpm < IDLE_RPM) return at_idle * rpm / IDLE_RPM;
    return at_idle + (at_max - at_idle) * std::min(1.0, (rpm - IDLE_RPM) / (MAX_RPM - IDLE_RPM));
}

void readings_simulate(double dt, double gas)
{
    const double outside = fahrenheit(state.air_temperature);
    if (readings_fresh) { egt = compressor = outside; readings_fresh = false; }
    const bool burning = engine_on() || jet::running();
    // Work of the engine: RPM above idle and gas (also at standstill in a gear, against the converter); the jet's N1
    const double drive_work = engine_on() ? 0.5 * (rpm - IDLE_RPM) / (MAX_RPM - IDLE_RPM) + 0.5 * gas : 0.0;
    const double work = std::clamp(std::max(drive_work, jet::n1() * (1.0 + jet::afterburner())), 0.0, 1.0);

    const double fuel_flow = burning ? FUEL_FLOW_IDLE + (FUEL_FLOW_MAX - FUEL_FLOW_IDLE) * work : 0.0;
    if (!unlimited_fuel) state.fuel = std::max(0.0, state.fuel - fuel_flow / 3600.0 * KG_PER_GALLON * dt);
    if (state.fuel <= 0.0 && engine_on()) engine_start_stop(); // out of fuel (jet_only_simulate ends jet only)
    oil = approach(oil, by_rpm(OIL_IDLE, OIL_MAX), dt, OIL_TIME);
    egt = approach(egt, burning ? EGT_IDLE + (EGT_MAX - EGT_IDLE) * work : outside, dt, burning ? EGT_TIME : COOL_TIME);
    compressor = approach(compressor, outside + by_rpm(COMPRESSOR_IDLE, COMPRESSOR_MAX), dt,
                          rpm > 0.0 ? COMPRESSOR_TIME : COOL_TIME);

    const double mph = std::abs(speed) * MPH;
    const double mileage = fuel_flow > 0.0 ? std::min(MILEAGE_MAX, mph / fuel_flow) : 0.0;
    trip_miles += mph * dt / 3600.0;
    trip_gallons += fuel_flow * dt / 3600.0;
    const double gallons = state.fuel / KG_PER_GALLON;

    double lost = 0.0;
    for (double cell : damage_cells) lost += cell;

    outside_temp_param.set(outside);
    mass_flow_param.set(by_rpm(MASS_FLOW_IDLE, MASS_FLOW_MAX) * state.air_density / SEA_LEVEL_DENSITY);
    free_turbine_param.set(wheel_rpm(1.0, std::abs(speed)));
    oil_param.set(oil);
    egt_param.set(egt);
    compressor_param.set(compressor);
    fuel_flow_param.set(fuel_flow);
    fuel_param.set(gallons);
    mileage_param.set(mileage);
    range_param.set(gallons * trip_miles / trip_gallons);
    integrity_param.set(std::max(0.0, 1.0 - DAMAGE_PER_CELL * lost));
}

// Sounder (Sounds/Sounders/Aircraft/Planes/KITT.lua) -------------------------------------
// The engine goes on engine 1 (param()), also for AI-flown KITTs. Everything else goes as named values
// (sound/sounder.h), each from its cockpit parameter:
//   kitt_door_left, _right: Systems/Doors.lua, 1 = open; kitt_window_left, _right: 1 while its motor runs
//   kitt_scanner: Systems/Scanner.lua, 0 = off, else 1 + the delay between two passes in seconds
//   kitt_wings: Systems/Wings.lua, 1 while they open, 0.5 while they close, else 0
//   kitt_silent_mode: Systems/Wheel.lua, 0 = normal, 1 = no engine sound, 2 = no jet sound, 3 = neither
//   kitt_turbo, kitt_ski: 1 while a turbo boost (fm/turbo.h) or the ski mode (fm/ski.h) runs
struct SoundValue
{
    dcs::Param from;
    sounder::Value to;
};
SoundValue sound_values[] = {
    {dcs::Param{"KITT_DOOR_LEFT"}, sounder::Value{"kitt_door_left"}},
    {dcs::Param{"KITT_DOOR_RIGHT"}, sounder::Value{"kitt_door_right"}},
    {dcs::Param{"KITT_WINDOW_LEFT_MOTOR"}, sounder::Value{"kitt_window_left"}},
    {dcs::Param{"KITT_WINDOW_RIGHT_MOTOR"}, sounder::Value{"kitt_window_right"}},
    {dcs::Param{"KITT_SCANNER_SOUND_PLAY"}, sounder::Value{"kitt_scanner"}},
    {dcs::Param{"KITT_WINGS_SOUND"}, sounder::Value{"kitt_wings"}},
    {dcs::Param{"KITT_SILENT_MODE"}, sounder::Value{"kitt_silent_mode"}},
};
const sounder::Value turbo_sound{"kitt_turbo"};
const sounder::Value ski_sound{"kitt_ski"};
// The jet (jet.h): kitt_jet_n1 0..1, kitt_afterburner 0..1; kitt_airbrake 0..1 (flight.h); kitt_jet_only 1 while only
// the jet runs
const sounder::Value jet_n1_sound{"kitt_jet_n1"};
const sounder::Value afterburner_sound{"kitt_afterburner"};
const sounder::Value airbrake_sound{"kitt_airbrake"};
const sounder::Value jet_only_sound{"kitt_jet_only"};

void sounder_simulate()
{
    sounder::update();
    for (const SoundValue& value : sound_values) value.to.set(value.from.get());
    turbo_sound.set(turbo::running() ? 1.0 : 0.0);
    ski_sound.set(ski::running() ? 1.0 : 0.0);
    jet_n1_sound.set(jet::n1());
    afterburner_sound.set(jet::afterburner());
    airbrake_sound.set(flight::airbrake());
    jet_only_sound.set(jet_only ? 1.0 : 0.0);
}

// Tuning values: 0 = not checked, 1 = missing at the first step, 2 = there at the first step, 3 = logged
int settings_state = 0;
unsigned settings_wait = 0; // steps without them

void start(const char* mode)
{
    dcs::reset_parameters();
    settings_state = 0;
    settings_wait = 0;
    gas_pedal = {};
    brake_pedal = {};
    shared_pedals = 0.0;
    steering = shown_steering = 0.0;
    pitch = 0.0;
    handbrake = false;
    engine = Engine::OFF;
    engine_time = 0.0;
    rpm = 0.0;
    waiting_for_power = false;
    speed = 0.0;
    drive_force = 0.0;
    hold = true;
    auto_gear = 1;
    chassis::reset();
    flight::reset();
    jet::reset();
    jet_only = false;
    airborne_time = landed_time = 0.0;
    declutched = false;
    turbo::reset();
    ski::reset();
    for (Wheel& wheel : state.wheels) wheel = {};
    readings_fresh = true;
    oil = 0.0;
    trip_miles = MILEAGE_START * START_GALLONS;
    trip_gallons = START_GALLONS;
    std::fill(std::begin(damage_cells), std::end(damage_cells), 0.0);
    suspension_log::open(mode);
    music::reset();
    sounder::reset();
    dcs::log(LOG_CATEGORY, "%s start", mode);
}
}

// Lifecycle ------------------------------------------------------------------------------

void module_initialize()
{
    dcs::log(LOG_CATEGORY, "loaded");
    bake_indicator::register_factory();
    camera::register_factories();
    moving_map::register_factories();
}

void module_release()
{
    moving_map::unregister_factories();
    camera::unregister_factories();
    bake_indicator::unregister_factory();
    music::release();
    suspension_log::close();
    dcs::log(LOG_CATEGORY, "module release");
}

void configure(const char* path)
{
    dcs::log(LOG_CATEGORY, "configure: %s", path ? path : "");
}

void cold_start() { start("cold"); }
void hot_start()
{
    start("hot");
    engine_hot();
}
// Air start: already jet only (the drive engine off, the jet at idle), the drive engine starts once KITT is down
void air_start()
{
    start("air");
    jet::hot();
    jet_only = true;
    waiting_for_power = true;
}

void release()
{
    music::release();
    suspension_log::close();
    reported_fuel = 0.0;
    dcs::log(LOG_CATEGORY, "release");
}

// Input ----------------------------------------------------------------------------------

void command(int command, double value)
{
    switch (command) {
    case STEERING_AXIS: steering = std::clamp(value, -1.0, 1.0); break;
    case PITCH_AXIS: pitch = std::clamp(value, -1.0, 1.0); break;
    case GAS_AXIS: gas_pedal.input(value); break;
    case BRAKE_AXIS: brake_pedal.input(value); break;
    case PEDALS_AXIS: shared_pedals = std::clamp(value, -1.0, 1.0); break;
    case ENGINE_START_STOP: {
        const long action = std::lround(value);
        if (action <= 0) break;
        const bool running = engine_on() || jet_only;
        if (action == std::lround(ENGINE_START) && running) break;
        if (action == std::lround(ENGINE_STOP) && !running) break;
        if (jet_only) {
            jet_only = false; // stops it all: the drive engine is already off
            dcs::log(LOG_CATEGORY, "jet only: off");
        } else {
            engine_start_stop();
        }
        break;
    }
    case HANDBRAKE: handbrake = value > 0.5; break;
    default: break;
    }
}

// Simulation -----------------------------------------------------------------------------

void simulate(double dt)
{
    if (!(dt > 0.0) || !std::isfinite(dt)) return;
    const long cruise_mode = std::lround(cruise_active_param.get());
    cruise = cruise_mode == 1 && air_mode_param.get() > 0.5;
    ground_cruise = cruise_mode == 2 && air_mode_param.get() < 0.5;

    // Tuning values from Cockpit/Scripts/efm_settings.lua (fm/tunable.h): logged at the first step, and when they come
    // later than that
    if (settings_state == 0) settings_state = settings_loaded() ? 2 : 1;
    if (settings_state != 3) {
        if (settings_state == 1 && !settings_loaded()) {
            ++settings_wait;
        } else {
            dcs::log(LOG_CATEGORY, "efm settings: %s", settings_state == 2 ? "loaded before the first step"
                                                                            : "loaded late");
            if (settings_state == 1) dcs::log(LOG_CATEGORY, "efm settings: %u steps without them", settings_wait);
            settings_state = 3;
        }
    }

    // In the air (the contacts of the last step): the wheels do not drive, the drive engine idles, the jet pushes
    const bool air_mode = air_mode_param.get() > 0.5;
    int rear_contacts = 0;
    for (int i = 2; i < chassis::WHEELS; ++i) rear_contacts += chassis::on_ground(i) ? 1 : 0;
    const bool flying = air_mode && rear_contacts == 0;
    declutched = flying;
    jet_only_simulate(dt, flying);
    const double drive_gas = flying ? 0.0 : gas();
    const bool free = !coupled();
    engine_simulate(dt, drive_gas, free);
    drivetrain_simulate(dt, drive_gas);
    jet::simulate(dt, ignition(), flying, gas(), pursuit());
    chassis::simulate(dt, drive_force, drive_steering(), pursuit() ? PURSUIT_TRACTION : 1.0, turbo::holding(),
                      ski::holding(), handbrake, brake());
    turbo::simulate(dt, chassis::diagnostics().contacts, running());
    ski::simulate(dt, chassis::diagnostics().contacts, running(), turbo::phase() != 0);
    const double flight_roll = cruise ? std::clamp(cruise_roll_param.get(), -1.0, 1.0) : drive_steering();
    const double wheel_step = WHEEL_TURN_SPEED * dt;
    shown_steering = std::clamp(flight_roll, shown_steering - wheel_step, shown_steering + wheel_step);
    const double flight_pitch = cruise ? std::clamp(cruise_pitch_param.get(), -1.0, 1.0) : pitch;
    flight::simulate(dt, air_mode, flight_roll, flight_pitch, brake(), chassis::diagnostics().contacts,
                     chassis::force().y);
    readings_simulate(dt, gas());
    suspension_log::update(dt, {steering, gas(), brake(), gear(), auto_gear, rpm, hold});
    music::update();
    sounder_simulate();

    steering_param.set(shown_steering);
    pitch_param.set(pitch);
    gas_param.set(gas());
    brake_param.set(brake());
    rpm_param.set(rpm);
    immortal_param.set(immortal ? 1.0 : 0.0); // every frame: DCS creates the parameters again for each mission
}

// Gear -----------------------------------------------------------------------------------

void suspension_feedback(int wheel, const Wheel& info)
{
    if (wheel < 0 || wheel >= chassis::WHEELS) return;
    if (!state.wheels[wheel].received) dcs::log(LOG_CATEGORY, "suspension feedback: wheel %d", wheel);
    state.wheels[wheel] = info;
    state.wheels[wheel].received = true;
}

// Outputs --------------------------------------------------------------------------------

Vec3 force()
{
    const Vec3 a = chassis::force(), b = flight::force(), c = turbo::force(), d = jet::force();
    return {a.x + b.x + c.x + d.x, a.y + b.y + c.y + d.y, a.z + b.z + c.z + d.z};
}
Vec3 moment()
{
    const Vec3 a = chassis::moment(), b = flight::moment(), c = turbo::moment(), d = ski::moment();
    return {a.x + b.x + c.x + d.x, a.y + b.y + c.y, a.z + b.z + c.z};
}

void draw_args(float* args, size_t size)
{
    if (size <= STRUT_ARGS[1] || size <= PITCH_ARG) return;
    args[PITCH_ARG] = static_cast<float>(flight::wheel_pull());
    for (int i = 0; i < chassis::WHEELS; ++i) {
        const double metres = state.wheels[i].compression * PHYSICS_TRAVEL[i];
        args[STRUT_ARGS[i]] = static_cast<float>(std::clamp(metres / MODEL_TRAVEL[i], 0.0, 1.0));
    }
    args[STEERING_ARG] = static_cast<float>(shown_steering);
    args[GAS_ARG] = static_cast<float>(gas());
    args[BRAKE_ARG] = static_cast<float>(brake());
}

bool change_mass(double& delta, Vec3& position)
{
    delta = state.fuel - reported_fuel;
    if (std::abs(delta) < 1e-6) return false;
    position = fuel_tank;
    reported_fuel = state.fuel;
    return true;
}

double param(unsigned index)
{
    constexpr unsigned first = ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT;
    constexpr unsigned block = ED_FM_SUSPENSION_1_RELATIVE_BRAKE_MOMENT - first;
    if (index >= first && index < first + block * chassis::WHEELS) {
        const unsigned post = (index - first) / block;
        switch (first + (index - first) % block) {
        // Brake pedal, front more than rear (chassis); fully on while the car stands without drive
        case ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT:
            if (hold || (handbrake && post >= STEERED_WHEELS)) return 1.0; // handbrake: the rear wheels
            return brake() * chassis::brake_share(post);
        case ED_FM_SUSPENSION_0_GEAR_POST_STATE: return 1.0;       // always down
        case ED_FM_SUSPENSION_0_DOWN_LOCK: return 1.0;
        // Front wheels follow the steering wheel; a positive yaw turns them left. DCS also draws them (arg_wheel_yaw).
        case ED_FM_SUSPENSION_0_WHEEL_YAW: return post < STEERED_WHEELS ? -chassis::steer_angle() : 0.0;
        default: return 0.0;
        }
    }
    switch (index) {
    // Engine 1, the engine sound: coreRPM_1 = RPM / 10000, fanRPM_1 = 1 while the ignition is on (starting or
    // running), thrust_1 = gas pedal 0..1 (load)
    case ED_FM_ENGINE_1_CORE_RELATED_RPM: return rpm / 10000.0;
    case ED_FM_ENGINE_1_RELATED_RPM: return (engine == Engine::STARTING || engine == Engine::RUNNING) ? 1.0 : 0.0;
    case ED_FM_ENGINE_1_RELATED_THRUST: return engine == Engine::RUNNING ? gas() : 0.0;
    default: return 0.0;
    }
}

// Damage ---------------------------------------------------------------------------------

void damage(int element, double integrity)
{
    if (element < 0 || element >= static_cast<int>(std::size(damage_cells))) return;
    damage_cells[element] = std::clamp(1.0 - integrity, 0.0, 1.0);
    dcs::log(LOG_CATEGORY, "damage: cell %d integrity %.2f", element, integrity);
}

void repair() { std::fill(std::begin(damage_cells), std::end(damage_cells), 0.0); }

void set_immortal(bool value)
{
    if (value != immortal) dcs::log(LOG_CATEGORY, "immortal: %s", value ? "on" : "off");
    immortal = value;
}

void set_unlimited_fuel(bool value)
{
    if (value != unlimited_fuel) dcs::log(LOG_CATEGORY, "unlimited fuel: %s", value ? "on" : "off");
    unlimited_fuel = value;
}
}

"""Host-side sign/animation smoke test for the x64 EFM DLL (not a DCS test)."""
import ctypes as C
from pathlib import Path

dll = C.CDLL(str(Path(__file__).resolve().parents[2] / "bin/superheavy_efm.dll"))
dll.ed_fm_set_command.argtypes = (C.c_int, C.c_float)
dll.ed_fm_set_current_mass_state.argtypes = (C.c_double,) * 7
dll.ed_fm_set_current_state_body_axis.argtypes = (C.c_double,) * 20
dll.ed_fm_simulate.argtypes = (C.c_double,)
dll.ed_fm_set_draw_args_v2.argtypes = (C.POINTER(C.c_float), C.c_size_t)
dll.ed_fm_add_local_force.argtypes = (C.POINTER(C.c_double),) * 6
dll.ed_fm_add_local_moment.argtypes = (C.POINTER(C.c_double),) * 3


def sample():
    force = [C.c_double() for _ in range(6)]
    moment = [C.c_double() for _ in range(3)]
    args = (C.c_float * 700)()
    dll.ed_fm_simulate(0.1)
    dll.ed_fm_add_local_force(*(C.byref(v) for v in force))
    dll.ed_fm_add_local_moment(*(C.byref(v) for v in moment))
    dll.ed_fm_set_draw_args_v2(args, len(args))
    return [v.value for v in force], [v.value for v in moment], args


dll.ed_fm_set_internal_fuel.argtypes = (C.c_double,)
dll.ed_fm_get_internal_fuel.restype = C.c_double
dll.ed_fm_set_atmosphere.argtypes = (C.c_double,) * 8

dll.ed_fm_cold_start()
dll.ed_fm_set_internal_fuel(3400000)
dll.ed_fm_set_atmosphere(0, 288, 340, 1.225, 101325, 0, 0, 0)
dll.ed_fm_set_current_mass_state(2000000, 0, 31, 0, 1e9, 5e7, 1e9)
dll.ed_fm_set_current_state_body_axis(*([0.0] * 20))
dll.ed_fm_set_command(2004, -1.0)
force, moment, args = sample()
assert force[1] > 73e6 and force[0] == force[2] == moment[0] == moment[2] == 0

dll.ed_fm_set_command(2001, 0.5)
dll.ed_fm_set_command(2002, 0.5)
force, moment, args = sample()
assert force[0] > 0 and force[2] < 0 and moment[0] > 0 and moment[2] > 0
assert abs(args[600] - 0.5) < 1e-6 and abs(args[601] + 0.5) < 1e-6
assert abs(args[624] - 0.5) < 1e-6 and abs(args[625] + 0.5) < 1e-6

dll.ed_fm_set_command(2001, 0)
dll.ed_fm_set_command(2002, 0)
dll.ed_fm_set_command(195, 1)  # keyboard pitch up
force, moment, args = sample()
assert args[600] > 0 and moment[2] > 0
dll.ed_fm_set_command(196, 0)

# Ring toggles (manual): outer ring off leaves 13/33 of the thrust; arg 642 off.
dll.ed_fm_set_command(309, 1)
force, _, args = sample()
assert abs(force[1] / 73.5e6 - 13 / 33) < 0.01 and args[642] == 0.0 and args[641] == 1.0, force[1]
dll.ed_fm_set_command(309, 1)  # back on
force, _, args = sample()
assert force[1] > 73e6 and args[642] == 1.0

# Fuel burn: full throttle at sea level burns 73.5 MN / (327 s * g0) ~ 22.9 t/s.
dll.ed_fm_set_command(2004, -1.0)
dll.ed_fm_set_internal_fuel(3400000)
force, _, _ = sample()  # 0.1 s
burned = 3400000 - dll.ed_fm_get_internal_fuel()
assert abs(burned - 2292) < 5, burned
# Vacuum: same flow, thrust x 350/327.
dll.ed_fm_set_atmosphere(80000, 200, 300, 0.0, 0.0, 0, 0, 0)
force, _, _ = sample()
assert abs(force[1] / 73.5e6 - 350 / 327) < 1e-3, force[1]
# Flame-out: the last kilograms burn, then thrust is zero.
dll.ed_fm_set_internal_fuel(1000)
sample()
assert dll.ed_fm_get_internal_fuel() == 0
force, _, _ = sample()
assert force[1] == 0, force[1]

# Ascent program (command 62): ignition lights all groups by 3 s; after
# liftoff the pitch program tilts toward body +X, which needs negative gimbal
# pitch (engines push the base toward -X).
dll.ed_fm_cold_start()
dll.ed_fm_set_internal_fuel(3400000)
dll.ed_fm_set_atmosphere(0, 288, 340, 1.225, 101325, 0, 0, 0)
dll.ed_fm_set_current_mass_state(4995000, 0, 46, 0, 6e9, 5e8, 6e9)
dll.ed_fm_set_external_fuel.argtypes = (C.c_int,) + (C.c_double,) * 4
dll.ed_fm_set_external_fuel(0, 1200000, 0, 69.95, 0)
dll.ed_fm_set_command(62, 1)
for _ in range(49):  # 5 s countdown: engines stay off, clock counts T-5 .. T-0
    force, _, args = sample()
assert force[1] == 0.0 and args[640] == 0.0 and abs((args[646] - 0.5) * 1000 + 0.1) < 0.01, args[646]
for _ in range(32):
    force, _, args = sample()
assert all(args[i] == 1.0 for i in (640, 641, 642)), [args[i] for i in (640, 641, 642)]
state = [0.0] * 20
state[4] = 20.0  # climbing: liftoff detected
dll.ed_fm_set_current_state_body_axis(*state)
for _ in range(300):  # 30 s after liftoff: tilt command ~5 deg
    force, moment, args = sample()
assert args[600] < -0.05 and moment[2] < 0, (args[600], moment[2])
# MECO at the propellant reserve: only the 3 centre engines stay lit.
dll.ed_fm_set_internal_fuel(299000)
sample()  # phase switches this frame, engine groups the next
force, _, args = sample()
assert (args[640], args[641], args[642]) == (1.0, 0.0, 0.0), [args[i] for i in (640, 641, 642)]
for _ in range(35):
    _, _, args = sample()
assert args[644] == 1.0  # ship separation requested
dll.ed_fm_release()
print("TVC smoke OK: vertical thrust, two-axis force/moment signs, 13 EDM args, keyboard pitch,"
      " fuel burn 22.9 t/s, vacuum thrust, flame-out, ascent program, MECO, staging request")

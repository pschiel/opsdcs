"""3-D simulation of the Super Heavy final descent and catch: the EFM physics step (EFM/src/aircraft.cpp:
thrust, gimbals, steer_to, RCS, aero) and the flight program's catch guidance
(Cockpit/Scripts/Systems/FlightPrograms/gate.lua: run_catch, final_engines, time_to_rest), to tune the
guidance offline.

World frame as DCS: x north, y up, z east. Body frame: x forward, y = booster axis (up), z right.
Physics step DT (DCS EFM frame), flight program every LUA_DT on the previous step's state.

Usage:
  python catch_sim.py validate [dcs.log] [--last N] [--guidance rest|arms]
      Start from the DCS state at the first [catchtrace] sample of each run (catch_trace.lua) and
      compare the simulated path with the DCS trace.
  python catch_sim.py sweep [--guidance arms]
      Start offsets/velocities at the start of the final descent; score each run.
"""
import csv
import math
import re
import sys
from pathlib import Path

# EFM constants (aircraft.cpp)
G0 = 9.80665
ENGINE = 73500000.0 / 33.0
ISP_SL, ISP_VAC = 327.0, 350.0
FLOW = ENGINE / (ISP_SL * G0)
GIMBAL = math.radians(15.0)
ORIGIN_Y = 18.0
MOUNT_Y = 3.3 - ORIGIN_Y
CG_Y = 31.0 - ORIGIN_Y            # FM/config.lua center_of_mass; fuel point masses sit there too
LEVER = MOUNT_Y - CG_Y
IXZ, IY = 110000000.0, 2800000.0  # FM/config.lua moment_of_inertia
RCS_MAX = 2.0e6
AXIAL_FINS, NORMAL_LIN_FINS, CROSS_AREA, CROSS_CD = 120.0, 200.0, 630.0, 1.2
PLUME_AERO = 0.3

# Flight program constants (FlightPrograms/gate.lua)
FINAL_DECEL, FINAL_TILT = 4.4, math.radians(10.0)
K = dict(tgo_min=6.0, arms_h=70.0, damp_h=5.0, kd_low=0.6, tilt_min=math.radians(5.0), reach=3.0,
         rest_h=0.5, rest_v=0.3, settle=0.3, profile_tail=35.2)
DT, LUA_DT = 0.006, 0.02


def add(a, b): return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
def sub(a, b): return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
def mul(a, s): return [a[0] * s, a[1] * s, a[2] * s]
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
def length(a): return math.sqrt(dot(a, a))
def unit(a):
    n = length(a)
    return mul(a, 1.0 / n) if n > 1e-9 else [0.0, 1.0, 0.0]
def clamp(v, lo, hi): return max(lo, min(hi, v))


def mat_vec(m, v): return [dot(m[0], v), dot(m[1], v), dot(m[2], v)]
def mat_t_vec(m, v): return [m[0][0] * v[0] + m[1][0] * v[1] + m[2][0] * v[2],
                             m[0][1] * v[0] + m[1][1] * v[1] + m[2][1] * v[2],
                             m[0][2] * v[0] + m[1][2] * v[1] + m[2][2] * v[2]]


def rotation_from_axis(up):
    """Body->world matrix with body +Y along `up` and body +X as close to north as possible."""
    y = unit(up)
    x = unit(sub([1.0, 0.0, 0.0], mul(y, y[0])))
    z = cross(x, y)
    return [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]


def rotate(m, w_world, dt):
    """Apply a small world-frame rotation w*dt to the body->world matrix and re-orthonormalise."""
    angle = length(w_world) * dt
    if angle < 1e-12:
        return m
    k = mul(w_world, 1.0 / length(w_world))
    c, s = math.cos(angle), math.sin(angle)
    cols = [[m[0][i], m[1][i], m[2][i]] for i in range(3)]
    out = []
    for v in cols:  # Rodrigues
        out.append(add(add(mul(v, c), mul(cross(k, v), s)), mul(k, dot(k, v) * (1 - c))))
    y = unit(out[1])
    x = unit(sub(out[0], mul(y, dot(out[0], y))))
    z = cross(x, y)
    return [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]


def atmosphere(h):
    t0 = 293.15  # mission temperature 20 C
    p = 101325.0 * max(0.0, 1 - 2.25577e-5 * h) ** 5.25588
    t = t0 - 0.0065 * h
    return p, p / (287.05 * t)


def aero_force(v, rho):
    """Body-frame aero force, fins out (aircraft.cpp aero_force with u = body +Y)."""
    v_ax = v[1]
    v_cr = [v[0], 0.0, v[2]]
    r = 0.5 * rho
    f = [0.0, -r * AXIAL_FINS * abs(v_ax) * v_ax, 0.0]
    k = -r * (NORMAL_LIN_FINS * abs(v_ax) + CROSS_CD * CROSS_AREA * length(v_cr))
    return add(f, mul(v_cr, k))


class Booster:
    def __init__(self, pos, vel, up, rates_world, mass, ground_asl):
        self.pos, self.vel, self.R = list(pos), list(vel), rotation_from_axis(up)
        self.w = mat_t_vec(self.R, rates_world)  # body rates
        self.w[1] = 0.0
        self.mass, self.ground = mass, ground_asl
        self.pitch = self.roll = 0.0
        self.aero_accel = [0.0, 0.0, 0.0]
        # commands (written by the program)
        self.n_gimb, self.throttle, self.dir, self.max_rate, self.wn = 5, 0.4, [0.0, 1.0, 0.0], 0.3, 1.0
        self.n_fixed, self.asl0 = 0, ground_asl
        self.thrust_scale = 1.0

    def up(self): return [self.R[0][1], self.R[1][1], self.R[2][1]]

    def step(self, dt):
        p, rho = atmosphere(self.pos[1] + self.asl0)
        self.thrust_scale = ISP_VAC / ISP_SL - (ISP_VAC / ISP_SL - 1.0) * min(1.0, p / 101325.0)
        per_engine = ENGINE * self.thrust_scale * self.throttle
        gimballed = per_engine * self.n_gimb
        # steer_to (EFM)
        a = self.up()
        d = unit(self.dir)
        e = cross(a, d)
        s, c = length(e), dot(a, d)
        angle = math.atan2(s, c)
        axis = mul(e, 1.0 / s) if s > 1e-6 else [self.R[0][0], self.R[1][0], self.R[2][0]]
        zeta = 0.9
        rate_cmd = min(self.max_rate, self.wn / (2 * zeta) * angle)
        w_world = mat_vec(self.R, self.w)
        spin = mul(a, dot(w_world, a))
        rate_err = sub(mul(axis, rate_cmd), sub(w_world, spin))
        tb = mat_t_vec(self.R, mul(rate_err, 2 * zeta * self.wn))
        mx, mz = IXZ * tb[0], IXZ * tb[2]
        pitch_cmd = roll_cmd = gx = gz = 0.0
        if gimballed > 1.0:
            lim = math.sin(GIMBAL)
            side_x = clamp(-mz / LEVER / gimballed, -lim, lim)
            side_z = clamp(mx / LEVER / gimballed, -lim, lim)
            pitch_cmd, roll_cmd = math.asin(side_x) / GIMBAL, -math.asin(side_z) / GIMBAL
            gz, gx = -LEVER * side_x * gimballed, LEVER * side_z * gimballed
        travel = dt * 4.0
        self.pitch += clamp(pitch_cmd - self.pitch, -travel, travel)
        self.roll += clamp(roll_cmd - self.roll, -travel, travel)
        rcs_x, rcs_z = mx - gx, mz - gz
        r = math.hypot(rcs_x, rcs_z)
        if r > RCS_MAX:
            rcs_x, rcs_z = rcs_x * RCS_MAX / r, rcs_z * RCS_MAX / r
        # fuel
        self.mass -= FLOW * (self.n_gimb + self.n_fixed) * self.throttle * dt
        # forces
        g = math.hypot(self.pitch, self.roll)
        if g > 1.0:
            self.pitch, self.roll = self.pitch / g, self.roll / g
        aa, bb = self.pitch * GIMBAL, -self.roll * GIMBAL
        side_x = gimballed * math.sin(aa) * math.cos(bb)
        side_z = gimballed * math.sin(bb)
        v_body = mat_t_vec(self.R, self.vel)
        retro = (gimballed + per_engine * self.n_fixed) > 0 and v_body[1] < 0
        aero = aero_force(v_body, rho * (PLUME_AERO if retro else 1.0))
        self.aero_accel = mul(mat_vec(self.R, aero), 1.0 / self.mass)
        fixed = per_engine * self.n_fixed
        f_body = [side_x + aero[0], fixed + gimballed * math.cos(aa) * math.cos(bb) + aero[1], side_z + aero[2]]
        m_body = [LEVER * side_z + rcs_x, 0.0, -LEVER * side_x + rcs_z]
        # rigid body (diagonal inertia, yaw held)
        acc = add(mul(mat_vec(self.R, f_body), 1.0 / self.mass), [0.0, -G0, 0.0])
        self.vel = add(self.vel, mul(acc, dt))
        self.pos = add(self.pos, mul(self.vel, dt))
        self.w[0] += m_body[0] / IXZ * dt
        self.w[2] += m_body[2] / IXZ * dt
        self.w[1] = 0.0
        self.R = rotate(self.R, mat_vec(self.R, self.w), dt)


class Program:
    """run_catch + final_engines + steer command, from the start of the final descent."""

    def __init__(self, rest, guidance, params=None):
        self.rest, self.guidance = rest, guidance
        self.params = params or dict(kv=0.5, vmax=4.0, margin=2.0, tmin=3.0)
        self.r0 = self.h0 = None
        self.five, self.switch_at, self.stable, self.caught = True, -1e9, 0.0, None

    def time_to_rest(self, h):
        a, k = self.params.get("decel", FINAL_DECEL), self.params.get("kexp", 0.5)
        tail = 2 * a / (k * k)  # sqrt(2 a h) = k h
        t = math.log(max(min(h, tail), K["rest_h"]) / K["rest_h"]) / k
        if h > tail:
            t += (math.sqrt(2 * a * h) - math.sqrt(2 * a * tail)) / a
        return t

    def run(self, b, now, dt):
        d = [b.pos[0] - self.rest[0], 0.0, b.pos[2] - self.rest[2]]
        v = [b.vel[0], 0.0, b.vel[2]]
        dist = length(d)
        he = b.pos[1] - self.rest[1]
        # Align, then sink (params align_h): the profile ends align_h above rest height until the booster is
        # over the catch point (within align_d and align_v); from then it sinks to rest height with the
        # sideways speed damped and a soft hold on the point.
        align_h = self.params.get("align_h")
        if align_h is not None and not getattr(self, "sinking", False):
            if dist < self.params.get("align_d", 1.0) and length(v) < self.params.get("align_v", 0.3):
                self.sinking = True
                self.sink_at = he
        aligning = align_h is not None and not getattr(self, "sinking", False)
        hp = he - align_h if aligning else he
        a_v, k_v = self.params.get("decel", FINAL_DECEL), self.params.get("kexp", 0.5)
        vd = -min(math.sqrt(2 * a_v * hp), k_v * hp) if hp > 0 else min(1.0, -0.5 * hp)
        av = max(0.3 * G0, G0 + 2.5 * (vd - b.vel[1]))
        tilt = max(K["tilt_min"], self.params.get("tilt", FINAL_TILT) * clamp(hp / 20, 0, 1))
        t_rest = self.time_to_rest(max(hp, 0.0))
        arms_h = self.params.get("arms_h", K["arms_h"])
        low = arms_h if self.guidance in ("arms", "vel", "path", "arc") else K["damp_h"]
        if self.guidance == "gate2":
            # One vertical profile from the handover to rest: v = c * he^p (c from the handover state), its
            # deceleration p v^2 / he falls smoothly to zero at touchdown. Sideways: onto the gate G (gD out
            # along `outb`) until gH, then a minimum-jerk move into the catch point over gf x the profile
            # time from gH to rest, referenced `lead` s ahead.
            p = self.params
            gD, gH, pe = p.get("gD", 25.0), p.get("gH", 100.0), p.get("pexp", 0.65)
            outb = p.get("outb", [1.0, 0.0, 0.0])
            g_lat = [outb[0] * gD, 0.0, outb[2] * gD]
            hs = p.get("hs", 0.0)
            if getattr(self, "pc", None) is None:
                if hs > 0 and p.get("afix"):  # v^2 = 2 a h^2 / (h + hs), fixed a (vertical left alone)
                    self.pc = p["afix"]
                elif hs > 0:  # same profile, a from the handover state
                    h0 = max(he, 1.0)
                    self.pc = b.vel[1] ** 2 * (h0 + hs) / (2 * h0 * h0)
                else:
                    self.pc = max(-b.vel[1], 1.0) / max(he, 1.0) ** pe

            def vprof(h):
                h = max(h, 0.0)
                return math.sqrt(2 * self.pc * h * h / (h + hs)) if hs > 0 else self.pc * h ** pe

            h_rest = K["rest_h"]  # caught here (0.5 m); the exponential tail would never reach 0

            def t_to(h):  # profile time from height h down to h_rest (numeric for the blend profile)
                if h <= h_rest:
                    return 0.0
                if hs <= 0:
                    return (h ** (1 - pe) - h_rest ** (1 - pe)) / (self.pc * (1 - pe))
                t, n = 0.0, 80
                for i in range(n):  # geometric steps resolve the tail
                    a = h_rest * (h / h_rest) ** ((i + 1) / n)
                    c = h_rest * (h / h_rest) ** (i / n)
                    t += (a - c) / max(vprof(0.5 * (a + c)), 0.05)
                return t
            vd = -vprof(he) if he > 0 else min(1.0, -0.5 * he)
            av = max(0.3 * G0, G0 + 2.5 * (vd - b.vel[1]))
            tilt = p.get("tilt", FINAL_TILT) if he > p.get("tilt_low_h", 5.0) else K["tilt_min"]
            # plag: the sideways force follows the tilt command ~plag s late; the feedback acts on the state
            # predicted plag s ahead with the sideways acceleration of the current attitude (plus aero).
            plag = p.get("plag", 0.0)
            dp, vp = d, v
            if plag > 0:
                u = b.up()
                a_cur = [u[0] / max(u[1], 0.1) * av + b.aero_accel[0], 0.0, u[2] / max(u[1], 0.1) * av + b.aero_accel[2]]
                dp = add(d, add(mul(v, plag), mul(a_cur, 0.5 * plag * plag)))
                vp = add(v, mul(a_cur, plag))
            # tlat given: the move lasts tlat s and starts when tlat + tend s of the profile are left (the gate
            # height follows from the profile); else it starts at gH and lasts gf x the profile time from gH.
            tlat, tend = p.get("tlat"), p.get("tend", 2.0)
            t_left = t_to(he)
            started = getattr(self, "g_t0", None) is not None
            if not started and (t_left > tlat + tend if tlat else he > gH):
                # gsettle: reach the gate this many s before the diagonal starts (settled there)
                t_g = ((t_left - tlat - tend) if tlat else (t_left - t_to(gH))) - p.get("gsettle", 0.0)
                tgo = max(p.get("tgo_min", K["tgo_min"]), t_g)
                e = sub(dp, g_lat)
                ah = sub(mul(e, -6 / (tgo * tgo)), mul(vp, 4 / tgo))
            else:
                if not started:
                    self.g_t0, self.g_r0 = now, list(d)
                T = tlat if tlat else p.get("gf", 0.8) * t_to(gH)
                if tlat and p.get("sync"):
                    # progress from the profile time left at the actual height (keeps the move in step with
                    # the real descent); rate from the actual sink rate
                    tau = clamp(1 - (t_left - tend - p.get("lead", 0.0)) / tlat, 0.0, 1.0)
                    rate = max(-b.vel[1], 0.0) / max(vprof(he), 0.05) / tlat   # d tau / dt
                else:
                    tau = clamp((now - self.g_t0 + p.get("lead", 0.0)) / T, 0.0, 1.0)
                    rate = 1.0 / T
                Q = tau ** 3 * (10 - 15 * tau + 6 * tau * tau)
                Q1 = 30 * tau * tau * (1 - tau) ** 2 * rate
                Q2 = 60 * tau * (1 - tau) * (1 - 2 * tau) * rate * rate
                r_ref, v_ref, a_ff = mul(self.g_r0, 1 - Q), mul(self.g_r0, -Q1), mul(self.g_r0, -Q2)
                ah = add(a_ff, add(mul(sub(r_ref, dp), p.get("kp", 0.05)), mul(sub(v_ref, vp), p.get("kv", 0.4))))
                if t_left < p.get("upright_t", 0.0):
                    # last seconds: only straighten up (no position correction); the pins land where they are
                    ah = [0.0, 0.0, 0.0]
            t_rest = t_to(he)
        elif self.guidance == "gate":
            # Gate G: gD m out along `outb` (open side), gH m above rest height. Above G: vertical profile to
            # gV m/s at gH, sideways onto G (time-to-go guidance). Below G: smoothstep path from G into the
            # catch point (vertical at G and at the catch, diagonal between) with feedforward; vertical:
            # constant deceleration from gV to rest, kexp tail.
            p = self.params
            gD, gH, gV = p.get("gD", 30.0), p.get("gH", 60.0), p.get("gV", 8.0)
            outb = p.get("outb", [1.0, 0.0, 0.0])
            g_lat = [outb[0] * gD, 0.0, outb[2] * gD]
            a_v, k_v = p.get("decel", FINAL_DECEL), p.get("kexp", 0.7)
            a2 = gV * gV / (2 * gH)
            if he > gH:
                vd = -math.sqrt(gV * gV + 2 * a_v * (he - gH))
            elif he > 0:
                vd = -min(math.sqrt(2 * a2 * he), k_v * he)
            else:
                vd = min(1.0, -0.5 * he)
            av = max(0.3 * G0, G0 + 2.5 * (vd - b.vel[1]))
            tilt = p.get("tilt", FINAL_TILT) if he > 5 else K["tilt_min"]
            if he > gH:
                tgo = max(p.get("tgo_min", K["tgo_min"]), (-b.vel[1] - gV) / a_v)
                e = sub(d, g_lat)
                ah = sub(mul(e, -6 / (tgo * tgo)), mul(v, 4 / tgo))
            else:
                # Minimum-jerk move in time from where it crossed gH to the catch point, over the time the
                # vertical profile needs from gH to rest (2 gH / gV): zero sideways speed and acceleration at
                # both ends.
                if getattr(self, "g_t0", None) is None:
                    self.g_t0, self.g_r0 = now, list(d)
                T = p.get("gf", 1.0) * 2 * gH / gV
                tau = clamp((now - self.g_t0 + p.get("lead", 0.0)) / T, 0.0, 1.0)
                Q = tau ** 3 * (10 - 15 * tau + 6 * tau * tau)
                Q1 = 30 * tau * tau * (1 - tau) ** 2 / T
                Q2 = 60 * tau * (1 - tau) * (1 - 2 * tau) / (T * T)
                r_ref = mul(self.g_r0, 1 - Q)
                v_ref = mul(self.g_r0, -Q1)
                a_ff = mul(self.g_r0, -Q2)
                ah = add(a_ff, add(mul(sub(r_ref, d), p.get("kp", 0.1)), mul(sub(v_ref, v), p.get("kv", 0.6))))
            t_rest = 0.0
        elif align_h is not None and not aligning:
            ah = sub(mul(d, -self.params.get("sink_kp", 0.05)), mul(v, self.params.get("sink_kd", 0.6)))
        elif aligning and hp < self.params.get("align_band", 50.0):
            # Near the align height: speed command toward the point that can always be braked with half the
            # sideways authority (no overshoot when saturated), speed loop on top.
            a_lim = max(av, 0.3 * G0) * math.tan(tilt)
            sp = min(self.params.get("align_k", 0.4) * dist, math.sqrt(a_lim * dist))
            v_cmd = mul(d, -sp / dist) if dist > 1e-6 else [0.0, 0.0, 0.0]
            ah = mul(sub(v_cmd, v), self.params.get("align_kv", 0.8))
        elif self.guidance == "arc":
            # Cubic reference in s = (he - arms_h) / span from the actual offset r0 and sideways speed v0 at
            # the start (s = 1) to zero offset and speed at arms_h (s = 0): r(s) = B s^2 + A s^3 with
            # A + B = r0, 3A + 2B = r'(1) = v0 * span / vy0. Feedforward = r'(s) (ds/dt)^2 + r'(s) d2s/dt2,
            # ds/dt = vy / span; small feedback on top. Below arms_h: hold (speed to zero).
            p = self.params
            if self.r0 is None:
                self.h0 = max(he, K["arms_h"] + 1.0)
                span0 = self.h0 - K["arms_h"]
                vy0 = min(b.vel[1], -1.0)
                r1 = mul(v, span0 / vy0)
                self.A = sub(r1, mul(d, 2.0))
                self.B = sub(mul(d, 3.0), r1)
                self.r0 = d
            span = self.h0 - K["arms_h"]
            if he > K["arms_h"]:
                s = clamp((he - K["arms_h"]) / span, 0.0, 1.0)
                r_ref = add(mul(self.B, s * s), mul(self.A, s ** 3))
                dr = add(mul(self.B, 2 * s), mul(self.A, 3 * s * s))
                ddr = add(mul(self.B, 2.0), mul(self.A, 6 * s))
                sd = b.vel[1] / span
                sdd = (av - G0) / span
                v_ref = mul(dr, sd)
                a_ref = add(mul(ddr, sd * sd), mul(dr, sdd))
                ah = add(a_ref, add(mul(sub(r_ref, d), p["kp"]), mul(sub(v_ref, v), p["kv"])))
            else:
                ah = add(mul(d, -p["kp_low"]), mul(v, -p["kv"]))
        elif self.guidance == "path":
            # Reference path from the offset at the start of the final descent (r0 at h0) to the catch
            # point at arms_h: r_ref = r0 * s^p, s = (he - arms_h) / (h0 - arms_h). Tracks position and
            # the path's speed (slope times sink rate); below arms_h r_ref = 0, v_ref = 0.
            p = self.params
            if self.r0 is None:
                self.r0, self.h0 = list(d), max(he, K["arms_h"] + 1.0)
            span = self.h0 - K["arms_h"]
            s = clamp((he - K["arms_h"]) / span, 0.0, 1.0)
            r_ref = mul(self.r0, s ** p["p"])
            v_ref = mul(self.r0, p["p"] * s ** (p["p"] - 1) / span * b.vel[1]) if s > 0 else [0.0, 0.0, 0.0]
            ah = add(mul(sub(r_ref, d), p["kp"]), mul(sub(v_ref, v), p["kv"]))
        elif self.guidance == "vel":
            # Speed control: target sideways speed toward the point, arriving `margin` s before the arm
            # entry, capped at vmax; constant gain kv on the speed error. Below arms_h: target speed 0.
            p = self.params
            if he <= low and not (he < K["rest_h"] and dist > K["reach"]):
                v_cmd = [0.0, 0.0, 0.0]
            else:
                t_arm = max(p["tmin"], t_rest - self.time_to_rest(K["arms_h"]) - p["margin"])
                v_cmd = mul(d, -1.0 / t_arm)
                if length(v_cmd) > p["vmax"]:
                    v_cmd = mul(v_cmd, p["vmax"] / length(v_cmd))
            ah = mul(sub(v_cmd, v), p["kv"])
        elif he <= low:
            ah = mul(v, -K["kd_low"])
        else:
            tgo_end = self.time_to_rest(arms_h) if self.guidance == "arms" else 0.0
            tgo = max(self.params.get("tgo_min", K["tgo_min"]), t_rest - tgo_end)
            ah = sub(mul(d, -6 / (tgo * tgo)), mul(v, 4 / tgo))
        ah = sub(ah, [b.aero_accel[0], 0.0, b.aero_accel[2]])
        a_floor = ENGINE * b.thrust_scale * (5 if self.five else 3) * 0.4 / b.mass if self.params.get("floor") else 0.0
        a_max = max(av, a_floor) * math.tan(tilt)
        if length(ah) > a_max:
            ah = mul(ah, a_max / length(ah))
        if "trate" in self.params:
            # commanded sideways acceleration changes at most like a tilt of trate deg/s
            last = getattr(self, "ah_last", None)
            if last is None:
                u = b.up()
                last = [u[0] / max(u[1], 0.1) * av, 0.0, u[2] / max(u[1], 0.1) * av]
            step = av * math.radians(self.params["trate"]) * dt
            dlt = sub(ah, last)
            if length(dlt) > step:
                ah = add(last, mul(dlt, step / length(dlt)))
            self.ah_last = ah
        acc = [ah[0], av, ah[2]]
        need = b.mass * length(acc)
        slow = vd - b.vel[1]
        t3 = ENGINE * b.thrust_scale * 3
        if now - self.switch_at >= 2:
            if self.five and need < 0.85 * t3:
                self.five, self.switch_at = False, now
            elif not self.five and need > 0.98 * t3 and slow > 4:
                self.five, self.switch_at = True, now
        b.n_gimb = 5 if self.five else 3
        b.throttle = clamp(need / (t3 * 5 / 3 if self.five else t3), 0.4, 1.0)
        b.dir, b.max_rate, b.wn = unit(acc), self.params.get("rate", 0.3), self.params.get("wn", 1.0)
        still = abs(he) < K["rest_h"] and abs(b.vel[1]) < K["rest_v"]
        self.stable = self.stable + dt if still else 0.0
        if self.stable >= K["settle"] and self.caught is None:
            self.caught = now


def isa_density(y):
    h = max(0.0, y)
    if h < 11000:
        t = 288.15 - 0.0065 * h
        p = 101325 * (t / 288.15) ** 5.25588
    else:
        t, p = 216.65, 22632.1 * math.exp(-(h - 11000) / 6341.62)
    return p / (287.053 * t)


PAD_BELOW_REST = 124.59 - 47.18 - (19.97 + 18.0)  # mechazilla.lua: rest above the pad (ground_y) target height
BURN_END_H, SWITCH_SPEED, PLAN_THROTTLE, SHORT_DIST = 500.0, 60.0, 0.85, 20.0
TILT_13, TILT_FADE, GUIDANCE_PERIOD = math.radians(30.0), math.radians(8.0), 0.1


class Landing:
    """FlightPrograms/gate.lua LANDING phase: 13 engines, throttle sized so the retro burn ends BURN_END_H above the
    pad, ZEM/ZEV steering onto the aim point SHORT_DIST along `outbound` (tower heading) from the pad."""

    def __init__(self, outbound, asl0, params=None):
        self.pad_y = -PAD_BELOW_REST
        short = (params or {}).get("short", SHORT_DIST)
        self.aim = [outbound[0] * short, 0.0, outbound[2] * short]
        self.asl0 = asl0
        self.params = params or {}
        self.next_guidance, self.thr, self.t_left, self.stamp = 0.0, 0.85, 10.0, 0.0
        self.done = False
        # coast before ignition (params coast=True): engines off, engines-first, ignition when the burn at
        # plan throttle would end at burn_end_h
        self.lit = not self.params.get("coast", False)
        self.t_fin = self.params.get("t_fin")  # f(he above rest) -> final-descent time to arms_h (unified aim)

    def predict_retro(self, b, thr):
        thrust = ENGINE * b.thrust_scale * 13 * thr
        flow = FLOW * 13 * thr
        px, py, pz = b.pos
        vx, vy, vz = b.vel
        m, t, step = b.mass, 0.0, 0.1
        _, rho_now = atmosphere(b.pos[1] + self.asl0)
        ratio = clamp(rho_now / isa_density(b.pos[1] + self.asl0), 0.8, 1.25)
        while -vy > self.params.get("switch", SWITCH_SPEED) and py > self.pad_y and t < 60:
            s = math.sqrt(vx * vx + vy * vy + vz * vz)
            a = (thrust + 0.5 * PLUME_AERO * ratio * isa_density(py + self.asl0) * s * s * AXIAL_FINS) / m
            k = a / s * step
            vx, vy, vz = vx - vx * k, vy - vy * k, vz - vz * k
            vy -= G0 * step
            px, py, pz = px + vx * step, py + vy * step, pz + vz * step
            m = max(275000.0, m - flow * step)
            t += step
        return py, t

    def burn_throttle(self, b):
        def end_h(thr): return self.predict_retro(b, thr)[0] - self.pad_y
        lo, hi = 0.4, 1.0
        bend = self.params.get("bend", BURN_END_H)
        if end_h(hi) < bend:
            return hi
        if end_h(lo) > bend:
            return lo
        for _ in range(8):
            mid = 0.5 * (lo + hi)
            if end_h(mid) < bend:
                lo = mid
            else:
                hi = mid
        return 0.5 * (lo + hi)

    def run(self, b, now, dt):
        if not self.lit:
            b.n_gimb, b.n_fixed, b.throttle = 0, 0, 0.0
            b.dir, b.max_rate, b.wn = unit(mul(b.vel, -1.0)), 0.3, 1.0
            if now >= self.next_guidance:
                self.next_guidance = now + GUIDANCE_PERIOD
                plan = self.params.get("plan", PLAN_THROTTLE)
                if self.predict_retro(b, plan)[0] - self.pad_y <= self.params.get("bend", BURN_END_H):
                    self.lit, self.ignite_t, self.ignite_h = True, now, b.pos[1]
                    self.next_guidance = now
            return
        b.n_gimb, b.n_fixed = 13, 0
        if now >= self.next_guidance:
            self.next_guidance = now + GUIDANCE_PERIOD
            self.thr = self.burn_throttle(b)
            self.t_left = self.predict_retro(b, self.thr)[1]
            self.stamp = now
        b.throttle = self.thr
        t_rem = max(0.0, self.t_left - (now - self.stamp))
        acc = ENGINE * b.thrust_scale * 13 * self.thr / b.mass
        a_max = acc * math.sin(min(self.params.get("tilt_13", TILT_13), self.params.get("tilt_fade", TILT_FADE) * t_rem))
        tz = max(self.params.get("tzmin", 2.0), t_rem - self.params.get("margin", 0.0))
        if self.t_fin is not None:
            # one target for burn and final descent: the catch point, reached at arms_h
            h_end = self.params.get("bend", BURN_END_H) - PAD_BELOW_REST
            tz = max(self.params.get("tzmin", 2.0), t_rem + self.t_fin(h_end))
        aim = self.params.get("aim", self.aim)
        d = [b.pos[0] - aim[0], 0.0, b.pos[2] - aim[2]]
        v = [b.vel[0], 0.0, b.vel[2]]
        a = sub(sub(mul(d, -6 / (tz * tz)), mul(v, 4 / tz)), [b.aero_accel[0], 0.0, b.aero_accel[2]])
        if length(a) > a_max:
            a = mul(a, a_max / length(a))
        b.dir = unit([a[0], math.sqrt(max(0.0, acc * acc - dot(a, a))), a[2]])
        b.max_rate, b.wn = 0.3, self.params.get("wn", 1.0)
        if -b.vel[1] < self.params.get("switch", SWITCH_SPEED) or b.pos[1] - self.pad_y < 150:
            self.done = True


def simulate(b, prog, t_max=60.0, sample=0.25, landing=None):
    t, next_lua, next_sample, out = 0.0, 0.0, 0.0, []
    prog.five, prog.switch_at = True, 0.0  # FINAL entry: 5 engines, switch timer starts
    phase = "landing" if landing else "final"
    while t < t_max and prog.caught is None:
        if t >= next_lua - 1e-9:
            if phase == "landing":
                landing.run(b, t, LUA_DT)
                if landing.done:
                    phase = "final"
                    prog.five, prog.switch_at = True, t
            else:
                prog.run(b, t, LUA_DT)
            next_lua += LUA_DT
        b.step(DT)
        t += DT
        if t >= next_sample - 1e-9:
            next_sample += sample
            up = b.up()
            out.append(dict(t=t, phase=phase if not (landing and not landing.lit) else "coast",
                            he=b.pos[1] - prog.rest[1], dn=b.pos[0] - prog.rest[0], de=b.pos[2] - prog.rest[2],
                            vn=b.vel[0], ve=b.vel[2], vy=b.vel[1], tn=math.degrees(math.asin(clamp(up[0], -1, 1))),
                            n_eng=b.n_gimb, thr=b.throttle,
                            tilt=math.degrees(math.acos(clamp(up[1], -1, 1)))))
    return out, prog.caught


# --- DCS traces --------------------------------------------------------------------------------
TRACE = re.compile(r"\[catchtrace\] t=(\S+) he=(\S+) dN=(\S+) dE=(\S+) dist=\S+ vN=(\S+) vE=(\S+) aN=\S+ aE=\S+ "
                   r"vy=(\S+) tilt=(\S+) tilt_az=(\S+) phase=(\S+)")
FINAL = re.compile(r"program final t=\S+ h=\S+ fuel=\S+ mass=(\S+)")
LANDING = re.compile(r"program landing t=\S+ h=\S+ fuel=\S+ mass=(\S+)")
PLANNED = re.compile(r"program catch planned: rest=\((\S+),(\S+),(\S+)\) hdg=(\S+)")


def dcs_runs(log):
    runs, cur, mass, lmass = [], None, None, None
    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        m = FINAL.search(line)
        if m:
            mass = float(m.group(1))
            if cur is not None:
                cur["mass"] = mass
            continue
        m = LANDING.search(line)
        if m:
            lmass = float(m.group(1))
            if cur is not None:
                cur["lmass"] = lmass
            continue
        m = PLANNED.search(line)
        if m and cur is not None:
            cur["rest_y"], cur["hdg"] = float(m.group(2)), float(m.group(4))
            continue
        m = TRACE.search(line)
        if not m:
            continue
        s = dict(zip(("t", "he", "dn", "de", "vn", "ve", "vy", "tilt", "az"), map(float, m.groups()[:9])))
        s["phase"] = m.group(10)
        if cur is not None and s["t"] < cur["samples"][-1]["t"]:
            runs.append(cur); cur = None
        if cur is None:
            cur = dict(samples=[], mass=mass, lmass=lmass)
        cur["samples"].append(s)
    if cur:
        runs.append(cur)
    return runs


def up_vector(tilt_deg, az_deg):
    t, a = math.radians(tilt_deg), math.radians(az_deg)
    return [math.sin(t) * math.cos(a), math.cos(t), math.sin(t) * math.sin(a)]


def validate(log, last, guidance):
    runs = [r for r in dcs_runs(log) if any(s["phase"] in ("final", "catch_close") for s in r["samples"])]
    for i, r in enumerate(runs[-last:] if last else runs, 1):
        samples = [s for s in r["samples"] if s["phase"] in ("final", "catch_close", "caught")]
        s0, s1 = samples[0], samples[1]
        u0, u1 = up_vector(s0["tilt"], s0["az"]), up_vector(s1["tilt"], s1["az"])
        rates = mul(cross(u0, u1), 1.0 / (s1["t"] - s0["t"]))
        rest = [0.0, 0.0, 0.0]
        b = Booster([s0["dn"], s0["he"], s0["de"]], [s0["vn"], s0["vy"], s0["ve"]], u0, rates, r["mass"], 0.0)
        out, caught = simulate(b, Program(rest, guidance))
        print(f"run {i}: start he={s0['he']:.0f} d=({s0['dn']:.1f},{s0['de']:.1f}) v=({s0['vn']:.1f},{s0['ve']:.1f},{s0['vy']:.1f}) "
              f"tilt={s0['tilt']:.1f} mass={r['mass']:.0f}")
        print("   he   | DCS dist  dN     dE    vh   tilt | SIM dist  dN     dE    vh   tilt")
        for h in (400, 300, 200, 150, 100, 70, 50, 30, 20, 10, 5, 2, 1, 0.5):
            a = next((s for s in samples if s["he"] <= h), None)
            c = next((s for s in out if s["he"] <= h), None)
            if not a or not c:
                continue
            fa = f"{math.hypot(a['dn'], a['de']):6.2f} {a['dn']:6.2f} {a['de']:6.2f} {math.hypot(a['vn'], a['ve']):4.2f} {a['tilt']:4.1f}"
            fc = f"{math.hypot(c['dn'], c['de']):6.2f} {c['dn']:6.2f} {c['de']:6.2f} {math.hypot(c['vn'], c['ve']):4.2f} {c['tilt']:4.1f}"
            print(f"  {h:5.1f} | {fa} | {fc}")


def score(out):
    def at(h):
        return next((math.hypot(s["dn"], s["de"]) for s in out if s["he"] <= h), float("nan"))
    low = [s for s in out if s["he"] <= 5]
    path5 = sum(math.hypot(b["dn"] - a["dn"], b["de"] - a["de"]) for a, b in zip(low, low[1:]))
    arms = max((math.hypot(s["dn"], s["de"]) for s in out if s["he"] <= 65.18), default=float("nan"))
    return at(65.18), arms, at(0.5), path5


def sweep(guidance):
    print("start: he=460 m, vy=-58 m/s; offset (m) and horizontal speed (m/s)")
    print("  offset   v_h  | d65   arms_max  d0   path5")
    for off in (5, 20, 40, 80):
        for vh in (0.0, 2.0, 5.0):
            for ang in (0, 90):
                a = math.radians(ang)
                pos = [off, 460.0, 0.0]
                vel = [vh * math.cos(a), -58.0, vh * math.sin(a)]
                b = Booster(pos, vel, [0, 1, 0], [0, 0, 0], 490000.0, 0.0)
                out, caught = simulate(b, Program([0.0, 0.0, 0.0], guidance))
                d65, arms, d0, path5 = score(out)
                print(f"  {off:5.0f} {vh:4.1f}@{ang:2d} | {d65:5.1f} {arms:6.1f} {d0:6.2f} {path5:5.2f}")


def start_states(log):
    """The DCS states at the start of the final descent (last 5 runs) plus harder synthetic ones."""
    states = []
    runs = [r for r in dcs_runs(log) if any(s["phase"] in ("final", "catch_close") for s in r["samples"])][-5:]
    for r in runs:
        s0, s1 = [s for s in r["samples"] if s["phase"] in ("final", "catch_close")][:2]
        u0, u1 = up_vector(s0["tilt"], s0["az"]), up_vector(s1["tilt"], s1["az"])
        states.append(dict(pos=[s0["dn"], s0["he"], s0["de"]], vel=[s0["vn"], s0["vy"], s0["ve"]], up=u0,
                           rates=mul(cross(u0, u1), 1.0 / (s1["t"] - s0["t"])), mass=r["mass"]))
    for off, vout, vside in ((30, 6, 0), (60, 4, 0), (40, -4, 3), (10, 0, 6), (60, 0, 0), (45, 6, 3), (20, -6, 0), (0, 5, 0)):
        states.append(dict(pos=[off, 440.0, 0.0], vel=[vout, -58.0, vside], up=[0, 1, 0], rates=[0, 0, 0], mass=492000.0))
    return states


def run_state(st, guidance, params):
    b = Booster(st["pos"], st["vel"], st["up"], st["rates"], st["mass"], 0.0)
    out, caught = simulate(b, Program([0.0, 0.0, 0.0], guidance, params))
    if not out:
        return dict(d65=float("nan"), arms=float("nan"), d0=float("nan"), path5=float("nan"), tilt=0, vh=0, caught=False)
    d65, arms, d0, path5 = score(out)
    tilt = max(s["tilt"] for s in out)
    vh = max(math.hypot(s["vn"], s["ve"]) for s in out if s["he"] <= 100)
    return dict(d65=d65, arms=arms, d0=d0, path5=path5, tilt=tilt, vh=vh, caught=caught is not None)


def tune(log):
    states = start_states(log)[:5] + [
        dict(pos=[off, 440.0, side], vel=[vout, -58.0, vside], up=[0, 1, 0], rates=[0, 0, 0], mass=492000.0)
        for off, side, vout, vside in ((20, 0, 6, 0), (30, 0, 0, 0), (20, 8, 3, -3), (35, -5, -4, 2), (10, 0, 0, 4))]
    results = []
    for pw in (0.0, 0.03):
        for kp in (0.02, 0.05, 0.1):
            for kv in (0.2, 0.4, 0.6):
              for tl in (10, 15, 20):
                p = dict(kp_low=pw, kp=kp, kv=kv, tilt=math.radians(tl), floor=True)
                rs = [run_state(st, "arc", p) for st in states]
                worst = max(r["arms"] for r in rs)
                cost = worst + 2 * max(r["path5"] for r in rs) + 0.2 * max(r["tilt"] for r in rs)
                results.append((cost, p, rs))
                print(f"kp_low={pw} kp={kp} kv={kv} tilt={tl}: arms_max worst={worst:.1f} "
                      f"path5 worst={max(r['path5'] for r in rs):.2f} d0 worst={max(r['d0'] for r in rs):.2f} "
                      f"tilt max={max(r['tilt'] for r in rs):.1f} vh<100 max={max(r['vh'] for r in rs):.1f}", flush=True)
    results.sort(key=lambda r: r[0])
    cost, p, rs = results[0]
    print("best", p)
    for i, r in enumerate(rs, 1):
        print(f"  start {i}: d65={r['d65']:.2f} arms_max={r['arms']:.2f} d0={r['d0']:.2f} path5={r['path5']:.2f} "
              f"tilt={r['tilt']:.1f} vh<100={r['vh']:.1f} caught={r['caught']}")


def landing_starts(log):
    runs = [r for r in dcs_runs(log) if any(s["phase"] == "landing" for s in r["samples"]) and "hdg" in r]
    out = []
    for r in runs[-5:]:
        samples = [s for s in r["samples"] if s["phase"] == "landing"]
        s0, s1 = samples[0], samples[1]
        u0, u1 = up_vector(s0["tilt"], s0["az"]), up_vector(s1["tilt"], s1["az"])
        out.append(dict(pos=[s0["dn"], s0["he"], s0["de"]], vel=[s0["vn"], s0["vy"], s0["ve"]], up=u0,
                        rates=mul(cross(u0, u1), 1.0 / (s1["t"] - s0["t"])), mass=r["lmass"], asl=r["rest_y"],
                        hdg=math.radians(r["hdg"])))
    return out


def full_run(st, lp, guidance, fp):
    b = Booster(st["pos"], st["vel"], st["up"], st["rates"], st["mass"], st["asl"])
    outbound = [math.cos(st["hdg"]), 0.0, math.sin(st["hdg"])]
    out, caught = simulate(b, Program([0.0, 0.0, 0.0], guidance, fp), t_max=80.0,
                           landing=Landing(outbound, st["asl"], lp))
    d65, arms, d0, path5 = score(out)
    fin = next((s for s in out if s["phase"] != "landing"), None)
    return dict(d_fin=math.hypot(fin["dn"], fin["de"]) if fin else float("nan"),
                v_fin=math.hypot(fin["vn"], fin["ve"]) if fin else float("nan"),
                arms=arms, d65=d65, d0=d0, path5=path5,
                tilt=max(s["tilt"] for s in out if s["he"] < 300), caught=caught is not None)


def tune_landing(log):
    states = landing_starts(log)
    fp = dict(kp_low=0.0, kp=0.05, kv=0.4, tilt=math.radians(10), floor=True)
    for short in (20.0, 0.0):
        for margin in (2.0, 3.0, 4.0, 5.0, 6.0):  # landing-burn time-to-go floor, s
            rs = [full_run(st, dict(short=short, tzmin=margin), "rest", fp) for st in states]
            print(f"short={short:4.0f} tzmin={margin:.0f}: final start d max={max(r['d_fin'] for r in rs):5.1f} "
                  f"v max={max(r['v_fin'] for r in rs):4.1f} | arms_max worst={max(r['arms'] for r in rs):5.1f} "
                  f"d0 worst={max(r['d0'] for r in rs):5.2f} path5 worst={max(r['path5'] for r in rs):5.2f} "
                  f"tilt<300 max={max(r['tilt'] for r in rs):4.1f} caught={sum(r['caught'] for r in rs)}/{len(rs)}",
                  flush=True)


def recorder_start(path, t0, catch, hdg_deg):
    """Start state from an EFM flight recorder CSV at the first frame with t >= t0. catch = (x, rest_y, z)
    of the catch point (model origin at rest), hdg_deg = tower heading. Rates from the change of the up
    vector over the next 0.25 s."""
    rows = []
    with open(path, newline="") as fh:
        for r in csv.DictReader(fh):
            try:
                t = float(r["t"])
            except (TypeError, ValueError):
                continue
            if t >= t0:
                rows.append(r)
                if t >= t0 + 0.25:
                    break
    r0, r1 = rows[0], rows[-1]
    u0 = [float(r0["up_x"]), float(r0["up_y"]), float(r0["up_z"])]
    u1 = [float(r1["up_x"]), float(r1["up_y"]), float(r1["up_z"])]
    cx, cy, cz = catch
    return dict(pos=[float(r0["x"]) - cx, float(r0["y"]) - cy, float(r0["z"]) - cz],
                vel=[float(r0["vx"]), float(r0["vy"]), float(r0["vz"])], up=u0,
                rates=mul(cross(u0, u1), 1.0 / (float(r1["t"]) - float(r0["t"]))), mass=float(r0["mass"]),
                asl=cy, hdg=math.radians(hdg_deg))


def trace_recorder(argv):
    """catch_sim.py recorder FILE T0 [short tzmin]: landing burn + final descent from a recorder state,
    printed every second (compare with the recorder of the same flight)."""
    st = recorder_start(argv[0], float(argv[1]), (-358435.6, 82.4, 614900.3), 0.0)
    kv = dict(a.split("=") for a in argv[2:])
    lp = dict(short=float(kv.get("short", 0.0)), tzmin=float(kv.get("tzmin", 4.5)), wn=float(kv.get("bwn", 2.0)))
    fp = {"wn": 2.0}  # as FlightPrograms/gate.lua (no thrust floor in the tilt limit)
    for k in ("align_h", "wn", "rate", "align_k", "align_kv", "tilt"):
        if k in kv:
            fp[k] = float(kv[k])
    quiet = "quiet" in kv
    b = Booster(st["pos"], st["vel"], st["up"], st["rates"], st["mass"], st["asl"])
    outbound = [math.cos(st["hdg"]), 0.0, math.sin(st["hdg"])]
    out, caught = simulate(b, Program([0.0, 0.0, 0.0], kv.get("guid", "rest"), fp), t_max=80.0,
                           landing=Landing(outbound, st["asl"], lp))
    nxt = 0.0 if not quiet else 1e9
    for s in out:
        if s["t"] >= nxt:
            nxt = s["t"] + 1.0
            print(f"t={s['t'] + float(argv[1]):6.1f} {s['phase']:>8} he={s['he']:7.0f} dn={s['dn']:6.1f} "
                  f"de={s['de']:6.1f} vn={s['vn']:6.1f} ve={s['ve']:6.1f} vy={s['vy']:7.1f} tilt={s['tilt']:5.1f}")
    d65, arms, d0, path5 = score(out)
    low = [s for s in out if s["he"] < 100]
    d100 = max(math.hypot(s["dn"], s["de"]) for s in low) if low else float("nan")
    v100 = max(math.hypot(s["vn"], s["ve"]) for s in low) if low else float("nan")
    t_end = (caught if caught is not None else out[-1]["t"])
    print(f"{' '.join(argv[2:])}: below 100 m max off {d100:.1f} m, max sideways {v100:.2f} m/s | arms_max={arms:.1f} "
          f"d65={d65:.1f} d0={d0:.2f} path5={path5:.2f} tilt_end={out[-1]['tilt']:.1f} t={t_end:.1f} s "
          f"fuel_used={(st['mass'] - b.mass) / 1000:.0f} t caught={caught is not None}")


def compare(log):
    """Old (aim 20 m short, landing-burn floor 2 s) vs new (aim at the catch point, floor 6 s) over start
    states varied from the DCS landing-burn starts: offset +-30 m, sideways speed +-5 m/s, 4 tower
    headings."""
    base = landing_starts(log)
    states = []
    for st in base:
        for dx, dz in ((30, 0), (-30, 0), (0, 30), (0, -30)):
            for dvx, dvz in ((5, 0), (-5, 0), (0, 5), (0, -5)):
                for hdg in (0, 90):
                    s = dict(st)
                    s["pos"] = [st["pos"][0] + dx, st["pos"][1], st["pos"][2] + dz]
                    s["vel"] = [st["vel"][0] + dvx, st["vel"][1], st["vel"][2] + dvz]
                    s["hdg"] = math.radians(hdg + (180 if dx < 0 else 0))
                    states.append(s)
    for name, lp in (("old", dict(short=20.0, tzmin=2.0)), ("new", dict(short=0.0, tzmin=6.0))):
        rs = [full_run(st, lp, "rest", {}) for st in states]
        def worst(k): return max(r[k] for r in rs)
        def med(k): return sorted(r[k] for r in rs)[len(rs) // 2]
        print(f"{name}: {len(rs)} runs | final start d med/worst {med('d_fin'):.1f}/{worst('d_fin'):.1f} m, "
              f"v med/worst {med('v_fin'):.1f}/{worst('v_fin'):.1f} m/s | between arms med/worst "
              f"{med('arms'):.1f}/{worst('arms'):.1f} m | last 5 m sideways med/worst {med('path5'):.2f}/"
              f"{worst('path5'):.2f} m | at rest med/worst {med('d0'):.2f}/{worst('d0'):.2f} m | tilt<300 worst "
              f"{worst('tilt'):.1f} | caught {sum(r['caught'] for r in rs)}/{len(rs)}", flush=True)


def validate_landing(log, last):
    runs = [r for r in dcs_runs(log) if any(s["phase"] == "landing" for s in r["samples"]) and "hdg" in r]
    for i, r in enumerate(runs[-last:] if last else runs, 1):
        samples = [s for s in r["samples"] if s["phase"] in ("landing", "final", "catch_close", "caught")]
        s0, s1 = samples[0], samples[1]
        u0, u1 = up_vector(s0["tilt"], s0["az"]), up_vector(s1["tilt"], s1["az"])
        rates = mul(cross(u0, u1), 1.0 / (s1["t"] - s0["t"]))
        h = math.radians(r["hdg"])
        outbound = [math.cos(h), 0.0, math.sin(h)]
        b = Booster([s0["dn"], s0["he"], s0["de"]], [s0["vn"], s0["vy"], s0["ve"]], u0, rates, r["lmass"], r["rest_y"])
        out, caught = simulate(b, Program([0.0, 0.0, 0.0], "rest"), t_max=80.0, landing=Landing(outbound, r["rest_y"]))
        fin_d = next((s for s in samples if s["phase"] != "landing"), None)
        fin_s = next((s for s in out if s["phase"] != "landing"), None)
        print(f"run {i}: hdg={r['hdg']:.0f} start he={s0['he']:.0f} v=({s0['vn']:.1f},{s0['ve']:.1f},{s0['vy']:.1f}) mass={r['lmass']:.0f}")
        print("   he    | DCS dN     dE    vN    vE    tilt | SIM dN     dE    vN    vE    tilt")
        for hh in (2500, 2000, 1500, 1000, 800, 600, 500):
            a = next((s for s in samples if s["he"] <= hh), None)
            c = next((s for s in out if s["he"] <= hh), None)
            if a and c:
                print(f"  {hh:6.0f} | {a['dn']:6.1f} {a['de']:6.1f} {a['vn']:5.1f} {a['ve']:5.1f} {a['tilt']:4.1f} | "
                      f"{c['dn']:6.1f} {c['de']:6.1f} {c['vn']:5.1f} {c['ve']:5.1f} {c['tilt']:4.1f}")
        if fin_d and fin_s:
            print(f"   final start: DCS he={fin_d['he']:.0f} t={fin_d['t'] - s0['t']:.1f}s d=({fin_d['dn']:.1f},{fin_d['de']:.1f}) v=({fin_d['vn']:.1f},{fin_d['ve']:.1f},{fin_d['vy']:.1f}) | "
                  f"SIM he={fin_s['he']:.0f} t={fin_s['t']:.1f}s d=({fin_s['dn']:.1f},{fin_s['de']:.1f}) v=({fin_s['vn']:.1f},{fin_s['ve']:.1f},{fin_s['vy']:.1f})")


if __name__ == "__main__":
    if (sys.argv[1] if len(sys.argv) > 1 else "") == "recorder":
        trace_recorder(sys.argv[2:])
        sys.exit(0)
    if (sys.argv[1] if len(sys.argv) > 1 else "") == "compare":
        compare(Path.home() / "Saved Games/DCS/Logs/dcs.log")
        sys.exit(0)
    if (sys.argv[1] if len(sys.argv) > 1 else "") == "tune_landing":
        tune_landing(Path.home() / "Saved Games/DCS/Logs/dcs.log")
        sys.exit(0)
    if (sys.argv[1] if len(sys.argv) > 1 else "") == "landing":
        validate_landing(Path.home() / "Saved Games/DCS/Logs/dcs.log", int(sys.argv[2]) if len(sys.argv) > 2 else 5)
        sys.exit(0)
    if (sys.argv[1] if len(sys.argv) > 1 else "") == "tune":
        tune(Path(sys.argv[2]) if len(sys.argv) > 2 else Path.home() / "Saved Games/DCS/Logs/dcs.log")
        sys.exit(0)
    cmd = sys.argv[1] if len(sys.argv) > 1 else "sweep"
    guidance = sys.argv[sys.argv.index("--guidance") + 1] if "--guidance" in sys.argv else "arms"
    if cmd == "validate":
        log = Path(sys.argv[2]) if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else \
            Path.home() / "Saved Games/DCS/Logs/dcs.log"
        last = int(sys.argv[sys.argv.index("--last") + 1]) if "--last" in sys.argv else 0
        validate(log, last, guidance)
    else:
        sweep(guidance)

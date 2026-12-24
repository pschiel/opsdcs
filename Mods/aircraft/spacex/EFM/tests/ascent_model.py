"""Offline 2-D point-mass model of the EFM ascent program, for tuning the tilt
table and MECO reserve without flying in DCS. Mirrors EFM/src/aircraft.cpp:
thrust vs ambient pressure, sea-level mass flow, max-Q and g throttle limits,
axial/cross-flow drag, flat earth, constant g. The vehicle follows the tilt
command with a fixed lag (DCS runs showed ~1.3 deg).

Usage: python ascent_model.py            # current EFM table
       python ascent_model.py --tune     # search table scale / reserve
"""
import math
import sys

G0 = 9.80665
THRUST_SL = 73.5e6
ENGINE = THRUST_SL / 33
ISP_SL, ISP_VAC = 327.0, 350.0
P0 = 101325.0
FLOW_ENGINE = ENGINE / (ISP_SL * G0)
DRY = 275e3 + 120e3          # booster empty + ship store empty weight
FUEL0, SHIP_FUEL = 3400e3, 1200e3
MAX_Q, MIN_THROTTLE, MAX_G = 25000.0, 0.5, 2.4
IGNITION = 3.0
LAG = 1.3                     # deg, tilt tracking lag observed in DCS

EFM_TABLE = [(0, 0), (10, 0), (20, 2.3), (40, 11.5), (60, 23.0), (90, 37.9), (120, 51.7), (150, 60.9), (180, 66.7)]
EFM_RESERVE = 600e3


def atmosphere(h):
    """ISA 1976 pressure and density up to 86 km, exponential above."""
    layers = [(0, 288.15, -0.0065), (11000, 216.65, 0.0), (20000, 216.65, 0.001),
              (32000, 228.65, 0.0028), (47000, 270.65, 0.0), (51000, 270.65, -0.0028),
              (71000, 214.65, -0.002), (84852, 186.95, 0.0)]
    r, p, t = 287.053, P0, 288.15
    h = max(0.0, h)
    for i, (hb, tb, lapse) in enumerate(layers):
        top = layers[i + 1][0] if i + 1 < len(layers) else 1e9
        dh = min(h, top) - hb
        if lapse:
            t = tb + lapse * dh
            p = p * (t / tb) ** (-G0 / (lapse * r))
        else:
            t = tb
            p = p * math.exp(-G0 * dh / (r * tb))
        if h <= top:
            break
    return p, p / (r * t)


def tilt_at(table, t):
    if t <= table[0][0]:
        return table[0][1]
    for (t0, a0), (t1, a1) in zip(table, table[1:]):
        if t <= t1:
            return a0 + (a1 - a0) * (t - t0) / (t1 - t0)
    return table[-1][1]


def fly(table, reserve, staging_delay=3.0, dt=0.05, verbose=False):
    t, h, x, vh, vx = 0.0, 0.0, 0.0, 0.0, 0.0
    fuel, throttle = FUEL0, 0.0
    liftoff = None
    events = {}
    max_q = (0.0, 0.0, 0.0, 0.0)
    while t < 400:
        mass = DRY + fuel + SHIP_FUEL
        p, rho = atmosphere(h)
        scale = ISP_VAC / ISP_SL - (ISP_VAC / ISP_SL - 1) * min(1.0, p / P0)
        speed = math.hypot(vh, vx)
        q = 0.5 * rho * speed * speed
        if t < IGNITION:
            throttle = t / IGNITION
            engines = 33
        elif fuel > reserve:
            q_thr = 1 - 2 * (q - MAX_Q) / MAX_Q if q > MAX_Q else 1.0
            g_thr = MAX_G * G0 * mass / (ENGINE * scale * 33)
            target = min(max(min(q_thr, g_thr), MIN_THROTTLE), 1.0)
            throttle += max(-0.2 * dt, min(0.2 * dt, target - throttle))
            engines = 33
        else:
            if "meco" not in events:
                events["meco"] = (t, h, speed, tilt)
            engines, throttle = 3, 0.5
            if t - events["meco"][0] >= staging_delay:
                events["staging"] = (t, h, speed, tilt)
                break
        since = t - liftoff if liftoff is not None else 0.0
        tilt = max(0.0, tilt_at(table, since) - (LAG if since > 10 else 0.0))
        ux, uh = math.sin(math.radians(tilt)), math.cos(math.radians(tilt))
        thrust = ENGINE * scale * throttle * engines
        flow = FLOW_ENGINE * throttle * engines
        # Body-axis drag as in the EFM: 0.5*rho*|v| * area * v_component.
        v_ax = vh * uh + vx * ux
        v_cr = vx * uh - vh * ux
        k = 0.5 * rho * speed
        f_ax = thrust - k * 64.0 * v_ax
        f_cr = -k * 630.0 * v_cr
        fx = f_ax * ux + f_cr * uh
        fh = f_ax * uh - f_cr * ux - mass * G0
        if h <= 0 and fh < 0:
            fh, vh = 0.0, 0.0
        vx += fx / mass * dt
        vh += fh / mass * dt
        x += vx * dt
        h += vh * dt
        fuel = max(0.0, fuel - flow * dt)
        if liftoff is None and vh > 1.0:
            liftoff = t
        if q > max_q[0]:
            max_q = (q, t, h, speed)
        t += dt
    events["max_q"] = max_q
    if verbose:
        q, tq, hq, sq = max_q
        print(f"max-Q  {q / 1000:5.1f} kPa  t={tq:6.1f}s  h={hq / 1000:5.1f} km  v={sq * 3.6:6.0f} km/h")
        for name in ("meco", "staging"):
            if name in events:
                te, he, se, ae = events[name]
                print(f"{name:7s}          t={te:6.1f}s  h={he / 1000:5.1f} km  v={se:6.0f} m/s "
                      f"({se * 3.6:5.0f} km/h)  tilt={ae:4.1f}")
        print(f"downrange at staging {x / 1000:.1f} km")
    return events


if __name__ == "__main__":
    print(f"current EFM table, reserve {EFM_RESERVE / 1e3:.0f} t:")
    fly(EFM_TABLE, EFM_RESERVE, verbose=True)
    if "--tune" in sys.argv:
        targets = {"meco_h": 64e3, "meco_v": 1550.0}
        best = None
        for reserve in range(300, 701, 20):
            for gain in [x / 20 for x in range(20, 41)]:
                table = [(t, a * gain) for t, a in EFM_TABLE]
                ev = fly(table, reserve * 1e3)
                if "meco" not in ev:
                    continue
                _, h, v, _ = ev["meco"]
                err = ((h - targets["meco_h"]) / 5e3) ** 2 + ((v - targets["meco_v"]) / 100) ** 2
                if best is None or err < best[0]:
                    best = (err, reserve, gain)
        _, reserve, gain = best
        print(f"\nbest: reserve {reserve} t, tilt gain {gain:.2f}")
        fly([(t, a * gain) for t, a in EFM_TABLE], reserve * 1e3, verbose=True)
        print("table:", [(t, round(a * gain, 1)) for t, a in EFM_TABLE])

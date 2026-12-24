"""Booster after separation: ballistic fall vs. boostback to the launch site.
Uses the ascent of ascent_model.py up to staging, then a 2-D point-mass booster
(275 t dry + remaining propellant), flat earth, same drag model.
Boostback: instant flip, 13 engines at full throttle, thrust opposite to the
horizontal velocity tilted up by BOOSTBACK_PITCH, until the ballistic impact
point is back at the pad (x = 0). Landing burn is not modelled.
"""
import math
import ascent_model as m

DRY_BOOSTER = 275e3
BOOSTBACK_PITCH = 20.0  # deg above horizontal


def ascent_state(dt=0.05):
    """Re-run the ascent and return (t, x, h, vx, vh, fuel) at staging."""
    ev = m.fly(m.EFM_TABLE, m.EFM_RESERVE)
    t_stage = ev["staging"][0]
    # Re-integrate to recover the full state (fly() returns summary only).
    t, h, x, vh, vx = 0.0, 0.0, 0.0, 0.0, 0.0
    fuel, throttle, liftoff, meco = m.FUEL0, 0.0, None, None
    while t < t_stage:
        mass = m.DRY + fuel + m.SHIP_FUEL
        p, rho = m.atmosphere(h)
        scale = m.ISP_VAC / m.ISP_SL - (m.ISP_VAC / m.ISP_SL - 1) * min(1.0, p / m.P0)
        speed = math.hypot(vh, vx)
        q = 0.5 * rho * speed * speed
        if t < m.IGNITION:
            throttle, engines = t / m.IGNITION, 33
        elif fuel > m.EFM_RESERVE and meco is None:
            q_thr = 1 - 2 * (q - m.MAX_Q) / m.MAX_Q if q > m.MAX_Q else 1.0
            g_thr = m.MAX_G * m.G0 * mass / (m.ENGINE * scale * 33)
            target = min(max(min(q_thr, g_thr), m.MIN_THROTTLE), 1.0)
            throttle += max(-0.2 * dt, min(0.2 * dt, target - throttle))
            engines = 33
        else:
            meco = meco or t
            engines, throttle = 3, 0.5
        since = t - liftoff if liftoff is not None else 0.0
        tilt = max(0.0, m.tilt_at(m.EFM_TABLE, since) - (m.LAG if since > 10 else 0.0))
        ux, uh = math.sin(math.radians(tilt)), math.cos(math.radians(tilt))
        thrust = m.ENGINE * scale * throttle * engines
        v_ax, v_cr = vh * uh + vx * ux, vx * uh - vh * ux
        k = 0.5 * rho * speed
        f_ax, f_cr = thrust - k * 64.0 * v_ax, -k * 630.0 * v_cr
        fx, fh = f_ax * ux + f_cr * uh, f_ax * uh - f_cr * ux - mass * m.G0
        if h <= 0 and fh < 0:
            fh, vh = 0.0, 0.0
        vx += fx / mass * dt
        vh += fh / mass * dt
        x += vx * dt
        h += vh * dt
        fuel = max(0.0, fuel - m.FLOW_ENGINE * throttle * engines * dt)
        if liftoff is None and vh > 1.0:
            liftoff = t
        t += dt
    return t, x, h, vx, vh, fuel


def impact_x(x, h, vx, vh):
    """Vacuum ballistic impact point (quick estimate for the boostback cut-off)."""
    tf = (vh + math.sqrt(vh * vh + 2 * m.G0 * h)) / m.G0
    return x + vx * tf


def fall(t, x, h, vx, vh, fuel, boostback, dt=0.05):
    max_x, apogee, bb_end = x, h, None
    burning = boostback
    while h > 0 and t < 1500:
        mass = DRY_BOOSTER + fuel
        p, rho = m.atmosphere(h)
        scale = m.ISP_VAC / m.ISP_SL - (m.ISP_VAC / m.ISP_SL - 1) * min(1.0, p / m.P0)
        fx = fh = 0.0
        if burning:
            if impact_x(x, h, vx, vh) <= 0.0 or fuel <= 0.0:
                burning = False
                bb_end = (t, x, h, fuel)
            else:
                a = math.radians(BOOSTBACK_PITCH)
                thrust = m.ENGINE * scale * 13
                fx, fh = -thrust * math.cos(a), thrust * math.sin(a)
                fuel = max(0.0, fuel - m.FLOW_ENGINE * 13 * dt)
        speed = math.hypot(vx, vh)
        k = 0.5 * rho * speed * 200.0  # tumbling/broadside-ish average drag area
        fx -= k * vx
        fh -= k * vh + mass * m.G0
        vx += fx / mass * dt
        vh += fh / mass * dt
        x += vx * dt
        h += vh * dt
        max_x, apogee = max(max_x, x), max(apogee, h)
        t += dt
    return t, x, max_x, apogee, bb_end, fuel


if __name__ == "__main__":
    t, x, h, vx, vh, fuel = ascent_state()
    print(f"staging   t={t:6.1f}s  downrange={x / 1e3:5.1f} km  h={h / 1e3:5.1f} km  "
          f"vx={vx:6.0f} vh={vh:6.0f} m/s  fuel={fuel / 1e3:4.0f} t")
    tb, xb, mxb, apb, _, _ = fall(t, x, h, vx, vh, fuel, False)
    print(f"ballistic impact t={tb:6.1f}s  downrange={xb / 1e3:6.1f} km  apogee={apb / 1e3:5.1f} km")
    tr, xr, mxr, apr, bb, fr = fall(t, x, h, vx, vh, fuel, True)
    if bb:
        print(f"boostback end t={bb[0]:6.1f}s  downrange={bb[1] / 1e3:5.1f} km  h={bb[2] / 1e3:5.1f} km  "
              f"fuel left={bb[3] / 1e3:4.0f} t")
    print(f"boostback impact t={tr:6.1f}s  downrange={xr / 1e3:6.1f} km  furthest={mxr / 1e3:5.1f} km  "
          f"apogee={apr / 1e3:5.1f} km  fuel left={fr / 1e3:4.0f} t")

"""2-D descent/landing simulation WITH attitude dynamics, mirroring the EFM.

State: horizontal x (pad at 0), height h, velocities, thrust-axis tilt theta
(from vertical, positive = thrust axis leaning toward +x) and its rate.
Attitude: same rate-limited PD as steer_to(), torque from engine gimbal
(+-15 deg, actuator 60 deg/s) plus a weak RCS. Aero: axial drag along the body
axis (grid fins out) and cross-flow drag across it, as in ed_fm_simulate().

Reference (Flight 5 stream): landing burn from ~1-1.5 km at ~360 m/s; 13 engines
~6.5 s down to ~65 m/s; 3 engines ~17 s at ~4.4 m/s^2, upright after ~4 s.

Run: python landing_sim.py          (one case, summary)
     python landing_sim.py --trace  (1 s trace)
     python landing_sim.py --sweep  (robustness over start offsets)
"""
import math
import sys

G0 = 9.80665
ENGINE = 73.5e6 / 33
FLOW = ENGINE / (327.0 * G0)
DRY = 275e3
GIMBAL = math.radians(15.0)
GIMBAL_RATE = math.radians(60.0)
MOUNT_Y, CG_Y = 3.3, 25.0          # gimbal pivot and (approx.) CG height, m
AXIAL_FINS, CROSS = 120.0, 630.0
# Normal force N = q (A_LIN sin a cos a + CDC CROSS sin^2 a): slender-body
# term (2x base area 64 m^2, plus grid-fin lift ~70 m^2) and cross-flow
# theory (cylinder C_dc 1.2 on the 70x9 m planform).
A_LIN, CDC = 200.0, 1.2
RCS_MAX = 2.0e6                     # Nm, realistic cold-gas extra
WN, ZETA = 1.0, 0.9                 # attitude loop (steer_to)

# Guidance parameters (the ones being tuned)
P = dict(
    switch_speed=60.0,      # 13 -> 3 engines below this speed
    burn_end_agl=500.0,     # landing burn sized to end here
    final_decel=4.4,        # 3-engine descent profile, m/s^2 (footage)
    h_vel_gain=0.25,        # 1/s, horizontal velocity loop (slower than attitude)
    h_pos_gain=0.02,        # 1/s^2 equivalent via target velocity = gain*dx (see guide)
    tilt_13=30.0,           # deg, max tilt during the 13-engine burn
    tilt_3=10.0,            # deg, max tilt in the 3-engine phase (tapers near ground)
    final_lat=1.0,          # m/s^2, lateral braking the 3-engine phase can provide
    final_gain=0.6,         # 1/s, velocity loop of the 3-engine phase
    plume_aero=1.0,         # aero force factor while engines burn (plume shielding)
    a_brake=20.0,           # m/s^2, horizontal braking planned for the 13-engine burn
    creep=5.0,              # m/s, approach speed when not moving toward the pad
    brake_gain=1.0,         # 1/s, velocity loop of the 13-engine burn
    max_rate=0.3,           # rad/s attitude rate limit (15 deg gimbal allows it)
    fin_gain=0.15,          # 1/s, descent horizontal velocity loop (grid fins)
    fin_alpha=math.radians(10.0),  # max angle of attack for fin steering
    burn_h=2500.0,          # m, typical landing-burn start height (planning only)
    t13=8.0,                # s, typical 13-engine burn duration (planning only)
    final_lead=4.0,         # s, aim the burn end this far behind the pad (vx lead)
    trim_gain=3.0,          # ZEM gain of the landing-burn trim
    burn_trim=8.0,          # deg, max trim off retrograde in the 13-engine burn
    tilt_fade=8.0,          # deg/s, tilt cap = tilt_fade * burn time left
    upright_hold=0.0,       # s, 3-engine phase without side command (0 = off)
    creep_lin=0.3,          # 1/s, creep speed <= creep_lin * distance near the pad
    short=20.0,             # m, burn ends this far short of the pad (approach side)
    creep_max=4.0,          # m/s, max creep speed toward the pad
    creep_acc=0.3,          # m/s^2, creep braking profile
    creep_gain=0.8,         # 1/s, creep velocity loop
    hover_h=3.0,            # m, descent profile ends this high (slow settle below)
    fin_tgo_min=8.0,        # s, floor of the fin-steering time to go
    fin_acc=5.0,            # m/s^2, cap of the fin-steering demand
    plan_throttle=0.85,     # 13-engine burn planned at this throttle (headroom)
    err_thrust=1.0,         # truth/model factors (robustness tests only)
    err_aero=1.0,
    wind_acc=0.0,           # m/s^2 constant lateral disturbance
)
for arg in sys.argv[1:]:
    if "=" in arg:
        key, value = arg.split("=")
        P[key] = float(value) if key != "fin_alpha" else math.radians(float(value))


def rho(h):
    """ISA density (same model as the EFM predictors)."""
    h = max(0.0, h)
    if h < 11000.0:
        t = 288.15 - 0.0065 * h
        p = 101325.0 * (t / 288.15) ** 5.25588
    elif h < 20000.0:
        t = 216.65
        p = 22632.1 * math.exp(-(h - 11000.0) / 6341.62)
    elif h < 32000.0:
        t = 216.65 + 0.001 * (h - 20000.0)
        p = 5474.89 * (t / 216.65) ** -34.1632
    elif h < 47000.0:
        t = 228.65 + 0.0028 * (h - 32000.0)
        p = 868.019 * (t / 228.65) ** -12.2011
    else:
        t = 270.65
        p = 110.906 * math.exp(-(h - 47000.0) / 7922.26)
    return p / (287.053 * t)


def creep_lateral(x, vx, h, aero_x, a_max):
    """3-engine phase: approach the pad monotonically. Target speed toward
    the pad sqrt(2 a d), capped, zero at the pad, so it never points past it;
    the last metres only kill the drift."""
    if h < P["hover_h"] + 2.0:
        a = -1.0 * vx
    else:
        speed = min(P["creep_max"], math.sqrt(2.0 * P["creep_acc"] * abs(x)), P["creep_lin"] * abs(x))
        a = P["creep_gain"] * (-math.copysign(speed, x) - vx)
    return max(-a_max, min(a_max, a - aero_x))


def final_lateral(x, vx, h, vh, aero_x, a_max):
    """3-engine phase: reach x = 0 and vx = 0 at touchdown (ZEM/ZEV); the
    time to go follows from the constant-deceleration descent."""
    he = max(0.0, h - P["hover_h"])        # profile part, then settle at ~1 m/s
    t_go = max(2.0, 2.0 * he / max(1.0, -vh) + min(h, P["hover_h"]) / 1.0)
    a = -6.0 * x / t_go ** 2 - 4.0 * vx / t_go - aero_x
    return max(-a_max, min(a_max, a))


def aero_force(vx, vh, ux, uh, h, factor=1.0):
    """Aero force (fx, fh) on the booster with axis (ux, uh) pointing to the
    engines' thrust direction (engines first into the flow)."""
    v_ax = vx * ux + vh * uh
    v_cr = vx * uh - vh * ux
    r = 0.5 * rho(h) * factor
    f_ax = -r * AXIAL_FINS * abs(v_ax) * v_ax
    f_cr = -r * (A_LIN * abs(v_ax) + CDC * CROSS * abs(v_cr)) * v_cr
    return f_ax * ux + f_cr * uh, f_ax * uh - f_cr * ux


def fin_alpha_for(a_n, vx, vh, h, m, alpha_max):
    """Angle of attack whose aero accel perpendicular to the velocity is a_n
    (bisection; the response is odd and monotonic in alpha)."""
    s = math.hypot(vx, vh)
    bx, bh = -vx / s, -vh / s
    nx, nh = -vh / s, vx / s

    def lateral(alpha):
        ux = bx * math.cos(alpha) + nx * math.sin(alpha)
        uh = bh * math.cos(alpha) + nh * math.sin(alpha)
        fx, fh = aero_force(vx, vh, ux, uh, h)
        return (fx * nx + fh * nh) / m

    sign = 1.0 if lateral(alpha_max) > 0 else -1.0   # response increasing in sign*alpha
    lo, hi = -alpha_max, alpha_max                   # bisection on sign*alpha
    for _ in range(30):
        mid = 0.5 * (lo + hi)
        if lateral(sign * mid) < a_n:
            lo = mid
        else:
            hi = mid
    return sign * 0.5 * (lo + hi)


def stop_at_pad(x, vx, aero_x, a_max, creep):
    """Lateral THRUST acceleration so the total (thrust + aero) brakes the
    booster to rest exactly over the pad: a = v^2 / (2 d) against the motion.
    Moving away / nearly still: approach at a creep speed instead."""
    if x * vx < 0.0 and abs(x) > 1.0:
        a_total = -vx * abs(vx) / (2.0 * abs(x))         # opposite to vx
    else:
        v_creep = -math.copysign(min(creep, 0.5 * abs(x)), x)
        a_total = 0.5 * (v_creep - vx)
    return max(-a_max, min(a_max, a_total - aero_x))


def predict_to_height(x, h, vx, vh, m, h_stop, step=0.5):
    """Unpowered fall with drag (engines first, fins out) down to h_stop.
    Returns (x, vx, t) there."""
    t = 0.0
    while h > h_stop and t < 600:
        s = math.hypot(vx, vh)
        k = 0.5 * rho(h) * s * AXIAL_FINS / m
        vx += -k * vx * step
        vh += (-k * vh - G0) * step
        x += vx * step
        h += vh * step
        t += step
    return x, vx, t


def burn_time_left(h, vx, vh, m, step=0.05):
    """Time until the 13-engine burn ends (vertical speed reaches switch_speed),
    integrated with full thrust, gravity, drag and propellant flow."""
    t = 0.0
    while -vh > P["switch_speed"] and t < 60:
        s = math.hypot(vx, vh)
        k = 0.5 * rho(h) * s * AXIAL_FINS * P["plume_aero"] / m
        a_thr = ENGINE * 13 / m
        vh += (a_thr * (-vh / s) - k * vh - G0) * step
        vx += (a_thr * (-vx / s) - k * vx) * step
        h += vh * step
        m = max(DRY, m - FLOW * 13 * step)
        t += step
    return t


def predict_retro(x, h, vx, vh, m, throttle=None, step=0.1):
    """13-engine retrograde burn (thrust against the velocity, AoA 0) until
    the vertical speed reaches switch_speed. Returns (x, h, vx, vh, t)."""
    throttle = P["plan_throttle"] if throttle is None else throttle
    t = 0.0
    while -vh > P["switch_speed"] and h > 0 and t < 60:
        s = math.hypot(vx, vh)
        a = (ENGINE * 13 * throttle + 0.5 * rho(h) * s * s * AXIAL_FINS * P["plume_aero"]) / m
        vx -= a * vx / s * step
        vh -= (a * vh / s + G0) * step
        x += vx * step
        h += vh * step
        m = max(DRY, m - FLOW * 13 * throttle * step)
        t += step
    return x, h, vx, vh, t


def burn_throttle(x, h, vx, vh, m):
    """Throttle (0.4..1) whose retro burn ends at burn_end_agl (bisection;
    the end height rises with the throttle)."""
    lo, hi = 0.4, 1.0
    if predict_retro(x, h, vx, vh, m, hi)[1] < P["burn_end_agl"]:
        return hi
    if predict_retro(x, h, vx, vh, m, lo)[1] > P["burn_end_agl"]:
        return lo
    for _ in range(8):
        mid = 0.5 * (lo + hi)
        if predict_retro(x, h, vx, vh, m, mid)[1] < P["burn_end_agl"]:
            lo = mid
        else:
            hi = mid
    return 0.5 * (lo + hi)


def predict_landing(x, h, vx, vh, m, step=0.5):
    """Unpowered fall until a retro burn would end at burn_end_agl, then that
    burn. Returns the burn-end state (x, h, vx, vh), the time until the burn
    starts and the burn duration."""
    t1 = 0.0
    while h > 0:
        if vh < 0 and h < 8000:
            end = predict_retro(x, h, vx, vh, m)
            if end[1] < P["burn_end_agl"]:
                return end[:4] + (t1, end[4])
        s = math.hypot(vx, vh)
        k = 0.5 * rho(h) * s * AXIAL_FINS / m
        vx += -k * vx * step
        vh += (-k * vh - G0) * step
        x += vx * step
        h += vh * step
        t1 += step
    return x, h, vx, vh, t1, 0.0


def predict_end_agl(h, vx, vh, m):
    """Height where a 13-engine retro burn from now reaches switch_speed."""
    s = math.hypot(vx, vh)
    sin_g = -vh / s if s > 0 else 1.0
    v = s
    for _ in range(1200):
        if v <= P["switch_speed"] or h < -1000:
            break
        drag = 0.5 * rho(h) * v * v * AXIAL_FINS * P["plume_aero"]
        v += (G0 * sin_g - (ENGINE * 13 + drag) / m) * 0.1
        h -= v * sin_g * 0.1
        m = max(DRY, m - FLOW * 13 * 0.1)
    return h


def horizontal_command(x, vx, t_left, a_max):
    """Horizontal acceleration: velocity loop on the target velocity that
    stops the booster over the pad with constant deceleration in t_left
    (v = 2 d / t). The loop gain stays below the attitude bandwidth so the
    booster can follow without overshoot."""
    # Never ask for more speed toward the pad than can still be braked: the
    # rest of this phase (a_max for t_left) plus the final phase afterwards
    # (a_final). At the end of the 13-engine burn this leaves exactly the
    # speed the 3-engine phase can stop over the remaining distance.
    a_final = P["final_lat"]
    speed = min(2.0 * abs(x) / max(t_left, 1.0),
                math.sqrt(2.0 * a_final * abs(x)) + 0.5 * a_max * t_left)
    v_target = -math.copysign(speed, x)
    a = P["h_vel_gain"] * (v_target - vx) * (1.0 + 2.0 / max(t_left, 1.0))
    return max(-a_max, min(a_max, a))


def simulate(x=20292.0, h=46494.0, vx=-570.0, vh=-1086.0, fuel=224.3e3, dt=0.01,
             trace=False, quiet=False):
    theta = math.atan2(-vx, -vh)          # thrust axis against the velocity
    omega, gimbal = 0.0, 0.0
    phase, t = "coast", 0.0
    t13 = t3 = None
    max_tilt_final = 0.0
    next_print = 0.0
    aero_x = 0.0
    next_guid, a_lat_hold, trim, burn_thr = 0.0, 0.0, 0.0, P["plan_throttle"]
    side = math.copysign(1.0, x)                # approach side of the pad
    x_aim = side * P["short"]
    t_left, overshoot = 10.0, 0.0
    while t < 600:
        m = DRY + fuel
        inertia = max(1.1e8, m * 70.0 ** 2 / 12.0)
        s = math.hypot(vx, vh)
        # Desired thrust direction (unit vector, x, h) and engine set.
        engines, throttle = 0, 0.0
        if phase == "coast":
            # Grid-fin steering: angle of attack alpha against the flow gives
            # a cross force k*s*alpha*(CROSS - AXIAL) OPPOSITE to the axis
            # rotation; aim the horizontal velocity at the pad.
            k = 0.5 * rho(h) * s
            a_lat = 0.0
            if vh < 0 and t >= next_guid:
                # Impact-point steering on the predicted END of the retro
                # landing burn, led by the 3-engine phase's drift.
                next_guid = t + 0.1
                xe, he, vxe, vhe, t1, tb = predict_landing(x, h, vx, vh, m)
                miss = xe - x_aim + P["final_lead"] * vxe
                # Burn-end shift per unit lateral accel held until burn start.
                t1 = max(P["fin_tgo_min"], t1)
                sens = 0.5 * t1 * t1 + 0.5 * t1 * tb
                a_lat_hold = max(-P["fin_acc"], min(P["fin_acc"], -P["fin_gain"] * miss / sens))
            a_lat = a_lat_hold if vh < 0 else 0.0
            # Lateral unit n (perpendicular to velocity, in plane) and alpha.
            nx, nh = -vh / s, vx / s              # velocity rotated +90 deg
            a_n = a_lat * nx                      # desired accel along n (x part only)
            alpha = fin_alpha_for(a_n, vx, vh, h, m, P["fin_alpha"])
            per_rad = 0.0
            bx, bh = -vx / s, -vh / s            # engines into the flow
            dx = bx * math.cos(alpha) + nx * math.sin(alpha)
            dh = bh * math.cos(alpha) + nh * math.sin(alpha)
            if trace and t >= next_print and h < 45000:
                next_print = t + 5.0
                print(f"  coast   t={t:6.1f} h={h:7.0f} x={x:8.1f} vx={vx:7.2f} vh={vh:8.2f} "
                      f"a_lat={a_lat:6.2f} per_rad={per_rad:7.2f} alpha={math.degrees(alpha):5.1f}")
            if vh < 0 and h < 8000 and predict_retro(x, h, vx, vh, m)[1] < P["burn_end_agl"]:
                phase, t13 = "landing", t
        if phase == "landing":
            engines = 13
            # ZEM/ZEV onto the aim point short of the pad with zero horizontal
            # speed when the burn ends (tilted against the motion, as in the
            # footage); throttle closes the loop on the burn-end height.
            if t >= next_guid:
                next_guid = t + 0.1
                burn_thr = burn_throttle(x, h, vx, vh, m)
                t_left = max(1.0, predict_retro(x, h, vx, vh, m, burn_thr)[4])
            throttle = burn_thr
            acc = ENGINE * 13 * burn_thr / m
            # Tilt only as much as can still be rotated out before the burn
            # ends (upright at the 13 -> 3 switch).
            t_rem = max(0.0, t_left - (t - next_guid + 0.1))
            tilt_cap = min(P["tilt_13"], P["tilt_fade"] * t_rem)
            a_max = acc * math.sin(math.radians(tilt_cap))
            tz = max(2.0, t_rem)
            ax = -6.0 * (x - x_aim) / tz ** 2 - 4.0 * vx / tz - aero_x
            ax = max(-a_max, min(a_max, ax))
            dx, dh = ax / acc, math.sqrt(max(0.0, acc * acc - ax * ax)) / acc
            if -vh < P["switch_speed"] or h < 150:
                phase, t3 = "final", t
        if phase == "final":
            engines = 3
            he = max(0.0, h - P["hover_h"])           # profile aims hover_h above the pad
            vd = -max(1.0, min(math.sqrt(2 * P["final_decel"] * he), 1.0 + 0.5 * he))
            av = max(0.3 * G0, G0 + 2.5 * (vd - vh))
            # Tilt allowance: tilt_3 high up, tapering to 2 deg near the ground.
            tilt = P["tilt_3"] if h > 60 else max(2.0, P["tilt_3"] * h / 60)
            a_lim = av * math.tan(math.radians(tilt))
            ax = 0.0 if t - t3 < P["upright_hold"] else creep_lateral(x, vx, h, aero_x, a_lim)
            total = math.hypot(ax, av)
            throttle = min(max(m * total / (ENGINE * 3), 0.4), 1.0)
            dx, dh = ax / total, av / total
            max_tilt_final = max(max_tilt_final, abs(math.degrees(theta))) if t - t3 > 4 else max_tilt_final
        # Attitude control (steer_to): rate-limited PD toward desired angle.
        theta_d = math.atan2(dx, dh)
        err = math.atan2(math.sin(theta_d - theta), math.cos(theta_d - theta))
        rate_cmd = max(-P["max_rate"], min(P["max_rate"], WN / (2 * ZETA) * err))
        alpha = 2 * ZETA * WN * (rate_cmd - omega)
        torque_need = inertia * alpha
        thrust_g = ENGINE * throttle * (13 if engines == 13 else engines)
        lever = CG_Y - MOUNT_Y
        g_cmd = 0.0
        if thrust_g > 1.0:
            g_cmd = max(-GIMBAL, min(GIMBAL, math.asin(max(-1, min(1, torque_need / (lever * thrust_g))))))
        gimbal += max(-GIMBAL_RATE * dt, min(GIMBAL_RATE * dt, g_cmd - gimbal))
        torque = lever * thrust_g * math.sin(gimbal)
        torque += max(-RCS_MAX, min(RCS_MAX, torque_need - torque))
        omega += torque / inertia * dt
        theta += omega * dt
        # Forces: thrust along the axis, drag split axial / cross-flow.
        thrust = ENGINE * engines * throttle
        ux, uh = math.sin(theta), math.cos(theta)
        # Retropropulsion: the plume ahead of the vehicle shields it from the
        # oncoming flow while engines burn (aero factor plume_aero).
        aero = (P["plume_aero"] if engines > 0 else 1.0) * P["err_aero"]
        thrust *= P["err_thrust"]
        ax_aero, ah_aero = aero_force(vx, vh, ux, uh, h, aero)
        ax_aero += P["wind_acc"] * m                      # unmodelled side push
        fx = thrust * ux + ax_aero
        fh = thrust * uh + ah_aero - m * G0
        aero_x = ax_aero / m                              # known aero lateral accel
        vx += fx / m * dt
        vh += fh / m * dt
        x += vx * dt
        h += vh * dt
        fuel = max(0.0, fuel - FLOW * engines * throttle * dt)
        t += dt
        if trace and t >= next_print and phase != "coast":
            next_print = t + 0.5
            vel_dir = math.degrees(math.atan2(-vx, -vh))
            print(f"  {phase:7s} t={t:5.1f} h={h:5.0f} x={x:6.0f} vx={vx:6.1f} vh={vh:6.1f} "
                  f"tilt cmd/act={math.degrees(theta_d):5.1f}/{math.degrees(theta):5.1f} "
                  f"flow={vel_dir:5.1f} aoa={math.degrees(theta) - vel_dir:5.1f} | "
                  f"lat accel: want={dx * (ENGINE * engines * max(throttle, 1e-9) / m) if engines else 0:6.1f} "
                  f"thrust={thrust * ux / m:6.1f} aero={aero_x:6.1f} total={fx / m:6.1f}")
        if phase != "coast":
            overshoot = max(overshoot, -side * x)
        if h <= 0:
            break
    res = dict(t13=(t3 - t13) if t3 and t13 else None, t3=(t - t3) if t3 else None,
               switch_h=None, x=x, vx=vx, vh=vh, tilt=math.degrees(theta), fuel=fuel,
               max_tilt_final=max_tilt_final)
    if not quiet:
        print(f"13 eng {res['t13'] or 0:5.1f}s | 3 eng {res['t3'] or 0:5.1f}s | touchdown x={x:7.1f} m "
              f"vx={vx:6.2f} vh={vh:6.2f} tilt={res['tilt']:5.1f} deg | final max tilt after 4 s "
              f"{max_tilt_final:4.1f} | past pad {overshoot:5.1f} m | fuel {fuel / 1e3:4.0f} t")
    return res


if __name__ == "__main__":
    if "--sweep" in sys.argv:
        for dx0 in (-3000, -1500, 0, 1500, 3000):
            print(f"offset {dx0:+6d} m: ", end="")
            simulate(x=20292.0 + dx0)
    else:
        simulate(trace="--trace" in sys.argv)

"""Offline 2-D model of the descent and landing phases (coast -> landing burn
-> final), mirroring EFM/src/aircraft.cpp, to tune burn durations without DCS.
Start state: a logged coast sample (agl, horizontal and vertical speed, mass).
Targets from footage: 13 engines ~7-8 s, then 3 engines ~20 s.

Usage: python landing_model.py [drag_area] [switch_agl] [final_decel]
"""
import math
import sys

G0 = 9.80665
ENGINE = 73.5e6 / 33
FLOW = ENGINE / (327.0 * G0)
DRY = 275e3

DRAG_AREA = float(sys.argv[1]) if len(sys.argv) > 1 else 64.0     # engines-first descent
SWITCH_AGL = float(sys.argv[2]) if len(sys.argv) > 2 else 500.0   # 13 -> 3 target height
FINAL_DECEL = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0    # final profile, m/s^2
FINAL_SPEED = 60.0
TRACE = "--trace" in sys.argv
A13 = float(next((a.split('=')[1] for a in sys.argv if a.startswith('a13=')), 15.0))
A3 = float(next((a.split('=')[1] for a in sys.argv if a.startswith('a3=')), 1.0))
KP = float(next((a.split('=')[1] for a in sys.argv if a.startswith('kp=')), 0.25))
KD = float(next((a.split('=')[1] for a in sys.argv if a.startswith('kd=')), 0.8))
LANDING_TGO_EXTRA = float(next((a.split('=')[1] for a in sys.argv if a.startswith('extra=')), 3.0))  # EFM: 3
FINAL_LEAD = float(next((a.split('=')[1] for a in sys.argv if a.startswith('lead=')), 4.0))  # arrive this long before contact


def rho(h):
    return 1.225 * math.exp(-max(0.0, h) / 8500.0)


def burn_time(h, vx, vh, m):
    """Remaining 13-engine burn time until FINAL_SPEED (same integration as predict_end)."""
    s = math.hypot(vx, vh)
    sin_g = -vh / s if s > 0 else 1.0
    v, t = s, 0.0
    while v > FINAL_SPEED and h > -1000 and t < 120:
        drag = 0.5 * rho(h) * v * v * DRAG_AREA
        v += (G0 * sin_g - (ENGINE * 13 + drag) / m) * 0.1
        h -= v * sin_g * 0.1
        m = max(DRY, m - FLOW * 13 * 0.1)
        t += 0.1
    return t


def predict_end(h, vx, vh, m):
    """Height where a 13-engine retro burn from now reaches FINAL_SPEED; path
    along the current velocity direction (not straight down)."""
    s = math.hypot(vx, vh)
    sin_g = -vh / s if s > 0 else 1.0
    v = s
    for _ in range(1200):
        if v <= FINAL_SPEED or h < -1000:
            break
        drag = 0.5 * rho(h) * v * v * DRAG_AREA
        v += (G0 * sin_g - (ENGINE * 13 + drag) / m) * 0.1
        h -= v * sin_g * 0.1
        m = max(DRY, m - FLOW * 13 * 0.1)
    return h


def run(agl=77841.0, vx=576.0, vh=-749.0, fuel=224.3e3, dt=0.02, verbose=True):
    phase, t, t13, t3 = "coast", 0.0, None, None
    while t < 900:
        m = DRY + fuel
        s = math.hypot(vx, vh)
        drag = 0.5 * rho(agl) * s * DRAG_AREA
        ax, ay = -drag * vx / m, -drag * vh / m - G0
        if phase == "coast" and vh < 0 and agl < 30000 and predict_end(agl, vx, vh, m) < SWITCH_AGL:
            phase, t13 = "landing", t
        if phase == "landing":
            thrust = ENGINE * 13
            ax -= thrust * vx / s / m
            ay -= thrust * vh / s / m
            fuel -= FLOW * 13 * dt
            if s < FINAL_SPEED:
                phase, t3 = "final", t
                h13 = agl
        if phase == "final":
            # Constant-decel profile, softened near the ground to 1 m/s + 0.4/s.
            vd = -max(1.0, min(math.sqrt(2 * FINAL_DECEL * max(0.0, agl)), 1.0 + 0.4 * agl))
            av = max(0.3 * G0, G0 + 2.5 * (vd - vh))
            hx = -0.5 * vx
            acc = math.hypot(av, hx)
            thr = min(max(m * acc / (ENGINE * 3), 0.4), 1.0)
            a_t = ENGINE * 3 * thr / m
            ax += a_t * hx / acc
            ay += a_t * av / acc
            fuel -= FLOW * 3 * thr * dt
            if agl <= 0:
                break
        vx += ax * dt
        vh += ay * dt
        agl += vh * dt
        t += dt
        if agl <= 0 and phase != "final":
            break
    if verbose:
        if t13 is None:
            print("no landing burn")
            return None
        d13 = (t3 - t13) if t3 else float("nan")
        d3 = (t - t3) if t3 else float("nan")
        print(f"area={DRAG_AREA:5.0f} switch={SWITCH_AGL:4.0f} decel={FINAL_DECEL:3.1f} | "
              f"13 eng {d13:5.1f}s -> 3 eng at {h13 if t3 else -1:6.0f} m | 3 eng {d3:5.1f}s | "
              f"touchdown vy={vh:5.2f} fuel={fuel / 1e3:5.0f} t")
    return t13, t3, t, fuel


def profile_speed(h):
    return max(1.0, min(math.sqrt(2 * FINAL_DECEL * max(0.0, h)), 1.0 + 0.4 * max(0.0, h)))


def profile_time(h, n=100):
    """Time to descend from h to the ground along the final-phase profile."""
    if h <= 0:
        return 0.0
    dh = h / n
    return sum(dh / profile_speed((k + 0.5) * dh) for k in range(n))


def brake_guidance(x, v, a_brake, gain, a_max):
    """Horizontal braking profile: target speed toward the pad sqrt(2 a d)."""
    d = abs(x)
    v_target = -math.copysign(math.sqrt(2.0 * a_brake * d), x) if d > 0 else 0.0
    return max(-a_max, min(a_max, gain * (v_target - v)))


def pad_guidance(x, v, t_go, a_max):
    """Mirror of the EFM: reach the pad (x = 0) with zero horizontal speed."""
    t_go = max(2.0, t_go)
    a = 6.0 * (-x - v * t_go) / (t_go * t_go) - 2.0 * v / t_go
    return max(-a_max, min(a_max, a))


def run_guided(x, agl, vx, vh, fuel, dt=0.02):
    """From the landing-burn start with horizontal pad guidance (1-D lateral)."""
    phase, t, t3 = "landing", 0.0, None
    while t < 200:
        m = DRY + fuel
        s = math.hypot(vx, vh)
        drag = 0.5 * rho(agl) * s * DRAG_AREA
        ax, ay = -drag * vx / m, -drag * vh / m - G0
        if phase == "landing":
            acc = ENGINE * 13 / m
            drag_x = -drag * vx / m  # drag already supplies this horizontal acceleration
            hx = brake_guidance(x, vx, A13, 1.0, 1e9) - drag_x
            hx = max(-0.5 * acc, min(0.5 * acc, hx))
            if TRACE and int(round(t / dt)) % 25 == 0:
                print(f"  13: t={t:5.1f} agl={agl:6.0f} x={x:7.1f} vx={vx:7.2f} vy={vh:7.2f} "
                      f"tb={burn_time(agl, vx, vh, m):4.1f} hx={hx:6.2f} drag_x={drag_x:6.2f}")
            av = math.sqrt(max(0.0, acc * acc - hx * hx))
            ax += hx
            ay += av if vh < 0 else -av
            fuel -= FLOW * 13 * dt
            if s < FINAL_SPEED or agl < 150:
                phase, t3 = "final", t
        else:
            h = max(0.0, agl)
            vd = -max(1.0, min(math.sqrt(2 * FINAL_DECEL * h), 1.0 + 0.4 * h))
            av = max(0.3 * G0, G0 + 2.5 * (vd - vh))
            hx = max(-0.4, min(0.4, -0.4 * vx))  # below 8 m: gentle drift brake only
            if agl > 8:
                drag_x = -drag * vx / m
                lim = 1.5 if agl > 30 else 0.5
                hx = max(-lim, min(lim, brake_guidance(x, vx, A3, 1.0, 1e9) - drag_x))
            acc = math.hypot(av, hx)
            thr = min(max(m * acc / (ENGINE * 3), 0.4), 1.0)
            a_t = ENGINE * 3 * thr / m
            ax += a_t * hx / acc
            ay += a_t * av / acc
            fuel -= FLOW * 3 * thr * dt
            if TRACE and int(round(t / dt)) % 50 == 0:
                print(f"  t={t:5.1f} agl={agl:6.1f} x={x:7.1f} vx={vx:6.2f} vy={vh:6.2f} "
                      f"hx={hx:5.2f} lateral={a_t * hx / acc:5.2f} thr={thr:4.2f}")
            if agl <= 0:
                break
        vx += ax * dt
        vh += ay * dt
        x += vx * dt
        agl += vh * dt
        t += dt
    print(f"13 eng {t3:5.1f}s | 3 eng {t - t3:5.1f}s | touchdown x={x:6.1f} m vx={vx:5.2f} vy={vh:5.2f} "
          f"fuel={fuel / 1e3:4.0f} t")


if __name__ == "__main__":
    run()
    if "--guided" in sys.argv:
        for x0 in ((539.0,) if TRACE else (539.0, -539.0, 2000.0)):
            run_guided(x0, 3228.0, -246.0 if x0 > 0 else 246.0, -624.0, 225e3)

"""Smooth a recorded camera flight (cam-record.lua CSV) and re-time it to an even pace.

The camera is converted into the reference object's body frame (forward, up, right), like the
RCtrl+F2 object camera. Progress s = path length + K * turned angle, so turning on the spot takes time.
Steps: trim -> drop standstill -> resample by s -> Gaussian smoothing (position, direction) -> keep-out
(never closer to the aircraft's long axis than recorded) -> resample by s again -> time = s / speed with
cosine ease in/out -> Lua key table (60 Hz) for the scene step "path". Roll is dropped: camera up = body up.

    uv run --no-project --with numpy --with matplotlib python smooth_path.py rec.csv path.lua --start 12
Writes path.lua and path.lua.png (raw vs smoothed).
"""
import argparse
import csv

import numpy as np

ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("csv")
ap.add_argument("out")
ap.add_argument("--start", type=float, default=0.0, help="model time to start from")
ap.add_argument("--end", type=float, default=1e9, help="model time to end at")
ap.add_argument("--k", type=float, default=1.0, help="metres per radian of turning")
ap.add_argument("--sigma", type=float, default=1.5, help="position smoothing (s units)")
ap.add_argument("--sigma-dir", type=float, default=3.0, help="direction smoothing (s units)")
ap.add_argument("--speed", type=float, default=1.5, help="s units per second")
ap.add_argument("--ease", type=float, default=2.0, help="seconds of ease in and out")
ap.add_argument("--body-length", type=float, default=15.0, help="m, aircraft length for the distance to its body")
ap.add_argument("--keep-out-range", type=float, default=5.0, help="m from the aircraft where the path may not move closer than recorded (0 = off)")
ap.add_argument("--keep-out-sigma", type=float, default=1.0, help="smoothing of the push-out correction")
ap.add_argument("--keep-out-iter", type=int, default=20, help="push-out passes")
ap.add_argument("--presmooth", type=float, default=0.1, help="time smoothing sigma (s) against frame jitter")
ap.add_argument("--no-plot", action="store_true")
a = ap.parse_args()

rows = list(csv.DictReader(open(a.csv)))
r = {k: np.array([float(x[k]) for x in rows]) for k in rows[0]}
t = r["t"]
keep = np.concatenate([[True], np.diff(t) > 0]) & (t >= a.start) & (t <= a.end)
r = {k: v[keep] for k, v in r.items()}


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def basis(h, p, b):
    ch, sh, cp, sp, cb, sb = np.cos(h), np.sin(h), np.cos(p), np.sin(p), np.cos(b), np.sin(b)
    x = np.stack([ch * cp, sp, sh * cp], -1)
    r0 = np.stack([-sh, 0 * h, ch], -1)
    u0 = np.stack([-ch * sp, cp, -sh * sp], -1)
    return x, u0 * cb[:, None] + r0 * sb[:, None], r0 * cb[:, None] - u0 * sb[:, None]


bx, by, bz = basis(r["hdg"], r["pitch"], r["bank"])


def to_body(v):
    return np.stack([(v * bx).sum(1), (v * by).sum(1), (v * bz).sum(1)], -1)


off = to_body(np.stack([r["cpx"] - r["apx"], r["cpy"] - r["apy"], r["cpz"] - r["apz"]], -1))
cdir = unit(to_body(np.stack([r["cxx"], r["cxy"], r["cxz"]], -1)))

def gauss(x, sigma, ds):
    """Gaussian smoothing that keeps the first and last point where they were recorded:
    point-reflected padding (keeps the end direction), then a correction fading out over ~2 sigma."""
    n = min(int(4 * sigma / ds), len(x) - 1)
    k = np.exp(-0.5 * (np.arange(-n, n + 1) * ds / sigma) ** 2)
    k /= k.sum()
    head = 2 * x[0] - x[1:n + 1][::-1]
    tail = 2 * x[-1] - x[-n - 1:-1][::-1]
    pad = np.concatenate([head, x, tail])
    y = np.stack([np.convolve(pad[:, i], k, mode="valid") for i in range(x.shape[1])], -1)
    d = np.arange(len(x)) * ds
    fade = np.exp(-0.5 * (d / sigma) ** 2)[:, None]
    y += (x[0] - y[0]) * fade + (x[-1] - y[-1]) * fade[::-1]
    return y


def vgauss(x, sig, ds):
    """Gaussian smoothing with a per-point width sig (same units as ds), endpoints kept."""
    n = len(x)
    y = np.empty_like(x)
    for i in range(n):
        w = int(4 * sig[i] / ds)
        lo, hi = max(0, i - w), min(n, i + w + 1)
        k = np.exp(-0.5 * ((np.arange(lo, hi) - i) * ds / sig[i]) ** 2)
        y[i] = (x[lo:hi] * k[:, None]).sum(0) / k.sum()
    d = np.arange(n) * ds
    y += (x[0] - y[0]) * np.exp(-0.5 * (d / sig[0]) ** 2)[:, None] + (x[-1] - y[-1]) * np.exp(-0.5 * (d[::-1] / sig[-1]) ** 2)[:, None]
    return y


# Frame jitter: in flight the camera and the object are sampled about one frame apart (~1 m at 220 m/s),
# which would inflate the path length. Smooth over time first.
if a.presmooth > 0:
    tt0 = r["t"]
    grid_t = np.arange(tt0[0], tt0[-1], 1 / 120)
    def tsmooth(x):
        x = np.stack([np.interp(grid_t, tt0, x[:, i]) for i in range(3)], -1)
        return gauss(x, a.presmooth, 1 / 120)
    raw_off = off
    off, cdir = tsmooth(off), unit(tsmooth(cdir))
else:
    raw_off = off


def progress(p, d):
    dp = np.linalg.norm(np.diff(p, axis=0), axis=1)
    ang = np.arccos(np.clip((d[1:] * d[:-1]).sum(1), -1, 1))
    return np.concatenate([[0], np.cumsum(dp + a.k * ang)])


s = progress(off, cdir)
moving = np.concatenate([[True], np.diff(s) > 1e-4])
off, cdir, s = off[moving], cdir[moving], s[moving]


def resample(s, arrs, ds):
    grid = np.arange(0, s[-1], ds)
    return grid, [np.stack([np.interp(grid, s, x[:, i]) for i in range(x.shape[1])], -1) for x in arrs]


ds = 0.01
_, (P, D) = resample(s, [off, cdir], ds)
P_rec = P.copy()
P = gauss(P, a.sigma, ds)

# Smooth keep-out: smoothing cuts tight curves on the inside, which is toward the aircraft when flying around
# it close. The aircraft is approximated as a line from tail to nose (body_length). Where the smoothed point
# is closer to that line than the recorded point at the same progress (within keep_out_range), push it out.
# The push is a smoothed field, applied iteratively, so it bends the path smoothly instead of point by point.
half = a.body_length / 2


def axis_vec(p):
    """Vector from the nearest point of the aircraft's tail-nose line to p."""
    return p - np.stack([np.clip(p[:, 0], -half, half), 0 * p[:, 0], 0 * p[:, 0]], -1)


rho_rec = np.linalg.norm(axis_vec(P_rec), axis=1)
for it in range(a.keep_out_iter):
    v = axis_vec(P)
    rho = np.linalg.norm(v, axis=1)
    deficit = np.clip(rho_rec - rho, 0, None) * (rho_rec < a.keep_out_range)
    if deficit.max() < 0.01:
        break
    push = v / np.maximum(rho, 1e-6)[:, None] * deficit[:, None]
    push = gauss(push, a.keep_out_sigma, ds)
    # a smoothed field is lower than the peak it came from: scale so the deepest point is fully corrected
    got = (push * v).sum(1) / np.maximum(rho, 1e-6)
    i = int(np.argmax(deficit))
    P = P + push * (deficit[i] / max(got[i], 1e-6))
print(f"keep-out: {it + 1} passes, remaining deficit {deficit.max():.2f} m")
D = unit(gauss(D, a.sigma_dir, ds))
g, (P, D) = resample(progress(P, D), [P, D], ds)
D = unit(D)
total = g[-1]

# timing: cosine ramps of a.ease seconds, constant pace between
dt = 1 / 60
T = a.ease * 2 + max(0.0, total - a.speed * a.ease) / a.speed
ts, ss, cur, tt = [], [], 0.0, 0.0
while cur < total:
    if tt < a.ease:
        v = a.speed * 0.5 * (1 - np.cos(np.pi * tt / a.ease))
    elif tt > T - a.ease:
        v = a.speed * 0.5 * (1 - np.cos(np.pi * max(0.0, T - tt) / a.ease))
    else:
        v = a.speed
    ts.append(tt)
    ss.append(cur)
    cur += max(v, 0.02) * dt
    tt += dt
ts.append(tt)
ss.append(total)
ss = np.array(ss)
Pk = np.stack([np.interp(ss, g, P[:, i]) for i in range(3)], -1)
Dk = unit(np.stack([np.interp(ss, g, D[:, i]) for i in range(3)], -1))
U = unit(np.array([0.0, 1.0, 0.0]) - Dk * Dk[:, 1:2])

with open(a.out, "w") as f:
    f.write("-- camera path in the object's body frame, 60 Hz: {t, px,py,pz, dx,dy,dz, ux,uy,uz} (fwd, up, right)\n")
    f.write(f"-- {a.csv} start={a.start} end={a.end} k={a.k} sigma={a.sigma} sigma_dir={a.sigma_dir} speed={a.speed} ease={a.ease}\n")
    f.write("return {\n")
    for i in range(len(ts)):
        f.write("{%.4f,%.4f,%.4f,%.4f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f},\n" % (ts[i], *Pk[i], *Dk[i], *U[i]))
    f.write("}\n")
print(f"recorded {r['t'][-1] - r['t'][0]:.1f}s, progress {total:.1f}, playback {ts[-1]:.1f}s, {len(ts)} keys -> {a.out}")
# how far the smoothed path leaves the recorded one (corner cutting can go into the aircraft)
cut = np.array([np.min(np.linalg.norm(Pk - q, axis=1)) for q in off[::6]])
i = int(np.argmax(cut)) * 6
print(f"corner cutting: recorded point farthest from the smoothed path {cut.max():.2f} m pos ({off[i,0]:.2f}, {off[i,1]:.2f}, {off[i,2]:.2f}); mean {cut.mean():.2f} m")
print(f"end pose (body): pos ({Pk[-1, 0]:.2f}, {Pk[-1, 1]:.2f}, {Pk[-1, 2]:.2f}) dir ({Dk[-1, 0]:.2f}, {Dk[-1, 1]:.2f}, {Dk[-1, 2]:.2f})")

if not a.no_plot:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig, ax = plt.subplots(1, 3, figsize=(18, 6))
    ax[0].plot(raw_off[:, 2], raw_off[:, 0], alpha=0.4, label="raw")
    ax[0].plot(Pk[:, 2], Pk[:, 0], label="smooth")
    ax[0].axis("equal")
    ax[0].set_title("top (x=right, y=fwd)")
    ax[0].legend()
    ax[1].plot(raw_off[:, 2], raw_off[:, 1], alpha=0.4)
    ax[1].plot(Pk[:, 2], Pk[:, 1])
    ax[1].axis("equal")
    ax[1].set_title("front (x=right, y=up)")
    ax[2].plot(ts, np.degrees(np.unwrap(np.arctan2(Dk[:, 2], Dk[:, 0]))), label="yaw")
    ax[2].plot(ts, np.degrees(np.arcsin(np.clip(Dk[:, 1], -1, 1))), label="pitch")
    ax[2].legend()
    ax[2].set_title("direction vs playback time")
    for x in ax:
        x.grid(True)
    fig.savefig(a.out + ".png", dpi=60)

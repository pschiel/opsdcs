"""Cut the engine-sim recordings into seamless engine loops, a start and a stop for the sounder.

    uv run --no-project --with numpy --with soundfile python make_engine_loops.py D:/Sounds/kitt/enginesim OUT

Recordings in the source folder (Engine Simulator v0.1.14a with trans_am_305.mr from this folder, copied to its
assets/engines/kitt/; Windows loopback):
- ignition-into-idle.ogg: starter, catch, idle. The idle is steady from IDLE_FROM.
- idle-to-off.ogg: idle, ignition off at STOP_FROM, then silence.
- q-<rpm>.ogg, r-<rpm>.ogg: dyno hold at <rpm>, throttle closed (Q, off-load) or full (R, on-load).

Files in OUT (mono, the levels of the recordings kept, so the loops stay as loud as each other):
- idle.ogg, q-<rpm>.ogg, r-<rpm>.ogg: loops. Each is a whole number of engine cycles (two revolutions, 120 / rpm
  seconds) near LOOP seconds; autocorrelation finds the exact length. The last SEAM seconds fade into the sound just
  before the loop start, so the end runs into the beginning.
- engine-start.ogg: ignition-into-idle up to the start of idle.ogg: start, then idle.ogg looped, runs without a seam.
- engine-stop.ogg: idle-to-off from STOP_FROM until it is quiet.
- demo-start-idle-stop.ogg, demo-loops.ogg (each loop twice, in rpm order) to listen to them.
With --jet FILE (a steady jet roar, no engine cycles): jet.ogg, a loop of about JET_LOOP seconds that ends where its
spectrum matches its start best, with a JET_SEAM equal-power crossfade, normalized to -1 dB peak; and demo-jet.ogg (the
loop three times).
"""

import argparse
import re
from pathlib import Path

import numpy as np
import soundfile

LOOP = 2.5          # seconds, about
SEAM = 0.03         # seconds of crossfade at the end of a loop
STEADY_FROM = 3.0   # seconds into a dyno recording: the rpm has settled
IDLE_FROM, IDLE_RPM = 6.0, 1050  # ignition-into-idle.ogg: steady idle from here
STOP_FROM = 3.40    # idle-to-off.ogg: the ignition goes off
QUIET = -60.0       # dB: the stop ends here
EDGE = 0.005        # seconds of fade at the hard ends of start and stop
SEARCH = 0.02       # the loop length is searched within +-2% of the whole cycles
MATCH = 0.1         # seconds compared at the loop start and at its candidate ends
JET_FROM, JET_LOOP, JET_SEAM = 1.0, 10.0, 0.5  # jet: loop start, length (about, +-20%) and crossfade, seconds


def read(path):
    sound, rate = soundfile.read(path)
    return (sound.mean(axis=1) if sound.ndim > 1 else sound), rate


def loop_length(sound, rate, start, rpm):
    """A whole number of engine cycles near LOOP, refined to the length where the sound repeats best."""
    cycle = 120.0 / rpm * rate
    cycles = max(1, round(LOOP * rate / cycle))
    nominal = cycles * cycle
    width = int(MATCH * rate)
    head = sound[start:start + width]
    best, best_score = int(nominal), -2.0
    for length in range(int(nominal * (1 - SEARCH)), int(nominal * (1 + SEARCH)) + 1):
        tail = sound[start + length:start + length + width]
        if len(tail) < width:
            break
        score = np.dot(head, tail) / (np.linalg.norm(head) * np.linalg.norm(tail) + 1e-12)
        if score > best_score:
            best, best_score = length, score
    return best, round(best / cycle), best_score  # the best length can hold one cycle more or less


def loop(sound, rate, start, length):
    """sound[start:start + length]; its last SEAM fades into the sound just before start, which leads into start."""
    fade = int(SEAM * rate)
    out = sound[start:start + length].copy()
    ramp = np.linspace(0, 1, fade)
    out[-fade:] = out[-fade:] * (1 - ramp) + sound[start - fade:start] * ramp
    return out


def noise_loop(sound, rate):
    """A loop of a steady noise: the end within +-20% of JET_LOOP whose spectrum is closest to the start, and an
    equal-power crossfade (the noise before and after the seam is not the same wave)."""
    start, fade, width = int(JET_FROM * rate), int(JET_SEAM * rate), 8192

    def spectrum(at):
        return np.log(np.abs(np.fft.rfft(sound[at:at + width] * np.hanning(width))) + 1e-9)

    head = spectrum(start)
    lengths = range(int(JET_LOOP * 0.8 * rate), min(int(JET_LOOP * 1.2 * rate), len(sound) - start - width), rate // 100)
    length = min(lengths, key=lambda n: np.mean((spectrum(start + n) - head) ** 2))
    out = sound[start:start + length].copy()
    ramp = np.linspace(0, np.pi / 2, fade)
    out[-fade:] = out[-fade:] * np.cos(ramp) + sound[start - fade:start] * np.sin(ramp)
    return out


def edges(sound, rate, start=True, end=True):
    n = int(EDGE * rate)
    ramp = np.linspace(0, 1, n)
    if start:
        sound[:n] *= ramp
    if end:
        sound[-n:] *= ramp[::-1]
    return sound


def write(folder, name, sound, rate):
    # In blocks: libsndfile overflows its stack on Windows when it writes a long OGG at once
    with soundfile.SoundFile(folder / f"{name}.ogg", "w", rate, 1, format="OGG", subtype="VORBIS") as file:
        for start in range(0, len(sound), 8192):
            file.write(sound[start:start + 8192])


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("source", help="folder with the recordings")
    parser.add_argument("folder", help="output folder")
    parser.add_argument("--jet", help="steady jet roar to loop as jet.ogg")
    args = parser.parse_args()
    source, folder = Path(args.source), Path(args.folder)
    folder.mkdir(parents=True, exist_ok=True)

    if args.jet:
        sound, rate = read(args.jet)
        jet = noise_loop(sound, rate)
        jet *= 10 ** (-1 / 20) / np.abs(jet).max()  # peak -1 dB, as loud as the engine loops
        write(folder, "jet", jet, rate)
        write(folder, "demo-jet", np.tile(jet, 3), rate)
        print(f"jet: {len(jet) / rate:.2f} s loop")
    print(f"{'loop':>8} {'rpm':>6} {'measured':>8} {'cycles':>6} {'length':>8} {'match':>6}")

    # Start and idle loop from one recording, so that the start leads straight into the loop
    sound, rate = read(source / "ignition-into-idle.ogg")
    start = int(IDLE_FROM * rate)
    length, cycles, score = loop_length(sound, rate, start, IDLE_RPM)
    idle = loop(sound, rate, start, length)
    write(folder, "idle", idle, rate)
    engine_start = edges(sound[:start].copy(), rate, end=False)
    write(folder, "engine-start", engine_start, rate)
    print(f"{'idle':>8} {IDLE_RPM:>6} {120 * cycles / (length / rate):>8.0f} {cycles:>6} {length / rate:>7.3f}s "
          f"{score:>6.3f}")

    # Stop: from the ignition off until it is quiet
    sound, rate = read(source / "idle-to-off.ogg")
    tail = sound[int(STOP_FROM * rate):]
    level = 20 * np.log10(np.sqrt(np.convolve(tail ** 2, np.ones(int(0.05 * rate)) / int(0.05 * rate), "same")) + 1e-12)
    loud = np.nonzero(level > QUIET)[0]
    engine_stop = edges(tail[:loud[-1] + 1].copy(), rate)
    write(folder, "engine-stop", engine_stop, rate)
    print(f"engine-start {len(engine_start) / rate:.2f} s, engine-stop {len(engine_stop) / rate:.2f} s")

    # Dyno loops
    loops = []
    for path in sorted(source.glob("[qr]-*.ogg"), key=lambda p: (p.stem[0], int(re.findall(r"\d+", p.stem)[0]))):
        rpm = int(re.findall(r"\d+", path.stem)[0])
        sound, rate = read(path)
        start = int(STEADY_FROM * rate)
        length, cycles, score = loop_length(sound, rate, start, rpm)
        looped = loop(sound, rate, start, length)
        write(folder, path.stem, looped, rate)
        loops.append(looped)
        print(f"{path.stem:>8} {rpm:>6} {120 * cycles / (length / rate):>8.0f} {cycles:>6} {length / rate:>7.3f}s "
              f"{score:>6.3f}")

    write(folder, "demo-start-idle-stop", np.concatenate([engine_start, np.tile(idle, 3), engine_stop]), rate)
    write(folder, "demo-loops", np.concatenate([np.tile(each, 2) for each in loops]), rate)
    print(f"files in {folder}")


if __name__ == "__main__":
    main()

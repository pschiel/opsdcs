"""Cut the window motor sound into a seamless loop, a stop (the motor running down) and a start (spinning up).

    uv run --no-project --with numpy --with soundfile python make_window.py D:/Sounds/kitt/window-moving.ogg OUT

Files in OUT: window-loop.ogg, window-stop.ogg, window-start.ogg (mono), and window-demo.ogg to listen to them in
order. The source is steady motor sound from start to
end, without its own start or stop, so both are made from it:
- loop: the last LOOP_FADE seconds fade into the first ones (equal power), so the end runs into the beginning
- stop: the start of the loop, played slower and slower (pitch drops to STOP_SPEED) while it fades out
- start: the same the other way round, from START_SPEED up to normal speed while it fades in
"""

import argparse
from pathlib import Path

import numpy as np
import soundfile

LOOP_FADE = 0.08                 # seconds of crossfade between the end and the start of the loop
STOP_TIME, STOP_SPEED = 0.2, 0.3  # seconds; playback speed at the end of the stop
START_TIME, START_SPEED = 0.08, 0.4
EDGE = 0.003                     # seconds of fade at the hard ends, so they do not click


def loop(sound, rate):
    fade = int(rate * LOOP_FADE)
    out = sound[:len(sound) - fade].copy()
    ramp = np.linspace(0, np.pi / 2, fade)
    out[:fade] = sound[:fade] * np.sin(ramp) + sound[-fade:] * np.cos(ramp)
    return out


def change_speed(sound, rate, seconds, speed_from, speed_to):
    """Plays the sound with a speed that goes linearly from speed_from to speed_to over the given seconds."""
    t = np.arange(int(rate * seconds)) / rate
    speed = speed_from + (speed_to - speed_from) * t / seconds
    position = np.cumsum(speed)  # in source samples
    return np.interp(position, np.arange(len(sound)), sound)


def edges(sound, rate, start=True, end=True):
    n = int(rate * EDGE)
    ramp = np.linspace(0, 1, n)
    if start:
        sound[:n] *= ramp
    if end:
        sound[-n:] *= ramp[::-1]
    return sound


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("source", help="steady window motor sound")
    parser.add_argument("folder", help="output folder")
    args = parser.parse_args()
    sound, rate = soundfile.read(args.source)
    if sound.ndim > 1:
        sound = sound.mean(axis=1)
    folder = Path(args.folder)
    folder.mkdir(parents=True, exist_ok=True)

    looped = loop(sound, rate)
    t = np.arange(int(rate * STOP_TIME)) / rate
    stop = change_speed(np.tile(looped, 2), rate, STOP_TIME, 1.0, STOP_SPEED) * (1 - t / STOP_TIME) ** 2
    t = np.arange(int(rate * START_TIME)) / rate
    start = change_speed(np.tile(looped, 2), rate, START_TIME, START_SPEED, 1.0) * (t / START_TIME) ** 0.5

    for name, data in (("window-loop", looped), ("window-stop", edges(stop, rate, end=False)),
                       ("window-start", edges(start, rate, start=False))):
        soundfile.write(folder / f"{name}.ogg", data, rate, format="OGG", subtype="VORBIS")
        print(f"{name}.ogg: {len(data) / rate:.3f} s")
    # To listen: start, three loops, stop, as the window would play them
    demo = np.concatenate([start, np.tile(looped, 3), stop])
    soundfile.write(folder / "window-demo.ogg", demo, rate, format="OGG", subtype="VORBIS")
    print(f"window-demo.ogg: {len(demo) / rate:.3f} s (start, 3 loops, stop)")


if __name__ == "__main__":
    main()

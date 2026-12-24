"""Split a recording of a spoken list (names with a short pause between them, e.g. airbases from a text-to-speech tool)
into one file per name, named after it, without the pauses around it. Also trims single recordings.

    uv run --no-project --with numpy --with soundfile python split_voice_list.py LIST.ogg NAMES.txt OUT_DIR
    uv run --no-project --with numpy --with soundfile python split_voice_list.py --trim IN.ogg OUT.ogg

NAMES.txt: the names in the spoken order, one per line, each ending with "." (it makes the pause in the speech); lines
starting with "#" are headers for the person recording, not spoken. It cuts
at the longest pauses, as many as there are names, and writes nothing when the pauses between and inside the names are
too alike. The recording must not pause inside a name: speak "Antonio B. Won Pat" without the dot (the file name is the
same). Airbases: OUT_DIR is
Effects/KITT/Voice/airbases/<map>, <map> = the map's internal name in lower case (Caucasus -> caucasus, PersianGulf ->
persiangulf), as Voice.lua reads it from the terrain. A file name is the name in lower case, other characters as
"-" ("Krasnodar-Center" -> krasnodar-center.ogg); Cockpit/Scripts/Systems/Voice.lua finds airbases the same way.
Needs ffmpeg (libsndfile writing OGG crashes on Windows).
"""

import argparse
import re
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import soundfile

STEP, WINDOW = 0.01, 0.02  # s: loudness step and window
QUIET = 30.0               # dB below the loud parts (95th percentile) counts as pause
MIN_PAUSE = 0.15           # s: a shorter quiet part belongs to the name (between words)
PAD_START, PAD_END = 0.02, 0.06  # s kept before and after the voice
FADE = 0.01                # s fade at both ends, against clicks
OUT_RATE, OUT_QUALITY = 22050, 1  # Hz, Vorbis quality: mono speech, about 40 kbit/s


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def loudness_db(mono, rate):
    frames = np.lib.stride_tricks.sliding_window_view(mono, int(WINDOW * rate))[::int(STEP * rate)]
    return 20 * np.log10(np.sqrt((frames ** 2).mean(axis=1)) + 1e-9)


def voiced_parts(samples, rate):
    """(start, end) in s of the parts between pauses."""
    db = loudness_db(samples.mean(axis=1), rate)
    loud = db >= np.percentile(db, 95) - QUIET
    parts, start, quiet_run = [], None, 0
    for i, is_loud in enumerate(loud):
        if is_loud:
            if start is None:
                start = i
            quiet_run = 0
        elif start is not None:
            quiet_run += 1
            if quiet_run * STEP >= MIN_PAUSE:
                parts.append((start * STEP, (i - quiet_run + 1) * STEP + WINDOW))
                start, quiet_run = None, 0
    if start is not None:
        parts.append((start * STEP, len(loud) * STEP + WINDOW))
    return parts


def parts_by_count(samples, rate, count):
    """(start, end) in s of exactly count parts: cut at the count - 1 longest pauses (the pauses between names are
    longer than those inside a name, also when the speech is fast). Also returns the shortest pause cut at and the
    longest pause not cut at, in s: the first should be clearly longer."""
    db = loudness_db(samples.mean(axis=1), rate)
    loud = np.flatnonzero(db >= np.percentile(db, 95) - QUIET)
    first, last = loud[0], loud[-1]
    runs = []  # (length, start, end) of the quiet runs between the first and the last loud frame, in frames
    for a, b in zip(loud[:-1], loud[1:]):
        if b - a > 1:
            runs.append((b - a - 1, a + 1, b))
    if len(runs) < count - 1:
        raise SystemExit(f"only {len(runs) + 1} parts in the recording, {count} wanted: nothing written")
    runs.sort(reverse=True)
    cuts = sorted(runs[:count - 1], key=lambda run: run[1])
    kept = runs[count - 1][0] * STEP if len(runs) >= count else 0.0
    edges = [first] + [edge for _, start, end in cuts for edge in (start, end)] + [last + 1]
    parts = [(edges[i] * STEP, edges[i + 1] * STEP + WINDOW) for i in range(0, len(edges), 2)]
    return parts, (cuts and min(c[0] for c in cuts) * STEP), kept


def write(samples, rate, start, end, path):
    a = max(0, int((start - PAD_START) * rate))
    b = min(len(samples), int((end + PAD_END) * rate))
    clip = samples[a:b].copy()
    fade = min(int(FADE * rate), len(clip) // 2)
    ramp = np.linspace(0.0, 1.0, fade)[:, None]
    clip[:fade] *= ramp
    clip[len(clip) - fade:] *= ramp[::-1]
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "clip.wav"
        soundfile.write(wav, clip, rate, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(wav), "-ac", "1", "-ar", str(OUT_RATE), "-c:a",
                        "libvorbis", "-q:a", str(OUT_QUALITY), str(path)], check=True)
    return (b - a) / rate


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--trim", action="store_true", help="trim one recording: IN.ogg OUT.ogg")
    parser.add_argument("paths", nargs="+")
    args = parser.parse_args()
    if args.trim:
        source, target = map(Path, args.paths)
        samples, rate = soundfile.read(source, always_2d=True)
        parts = voiced_parts(samples, rate)
        length = write(samples, rate, parts[0][0], parts[-1][1], target)
        print(f"{target.name}: {length:.2f} s")
        return
    source, names_file, out_dir = map(Path, args.paths)
    # One name per line; the "." at its end (a short pause for the speech) is not part of it ("Antonio B. Won Pat Intl.")
    lines = [line.strip() for line in names_file.read_text(encoding="utf-8").splitlines()]
    names = [line.removesuffix(".").strip() for line in lines if line and not line.startswith("#")]  # "#": header
    samples, rate = soundfile.read(source, always_2d=True)
    parts, shortest_cut, longest_kept = parts_by_count(samples, rate, len(names))
    print(f"pauses: the shortest cut at {shortest_cut:.2f} s, the longest inside a name {longest_kept:.2f} s")
    if shortest_cut <= longest_kept * 1.2:
        raise SystemExit("the pauses between and inside the names are too alike: nothing written")
    for name, (start, end) in zip(names, parts):
        length = write(samples, rate, start, end, out_dir / f"{slug(name)}.ogg")
        print(f"{slug(name)}.ogg  {start:6.2f}-{end:6.2f} s -> {length:.2f} s")


if __name__ == "__main__":
    main()

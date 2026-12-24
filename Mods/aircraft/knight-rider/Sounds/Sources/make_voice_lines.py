"""Voice lines of KITT: for every ../Effects/KITT/Voice/**/*.ogg (also in subfolders, e.g. airbases/caucasus/), the voice
box animation that goes with it. The name of a line is its path below Voice/ without .ogg (airbases/caucasus/batumi).

    uv run --no-project --with numpy --with scipy --with soundfile python make_voice_lines.py

For each file it finds the syllables (peaks of the loudness of the voice band) and writes them as a sequence for the
voice box (Cockpit/Scripts/Systems/Voice.lua, KITT_VOICE_PLAY): "level seconds" pairs, one spike per syllable, the
seconds up to the next one; a leading pause is a pair with level 0. Writes:
  ../../Cockpit/Scripts/voice_lines.lua  name = { sound = .sdef key, length = s, sequence = text }; Voice.lua plays the
                                          sound and its sequence together
  ../sdef/KITT/Voice/<name>.sdef          one per file (GAIN); each part of the name in lower case, spaces as "-"
Run it again after adding or changing a recording. The tuning values below set how many syllables it finds.
"""

import re
from pathlib import Path

import numpy as np
import soundfile
from scipy.signal import butter, find_peaks, sosfiltfilt

HERE = Path(__file__).resolve().parent
VOICE_DIR = HERE.parent / "Effects" / "KITT" / "Voice"
SDEF_DIR = HERE.parent / "sdef" / "KITT" / "Voice"
LUA_FILE = HERE.parent.parent / "Cockpit" / "Scripts" / "voice_lines.lua"

BAND = (150.0, 4000.0)  # Hz: the voice, without rumble and hiss
WINDOW, HOP = 0.02, 0.01  # s: loudness window and step
# "follow": a value every STEP seconds, the bars follow the loudness; "syllables": one spike per syllable (the bars
# fall after each, also while a sound is held)
MODE = "follow"
STEP = 0.03               # s, follow: one value per step (shorter than PEAK in Voice.lua, so the bars do not fall between)
REFERENCE = 90            # percentile of the loudness that counts as level 1
SYLLABLE_GAP = 0.09       # s: two spikes at least this far apart
PROMINENCE = 0.08         # a spike stands out at least this much from its surroundings (0..1)
MIN_LEVEL = 0.12          # syllables: quieter peaks are not spikes
FOLLOW_MIN_LEVEL = 0.03   # follow: quieter steps are 0 (a pause)
BRIDGE = 0.15             # s, follow: pauses up to this long between two sounds are bridged
GAMMA = 0.6               # level = loudness ^ GAMMA: below 1 makes quiet syllables bigger
LEAD = 0.05               # s: a spike starts this much before the loudest point of its syllable (the bars rise first)
GAIN = 2.0                # .sdef gain of every line


def slug(path):
    return re.sub(r"[^a-z0-9]+", "-", path.stem.lower()).strip("-")


def loudness(path):
    samples, rate = soundfile.read(path, always_2d=True)
    mono = samples.mean(axis=1)
    voice = sosfiltfilt(butter(4, BAND, btype="bandpass", fs=rate, output="sos"), mono)
    window, hop = int(WINDOW * rate), int(HOP * rate)
    frames = np.lib.stride_tricks.sliding_window_view(voice, window)[::hop]
    rms = np.sqrt((frames ** 2).mean(axis=1))
    reference = np.percentile(rms, REFERENCE) or 1.0
    return rms / reference, len(mono) / rate  # not clipped: a clipped top would hide where the peak is


def follow(level, length):
    """The loudness every STEP seconds, as pairs: the bars follow the voice (a spike only falls when the next is
    lower), LEAD earlier so they rise with it."""
    per_step = max(1, int(round(STEP / HOP)))
    lead = int(round(LEAD / HOP))
    shifted = np.concatenate([level[lead:], np.zeros(lead)])
    pairs = []
    for start in range(0, len(shifted), per_step):
        loud = min(1.0, shifted[start:start + per_step].max())
        pairs.append((loud ** GAMMA if loud >= FOLLOW_MIN_LEVEL else 0.0, STEP))
    while pairs and pairs[-1][0] == 0.0:
        pairs.pop()
    # Short pauses inside a word (a quiet "n") get the lower level of their neighbours, so the next syllable does not
    # start from black
    longest = int(round(BRIDGE / STEP))
    i = 0
    while i < len(pairs):
        end = i
        while end < len(pairs) and pairs[end][0] == 0.0:
            end += 1
        if end > i and i > 0 and end < len(pairs) and end - i <= longest:
            bridge = min(pairs[i - 1][0], pairs[end][0])
            pairs[i:end] = [(bridge, STEP)] * (end - i)
        i = max(end, i + 1)
    return ", ".join(f"{lvl:.2f} {sec:.3f}" for lvl, sec in pairs), len(pairs)


def sequence(level, length):
    if MODE == "follow":
        return follow(level, length)
    peaks, _ = find_peaks(level, distance=max(1, int(SYLLABLE_GAP / HOP)), prominence=PROMINENCE, height=MIN_LEVEL)
    times = np.maximum(0.0, peaks * HOP + WINDOW / 2 - LEAD)
    pairs = []
    if len(times) and times[0] > 0.0:
        pairs.append((0.0, times[0]))  # silence before the first syllable
    for i, peak in enumerate(peaks):
        end = times[i + 1] if i + 1 < len(times) else length
        pairs.append((min(1.0, level[peak]) ** GAMMA, max(0.01, end - times[i])))
    return ", ".join(f"{lvl:.2f} {sec:.3f}" for lvl, sec in pairs), len(peaks)


def main():
    SDEF_DIR.mkdir(parents=True, exist_ok=True)
    lines = []
    for path in sorted(VOICE_DIR.rglob("*.ogg")):
        relative = path.relative_to(VOICE_DIR).with_suffix("")
        name = "/".join(slug(Path(part)) for part in relative.parts)  # airbases/caucasus/batumi
        level, length = loudness(path)
        text, count = sequence(level, length)
        key = f"KITT/Voice/{name}"
        sdef = SDEF_DIR / f"{name}.sdef"
        sdef.parent.mkdir(parents=True, exist_ok=True)
        sdef.write_text(
            f'-- KITT\'s voice: {relative.as_posix()} (written by Sounds/Sources/make_voice_lines.py)\n'
            f'wave = "Effects/KITT/Voice/{relative.as_posix()}"\ngain = {GAIN}\n', encoding="utf-8")
        lines.append(f'    ["{name}"] = {{ sound = "{key}", length = {length:.3f},\n        sequence = "{text}" }},')
        print(f"{name}: {length:.2f} s, {count} {'values' if MODE == 'follow' else 'syllables'}")
    LUA_FILE.write_text(
        "-- KITT's voice lines: sound and voice box sequence (Systems/Voice.lua). Written by\n"
        "-- Sounds/Sources/make_voice_lines.py from Sounds/Effects/KITT/Voice/*.ogg; run it again instead of editing.\n"
        "return {\n" + "\n".join(lines) + "\n}\n", encoding="utf-8")
    print(LUA_FILE)


if __name__ == "__main__":
    main()

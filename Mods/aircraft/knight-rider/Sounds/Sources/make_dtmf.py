"""Write all 16 DTMF tones (1-9, 0, *, #, A-D), short, norm and long, like the keypad tones of the series.

    uv run --no-project --with numpy --with soundfile python make_dtmf.py ../Effects/KITT/DTMF
    uv run --no-project --with numpy --with soundfile python make_dtmf.py --compare D:/Sounds/kitt/dtmf-styles

Files: dtmf_<key>_short.ogg, dtmf_<key>_norm.ogg and dtmf_<key>_long.ogg (* = star, # = hash); in DCS: "Effects/KITT/DTMF/dtmf_8_short".
It also writes their .sdef files to ../sdef/KITT/DTMF/ (source key "KITT/DTMF/dtmf_8_short"). Lengths and the louder
column follow the startup sequence measured with find_tones.py (0. 8. 5. 1-).
STYLE makes them sound like old electronics. --compare writes the startup sequence once per entry of STYLES instead, to
pick one by ear.
"""

import argparse
from pathlib import Path

import numpy as np
import soundfile

ROWS = (697, 770, 852, 941)        # Hz
COLUMNS = (1209, 1336, 1477, 1633)  # Hz
KEYS = ("123A", "456B", "789C", "*0#D")
NAMES = {"*": "star", "#": "hash"}

RATE = 44100
SHORT, NORM, LONG = 0.20, 0.30, 0.70  # seconds; the startup sequence of the series has about 0.11 and 0.30
TWIST = -7.0              # dB: the row is this much quieter than the column, as in the series
FADE = 0.005              # seconds in and out, so the tone does not click
LEVEL = -6.0              # dB full scale of the louder column
SDEF = Path(__file__).resolve().parents[1] / "sdef/KITT/DTMF"
# Each tone: a short beep of the cockpit consoles, heard in and close to the car
SDEF_TEXT = 'wave = "Effects/KITT/DTMF/{name}"\ngain = 1.5\ninner_radius = 0.5\nouter_radius = 8\n'

# Old electronics sound. Every part changes only the timbre, not the pitch: anything that distorts the sum of both
# tones would add mixed tones (2 x 1336 - 852 Hz ...) that sound detuned.
#   wave: "sine", "square" or "triangle" (band-limited: odd harmonics up to 20 kHz), like an old tone chip
#   drive: dB into a soft clipper (tanh) for each tone on its own, like an old tone generator; adds 3x, 5x ...
#   speaker: a small speaker: no bass (below 500 Hz), a resonance peak at 1.5 kHz, no highs (above 5 kHz)
#   box: a plastic housing: a few reflections 1-3.5 ms after the tone, hollow and boxy
#   hum: dB of mains hum (50 Hz and its harmonics) below the tone, None = none
#   fade: seconds in and out; 0 = hard start and a click at the end, like venea.net/web/dtmf
#   twist: dB of the row against the column; 0 = both equally loud, like venea.net
#   clip: hard clipping of the sum at this peak (2 = two full tones clipped at 1, like venea.net in a browser), None =
#     none. This one distorts the sum, so it adds mixed tones.
CLEAN = dict(wave="sine", drive=0, speaker=False, box=False, hum=None, fade=FADE, twist=TWIST, clip=None)
FULL = dict(CLEAN, drive=8, speaker=True, box=True, hum=-30)
TRIANGLE = dict(CLEAN, wave="triangle")
STYLES = {
    "01-clean": CLEAN,
    "02-drive-each": dict(CLEAN, drive=8),
    "03-square": dict(CLEAN, wave="square"),
    "04-triangle": dict(CLEAN, wave="triangle"),
    "05-speaker": dict(CLEAN, speaker=True),
    "06-box": dict(CLEAN, box=True),
    "07-hum": dict(CLEAN, hum=-30),
    "08-drive-each-speaker-box": dict(CLEAN, drive=8, speaker=True, box=True),
    "09-triangle-speaker-box": dict(CLEAN, wave="triangle", speaker=True, box=True),
    "10-square-speaker-box": dict(CLEAN, wave="square", speaker=True, box=True),
    "11-drive-each-speaker-box-hum": FULL,
    "12-triangle-nofade": dict(TRIANGLE, fade=0),
    "13-triangle-equal": dict(TRIANGLE, twist=0),
    "14-triangle-nofade-equal": dict(TRIANGLE, fade=0, twist=0),
    "15-triangle-nofade-equal-clip": dict(TRIANGLE, fade=0, twist=0, clip=2),
    "16-full-nofade": dict(FULL, fade=0),
    "17-full-equal": dict(FULL, twist=0),
    "18-full-nofade-equal": dict(FULL, fade=0, twist=0),
    "19-full-nofade-equal-clip": dict(FULL, fade=0, twist=0, clip=2),
}
STYLE = STYLES["12-triangle-nofade"]

# The startup sequence (Cockpit/Scripts/Systems/Electrics.lua) for --compare: seconds, key, length
SEQUENCE = ((0.00, "0", SHORT), (0.35, "8", SHORT), (0.70, "5", SHORT), (1.05, "1", NORM),
            (1.65, "9", SHORT), (2.00, "6", SHORT), (2.35, "4", SHORT), (2.70, "8", SHORT))


def oscillator(frequency, t, wave):
    """One tone, peak 1. Square and triangle are summed from their odd harmonics, so nothing aliases."""
    if wave == "sine":
        return np.sin(2 * np.pi * frequency * t)
    signal = np.zeros_like(t)
    for n in range(1, int(20000 / frequency) + 1, 2):
        if wave == "square":
            signal += np.sin(2 * np.pi * n * frequency * t) / n
        else:  # triangle
            signal += (-1) ** ((n - 1) // 2) * np.sin(2 * np.pi * n * frequency * t) / n ** 2
    return signal / np.abs(signal).max()


def small_speaker(signal):
    """Below 500 Hz and above 5 kHz falling with 12 dB per octave, +6 dB resonance at 1.5 kHz."""
    spectrum = np.fft.rfft(signal)
    f = np.maximum(np.fft.rfftfreq(len(signal), 1 / RATE), 1.0)
    resonance = 1 / (1 + (2.0 * (f / 1500 - 1500 / f)) ** 2)
    spectrum *= (1 + resonance) / np.sqrt(1 + (500 / f) ** 4) / np.sqrt(1 + (f / 5000) ** 4)
    return np.fft.irfft(spectrum, len(signal))


def plastic_box(signal):
    out = signal.copy()
    for delay, gain in ((0.0013, 0.5), (0.0021, -0.35), (0.0034, 0.2)):
        d = int(RATE * delay)
        out[d:] += gain * signal[:-d]
    return out


def mains_hum(t):
    return sum(np.sin(2 * np.pi * 50 * n * t) / n for n in (1, 2, 3, 5)) / 2


def tone(row, column, seconds, wave="sine", drive=0, speaker=False, box=False, hum=None, fade=FADE, twist=TWIST,
         clip=None):
    t = np.arange(int(RATE * seconds)) / RATE

    def part(frequency):
        signal = oscillator(frequency, t, wave)
        return np.tanh(10 ** (drive / 20) * signal) / np.tanh(10 ** (drive / 20)) if drive else signal

    signal = part(column) + 10 ** (twist / 20) * part(row)
    signal /= np.abs(signal).max()
    if hum is not None:
        signal += 10 ** (hum / 20) * mains_hum(t)
    if speaker:
        signal = small_speaker(signal)
    if box:
        signal = plastic_box(signal)
    if clip:
        signal = np.clip(clip * signal / np.abs(signal).max(), -1, 1)
    signal *= 10 ** (LEVEL / 20) * (1 + 10 ** (TWIST / 20)) / np.abs(signal).max()  # the peak of the clean tone
    samples = int(RATE * fade)
    if samples:
        ramp = np.linspace(0, 1, samples)
        signal[:samples] *= ramp
        signal[-samples:] *= ramp[::-1]
    return signal


def styled(row, column, seconds, style):
    return tone(row, column, seconds, **style)


def frequencies(key):
    r = next(i for i, keys in enumerate(KEYS) if key in keys)
    return ROWS[r], COLUMNS[KEYS[r].index(key)]


def compare(folder):
    for name, style in STYLES.items():
        out = np.zeros(int(RATE * (SEQUENCE[-1][0] + 1.0)))
        for start, key, seconds in SEQUENCE:
            piece = styled(*frequencies(key), seconds, style)
            out[int(RATE * start):int(RATE * start) + len(piece)] += piece
        soundfile.write(folder / f"startup_{name}.ogg", out, RATE, format="OGG", subtype="VORBIS")
    print(f"{len(STYLES)} startup sequences in {folder}")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("folder", help="output folder")
    parser.add_argument("--compare", action="store_true", help="write the startup sequence in every style of STYLES")
    args = parser.parse_args()
    folder = Path(args.folder)
    folder.mkdir(parents=True, exist_ok=True)
    if args.compare:
        compare(folder)
        return
    SDEF.mkdir(parents=True, exist_ok=True)
    for r, row in enumerate(ROWS):
        for c, column in enumerate(COLUMNS):
            key = KEYS[r][c]
            for length, seconds in (("short", SHORT), ("norm", NORM), ("long", LONG)):
                name = f"dtmf_{NAMES.get(key, key)}_{length}"
                soundfile.write(folder / f"{name}.ogg", styled(row, column, seconds, STYLE), RATE, format="OGG",
                                subtype="VORBIS")
                (SDEF / f"{name}.sdef").write_text(SDEF_TEXT.format(name=name), encoding="utf-8", newline="\n")
    print(f"{len(ROWS) * len(COLUMNS) * 3} tones in {folder}, their .sdef files in {SDEF}")


if __name__ == "__main__":
    main()

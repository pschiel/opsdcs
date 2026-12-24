"""Find the tones in a recording, such as the keypad and console beeps of the series: each tone with its start,
length and its strongest frequencies, and the DTMF key if the two strongest ones are a DTMF pair.

    uv run --no-project --with numpy --with soundfile python find_tones.py D:/Sounds/kitt/startup-tones.ogg

Tones can follow each other without a pause: the recording is cut into short windows, each gets its strongest
frequencies, and a new tone starts where they change. Quiet windows (--threshold dB below the loudest) are pauses.

--dtmf: measures each window only at the 8 DTMF frequencies (Goertzel, as a DTMF receiver does) and reports the keys.
Use it for short tones with motor sound underneath, where the second DTMF frequency is not among the strongest peaks.
A tone needs a clear column (1209-1633 Hz, above the motor); the row (697-941 Hz) is often covered by the motor, so
its standout is printed: below about 6 dB the row, and with it the key, is a guess.

Tones of the series (. short, - long):
- Startup sequence, first part (D:/Sounds/kitt/startup-tones.ogg, start1..3.ogg): 0. 8. 5. 1-. The three short
  tones share the louder column 1336 Hz and their rows step up 941, 852, 770 Hz (clear, 10-21 dB), so they sound
  almost the same; 1 = 697 + 1209 Hz.
- Startup sequence, second part (the S1/P2 buttons, start4.ogg): four short tones, by ear 9. 9. 1. 5., 9. 9. 4. 5.
  or 9. 6. 4. 8. Measured columns 1477, 1477, 1209, 1336 Hz, which all of them fit; the rows are covered by the motor
  (3/6, 9, 7, 0, 2-7 dB). make_dtmf.py writes every key to compare by ear.
- Turbo Boost button (steering wheel, right side; D:/Sounds/kitt/turboboost-button.ogg): a short 9 (852 + 1477 Hz,
  0.19 s; row standout 5.5 dB).
- Between the tones in startup-tones.ogg: a warble of about 541 and 359 Hz (not DTMF; its third harmonic 1624 Hz
  shows as a false A or B).
"""

import argparse

import numpy as np
import soundfile

DTMF_LOW = (697, 770, 852, 941)       # Hz, rows
DTMF_HIGH = (1209, 1336, 1477, 1633)  # Hz, columns
DTMF_KEYS = ("123A", "456B", "789C", "*0#D")
DTMF_TOLERANCE = 0.025  # 2.5 %, as DTMF receivers accept

WINDOW = 0.04        # seconds per analysis window
HOP = 0.01           # seconds between windows
SAME = 0.03          # frequencies within 3 % belong to the same tone
MIN_TONE = 0.03      # seconds: shorter tones are clicks or transitions
MIN_SEPARATION = 25  # Hz between two frequencies of one window


def peaks(samples, rate, count, floor_db):
    """The count strongest frequencies of samples (Hz, dB relative to the strongest), refined between the bins."""
    size = 1 << 15  # zero padding: about 1.3 Hz per bin at 44.1 kHz
    spectrum = np.abs(np.fft.rfft(samples * np.hanning(len(samples)), size))
    db = 20 * np.log10(spectrum + 1e-12)
    db -= db.max()
    found = []
    for index in np.argsort(db)[::-1][:2000]:
        if db[index] < floor_db or len(found) == count:
            break
        if not 0 < index < len(db) - 1 or db[index] < db[index - 1] or db[index] < db[index + 1]:
            continue
        a, b, c = db[index - 1], db[index], db[index + 1]
        offset = 0.5 * (a - c) / (a - 2 * b + c)  # parabola through the three bins
        frequency = (index + offset) * rate / size
        if frequency > 40 and all(abs(frequency - f) >= MIN_SEPARATION for f, _ in found):
            found.append((frequency, b))
    return found


def same_tone(a, b):
    """True if the two strongest frequencies of both windows match within SAME."""
    if not a or not b or len(a) != len(b):
        return False
    return all(abs(x - y) <= SAME * x for x, y in zip(sorted(a), sorted(b)))


def dtmf_key(frequencies):
    """The DTMF key of two frequencies, or None."""
    if len(frequencies) < 2:
        return None
    low, high = sorted(frequencies[:2])

    def match(frequency, table):
        for index, nominal in enumerate(table):
            if abs(frequency - nominal) <= nominal * DTMF_TOLERANCE:
                return index
        return None

    row, column = match(low, DTMF_LOW), match(high, DTMF_HIGH)
    return None if row is None or column is None else DTMF_KEYS[row][column]


def analyze(path, threshold, count, floor_db):
    samples, rate = soundfile.read(path, always_2d=True)
    mono = samples.mean(axis=1)
    window, hop = int(rate * WINDOW), int(rate * HOP)
    starts = range(0, len(mono) - window, hop)
    level = np.array([20 * np.log10(np.sqrt((mono[s:s + window] ** 2).mean()) + 1e-12) for s in starts])
    loud = level > level.max() - threshold

    # Strongest frequencies of every loud window; the tone key is its two strongest
    keys = []
    for index, start in enumerate(starts):
        found = peaks(mono[start:start + window], rate, count, floor_db) if loud[index] else []
        keys.append(([f for f, _ in found[:2]], found))

    # Consecutive windows with the same two strongest frequencies are one tone
    tones, begin = [], None
    for index in range(len(keys) + 1):
        current = keys[index][0] if index < len(keys) else None
        if begin is not None and not same_tone(keys[begin][0], current):
            if (index - begin) * HOP >= MIN_TONE:
                tones.append((begin, index))
            begin = None
        if begin is None and current:
            begin = index
    print(f"{path}: {len(mono) / rate:.2f} s, {rate} Hz, {len(tones)} tones")
    print("   start   length  key  frequencies (Hz, dB to the strongest), median over the tone")
    for begin, end in tones:
        found = [keys[i][1] for i in range(begin, end)]
        columns = min(len(f) for f in found)
        medians = [(float(np.median([sorted(f, key=lambda p: -p[1])[k][0] for f in found])),
                    float(np.median([sorted(f, key=lambda p: -p[1])[k][1] for f in found]))) for k in range(columns)]
        key = dtmf_key([f for f, _ in medians]) or "-"
        listed = ", ".join(f"{f:7.1f} ({d:+.0f})" for f, d in medians)
        length = (end - begin) * HOP + WINDOW - HOP
        print(f"  {starts[begin] / rate:6.3f} s {length:6.3f} s  {key:>3}  {listed}")


DTMF_WINDOW = 0.02  # seconds: DTMF receivers decide within about 20-40 ms
DTMF_STANDOUT = 6   # dB: the strongest column must be this far above the next one


def goertzel(samples, rate, frequency):
    """Power of samples at one frequency."""
    coefficient = 2 * np.cos(2 * np.pi * frequency / rate)
    s1 = s2 = 0.0
    for sample in samples:
        s1, s2 = sample + coefficient * s1 - s2, s1
    return s1 * s1 + s2 * s2 - coefficient * s1 * s2


def analyze_dtmf(path, threshold):
    """DTMF keys: per window the strongest row and column; consecutive windows with the same column are one tone,
    its key has the row found most often."""
    samples, rate = soundfile.read(path, always_2d=True)
    mono = samples.mean(axis=1)
    window = int(rate * DTMF_WINDOW)
    starts = range(0, len(mono) - window, window // 2)
    level = np.array([20 * np.log10(np.sqrt((mono[s:s + window] ** 2).mean()) + 1e-12) for s in starts])
    keys = []
    for index, start in enumerate(starts):
        part = mono[start:start + window] * np.hanning(window)
        rows = [10 * np.log10(goertzel(part, rate, f) + 1e-20) for f in DTMF_LOW]
        columns = [10 * np.log10(goertzel(part, rate, f) + 1e-20) for f in DTMF_HIGH]
        r, c = int(np.argmax(rows)), int(np.argmax(columns))
        loud = level[index] > level.max() - threshold
        clear = loud and columns[c] - sorted(columns)[-2] >= DTMF_STANDOUT
        # column (or None), row, row standout, column standout
        keys.append((c if clear else None, r, rows[r] - sorted(rows)[-2], columns[c] - sorted(columns)[-2]))
    print(f"{path}: {len(mono) / rate:.2f} s, DTMF")
    print("   start   length  key  column    row  row standout  column standout (dB, median)  rows seen")
    begin = None
    for index in range(len(keys) + 1):
        column = keys[index][0] if index < len(keys) else None
        if begin is not None and column != keys[begin][0]:
            if (index - begin) * DTMF_WINDOW / 2 >= MIN_TONE:
                found = keys[begin:index]
                seen = [k[1] for k in found]
                row = max(set(seen), key=seen.count)
                row_standout = np.median([k[2] for k in found if k[1] == row])
                column_standout = np.median([k[3] for k in found])
                length = (index - begin + 1) * DTMF_WINDOW / 2
                rows_seen = " ".join(f"{DTMF_LOW[r]}x{seen.count(r)}" for r in sorted(set(seen)))
                print(f"  {starts[begin] / rate:6.3f} s {length:6.3f} s  {DTMF_KEYS[row][keys[begin][0]]:>3}  "
                      f"{DTMF_HIGH[keys[begin][0]]:6} {DTMF_LOW[row]:6}  {row_standout:12.1f}  {column_standout:15.1f}"
                      f"                 {rows_seen}")
            begin = None
        if begin is None and column is not None:
            begin = index


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("files", nargs="+", help="audio files (ogg, wav, flac)")
    parser.add_argument("--threshold", type=float, default=30, help="dB below the loudest window that still counts")
    parser.add_argument("--peaks", type=int, default=3, help="frequencies per tone")
    parser.add_argument("--floor", type=float, default=-20, help="dB below the strongest frequency that still counts")
    parser.add_argument("--dtmf", action="store_true", help="report DTMF keys (Goertzel at the 8 DTMF frequencies)")
    args = parser.parse_args()
    for path in args.files:
        if args.dtmf:
            analyze_dtmf(path, args.threshold)
        else:
            analyze(path, args.threshold, args.peaks, args.floor)


if __name__ == "__main__":
    main()

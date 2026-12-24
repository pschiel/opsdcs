r"""Record the default speaker's loopback and print level and spectral peaks.

    uv run --no-project --with soundcard --with numpy \
      python "$OPSDCS_ROOT/skills/dcs-sound/scripts/listen.py" --seconds 3 --label idle \
      --expect 220,330,550

The loopback taps the Windows mix before the endpoint volume, so it records at
any speaker volume, including 0. --expect lists test-tone frequencies; the
script reports which of them appear, scaled by one common pitch factor (DCS
pitches engine sources with RPM). --save writes the capture to a WAV file.
"""

import argparse
import json
import wave

import numpy as np
import soundcard as sc


def loopback_for(speaker):
    for mic in sc.all_microphones(include_loopback=True):
        if mic.isloopback and mic.id == speaker.id:
            return mic
    raise RuntimeError(f"No WASAPI loopback device for default speaker: {speaker.name}")


def peaks(mono, rate, low, high, count, spacing):
    spectrum = np.abs(np.fft.rfft(mono * np.hanning(len(mono))))
    freqs = np.fft.rfftfreq(len(mono), 1 / rate)
    band = (freqs >= low) & (freqs <= high)
    spectrum, freqs = spectrum[band], freqs[band]
    total = float(spectrum.sum())
    found = []
    if total <= 0:
        return found
    for i in np.argsort(spectrum)[::-1]:
        if spectrum[i] / total < 1e-4:
            break
        if all(abs(freqs[i] - f) > spacing for f, _ in found):
            found.append((float(freqs[i]), float(spectrum[i]) / total * 100))
        if len(found) == count:
            break
    return found


def match_expected(found, expected, tolerance):
    """Find the pitch factor that explains the most expected tones among the peaks."""
    best = (0, 1.0, {})
    for f_peak, _ in found:
        for f_exp in expected:
            factor = f_peak / f_exp
            hits = {}
            for f in expected:
                target = f * factor
                near = [p for p, _ in found if abs(p - target) <= tolerance * target]
                if near:
                    hits[f] = min(near, key=lambda p: abs(p - target))
            if len(hits) > best[0]:
                best = (len(hits), factor, hits)
    return best


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--seconds", type=float, default=3.0)
    parser.add_argument("--label", default="")
    parser.add_argument("--top", type=int, default=8, help="number of spectral peaks to list")
    parser.add_argument("--min-hz", type=float, default=60.0)
    parser.add_argument("--max-hz", type=float, default=20000.0)
    parser.add_argument("--spacing", type=float, default=15.0, help="minimum distance between listed peaks, Hz")
    parser.add_argument("--expect", default="", help="comma-separated test-tone frequencies, Hz")
    parser.add_argument("--tolerance", type=float, default=0.01, help="relative frequency tolerance for --expect")
    parser.add_argument("--save", help="write the capture to this WAV file")
    parser.add_argument("--json", action="store_true", help="print one JSON object instead of text")
    args = parser.parse_args()

    rate = 48000
    speaker = sc.default_speaker()
    with loopback_for(speaker).recorder(samplerate=rate) as recorder:
        data = recorder.record(numframes=int(rate * args.seconds))
    mono = data.mean(axis=1)
    rms = float(np.sqrt(np.mean(mono ** 2)))
    found = peaks(mono, rate, args.min_hz, args.max_hz, max(args.top, 20), args.spacing)

    result = {"label": args.label, "speaker": speaker.name, "rms": round(rms, 5),
              "peaks": [[round(f, 1), round(s, 2)] for f, s in found[:args.top]]}
    if args.expect:
        expected = [float(x) for x in args.expect.split(",") if x.strip()]
        count, factor, hits = match_expected(found, expected, args.tolerance)
        result["expect"] = {"factor": round(factor, 3) if count else None,
                            "present": {str(int(f)): round(p, 1) for f, p in sorted(hits.items())},
                            "missing": [int(f) for f in expected if f not in hits]}
    if args.save:
        samples = (np.clip(data, -1.0, 1.0) * 32767).astype("<i2")
        with wave.open(args.save, "wb") as out:
            out.setnchannels(samples.shape[1])
            out.setsampwidth(2)
            out.setframerate(rate)
            out.writeframes(samples.tobytes())
        result["saved"] = args.save

    if args.json:
        print(json.dumps(result))
        return
    head = f"{args.label + ': ' if args.label else ''}rms={result['rms']:.5f}"
    print(head + "  peaks: " + ", ".join(f"{f:.1f} Hz ({s:.2f}%)" for f, s in result["peaks"]))
    if "expect" in result:
        e = result["expect"]
        present = ", ".join(f"{k}->{v}" for k, v in e["present"].items()) or "none"
        print(f"  expect: factor={e['factor']} present: {present} missing: {e['missing']}")
    if args.save:
        print(f"  saved {args.save}")


if __name__ == "__main__":
    main()

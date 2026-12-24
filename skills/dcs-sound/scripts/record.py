r"""Record DCS VFS waves to same-key WAVs or Oggs for a resource mod.

Run from DCS's main menu, with the target sound mod disabled during recording:
    uv run --no-project --with soundcard --with imageio-ffmpeg --with mutagen \
      python "$OPSDCS_ROOT/skills/dcs-sound/scripts/record.py" \
      --pattern 'Aircrafts/F-16/*' \
      --mod "$USERPROFILE/Saved Games/DCS/Mods/resource/f16-sounds" \
      --plugin-name 'F16 Sounds by ops' --format ogg --ogg-quality -1

The mod supplies only wave files: stock .sdef settings remain in effect.
--pattern only finds sounds listed in Doc/Sounds/sdef_and_wave_list.txt, which
leaves out the plaintext sounds of many modules (copy those files directly).
The default format is uncompressed WAV; --format ogg accepts --ogg-quality.
Existing audio and entry.lua are never overwritten. Repeat to resume.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from fnmatch import fnmatchcase
import json
import os
from pathlib import Path
import re
import subprocess
import time
import urllib.request
import wave

import numpy as np
import soundcard as sc


API = "http://127.0.0.1:31491"
STOCK_LIST = Path(os.environ["DCS_GAME_ROOT"]) / "Doc/Sounds/sdef_and_wave_list.txt"


def api(path, payload=None):
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    request = urllib.request.Request(
        API + path,
        data=data,
        headers={"Content-Type": "application/json"} if data else {},
    )
    with urllib.request.urlopen(request, timeout=15) as response:
        return json.load(response)


def select_waves(patterns):
    """Return matching .sdef keys, distinct wave keys, and definitions without waves."""
    lines = STOCK_LIST.read_text(encoding="utf-8", errors="replace").splitlines()
    entries = []
    for index, original in enumerate(lines):
        key = original.strip().removesuffix(".sdef")
        if not original.strip().endswith(".sdef") or original[:1].isspace():
            continue
        if not any(fnmatchcase(key.casefold(), pattern.casefold()) for pattern in patterns):
            continue
        waves = []
        for following in lines[index + 1:]:
            if following and not following[0].isspace():
                break
            path = following.strip()
            if path.startswith("Effects/"):
                waves.append(path)
        entries.append((key, waves))
    selected = list(dict.fromkeys(path for _, waves in entries for path in waves))
    return entries, selected


def wave_info(keys):
    info = {}
    for index in range(0, len(keys), 24):
        batch = keys[index:index + 24]
        lua = (
            'local sound=require("sound");local keys={'
            + ",".join(json.dumps(k) for k in batch)
            + '};local result={};for i,key in ipairs(keys) do '
            + 'result[i]=sound.getWaveInfo(key) or false end;return result'
        )
        values = api("/lua", {"env": "gui", "code": lua})
        if not isinstance(values, list) or len(values) != len(batch):
            raise RuntimeError(f"Unexpected getWaveInfo result: {values!r}")
        info.update(zip(batch, values))
    return info


def playable_wave(path):
    lua = "require('sound').playSound(" + json.dumps(path) + ");return true"
    if api("/lua", {"env": "gui", "code": lua}) is not True:
        raise RuntimeError(f"Could not start DCS GUI playback: {path}")


def capture(recorder, key, frames, rate, channels):
    """Capture extra time on both sides and select the strongest exact-length window."""
    lead = 0.40
    tail = 0.38
    # Warm up the stream before the timing window; this makes read startup
    # latency independent of the first playback request.
    recorder.record(numframes=int(rate * 0.12))

    def trigger():
        time.sleep(lead)
        playable_wave(key)

    with ThreadPoolExecutor(max_workers=1) as executor:
        playback = executor.submit(trigger)
        recorded = recorder.record(numframes=frames + int((lead + tail) * rate))
        playback.result()

    # The API request and the loopback stream have different scheduling delays.
    # Look for the highest-energy window of precisely WaveInfo.frames near the
    # request, rather than leaving capture-only silence at either end.
    recorded = np.asarray(recorded, dtype=np.float64)
    envelope = np.mean(recorded * recorded, axis=1)
    integral = np.concatenate(([0.0], np.cumsum(envelope)))
    max_start = len(recorded) - frames
    low = max(0, min(max_start, int((lead - 0.23) * rate)))
    high = max(low, min(max_start, int((lead + 0.22) * rate)))
    stride = max(1, int(rate * 0.002))
    candidates = np.arange(low, high + 1, stride)
    start = int(candidates[np.argmax(integral[candidates + frames] - integral[candidates])])
    selected = recorded[start:start + frames]
    if channels == 1:
        selected = np.mean(selected, axis=1, keepdims=True)
    elif channels != 2:
        raise ValueError(f"Unsupported source channel count: {channels}")
    peak = float(np.max(np.abs(selected)))
    rms = float(np.sqrt(np.mean(selected * selected)))
    samples = (np.clip(selected, -1.0, 1.0) * 32767).astype("<i2")
    return samples, peak, rms, start / rate


def write_wav(path, samples, rate):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as output:
        output.setnchannels(samples.shape[1])
        output.setsampwidth(2)
        output.setframerate(rate)
        output.writeframes(samples.tobytes())


def write_ogg(path, samples, rate, quality, bitrate):
    import imageio_ffmpeg

    path.parent.mkdir(parents=True, exist_ok=True)
    settings = ["-q:a", str(quality)] if bitrate is None else ["-b:a", bitrate]
    cmd = [
        imageio_ffmpeg.get_ffmpeg_exe(), "-hide_banner", "-loglevel", "error",
        "-f", "s16le", "-ar", str(rate), "-ac", str(samples.shape[1]),
        "-i", "pipe:0", "-c:a", "libvorbis", *settings, "-y", str(path),
    ]
    result = subprocess.run(cmd, input=samples.tobytes(), capture_output=True)
    if result.returncode:
        path.unlink(missing_ok=True)
        raise RuntimeError(f"Vorbis encoding failed: {result.stderr.decode(errors='replace')}")


def existing_audio_matches(path, info):
    if path.suffix.lower() == ".ogg":
        from mutagen.oggvorbis import OggVorbis

        try:
            ogg = OggVorbis(path).info
            return (abs(ogg.length - info["length"]) <= 1 / info["samplerate"] and
                    ogg.sample_rate == info["samplerate"] and ogg.channels == info["channels"])
        except (OSError, ValueError):
            return False
    try:
        with wave.open(str(path), "rb") as existing:
            return (existing.getnframes() == info["frames"] and
                    existing.getframerate() == info["samplerate"] and
                    existing.getnchannels() == info["channels"])
    except (OSError, EOFError, wave.Error):
        return False


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--pattern", action="append", required=True, help="Glob for sdef keys, without .sdef; repeatable")
    parser.add_argument("--mod", type=Path, required=True, help="Destination resource mod directory")
    parser.add_argument("--plugin-name", default="F16 Sounds by ops")
    parser.add_argument("--max-waves", type=int, default=0, help="Capture at most N new audio files this run; 0 = all")
    parser.add_argument("--format", choices=("wav", "ogg"), default="wav", help="Output codec; default: raw WAV")
    encoding = parser.add_mutually_exclusive_group()
    encoding.add_argument("--ogg-quality", type=float, help="Vorbis VBR quality (-1 to 10)")
    encoding.add_argument("--ogg-bitrate", help="Vorbis bitrate, e.g. 64k for stereo or 32k for mono")
    parser.add_argument("--list", action="store_true", help="List matches and durations without creating the mod")
    args = parser.parse_args()
    if args.ogg_quality is not None and not -1 <= args.ogg_quality <= 10:
        parser.error("--ogg-quality must be between -1 and 10")
    if args.format == "wav" and (args.ogg_quality is not None or args.ogg_bitrate is not None):
        parser.error("Ogg settings require --format ogg")

    ui = api("/ui/state")
    if ui.get("screen") != "main-menu":
        raise RuntimeError(f"DCS must be at the main menu for isolated GUI playback: {ui.get('screen')}")
    entries, keys = select_waves(args.pattern)
    if not entries:
        raise RuntimeError(f"No .sdef keys matched {args.pattern!r} in {STOCK_LIST}")
    info = wave_info(keys)
    available = [(key, data) for key, data in info.items() if data]
    missing = [key for key, data in info.items() if not data]
    print(f"Matched {len(entries)} .sdefs and {len(keys)} distinct wave keys; {len(available)} resolvable", flush=True)
    print(f"Recorded length at real-time playback speed: {sum(i['length'] for _, i in available) / 60:.1f} minutes", flush=True)
    if missing:
        print("Unresolved stock wave keys:", *missing, sep="\n  ", flush=True)
    if args.list:
        return

    entry = args.mod / "entry.lua"
    if not entry.exists():
        args.mod.mkdir(parents=True, exist_ok=True)
        entry.write_text(
            f"declare_plugin({json.dumps(args.plugin_name)}, {{\n"
            "    installed = true,\n"
            "    dirName = current_mod_path,\n"
            f"    displayName = {json.dumps(args.plugin_name)},\n"
            "    state = \"installed\",\n"
            "})\n"
            "plugin_done()\n",
            encoding="utf-8",
        )
    metadata = args.mod / "stock-waves.csv"
    known = set()
    if metadata.exists():
        with metadata.open(encoding="utf-8", newline="") as old:
            known = {row["vfs_wave_key"] for row in csv.DictReader(old)}
    with metadata.open("a", encoding="utf-8", newline="") as out:
        if not known:
            writer = csv.writer(out)
            writer.writerow(["vfs_wave_key", "seconds", "samplerate", "frames", "channels"])
        writer = csv.writer(out)
        for key, data in info.items():
            if key not in known:
                writer.writerow([key, data["length"], data["samplerate"], data["frames"], data["channels"]] if data else [key, "unresolved", "", "", ""])

    speaker = sc.default_speaker()
    microphone = next((m for m in sc.all_microphones(include_loopback=True)
                       if m.isloopback and m.id == speaker.id), None)
    if microphone is None:
        raise RuntimeError(f"No WASAPI loopback device for default speaker: {speaker.name}")
    print(f"Recording speaker loopback: {speaker.name}", flush=True)
    captured = 0
    for index, (key, data) in enumerate(available, 1):
        output = args.mod / "Sounds" / (key + "." + args.format)
        other = args.mod / "Sounds" / (key + (".ogg" if args.format == "wav" else ".wav"))
        if output.exists():
            if existing_audio_matches(output, data):
                print(f"[{index}/{len(available)}] SKIP existing {key}", flush=True)
            else:
                print(f"[{index}/{len(available)}] KEEP differing audio: {output}", flush=True)
            continue
        if other.exists():
            print(f"[{index}/{len(available)}] SKIP other format to avoid duplicate: {other}", flush=True)
            continue
        rate = data["samplerate"]
        with microphone.recorder(samplerate=rate, channels=[0, 1]) as recorder:
            samples, peak, rms, trim = capture(recorder, key, data["frames"], rate, data["channels"])
        if args.format == "wav":
            write_wav(output, samples, rate)
        else:
            bitrate = args.ogg_bitrate or ("32k" if data["channels"] == 1 else "64k")
            write_ogg(output, samples, rate, args.ogg_quality, bitrate if args.ogg_quality is None else None)
        captured += 1
        print(f"[{index}/{len(available)}] {key}: {data['length']:.3f}s peak={peak:.4f} rms={rms:.5f} trim={trim:.3f}s", flush=True)
        if args.max_waves and captured >= args.max_waves:
            break
    print(f"Captured {captured} new {args.format.upper()}(s) in {args.mod}", flush=True)


if __name__ == "__main__":
    main()

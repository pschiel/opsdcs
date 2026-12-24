"""Generate the Debug Mod sound effects (mono 16-bit PCM WAV, 22050 Hz).

Run with system Python from the repository root:
    python Mods/aircraft/debug-mod/Sounds/Sources/build_debug_sounds.py

Overwrites Sounds/Effects/DebugMod/*.wav:
- Front*: front-panel click samples (Cockpit/Scripts/sounds_init.lua).
- Sounder*: sine test tones for the sounder probe
  (Sounders/Aircraft/Planes/DebugMod.lua) and skills/dcs-sound/scripts/listen.py.
  Each holds a whole number of cycles, so playSourceLooped repeats it without
  a click. 0.1 s fits every multiple of 10 Hz.
"""

from io import BytesIO
import math
from pathlib import Path
import struct
import wave


SAMPLE_RATE = 22050
OUTPUT = Path(__file__).resolve().parent.parent / "Effects" / "DebugMod"
# name: (duration s, start Hz, end Hz)
CLICKS = {
    "FrontPushPress": (0.065, 760, 420),
    "FrontPushRelease": (0.050, 560, 350),
    "FrontToggle": (0.085, 620, 310),
    "FrontRotary": (0.040, 940, 580),
}
# name: (frequency Hz, duration s)
TONES = {
    "SounderAlive": (220, 0.1),
    "SounderThrust2": (330, 0.1),
    "SounderThrust": (440, 0.1),
    "SounderAPU": (550, 0.1),
    "SounderTurbine2": (660, 0.1),
    "SounderCore": (770, 0.1),
    "SounderTurbine": (880, 0.1),
    # Also the playSourceOnce cockpitDestroy marker: long enough to record.
    "SounderFan": (990, 1.0),
    "SounderFlame": (1100, 0.1),
}
TONE_AMPLITUDE = 11000


def wav(samples):
    output = BytesIO()
    with wave.open(output, "wb") as audio:
        audio.setnchannels(1)
        audio.setsampwidth(2)
        audio.setframerate(SAMPLE_RATE)
        audio.writeframes(struct.pack(f"<{len(samples)}h", *samples))
    return output.getvalue()


def make_click(duration, start_hz, end_hz):
    samples = []
    phase = 0.0
    noise = 0xA76589C3
    count = round(SAMPLE_RATE * duration)
    for i in range(count):
        progress = i / count
        frequency = start_hz + (end_hz - start_hz) * progress
        phase += 2 * math.pi * frequency / SAMPLE_RATE
        noise = (1664525 * noise + 1013904223) & 0xFFFFFFFF
        grit = (noise / 0xFFFFFFFF) * 2 - 1
        envelope = min(1.0, i / (0.002 * SAMPLE_RATE)) * math.exp(-7 * progress)
        sample = envelope * (0.7 * math.sin(phase) + 0.3 * grit)
        samples.append(round(11500 * sample))
    return wav(samples)


def make_tone(frequency, duration):
    count = round(SAMPLE_RATE * duration)
    cycles = frequency * count / SAMPLE_RATE
    if abs(cycles - round(cycles)) > 1e-9:
        raise ValueError(f"{frequency} Hz does not loop in {count} samples")
    return wav([round(TONE_AMPLITUDE * math.sin(2 * math.pi * frequency * i / SAMPLE_RATE))
                for i in range(count)])


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, settings in CLICKS.items():
        (OUTPUT / f"{name}.wav").write_bytes(make_click(*settings))
    for name, settings in TONES.items():
        (OUTPUT / f"{name}.wav").write_bytes(make_tone(*settings))


if __name__ == "__main__":
    main()

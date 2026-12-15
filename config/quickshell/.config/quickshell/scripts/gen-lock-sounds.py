#!/usr/bin/env python3
"""Genera los WAV mecánicos del lock screen de Quickshell.

Los assets se commitean al repo; este script existe para poder regenerarlos o
retocarlos sin depender de samples externos. Salida: assets/sounds/*.wav
(mono, 44.1 kHz, 16 bit).

Uso:
    python3 gen-lock-sounds.py [directorio_salida]
"""

from __future__ import annotations

import math
import os
import random
import struct
import sys
import wave

RATE = 44100
OUT_DIR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds"
)

random.seed(0xA71C)


def clamp(x: float) -> float:
    return max(-1.0, min(1.0, x))


def fade(samples: list[float], fade_in: float = 0.004, fade_out: float = 0.02) -> list[float]:
    n = len(samples)
    fi = max(1, int(fade_in * RATE))
    fo = max(1, int(fade_out * RATE))
    for i in range(min(fi, n)):
        samples[i] *= i / fi
    for i in range(min(fo, n)):
        samples[n - 1 - i] *= i / fo
    return samples


def normalize(samples: list[float], peak: float = 0.82) -> list[float]:
    m = max((abs(s) for s in samples), default=0.0)
    if m <= 0:
        return samples
    gain = peak / m
    return [s * gain for s in samples]


def write(name: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        frames = b"".join(
            struct.pack("<h", int(clamp(s) * 32767)) for s in samples
        )
        w.writeframes(frames)
    print(f"  {path}  ({len(samples) / RATE:.2f}s)")


def noise(n: int) -> list[float]:
    return [random.uniform(-1.0, 1.0) for _ in range(n)]


def lowpass(samples: list[float], alpha: float) -> list[float]:
    out: list[float] = []
    prev = 0.0
    for s in samples:
        prev += alpha * (s - prev)
        out.append(prev)
    return out


def tone(freq: float, seconds: float, amp: float = 1.0, kind: str = "sine") -> list[float]:
    n = int(seconds * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        phase = 2.0 * math.pi * freq * t
        if kind == "square":
            v = 1.0 if math.sin(phase) >= 0 else -1.0
        elif kind == "saw":
            v = 2.0 * ((freq * t) % 1.0) - 1.0
        else:
            v = math.sin(phase)
        out.append(v * amp)
    return out


def sweep(f0: float, f1: float, seconds: float, amp: float = 0.5) -> list[float]:
    n = int(seconds * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        u = i / max(1, n - 1)
        f = f0 + (f1 - f0) * u
        phase += 2.0 * math.pi * f / RATE
        # Un pelín de segundo armónico: lectura más "servo".
        out.append(amp * (math.sin(phase) + 0.25 * math.sin(2.0 * phase)))
    return out


def mix_into(dst: list[float], src: list[float], at: float, gain: float = 1.0) -> None:
    start = int(at * RATE)
    need = start + len(src) - len(dst)
    if need > 0:
        dst.extend([0.0] * need)
    for i, s in enumerate(src):
        dst[start + i] += s * gain


def thump(seconds: float = 0.22, freq: float = 62.0, amp: float = 0.9) -> list[float]:
    n = int(seconds * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * 26.0)
        # Caída de frecuencia: golpe seco, no un tono.
        f = freq * (1.0 + 0.9 * math.exp(-t * 30.0))
        out.append(amp * env * math.sin(2.0 * math.pi * f * t))
    return out


def click(seconds: float = 0.045, amp: float = 0.9) -> list[float]:
    n = int(seconds * RATE)
    raw = noise(n)
    raw = lowpass(raw, 0.55)
    out = []
    for i, s in enumerate(raw):
        t = i / RATE
        env = math.exp(-t * 150.0)
        ping = 0.45 * math.sin(2.0 * math.pi * 1900.0 * t) * math.exp(-t * 90.0)
        out.append(amp * (s * env + ping))
    return out


# ---------------------------------------------------------------------------
# key.wav — trinquete corto
# ---------------------------------------------------------------------------
key = click()
key = fade(normalize(key, 0.55), 0.001, 0.01)
write("key", key)

# ---------------------------------------------------------------------------
# arm.wav — cerrojo + servo ascendente
# ---------------------------------------------------------------------------
arm: list[float] = [0.0] * int(0.95 * RATE)
mix_into(arm, thump(0.28, 58.0, 0.95), 0.00)
mix_into(arm, click(0.05, 0.45), 0.11)
mix_into(arm, click(0.05, 0.35), 0.24)
mix_into(arm, sweep(150.0, 330.0, 0.62, 0.20), 0.18)
mix_into(arm, thump(0.20, 74.0, 0.45), 0.42)
write("arm", fade(normalize(arm, 0.80), 0.002, 0.06))

# ---------------------------------------------------------------------------
# error.wav — zumbido grave de negación
# ---------------------------------------------------------------------------
n = int(0.62 * RATE)
error: list[float] = []
for i in range(n):
    t = i / RATE
    env = math.exp(-t * 3.1)
    mod = 0.72 + 0.28 * math.sin(2.0 * math.pi * 11.0 * t)
    v = 0.55 * math.sin(2.0 * math.pi * 104.0 * t)
    v += 0.35 * math.sin(2.0 * math.pi * 92.0 * t)
    v += 0.10 * (1.0 if math.sin(2.0 * math.pi * 52.0 * t) >= 0 else -1.0)
    error.append(env * mod * v)
write("error", fade(normalize(error, 0.72), 0.004, 0.08))

# ---------------------------------------------------------------------------
# open.wav — pernos + servo + campana
# ---------------------------------------------------------------------------
opening: list[float] = [0.0] * int(1.85 * RATE)
for k, at in enumerate((0.0, 0.09, 0.18, 0.27)):
    mix_into(opening, thump(0.22, 55.0 + k * 4.0, 0.75), at)
mix_into(opening, click(0.05, 0.40), 0.34)
mix_into(opening, sweep(110.0, 520.0, 1.10, 0.24), 0.30)
# Acorde final: la puerta queda abierta y entra la luz.
for at, f, a in ((1.18, 523.25, 0.20), (1.18, 783.99, 0.16), (1.24, 1046.50, 0.12)):
    bell = tone(f, 0.55, a)
    for i in range(len(bell)):
        bell[i] *= math.exp(-(i / RATE) * 4.2)
    mix_into(opening, bell, at)
write("open", fade(normalize(opening, 0.80), 0.002, 0.12))

print("Listo.")

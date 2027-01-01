#!/usr/bin/env python3
"""Generate bespoke muffled heavy footstep SFX (mono 16-bit 22050Hz PCM WAV) for Thanatos (Boss 3)."""

import math
import os
import random
import struct
import wave

SR = 22050
TWO_PI = math.pi * 2.0
OUT_DIR = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx")
)


class BiquadBPF:
    """Simple bandpass resonator (Direct Form I)."""

    def __init__(self):
        self.x1 = self.x2 = 0.0
        self.y1 = self.y2 = 0.0
        self.b0 = 1.0
        self.b1 = self.b2 = 0.0
        self.a1 = self.a2 = 0.0

    def set_bpf(self, freq, q):
        f = max(30.0, min(SR * 0.45, freq))
        w0 = TWO_PI * f / SR
        sin_w = math.sin(w0)
        cos_w = math.cos(w0)
        alpha = sin_w / max(0.35, 2.0 * q)
        a0 = 1.0 + alpha
        self.b0 = alpha / a0
        self.b1 = 0.0
        self.b2 = -alpha / a0
        self.a1 = (-2.0 * cos_w) / a0
        self.a2 = (1.0 - alpha) / a0

    def process(self, x):
        y = self.b0 * x + self.b1 * self.x1 + self.b2 * self.x2 - self.a1 * self.y1 - self.a2 * self.y2
        self.x2, self.x1 = self.x1, x
        self.y2, self.y1 = self.y1, y
        return y


class OnePoleLPF:
    def __init__(self):
        self.y = 0.0

    def process(self, x, cutoff):
        f = max(20.0, min(SR * 0.45, cutoff))
        rc = 1.0 / (TWO_PI * f)
        dt = 1.0 / SR
        a = dt / (rc + dt)
        self.y += a * (x - self.y)
        return self.y


def finalize_and_write(filename, samples, fade_in_ms=6.0, fade_out_ms=95.0, target_peak=0.62):
    n = len(samples)
    mean = sum(samples) / max(1, n)
    out = [s - mean for s in samples]
    out = [math.tanh(s * 1.12) for s in out]

    fi = min(n, max(1, int(SR * fade_in_ms / 1000.0)))
    fo = min(n, max(1, int(SR * fade_out_ms / 1000.0)))
    for i in range(fi):
        out[i] *= i / float(fi)
    for i in range(fo):
        u = i / float(fo)
        out[n - 1 - i] *= u * u

    peak = max(abs(s) for s in out) or 1.0
    scale = target_peak / peak
    out = [s * scale for s in out]
    rms = math.sqrt(sum(s * s for s in out) / max(1, n))

    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    pcm = struct.pack("<" + "h" * n, *[max(-32767, min(32767, int(round(s * 32767.0)))) for s in out])
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm)

    print(f"[SFX] {filename}: {n / SR:.2f}s ({n}f) peak={max(abs(s) for s in out):.3f} rms={rms:.3f} bytes={os.path.getsize(path)}")
    assert rms > 0.03, f"{filename} too quiet: rms={rms:.4f}"


def gen_reaper_step():
    """Deep, muffled heavy stone-bearing footstep with soft flagstone dust scuff and faint hollow crypt resonance."""
    rng = random.Random(3041)
    dur = 0.26
    n = int(SR * dur)
    samples = [0.0] * n

    sub_lpf = OnePoleLPF()
    dust_lpf = OnePoleLPF()
    crypt_bpf = BiquadBPF()
    crypt_bpf.set_bpf(185.0, 3.5)

    phase = 0.0
    for i in range(n):
        t = i / float(SR)

        # Layer 1: Sub-thump weight (76 Hz -> 36 Hz over 145 ms, gentle 145 Hz LPF)
        p_u = min(1.0, t / 0.145)
        freq = 76.0 + (36.0 - 76.0) * (1.0 - (1.0 - p_u) * (1.0 - p_u))
        phase += TWO_PI * freq / SR
        sub_att = min(1.0, t / 0.010)
        sub_env = sub_att * math.exp(-t / 0.068)
        sub_raw = math.sin(phase) * sub_env * 0.92
        sub = sub_lpf.process(sub_raw, 145.0)

        # Layer 2: Muffled flagstone dust/scuff (white noise through 260 Hz -> 130 Hz LPF)
        dust_u = min(1.0, t / 0.16)
        dust_cut = 260.0 + (130.0 - 260.0) * dust_u
        dust_att = min(1.0, t / 0.008)
        dust_env = dust_att * math.exp(-t / 0.095)
        noise = rng.uniform(-1.0, 1.0)
        dust = dust_lpf.process(noise, dust_cut) * dust_env * 0.24

        # Layer 3: Subtle hollow crypt/bone resonance (BPF ~185 Hz, Q=3.5)
        res_att = min(1.0, t / 0.007)
        res_env = res_att * math.exp(-t / 0.110)
        crypt = crypt_bpf.process(noise * 0.55 + sub_raw * 0.35) * res_env * 0.10

        samples[i] = sub + dust + crypt

    finalize_and_write("reaper_step.wav", samples, fade_in_ms=6.0, fade_out_ms=95.0, target_peak=0.62)


if __name__ == "__main__":
    gen_reaper_step()

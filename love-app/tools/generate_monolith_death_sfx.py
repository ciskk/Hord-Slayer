#!/usr/bin/env python3
"""Generate 3 bespoke mono 16-bit 22050Hz PCM WAV SFX for Boss 3 (Ignis Lithos / Monolith) 4-act death."""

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


class OnePoleHPF:
    def __init__(self):
        self.prev_x = 0.0
        self.prev_y = 0.0

    def process(self, x, cutoff):
        f = max(20.0, min(SR * 0.45, cutoff))
        rc = 1.0 / (TWO_PI * f)
        dt = 1.0 / SR
        a = rc / (rc + dt)
        y = a * (self.prev_y + x - self.prev_x)
        self.prev_x = x
        self.prev_y = y
        return y


def smoothstep(t):
    u = max(0.0, min(1.0, t))
    return u * u * (3.0 - 2.0 * u)


def finalize_and_write(filename, samples, fade_in_ms=4.0, fade_out_ms=90.0, target_peak=0.85):
    n = len(samples)
    mean = sum(samples) / max(1, n)
    out = [s - mean for s in samples]
    out = [math.tanh(s * 1.18) for s in out]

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
    assert rms > 0.04, f"{filename} too quiet: rms={rms:.4f}"


def gen_monolith_chain_snap():
    """Gold diamond chains pulling taut, snapping sharply, then scattering bronze links & plumb weights onto basalt."""
    rng = random.Random(201)
    dur = 1.15
    n = int(SR * dur)
    samples = [0.0] * n

    tension_bpf = BiquadBPF()
    snap_bpf = BiquadBPF()
    snap_bpf.set_bpf(2450.0, 2.2)
    hpf = OnePoleHPF()
    sub_lpf = OnePoleLPF()

    # Inharmonic aged-gold / bronze link ring partials
    ring_partials = [
        (540.0,  0.48, 5.2),
        (892.0,  0.38, 6.4),
        (1345.0, 0.30, 8.2),
        (2180.0, 0.24, 11.5),
        (3310.0, 0.16, 15.0),
    ]
    clinks = [
        (0.24, 0.62, 1.00),
        (0.31, 0.44, 1.24),
        (0.39, 0.56, 0.86),
        (0.47, 0.38, 1.42),
        (0.56, 0.48, 0.94),
        (0.68, 0.32, 1.18),
        (0.81, 0.24, 1.32),
        (0.95, 0.16, 1.08),
    ]
    plumbs = [
        (0.36, 0.72, 148.0),
        (0.52, 0.52, 132.0),
    ]

    ten_phase = 0.0
    for i in range(n):
        t = i / SR
        n_raw = rng.uniform(-1.0, 1.0)
        s = 0.0

        # 0.00..0.17s: taut metallic wire groan rising in pitch
        if t < 0.18:
            u = t / 0.18
            f_ten = 280.0 + 920.0 * (u * u)
            ten_phase += TWO_PI * f_ten / SR
            env_t = smoothstep(u) * (1.0 - 0.12 * u)
            if i % 8 == 0:
                tension_bpf.set_bpf(f_ten * 1.4, 3.6)
            s += (0.34 * math.sin(ten_phase) + 0.16 * math.sin(ten_phase * 2.13) + 0.28 * tension_bpf.process(n_raw)) * env_t

        # 0.16s: violent snap transient + resonant bronze whip
        dt_snap = t - 0.16
        if dt_snap >= 0.0:
            crack = (snap_bpf.process(n_raw) * 1.85 + hpf.process(n_raw, 1800.0) * 0.65) * math.exp(-dt_snap * 36.0)
            whip_f = 920.0 * math.exp(-dt_snap * 6.5) + 210.0
            whip = math.sin(TWO_PI * whip_f * dt_snap) * math.exp(-dt_snap * 12.0)
            ring = 0.0
            for freq, amp, dec in ring_partials:
                ring += amp * math.sin(TWO_PI * freq * dt_snap) * math.exp(-dt_snap * dec)
            s += crack * 0.95 + whip * 0.42 + ring * 0.68

        # Staggered falling gold diamond links clinking on basalt
        for ct, camp, pitch in clinks:
            dc = t - ct
            if 0.0 <= dc < 0.28:
                c_val = (
                    0.50 * math.sin(TWO_PI * 1120.0 * pitch * dc) * math.exp(-dc * 26.0)
                    + 0.35 * math.sin(TWO_PI * 1890.0 * pitch * dc) * math.exp(-dc * 34.0)
                    + 0.22 * math.sin(TWO_PI * 2940.0 * pitch * dc) * math.exp(-dc * 44.0)
                )
                s += c_val * camp * 0.62

        # Twin heavy bicone plumb weights thudding onto stone
        for pt, pamp, pf in plumbs:
            dp = t - pt
            if 0.0 <= dp < 0.26:
                f_drop = pf * (0.65 + 0.55 * math.exp(-dp * 22.0))
                thud = math.sin(TWO_PI * f_drop * dp) * math.exp(-dp * 16.0)
                grit = sub_lpf.process(n_raw, 340.0) * math.exp(-dp * 28.0)
                s += (thud * 0.72 + grit * 0.45) * pamp

        samples[i] = s

    finalize_and_write("monolith_chain_snap.wav", samples, fade_in_ms=3.0, fade_out_ms=90.0, target_peak=0.85)


def gen_monolith_porcelain_crack():
    """Dry ivory porcelain fracture: matte ceramic stress tick, crisp split, and splinter ticks on cold stone."""
    rng = random.Random(202)
    dur = 0.95
    n = int(SR * dur)
    samples = [0.0] * n

    bp_a = BiquadBPF()
    bp_b = BiquadBPF()
    bp_a.set_bpf(2150.0, 5.5)
    bp_b.set_bpf(3780.0, 6.2)
    lpf = OnePoleLPF()

    # Porcelain shards: shorter/drier decay than glass, higher matte mid-high presence
    crack_modes = [
        (1640.0, 0.40, 28.0),
        (2380.0, 0.46, 34.0),
        (3120.0, 0.34, 42.0),
        (4390.0, 0.26, 52.0),
    ]
    splinters = [
        (0.00, 0.30, 1.28),   # initial hairline stress tick
        (0.09, 1.00, 1.00),   # primary fracture across eye slit
        (0.18, 0.54, 1.18),   # secondary cheek split
        (0.29, 0.46, 0.92),   # heavy mask half dropping
        (0.41, 0.34, 1.35),   # shard 1 bounce
        (0.51, 0.24, 1.52),   # shard 2 bounce
        (0.62, 0.16, 1.44),   # small chip settle
    ]

    for i in range(n):
        t = i / SR
        n_raw = rng.uniform(-1.0, 1.0)
        s = 0.0

        for st, samp, pitch in splinters:
            ds = t - st
            if 0.0 <= ds < 0.24:
                burst = (bp_a.process(n_raw) * 0.72 + bp_b.process(n_raw) * 0.58) * math.exp(-ds * 65.0)
                ceramic = 0.0
                for freq, amp, dec in crack_modes:
                    ceramic += amp * math.sin(TWO_PI * freq * pitch * ds) * math.exp(-ds * dec)
                knock = lpf.process(n_raw, 420.0) * math.exp(-ds * 32.0) * (0.52 if st == 0.29 else 0.18)
                # Slight hollow stone body behind primary crack
                hollow = 0.0
                if st == 0.09:
                    hollow = math.sin(TWO_PI * 290.0 * ds) * math.exp(-ds * 14.0) * 0.34
                s += (burst * 0.85 + ceramic * 0.72 + knock + hollow) * samp

        # Subtle lingering tension rasp right after fracture
        if 0.09 <= t < 0.52:
            u = (t - 0.09) / 0.43
            s += lpf.process(n_raw, 900.0 - 520.0 * u) * math.sin(u * math.pi) * 0.16

        samples[i] = s

    finalize_and_write("monolith_porcelain_crack.wav", samples, fade_in_ms=2.0, fade_out_ms=80.0, target_peak=0.85)


def gen_monolith_collapse_seal():
    """Heavy obsidian reliquary collapse slamming into basalt, slabs grinding shut, cooling mineral steam hiss."""
    rng = random.Random(203)
    dur = 2.10
    n = int(SR * dur)
    samples = [0.0] * n

    grind_bpf = BiquadBPF()
    steam_bpf = BiquadBPF()
    steam_lpf = OnePoleLPF()
    sub_lpf = OnePoleLPF()
    hpf = OnePoleHPF()

    sub_phase = 0.0
    seal_phase = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        n_raw = rng.uniform(-1.0, 1.0)
        s = 0.0

        # 0.00..0.48s: tectonic monolith slab impact (78 -> 27 Hz drop + basalt crunch)
        f_sub = 27.0 + 52.0 * math.exp(-t * 7.2) + 2.2 * math.sin(TWO_PI * 4.2 * t)
        sub_phase += TWO_PI * f_sub / SR
        env_hit = min(1.0, t / 0.012) * math.exp(-t * 3.1)
        sub_hit = (0.86 * math.sin(sub_phase) + 0.28 * math.sin(sub_phase * 1.98)) * env_hit
        crunch = sub_lpf.process(n_raw, 280.0 + 900.0 * math.exp(-t * 14.0)) * math.exp(-t * 6.5) * 0.78
        s += sub_hit * 0.92 + crunch * 0.72

        # Hollow obsidian bell overtone ringing briefly inside the cracked vault
        vault_ring = (
            0.30 * math.sin(TWO_PI * 108.0 * t) * math.exp(-t * 2.2)
            + 0.20 * math.sin(TWO_PI * 171.0 * t) * math.exp(-t * 3.0)
            + 0.14 * math.sin(TWO_PI * 268.0 * t) * math.exp(-t * 4.2)
        ) * min(1.0, t / 0.025)
        s += vault_ring * 0.56

        # 0.30..1.36s: stone fissure plates grinding back together
        if 0.26 <= t <= 1.48:
            ug = (t - 0.26) / 1.22
            env_g = smoothstep(ug / 0.18) * (1.0 - smoothstep((ug - 0.65) / 0.35))
            if i % 16 == 0:
                grind_bpf.set_bpf(135.0 + 95.0 * math.sin(TWO_PI * 2.1 * t), 1.9)
            grind = grind_bpf.process(n_raw) * 0.92 + sub_lpf.process(n_raw, 110.0) * 0.44
            s += grind * env_g * 0.68

        # 1.18s: final muffled locking thud as fissure seals around buried bust
        dt_seal = t - 1.18
        if 0.0 <= dt_seal < 0.45:
            f_seal = 32.0 + 36.0 * math.exp(-dt_seal * 11.0)
            seal_phase += TWO_PI * f_seal / SR
            env_seal = min(1.0, dt_seal / 0.015) * math.exp(-dt_seal * 5.8)
            s += (math.sin(seal_phase) * 0.80 + sub_lpf.process(n_raw, 180.0) * math.exp(-dt_seal * 10.0) * 0.50) * env_seal * 0.72

        # 0.38..2.08s: mineral cooling steam exhale sweeping down in frequency
        if t >= 0.34:
            us = (t - 0.34) / max(0.01, dur - 0.34)
            env_st = smoothstep(us / 0.14) * (1.0 - smoothstep((us - 0.28) / 0.72))
            if i % 16 == 0:
                steam_bpf.set_bpf(1450.0 - 940.0 * us, 1.35)
            hiss = steam_lpf.process(hpf.process(n_raw, 520.0), 2200.0 - 1500.0 * us)
            s += (steam_bpf.process(n_raw) * 0.55 + hiss * 0.48) * env_st * 0.44

        samples[i] = s

    finalize_and_write("monolith_collapse_seal.wav", samples, fade_in_ms=6.0, fade_out_ms=170.0, target_peak=0.85)


def main():
    gen_monolith_chain_snap()
    gen_monolith_porcelain_crack()
    gen_monolith_collapse_seal()
    print("[SFX] All 3 Monolith death WAVs generated and verified.")


if __name__ == "__main__":
    main()

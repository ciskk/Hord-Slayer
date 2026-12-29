#!/usr/bin/env python3
"""Generate 3 bespoke mono 16-bit 22050Hz PCM WAV SFX for Boss 5 (Apophis) 4-act death & sandstorm."""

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
    """Simple peaking/bandpass resonator (Direct Form I)."""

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


def lerp(a, b, t):
    return a + (b - a) * t


def finalize_and_write(filename, samples, fade_in_ms=5.0, fade_out_ms=80.0, target_peak=0.85):
    n = len(samples)
    # Remove DC offset
    mean = sum(samples) / max(1, n)
    out = [s - mean for s in samples]

    # Soft saturation glue before peak normalization
    out = [math.tanh(s * 1.15) for s in out]

    # Fade in & out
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

    peak_after = max(abs(s) for s in out)
    rms = math.sqrt(sum(s * s for s in out) / max(1, n))

    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    pcm = struct.pack("<" + "h" * n, *[max(-32767, min(32767, int(round(s * 32767.0)))) for s in out])
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm)

    print(f"[SFX] {filename}: {n / SR:.2f}s ({n}f) peak={peak_after:.3f} rms={rms:.3f} bytes={os.path.getsize(path)}")
    assert rms > 0.04, f"{filename} too quiet: rms={rms:.4f}"
    assert peak_after <= 0.92, f"{filename} clipping risk: peak={peak_after:.4f}"


def gen_worm_death_collapse():
    """Colossal skull impact on sandstone: sub-drop 92->34Hz, chitin/bone cracks, bounce at ~0.42s, sand tail."""
    rng = random.Random(501)
    dur = 1.50
    n = int(SR * dur)
    samples = [0.0] * n

    crack_events = [
        (0.005, 1.00, 920.0,  2.2, 42.0),
        (0.042, 0.78, 1380.0, 2.8, 52.0),
        (0.095, 0.85, 680.0,  1.9, 34.0),
        (0.155, 0.72, 1620.0, 3.1, 56.0),
        (0.220, 0.68, 840.0,  2.4, 38.0),
        (0.295, 0.60, 1210.0, 2.6, 44.0),
        (0.365, 0.54, 1780.0, 3.0, 50.0),
        (0.455, 0.50, 560.0,  2.0, 30.0),
    ]

    crack_bpf = BiquadBPF()
    grit_bpf = BiquadBPF()
    sand_hpf = OnePoleHPF()
    body_lpf = OnePoleLPF()
    sub_phase = 0.0
    bounce_phase = 0.0

    for i in range(n):
        t = i / SR
        n_raw = rng.uniform(-1.0, 1.0)

        # Primary colossal sub-bass slam 92 -> 34 Hz
        sub_f = 34.0 + 58.0 * math.exp(-t * 5.2)
        sub_phase += TWO_PI * sub_f / SR
        sub_env = min(1.0, t / 0.008) * math.exp(-t * 2.55)
        sub = (0.80 * math.sin(sub_phase) + 0.28 * math.sin(sub_phase * 1.98)) * sub_env

        # Secondary damped telluric bounce around t = 0.42s
        bt = t - 0.42
        bounce = 0.0
        if bt >= 0.0:
            bf = 32.0 + 38.0 * math.exp(-bt * 6.5)
            bounce_phase += TWO_PI * bf / SR
            b_env = min(1.0, bt / 0.014) * math.exp(-bt * 3.8)
            bounce = 0.58 * math.sin(bounce_phase) * b_env
            b_thud = body_lpf.process(n_raw, 210.0) * math.exp(-bt * 5.0) * 0.65
        else:
            b_thud = 0.0

        # Cascading chitin, bone & sandstone cracks (0.00..0.48s)
        crack_sum = 0.0
        for ct, amp, freq, q, dec in crack_events:
            dt = t - ct
            if 0.0 <= dt < 0.14:
                if i % 10 == 0 or dt < 0.002:
                    crack_bpf.set_bpf(freq + rng.uniform(-45.0, 45.0), q)
                crack_sum += amp * math.exp(-dt * dec)
        cracks = crack_bpf.process(n_raw * (0.28 + crack_sum * 1.65))

        # Granular sandstone scatter & settling sand tail
        if i % 16 == 0:
            grit_bpf.set_bpf(740.0 + 480.0 * math.exp(-t * 2.2) + 180.0 * math.sin(TWO_PI * 3.4 * t), 1.6)
        grit_env = math.exp(-t * 1.65) * (0.45 + 0.55 * min(1.0, t / 0.05))
        grit = grit_bpf.process(n_raw) * grit_env * 0.72

        sand_tail_env = math.exp(-max(0.0, t - 0.18) * 1.9) * min(1.0, t / 0.06)
        sand_tail = sand_hpf.process(n_raw, 1950.0) * sand_tail_env * 0.24

        # Deep ground crunch on impact
        impact_body = body_lpf.process(n_raw, 180.0 + 260.0 * math.exp(-t * 6.0)) * math.exp(-t * 3.6) * 0.78

        samples[i] = sub * 0.85 + bounce * 0.68 + b_thud + impact_body + cracks * 0.62 + grit + sand_tail

    finalize_and_write("worm_death_collapse.wav", samples, fade_in_ms=4.0, fade_out_ms=110.0, target_peak=0.85)


def gen_worm_death_sandstorm():
    """4.5s evolving haboob arc: rising sand gusts -> howling wall + 2 static snaps -> warm ash wind & embers."""
    rng = random.Random(502)
    dur = 4.50
    n = int(SR * dur)
    samples = [0.0] * n

    wind_bpf1 = BiquadBPF()
    wind_bpf2 = BiquadBPF()
    sand_bpf = BiquadBPF()
    sand_hpf = OnePoleHPF()
    sub_lpf = OnePoleLPF()
    ember_bpf = BiquadBPF()
    sub_phase = 0.0

    # Two brief dry static lightning snaps inside the wall peak (~1.75s, ~2.35s)
    static_times = [1.75, 2.35]
    # Subtle warm ember crackles during ash wind cooldown (2.95s..4.25s)
    ember_times = [2.98, 3.16, 3.31, 3.52, 3.74, 3.92, 4.11]

    for i in range(n):
        t = i / SR
        n_raw = rng.uniform(-1.0, 1.0)
        n_alt = rng.uniform(-1.0, 1.0)

        # Global macro envelope & dual resonant wind sweep
        if t < 1.20:
            u = smoothstep(t / 1.20)
            env = lerp(0.18, 0.82, u)
            f1_base = lerp(240.0, 680.0, u)
            f2_base = lerp(750.0, 1850.0, u)
            sand_mix = lerp(0.28, 0.82, u)
            sub_mix = lerp(0.14, 0.56, u)
            ash_mix = 0.0
        elif t < 2.85:
            u = (t - 1.20) / 1.65
            peak_arch = math.sin(u * math.pi)
            env = 0.82 + 0.24 * peak_arch
            f1_base = 680.0 + 110.0 * peak_arch + 65.0 * math.sin(TWO_PI * 1.15 * t)
            f2_base = 1850.0 + 220.0 * peak_arch + 140.0 * math.sin(TWO_PI * 0.82 * t + 0.9)
            sand_mix = 0.82 + 0.20 * peak_arch
            sub_mix = 0.56 + 0.34 * peak_arch
            ash_mix = smoothstep(max(0.0, (u - 0.55) / 0.45)) * 0.25
        else:
            u = smoothstep((t - 2.85) / 1.65)
            env = lerp(0.80, 0.08, u ** 1.15)
            f1_base = lerp(680.0, 210.0, u)
            f2_base = lerp(1600.0, 620.0, u)
            sand_mix = lerp(0.72, 0.12, u ** 1.1)
            sub_mix = lerp(0.48, 0.10, u)
            ash_mix = lerp(0.25, 0.88, min(1.0, u * 1.25)) * (1.0 - 0.55 * u)

        # Organic gusts LFOs
        gust1 = 0.68 + 0.32 * math.sin(TWO_PI * (0.95 + 0.22 * math.sin(TWO_PI * 0.21 * t)) * t + 0.4)
        gust2 = 0.64 + 0.36 * math.sin(TWO_PI * (1.58 + 0.30 * math.cos(TWO_PI * 0.17 * t)) * t + 1.7)
        lfo_f1 = 55.0 * math.sin(TWO_PI * 1.35 * t) + 38.0 * math.sin(TWO_PI * 0.54 * t + 1.1)
        lfo_f2 = 160.0 * math.sin(TWO_PI * 1.85 * t + 0.7) + 90.0 * math.cos(TWO_PI * 0.68 * t)

        if i % 16 == 0:
            wind_bpf1.set_bpf(f1_base + lfo_f1, 2.3 + 0.8 * ash_mix)
            wind_bpf2.set_bpf(f2_base + lfo_f2, 2.7)
            sand_bpf.set_bpf(2600.0 + 1800.0 * gust1 + 800.0 * math.sin(TWO_PI * 2.1 * t), 1.45)

        wind1 = wind_bpf1.process(n_raw) * gust1 * 1.15
        wind2 = wind_bpf2.process(n_alt) * gust2 * 0.80
        sand_hiss = (sand_bpf.process(n_raw) * 0.55 + sand_hpf.process(n_alt, 3100.0) * 0.35) * sand_mix * (0.55 + 0.45 * gust2)

        # Howling wall sub-pressure (48..88 Hz)
        sub_f = 48.0 + 40.0 * (0.5 + 0.5 * math.sin(TWO_PI * 0.48 * t - 0.6)) * sub_mix
        sub_phase += TWO_PI * sub_f / SR
        sub_rumble = (math.sin(sub_phase) * 0.45 + sub_lpf.process(n_raw, 130.0) * 0.85) * sub_mix * (0.72 + 0.28 * gust1)

        # Two dry static lightning snaps in peak wall
        static_sig = 0.0
        for st in static_times:
            dt = t - st
            if 0.0 <= dt < 0.075:
                s_env = math.exp(-dt * 52.0) * min(1.0, dt / 0.002)
                crack = sand_hpf.process(n_raw, 2200.0) * 1.8 + math.sin(TWO_PI * (1900.0 - 1100.0 * (dt / 0.075)) * dt) * 0.35
                static_sig += crack * s_env * 0.85

        # Subtle warm ember crackles during ash cooldown
        ember_sig = 0.0
        for et in ember_times:
            dt = t - et
            if 0.0 <= dt < 0.045:
                e_env = math.exp(-dt * 95.0)
                if dt < 0.002:
                    ember_bpf.set_bpf(2400.0 + rng.uniform(-350.0, 650.0), 3.6)
                ember_sig += ember_bpf.process(n_alt) * e_env * 0.95

        samples[i] = (wind1 + wind2 + sand_hiss + sub_rumble) * env + static_sig + ember_sig * ash_mix

    finalize_and_write("worm_death_sandstorm.wav", samples, fade_in_ms=25.0, fade_out_ms=220.0, target_peak=0.85)


def gen_worm_death_ash_omen():
    """Distant tectonic Monolith omen beneath the ash: basalt groan 58->32Hz, forged partials, rolling boulders."""
    rng = random.Random(503)
    dur = 1.45
    n = int(SR * dur)
    samples = [0.0] * n

    partials = [
        (98.0,  0.52, 1.85, 0.32),
        (156.0, 0.38, 2.25, 0.51),
        (232.0, 0.25, 2.95, 0.74),
    ]
    rock_bpf = BiquadBPF()
    forge_lpf = OnePoleLPF()
    sub_lpf = OnePoleLPF()
    sub_phase = 0.0

    boulder_beats = [0.08, 0.29, 0.52, 0.78, 1.04]

    for i in range(n):
        t = i / SR
        u = t / dur
        n_raw = rng.uniform(-1.0, 1.0)

        # Distant tectonic envelope: slow heavy swell, long ominous tail
        if u < 0.24:
            env = smoothstep(u / 0.24)
        else:
            env = 1.0 - 0.86 * smoothstep((u - 0.24) / 0.76)

        # Deep basalt groan sweeping 58 -> 32 Hz with slow beating
        sub_f = 32.0 + 26.0 * math.exp(-t * 1.45) + 1.8 * math.sin(TWO_PI * 3.1 * t)
        sub_phase += TWO_PI * sub_f / SR
        beat = 0.78 + 0.22 * math.sin(TWO_PI * 4.5 * t)
        sub = (0.82 * math.sin(sub_phase) + 0.22 * math.sin(sub_phase * 2.0 + 0.3)) * beat

        # Filtered anvil/basalt forge resonance partials
        forge = 0.0
        for freq, amp, decay, b_rate in partials:
            p_env = min(1.0, t / 0.08) * math.exp(-t * decay)
            w = TWO_PI * freq * t
            forge += amp * p_env * (0.68 * math.sin(w) + 0.32 * math.sin(w + b_rate * TWO_PI * t))
        forge_dark = forge_lpf.process(forge, 420.0 - 180.0 * u)

        # Deep distant rolling boulders
        roll_amp = 0.28
        for bt in boulder_beats:
            dt = t - bt
            if 0.0 <= dt < 0.26:
                roll_amp += math.sin((dt / 0.26) * math.pi) * 0.65
        if i % 16 == 0:
            rock_bpf.set_bpf(130.0 + 95.0 * math.sin(TWO_PI * 2.4 * t + 0.6), 1.8)
        boulders = rock_bpf.process(n_raw) * roll_amp + sub_lpf.process(n_raw, 96.0) * 0.55

        samples[i] = (sub * 0.80 + forge_dark * 0.52 + boulders * 0.66) * env

    finalize_and_write("worm_death_ash_omen.wav", samples, fade_in_ms=18.0, fade_out_ms=160.0, target_peak=0.85)


def main():
    gen_worm_death_collapse()
    gen_worm_death_sandstorm()
    gen_worm_death_ash_omen()
    print("[SFX] All 3 Apophis death WAVs generated and verified.")


if __name__ == "__main__":
    main()

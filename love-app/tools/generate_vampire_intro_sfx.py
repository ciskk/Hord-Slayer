#!/usr/bin/env python3
"""Generate 4 bespoke mono 16-bit 22050Hz PCM WAV SFX for Boss 1 (Lorde Vampirico) intro."""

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


def finalize_and_write(filename, samples, fade_in_ms=5.0, fade_out_ms=60.0, target_peak=0.85):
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


def gen_blood_seal():
    """Low D2 cathedral bell with inharmonic bronze partials + stone seismic crack."""
    rng = random.Random(101)
    dur = 1.05
    n = int(SR * dur)
    samples = [0.0] * n
    partials = [
        (73.42, 1.00, 1.9, 0.35),
        (146.83, 0.55, 2.5, 0.55),
        (202.64, 0.36, 3.1, 0.72),
        (298.82, 0.24, 3.8, 0.90),
    ]
    crack_times = [0.01, 0.08, 0.16, 0.27, 0.41]
    bpf = BiquadBPF()
    lpf = OnePoleLPF()
    phase_sub = 0.0
    for i in range(n):
        t = i / SR
        # Bronze bell with slow beating
        bell = 0.0
        att = min(1.0, t / 0.012)
        for freq, amp, decay, beat in partials:
            env = att * math.exp(-t * decay)
            w = TWO_PI * freq * t
            bell += amp * env * (0.72 * math.sin(w) + 0.28 * math.sin(w + beat * TWO_PI * t * 0.5))

        # Seismic floor sweep 88 -> 42 Hz
        sub_f = 42.0 + 46.0 * math.exp(-t * 3.8)
        phase_sub += TWO_PI * sub_f / SR
        sub = 0.75 * math.exp(-t * 2.4) * math.sin(phase_sub)

        # Wet stone fissure transients
        crack = 0.0
        noise = rng.uniform(-1.0, 1.0)
        for ct in crack_times:
            dt = t - ct
            if 0.0 <= dt < 0.09:
                crack += math.exp(-dt * 48.0) * 1.65
        if i % 16 == 0:
            bpf.set_bpf(240.0 + 380.0 * math.exp(-t * 3.2), 2.1)
        fissure = bpf.process(noise * (0.35 * math.exp(-t * 2.8) + crack))
        rumble = lpf.process(noise * 0.45 * math.exp(-t * 2.0), 170.0)
        samples[i] = bell * 0.62 + sub * 0.55 + fissure * 0.52 + rumble * 0.30

    finalize_and_write("vamp_blood_seal.wav", samples, fade_in_ms=5.0, fade_out_ms=85.0, target_peak=0.85)


def gen_bat_swarm():
    """8 staggered flapping bursts of bandpass noise + subtle ultrasonic trill + leather cape whip."""
    rng = random.Random(202)
    dur = 0.92
    n = int(SR * dur)
    samples = [0.0] * n
    bursts = []
    for k in range(8):
        bursts.append((
            0.03 + k * 0.082 + rng.uniform(-0.015, 0.015),
            0.22 + rng.uniform(-0.03, 0.04),
            11.0 + rng.uniform(0.0, 5.0),
            380.0 + k * 130.0 + rng.uniform(-40.0, 60.0),
        ))
    bpfs = [BiquadBPF() for _ in range(3)]
    whip_bpf = BiquadBPF()
    trill_phase = 0.0
    whip_phase = 0.0
    for i in range(n):
        t = i / SR
        n_raw = rng.uniform(-1.0, 1.0)

        # Staggered wing-flap whooshes
        wing_sum = 0.0
        for idx, (st, d, rate, freq) in enumerate(bursts):
            dt = t - st
            if 0.0 <= dt < d:
                u = dt / d
                env = math.sin(u * math.pi)
                flap = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(TWO_PI * rate * dt)) ** 1.4
                b = bpfs[idx % 3]
                if i % 12 == 0:
                    b.set_bpf(freq + 140.0 * math.sin(TWO_PI * rate * dt), 2.2)
                wing_sum += b.process(n_raw) * env * flap * 0.85

        # Subtle ultrasonic bat trill 2900 -> 1800 Hz
        trill_f = 2900.0 - 1100.0 * (t / dur) + 180.0 * math.sin(TWO_PI * 24.0 * t)
        trill_phase += TWO_PI * trill_f / SR
        trill_env = math.sin(min(1.0, t / dur) * math.pi) ** 1.5 * (0.4 + 0.6 * (0.5 + 0.5 * math.sin(TWO_PI * 14.0 * t)))
        trill = math.sin(trill_phase) * trill_env * 0.08

        # Leather cloak whip 130 -> 320 -> 92 Hz
        if t < 0.36:
            wu = t / 0.36
            wf = 130.0 + 190.0 * math.sin(wu * math.pi) - 38.0 * wu
            whip_env = math.sin(wu * math.pi) ** 0.85
        else:
            wu = (t - 0.36) / (dur - 0.36)
            wf = 92.0 + 40.0 * math.exp(-wu * 5.0)
            whip_env = math.exp(-wu * 4.2) * 0.55
        whip_phase += TWO_PI * wf / SR
        if i % 16 == 0:
            whip_bpf.set_bpf(240.0 + 220.0 * whip_env, 1.5)
        whip = (math.sin(whip_phase) * 0.58 + whip_bpf.process(n_raw) * 0.65) * whip_env

        samples[i] = wing_sum * 0.85 + trill + whip * 0.55

    finalize_and_write("vamp_bat_swarm.wav", samples, fade_in_ms=5.0, fade_out_ms=65.0, target_peak=0.85)


def gen_scythe_draw():
    """Ruby-glass blood crystallization into cold steel scythe ring sweep."""
    rng = random.Random(303)
    dur = 0.78
    n = int(SR * dur)
    samples = [0.0] * n
    harm = [(1650.0, 0.42, 4.2), (2480.0, 0.34, 5.2), (3720.0, 0.24, 6.4)]
    sweep_bpf = BiquadBPF()
    steel_bpf = BiquadBPF()
    steel_bpf.set_bpf(2150.0, 5.0)
    sweep_phase = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        # Ruby crystal FM shimmer early
        crys_env = min(1.0, t / 0.015) * math.exp(-max(0.0, t - 0.06) * 4.6)
        mod = math.sin(TWO_PI * 412.0 * t) * (1.8 * math.exp(-t * 5.0))
        crys = 0.0
        for f, amp, dec in harm:
            crys += amp * math.exp(-t * dec) * math.sin(TWO_PI * f * t + mod)
        crys *= crys_env

        # Resonant draw sweep 220 -> 1420 -> 260 Hz
        if u < 0.48:
            su = u / 0.48
            sf = 220.0 + 1200.0 * (su * su)
            sw_env = math.sin(su * math.pi * 0.5)
        else:
            su = (u - 0.48) / 0.52
            sf = 1420.0 - 1160.0 * (su ** 0.75)
            sw_env = math.exp(-su * 3.8)
        sweep_phase += TWO_PI * sf / SR
        n_raw = rng.uniform(-1.0, 1.0)
        if i % 8 == 0:
            sweep_bpf.set_bpf(max(180.0, sf * 1.15), 2.8)
        slash = (math.sin(sweep_phase) * 0.52 + sweep_bpf.process(n_raw) * 0.92) * sw_env

        # Cold steel ring peak around blade apex (u ~ 0.46)
        ring_dt = max(0.0, t - 0.28)
        ring_env = min(1.0, max(0.0, (t - 0.22) / 0.06)) * math.exp(-ring_dt * 5.5)
        steel = steel_bpf.process(n_raw * 0.45) + 0.35 * math.sin(TWO_PI * 1980.0 * t) * ring_env

        samples[i] = crys * 0.65 + slash * 0.85 + steel * ring_env * 0.48

    finalize_and_write("vamp_scythe_draw.wav", samples, fade_in_ms=5.0, fade_out_ms=50.0, target_peak=0.85)


def gen_sovereign_roar():
    """Aristocratic gothic predator roar: organ sub-drop + detuned saw + dual-formant sweep + guttural tremor."""
    rng = random.Random(404)
    dur = 1.25
    n = int(SR * dur)
    samples = [0.0] * n
    f1 = BiquadBPF()
    f2 = BiquadBPF()
    lpf = OnePoleLPF()
    sub_phase = 0.0
    saw1_phase = 0.0
    saw2_phase = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        # Envelope: sharp aristocratic swell, sustained snarl, dark tail
        if u < 0.09:
            env = (u / 0.09) ** 0.7
        elif u < 0.58:
            env = 1.0 - 0.12 * ((u - 0.09) / 0.49)
        else:
            env = 0.88 * math.exp(-(u - 0.58) * 4.8)

        # Organ sub-drop 65 -> 40 Hz
        sub_f = 40.0 + 25.0 * math.exp(-u * 2.2)
        sub_phase += TWO_PI * sub_f / SR
        sub = (0.78 * math.sin(sub_phase) + 0.22 * math.sin(sub_phase * 2.0)) * (0.9 + 0.1 * math.sin(TWO_PI * 6.0 * t))

        # Detuned sawtooth pair + guttural 28 Hz tremor
        trem = 0.74 + 0.26 * math.sin(TWO_PI * 28.0 * t)
        base_f = 68.0 + 28.0 * math.sin(min(1.0, u * 1.4) * math.pi) - 18.0 * u
        saw1_phase = (saw1_phase + base_f / SR) % 1.0
        saw2_phase = (saw2_phase + (base_f * 1.018) / SR) % 1.0
        saw = (saw1_phase * 2.0 - 1.0) * 0.52 + (saw2_phase * 2.0 - 1.0) * 0.48
        hiss = rng.uniform(-1.0, 1.0) * 0.42
        exc = (saw * 0.78 + hiss * 0.58) * trem

        # Dual resonant formant sweep: F1 520->880->430, F2 1550->2350->1080
        if u < 0.34:
            fu = u / 0.34
            ff1 = 520.0 + (880.0 - 520.0) * fu
            ff2 = 1550.0 + (2350.0 - 1550.0) * fu
        else:
            fu = (u - 0.34) / 0.66
            ff1 = 880.0 + (430.0 - 880.0) * (fu ** 0.85)
            ff2 = 2350.0 + (1080.0 - 2350.0) * (fu ** 0.85)
        if i % 8 == 0:
            f1.set_bpf(ff1, 2.8)
            f2.set_bpf(ff2, 3.2)
        roar = f1.process(exc) * 1.05 + f2.process(exc) * 0.72
        dark_tail = lpf.process(roar, 1600.0 - 950.0 * u)
        samples[i] = (sub * 0.68 + dark_tail * 0.82) * env

    finalize_and_write("vamp_sovereign_roar.wav", samples, fade_in_ms=5.0, fade_out_ms=90.0, target_peak=0.85)


def main():
    gen_blood_seal()
    gen_bat_swarm()
    gen_scythe_draw()
    gen_sovereign_roar()
    print("[SFX] All 4 Vampire Lord intro WAVs generated and verified.")


if __name__ == "__main__":
    main()

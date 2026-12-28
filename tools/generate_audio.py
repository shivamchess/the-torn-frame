#!/usr/bin/env python3
"""Generate clean atmospheric WAV sound effects & rain ambience for The Torn Frame."""
import os
import wave
import numpy as np

OUT_DIR = "/home/antigravity/the_torn_frame/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050


def save_wav(filename: str, data: np.ndarray, stereo: bool = False):
    path = os.path.join(OUT_DIR, filename)
    clipped = np.clip(data, -0.98, 0.98)
    pcm = (clipped * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2 if stereo else 1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    print(f"Saved audio: {filename} ({len(data) / SR:.2f}s)")


def lowpass_simple(x: np.ndarray, alpha: float) -> np.ndarray:
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def make_rain():
    rng = np.random.default_rng(1)
    dur = 8.0
    n = int(SR * dur)
    # Two-channel soft pink-ish filtered rain noise
    channels = []
    for ch in range(2):
        white = rng.normal(0, 1, n).astype(np.float32)
        # Moving average blend for pink-like rain hiss
        k1 = lowpass_simple(white, 0.22)
        k2 = lowpass_simple(white, 0.04)
        rain = 0.34 * k1 + 0.42 * k2
        # Distant low rumble
        t = np.linspace(0, dur, n, endpoint=False)
        rumble = 0.06 * np.sin(2 * np.pi * 52.0 * t + ch * 0.5) + 0.04 * np.sin(2 * np.pi * 38.0 * t)
        sig = rain * 0.28 + rumble
        # Subtle random droplets
        for _ in range(90):
            idx = int(rng.integers(0, n - 500))
            d_len = int(rng.integers(140, 420))
            dt = np.linspace(0, d_len / SR, d_len)
            f = rng.uniform(900, 2600)
            drop = np.sin(2 * np.pi * f * dt) * np.exp(-dt * 45.0) * rng.uniform(0.05, 0.14)
            sig[idx:idx + d_len] += drop
        # Crossfade loop seam cleanly (0.5s)
        fade = int(SR * 0.5)
        w = np.linspace(0, 1, fade)
        tail = sig[-fade:].copy()
        sig[:fade] = sig[:fade] * w + tail * (1 - w)
        sig[-fade:] = sig[-fade:] * (1 - w) + sig[:fade] * 0.0
        # Better seamless blend: fold tail into start and truncate last fade
        channels.append(sig[:-fade])
    stereo = np.stack(channels, axis=1)
    stereo = stereo / (np.max(np.abs(stereo)) + 1e-6) * 0.42
    save_wav("rain_ambience.wav", stereo.reshape(-1), stereo=True)


def make_footsteps():
    rng = np.random.default_rng(2)
    # Wet stone step
    n = int(SR * 0.22)
    t = np.linspace(0, 0.22, n)
    noise = lowpass_simple(rng.normal(0, 1, n).astype(np.float32), 0.35)
    thump = np.sin(2 * np.pi * (95.0 - 45.0 * (t / 0.22)) * t) * np.exp(-t * 28.0)
    splash = noise * np.exp(-t * 18.0) * 0.55
    step_wet = (thump * 0.75 + splash) * 0.65
    save_wav("footstep_wet.wav", step_wet)

    # Hollow wood office floor step
    n2 = int(SR * 0.20)
    t2 = np.linspace(0, 0.20, n2)
    thump2 = (
        np.sin(2 * np.pi * 118.0 * t2) * np.exp(-t2 * 26.0) * 0.65
        + np.sin(2 * np.pi * 245.0 * t2) * np.exp(-t2 * 40.0) * 0.28
        + lowpass_simple(rng.normal(0, 1, n2).astype(np.float32), 0.16) * np.exp(-t2 * 35.0) * 0.30
    )
    save_wav("footstep_wood.wav", thump2 * 0.62)


def make_interactions():
    rng = np.random.default_rng(3)
    # Clue pickup: tactile rustle + soft warm mystery chime (D4 + A4 + F5)
    n = int(SR * 1.1)
    t = np.linspace(0, 1.1, n)
    rustle = lowpass_simple(rng.normal(0, 1, n).astype(np.float32), 0.45) * np.exp(-((t - 0.08) ** 2) / 0.005) * 0.22
    bell = (
        np.sin(2 * np.pi * 293.66 * t) * np.exp(-t * 3.8) * 0.28
        + np.sin(2 * np.pi * 440.00 * t) * np.exp(-t * 4.5) * 0.20
        + np.sin(2 * np.pi * 587.33 * t) * np.exp(-t * 5.2) * 0.12
    )
    save_wav("clue_pickup.wav", rustle + bell)

    # Pushpin snap
    np_ = int(SR * 0.18)
    tp = np.linspace(0, 0.18, np_)
    pin = (
        np.sin(2 * np.pi * 320.0 * tp) * np.exp(-tp * 55.0) * 0.55
        + rng.normal(0, 1, np_).astype(np.float32) * np.exp(-tp * 80.0) * 0.35
    )
    save_wav("paper_pin.wav", pin * 0.7)

    # Lamp click
    nl = int(SR * 0.08)
    tl = np.linspace(0, 0.08, nl)
    click = np.sin(2 * np.pi * 1200.0 * tl) * np.exp(-tl * 160.0) * 0.5 + np.sin(2 * np.pi * 2400.0 * tl) * np.exp(-tl * 220.0) * 0.3
    save_wav("lamp_click.wav", click * 0.7)

    # Car door thud transition
    nc = int(SR * 1.4)
    tc = np.linspace(0, 1.4, nc)
    door = np.sin(2 * np.pi * (82.0 * np.exp(-tc * 3.0) + 38.0) * tc) * np.exp(-tc * 12.0) * 0.85
    rumble = np.sin(2 * np.pi * 56.0 * tc) * (1.0 - np.exp(-tc * 3.0)) * np.exp(-tc * 1.6) * 0.35
    save_wav("car_transition.wav", (door + rumble) * 0.75)


def make_mystery_sting():
    # Chilling noir reveal sting when player pins the damp torn scrap near the half-torn family poster
    dur = 4.2
    n = int(SR * dur)
    t = np.linspace(0, dur, n)
    # D minor 9 low piano-like swell + eerie glass harmonic
    freqs = [73.42, 110.00, 146.83, 174.61, 220.00, 329.63, 466.16]  # D2 A2 D3 F3 A3 E4 Bb4 (haunting b6!)
    amps = [0.24, 0.18, 0.20, 0.16, 0.15, 0.10, 0.08]
    sig = np.zeros(n, dtype=np.float32)
    for i, (f, a) in enumerate(zip(freqs, amps)):
        onset = 0.0 if i < 4 else 0.35 + (i - 4) * 0.28
        dt = np.maximum(0.0, t - onset)
        env = np.where(t >= onset, (1.0 - np.exp(-dt * (22.0 if i < 4 else 3.2))) * np.exp(-dt * 0.9), 0.0)
        tone = np.sin(2 * np.pi * f * dt) + 0.28 * np.sin(2 * np.pi * f * 2.0 * dt) * np.exp(-dt * 1.8)
        sig += tone * env * a
    # Soft fade-out at end
    sig *= np.clip((dur - t) / 0.6, 0.0, 1.0)
    save_wav("mystery_sting.wav", sig * 0.85)


def make_office_hum():
    # Quiet late-night office ceiling fan + muted window rain
    rng = np.random.default_rng(4)
    dur = 6.0
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    fan = 0.08 * np.sin(2 * np.pi * 60.0 * t) + 0.03 * np.sin(2 * np.pi * 120.0 * t)
    # Periodic gentle whoosh of fan blades
    mod = 0.55 + 0.45 * np.sin(2 * np.pi * 1.5 * t)
    muffled_rain = lowpass_simple(rng.normal(0, 1, n).astype(np.float32), 0.035) * 0.32
    sig = (fan + muffled_rain) * (0.85 + 0.15 * mod)
    save_wav("office_ambience.wav", sig * 0.55)


if __name__ == "__main__":
    make_rain()
    make_footsteps()
    make_interactions()
    make_mystery_sting()
    make_office_hum()
    print("All audio assets generated!")

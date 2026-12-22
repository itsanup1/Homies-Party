"""Core DSP synthesis and mastering primitives for Homies Party SFX.

All synthesis runs at 44.1 kHz, 16-bit mono PCM WAV with deterministic RNG.
"""

from __future__ import annotations

import math
import wave
from pathlib import Path
from typing import Iterable, Sequence

import numpy as np

SR = 44100


def make_rng(seed: int = 42) -> np.random.Generator:
    return np.random.default_rng(seed)


def time_axis(duration: float, sr: int = SR) -> np.ndarray:
    n = max(1, int(round(duration * sr)))
    return np.arange(n, dtype=np.float64) / sr


def ad_env(
    n: int,
    attack_s: float = 0.002,
    decay_s: float = 0.15,
    curve: float = 1.0,
    sr: int = SR,
) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / sr
    a_n = max(1, int(round(attack_s * sr)))
    env = np.empty(n, dtype=np.float64)
    env[: min(a_n, n)] = np.linspace(0.0, 1.0, min(a_n, n), endpoint=True)
    if n > a_n:
        dt = np.maximum(0.0, t[a_n:] - attack_s)
        tau = max(1e-4, decay_s / 4.5)
        dec = np.exp(-dt / tau)
        if curve != 1.0:
            dec = np.power(dec, curve)
        env[a_n:] = dec
    return env


def transient_burst(
    rng: np.random.Generator,
    duration: float = 0.014,
    freq_hz: float = 2200.0,
    q: float = 1.5,
    amp: float = 1.0,
    sr: int = SR,
) -> np.ndarray:
    """Short sharp impulse + bandpass noise transient for physical contact."""
    t = time_axis(duration, sr)
    noise = rng.standard_normal(len(t))
    bp = biquad_bandpass(noise, freq_hz, q, sr)
    click = np.sin(2.0 * np.pi * freq_hz * 1.15 * t) * np.exp(-t / 0.0018)
    env = np.exp(-t / max(0.0015, duration * 0.25))
    out = (bp * 0.7 + click * 0.6) * env
    peak = np.max(np.abs(out)) + 1e-12
    return (out / peak) * amp


def modal_body(
    duration: float,
    base_freq: float,
    ratios: Sequence[float],
    amps: Sequence[float],
    decays_s: Sequence[float],
    rng: np.random.Generator | None = None,
    pitch_jitter: float = 0.0,
    sr: int = SR,
) -> np.ndarray:
    """Modal synthesis: decaying sine partials at inharmonic ratios."""
    t = time_axis(duration, sr)
    out = np.zeros_like(t)
    for r, a, d in zip(ratios, amps, decays_s):
        jitter = 1.0
        if rng is not None and pitch_jitter > 0.0:
            jitter = 1.0 + rng.uniform(-pitch_jitter, pitch_jitter)
        f = min(base_freq * r * jitter, sr * 0.45)
        phase = rng.uniform(0.0, 2.0 * np.pi) if rng is not None else 0.0
        tau = max(0.003, d / 4.5)
        out += a * np.sin(2.0 * np.pi * f * t + phase) * np.exp(-t / tau)
    return out


# Material modal presets (ratio, relative amplitude, decay multiplier)
MATERIAL_WOOD = (
    [1.0, 1.58, 2.42, 3.17, 4.08],
    [1.0, 0.55, 0.30, 0.16, 0.08],
    [1.0, 0.65, 0.42, 0.28, 0.18],
)
MATERIAL_GLASS = (
    [1.0, 2.32, 3.85, 5.41, 7.12],
    [1.0, 0.62, 0.38, 0.22, 0.12],
    [1.0, 0.85, 0.65, 0.45, 0.30],
)
MATERIAL_CERAMIC = (
    [1.0, 1.92, 2.88, 4.15, 5.60],
    [1.0, 0.52, 0.32, 0.18, 0.09],
    [1.0, 0.72, 0.50, 0.34, 0.22],
)
MATERIAL_METAL = (
    [1.0, 1.73, 2.756, 3.89, 5.404, 6.95],
    [1.0, 0.72, 0.48, 0.30, 0.20, 0.12],
    [1.0, 0.90, 0.75, 0.55, 0.40, 0.28],
)
MATERIAL_PLASTIC = (
    [1.0, 1.46, 2.19, 3.04, 3.92],
    [1.0, 0.50, 0.25, 0.12, 0.05],
    [1.0, 0.55, 0.32, 0.20, 0.12],
)


def modal_material(
    duration: float,
    base_freq: float,
    material: tuple[list[float], list[float], list[float]],
    base_decay: float,
    rng: np.random.Generator | None = None,
    pitch_jitter: float = 0.005,
    sr: int = SR,
) -> np.ndarray:
    ratios, amps, decay_mults = material
    decays = [base_decay * m for m in decay_mults]
    return modal_body(duration, base_freq, ratios, amps, decays, rng, pitch_jitter, sr)


def sub_layer(
    duration: float,
    f_start: float = 110.0,
    f_end: float = 48.0,
    decay_s: float = 0.12,
    amp: float = 0.6,
    sr: int = SR,
) -> np.ndarray:
    """Low-frequency pitch-dropping sine body for weight and punch."""
    t = time_axis(duration, sr)
    f_inst = f_end + (f_start - f_end) * np.exp(-t / max(0.008, decay_s * 0.25))
    phase = 2.0 * np.pi * np.cumsum(f_inst) / sr
    env = np.exp(-t / max(0.005, decay_s / 4.0))
    return amp * np.sin(phase) * env


def fm_bell(
    duration: float,
    carrier_hz: float,
    mod_ratio: float = 1.414,
    mod_index: float = 2.4,
    decay_s: float = 0.35,
    amp: float = 0.8,
    sr: int = SR,
) -> np.ndarray:
    """FM synthesis for bells, chimes, and metallic sparkles."""
    t = time_axis(duration, sr)
    mod_hz = carrier_hz * mod_ratio
    idx_env = mod_index * np.exp(-t / max(0.01, decay_s * 0.35))
    mod = idx_env * np.sin(2.0 * np.pi * mod_hz * t)
    car = np.sin(2.0 * np.pi * carrier_hz * t + mod)
    car += 0.25 * np.sin(2.0 * np.pi * carrier_hz * 2.0 * t + mod * 0.5)
    env = ad_env(len(t), attack_s=0.002, decay_s=decay_s, sr=sr)
    return amp * car * env


def additive_chime(
    duration: float,
    freq_hz: float,
    decay_s: float = 0.35,
    amp: float = 0.8,
    sr: int = SR,
) -> np.ndarray:
    """Warm additive bell/marimba chime."""
    t = time_axis(duration, sr)
    partials = [(1.0, 1.0, 1.0), (2.0, 0.38, 0.7), (3.0, 0.16, 0.45), (4.02, 0.08, 0.3)]
    out = np.zeros_like(t)
    for r, a, dm in partials:
        out += a * np.sin(2.0 * np.pi * min(freq_hz * r, sr * 0.45) * t) * np.exp(
            -t / max(0.005, (decay_s * dm) / 4.2)
        )
    env = ad_env(len(t), attack_s=0.002, decay_s=decay_s, sr=sr)
    return amp * out * env


def karplus_strong(
    duration: float,
    freq_hz: float,
    rng: np.random.Generator,
    damping: float = 0.994,
    brightness: float = 0.55,
    amp: float = 0.85,
    sr: int = SR,
) -> np.ndarray:
    """Karplus-Strong plucked string synthesis."""
    n = max(1, int(round(duration * sr)))
    period = max(2, int(round(sr / max(30.0, freq_hz))))
    buf = rng.uniform(-1.0, 1.0, period).astype(np.float64)
    # Initial lowpass smoothing of excitation
    for _ in range(2):
        buf = 0.5 * buf + 0.5 * np.roll(buf, 1)
    out = np.zeros(n, dtype=np.float64)
    idx = 0
    prev = buf[-1]
    for i in range(n):
        cur = buf[idx]
        out[i] = cur
        nxt = damping * (brightness * cur + (1.0 - brightness) * prev)
        buf[idx] = nxt
        prev = cur
        idx = (idx + 1) % period
    return amp * out


def _biquad_process(x: np.ndarray, b0: float, b1: float, b2: float, a0: float, a1: float, a2: float) -> np.ndarray:
    b0 /= a0
    b1 /= a0
    b2 /= a0
    a1 /= a0
    a2 /= a0
    y = np.empty_like(x, dtype=np.float64)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        xi = float(x[i])
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        y[i] = yi
        x2, x1 = x1, xi
        y2, y1 = y1, yi
    return y


def biquad_lowpass(x: np.ndarray, freq_hz: float, q: float = 0.707, sr: int = SR) -> np.ndarray:
    w0 = 2.0 * math.pi * min(freq_hz, sr * 0.45) / sr
    alpha = math.sin(w0) / (2.0 * max(0.1, q))
    cosw = math.cos(w0)
    b0 = (1.0 - cosw) / 2.0
    b1 = 1.0 - cosw
    b2 = (1.0 - cosw) / 2.0
    a0 = 1.0 + alpha
    a1 = -2.0 * cosw
    a2 = 1.0 - alpha
    return _biquad_process(x, b0, b1, b2, a0, a1, a2)


def biquad_highpass(x: np.ndarray, freq_hz: float, q: float = 0.707, sr: int = SR) -> np.ndarray:
    w0 = 2.0 * math.pi * max(20.0, min(freq_hz, sr * 0.45)) / sr
    alpha = math.sin(w0) / (2.0 * max(0.1, q))
    cosw = math.cos(w0)
    b0 = (1.0 + cosw) / 2.0
    b1 = -(1.0 + cosw)
    b2 = (1.0 + cosw) / 2.0
    a0 = 1.0 + alpha
    a1 = -2.0 * cosw
    a2 = 1.0 - alpha
    return _biquad_process(x, b0, b1, b2, a0, a1, a2)


def biquad_bandpass(x: np.ndarray, freq_hz: float, q: float = 1.2, sr: int = SR) -> np.ndarray:
    w0 = 2.0 * math.pi * max(25.0, min(freq_hz, sr * 0.45)) / sr
    alpha = math.sin(w0) / (2.0 * max(0.1, q))
    cosw = math.cos(w0)
    b0 = alpha
    b1 = 0.0
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * cosw
    a2 = 1.0 - alpha
    return _biquad_process(x, b0, b1, b2, a0, a1, a2)


def biquad_peaking(x: np.ndarray, freq_hz: float, q: float, gain_db: float, sr: int = SR) -> np.ndarray:
    if abs(gain_db) < 0.05:
        return x
    A = 10.0 ** (gain_db / 40.0)
    w0 = 2.0 * math.pi * max(25.0, min(freq_hz, sr * 0.45)) / sr
    alpha = math.sin(w0) / (2.0 * max(0.1, q))
    cosw = math.cos(w0)
    b0 = 1.0 + alpha * A
    b1 = -2.0 * cosw
    b2 = 1.0 - alpha * A
    a0 = 1.0 + alpha / A
    a1 = -2.0 * cosw
    a2 = 1.0 - alpha / A
    return _biquad_process(x, b0, b1, b2, a0, a1, a2)


def schroeder_reverb(
    x: np.ndarray,
    wet: float = 0.16,
    room_scale: float = 0.65,
    sr: int = SR,
) -> np.ndarray:
    """Natural short room tail using 4 parallel comb + 2 series allpass filters."""
    if wet <= 0.0:
        return x
    # Pad tail slightly for reverb decay
    tail_n = int(round(0.14 * room_scale * sr))
    dry = np.pad(x, (0, tail_n))
    n = len(dry)

    comb_delays_ms = [29.7, 37.1, 41.1, 43.7]
    comb_gains = [0.68 * room_scale, 0.64 * room_scale, 0.61 * room_scale, 0.58 * room_scale]
    comb_sum = np.zeros(n, dtype=np.float64)

    for d_ms, g in zip(comb_delays_ms, comb_gains):
        d = max(1, int(round(d_ms * room_scale * sr / 1000.0)))
        buf = np.zeros(n, dtype=np.float64)
        lp = 0.0
        for i in range(n):
            prev = buf[i - d] if i >= d else 0.0
            lp = 0.65 * prev + 0.35 * lp  # gentle HF damping
            buf[i] = dry[i] + g * lp
        comb_sum += buf * 0.25

    # 2 series allpass filters
    ap = comb_sum
    for ap_ms, g in [(5.0, 0.5), (1.7, 0.5)]:
        d = max(1, int(round(ap_ms * sr / 1000.0)))
        out = np.zeros(n, dtype=np.float64)
        buf = np.zeros(n, dtype=np.float64)
        for i in range(n):
            delayed = buf[i - d] if i >= d else 0.0
            vn = ap[i] + g * delayed
            buf[i] = vn
            out[i] = -g * vn + delayed
        ap = out

    return (1.0 - wet) * dry + wet * ap


def soft_saturate(x: np.ndarray, drive: float = 1.4) -> np.ndarray:
    if drive <= 1.0:
        return x
    return np.tanh(x * drive) / math.tanh(drive)


def apply_fades(x: np.ndarray, fade_in_ms: float = 2.0, fade_out_ms: float = 18.0, sr: int = SR) -> np.ndarray:
    y = x.copy()
    fi = min(len(y) // 4, max(1, int(round(fade_in_ms * sr / 1000.0))))
    fo = min(len(y) // 2, max(1, int(round(fade_out_ms * sr / 1000.0))))
    y[:fi] *= np.linspace(0.0, 1.0, fi)
    y[-fo:] *= np.linspace(1.0, 0.0, fo)
    return y


def trim_silence(x: np.ndarray, threshold: float = 0.0012, min_len_s: float = 0.055, sr: int = SR) -> np.ndarray:
    above = np.where(np.abs(x) > threshold)[0]
    if len(above) == 0:
        return x[: max(1, int(round(min_len_s * sr)))]
    start = max(0, int(above[0]) - int(0.002 * sr))
    end = min(len(x), int(above[-1]) + int(0.012 * sr))
    trimmed = x[start:end]
    min_n = int(round(min_len_s * sr))
    if len(trimmed) < min_n:
        trimmed = np.pad(trimmed, (0, min_n - len(trimmed)))
    return trimmed


def limit_dbfs(x: np.ndarray, ceiling_dbfs: float = -1.0) -> np.ndarray:
    ceiling = 10.0 ** (ceiling_dbfs / 20.0)
    peak = float(np.max(np.abs(x)))
    if peak > ceiling:
        return x * (ceiling / peak)
    return x


def master_sound(
    raw: np.ndarray,
    target_rms_db: float = -18.0,
    sat_drive: float = 1.35,
    reverb_wet: float = 0.14,
    room_scale: float = 0.62,
    eq_bands: Iterable[tuple[float, float, float]] = (),
    ceiling_dbfs: float = -1.0,
    min_len_s: float = 0.055,
    sr: int = SR,
) -> np.ndarray:
    """Full mastering chain: DC remove -> EQ -> reverb -> soft sat -> trim -> fades -> RMS norm -> limiter."""
    x = raw.astype(np.float64) - np.mean(raw)
    # Gentle highpass at 28 Hz to eliminate subsonic DC/rumble
    x = biquad_highpass(x, 28.0, 0.707, sr)
    for f, q, g in eq_bands:
        x = biquad_peaking(x, f, q, g, sr)
    x = schroeder_reverb(x, wet=reverb_wet, room_scale=room_scale, sr=sr)
    x = soft_saturate(x, drive=sat_drive)
    x = trim_silence(x, threshold=0.0015, min_len_s=min_len_s, sr=sr)
    x = apply_fades(x, fade_in_ms=2.0, fade_out_ms=16.0, sr=sr)
    x = x - np.mean(x)

    # Normalize to target RMS, then apply limiter to -1 dBFS
    rms = float(np.sqrt(np.mean(x * x))) + 1e-12
    target_rms = 10.0 ** (target_rms_db / 20.0)
    x = x * (target_rms / rms)

    ceiling = 10.0 ** (ceiling_dbfs / 20.0)
    peak = float(np.max(np.abs(x)))
    if peak > ceiling:
        # Soft-limit peaks above ceiling then hard-cap to ceiling
        over_ratio = peak / ceiling
        if over_ratio > 1.0:
            x = np.tanh(x / ceiling * 1.15) / math.tanh(1.15) * ceiling
            x = limit_dbfs(x, ceiling_dbfs)
    return x


def place_note(buf: np.ndarray, note: np.ndarray, start_s: float, sr: int = SR) -> None:
    idx = max(0, int(round(start_s * sr)))
    if idx >= len(buf):
        return
    end = min(len(buf), idx + len(note))
    buf[idx:end] += note[: end - idx]


def mix_layers(*layers: np.ndarray) -> np.ndarray:
    """Sum arrays of potentially different lengths by zero-padding shorter ones."""
    max_len = max(len(a) for a in layers)
    out = np.zeros(max_len, dtype=np.float64)
    for a in layers:
        out[: len(a)] += a
    return out


def write_wav_16bit(path: Path, samples: np.ndarray, sr: int = SR) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(samples, -0.9999, 0.9999)
    pcm = np.round(clipped * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())

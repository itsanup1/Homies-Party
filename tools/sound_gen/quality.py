"""Quality verification & acoustic analysis for synthesized WAV SFX."""

from __future__ import annotations

import math
import wave
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np

from dsp import SR


@dataclass
class SoundMetrics:
    sound_id: str
    game: str
    group: str  # 'sfx', 'jingle', 'ambient'
    duration_ms: float
    peak_dbfs: float
    rms_dbfs: float
    clipping_count: int
    dc_offset: float
    leading_silence_ms: float
    spectral_centroid_hz: float
    size_bytes: int


def analyze_wav(path: Path, sound_id: str, game: str, group: str) -> tuple[SoundMetrics, np.ndarray]:
    with wave.open(str(path), "rb") as wf:
        sr = wf.getframerate()
        assert sr == SR, f"{sound_id}: expected {SR} Hz, got {sr}"
        raw = np.frombuffer(wf.readframes(wf.getnframes()), dtype="<i2")

    x = raw.astype(np.float64) / 32768.0
    n = len(x)
    duration_ms = (n / sr) * 1000.0
    peak = float(np.max(np.abs(x)))
    peak_dbfs = 20.0 * math.log10(max(peak, 1e-9))
    rms = float(np.sqrt(np.mean(x * x)))
    rms_dbfs = 20.0 * math.log10(max(rms, 1e-9))
    clipping_count = int(np.sum((raw >= 32767) | (raw <= -32768)))
    dc_offset = float(np.mean(x))

    above = np.where(np.abs(x) > 0.002)[0]
    leading_silence_ms = (float(above[0]) / sr * 1000.0) if len(above) > 0 else duration_ms

    # Energy-weighted spectral centroid
    win = np.hanning(n)
    spec = np.abs(np.fft.rfft(x * win))
    freqs = np.fft.rfftfreq(n, d=1.0 / sr)
    mag2 = spec * spec
    total_e = float(np.sum(mag2)) + 1e-18
    spectral_centroid_hz = float(np.sum(freqs * mag2) / total_e)

    metrics = SoundMetrics(
        sound_id=sound_id,
        game=game,
        group=group,
        duration_ms=duration_ms,
        peak_dbfs=peak_dbfs,
        rms_dbfs=rms_dbfs,
        clipping_count=clipping_count,
        dc_offset=dc_offset,
        leading_silence_ms=leading_silence_ms,
        spectral_centroid_hz=spectral_centroid_hz,
        size_bytes=path.stat().st_size,
    )
    return metrics, x


def _pair_similarity(a: np.ndarray, b: np.ndarray) -> float:
    """Normalized max cross-correlation on the first 4096 samples (fast & accurate)."""
    m = min(len(a), len(b), 6000)
    if m < 200:
        return 0.0
    xa = a[:m] - np.mean(a[:m])
    xb = b[:m] - np.mean(b[:m])
    na = float(np.linalg.norm(xa))
    nb = float(np.linalg.norm(xb))
    if na < 1e-9 or nb < 1e-9:
        return 0.0
    # Check small lag offsets (-40..+40 samples)
    xa_n = xa / na
    xb_n = xb / nb
    best = 0.0
    for lag in range(-20, 21, 2):
        if lag >= 0:
            c = abs(float(np.dot(xa_n[lag:], xb_n[: m - lag])))
        else:
            c = abs(float(np.dot(xa_n[: m + lag], xb_n[-lag:])))
        if c > best:
            best = c
    return best


def run_quality_gates(
    records: List[Tuple[SoundMetrics, np.ndarray]],
    max_total_bytes: int = 7_800_000,
) -> List[str]:
    """Return list of failure reasons; empty list means all checks passed."""
    failures: List[str] = []

    total_bytes = sum(m.size_bytes for m, _ in records)
    if total_bytes > max_total_bytes:
        failures.append(
            f"Total WAV size {total_bytes / (1024*1024):.2f} MB exceeds {max_total_bytes / (1024*1024):.2f} MB"
        )

    for m, _ in records:
        if m.clipping_count > 0:
            failures.append(f"{m.sound_id}: clipping_count={m.clipping_count} (must be 0)")
        if m.duration_ms < 40.0:
            failures.append(f"{m.sound_id}: duration {m.duration_ms:.1f} ms < 40 ms")
        if abs(m.dc_offset) > 0.005:
            failures.append(f"{m.sound_id}: DC offset {m.dc_offset:.5f} > 0.005")
        if m.leading_silence_ms > 25.0:
            failures.append(f"{m.sound_id}: leading silence {m.leading_silence_ms:.1f} ms > 25 ms")
        if m.peak_dbfs > -0.5:
            failures.append(f"{m.sound_id}: peak {m.peak_dbfs:.2f} dBFS too hot (> -0.5 dBFS)")

        # Group RMS bounds
        if m.group == "jingle":
            if not (-17.5 <= m.rms_dbfs <= -11.5):
                failures.append(f"{m.sound_id} [jingle]: RMS {m.rms_dbfs:.2f} dB outside [-17.5, -11.5]")
        elif m.group == "soft":
            if not (-23.0 <= m.rms_dbfs <= -15.5):
                failures.append(f"{m.sound_id} [soft]: RMS {m.rms_dbfs:.2f} dB outside [-23.0, -15.5]")
        else:  # 'sfx'
            if not (-21.0 <= m.rms_dbfs <= -14.5):
                failures.append(f"{m.sound_id} [sfx]: RMS {m.rms_dbfs:.2f} dB outside [-21.0, -14.5]")

    # Pairwise near-duplicate check
    n = len(records)
    for i in range(n):
        mi, xi = records[i]
        for j in range(i + 1, n):
            mj, xj = records[j]
            # Quick prefilter on duration and centroid
            if abs(mi.duration_ms - mj.duration_ms) > 18.0:
                continue
            if abs(mi.spectral_centroid_hz - mj.spectral_centroid_hz) > 120.0:
                continue
            sim = _pair_similarity(xi, xj)
            if sim > 0.93:
                failures.append(
                    f"Near-duplicate sounds: {mi.sound_id} & {mj.sound_id} (corr={sim:.3f})"
                )

    # Per-game spectral character check
    by_game: Dict[str, List[float]] = {}
    for m, _ in records:
        by_game.setdefault(m.game, []).append(m.spectral_centroid_hz)

    game_means = {g: float(np.mean(vals)) for g, vals in by_game.items()}
    sorted_games = sorted(game_means.items(), key=lambda kv: kv[1])
    # Ensure meaningful spread across games
    spread = sorted_games[-1][1] - sorted_games[0][1]
    if spread < 600.0:
        failures.append(f"Per-game spectral centroid spread too narrow: {spread:.1f} Hz (< 600 Hz)")

    return failures


def print_report(records: List[Tuple[SoundMetrics, np.ndarray]]) -> None:
    print("\n" + "=" * 108)
    print(
        f"{'SOUND ID':30} {'GAME':12} {'GRP':6} {'DUR(ms)':8} {'PEAK(dB)':9} "
        f"{'RMS(dB)':8} {'CLIP':5} {'DC':8} {'LEAD(ms)':9} {'CENT(Hz)':9}"
    )
    print("-" * 108)
    for m, _ in records:
        print(
            f"{m.sound_id:30} {m.game:12} {m.group:6} {m.duration_ms:8.1f} {m.peak_dbfs:9.2f} "
            f"{m.rms_dbfs:8.2f} {m.clipping_count:5d} {m.dc_offset:8.5f} {m.leading_silence_ms:9.2f} {m.spectral_centroid_hz:9.1f}"
        )
    print("-" * 108)
    total_kb = sum(m.size_bytes for m, _ in records) / 1024.0
    total_dur = sum(m.duration_ms for m, _ in records) / 1000.0
    print(f"Total files: {len(records)} | Total duration: {total_dur:.2f}s | Total size: {total_kb/1024.0:.2f} MB ({total_kb:.1f} KB)")

    by_game: Dict[str, List[float]] = {}
    for m, _ in records:
        by_game.setdefault(m.game, []).append(m.spectral_centroid_hz)
    print("\nPer-Game Mean Spectral Centroid:")
    for g, vals in sorted(by_game.items(), key=lambda kv: float(np.mean(kv[1]))):
        print(f"  {g:14s}: {np.mean(vals):7.1f} Hz (min {np.min(vals):7.1f}, max {np.max(vals):7.1f})")
    print("=" * 108)

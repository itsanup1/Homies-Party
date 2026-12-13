"""Main entry point: synthesize all Homies Party WAVs, run quality gates, and build audition page."""

from __future__ import annotations

import sys
from pathlib import Path

from dsp import write_wav_16bit
from preview_gen import generate_preview_html
from quality import analyze_wav, print_report, run_quality_gates
from recipes import build_all_sounds

ROOT = Path(__file__).resolve().parents[2]
SFX_DIR = ROOT / "assets" / "games" / "audio" / "sfx"
PREVIEW_HTML = Path(__file__).resolve().parent / "preview" / "index.html"


def main() -> int:
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    sounds = build_all_sounds()

    specs = {}
    records = []
    for spec, samples in sounds:
        out_wav = SFX_DIR / f"{spec.sound_id}.wav"
        write_wav_16bit(out_wav, samples)
        specs[spec.sound_id] = spec
        metrics, pcm = analyze_wav(out_wav, spec.sound_id, spec.game, spec.group)
        records.append((metrics, pcm))

    print_report(records)
    generate_preview_html(PREVIEW_HTML, specs, records)
    print(f"Generated audition page: {PREVIEW_HTML}")

    failures = run_quality_gates(records)
    if failures:
        print("\nQUALITY GATE FAILURES:")
        for f in failures:
            print(f"  [FAIL] {f}")
        return 1

    print("\nALL QUALITY GATES PASSED!")
    return 0


if __name__ == "__main__":
    sys.exit(main())

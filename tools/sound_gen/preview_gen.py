"""Generates an offline HTML5 audition page at tools/sound_gen/preview/index.html."""

from __future__ import annotations

import html
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np

from quality import SoundMetrics
from recipes import SoundSpec


def generate_preview_html(
    out_path: Path,
    specs: Dict[str, SoundSpec],
    records: List[Tuple[SoundMetrics, np.ndarray]],
) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)

    grouped: Dict[str, List[SoundMetrics]] = {}
    for m, _ in records:
        grouped.setdefault(m.game, []).append(m)

    sections_html: List[str] = []
    for game, items in grouped.items():
        rows = []
        for m in items:
            spec = specs[m.sound_id]
            rel_wav = f"../../../assets/games/audio/sfx/{m.sound_id}.wav"
            rows.append(
                f"""
                <div class="card">
                  <div class="row">
                    <div>
                      <div class="sid">{html.escape(m.sound_id)}</div>
                      <div class="recipe">{html.escape(spec.recipe)}</div>
                    </div>
                    <button class="play-btn" onclick="playSound('{html.escape(rel_wav)}', this)">&#9654; Play</button>
                  </div>
                  <div class="meta">
                    <span>{m.duration_ms:.0f} ms</span>
                    <span>RMS {m.rms_dbfs:.1f} dB</span>
                    <span>Peak {m.peak_dbfs:.1f} dBFS</span>
                    <span>Centroid {m.spectral_centroid_hz:.0f} Hz</span>
                  </div>
                  <input class="note" type="text" data-id="{html.escape(m.sound_id)}" placeholder="Your listening note..." />
                </div>
                """
            )
        sections_html.append(
            f"""
            <section>
              <h2>{html.escape(game.replace('_', ' ').title())} <span class="cnt">({len(items)} sounds)</span></h2>
              <div class="grid">{''.join(rows)}</div>
            </section>
            """
        )

    doc = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Homies Party — SFX Audition Deck</title>
  <style>
    :root {{
      --bg: #120933; --card: #1d1248; --accent: #ffb400; --pink: #ff5c8a;
      --text: #f7f5ff; --muted: #a69fd1; --border: rgba(255,255,255,0.12);
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0; padding: 28px; font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
      background: var(--bg); color: var(--text);
    }}
    header {{ max-width: 1200px; margin: 0 auto 28px; display: flex; justify-content: space-between; align-items: center; flex-wrap: wrap; gap: 12px; }}
    h1 {{ margin: 0; font-size: 24px; color: var(--accent); }}
    p.sub {{ margin: 4px 0 0; color: var(--muted); font-size: 14px; }}
    section {{ max-width: 1200px; margin: 0 auto 32px; }}
    h2 {{ border-bottom: 1px solid var(--border); padding-bottom: 8px; margin-bottom: 14px; font-size: 18px; }}
    .cnt {{ color: var(--muted); font-weight: 400; font-size: 14px; }}
    .grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(310px, 1fr)); gap: 12px; }}
    .card {{
      background: var(--card); border: 1px solid var(--border); border-radius: 12px;
      padding: 12px 14px; display: flex; flex-direction: column; gap: 8px;
    }}
    .row {{ display: flex; justify-content: space-between; align-items: flex-start; gap: 10px; }}
    .sid {{ font-family: ui-monospace, Consolas, monospace; font-weight: 700; font-size: 13px; color: #fff; }}
    .recipe {{ font-size: 12px; color: var(--muted); margin-top: 2px; }}
    .play-btn {{
      background: var(--accent); color: #120933; border: none; border-radius: 8px;
      padding: 7px 12px; font-weight: 700; cursor: pointer; white-space: nowrap;
    }}
    .play-btn:hover {{ filter: brightness(1.08); }}
    .play-btn.playing {{ background: var(--pink); color: #fff; }}
    .meta {{ display: flex; flex-wrap: wrap; gap: 8px; font-size: 11px; color: var(--muted); }}
    .meta span {{ background: rgba(255,255,255,0.06); padding: 2px 6px; border-radius: 6px; }}
    .note {{
      width: 100%; background: rgba(0,0,0,0.25); border: 1px solid var(--border);
      border-radius: 6px; padding: 6px 8px; color: var(--text); font-size: 12px;
    }}
  </style>
</head>
<body>
  <header>
    <div>
      <h1>Homies Party — Original SFX Audition Deck</h1>
      <p class="sub">44.1 kHz 16-bit WAV &middot; Offline audition &middot; Notes saved locally in your browser</p>
    </div>
  </header>
  {''.join(sections_html)}
  <script>
    let currentAudio = null;
    let currentBtn = null;
    function playSound(src, btn) {{
      if (currentAudio) {{
        currentAudio.pause();
        currentAudio.currentTime = 0;
        if (currentBtn) currentBtn.classList.remove('playing');
      }}
      const audio = new Audio(src);
      currentAudio = audio;
      currentBtn = btn;
      btn.classList.add('playing');
      audio.onended = () => btn.classList.remove('playing');
      audio.play();
    }}
    document.querySelectorAll('.note').forEach(el => {{
      const k = 'hp_sfx_note_' + el.dataset.id;
      el.value = localStorage.getItem(k) || '';
      el.addEventListener('input', () => localStorage.setItem(k, el.value));
    }});
  </script>
</body>
</html>
"""
    out_path.write_text(doc, encoding="utf-8")

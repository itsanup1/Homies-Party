"""Original sound recipes for all Homies Party games and app UI.

Each recipe returns (SoundSpec(id, game, group, recipe_desc), samples_float64).
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Callable, List, Tuple

import numpy as np

from dsp import (
    MATERIAL_CERAMIC,
    MATERIAL_GLASS,
    MATERIAL_METAL,
    MATERIAL_PLASTIC,
    MATERIAL_WOOD,
    SR,
    ad_env,
    additive_chime,
    biquad_bandpass,
    biquad_highpass,
    biquad_lowpass,
    fm_bell,
    karplus_strong,
    make_rng,
    master_sound,
    mix_layers,
    modal_body,
    modal_material,
    place_note,
    sub_layer,
    time_axis,
    transient_burst,
)


@dataclass
class SoundSpec:
    sound_id: str
    game: str
    group: str  # 'sfx', 'jingle', 'soft'
    recipe: str


def _play_motif(
    notes_hz: List[float],
    step_s: float,
    note_fn: Callable[[float, float], np.ndarray],
    note_dur: float,
    tail_s: float = 0.25,
) -> np.ndarray:
    total_dur = len(notes_hz) * step_s + note_dur + tail_s
    buf = np.zeros(int(round(total_dur * SR)), dtype=np.float64)
    for i, f in enumerate(notes_hz):
        n = note_fn(f, note_dur)
        place_note(buf, n, i * step_s)
    return buf


def _motif_set(
    prefix: str,
    game: str,
    instrument_desc: str,
    note_fn: Callable[[float, float], np.ndarray],
    eq_bands: Tuple[Tuple[float, float, float], ...] = (),
    reverb_wet: float = 0.18,
    sat: float = 1.3,
) -> List[Tuple[SoundSpec, np.ndarray]]:
    out: List[Tuple[SoundSpec, np.ndarray]] = []
    # Start: 4-note ascending C5-E5-G5-C6
    s_raw = _play_motif([523.25, 659.25, 783.99, 1046.50], 0.085, note_fn, 0.22, 0.18)
    s_mast = master_sound(s_raw, target_rms_db=-15.5, sat_drive=sat, reverb_wet=reverb_wet, eq_bands=eq_bands)
    out.append((SoundSpec(f"{prefix}_start", game, "jingle", f"4-note Homies start motif on {instrument_desc}"), s_mast))

    # Win: 5-note joyful C5-E5-G5-A5-C6 + octave shimmer
    w_raw = _play_motif([523.25, 659.25, 783.99, 880.00, 1046.50], 0.095, note_fn, 0.34, 0.28)
    chord = note_fn(523.25, 0.45) * 0.45 + note_fn(783.99, 0.45) * 0.4
    place_note(w_raw, chord, 4 * 0.095)
    w_mast = master_sound(w_raw, target_rms_db=-14.2, sat_drive=sat, reverb_wet=reverb_wet + 0.04, eq_bands=eq_bands)
    out.append((SoundSpec(f"{prefix}_win", game, "jingle", f"5-note Homies win fanfare on {instrument_desc}"), w_mast))

    # Lose: 3-note gentle G4-Eb4-C4
    l_raw = _play_motif([392.00, 311.13, 261.63], 0.14, note_fn, 0.28, 0.22)
    l_mast = master_sound(l_raw, target_rms_db=-16.0, sat_drive=sat, reverb_wet=reverb_wet, eq_bands=eq_bands)
    out.append((SoundSpec(f"{prefix}_lose", game, "jingle", f"3-note descending lose motif on {instrument_desc}"), l_mast))
    return out


def build_all_sounds() -> List[Tuple[SoundSpec, np.ndarray]]:
    rng = make_rng(42)
    items: List[Tuple[SoundSpec, np.ndarray]] = []

    # -------------------------------------------------------------------------
    # 1. APP-WIDE UI (Warm Kalimba / Toy Wood)
    # -------------------------------------------------------------------------
    def app_inst(f: float, d: float) -> np.ndarray:
        return additive_chime(d, f, decay_s=d * 0.9, amp=0.8) + modal_material(d, f, MATERIAL_WOOD, d * 0.6, rng) * 0.35

    for v in range(1, 5):
        pitch = 680.0 * (1.0 + (v - 2.5) * 0.045)
        dur = 0.075 + v * 0.004
        raw = mix_layers(
            transient_burst(rng, 0.010, 2400.0 + v * 120, 1.8, 0.7),
            modal_material(dur, pitch, MATERIAL_WOOD, 0.045, rng) * 0.8,
            sub_layer(dur, 180.0, 90.0, 0.035, 0.35),
        )
        items.append((
            SoundSpec(f"app_click_v{v}", "app", "sfx", f"Crisp wooden/pop UI click v{v}"),
            master_sound(raw, target_rms_db=-18.5, sat_drive=1.35, reverb_wet=0.08),
        ))

    for v in range(1, 3):
        f = 520.0 if v == 1 else 620.0
        raw = mix_layers(additive_chime(0.11, f, decay_s=0.08, amp=0.75), transient_burst(rng, 0.008, 1800.0, 1.4, 0.35))
        items.append((
            SoundSpec(f"app_tab_v{v}", "app", "sfx", f"Soft marimba tab switch v{v}"),
            master_sound(raw, target_rms_db=-18.5, sat_drive=1.2, reverb_wet=0.14),
        ))

    items.extend(_motif_set("app", "app", "warm kalimba & marimba", app_inst))

    # -------------------------------------------------------------------------
    # 2. LUDO (Warm wood & ceramic board game)
    # -------------------------------------------------------------------------
    def ludo_inst(f: float, d: float) -> np.ndarray:
        return modal_material(d, f, MATERIAL_WOOD, d * 0.85, rng) * 0.6 + additive_chime(d, f, d * 0.75, 0.5)

    for v in range(1, 5):
        f = 340.0 + (v - 1) * 28.0
        dur = 0.115 + v * 0.006
        raw = mix_layers(
            transient_burst(rng, 0.011, 1400.0 + v * 80, 1.5, 0.65),
            modal_material(dur, f, MATERIAL_WOOD, 0.075, rng) * 0.9,
            sub_layer(dur, 140.0, 68.0, 0.055, 0.45),
        )
        items.append((
            SoundSpec(f"ludo_step_v{v}", "ludo", "sfx", f"Warm marimba wooden token step v{v}"),
            master_sound(raw, target_rms_db=-18.0, sat_drive=1.3, reverb_wet=0.14, eq_bands=((800, 1.0, 2.0),)),
        ))

    for v in range(1, 5):
        dur = 0.30 + v * 0.015
        buf = np.zeros(int(round(dur * SR)), dtype=np.float64)
        # 5-6 ceramic dice bounces inside wooden cup
        n_bounces = 5 + (v % 2)
        t_cur = 0.0
        for b in range(n_bounces):
            gap = 0.032 + b * 0.011 + rng.uniform(0.0, 0.008)
            bf = 950.0 + rng.uniform(-120, 180) + b * 40
            hit = mix_layers(
                transient_burst(rng, 0.009, 2600.0, 1.6, 0.7),
                modal_material(0.06, bf, MATERIAL_CERAMIC, 0.035, rng) * 0.85,
                modal_material(0.06, 260.0, MATERIAL_WOOD, 0.04, rng) * 0.35,
            )
            place_note(buf, hit * (0.95 - b * 0.1), t_cur)
            t_cur += gap
        items.append((
            SoundSpec(f"ludo_dice_v{v}", "ludo", "sfx", f"Ceramic dice rattle in wooden cup v{v}"),
            master_sound(buf, target_rms_db=-18.0, sat_drive=1.4, reverb_wet=0.16),
        ))

    # Ludo capture: cheeky ceramic knock + descending pitch slide
    t_cap = time_axis(0.34)
    slide_f = 580.0 * np.exp(-t_cap / 0.14) + 160.0
    slide = np.sin(2.0 * np.pi * np.cumsum(slide_f) / SR) * np.exp(-t_cap / 0.16)
    cap_raw = mix_layers(
        transient_burst(rng, 0.014, 2100.0, 1.5, 0.8),
        modal_material(0.34, 460.0, MATERIAL_CERAMIC, 0.12, rng) * 0.75,
        slide * 0.55,
        sub_layer(0.34, 150.0, 55.0, 0.14, 0.5),
    )
    items.append((
        SoundSpec("ludo_capture", "ludo", "sfx", "Cheeky ceramic knock + descending slide capture"),
        master_sound(cap_raw, target_rms_db=-17.2, sat_drive=1.45, reverb_wet=0.16),
    ))

    # Ludo home entry: proud warm 3-note ceramic chime
    home_raw = _play_motif([523.25, 659.25, 783.99], 0.08, lambda f, d: fm_bell(d, f, 1.5, 1.6, d * 0.85, 0.8), 0.28, 0.18)
    items.append((
        SoundSpec("ludo_home", "ludo", "sfx", "Proud 3-note ceramic home entry chime"),
        master_sound(home_raw, target_rms_db=-16.8, sat_drive=1.3, reverb_wet=0.20),
    ))

    items.extend(_motif_set("ludo", "ludo", "warm marimba & ceramic", ludo_inst))

    # -------------------------------------------------------------------------
    # 3. SNAKES & LADDERS (Playful woodblock, snake hiss, xylophone ladder)
    # -------------------------------------------------------------------------
    def snl_inst(f: float, d: float) -> np.ndarray:
        return modal_material(d, f, MATERIAL_WOOD, d * 0.7, rng) * 0.8 + additive_chime(d, f * 1.0, d * 0.5, 0.4)

    for v in range(1, 5):
        f = 620.0 + (v - 1) * 42.0
        dur = 0.095 + v * 0.005
        raw = mix_layers(
            transient_burst(rng, 0.009, 2300.0, 1.9, 0.7),
            modal_material(dur, f, MATERIAL_WOOD, 0.055, rng) * 0.95,
            sub_layer(dur, 170.0, 85.0, 0.04, 0.3),
        )
        items.append((
            SoundSpec(f"snl_step_v{v}", "snl", "sfx", f"Playful hollow woodblock step v{v}"),
            master_sound(raw, target_rms_db=-18.0, sat_drive=1.35, reverb_wet=0.14),
        ))

    for v in range(1, 5):
        dur = 0.25 + v * 0.012
        buf = np.zeros(int(round(dur * SR)), dtype=np.float64)
        for b in range(4):
            bf = 740.0 + rng.uniform(-90, 120)
            hit = mix_layers(transient_burst(rng, 0.008, 2100.0, 1.5, 0.65), modal_material(0.055, bf, MATERIAL_WOOD, 0.032, rng) * 0.8)
            place_note(buf, hit * (1.0 - b * 0.14), b * (0.042 + v * 0.003))
        items.append((
            SoundSpec(f"snl_dice_v{v}", "snl", "sfx", f"Wooden dice tumble v{v}"),
            master_sound(buf, target_rms_db=-18.0, sat_drive=1.35, reverb_wet=0.14),
        ))

    # Snake hiss + slither slide
    t_sn = time_axis(0.60)
    sibilant = biquad_bandpass(rng.standard_normal(len(t_sn)), 4600.0, 1.6, SR)
    rattle_lfo = 0.65 + 0.35 * np.sin(2.0 * np.pi * 18.0 * t_sn)
    hiss_env = ad_env(len(t_sn), 0.03, 0.45, sr=SR)
    slither_f = 620.0 * np.exp(-t_sn / 0.25) + 130.0
    slither = np.sin(2.0 * np.pi * np.cumsum(slither_f) / SR + 0.6 * np.sin(2.0 * np.pi * 12.0 * t_sn)) * np.exp(-t_sn / 0.32)
    snake_raw = sibilant * rattle_lfo * hiss_env * 0.85 + slither * 0.45
    items.append((
        SoundSpec("snl_snake", "snl", "sfx", "Sibilant snake hiss + slithering slide"),
        master_sound(snake_raw, target_rms_db=-17.5, sat_drive=1.25, reverb_wet=0.15),
    ))

    # Ladder climb: 6 rising wooden xylophone notes
    ladder_scale = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50]
    for idx, f in enumerate(ladder_scale, start=1):
        raw = mix_layers(
            transient_burst(rng, 0.009, 2500.0, 1.7, 0.6),
            modal_material(0.14, f, MATERIAL_WOOD, 0.09, rng) * 0.9,
            additive_chime(0.14, f, 0.09, 0.45),
        )
        items.append((
            SoundSpec(f"snl_ladder_{idx}", "snl", "sfx", f"Rising wooden ladder rung note {idx}/6"),
            master_sound(raw, target_rms_db=-17.5, sat_drive=1.3, reverb_wet=0.15),
        ))

    items.extend(_motif_set("snl", "snl", "playful woodblock & xylophone", snl_inst, eq_bands=((1400, 1.0, 2.0),)))

    # -------------------------------------------------------------------------
    # 4. CARROM (Polished wood & glass, striker, coin clacks, pocket, queen)
    # -------------------------------------------------------------------------
    def carrom_inst(f: float, d: float) -> np.ndarray:
        return modal_material(d, f, MATERIAL_GLASS, d * 0.85, rng) * 0.65 + modal_material(d, f * 0.5, MATERIAL_WOOD, d * 0.7, rng) * 0.4

    for lvl, f_base, dur, rms_t in [("soft", 1350.0, 0.11, -19.5), ("med", 1650.0, 0.13, -17.8), ("hard", 1980.0, 0.15, -16.2)]:
        raw = mix_layers(
            transient_burst(rng, 0.010, 3400.0, 1.5, 0.85),
            modal_material(dur, f_base, MATERIAL_GLASS, 0.065, rng) * 0.85,
            modal_material(dur, 320.0, MATERIAL_WOOD, 0.07, rng) * 0.4,
            sub_layer(dur, 160.0, 75.0, 0.05, 0.35),
        )
        items.append((
            SoundSpec(f"carrom_flick_{lvl}", "carrom", "sfx", f"Acrylic striker flick ({lvl})"),
            master_sound(raw, target_rms_db=rms_t, sat_drive=1.4, reverb_wet=0.12),
        ))

    for lvl, amp_scale, rms_t in [("soft", 0.6, -19.8), ("med", 0.85, -17.8), ("hard", 1.1, -16.0)]:
        for v in range(1, 5):
            f = (1950.0 if lvl == "soft" else 2250.0 if lvl == "med" else 2550.0) + (v - 2.5) * 95.0
            dur = 0.095 + v * 0.006
            raw = mix_layers(
                transient_burst(rng, 0.008, 3800.0, 1.6, 0.9 * amp_scale),
                modal_material(dur, f, MATERIAL_GLASS, 0.055, rng) * 0.95 * amp_scale,
                modal_material(dur, f * 0.58, MATERIAL_WOOD, 0.045, rng) * 0.35,
            )
            items.append((
                SoundSpec(f"carrom_clack_{lvl}_v{v}", "carrom", "soft" if lvl == "soft" else "sfx", f"Glass/acrylic coin clack ({lvl}) v{v}"),
                master_sound(raw, target_rms_db=rms_t, sat_drive=1.35, reverb_wet=0.11),
            ))

    # Pocket drop
    pock_raw = (
        sub_layer(0.30, 130.0, 48.0, 0.16, 0.8)
        + modal_material(0.30, 210.0, MATERIAL_WOOD, 0.14, rng) * 0.7
        + biquad_bandpass(rng.standard_normal(int(0.30 * SR)), 700.0, 1.5, SR) * ad_env(int(0.30 * SR), 0.005, 0.12) * 0.45
    )
    items.append((
        SoundSpec("carrom_pocket", "carrom", "sfx", "Deep wooden pocket drop thump"),
        master_sound(pock_raw, target_rms_db=-17.2, sat_drive=1.4, reverb_wet=0.16),
    ))

    # Queen special chime
    q_raw = _play_motif([880.0, 1174.66, 1567.98], 0.065, lambda f, d: fm_bell(d, f, 1.414, 2.2, d * 0.9, 0.8), 0.32, 0.2)
    items.append((
        SoundSpec("carrom_queen", "carrom", "sfx", "Shimmering glass-bell Queen pocket chime"),
        master_sound(q_raw, target_rms_db=-16.5, sat_drive=1.25, reverb_wet=0.22),
    ))

    # Foul buzz
    t_f = time_axis(0.28)
    foul_raw = (
        np.tanh(2.5 * np.sin(2.0 * np.pi * 135.0 * t_f)) * 0.6
        + np.sin(2.0 * np.pi * 141.0 * t_f) * 0.5
    ) * ad_env(len(t_f), 0.008, 0.24)
    items.append((
        SoundSpec("carrom_foul", "carrom", "sfx", "Dull wooden/saw foul buzz"),
        master_sound(foul_raw, target_rms_db=-17.8, sat_drive=1.5, reverb_wet=0.08),
    ))

    items.extend(_motif_set("carrom", "carrom", "polished glass & wood", carrom_inst, eq_bands=((2400, 1.0, 2.5),)))

    # -------------------------------------------------------------------------
    # 5. BATTLESHIP (Naval & metallic: sonar, cannon, splash, hit, sink)
    # -------------------------------------------------------------------------
    def naval_inst(f: float, d: float) -> np.ndarray:
        return fm_bell(d, f * 0.75, 1.73, 2.6, d * 0.9, 0.75) + modal_material(d, f * 0.75, MATERIAL_METAL, d * 0.85, rng) * 0.45

    # Sonar ping
    sonar_raw = fm_bell(0.50, 988.0, 1.0, 0.5, 0.42, 0.85) + modal_material(0.50, 988.0, MATERIAL_METAL, 0.35, rng) * 0.3
    items.append((
        SoundSpec("battleship_sonar", "battleship", "sfx", "Metallic submarine sonar ping"),
        master_sound(sonar_raw, target_rms_db=-17.5, sat_drive=1.2, reverb_wet=0.28, room_scale=0.8),
    ))

    # Cannon boom
    t_c = time_axis(0.42)
    blast = biquad_lowpass(rng.standard_normal(len(t_c)), 520.0, 0.8, SR) * ad_env(len(t_c), 0.002, 0.28)
    can_raw = mix_layers(sub_layer(0.42, 135.0, 40.0, 0.26, 0.95), blast * 0.85, transient_burst(rng, 0.015, 900.0, 1.0, 0.7))
    items.append((
        SoundSpec("battleship_cannon", "battleship", "sfx", "Heavy naval cannon boom"),
        master_sound(can_raw, target_rms_db=-16.2, sat_drive=1.65, reverb_wet=0.22),
    ))

    # Water splash (miss)
    t_m = time_axis(0.44)
    sp_noise = biquad_bandpass(rng.standard_normal(len(t_m)), 1400.0, 0.9, SR) * ad_env(len(t_m), 0.01, 0.34)
    bub_f = 320.0 + 180.0 * np.sin(2.0 * np.pi * 16.0 * t_m)
    bubbles = np.sin(2.0 * np.pi * np.cumsum(bub_f) / SR) * ad_env(len(t_m), 0.02, 0.28) * 0.4
    miss_raw = sp_noise * 0.85 + bubbles + sub_layer(0.44, 160.0, 70.0, 0.09, 0.35)
    items.append((
        SoundSpec("battleship_miss", "battleship", "sfx", "Water splash + bubbles for miss"),
        master_sound(miss_raw, target_rms_db=-18.0, sat_drive=1.25, reverb_wet=0.18),
    ))

    # Heavy explosion (hit)
    t_h = time_axis(0.55)
    debris = biquad_lowpass(rng.standard_normal(len(t_h)), 1800.0, 0.7, SR) * ad_env(len(t_h), 0.003, 0.42)
    hit_raw = mix_layers(
        sub_layer(0.55, 115.0, 36.0, 0.36, 1.0),
        debris * 0.85,
        modal_material(0.55, 220.0, MATERIAL_METAL, 0.25, rng) * 0.5,
        transient_burst(rng, 0.018, 1200.0, 1.0, 0.85),
    )
    items.append((
        SoundSpec("battleship_hit", "battleship", "sfx", "Heavy metallic hull explosion"),
        master_sound(hit_raw, target_rms_db=-15.8, sat_drive=1.7, reverb_wet=0.24),
    ))

    # Long sinking sound
    t_sk = time_axis(1.0)
    groan_f = 190.0 * np.exp(-t_sk / 0.7) + 55.0
    groan = modal_material(1.0, 140.0, MATERIAL_METAL, 0.65, rng) * 0.55 + np.sin(2.0 * np.pi * np.cumsum(groan_f) / SR) * ad_env(len(t_sk), 0.05, 0.85) * 0.5
    rumble = biquad_lowpass(rng.standard_normal(len(t_sk)), 380.0, 0.8, SR) * ad_env(len(t_sk), 0.04, 0.85) * 0.7
    bub_sk = biquad_bandpass(rng.standard_normal(len(t_sk)), 900.0, 2.2, SR) * (0.5 + 0.5 * np.sin(2.0 * np.pi * 11.0 * t_sk)) * ad_env(len(t_sk), 0.1, 0.8) * 0.45
    items.append((
        SoundSpec("battleship_sink", "battleship", "sfx", "Long metallic groan + bubbles sinking"),
        master_sound(groan + rumble + bub_sk, target_rms_db=-16.5, sat_drive=1.45, reverb_wet=0.26, room_scale=0.8),
    ))

    items.extend(_motif_set("battleship", "battleship", "naval metallic brass", naval_inst, eq_bands=((450, 1.0, 2.5),)))

    # -------------------------------------------------------------------------
    # 6. PEN FIGHT (Plastic & desk sounds)
    # -------------------------------------------------------------------------
    def pen_inst(f: float, d: float) -> np.ndarray:
        return modal_material(d, f, MATERIAL_PLASTIC, d * 0.7, rng) * 0.75 + additive_chime(d, f, d * 0.55, 0.4)

    for lvl, f_b, rms_t in [("soft", 920.0, -19.2), ("med", 1180.0, -17.6), ("hard", 1480.0, -16.0)]:
        raw = mix_layers(
            transient_burst(rng, 0.009, 3200.0, 1.8, 0.9),
            modal_material(0.11, f_b, MATERIAL_PLASTIC, 0.055, rng) * 0.85,
            sub_layer(0.11, 175.0, 80.0, 0.045, 0.35),
        )
        items.append((
            SoundSpec(f"pen_flick_{lvl}", "pen_fight", "sfx", f"Plastic pen-cap flick snap ({lvl})"),
            master_sound(raw, target_rms_db=rms_t, sat_drive=1.4, reverb_wet=0.10),
        ))

    for v in range(1, 5):
        dur = 0.17 + v * 0.01
        buf = np.zeros(int(round(dur * SR)), dtype=np.float64)
        for b in range(3):
            pf = 1050.0 + rng.uniform(-120, 180) + v * 45
            hit = mix_layers(transient_burst(rng, 0.008, 2800.0, 1.5, 0.75), modal_material(0.06, pf, MATERIAL_PLASTIC, 0.035, rng) * 0.85)
            place_note(buf, hit * (1.0 - b * 0.22), b * (0.032 + v * 0.004))
        items.append((
            SoundSpec(f"pen_clatter_v{v}", "pen_fight", "sfx", f"Plastic pen-on-desk clatter v{v}"),
            master_sound(buf, target_rms_db=-17.8, sat_drive=1.35, reverb_wet=0.12),
        ))

    # Fall off table
    t_pf = time_axis(0.50)
    wh_f = 950.0 * np.exp(-t_pf / 0.22) + 180.0
    wh = np.sin(2.0 * np.pi * np.cumsum(wh_f) / SR) * ad_env(len(t_pf), 0.01, 0.35) * 0.55
    floor_hit = mix_layers(modal_material(0.15, 780.0, MATERIAL_PLASTIC, 0.06, rng) * 0.8, transient_burst(rng, 0.01, 2400.0, 1.4, 0.7))
    buf_pf = wh.copy()
    place_note(buf_pf, floor_hit, 0.31)
    items.append((
        SoundSpec("pen_fall", "pen_fight", "sfx", "Comic slide-off-table whistle + floor clatter"),
        master_sound(buf_pf, target_rms_db=-17.2, sat_drive=1.35, reverb_wet=0.16),
    ))

    # Comic round win
    rw_raw = _play_motif([587.33, 739.99, 880.00, 1174.66], 0.07, pen_inst, 0.18, 0.14)
    items.append((
        SoundSpec("pen_round_win", "pen_fight", "jingle", "Snappy comic desk-xylophone round win"),
        master_sound(rw_raw, target_rms_db=-15.5, sat_drive=1.3, reverb_wet=0.16),
    ))

    items.extend(_motif_set("pen", "pen_fight", "crisp plastic & desk xylophone", pen_inst))

    # -------------------------------------------------------------------------
    # 7. CONNECT FOUR (Hard plastic disc drop with 2 small bounces, rack click)
    # -------------------------------------------------------------------------
    def c4_inst(f: float, d: float) -> np.ndarray:
        return modal_material(d, f, MATERIAL_PLASTIC, d * 0.75, rng) * 0.65 + additive_chime(d, f, d * 0.65, 0.5)

    for v in range(1, 5):
        dur = 0.28 + v * 0.01
        buf = np.zeros(int(round(dur * SR)), dtype=np.float64)
        f_disc = 820.0 + v * 35.0
        for b, (t_b, amp_b) in enumerate([(0.0, 1.0), (0.095 + v * 0.005, 0.48), (0.165 + v * 0.008, 0.22)]):
            hit = mix_layers(
                transient_burst(rng, 0.009, 2700.0, 1.6, 0.8 * amp_b),
                modal_material(0.08, f_disc + b * 45, MATERIAL_PLASTIC, 0.045, rng) * 0.9 * amp_b,
                sub_layer(0.08, 160.0, 75.0, 0.04, 0.4 * amp_b),
            )
            place_note(buf, hit, t_b)
        items.append((
            SoundSpec(f"connect4_drop_v{v}", "connect4", "sfx", f"Hard plastic disc drop + 2 bounces v{v}"),
            master_sound(buf, target_rms_db=-17.5, sat_drive=1.4, reverb_wet=0.12),
        ))

    for v in range(1, 3):
        raw = mix_layers(transient_burst(rng, 0.007, 3200.0 + v * 300, 1.9, 0.75), modal_material(0.075, 1150.0 + v * 120, MATERIAL_PLASTIC, 0.035, rng) * 0.7)
        items.append((
            SoundSpec(f"connect4_settle_v{v}", "connect4", "sfx", f"Plastic rack-settle click v{v}"),
            master_sound(raw, target_rms_db=-18.5, sat_drive=1.35, reverb_wet=0.10),
        ))

    items.extend(_motif_set("connect4", "connect4", "bright plastic chime", c4_inst))

    # -------------------------------------------------------------------------
    # 8. PARTY / WYR / WORD RUSH / BLUFF (Modern pop UI sounds)
    # -------------------------------------------------------------------------
    def party_inst(f: float, d: float) -> np.ndarray:
        return fm_bell(d, f, 2.0, 1.2, d * 0.85, 0.7) + additive_chime(d, f, d * 0.7, 0.45)

    for v in range(1, 5):
        t_p = time_axis(0.085)
        f_sw = (420.0 + v * 45) * np.exp(t_p / 0.045)
        pop = np.sin(2.0 * np.pi * np.cumsum(f_sw) / SR) * ad_env(len(t_p), 0.002, 0.06)
        raw = mix_layers(pop * 0.85, transient_burst(rng, 0.008, 2200.0, 1.5, 0.4))
        items.append((
            SoundSpec(f"party_pop_v{v}", "party", "sfx", f"Modern bubbly pop vote/tap v{v}"),
            master_sound(raw, target_rms_db=-18.0, sat_drive=1.25, reverb_wet=0.12),
        ))

    # Reveal swoosh
    t_sw = time_axis(0.30)
    sw_n = biquad_bandpass(rng.standard_normal(len(t_sw)), 1800.0, 1.1, SR)
    sw_env = np.sin(np.pi * t_sw / 0.30) ** 1.5
    sw_tone = np.sin(2.0 * np.pi * np.cumsum(400.0 + 700.0 * (t_sw / 0.30)) / SR) * 0.25
    items.append((
        SoundSpec("party_swoosh", "party", "sfx", "Airy filtered reveal swoosh"),
        master_sound((sw_n * 0.85 + sw_tone) * sw_env, target_rms_db=-18.0, sat_drive=1.2, reverb_wet=0.18),
    ))

    # Timer ticks speeding up (slow, fast, urgent)
    for tag, f_tk, dur_tk in [("slow", 1100.0, 0.075), ("fast", 1480.0, 0.068), ("urgent", 1920.0, 0.060)]:
        raw = mix_layers(transient_burst(rng, 0.007, f_tk * 2.1, 2.2, 0.85), modal_material(dur_tk, f_tk, MATERIAL_PLASTIC, 0.03, rng) * 0.75)
        items.append((
            SoundSpec(f"party_tick_{tag}", "party", "sfx", f"Pop timer tick ({tag})"),
            master_sound(raw, target_rms_db=-18.2, sat_drive=1.3, reverb_wet=0.08),
        ))

    # Correct ding
    cor_raw = _play_motif([659.25, 987.77], 0.075, lambda f, d: fm_bell(d, f, 1.414, 1.8, d * 0.85, 0.8), 0.26, 0.14)
    items.append((
        SoundSpec("party_correct", "party", "sfx", "Bright 2-note pop correct ding"),
        master_sound(cor_raw, target_rms_db=-16.5, sat_drive=1.25, reverb_wet=0.18),
    ))

    # Wrong buzz
    t_wr = time_axis(0.30)
    wr_raw = (np.tanh(2.2 * np.sin(2.0 * np.pi * 165.0 * t_wr)) * 0.6 + np.sin(2.0 * np.pi * 174.0 * t_wr) * 0.5) * ad_env(len(t_wr), 0.006, 0.25)
    items.append((
        SoundSpec("party_wrong", "party", "sfx", "Soft comic wrong buzz"),
        master_sound(wr_raw, target_rms_db=-17.8, sat_drive=1.4, reverb_wet=0.10),
    ))

    items.extend(_motif_set("party", "party", "modern pop synth-bell", party_inst, eq_bands=((2200, 1.0, 2.0),)))

    # -------------------------------------------------------------------------
    # 9. ROLL QUEST / BOUNCE (Rubbery boing, sparkly pickups, hazard, checkpoint)
    # -------------------------------------------------------------------------
    def bounce_inst(f: float, d: float) -> np.ndarray:
        return fm_bell(d, f, 1.5, 1.9, d * 0.85, 0.75) + additive_chime(d, f, d * 0.7, 0.4)

    for tag, f0, f1 in [("low", 170.0, 340.0), ("med", 230.0, 480.0), ("high", 310.0, 640.0)]:
        t_b = time_axis(0.18)
        f_inst = f0 + (f1 - f0) * (1.0 - np.exp(-t_b / 0.045)) + 25.0 * np.sin(2.0 * np.pi * 22.0 * t_b)
        boing = np.sin(2.0 * np.pi * np.cumsum(f_inst) / SR) * ad_env(len(t_b), 0.003, 0.14)
        raw = mix_layers(boing * 0.85, transient_burst(rng, 0.01, 1400.0, 1.4, 0.35), sub_layer(0.18, f0 * 0.7, f0 * 0.45, 0.07, 0.3))
        items.append((
            SoundSpec(f"bounce_boing_{tag}", "bounce", "sfx", f"Rubbery boing ({tag} height)"),
            master_sound(raw, target_rms_db=-17.8, sat_drive=1.35, reverb_wet=0.14),
        ))

    pickup_notes = [659.25, 783.99, 987.77, 1174.66, 1318.51]
    for idx, f in enumerate(pickup_notes, start=1):
        raw = fm_bell(0.20, f, 2.0, 2.4, 0.17, 0.8) + additive_chime(0.20, f * 1.5, 0.14, 0.35)
        items.append((
            SoundSpec(f"bounce_pickup_{idx}", "bounce", "sfx", f"Sparkly crystal pickup chime {idx}/5"),
            master_sound(raw, target_rms_db=-17.2, sat_drive=1.2, reverb_wet=0.20),
        ))

    # Hazard hit
    t_hz = time_axis(0.28)
    hz_raw = mix_layers(
        sub_layer(0.28, 150.0, 48.0, 0.16, 0.8),
        np.tanh(3.0 * np.sin(2.0 * np.pi * (240.0 * np.exp(-t_hz / 0.12) + 80.0) * t_hz)) * ad_env(len(t_hz), 0.002, 0.22) * 0.6,
        transient_burst(rng, 0.014, 2200.0, 1.2, 0.6),
    )
    items.append((
        SoundSpec("bounce_hazard", "bounce", "sfx", "Spiky hazard zap + rubbery thud"),
        master_sound(hz_raw, target_rms_db=-16.8, sat_drive=1.55, reverb_wet=0.14),
    ))

    # Checkpoint
    cp_raw = _play_motif([587.33, 739.99, 880.00], 0.075, lambda f, d: fm_bell(d, f, 1.414, 1.8, d * 0.85, 0.8), 0.24, 0.15)
    items.append((
        SoundSpec("bounce_checkpoint", "bounce", "sfx", "Warm 3-note checkpoint chime"),
        master_sound(cp_raw, target_rms_db=-16.5, sat_drive=1.25, reverb_wet=0.20),
    ))

    items.extend(_motif_set("bounce", "bounce", "sparkly arcade synth-bell", bounce_inst))

    # -------------------------------------------------------------------------
    # 10. CORNHOLE (Soft cloth whoosh, heavy bag thud, hole whump, bump, slide)
    # -------------------------------------------------------------------------
    def cornhole_inst(f: float, d: float) -> np.ndarray:
        return karplus_strong(d, f, rng, damping=0.993, brightness=0.52, amp=0.9)

    for lvl, f_w, dur_w, rms_t in [("soft", 650.0, 0.20, -20.0), ("med", 850.0, 0.22, -18.5), ("hard", 1100.0, 0.24, -17.0)]:
        t_w = time_axis(dur_w)
        wh = biquad_bandpass(rng.standard_normal(len(t_w)), f_w, 0.9, SR) * (np.sin(np.pi * t_w / dur_w) ** 1.3)
        items.append((
            SoundSpec(f"cornhole_whoosh_{lvl}", "cornhole", "soft" if lvl == "soft" else "sfx", f"Soft cloth bag air whoosh ({lvl})"),
            master_sound(wh, target_rms_db=rms_t, sat_drive=1.15, reverb_wet=0.12),
        ))

    for v in range(1, 5):
        dur = 0.18 + v * 0.008
        t_th = time_axis(dur)
        beans = biquad_bandpass(rng.standard_normal(len(t_th)), 520.0 + v * 45, 1.1, SR) * ad_env(len(t_th), 0.004, 0.10)
        raw = mix_layers(
            sub_layer(dur, 118.0 + v * 6, 44.0, 0.11, 0.9),
            modal_material(dur, 175.0 + v * 12, MATERIAL_WOOD, 0.085, rng) * 0.65,
            beans * 0.55,
            transient_burst(rng, 0.012, 750.0, 1.2, 0.5),
        )
        items.append((
            SoundSpec(f"cornhole_thud_v{v}", "cornhole", "sfx", f"Heavy beanbag-on-plywood thud v{v}"),
            master_sound(raw, target_rms_db=-17.0, sat_drive=1.5, reverb_wet=0.14),
        ))

    # Hole drop whump
    hole_raw = sub_layer(0.28, 105.0, 40.0, 0.18, 0.95) + modal_material(0.28, 155.0, MATERIAL_WOOD, 0.14, rng) * 0.5
    items.append((
        SoundSpec("cornhole_hole", "cornhole", "sfx", "Soft deep hole-drop whump"),
        master_sound(hole_raw, target_rms_db=-17.2, sat_drive=1.4, reverb_wet=0.18),
    ))

    # Bag-on-bag bumps
    for v in range(1, 3):
        t_bb = time_axis(0.15)
        beans = biquad_lowpass(rng.standard_normal(len(t_bb)), 650.0 + v * 90, 0.9, SR) * ad_env(len(t_bb), 0.005, 0.09)
        raw = sub_layer(0.15, 125.0 + v * 15, 55.0, 0.09, 0.75) + beans * 0.65
        items.append((
            SoundSpec(f"cornhole_bump_v{v}", "cornhole", "sfx", f"Soft bag-on-bag bump v{v}"),
            master_sound(raw, target_rms_db=-18.0, sat_drive=1.35, reverb_wet=0.12),
        ))

    # Knock-off slide
    t_sl = time_axis(0.24)
    sl_n = biquad_bandpass(rng.standard_normal(len(t_sl)), 950.0, 1.0, SR) * ad_env(len(t_sl), 0.01, 0.18)
    raw_sl = sl_n * 0.75 + modal_material(0.24, 190.0, MATERIAL_WOOD, 0.12, rng) * 0.35
    items.append((
        SoundSpec("cornhole_slide", "cornhole", "sfx", "Canvas-on-wood knock-off slide"),
        master_sound(raw_sl, target_rms_db=-18.2, sat_drive=1.25, reverb_wet=0.14),
    ))

    items.extend(_motif_set("cornhole", "cornhole", "warm plucked acoustic string", cornhole_inst))

    # -------------------------------------------------------------------------
    # 11. BOWLING (Lane rumble swell+fade, pin crash, gutter, spare ding)
    # -------------------------------------------------------------------------
    def bowling_inst(f: float, d: float) -> np.ndarray:
        return additive_chime(d, f, d * 0.8, 0.75) + modal_material(d, f * 0.5, MATERIAL_WOOD, d * 0.7, rng) * 0.45

    for lvl, cutoff, rms_t in [("soft", 260.0, -19.2), ("med", 340.0, -17.6), ("hard", 430.0, -16.2)]:
        dur = 0.65
        t_r = time_axis(dur)
        swell = np.sin(np.pi * (t_r / dur)) ** 1.1
        rumble = biquad_lowpass(rng.standard_normal(len(t_r)), cutoff, 0.8, SR) * swell
        wood_roll = modal_material(dur, 115.0, MATERIAL_WOOD, 0.5, rng) * 0.25 * swell
        items.append((
            SoundSpec(f"bowling_roll_{lvl}", "bowling", "soft" if lvl == "soft" else "sfx", f"Alley lane rumble swell & fade ({lvl})"),
            master_sound(rumble * 0.9 + wood_roll, target_rms_db=rms_t, sat_drive=1.4, reverb_wet=0.18),
        ))

    # Strike: massive 10-pin crash
    buf_st = np.zeros(int(0.70 * SR), dtype=np.float64)
    place_note(buf_st, sub_layer(0.45, 110.0, 38.0, 0.28, 0.95), 0.0)
    for p in range(14):
        t_p = rng.uniform(0.0, 0.22)
        pf = rng.uniform(650.0, 1450.0)
        clack = mix_layers(transient_burst(rng, 0.009, 2600.0, 1.5, 0.7), modal_material(0.16, pf, MATERIAL_WOOD, 0.11, rng) * 0.8)
        place_note(buf_st, clack * rng.uniform(0.5, 1.0), t_p)
    items.append((
        SoundSpec("bowling_strike", "bowling", "sfx", "Massive layered 10-pin hardwood strike crash"),
        master_sound(buf_st, target_rms_db=-15.5, sat_drive=1.6, reverb_wet=0.24, room_scale=0.78),
    ))

    # Few pins
    for v in range(1, 3):
        buf_fp = np.zeros(int(0.38 * SR), dtype=np.float64)
        for p in range(3 + v):
            t_p = rng.uniform(0.0, 0.12)
            pf = rng.uniform(700.0, 1250.0)
            clack = mix_layers(transient_burst(rng, 0.008, 2200.0, 1.5, 0.6), modal_material(0.14, pf, MATERIAL_WOOD, 0.09, rng) * 0.75)
            place_note(buf_fp, clack * rng.uniform(0.55, 0.95), t_p)
        items.append((
            SoundSpec(f"bowling_pins_few_v{v}", "bowling", "sfx", f"Few wooden pins clack v{v}"),
            master_sound(buf_fp, target_rms_db=-17.5, sat_drive=1.45, reverb_wet=0.20),
        ))

    # Gutter rumble
    t_gt = time_axis(0.48)
    gt_raw = (
        biquad_bandpass(rng.standard_normal(len(t_gt)), 320.0, 1.2, SR) * ad_env(len(t_gt), 0.01, 0.4) * 0.8
        + modal_material(0.48, 180.0, MATERIAL_PLASTIC, 0.25, rng) * 0.5
    )
    items.append((
        SoundSpec("bowling_gutter", "bowling", "sfx", "Hollow gutter rattle & rumble"),
        master_sound(gt_raw, target_rms_db=-17.8, sat_drive=1.4, reverb_wet=0.18),
    ))

    # Spare ding
    sp_raw = _play_motif([783.99, 1046.50], 0.08, lambda f, d: fm_bell(d, f, 1.414, 1.9, d * 0.85, 0.8), 0.30, 0.16)
    items.append((
        SoundSpec("bowling_spare", "bowling", "sfx", "Bright 2-note brassy spare bell ding"),
        master_sound(sp_raw, target_rms_db=-16.5, sat_drive=1.3, reverb_wet=0.22),
    ))

    items.extend(_motif_set("bowling", "bowling", "arcade alley organ & chime", bowling_inst))

    # -------------------------------------------------------------------------
    # 12. CRANE TOWER RUSH / STACK (Heavy container thunk, perfect chime, creak, collapse)
    # -------------------------------------------------------------------------
    def stack_inst(f: float, d: float) -> np.ndarray:
        return modal_material(d, f, MATERIAL_METAL, d * 0.8, rng) * 0.55 + fm_bell(d, f, 1.5, 1.4, d * 0.8, 0.55)

    for v in range(1, 5):
        dur = 0.22 + v * 0.01
        raw = mix_layers(
            sub_layer(dur, 125.0 + v * 5, 42.0, 0.15, 0.95),
            modal_material(dur, 240.0 + v * 18, MATERIAL_METAL, 0.14, rng) * 0.75,
            transient_burst(rng, 0.012, 1800.0, 1.3, 0.75),
        )
        items.append((
            SoundSpec(f"stack_thunk_v{v}", "stack", "sfx", f"Heavy steel container thunk v{v}"),
            master_sound(raw, target_rms_db=-16.8, sat_drive=1.55, reverb_wet=0.16),
        ))

    perfect_scale = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50]
    for idx, f in enumerate(perfect_scale, start=1):
        raw = fm_bell(0.26, f, 1.414, 2.0, 0.22, 0.8) + modal_material(0.26, f * 0.5, MATERIAL_METAL, 0.15, rng) * 0.35
        items.append((
            SoundSpec(f"stack_perfect_{idx}", "stack", "sfx", f"Escalating steel-bell perfect chime {idx}/6"),
            master_sound(raw, target_rms_db=-16.5, sat_drive=1.3, reverb_wet=0.20),
        ))

    for v in range(1, 3):
        t_cr = time_axis(0.30)
        f_cr = 620.0 + v * 90 + 80.0 * np.sin(2.0 * np.pi * 14.0 * t_cr)
        cr = np.sin(2.0 * np.pi * np.cumsum(f_cr) / SR + 1.4 * np.sin(2.0 * np.pi * 190.0 * t_cr)) * ad_env(len(t_cr), 0.02, 0.24)
        items.append((
            SoundSpec(f"stack_creak_v{v}", "stack", "sfx", f"Creaking steel crane cable v{v}"),
            master_sound(cr * 0.7 + biquad_bandpass(rng.standard_normal(len(t_cr)), 1200.0, 2.0, SR) * 0.25, target_rms_db=-18.5, sat_drive=1.4, reverb_wet=0.16),
        ))

    # Collapse
    buf_col = np.zeros(int(0.80 * SR), dtype=np.float64)
    place_note(buf_col, sub_layer(0.55, 110.0, 35.0, 0.38, 1.0), 0.0)
    for k in range(8):
        t_k = k * 0.075 + rng.uniform(0.0, 0.025)
        mf = rng.uniform(180.0, 480.0)
        clang = mix_layers(transient_burst(rng, 0.012, 1900.0, 1.2, 0.8), modal_material(0.22, mf, MATERIAL_METAL, 0.18, rng) * 0.85)
        place_note(buf_col, clang * (1.0 - k * 0.08), t_k)
    items.append((
        SoundSpec("stack_collapse", "stack", "sfx", "Crashing steel container collapse"),
        master_sound(buf_col, target_rms_db=-15.8, sat_drive=1.65, reverb_wet=0.24),
    ))

    items.extend(_motif_set("stack", "stack", "industrial metallic vibraphone", stack_inst))

    # -------------------------------------------------------------------------
    # 13. TAP TUG-OF-WAR (Rope creak, tap grunts, crowd cheer, round win)
    # -------------------------------------------------------------------------
    def tug_inst(f: float, d: float) -> np.ndarray:
        return additive_chime(d, f, d * 0.8, 0.7) + modal_material(d, f * 0.5, MATERIAL_WOOD, d * 0.6, rng) * 0.45

    for v in range(1, 5):
        t_rc = time_axis(0.15)
        rc = biquad_bandpass(rng.standard_normal(len(t_rc)), 480.0 + v * 65, 2.2, SR) * ad_env(len(t_rc), 0.008, 0.11)
        fib = np.sin(2.0 * np.pi * (290.0 + v * 28) * t_rc + 0.8 * np.sin(2.0 * np.pi * 45.0 * t_rc)) * ad_env(len(t_rc), 0.005, 0.10) * 0.4
        items.append((
            SoundSpec(f"tug_creak_v{v}", "tug_of_war", "sfx", f"Hemp rope tension creak v{v}"),
            master_sound(rc * 0.8 + fib, target_rms_db=-18.2, sat_drive=1.4, reverb_wet=0.12),
        ))

    for v in range(1, 5):
        t_ef = time_axis(0.12)
        f_g = (195.0 + v * 16) * np.exp(-t_ef / 0.09)
        grunt = np.tanh(2.0 * np.sin(2.0 * np.pi * np.cumsum(f_g) / SR)) * ad_env(len(t_ef), 0.004, 0.09)
        grunt = biquad_bandpass(grunt, 680.0 + v * 50, 1.3, SR)
        puff = biquad_bandpass(rng.standard_normal(len(t_ef)), 1200.0, 1.4, SR) * ad_env(len(t_ef), 0.003, 0.07) * 0.45
        items.append((
            SoundSpec(f"tug_effort_v{v}", "tug_of_war", "sfx", f"Playful tap grunt/puff of effort v{v}"),
            master_sound(grunt * 0.8 + puff, target_rms_db=-17.8, sat_drive=1.35, reverb_wet=0.10),
        ))

    # Crowd cheer
    t_ch = time_axis(0.75)
    swell = np.sin(np.pi * (t_ch / 0.75)) ** 0.75
    crowd_n = biquad_bandpass(rng.standard_normal(len(t_ch)), 1150.0, 0.8, SR) * 0.75 + biquad_bandpass(rng.standard_normal(len(t_ch)), 2400.0, 1.1, SR) * 0.45
    voices = sum(np.sin(2.0 * np.pi * f * t_ch) * 0.16 for f in [261.63, 329.63, 392.00, 523.25])
    items.append((
        SoundSpec("tug_cheer", "tug_of_war", "jingle", "Formant crowd cheer + warm triad swell"),
        master_sound((crowd_n + voices) * swell, target_rms_db=-15.5, sat_drive=1.35, reverb_wet=0.24),
    ))

    # Round win
    trw = _play_motif([523.25, 659.25, 783.99, 1046.50], 0.075, tug_inst, 0.20, 0.15)
    items.append((
        SoundSpec("tug_round_win", "tug_of_war", "jingle", "Energetic stadium round win"),
        master_sound(trw, target_rms_db=-15.2, sat_drive=1.35, reverb_wet=0.18),
    ))

    items.extend(_motif_set("tug", "tug_of_war", "stadium brass & marimba", tug_inst))

    # -------------------------------------------------------------------------
    # 14. DOTS & BOXES (Pen pop, player-pitched box chimes, win run)
    # -------------------------------------------------------------------------
    def dots_inst(f: float, d: float) -> np.ndarray:
        return karplus_strong(d, f, rng, damping=0.992, brightness=0.65, amp=0.75) + additive_chime(d, f, d * 0.6, 0.35)

    for v in range(1, 5):
        t_dp = time_axis(0.085)
        f_dp = (540.0 + v * 55) * np.exp(t_dp / 0.035)
        pop = np.sin(2.0 * np.pi * np.cumsum(f_dp) / SR) * ad_env(len(t_dp), 0.002, 0.055)
        raw = mix_layers(pop * 0.8, transient_burst(rng, 0.007, 2900.0, 1.8, 0.55))
        items.append((
            SoundSpec(f"dots_pop_v{v}", "dots_and_boxes", "sfx", f"Satisfying felt-pen pop v{v}"),
            master_sound(raw, target_rms_db=-18.0, sat_drive=1.3, reverb_wet=0.10),
        ))

    p1_raw = _play_motif([523.25, 783.99], 0.065, lambda f, d: fm_bell(d, f, 1.5, 1.5, d * 0.85, 0.8), 0.20, 0.12)
    items.append((
        SoundSpec("dots_box_p1", "dots_and_boxes", "sfx", "Player 1 box claim chime (C5-G5)"),
        master_sound(p1_raw, target_rms_db=-16.8, sat_drive=1.25, reverb_wet=0.18),
    ))

    p2_raw = _play_motif([659.25, 987.77], 0.065, lambda f, d: fm_bell(d, f, 1.5, 1.5, d * 0.85, 0.8), 0.20, 0.12)
    items.append((
        SoundSpec("dots_box_p2", "dots_and_boxes", "sfx", "Player 2 box claim chime (E5-B5)"),
        master_sound(p2_raw, target_rms_db=-16.8, sat_drive=1.25, reverb_wet=0.18),
    ))

    items.extend(_motif_set("dots", "dots_and_boxes", "plucked string & chime", dots_inst, eq_bands=((2000, 1.0, 2.0),)))

    return items

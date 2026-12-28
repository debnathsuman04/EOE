#!/usr/bin/env python3
"""Strict structural, GDScript type-safety, asset, and OWASP MASVS validator for ECHOES OF EARTH v0.7.0."""

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ERRORS = []


def check_required_files():
    required = [
        "project.godot",
        "export_presets.cfg",
        "assets/icon.png",
        "assets/splash.png",
        "assets/shaders/piezolite_resonance.gdshader",
        "assets/audio/stem_ambient_wind.wav",
        "assets/audio/stem_exploration_piano.wav",
        "assets/audio/stem_tension_drone.wav",
        "assets/audio/stem_discovery_swell.wav",
        "assets/audio/sfx_step_gravel.wav",
        "assets/audio/sfx_step_metal.wav",
        "assets/audio/sfx_seismic_climax.wav",
        "assets/textures/particle_steam.png",
        "assets/textures/console_seismograph.png",
        "assets/textures/concrete_foundation_albedo.png",
        "assets/textures/concrete_foundation_normal.png",
        "assets/textures/pine_foliage_albedo.png",
        "assets/textures/title_top.png",
        "assets/textures/title_bottom.png",
        "assets/textures/corkboard_mystery.png",
        "assets/audio/sfx_title_shear.wav",
        "assets/audio/sfx_flashlight_click.wav",
        "assets/audio/amb_himalayan_wind.wav",
        "assets/audio/sfx_vault_unlock.wav",
        "scenes/level2_pine_ridge_ravine.tscn",
        "scripts/levels/level2_pine_ridge_ravine.gd",
        "scripts/ui/harmonic_tuner.gd",
        "scenes/playable_chapter1.tscn",
        "scripts/levels/playable_chapter1.gd",
        "assets/textures/menu_vista.png",
        "assets/textures/room1_study.png",
        "assets/textures/room2_ravine.png",
        "assets/textures/room3_chamber.png",
        "assets/audio/sfx_chime_1.wav",
        "assets/audio/sfx_chime_2.wav",
        "assets/audio/sfx_chime_3.wav",
        "assets/audio/sfx_chime_4.wav",
        "scenes/main_menu.tscn",
        "scenes/level1_outpost_zero.tscn",
        "scripts/core/game_state.gd",
        "scripts/core/audio_director.gd",
        "scripts/core/save_vault.gd",
        "scripts/ui/circular_joystick.gd",
        "scripts/ui/seismic_radar.gd",
        "scripts/ui/main_menu.gd",
        "scripts/levels/level1_outpost_zero.gd",
    ]
    for rel in required:
        p = ROOT / rel
        if not p.exists() or p.stat().st_size == 0:
            ERRORS.append(f"Missing or empty required file: {rel}")


def check_gdscript_strictness():
    # Catch unsafe := inference on Variant/untyped expressions before Godot CI even runs!
    for gd in sorted(ROOT.rglob("*.gd")):
        for lineno, line in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            if ":=" in stripped or "Array[" in stripped:
                ERRORS.append(f"Strict-typing guard: replace ':=' with explicit type in {gd.relative_to(ROOT)}:{lineno}: {stripped}")


def check_export_security():
    cfg = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    for rule in [
        'gradle_build/use_gradle_build=false',
        'gradle_build/min_sdk=""',
        'gradle_build/target_sdk=""',
        'permissions/internet=false',
        'permissions/camera=false',
        'permissions/record_audio=false',
        'permissions/access_fine_location=false',
        'permissions/read_external_storage=false',
        'permissions/write_external_storage=false',
    ]:
        if rule not in cfg:
            ERRORS.append(f"Export/MASVS rule violation: missing '{rule}' in export_presets.cfg")


def check_json():
    data = json.loads((ROOT / "assets/data/campaign_levels.json").read_text(encoding="utf-8"))
    chapters = data.get("chapters", [])
    total = sum(len(c.get("levels", [])) for c in chapters)
    if len(chapters) != 4 or total != 12:
        ERRORS.append(f"Expected 4 chapters & 12 levels, found {len(chapters)} & {total}")



def check_autoload_symbols():
    import re as _re
    autoload_files = {
        "GameState": ROOT / "scripts/core/game_state.gd",
        "AudioDirector": ROOT / "scripts/core/audio_director.gd",
        "SaveVault": ROOT / "scripts/core/save_vault.gd",
    }
    declared = {}
    for name, fpath in autoload_files.items():
        syms = set()
        for ln in fpath.read_text(encoding="utf-8").splitlines():
            m = _re.match(r"^(?:var|const|signal|func)\s+([A-Za-z_][A-Za-z0-9_]*)", ln)
            if m:
                syms.add(m.group(1))
        declared[name] = syms
    for gd in sorted(ROOT.rglob("*.gd")):
        for lineno, ln in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            if ln.strip().startswith("#"):
                continue
            for name, syms in declared.items():
                for m in _re.finditer(rf"{name}\.([A-Za-z_][A-Za-z0-9_]*)", ln):
                    if m.group(1) not in syms:
                        ERRORS.append(f"Undefined autoload member {name}.{m.group(1)} in {gd.relative_to(ROOT)}:{lineno}")


def check_autoload_arities():
    import re as _re
    autoload_files = {
        "GameState": ROOT / "scripts/core/game_state.gd",
        "AudioDirector": ROOT / "scripts/core/audio_director.gd",
        "SaveVault": ROOT / "scripts/core/save_vault.gd",
    }
    sigs = {}
    for name, fpath in autoload_files.items():
        sigs[name] = {}
        for ln in fpath.read_text(encoding="utf-8").splitlines():
            m = _re.match(r"^func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)", ln)
            if m:
                params = [x.strip() for x in m.group(2).split(",") if x.strip()]
                sigs[name][m.group(1)] = (sum(1 for x in params if "=" not in x), len(params))
    for gd in sorted(ROOT.rglob("*.gd")):
        for lineno, ln in enumerate(gd.read_text(encoding="utf-8").splitlines(), 1):
            if ln.strip().startswith("#"):
                continue
            for name, fdict in sigs.items():
                safe_ln = _re.sub(r'"(?:\\.|[^"\\])*"', '"S"', ln)
                for m in _re.finditer(rf"\b{name}\.([A-Za-z_][A-Za-z0-9_]*)\s*\(([^)]*)\)", safe_ln):
                    fn, arg_str = m.group(1), m.group(2).strip()
                    if fn in fdict:
                        clean_args = _re.sub(r'"[^"]*"', '"S"', arg_str); argc = 0 if not clean_args else len([a for a in clean_args.split(",")])
                        lo, hi = fdict[fn]
                        if not (lo <= argc <= hi):
                            ERRORS.append(f"Arity mismatch {name}.{fn} got {argc} args (expected {lo}..{hi}) in {gd.relative_to(ROOT)}:{lineno}")

def main():
    check_required_files()
    check_gdscript_strictness()
    check_autoload_symbols()
    check_autoload_arities()
    check_export_security()
    check_json()
    if ERRORS:
        print("VALIDATION FAILED:")
        for e in ERRORS:
            print("  -", e)
        sys.exit(1)
    print("ALL CHECKS PASSED: ECHOES OF EARTH v0.7.0 strictly validated.")


if __name__ == "__main__":
    main()

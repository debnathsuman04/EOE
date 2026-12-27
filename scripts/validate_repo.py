#!/usr/bin/env python3
"""Automated structural, asset, and OWASP MASVS security validator for ECHOES OF EARTH (Godot 4.3)."""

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
        "assets/shaders/piezolite_resonance.gdshader",
        "assets/audio/stem_ambient_wind.wav",
        "assets/audio/stem_exploration_piano.wav",
        "assets/audio/stem_tension_drone.wav",
        "assets/audio/stem_discovery_swell.wav",
        "scenes/main_menu.tscn",
        "scenes/level1_outpost_zero.tscn",
        "scripts/core/game_state.gd",
        "scripts/core/audio_director.gd",
        "scripts/core/save_vault.gd",
        "scripts/ui/main_menu.gd",
        "scripts/levels/level1_outpost_zero.gd",
    ]
    for rel in required:
        p = ROOT / rel
        if not p.exists() or p.stat().st_size == 0:
            ERRORS.append(f"Missing or empty required file: {rel}")


def check_export_security():
    cfg = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    must_be_false = [
        "permissions/internet=false",
        "permissions/camera=false",
        "permissions/record_audio=false",
        "permissions/access_fine_location=false",
        "permissions/read_external_storage=false",
        "permissions/write_external_storage=false",
    ]
    for rule in must_be_false:
        if rule not in cfg:
            ERRORS.append(f"OWASP MASVS violation: missing '{rule}' in export_presets.cfg")


def check_json():
    p = ROOT / "assets/data/campaign_levels.json"
    data = json.loads(p.read_text(encoding="utf-8"))
    chapters = data.get("chapters", [])
    total = sum(len(c.get("levels", [])) for c in chapters)
    if len(chapters) != 4 or total != 12:
        ERRORS.append(f"Expected 4 chapters & 12 levels, found {len(chapters)} & {total}")


def main():
    check_required_files()
    check_export_security()
    check_json()
    if ERRORS:
        print("VALIDATION FAILED:")
        for e in ERRORS:
            print("  -", e)
        sys.exit(1)
    print("ALL CHECKS PASSED: ECHOES OF EARTH v0.2.0 (Godot 4.3 Vulkan Mobile) verified.")


if __name__ == "__main__":
    main()

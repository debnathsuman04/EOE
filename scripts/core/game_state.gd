extends Node

signal curiosity_phase_changed(new_phase: String)
signal journal_unlocked(entry: Dictionary)
signal objective_changed(text: String)
signal level_completed(level_id: int)

var current_chapter: int = 1
var current_level: int = 1
var curiosity_phase: String = "Discover"
var current_objective: String = "Step inside Outpost Zero and tap the Field Recorder, Piezolite, or Seismic Console."

var camera_sensitivity: float = 0.28
var one_handed_mode: bool = false
var haptics_enabled: bool = true
var intro_played: bool = false
var graphics_preset: String = "Medium"

var journal_entries: Dictionary = {}
var completed_levels: Array = []

func set_curiosity_phase(phase: String) -> void:
    if curiosity_phase == phase:
        return
    curiosity_phase = phase
    curiosity_phase_changed.emit(phase)

func set_objective(text: String) -> void:
    current_objective = text
    objective_changed.emit(text)

func unlock_journal(id: String, title: String, summary: String, is_verified_science: bool) -> bool:
    if journal_entries.has(id):
        return false
    var entry: Dictionary = {
        "id": id,
        "title": title,
        "summary": summary,
        "is_verified_science": is_verified_science
    }
    journal_entries[id] = entry
    journal_unlocked.emit(entry)
    SaveVault.save_progress()
    return true

func mark_level_complete(level_id: int) -> void:
    if not completed_levels.has(level_id):
        completed_levels.append(level_id)
    set_curiosity_phase("Reveal")
    level_completed.emit(level_id)
    SaveVault.save_progress()

func apply_graphics_preset(preset: String) -> void:
    graphics_preset = preset
    var vp: Viewport = get_viewport()
    if vp == null:
        return
    match preset:
        "Low":
            vp.scaling_3d_scale = 0.75
        "Medium":
            vp.scaling_3d_scale = 0.90
        "High":
            vp.scaling_3d_scale = 1.0
        "Ultra":
            vp.scaling_3d_scale = 1.0
    SaveVault.save_progress()

func trigger_haptic(duration_ms: int = 25) -> void:
    if haptics_enabled and OS.has_feature("mobile"):
        Input.vibrate_handheld(duration_ms)

extends Node

const PRIMARY_PATH: String = "user://eoe_slot1.dat"
const BACKUP_PATH: String = "user://eoe_slot1.bak"
const TEMP_PATH: String = "user://eoe_slot1.tmp"
const INTEGRITY_SALT: String = "SuPraStudio::EOE::v0.3.0::OfflineFirst"

func _ready() -> void:
    load_progress()

func _compute_hash(payload_json: String) -> String:
    return (INTEGRITY_SALT + payload_json).sha256_text()

func save_progress() -> bool:
    var data: Dictionary = {
        "schema_version": 3,
        "chapter": GameState.current_chapter,
        "level": GameState.current_level,
        "curiosity_phase": GameState.curiosity_phase,
        "camera_sensitivity": GameState.camera_sensitivity,
        "one_handed_mode": GameState.one_handed_mode,
        "haptics_enabled": GameState.haptics_enabled,
        "graphics_preset": GameState.graphics_preset,
        "journal_entries": GameState.journal_entries,
        "completed_levels": GameState.completed_levels,
        "master_volume": AudioDirector.master_volume,
        "music_volume": AudioDirector.music_volume,
        "ambient_volume": AudioDirector.ambient_volume,
        "sfx_volume": AudioDirector.sfx_volume
    }
    var json_str: String = JSON.stringify(data)
    var envelope: String = JSON.stringify({
        "sha256": _compute_hash(json_str),
        "payload": json_str
    })

    var f: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(envelope)
    f.close()

    var dir: DirAccess = DirAccess.open("user://")
    if dir == null:
        return false
    if FileAccess.file_exists(PRIMARY_PATH):
        dir.copy(PRIMARY_PATH, BACKUP_PATH)
    dir.rename(TEMP_PATH, PRIMARY_PATH)
    return true

func load_progress() -> bool:
    if _try_load_file(PRIMARY_PATH):
        return true
    return _try_load_file(BACKUP_PATH)

func _try_load_file(path: String) -> bool:
    if not FileAccess.file_exists(path):
        return false
    var raw: String = FileAccess.get_file_as_string(path)
    var env = JSON.parse_string(raw)
    if typeof(env) != TYPE_DICTIONARY:
        return false
    var env_dict: Dictionary = env
    var payload_str: String = str(env_dict.get("payload", ""))
    var stored_hash: String = str(env_dict.get("sha256", ""))
    if _compute_hash(payload_str) != stored_hash:
        return false

    var parsed = JSON.parse_string(payload_str)
    if typeof(parsed) != TYPE_DICTIONARY:
        return false
    var data: Dictionary = parsed

    GameState.current_chapter = int(data.get("chapter", 1))
    GameState.current_level = int(data.get("level", 1))
    GameState.curiosity_phase = str(data.get("curiosity_phase", "Discover"))
    GameState.camera_sensitivity = float(data.get("camera_sensitivity", 0.28))
    GameState.one_handed_mode = bool(data.get("one_handed_mode", false))
    GameState.haptics_enabled = bool(data.get("haptics_enabled", true))
    GameState.graphics_preset = str(data.get("graphics_preset", "Medium"))
    var j_val = data.get("journal_entries", {})
    if typeof(j_val) == TYPE_DICTIONARY:
        GameState.journal_entries = j_val
    var c_val = data.get("completed_levels", [])
    if typeof(c_val) == TYPE_ARRAY:
        GameState.completed_levels = c_val

    AudioDirector.master_volume = float(data.get("master_volume", 1.0))
    AudioDirector.music_volume = float(data.get("music_volume", 0.85))
    AudioDirector.ambient_volume = float(data.get("ambient_volume", 0.85))
    AudioDirector.sfx_volume = float(data.get("sfx_volume", 0.90))
    return true

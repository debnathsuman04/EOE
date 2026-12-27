extends Node

var master_volume: float = 1.0
var music_volume: float = 0.85
var ambient_volume: float = 0.85
var sfx_volume: float = 0.90
var dialogue_volume: float = 1.0

var active_mood: String = "AmbientOnly"

var _ambient_player: AudioStreamPlayer
var _exploration_player: AudioStreamPlayer
var _tension_player: AudioStreamPlayer
var _discovery_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _step_player: AudioStreamPlayer

var _target_ambient: float = 1.0
var _target_exploration: float = 0.0
var _target_tension: float = 0.0
var _target_discovery: float = 0.0

var _cur_ambient: float = 0.0
var _cur_exploration: float = 0.0
var _cur_tension: float = 0.0
var _cur_discovery: float = 0.0

func _ready() -> void:
    _ambient_player = _create_loop_player("res://assets/audio/stem_ambient_wind.wav")
    _exploration_player = _create_loop_player("res://assets/audio/stem_exploration_piano.wav")
    _tension_player = _create_loop_player("res://assets/audio/stem_tension_drone.wav")
    _discovery_player = _create_loop_player("res://assets/audio/stem_discovery_swell.wav")

    _sfx_player = AudioStreamPlayer.new()
    add_child(_sfx_player)
    _step_player = AudioStreamPlayer.new()
    add_child(_step_player)
    set_mood("Exploration")

func _create_loop_player(res_path: String) -> AudioStreamPlayer:
    var p: AudioStreamPlayer = AudioStreamPlayer.new()
    var stream: Resource = load(res_path)
    if stream is AudioStreamWAV:
        var wav: AudioStreamWAV = stream
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.get_length() * wav.mix_rate)
    if stream is AudioStream:
        p.stream = stream
    p.volume_db = -80.0
    add_child(p)
    if p.stream != null:
        p.play()
    return p

func set_mood(mood: String) -> void:
    active_mood = mood
    match mood:
        "Silence":
            _target_ambient = 0.0
            _target_exploration = 0.0
            _target_tension = 0.0
            _target_discovery = 0.0
        "AmbientOnly":
            _target_ambient = 1.0
            _target_exploration = 0.0
            _target_tension = 0.0
            _target_discovery = 0.0
        "Exploration":
            _target_ambient = 0.75
            _target_exploration = 0.90
            _target_tension = 0.0
            _target_discovery = 0.0
        "Tension":
            _target_ambient = 0.80
            _target_exploration = 0.12
            _target_tension = 0.95
            _target_discovery = 0.0
        "Discovery":
            _target_ambient = 0.55
            _target_exploration = 0.55
            _target_tension = 0.0
            _target_discovery = 1.0

func play_sfx(res_path: String) -> void:
    var s: Resource = load(res_path)
    if s is AudioStream:
        _sfx_player.stream = s
        _sfx_player.volume_db = linear_to_db(max(0.0001, sfx_volume * master_volume))
        _sfx_player.play()

func play_footstep(is_metal: bool) -> void:
    var path: String = "res://assets/audio/sfx_step_metal.wav" if is_metal else "res://assets/audio/sfx_step_gravel.wav"
    var s: Resource = load(path)
    if s is AudioStream:
        _step_player.stream = s
        _step_player.pitch_scale = randf_range(0.92, 1.08)
        _step_player.volume_db = linear_to_db(max(0.0001, sfx_volume * master_volume * 0.55))
        _step_player.play()

func _process(delta: float) -> void:
    var speed: float = 1.4 * delta
    _cur_ambient = move_toward(_cur_ambient, _target_ambient * ambient_volume * master_volume, speed)
    _cur_exploration = move_toward(_cur_exploration, _target_exploration * music_volume * master_volume, speed)
    _cur_tension = move_toward(_cur_tension, _target_tension * music_volume * master_volume, speed)
    _cur_discovery = move_toward(_cur_discovery, _target_discovery * music_volume * master_volume, speed)

    _set_player_linear(_ambient_player, _cur_ambient)
    _set_player_linear(_exploration_player, _cur_exploration)
    _set_player_linear(_tension_player, _cur_tension)
    _set_player_linear(_discovery_player, _cur_discovery)

func _set_player_linear(p: AudioStreamPlayer, val: float) -> void:
    if p == null:
        return
    p.volume_db = -80.0 if val <= 0.001 else linear_to_db(clamp(val, 0.001, 1.0))

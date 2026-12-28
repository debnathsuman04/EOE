extends Control

# 3 Photorealistic 3D-Rendered Interconnected Rooms in Chapter I:
#   0 = Outpost Zero Study (3-Symbol Brass Relic Lockbox)
#   1 = The Ravine Overlook (4-Crystal Musical Chime Harmony)
#   2 = The Sunken Echo Chamber (Ancient Echo Pillars & Heart of the Earth Finale)

var _current_room: int = 0
var _highest_unlocked_room: int = 0

# Room 1 State (Zero-Math Accessible Symbol Lock)
var _found_clues: Dictionary = {}
var _dial_indices: Array = [0, 0, 0]
var _relic_unlocked: bool = false
const DIAL_SYMBOLS: Array = ["PEAK", "MOON", "WAVE", "FIRE", "ECHO", "STAR"]
const DIAL_SOLUTION: Array = [0, 2, 4]  # PEAK, WAVE, ECHO

# Room 2 State (Intuitive Sight-and-Sound 4-Crystal Musical Sequence)
const CHIME_SEQUENCE: Array = [0, 2, 1, 3]
var _chime_progress: Array = []
var _portal_unlocked: bool = false
var _playing_demo: bool = false
var _demo_step: int = 0
var _demo_timer: float = 0.0
var _monolith_buttons: Array = []
var _relic_box_btn: Button = null
var _has_dragged: bool = false

# Room 3 State
var _pillars_touched: Dictionary = {}
var _chapter_complete: bool = false

# Smooth Touch-Drag Camera Pan & Parallax
var _stage: Control
var _room_bg: TextureRect
var _hotspots_layer: Control
var _motes_layer: Control
var _motes: Array = []
var _pan_offset: Vector2 = Vector2.ZERO
var _pan_target: Vector2 = Vector2.ZERO
var _drag_id: int = -1
var _breath_t: float = 0.0

# HUD & Modals
var _room_title_lbl: Label
var _objective_lbl: Label
var _satchel_lbl: Label
var _dialog_panel: PanelContainer
var _dialog_lbl: Label
var _dialog_timer: float = 0.0
var _nav_row: HBoxContainer
var _fade_rect: ColorRect

var _lock_backdrop: ColorRect
var _lock_panel: PanelContainer
var _dial_btns: Array = []
var _lock_status_lbl: Label

var _finale_backdrop: ColorRect
var _finale_panel: PanelContainer

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    _build_stage()
    _build_hud()
    _build_relic_lock_modal()
    _build_finale_modal()
    _start_ambient_wind()
    _load_room(0)

func _start_ambient_wind() -> void:
    var wres: Resource = load("res://assets/audio/amb_himalayan_wind.wav")
    if wres is AudioStreamWAV:
        var wav: AudioStreamWAV = wres
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.get_length() * wav.mix_rate)
        var wp: AudioStreamPlayer = AudioStreamPlayer.new()
        wp.stream = wav
        wp.volume_db = -15.0
        add_child(wp)
        wp.play()

func _build_stage() -> void:
    _stage = Control.new()
    _stage.set_anchors_preset(Control.PRESET_FULL_RECT)
    _stage.scale = Vector2(1.18, 1.18)
    _stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_stage)

    _room_bg = TextureRect.new()
    _room_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    _room_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _room_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    _room_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _stage.add_child(_room_bg)

    _motes_layer = Control.new()
    _motes_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    _motes_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _stage.add_child(_motes_layer)
    for i in range(26):
        var dot: ColorRect = ColorRect.new()
        var sz: float = 2.0 + float(i % 4)
        dot.size = Vector2(sz, sz)
        dot.color = Color(0.95, 0.92, 0.78, 0.25 + float(i % 3) * 0.14)
        dot.position = Vector2(float((i * 191) % 1280), float((i * 113) % 720))
        dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _motes_layer.add_child(dot)
        _motes.append({"node": dot, "vx": -8.0 + float(i % 5) * 4.0, "vy": -10.0 - float(i % 4) * 3.0})

    _hotspots_layer = Control.new()
    _hotspots_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    _hotspots_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _stage.add_child(_hotspots_layer)

    _fade_rect = ColorRect.new()
    _fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
    _fade_rect.color = Color(0.02, 0.03, 0.05, 0.0)
    _fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_fade_rect)

func _make_hud_style(accent: Color = Color(0.86, 0.78, 0.62, 0.72)) -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.04, 0.06, 0.09, 0.84)
    sb.border_color = accent
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(8)
    sb.set_content_margin_all(12)
    return sb

func _build_hud() -> void:
    # Top-left Room Title & Simple Objective
    var top_panel: PanelContainer = PanelContainer.new()
    top_panel.position = Vector2(22, 20)
    top_panel.add_theme_stylebox_override("panel", _make_hud_style())
    add_child(top_panel)

    var top_vb: VBoxContainer = VBoxContainer.new()
    top_vb.add_theme_constant_override("separation", 3)
    top_panel.add_child(top_vb)

    _room_title_lbl = Label.new()
    _room_title_lbl.add_theme_font_size_override("font_size", 15)
    _room_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.70, 0.44))
    top_vb.add_child(_room_title_lbl)

    _objective_lbl = Label.new()
    _objective_lbl.add_theme_font_size_override("font_size", 19)
    _objective_lbl.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92))
    top_vb.add_child(_objective_lbl)

    # Top-right Menu Button
    var menu_btn: Button = Button.new()
    menu_btn.text = "MENU"
    menu_btn.anchor_left = 1.0; menu_btn.anchor_right = 1.0
    menu_btn.offset_left = -142; menu_btn.offset_top = 20
    menu_btn.offset_right = -22; menu_btn.offset_bottom = 76
    menu_btn.add_theme_font_size_override("font_size", 19)
    menu_btn.add_theme_stylebox_override("normal", _make_hud_style())
    menu_btn.pressed.connect(func():
        GameState.trigger_haptic(20)
        get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
    )
    add_child(menu_btn)

    # Bottom-left Clue Satchel
    var satchel_panel: PanelContainer = PanelContainer.new()
    satchel_panel.anchor_top = 1.0; satchel_panel.anchor_bottom = 1.0
    satchel_panel.offset_left = 22; satchel_panel.offset_top = -84
    satchel_panel.offset_right = 360; satchel_panel.offset_bottom = -22
    satchel_panel.add_theme_stylebox_override("panel", _make_hud_style(Color(0.35, 0.85, 0.92, 0.65)))
    add_child(satchel_panel)

    _satchel_lbl = Label.new()
    _satchel_lbl.text = "CLUES: Tap glowing spots to look closer"
    _satchel_lbl.add_theme_font_size_override("font_size", 16)
    _satchel_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 0.98))
    satchel_panel.add_child(_satchel_lbl)

    # Bottom-right Room Navigation Buttons
    _nav_row = HBoxContainer.new()
    _nav_row.anchor_left = 1.0; _nav_row.anchor_right = 1.0
    _nav_row.anchor_top = 1.0; _nav_row.anchor_bottom = 1.0
    _nav_row.offset_left = -420; _nav_row.offset_top = -84
    _nav_row.offset_right = -22; _nav_row.offset_bottom = -22
    _nav_row.alignment = BoxContainer.ALIGNMENT_END
    _nav_row.add_theme_constant_override("separation", 10)
    add_child(_nav_row)

    # Bottom-center Story Narrative Banner (tap to dismiss)
    _dialog_panel = PanelContainer.new()
    _dialog_panel.anchor_left = 0.5; _dialog_panel.anchor_right = 0.5
    _dialog_panel.anchor_top = 1.0; _dialog_panel.anchor_bottom = 1.0
    _dialog_panel.offset_left = -370; _dialog_panel.offset_top = -176
    _dialog_panel.offset_right = 370; _dialog_panel.offset_bottom = -94
    _dialog_panel.add_theme_stylebox_override("panel", _make_hud_style())
    _dialog_panel.visible = false
    _dialog_panel.gui_input.connect(func(ev: InputEvent):
        if ev is InputEventScreenTouch and ev.pressed:
            _dialog_panel.visible = false
            _dialog_timer = 0.0
    )
    add_child(_dialog_panel)

    _dialog_lbl = Label.new()
    _dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
    _dialog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _dialog_lbl.add_theme_font_size_override("font_size", 19)
    _dialog_lbl.add_theme_color_override("font_color", Color(0.96, 0.95, 0.92))
    _dialog_panel.add_child(_dialog_lbl)

func _add_hotspot(norm_pos: Vector2, label_text: String, glow_col: Color, callback: Callable) -> Button:
    var btn: Button = Button.new()
    btn.text = "✦  " + label_text
    btn.anchor_left = norm_pos.x
    btn.anchor_right = norm_pos.x
    btn.anchor_top = norm_pos.y
    btn.anchor_bottom = norm_pos.y
    btn.offset_left = -105
    btn.offset_right = 105
    btn.offset_top = -24
    btn.offset_bottom = 24
    btn.add_theme_font_size_override("font_size", 16)
    btn.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))

    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.05, 0.08, 0.12, 0.74)
    sb.border_color = glow_col
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(22)
    sb.set_content_margin_all(8)
    btn.add_theme_stylebox_override("normal", sb)
    btn.pressed.connect(callback)
    _hotspots_layer.add_child(btn)
    return btn

func _refresh_nav_buttons() -> void:
    for c in _nav_row.get_children():
        c.queue_free()
    if _current_room > 0:
        var prev_btn: Button = Button.new()
        prev_btn.text = "← BACK"
        prev_btn.custom_minimum_size = Vector2(120, 56)
        prev_btn.add_theme_font_size_override("font_size", 18)
        prev_btn.add_theme_stylebox_override("normal", _make_hud_style())
        prev_btn.pressed.connect(func():
            AudioDirector.play_footstep(false)
            _load_room(_current_room - 1)
        )
        _nav_row.add_child(prev_btn)
    if _current_room < _highest_unlocked_room:
        var next_btn: Button = Button.new()
        next_btn.text = "NEXT AREA →"
        next_btn.custom_minimum_size = Vector2(170, 56)
        next_btn.add_theme_font_size_override("font_size", 18)
        next_btn.add_theme_color_override("font_color", Color(0.36, 0.98, 0.78))
        next_btn.add_theme_stylebox_override("normal", _make_hud_style(Color(0.36, 0.98, 0.78, 0.9)))
        next_btn.pressed.connect(func():
            AudioDirector.play_footstep(false)
            _load_room(_current_room + 1)
        )
        _nav_row.add_child(next_btn)

func _load_room(room_idx: int) -> void:
    _current_room = room_idx
    _pan_offset = Vector2.ZERO
    _pan_target = Vector2.ZERO
    _playing_demo = false
    _monolith_buttons.clear()
    _relic_box_btn = null

    for c in _hotspots_layer.get_children():
        c.queue_free()

    if room_idx == 0:
        var t0: Resource = load("res://assets/textures/room1_study.png")
        if t0 is Texture2D:
            _room_bg.texture = t0
        _room_title_lbl.text = "ROOM 1 OF 3  •  OUTPOST ZERO STUDY"
        _objective_lbl.text = "Find the 3 hidden symbols in the study to unlock the glowing Brass Relic Box."
        AudioDirector.set_mood("Calm")
        _add_hotspot(Vector2(0.18, 0.28), "MYSTERY MAP", Color(0.95, 0.78, 0.42, 0.9), _on_r1_map)
        _add_hotspot(Vector2(0.18, 0.68), "TAPE RECORDER", Color(0.95, 0.78, 0.42, 0.9), _on_r1_tape)
        _add_hotspot(Vector2(0.79, 0.78), "WARM COFFEE", Color(0.95, 0.78, 0.42, 0.9), _on_r1_coffee)
        _add_hotspot(Vector2(0.68, 0.34), "WINDOW & TELESCOPE", Color(0.54, 0.84, 0.98, 0.88), _on_r1_window)
        _relic_box_btn = _add_hotspot(Vector2(0.58, 0.70), "BRASS RELIC BOX", Color(0.36, 0.94, 1.0, 0.95), _on_r1_box)
        _show_story("Outpost Zero Study — warm light, fresh coffee, and an impossible mystery. Drag to look around and tap any glowing spot.", 7.5)

    elif room_idx == 1:
        var t1: Resource = load("res://assets/textures/room2_ravine.png")
        if t1 is Texture2D:
            _room_bg.texture = t1
        _room_title_lbl.text = "ROOM 2 OF 3  •  THE RAVINE OVERLOOK"
        _objective_lbl.text = "Listen to the 4 singing crystal stones and tap them in the same glowing order."
        AudioDirector.set_mood("Tension")
        _add_hotspot(Vector2(0.18, 0.78), "EXPLORER LANTERN", Color(0.96, 0.76, 0.38, 0.9), _on_r2_lantern)
        _add_hotspot(Vector2(0.39, 0.36), "LISTEN TO STONES" if not _portal_unlocked else "ENTER CHAMBER →", Color(0.34, 0.96, 1.0, 0.95), _on_r2_portal)

        var mono_positions: Array = [
            {"p": Vector2(0.18, 0.50), "name": "STONE I"},
            {"p": Vector2(0.28, 0.48), "name": "STONE II"},
            {"p": Vector2(0.53, 0.48), "name": "STONE III"},
            {"p": Vector2(0.62, 0.50), "name": "STONE IV"}
        ]
        for i in range(4):
            var md: Dictionary = mono_positions[i]
            var idx: int = i
            var mb: Button = _add_hotspot(md["p"], str(md["name"]), Color(0.28, 0.88, 0.98, 0.9), func(): _on_r2_monolith_tap(idx))
            _monolith_buttons.append(mb)
        _show_story("Four luminous crystal stones guard the ancient mountain gate. Tap 'LISTEN TO STONES' to hear their harmony!", 8.0)

    elif room_idx == 2:
        var t2: Resource = load("res://assets/textures/room3_chamber.png")
        if t2 is Texture2D:
            _room_bg.texture = t2
        _room_title_lbl.text = "ROOM 3 OF 3  •  THE SUNKEN ECHO CHAMBER"
        _objective_lbl.text = "Touch both Ancient Pillars, then awaken the Heart of the Echoes."
        AudioDirector.set_mood("Discovery")
        _add_hotspot(Vector2(0.18, 0.52), "MEMORY PILLAR I", Color(0.34, 0.92, 1.0, 0.9), func(): _on_r3_pillar(1))
        _add_hotspot(Vector2(0.82, 0.52), "MEMORY PILLAR II", Color(0.34, 0.92, 1.0, 0.9), func(): _on_r3_pillar(2))
        _add_hotspot(Vector2(0.50, 0.48), "HEART OF ECHOES", Color(0.98, 0.84, 0.44, 0.98), _on_r3_heart)
        _show_story("Beneath the Himalayas lies a forgotten crystal cathedral where Earth remembers every voice that ever lived.", 8.5)

    _update_satchel()
    _refresh_nav_buttons()

func _update_satchel() -> void:
    if _current_room == 0:
        var found: Array = []
        if _found_clues.has("map"): found.append("1: PEAK")
        if _found_clues.has("tape"): found.append("2: WAVE")
        if _found_clues.has("coffee"): found.append("3: ECHO")
        if found.is_empty():
            _satchel_lbl.text = "SYMBOLS FOUND: 0 / 3  (Check Map, Tape & Coffee)"
        else:
            _satchel_lbl.text = "SYMBOLS: " + " • ".join(PackedStringArray(found))
        if found.size() == 3 and not _relic_unlocked:
            _objective_lbl.text = "All 3 symbols found! Tap the golden BRASS RELIC BOX to enter PEAK • WAVE • ECHO."
            if _relic_box_btn != null:
                _relic_box_btn.text = "★ UNLOCK RELIC BOX"
                _relic_box_btn.add_theme_stylebox_override("normal", _make_hud_style(Color(1.0, 0.86, 0.32, 1.0)))
                _relic_box_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
        elif _relic_unlocked and _relic_box_btn != null:
            _objective_lbl.text = "Relic Box unlocked! Tap 'NEXT AREA →' or the Relic Box to enter The Ravine Overlook."
            _relic_box_btn.text = "GO TO RAVINE →"
    elif _current_room == 1:
        _satchel_lbl.text = "PORTAL SEAL: OPEN!" if _portal_unlocked else ("HARMONY STEP: %d / 4" % _chime_progress.size())
    else:
        _satchel_lbl.text = "ECHO PILLARS AWAKENED: %d / 2" % _pillars_touched.size()

func _show_story(msg: String, duration: float = 6.5) -> void:
    _dialog_lbl.text = msg
    _dialog_panel.visible = true
    _dialog_timer = duration

# --- ROOM 1 INTERACTIONS ---
func _on_r1_map() -> void:
    GameState.trigger_haptic(25)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    _found_clues["map"] = true
    GameState.unlock_journal("clue_map_peak", "The Mountain Map (Symbol 1: PEAK)", "Red string pins point straight to the glowing chasm outside the window. Carved in the margin: FIRST SYMBOL — PEAK.", false)
    _update_satchel()
    _show_story("MYSTERY MAP: Red threads lead to a hidden ravine outside. In the corner someone circled Symbol 1: PEAK.", 7.5)

func _on_r1_tape() -> void:
    GameState.trigger_haptic(25)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    _found_clues["tape"] = true
    GameState.unlock_journal("clue_tape_wave", "Whispering Tape #04 (Symbol 2: WAVE)", "Your own voice plays from the spinning reels—recorded 14 days BEFORE you arrived: 'Follow the singing WAVE...'", false)
    _update_satchel()
    _show_story("TAPE RECORDER: Your own voice whispers from 14 days ago—'Follow the singing WAVE.' Symbol 2: WAVE.", 7.5)

func _on_r1_coffee() -> void:
    GameState.trigger_haptic(25)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    _found_clues["coffee"] = true
    GameState.unlock_journal("clue_coffee_echo", "Steaming Coffee Mug (Symbol 3: ECHO)", "The mug is still hot—someone left this desk moments ago. Scratched on the coaster beneath it: THIRD SYMBOL — ECHO.", false)
    _update_satchel()
    _show_story("WARM COFFEE: Still steaming hot! Under the mug is a coaster etched with Symbol 3: ECHO.", 7.5)

func _on_r1_window() -> void:
    GameState.trigger_haptic(20)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    GameState.unlock_journal("clue_window_beam", "The Ravine Signal", "Through the rain-streaked observatory window, a pillar of turquoise light rises from the pine ravine below—pulsing like a heartbeat.", false)
    _show_story("WINDOW & TELESCOPE: Through the cold Himalayan rain, a beam of turquoise light pierces the ravine below. The Relic Box holds the key outside.", 7.5)

func _refresh_lock_hint() -> void:
    if _lock_status_lbl == null:
        return
    var s1: String = "1. PEAK" if _found_clues.has("map") else "1. ?"
    var s2: String = "2. WAVE" if _found_clues.has("tape") else "2. ?"
    var s3: String = "3. ECHO" if _found_clues.has("coffee") else "3. ?"
    if _found_clues.has("map") and _found_clues.has("tape") and _found_clues.has("coffee"):
        _lock_status_lbl.text = "Discovered Code:   " + s1 + "   •   " + s2 + "   •   " + s3
        _lock_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
    else:
        _lock_status_lbl.text = "Found so far:  " + s1 + "  •  " + s2 + "  •  " + s3 + "   (Search Map, Tape & Coffee)"
        _lock_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.92))

func _on_r1_box() -> void:
    GameState.trigger_haptic(25)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    if _relic_unlocked:
        _load_room(1)
        return
    _refresh_lock_hint()
    _lock_backdrop.visible = true
    _lock_panel.visible = true

# --- ROOM 1 RELIC LOCK MODAL (Zero-Math 3-Dial Symbol Lock!) ---
func _build_relic_lock_modal() -> void:
    _lock_backdrop = ColorRect.new()
    _lock_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _lock_backdrop.color = Color(0.01, 0.02, 0.04, 0.85)
    _lock_backdrop.visible = false
    add_child(_lock_backdrop)

    _lock_panel = PanelContainer.new()
    _lock_panel.visible = false
    _lock_panel.anchor_left = 0.5; _lock_panel.anchor_right = 0.5
    _lock_panel.anchor_top = 0.5; _lock_panel.anchor_bottom = 0.5
    _lock_panel.offset_left = -420; _lock_panel.offset_right = 420
    _lock_panel.offset_top = -220; _lock_panel.offset_bottom = 220
    _lock_panel.add_theme_stylebox_override("panel", _make_hud_style(Color(0.95, 0.80, 0.44, 0.95)))
    add_child(_lock_panel)

    var vb: VBoxContainer = VBoxContainer.new()
    vb.add_theme_constant_override("separation", 18)
    _lock_panel.add_child(vb)

    var tl: Label = Label.new()
    tl.text = "BRASS RELIC LOCKBOX"
    tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tl.add_theme_font_size_override("font_size", 26)
    tl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.48))
    vb.add_child(tl)

    var sub: Label = Label.new()
    sub.text = "Tap each brass dial to match the 3 symbols hidden in the study."
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sub.add_theme_font_size_override("font_size", 18)
    vb.add_child(sub)

    var dial_row: HBoxContainer = HBoxContainer.new()
    dial_row.alignment = BoxContainer.ALIGNMENT_CENTER
    dial_row.add_theme_constant_override("separation", 24)
    vb.add_child(dial_row)

    _dial_btns.clear()
    for i in range(3):
        var idx: int = i
        var b: Button = Button.new()
        b.text = "▲\n" + str(DIAL_SYMBOLS[0]) + "\n▼"
        b.custom_minimum_size = Vector2(190, 114)
        b.add_theme_font_size_override("font_size", 22)
        b.add_theme_stylebox_override("normal", _make_hud_style(Color(0.94, 0.78, 0.42, 0.9)))
        b.pressed.connect(func(): _cycle_dial(idx))
        dial_row.add_child(b)
        _dial_btns.append(b)

    _lock_status_lbl = Label.new()
    _lock_status_lbl.text = "Hint: Check the Map, Tape Recorder, and Coffee Mug."
    _lock_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _lock_status_lbl.add_theme_font_size_override("font_size", 17)
    _lock_status_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.92))
    vb.add_child(_lock_status_lbl)

    var close_btn: Button = Button.new()
    close_btn.text = "CLOSE"
    close_btn.custom_minimum_size = Vector2(0, 54)
    close_btn.add_theme_font_size_override("font_size", 19)
    close_btn.add_theme_stylebox_override("normal", _make_hud_style())
    close_btn.pressed.connect(func():
        _lock_backdrop.visible = false
        _lock_panel.visible = false
    )
    vb.add_child(close_btn)

func _cycle_dial(idx: int) -> void:
    GameState.trigger_haptic(18)
    AudioDirector.play_sfx("res://assets/audio/sfx_flashlight_click.wav")
    var next_v: int = (int(_dial_indices[idx]) + 1) % DIAL_SYMBOLS.size()
    _dial_indices[idx] = next_v
    var btn: Button = _dial_btns[idx]
    btn.text = "▲\n" + str(DIAL_SYMBOLS[next_v]) + "\n▼"

    if int(_dial_indices[0]) == int(DIAL_SOLUTION[0]) and int(_dial_indices[1]) == int(DIAL_SOLUTION[1]) and int(_dial_indices[2]) == int(DIAL_SOLUTION[2]):
        _relic_unlocked = true
        _highest_unlocked_room = max(_highest_unlocked_room, 1)
        GameState.mark_level_complete(1)
        AudioDirector.play_sfx("res://assets/audio/sfx_vault_unlock.wav")
        GameState.trigger_haptic(90)
        _lock_backdrop.visible = false
        _lock_panel.visible = false
        _update_satchel()
        _refresh_nav_buttons()
        _show_story("CLICK! The Brass Relic Box opens—inside glows an Echo Key pointing outside! Tap 'NEXT AREA →' to step onto the Ravine Overlook.", 9.0)

# --- ROOM 2 INTERACTIONS (Musical Crystal Harmony!) ---
func _on_r2_lantern() -> void:
    GameState.trigger_haptic(20)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    GameState.unlock_journal("clue_ravine_lantern", "The Singing Stones", "An explorer's journal beside the warm brass lantern reads: 'Tap the portal to hear the four crystal stones sing—then answer their melody.'", false)
    _show_story("EXPLORER'S NOTE: 'Tap LISTEN TO STONES to watch and hear their 4-note melody—then tap the 4 stones in that exact order!'", 7.5)

func _on_r2_portal() -> void:
    if _portal_unlocked:
        AudioDirector.play_footstep(false)
        _load_room(2)
        return
    _chime_progress.clear()
    _playing_demo = true
    _demo_step = 0
    _demo_timer = 0.25
    _show_story("Watch and listen closely as the four crystal stones sing their ancient melody...", 5.0)

func _play_monolith_chime(idx: int) -> void:
    var paths: Array = [
        "res://assets/audio/sfx_chime_1.wav",
        "res://assets/audio/sfx_chime_2.wav",
        "res://assets/audio/sfx_chime_3.wav",
        "res://assets/audio/sfx_chime_4.wav"
    ]
    AudioDirector.play_sfx(str(paths[idx % 4]))
    if idx < _monolith_buttons.size():
        var mb: Button = _monolith_buttons[idx]
        mb.modulate = Color(1.5, 1.5, 0.8)
        var tw: Tween = create_tween()
        tw.tween_property(mb, "modulate", Color(1, 1, 1), 0.55)

func _on_r2_monolith_tap(idx: int) -> void:
    if _playing_demo or _portal_unlocked:
        return
    GameState.trigger_haptic(25)
    _play_monolith_chime(idx)
    var expected: int = int(CHIME_SEQUENCE[_chime_progress.size()])
    if idx == expected:
        _chime_progress.append(idx)
        _update_satchel()
        if _chime_progress.size() == CHIME_SEQUENCE.size():
            _portal_unlocked = true
            _highest_unlocked_room = max(_highest_unlocked_room, 2)
            GameState.mark_level_complete(2)
            AudioDirector.play_sfx("res://assets/audio/sfx_vault_unlock.wav")
            GameState.trigger_haptic(120)
            _load_room(1)
            _show_story("HARMONY COMPLETE! The ancient mountain portal opens—tap 'ENTER CHAMBER →' or 'NEXT AREA →' to step inside!", 9.0)
    else:
        _chime_progress.clear()
        _update_satchel()
        _show_story("That note clashed! Tap 'LISTEN TO STONES' to hear the 4-stone melody again.", 5.0)

# --- ROOM 3 INTERACTIONS ---
func _on_r3_pillar(num: int) -> void:
    GameState.trigger_haptic(30)
    _play_monolith_chime(num)
    _pillars_touched[num] = true
    _update_satchel()
    if num == 1:
        GameState.unlock_journal("clue_pillar_1", "First Memory Pillar", "The obsidian stone hums beneath your palm—echoing the birth of the Himalayas millions of years ago.", false)
        _show_story("MEMORY PILLAR I: A warm vibration floods your hand—ancient mountain echoes stored inside living crystal.", 7.0)
    else:
        GameState.unlock_journal("clue_pillar_2", "Second Memory Pillar", "A familiar voice echoes from the stone: 'You made it, Aria. Touch the Heart of Echoes to awaken the forgotten world.'", false)
        _show_story("MEMORY PILLAR II: Your own voice echoes softly—'You made it, Aria. Now touch the Heart of Echoes.'", 7.0)

func _on_r3_heart() -> void:
    GameState.trigger_haptic(120)
    AudioDirector.play_sfx("res://assets/audio/sfx_vault_unlock.wav")
    if _pillars_touched.size() < 2:
        _show_story("The levitating Heart of Echoes pulses softly—touch both Memory Pillars first to awaken it.", 6.0)
        return
    _chapter_complete = true
    GameState.mark_level_complete(3)
    _dialog_panel.visible = false
    _finale_backdrop.visible = true
    _finale_panel.visible = true

func _build_finale_modal() -> void:
    _finale_backdrop = ColorRect.new()
    _finale_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _finale_backdrop.color = Color(0.01, 0.02, 0.05, 0.86)
    _finale_backdrop.visible = false
    add_child(_finale_backdrop)

    _finale_panel = PanelContainer.new()
    _finale_panel.visible = false
    _finale_panel.anchor_left = 0.5; _finale_panel.anchor_right = 0.5
    _finale_panel.anchor_top = 0.5; _finale_panel.anchor_bottom = 0.5
    _finale_panel.offset_left = -460; _finale_panel.offset_right = 460
    _finale_panel.offset_top = -230; _finale_panel.offset_bottom = 230
    _finale_panel.add_theme_stylebox_override("panel", _make_hud_style(Color(0.36, 0.98, 0.78, 0.95)))
    add_child(_finale_panel)

    var vb: VBoxContainer = VBoxContainer.new()
    vb.add_theme_constant_override("separation", 18)
    _finale_panel.add_child(vb)

    var tl: Label = Label.new()
    tl.text = "CHAPTER I COMPLETE — THE AWAKENING"
    tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tl.add_theme_font_size_override("font_size", 26)
    tl.add_theme_color_override("font_color", Color(0.36, 0.98, 0.78))
    vb.add_child(tl)

    var body: Label = Label.new()
    body.text = "As Dr. Aria Sen touches the levitating Heart of Echoes, golden rings of light expand across the subterranean chamber—revealing a hidden map of four ancient sanctuaries buried across Earth.

COMING NEXT — CHAPTER II: THE FORGOTTEN WORLD"
    body.autowrap_mode = TextServer.AUTOWRAP_WORD
    body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    body.add_theme_font_size_override("font_size", 19)
    vb.add_child(body)

    var menu_btn: Button = Button.new()
    menu_btn.text = "RETURN TO MAIN MENU"
    menu_btn.custom_minimum_size = Vector2(0, 58)
    menu_btn.add_theme_font_size_override("font_size", 20)
    menu_btn.add_theme_stylebox_override("normal", _make_hud_style())
    menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
    vb.add_child(menu_btn)

func _input(event: InputEvent) -> void:
    if (_lock_panel != null and _lock_panel.visible) or (_finale_panel != null and _finale_panel.visible):
        return
    if event is InputEventScreenTouch:
        var tev: InputEventScreenTouch = event
        if tev.pressed and _drag_id == -1:
            _drag_id = tev.index
        elif not tev.pressed and tev.index == _drag_id:
            _drag_id = -1
    elif event is InputEventScreenDrag:
        var dev: InputEventScreenDrag = event
        if dev.index == _drag_id and not _playing_demo:
            _has_dragged = true
            var max_x: float = max(90.0, size.x * 0.085)
            var max_y: float = max(48.0, size.y * 0.080)
            _pan_target.x = clamp(_pan_target.x + dev.relative.x * 0.55, -max_x, max_x)
            _pan_target.y = clamp(_pan_target.y + dev.relative.y * 0.48, -max_y, max_y)

func _process(delta: float) -> void:
    _breath_t += delta
    _pan_offset = _pan_offset.lerp(_pan_target, min(1.0, delta * 7.5))
    if _stage != null:
        _stage.pivot_offset = size * 0.5
        var sc: float = 1.20 + sin(_breath_t * 0.45) * 0.008
        _stage.scale = Vector2(sc, sc)
        _stage.position = _pan_offset + Vector2(sin(_breath_t * 0.38) * 5.0, cos(_breath_t * 0.30) * 3.0)

    if _dialog_panel != null and _dialog_panel.visible and _dialog_timer > 0.0:
        _dialog_timer -= delta
        if _dialog_timer <= 0.0:
            _dialog_panel.visible = false

    # Musical stone demo playback in Room 2
    if _playing_demo:
        _demo_timer -= delta
        if _demo_timer <= 0.0:
            if _demo_step < CHIME_SEQUENCE.size():
                _play_monolith_chime(int(CHIME_SEQUENCE[_demo_step]))
                _demo_step += 1
                _demo_timer = 0.72
            else:
                _playing_demo = false

    var vp_w: float = max(size.x, 1280.0)
    var vp_h: float = max(size.y, 720.0)
    for m in _motes:
        var md: Dictionary = m
        var n: ColorRect = md["node"]
        n.position.x += float(md["vx"]) * delta
        n.position.y += float(md["vy"]) * delta
        if n.position.x < -8.0: n.position.x = vp_w + 4.0
        if n.position.x > vp_w + 8.0: n.position.x = -4.0
        if n.position.y < -8.0: n.position.y = vp_h + 4.0

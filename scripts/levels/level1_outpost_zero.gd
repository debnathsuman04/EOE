extends Node3D

var _player: CharacterBody3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = -4.0

var _move_touch_id: int = -1
var _look_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_vec: Vector2 = Vector2.ZERO
var _active_touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0

var _interactables: Array = []
var _focused_item: Dictionary = {}
var _puzzle_solved: bool = false

var _hud: CanvasLayer
var _hud_root: Control
var _objective_lbl: Label
var _fps_lbl: Label
var _interact_btn: Button
var _dialog_panel: PanelContainer
var _dialog_lbl: Label
var _joy_ring: ColorRect
var _joy_knob: ColorRect
var _puzzle_backdrop: ColorRect
var _puzzle_panel: PanelContainer
var _station_sliders: Array = []
var _puzzle_status_lbl: Label

const STATION_DATA := [
    {"name": "Station Alpha (North Ridge)", "dt": 2.5, "true_km": 21.0},
    {"name": "Station Beta (East Gorge)",   "dt": 3.5, "true_km": 29.4},
    {"name": "Station Gamma (South Basin)", "dt": 2.0, "true_km": 16.8}
]

func _ready() -> void:
    GameState.current_chapter = 1
    GameState.current_level = 1
    GameState.set_curiosity_phase("Discover")
    AudioDirector.set_mood("Exploration")

    # Build HUD first so controls and narrative are guaranteed visible immediately
    _build_hud()
    _build_lighting_and_atmosphere()
    _build_outpost_zero_world()
    _build_player()
    _show_narrative("06:14 AM — OUTPOST ZERO. Drag LEFT side to walk, RIGHT side to look around. Walk into the lit cabin ahead to investigate.")

func _make_hud_panel_style(border_col: Color = Color(0.24, 0.78, 0.88, 0.85)) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.05, 0.08, 0.11, 0.94)
    sb.border_color = border_col
    sb.border_width_left = 2
    sb.border_width_right = 2
    sb.border_width_top = 2
    sb.border_width_bottom = 2
    sb.corner_radius_top_left = 10
    sb.corner_radius_top_right = 10
    sb.corner_radius_bottom_left = 10
    sb.corner_radius_bottom_right = 10
    return sb

func _build_lighting_and_atmosphere() -> void:
    var env := Environment.new()
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.12, 0.19, 0.30)
    sky_mat.sky_horizon_color = Color(0.62, 0.48, 0.40)
    sky_mat.ground_bottom_color = Color(0.07, 0.09, 0.11)
    sky_mat.ground_horizon_color = Color(0.26, 0.30, 0.33)
    sky.sky_material = sky_mat
    env.sky = sky
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.65
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.05
    env.fog_enabled = true
    env.fog_light_color = Color(0.42, 0.48, 0.52)
    env.fog_density = 0.018

    var world_env := WorldEnvironment.new()
    world_env.environment = env
    add_child(world_env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-26, -38, 0)
    sun.light_color = Color(1.0, 0.88, 0.74)
    sun.light_energy = 1.65
    sun.shadow_enabled = true
    add_child(sun)

func _make_pbr_mat(albedo_path: String, normal_path: String, fallback_col: Color, roughness: float, metallic: float, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(1, 1, 1)
    var alb := load(albedo_path)
    if alb is Texture2D:
        m.albedo_texture = alb
    else:
        m.albedo_color = fallback_col
    var nrm := load(normal_path)
    if nrm is Texture2D:
        m.normal_enabled = true
        m.normal_texture = nrm
    m.roughness = roughness
    m.metallic = metallic
    m.uv1_scale = uv_scale
    return m

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, with_collision: bool = true) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mi.mesh = box
    mi.material_override = mat
    mi.position = pos
    parent.add_child(mi)
    if with_collision:
        var sb := StaticBody3D.new()
        var cs := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        cs.shape = shape
        sb.add_child(cs)
        mi.add_child(sb)
    return mi

func _build_outpost_zero_world() -> void:
    var mat_ground := _make_pbr_mat("res://assets/textures/ground_slate_albedo.png", "res://assets/textures/ground_slate_normal.png", Color(0.24, 0.27, 0.25), 0.88, 0.05, Vector3(16, 16, 1))
    var mat_wood := _make_pbr_mat("res://assets/textures/wood_cabin_albedo.png", "res://assets/textures/wood_cabin_normal.png", Color(0.38, 0.28, 0.20), 0.78, 0.04, Vector3(2, 2, 1))
    var mat_steel := _make_pbr_mat("res://assets/textures/steel_panel_albedo.png", "res://assets/textures/steel_panel_normal.png", Color(0.42, 0.46, 0.50), 0.36, 0.75, Vector3(2, 2, 1))

    # Ridge Ground
    _add_box(self, Vector3(0, -0.5, 0), Vector3(70, 1.0, 70), mat_ground)

    # Outpost Zero Cabin Platform & Open-Front Research Shelter
    _add_box(self, Vector3(0, 0.1, -6.5), Vector3(9.0, 0.2, 7.0), mat_steel)
    _add_box(self, Vector3(0, 2.2, -9.9), Vector3(9.0, 4.2, 0.3), mat_wood)
    _add_box(self, Vector3(-4.35, 2.2, -6.5), Vector3(0.3, 4.2, 7.0), mat_wood)
    _add_box(self, Vector3(4.35, 2.2, -6.5), Vector3(0.3, 4.2, 7.0), mat_wood)
    _add_box(self, Vector3(0, 4.35, -6.5), Vector3(9.6, 0.28, 7.6), mat_steel)

    # Exterior Seismic Antenna Tower + Red Beacon
    _add_box(self, Vector3(-6.2, 4.5, -8.5), Vector3(0.28, 9.0, 0.28), mat_steel)
    var beacon_mat := StandardMaterial3D.new()
    beacon_mat.albedo_color = Color(1.0, 0.22, 0.15)
    beacon_mat.emission_enabled = true
    beacon_mat.emission = Color(1.0, 0.22, 0.15)
    beacon_mat.emission_energy_multiplier = 3.0
    _add_box(self, Vector3(-6.2, 9.1, -8.5), Vector3(0.35, 0.35, 0.35), beacon_mat, false)

    # Warm Tungsten Desk Lamp inside the cabin
    var lamp := OmniLight3D.new()
    lamp.position = Vector3(0.0, 3.4, -7.2)
    lamp.light_color = Color(1.0, 0.84, 0.60)
    lamp.light_energy = 3.0
    lamp.omni_range = 12.0
    add_child(lamp)

    # Field Desk
    _add_box(self, Vector3(0, 0.65, -8.3), Vector3(4.6, 0.9, 1.4), mat_wood)

    # 1. Interactive Object: Seismic Triangulation Console
    var console := _add_box(self, Vector3(0, 1.38, -8.3), Vector3(1.4, 0.55, 0.7), mat_steel)
    var screen_mat := StandardMaterial3D.new()
    screen_mat.albedo_color = Color(0.06, 0.25, 0.30)
    screen_mat.emission_enabled = true
    screen_mat.emission = Color(0.14, 0.88, 0.96)
    screen_mat.emission_energy_multiplier = 1.8
    _add_box(console, Vector3(0, 0.05, 0.36), Vector3(1.15, 0.38, 0.04), screen_mat, false)
    _interactables.append({"node": console, "id": "seismic_console", "label": "USE SEISMIC CONSOLE"})

    # 2. Interactive Object: Field Audio Recorder
    var recorder := _add_box(self, Vector3(-1.6, 1.18, -8.1), Vector3(0.42, 0.16, 0.28), mat_steel)
    var led_mat := StandardMaterial3D.new()
    led_mat.albedo_color = Color(0.95, 0.22, 0.15)
    led_mat.emission_enabled = true
    led_mat.emission = Color(1.0, 0.25, 0.15)
    led_mat.emission_energy_multiplier = 2.6
    _add_box(recorder, Vector3(0.12, 0.09, 0.0), Vector3(0.06, 0.04, 0.06), led_mat, false)
    _interactables.append({"node": recorder, "id": "field_recorder", "label": "PLAY FIELD RECORDER"})

    # 3. Interactive Object: Glowing Piezolite Mineral Specimen
    var pedestal := _add_box(self, Vector3(2.8, 0.65, -6.2), Vector3(0.8, 1.1, 0.8), mat_steel)
    var piezo_mesh := MeshInstance3D.new()
    var prism := PrismMesh.new()
    prism.size = Vector3(0.55, 0.85, 0.55)
    piezo_mesh.mesh = prism
    piezo_mesh.position = Vector3(0, 0.95, 0)

    var piezo_shader := load("res://assets/shaders/piezolite_resonance.gdshader")
    if piezo_shader is Shader:
        var piezo_shader_mat := ShaderMaterial.new()
        piezo_shader_mat.shader = piezo_shader
        piezo_shader_mat.set_shader_parameter("albedo_tex", load("res://assets/textures/piezolite_albedo.png"))
        piezo_shader_mat.set_shader_parameter("normal_tex", load("res://assets/textures/piezolite_normal.png"))
        piezo_mesh.material_override = piezo_shader_mat
    else:
        piezo_mesh.material_override = screen_mat
    pedestal.add_child(piezo_mesh)

    var piezo_light := OmniLight3D.new()
    piezo_light.position = Vector3(0, 1.0, 0)
    piezo_light.light_color = Color(0.16, 0.88, 0.96)
    piezo_light.light_energy = 2.1
    piezo_light.omni_range = 7.0
    pedestal.add_child(piezo_light)
    _interactables.append({"node": pedestal, "id": "piezolite_specimen", "label": "SCAN PIEZOLITE SPECIMEN"})

    # Pine Trees framing the misty dawn ridge
    var pine_mat := StandardMaterial3D.new()
    pine_mat.albedo_color = Color(0.10, 0.22, 0.14)
    pine_mat.roughness = 0.92
    var tree_positions := [
        Vector3(-9, 0, -4), Vector3(-12, 0, -10), Vector3(-7, 0, -14),
        Vector3(9, 0, -3), Vector3(11, 0, -11), Vector3(6, 0, -15),
        Vector3(-11, 0, 5), Vector3(10, 0, 6)
    ]
    for tp in tree_positions:
        _add_box(self, tp + Vector3(0, 1.5, 0), Vector3(0.55, 3.0, 0.55), mat_wood)
        var crown := MeshInstance3D.new()
        var cone := CylinderMesh.new()
        cone.top_radius = 0.1
        cone.bottom_radius = 2.1
        cone.height = 5.2
        crown.mesh = cone
        crown.material_override = pine_mat
        crown.position = tp + Vector3(0, 4.8, 0)
        add_child(crown)

func _build_player() -> void:
    _player = CharacterBody3D.new()
    _player.position = Vector3(0, 1.1, 2.0)
    var col := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.38
    cap.height = 1.75
    col.shape = cap
    _player.add_child(col)

    _cam_pivot = Node3D.new()
    _cam_pivot.position = Vector3(0, 0.65, 0)
    _player.add_child(_cam_pivot)

    _camera = Camera3D.new()
    _camera.fov = 62.0
    _camera.current = true
    _cam_pivot.add_child(_camera)
    add_child(_player)

func _build_hud() -> void:
    _hud = CanvasLayer.new()
    add_child(_hud)

    # Full-screen Control root guarantees anchors work reliably on every Android aspect ratio
    _hud_root = Control.new()
    _hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
    _hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hud.add_child(_hud_root)

    # Top-Left Objective Bar
    var obj_panel := PanelContainer.new()
    obj_panel.position = Vector2(28, 24)
    obj_panel.custom_minimum_size = Vector2(720, 62)
    obj_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    _hud_root.add_child(obj_panel)

    var obj_margin := MarginContainer.new()
    obj_margin.add_theme_constant_override("margin_left", 16)
    obj_margin.add_theme_constant_override("margin_right", 16)
    obj_panel.add_child(obj_margin)

    _objective_lbl = Label.new()
    _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
    _objective_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _objective_lbl.add_theme_font_size_override("font_size", 19)
    _objective_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
    obj_margin.add_child(_objective_lbl)

    # Top-Right FPS + Menu Button
    _fps_lbl = Label.new()
    _fps_lbl.text = "FPS: --"
    _fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    _fps_lbl.offset_left = -310
    _fps_lbl.offset_right = -182
    _fps_lbl.offset_top = 36
    _fps_lbl.offset_bottom = 74
    _fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _fps_lbl.add_theme_font_size_override("font_size", 18)
    _fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.72))
    _hud_root.add_child(_fps_lbl)

    var menu_btn := Button.new()
    menu_btn.text = "MENU"
    menu_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    menu_btn.offset_left = -164
    menu_btn.offset_right = -28
    menu_btn.offset_top = 24
    menu_btn.offset_bottom = 86
    menu_btn.add_theme_font_size_override("font_size", 20)
    menu_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    menu_btn.pressed.connect(func():
        SaveVault.save_progress()
        get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
    )
    _hud_root.add_child(menu_btn)

    # Center Reticle
    var reticle := ColorRect.new()
    reticle.color = Color(0.85, 0.96, 1.0, 0.8)
    reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    reticle.set_anchors_preset(Control.PRESET_CENTER)
    reticle.offset_left = -4
    reticle.offset_right = 4
    reticle.offset_top = -4
    reticle.offset_bottom = 4
    _hud_root.add_child(reticle)

    # Virtual Joystick Visual (Bottom-Left)
    _joy_ring = ColorRect.new()
    _joy_ring.color = Color(0.25, 0.75, 0.85, 0.18)
    _joy_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _joy_ring.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    _joy_ring.offset_left = 64
    _joy_ring.offset_top = -244
    _joy_ring.offset_right = 244
    _joy_ring.offset_bottom = -64
    _hud_root.add_child(_joy_ring)

    _joy_knob = ColorRect.new()
    _joy_knob.color = Color(0.32, 0.90, 0.98, 0.75)
    _joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _joy_knob.size = Vector2(64, 64)
    _joy_knob.position = Vector2(58, 58)
    _joy_ring.add_child(_joy_knob)

    # Contextual Action Button (Bottom-Right)
    _interact_btn = Button.new()
    _interact_btn.visible = false
    _interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    _interact_btn.offset_left = -380
    _interact_btn.offset_right = -44
    _interact_btn.offset_top = -152
    _interact_btn.offset_bottom = -58
    _interact_btn.add_theme_font_size_override("font_size", 22)
    _interact_btn.add_theme_stylebox_override("normal", _make_hud_panel_style(Color(0.32, 0.96, 1.0, 1.0)))
    _interact_btn.pressed.connect(_on_interact_pressed)
    _hud_root.add_child(_interact_btn)

    # Narrative / Clue Banner (Bottom-Center)
    _dialog_panel = PanelContainer.new()
    _dialog_panel.visible = false
    _dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    _dialog_panel.offset_left = -460
    _dialog_panel.offset_right = 460
    _dialog_panel.offset_top = -220
    _dialog_panel.offset_bottom = -110
    _dialog_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    _hud_root.add_child(_dialog_panel)

    var dmargin := MarginContainer.new()
    dmargin.add_theme_constant_override("margin_left", 20)
    dmargin.add_theme_constant_override("margin_right", 20)
    _dialog_panel.add_child(dmargin)

    _dialog_lbl = Label.new()
    _dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _dialog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _dialog_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _dialog_lbl.add_theme_font_size_override("font_size", 20)
    dmargin.add_child(_dialog_lbl)

    _build_seismic_puzzle_ui()

func _build_seismic_puzzle_ui() -> void:
    _puzzle_backdrop = ColorRect.new()
    _puzzle_backdrop.color = Color(0.01, 0.02, 0.03, 0.88)
    _puzzle_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _puzzle_backdrop.visible = false
    _hud_root.add_child(_puzzle_backdrop)

    _puzzle_panel = PanelContainer.new()
    _puzzle_panel.visible = false
    _puzzle_panel.set_anchors_preset(Control.PRESET_CENTER)
    _puzzle_panel.offset_left = -580
    _puzzle_panel.offset_right = 580
    _puzzle_panel.offset_top = -340
    _puzzle_panel.offset_bottom = 340
    _puzzle_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    _hud_root.add_child(_puzzle_panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 32)
    margin.add_theme_constant_override("margin_right", 32)
    margin.add_theme_constant_override("margin_top", 24)
    margin.add_theme_constant_override("margin_bottom", 24)
    _puzzle_panel.add_child(margin)

    var root_box := VBoxContainer.new()
    root_box.add_theme_constant_override("separation", 16)
    margin.add_child(root_box)

    var hdr := Label.new()
    hdr.text = "OUTPOST ZERO — SEISMIC TRIANGULATION CONSOLE"
    hdr.add_theme_font_size_override("font_size", 28)
    hdr.add_theme_color_override("font_color", Color(0.28, 0.90, 0.98))
    root_box.add_child(hdr)

    var formula := Label.new()
    formula.text = "REAL SEISMOLOGY: Distance (km) = Δt × 8.4 km/s  (Vp = 6.0 km/s, Vs = 3.5 km/s). Slide each station's radius to pinpoint the epicenter."
    formula.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    formula.add_theme_font_size_override("font_size", 19)
    root_box.add_child(formula)

    _station_sliders.clear()
    for i in range(STATION_DATA.size()):
        var st: Dictionary = STATION_DATA[i]
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 16)
        root_box.add_child(row)

        var lbl := Label.new()
        lbl.custom_minimum_size = Vector2(460, 44)
        lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        lbl.add_theme_font_size_override("font_size", 20)
        lbl.text = "%s  (Δt = %.1fs)  ->  10.0 km" % [st["name"], st["dt"]]
        row.add_child(lbl)

        var slider := HSlider.new()
        slider.min_value = 5.0
        slider.max_value = 40.0
        slider.step = 0.2
        slider.value = 10.0
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slider.custom_minimum_size = Vector2(0, 52)
        slider.value_changed.connect(func(v):
            lbl.text = "%s  (Δt = %.1fs)  ->  %.1f km" % [st["name"], st["dt"], v]
            _check_seismic_solution()
        )
        row.add_child(slider)
        _station_sliders.append(slider)

    _puzzle_status_lbl = Label.new()
    _puzzle_status_lbl.text = "Status: Calibrating triangulation rings..."
    _puzzle_status_lbl.add_theme_font_size_override("font_size", 21)
    _puzzle_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.42))
    root_box.add_child(_puzzle_status_lbl)

    var close_btn := Button.new()
    close_btn.text = "CLOSE CONSOLE"
    close_btn.custom_minimum_size = Vector2(0, 64)
    close_btn.add_theme_font_size_override("font_size", 21)
    close_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    close_btn.pressed.connect(func():
        _puzzle_backdrop.visible = false
        _puzzle_panel.visible = false
    )
    root_box.add_child(close_btn)

func _check_seismic_solution() -> void:
    var matched := 0
    for i in range(STATION_DATA.size()):
        var target_km: float = STATION_DATA[i]["true_km"]
        var current_km: float = _station_sliders[i].value
        if abs(current_km - target_km) <= 1.2:
            matched += 1

    if matched == 3:
        _puzzle_solved = true
        _puzzle_status_lbl.text = "EPICENTER LOCKED! Signal originates 2.4 km beneath the Pine Ridge fault."
        _puzzle_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.62))
        AudioDirector.play_sfx("res://assets/audio/sfx_piezolite_pulse.wav")
        AudioDirector.set_mood("Discovery")
        GameState.trigger_haptic(60)
        GameState.unlock_journal(
            "sci_seismology_triangulation",
            "Seismic Triangulation (P-Wave vs S-Wave)",
            "Primary (P) waves travel through Earth's crust at ~6.0 km/s while Secondary (S) waves travel at ~3.5 km/s. Multiplying their arrival delay (Δt) by 8.4 km/s gives the exact distance to the epicenter; intersecting 3 stations pinpoints its location.",
            true
        )
        GameState.mark_level_complete(1)
        GameState.set_objective("LEVEL 1 COMPLETE — Open MENU -> Field Journal to read your discoveries.")
        _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
        _show_narrative("REVELATION: The epicenter isn't an earthquake—it's a rhythmic harmonic signal pulsing from an uncharted ravine below. Chapter I, Level 1 Complete!")
    else:
        _puzzle_status_lbl.text = "Stations calibrated: %d / 3  (Tip: Multiply Δt by 8.4)" % matched

func _show_narrative(text: String) -> void:
    _dialog_lbl.text = text
    _dialog_panel.visible = true

func _on_interact_pressed() -> void:
    if _focused_item.is_empty():
        return
    GameState.trigger_haptic(30)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")

    match _focused_item["id"]:
        "field_recorder":
            AudioDirector.set_mood("Tension")
            GameState.set_curiosity_phase("Investigate")
            GameState.unlock_journal(
                "anom_recorder_14days",
                "Outpost Zero Audio Tape #04",
                "The station's magnetic recorder captured Dr. Aria Sen's own voice arriving at Outpost Zero—timestamped 14 days BEFORE she was dispatched.",
                false
            )
            GameState.set_objective("Scan the glowing Piezolite rock specimen and triangulate the signal on the Seismic Console.")
            _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
            _show_narrative("AUDIO PLAYBACK: '...Aria Sen logging arrival at Outpost Zero...' — Wait. That's YOUR voice. Timestamped 14 days ago.")
        "piezolite_specimen":
            AudioDirector.play_sfx("res://assets/audio/sfx_piezolite_pulse.wav")
            GameState.unlock_journal(
                "anom_piezolite_vein",
                "Piezolite Mineral Resonance",
                "An unidentified crystalline silicate vibrating at 1.8 Hz in sync with geomagnetic fluctuations. Appears to store physical acoustic echoes.",
                false
            )
            _show_narrative("PIEZOLITE SPECIMEN: The dark crystal hums softly under your palm, pulsing in exact rhythm with the station's seismograph.")
        "seismic_console":
            _dialog_panel.visible = false
            _puzzle_backdrop.visible = true
            _puzzle_panel.visible = true

func _input(event: InputEvent) -> void:
    if _puzzle_panel != null and _puzzle_panel.visible:
        return

    if event is InputEventScreenTouch:
        if event.pressed:
            _active_touches[event.index] = event.position
            var split_x := get_viewport().get_visible_rect().size.x * (0.35 if GameState.one_handed_mode else 0.45)
            if event.position.x < split_x and _move_touch_id == -1:
                _move_touch_id = event.index
                _move_origin = event.position
                _move_vec = Vector2.ZERO
            elif _look_touch_id == -1:
                _look_touch_id = event.index
        else:
            _active_touches.erase(event.index)
            if event.index == _move_touch_id:
                _move_touch_id = -1
                _move_vec = Vector2.ZERO
                _joy_knob.position = Vector2(58, 58)
            if event.index == _look_touch_id:
                _look_touch_id = -1
            if _active_touches.size() < 2:
                _prev_pinch_dist = 0.0

    elif event is InputEventScreenDrag:
        _active_touches[event.index] = event.position

        if _active_touches.size() == 2 and _move_touch_id == -1:
            var keys := _active_touches.keys()
            var dist: float = _active_touches[keys[0]].distance_to(_active_touches[keys[1]])
            if _prev_pinch_dist > 0.0:
                var diff := _prev_pinch_dist - dist
                _camera.fov = clamp(_camera.fov + diff * 0.06, 28.0, 68.0)
            _prev_pinch_dist = dist
            return

        if event.index == _move_touch_id:
            var delta_pos: Vector2 = (event.position - _move_origin) / 95.0
            _move_vec = delta_pos.limit_length(1.0)
            _joy_knob.position = Vector2(58, 58) + _move_vec * 54.0
        elif event.index == _look_touch_id:
            _yaw -= event.relative.x * GameState.camera_sensitivity
            _pitch = clamp(_pitch - event.relative.y * GameState.camera_sensitivity, -65.0, 70.0)

func _physics_process(delta: float) -> void:
    if _fps_lbl != null:
        _fps_lbl.text = "FPS: %d" % Engine.get_frames_per_second()
    if _player == null:
        return

    _player.rotation_degrees.y = _yaw
    _cam_pivot.rotation_degrees.x = _pitch

    var speed := 3.8
    var dir := (_player.transform.basis * Vector3(_move_vec.x, 0.0, _move_vec.y)).normalized()
    _player.velocity.x = dir.x * speed * _move_vec.length()
    _player.velocity.z = dir.z * speed * _move_vec.length()
    if not _player.is_on_floor():
        _player.velocity.y -= 9.8 * delta
    _player.move_and_slide()

    _focused_item = {}
    var best_dist := 4.2
    var cam_pos := _camera.global_position
    var cam_fwd := -_camera.global_transform.basis.z
    for item in _interactables:
        var node: Node3D = item["node"]
        var to_item := node.global_position - cam_pos
        var d := to_item.length()
        if d < best_dist and cam_fwd.dot(to_item.normalized()) > 0.45:
            best_dist = d
            _focused_item = item

    if not _focused_item.is_empty() and not _puzzle_panel.visible:
        _interact_btn.text = _focused_item["label"]
        _interact_btn.visible = true
    else:
        _interact_btn.visible = false

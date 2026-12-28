extends Node3D

const CircularJoystickScript: GDScript = preload("res://scripts/ui/circular_joystick.gd")
const HarmonicTunerScript: GDScript = preload("res://scripts/ui/harmonic_tuner.gd")

var _player: CharacterBody3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _flashlight: SpotLight3D
var _flashlight_on: bool = true
var _flashlight_btn: Button
var _yaw: float = 0.0
var _pitch: float = -3.0

var _move_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_vec: Vector2 = Vector2.ZERO

var _look_touch_id: int = -1
var _look_start_pos: Vector2 = Vector2.ZERO
var _look_start_time: float = 0.0

var _walk_bob_time: float = 0.0
var _step_accum: float = 0.0
var _pulse_time: float = 0.0

var _interactables: Array = []
var _focused_item: Dictionary = {}

var _vault_door_left: MeshInstance3D
var _vault_door_right: MeshInstance3D
var _vault_light: OmniLight3D
var _vault_unlocked: bool = false
var _vault_open_progress: float = 0.0

var _objective_lbl: Label
var _fps_lbl: Label
var _dialog_panel: PanelContainer
var _dialog_lbl: Label
var _dialog_timer: float = 0.0
var _interact_btn: Button
var _joystick: Control

var _tuner_backdrop: ColorRect
var _tuner_panel: PanelContainer
var _tuner_view: Control
var _tuner_status_lbl: Label
var _freq_slider: HSlider
var _amp_slider: HSlider
var _phase_slider: HSlider
var _freq_lbl: Label
var _amp_lbl: Label
var _phase_lbl: Label

var _finale_backdrop: ColorRect
var _finale_panel: PanelContainer

func _ready() -> void:
    GameState.current_level = 2
    GameState.set_objective("Explore Pine Ridge Ravine: inspect the camp, Piezolite fault vein, and tune the Resonator Relay.")
    _build_canyon_environment()
    _build_ravine_world()
    _build_player()
    _build_hud()
    _build_harmonic_tuner_ui()
    _build_level2_finale_modal()

    AudioDirector.set_mood("Tension")
    _start_ravine_wind()
    _show_narrative("06:48 AM — PINE RIDGE RAVINE. The 1.8 Hz pulse is stronger down here. Follow the glowing Piezolite veins toward the subterranean vault.", 8.5)

func _start_ravine_wind() -> void:
    var wres: Resource = load("res://assets/audio/amb_himalayan_wind.wav")
    if wres is AudioStreamWAV:
        var wav: AudioStreamWAV = wres
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.get_length() * wav.mix_rate)
        var wp: AudioStreamPlayer = AudioStreamPlayer.new()
        wp.stream = wav
        wp.volume_db = -8.0
        add_child(wp)
        wp.play()

func _build_canyon_environment() -> void:
    var wenv: WorldEnvironment = WorldEnvironment.new()
    var env: Environment = Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky: Sky = Sky.new()
    var smat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
    smat.sky_top_color = Color(0.04, 0.08, 0.14)
    smat.sky_horizon_color = Color(0.18, 0.28, 0.34)
    smat.ground_bottom_color = Color(0.03, 0.05, 0.07)
    smat.ground_horizon_color = Color(0.10, 0.14, 0.18)
    sky.sky_material = smat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.45
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.fog_enabled = true
    env.fog_light_color = Color(0.14, 0.22, 0.28)
    env.fog_density = 0.018
    if GameState.graphics_preset in ["High", "Ultra"]:
        env.glow_enabled = true
        env.glow_intensity = 0.55
        env.glow_bloom = 0.24
    wenv.environment = env
    add_child(wenv)

    var moon: DirectionalLight3D = DirectionalLight3D.new()
    moon.rotation_degrees = Vector3(-42.0, 20.0, 0.0)
    moon.light_color = Color(0.62, 0.80, 0.96)
    moon.light_energy = 1.05
    moon.shadow_enabled = (GameState.graphics_preset != "Low")
    add_child(moon)

func _make_pbr_mat(albedo_path: String, normal_path: String, fallback_col: Color, roughness: float, metallic: float, uv_scale: Vector3) -> StandardMaterial3D:
    var m: StandardMaterial3D = StandardMaterial3D.new()
    m.albedo_color = Color(1, 1, 1)
    var alb: Resource = load(albedo_path)
    if alb is Texture2D:
        m.albedo_texture = alb
    else:
        m.albedo_color = fallback_col
    var nrm: Resource = load(normal_path)
    if nrm is Texture2D:
        m.normal_enabled = true
        m.normal_texture = nrm
    m.roughness = roughness
    m.metallic = metallic
    m.uv1_scale = uv_scale
    return m

func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, with_col: bool = true, interact_id: String = "") -> MeshInstance3D:
    var mi: MeshInstance3D = MeshInstance3D.new()
    var box: BoxMesh = BoxMesh.new()
    box.size = sz
    mi.mesh = box
    mi.material_override = mat
    mi.position = pos
    parent.add_child(mi)
    if with_col:
        var sb: StaticBody3D = StaticBody3D.new()
        if interact_id != "":
            sb.set_meta("eoe_interact_id", interact_id)
        var cs: CollisionShape3D = CollisionShape3D.new()
        var sh: BoxShape3D = BoxShape3D.new()
        sh.size = sz
        cs.shape = sh
        sb.add_child(cs)
        mi.add_child(sb)
    return mi

func _build_ravine_world() -> void:
    var mat_slate: StandardMaterial3D = _make_pbr_mat("res://assets/textures/ground_slate_albedo.png", "res://assets/textures/ground_slate_normal.png", Color(0.18, 0.21, 0.23), 0.92, 0.05, Vector3(0.4, 0.4, 0.4))
    mat_slate.uv1_triplanar = true
    mat_slate.uv1_world_triplanar = true

    var mat_cliff: StandardMaterial3D = _make_pbr_mat("res://assets/textures/concrete_foundation_albedo.png", "res://assets/textures/concrete_foundation_normal.png", Color(0.15, 0.17, 0.19), 0.94, 0.04, Vector3(0.35, 0.35, 0.35))
    mat_cliff.albedo_color = Color(0.45, 0.50, 0.56)
    mat_cliff.uv1_triplanar = true
    mat_cliff.uv1_world_triplanar = true

    var mat_wood: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_cabin_albedo.png", "res://assets/textures/wood_cabin_normal.png", Color(0.32, 0.22, 0.15), 0.85, 0.04, Vector3(2, 1, 1))
    var mat_steel: StandardMaterial3D = _make_pbr_mat("res://assets/textures/steel_panel_albedo.png", "res://assets/textures/steel_panel_normal.png", Color(0.38, 0.42, 0.46), 0.36, 0.78, Vector3(2, 2, 1))

    var piezo_shader: Resource = load("res://assets/shaders/piezolite_resonance.gdshader")
    var piezo_mat: Material = mat_steel
    if piezo_shader is Shader:
        var sm: ShaderMaterial = ShaderMaterial.new()
        sm.shader = piezo_shader
        sm.set_shader_parameter("albedo_tex", load("res://assets/textures/piezolite_albedo.png"))
        sm.set_shader_parameter("normal_tex", load("res://assets/textures/piezolite_normal.png"))
        piezo_mat = sm

    # Ravine floor stretching from z = +8 to z = -48
    _add_box(self, Vector3(0, -0.5, -20.0), Vector3(26.0, 1.0, 62.0), mat_slate, true)

    # Towering Left & Right Basalt Canyon Walls (sculpted stepped cliff ledges)
    for side in [-1.0, 1.0]:
        _add_box(self, Vector3(side * 10.5, 6.0, -20.0), Vector3(5.0, 14.0, 62.0), mat_cliff, true)
        _add_box(self, Vector3(side * 13.5, 13.5, -20.0), Vector3(6.0, 12.0, 62.0), mat_cliff, false)
        # Stepped buttress boulders along canyon walls
        for bz in [-4.0, -14.0, -24.0, -34.0, -42.0]:
            var b_mi: MeshInstance3D = _add_box(self, Vector3(side * 7.8, 3.2, bz), Vector3(2.8, 7.2, 4.6), mat_cliff, true)
            b_mi.rotation_degrees.y = side * 14.0

    # Back cliff wall sealing entrance behind player
    _add_box(self, Vector3(0, 6.0, 9.5), Vector3(26.0, 14.0, 3.0), mat_cliff, true)

    # Weathered Wooden Research Catwalk across the shallow ravine floor
    _add_box(self, Vector3(0, 0.04, -18.0), Vector3(2.6, 0.08, 12.0), mat_wood, true)
    for rz in [-13.0, -18.0, -23.0]:
        _add_box(self, Vector3(-1.25, 0.55, rz), Vector3(0.10, 1.0, 0.10), mat_wood, false)
        _add_box(self, Vector3(1.25, 0.55, rz), Vector3(0.10, 1.0, 0.10), mat_wood, false)

    # 1. INTERACTABLE: Abandoned Expedition Camp Tent & Warm Lantern (Left side, z = -9)
    var tent_mat: StandardMaterial3D = StandardMaterial3D.new()
    tent_mat.albedo_color = Color(0.76, 0.42, 0.18)
    tent_mat.roughness = 0.88
    var tent_mi: MeshInstance3D = MeshInstance3D.new()
    var tent_prism: PrismMesh = PrismMesh.new()
    tent_prism.size = Vector3(2.8, 1.9, 3.4)
    tent_mi.mesh = tent_prism
    tent_mi.material_override = tent_mat
    tent_mi.position = Vector3(-4.2, 0.95, -9.0)
    tent_mi.rotation_degrees.y = 24.0
    add_child(tent_mi)

    var camp_crate: MeshInstance3D = _add_box(self, Vector3(-2.4, 0.42, -8.5), Vector3(0.85, 0.84, 0.65), mat_wood, true, "tent_log")
    var lantern_mat: StandardMaterial3D = StandardMaterial3D.new()
    lantern_mat.albedo_color = Color(1.0, 0.84, 0.45)
    lantern_mat.emission_enabled = true
    lantern_mat.emission = Color(1.0, 0.78, 0.36)
    lantern_mat.emission_energy_multiplier = 3.2
    _add_box(camp_crate, Vector3(0.1, 0.56, 0.0), Vector3(0.18, 0.28, 0.18), lantern_mat, false)

    var camp_light: OmniLight3D = OmniLight3D.new()
    camp_light.position = Vector3(-2.3, 1.25, -8.5)
    camp_light.light_color = Color(1.0, 0.78, 0.42)
    camp_light.light_energy = 2.6
    camp_light.omni_range = 10.5
    add_child(camp_light)
    _interactables.append({"node": camp_crate, "id": "tent_log", "label": "READ EXPEDITION CLIPBOARD"})

    # 2. INTERACTABLE: Glowing Piezolite Fault Vein embedded in East Canyon Wall (z = -20)
    var vein_root: Node3D = Node3D.new()
    vein_root.position = Vector3(6.2, 1.4, -20.0)
    add_child(vein_root)
    var vein_sb: StaticBody3D = StaticBody3D.new()
    vein_sb.set_meta("eoe_interact_id", "fault_vein")
    var vein_cs: CollisionShape3D = CollisionShape3D.new()
    var vein_sh: BoxShape3D = BoxShape3D.new()
    vein_sh.size = Vector3(1.8, 2.6, 2.4)
    vein_cs.shape = vein_sh
    vein_sb.add_child(vein_cs)
    vein_root.add_child(vein_sb)

    for vsp in [
        {"p": Vector3(0, 0.2, 0), "s": Vector3(0.55, 2.2, 0.55), "r": Vector3(12, 20, 48)},
        {"p": Vector3(-0.3, -0.4, 0.6), "s": Vector3(0.42, 1.6, 0.42), "r": Vector3(-18, 10, 56)},
        {"p": Vector3(-0.2, 0.7, -0.5), "s": Vector3(0.38, 1.4, 0.38), "r": Vector3(22, -15, 42)}
    ]:
        var vd: Dictionary = vsp
        var vmi: MeshInstance3D = MeshInstance3D.new()
        var vpr: PrismMesh = PrismMesh.new()
        vpr.size = vd["s"]
        vmi.mesh = vpr
        vmi.position = vd["p"]
        vmi.rotation_degrees = vd["r"]
        vmi.material_override = piezo_mat
        vein_root.add_child(vmi)

    var vein_light: OmniLight3D = OmniLight3D.new()
    vein_light.position = Vector3(-0.8, 0.4, 0)
    vein_light.light_color = Color(0.18, 0.90, 1.0)
    vein_light.light_energy = 2.8
    vein_light.omni_range = 11.0
    vein_root.add_child(vein_light)
    _interactables.append({"node": vein_root, "id": "fault_vein", "label": "ANALYZE PIEZOLITE VEIN"})

    # 3. INTERACTABLE: Acoustic Resonator Relay Console (z = -33, before Subterranean Vault)
    var relay: MeshInstance3D = _add_box(self, Vector3(-2.4, 0.75, -33.0), Vector3(1.2, 1.5, 0.9), mat_steel, true, "resonator_relay")
    var scr_mat: StandardMaterial3D = StandardMaterial3D.new()
    var scr_tex: Resource = load("res://assets/textures/console_seismograph.png")
    if scr_tex is Texture2D:
        scr_mat.albedo_texture = scr_tex
        scr_mat.emission_enabled = true
        scr_mat.emission_texture = scr_tex
        scr_mat.emission_energy_multiplier = 1.4
    _add_box(relay, Vector3(0, 0.32, 0.47), Vector3(0.95, 0.46, 0.04), scr_mat, false)
    _interactables.append({"node": relay, "id": "resonator_relay", "label": "TUNE ACOUSTIC RESONATOR"})

    # 4. SUBTERRANEAN VAULT ARCHWAY & SEALED MONOLITH DOORS (Far End, z = -42)
    _add_box(self, Vector3(-4.5, 4.0, -42.0), Vector3(5.0, 9.0, 2.4), mat_cliff, true)
    _add_box(self, Vector3(4.5, 4.0, -42.0), Vector3(5.0, 9.0, 2.4), mat_cliff, true)
    _add_box(self, Vector3(0, 7.2, -42.0), Vector3(14.0, 3.2, 2.8), mat_cliff, true)

    _vault_door_left = _add_box(self, Vector3(-1.05, 2.8, -42.0), Vector3(2.05, 5.6, 0.65), mat_steel, true, "vault_portal")
    _vault_door_right = _add_box(self, Vector3(1.05, 2.8, -42.0), Vector3(2.05, 5.6, 0.65), mat_steel, true, "vault_portal")
    # Glowing Piezolite seam between vault doors
    _add_box(_vault_door_left, Vector3(1.0, 0.0, 0.34), Vector3(0.10, 4.8, 0.05), piezo_mat, false)
    _add_box(_vault_door_right, Vector3(-1.0, 0.0, 0.34), Vector3(0.10, 4.8, 0.05), piezo_mat, false)

    # Interior golden-cyan chamber glow revealed when doors slide open!
    var chamber_glow_mat: StandardMaterial3D = StandardMaterial3D.new()
    chamber_glow_mat.albedo_color = Color(0.24, 0.96, 0.86)
    chamber_glow_mat.emission_enabled = true
    chamber_glow_mat.emission = Color(0.22, 0.94, 0.82)
    chamber_glow_mat.emission_energy_multiplier = 2.8
    var portal_core: MeshInstance3D = _add_box(self, Vector3(0, 2.6, -45.2), Vector3(3.8, 5.2, 0.4), chamber_glow_mat, true, "vault_portal")
    _interactables.append({"node": portal_core, "id": "vault_portal", "label": "ENTER RESONANCE CHAMBER (L3)"})

    _vault_light = OmniLight3D.new()
    _vault_light.position = Vector3(0, 3.2, -40.2)
    _vault_light.light_color = Color(0.20, 0.90, 0.98)
    _vault_light.light_energy = 1.6
    _vault_light.omni_range = 16.0
    add_child(_vault_light)

func _build_player() -> void:
    _player = CharacterBody3D.new()
    _player.position = Vector3(0, 1.0, 4.0)
    var col: CollisionShape3D = CollisionShape3D.new()
    var cap: CapsuleShape3D = CapsuleShape3D.new()
    cap.radius = 0.36; cap.height = 1.72
    col.shape = cap
    _player.add_child(col)

    _cam_pivot = Node3D.new()
    _cam_pivot.position = Vector3(0, 0.65, 0)
    _player.add_child(_cam_pivot)

    _camera = Camera3D.new()
    _camera.fov = 60.0
    _camera.near = 0.05
    _camera.far = 220.0
    _cam_pivot.add_child(_camera)

    _flashlight = SpotLight3D.new()
    _flashlight.position = Vector3(0.16, -0.14, -0.10)
    _flashlight.light_color = Color(1.0, 0.95, 0.86)
    _flashlight.light_energy = 4.6
    _flashlight.spot_range = 28.0
    _flashlight.spot_angle = 38.0
    _flashlight.visible = true
    _camera.add_child(_flashlight)
    add_child(_player)

func _make_hud_style() -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.04, 0.08, 0.11, 0.88)
    sb.border_color = Color(0.24, 0.78, 0.88, 0.85)
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(10)
    sb.set_content_margin_all(14)
    return sb

func _build_hud() -> void:
    var canvas: CanvasLayer = CanvasLayer.new()
    canvas.layer = 10
    add_child(canvas)

    var obj_panel: PanelContainer = PanelContainer.new()
    obj_panel.position = Vector2(24, 24)
    obj_panel.add_theme_stylebox_override("panel", _make_hud_style())
    canvas.add_child(obj_panel)

    _objective_lbl = Label.new()
    _objective_lbl.text = "L2 OBJECTIVE: " + GameState.current_objective
    _objective_lbl.add_theme_font_size_override("font_size", 19)
    _objective_lbl.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
    obj_panel.add_child(_objective_lbl)

    var top_right: HBoxContainer = HBoxContainer.new()
    top_right.anchor_left = 1.0; top_right.anchor_right = 1.0
    top_right.offset_left = -260; top_right.offset_top = 24
    top_right.offset_right = -24; top_right.offset_bottom = 86
    top_right.add_theme_constant_override("separation", 12)
    canvas.add_child(top_right)

    _fps_lbl = Label.new()
    _fps_lbl.text = "FPS: 60"
    _fps_lbl.add_theme_font_size_override("font_size", 18)
    _fps_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 0.72))
    top_right.add_child(_fps_lbl)

    var menu_btn: Button = Button.new()
    menu_btn.text = "MENU"
    menu_btn.custom_minimum_size = Vector2(118, 56)
    menu_btn.add_theme_font_size_override("font_size", 20)
    menu_btn.add_theme_stylebox_override("normal", _make_hud_style())
    menu_btn.pressed.connect(func():
        GameState.trigger_haptic(20)
        get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
    )
    top_right.add_child(menu_btn)

    var dot: ColorRect = ColorRect.new()
    dot.color = Color(0.95, 0.99, 1.0, 0.78)
    dot.anchor_left = 0.5; dot.anchor_right = 0.5
    dot.anchor_top = 0.5; dot.anchor_bottom = 0.5
    dot.offset_left = -3; dot.offset_right = 3
    dot.offset_top = -3; dot.offset_bottom = 3
    dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(dot)

    _joystick = CircularJoystickScript.new()
    _joystick.anchor_top = 1.0; _joystick.anchor_bottom = 1.0
    _joystick.offset_left = 36; _joystick.offset_top = -216
    _joystick.offset_right = 216; _joystick.offset_bottom = -36
    _joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(_joystick)

    _interact_btn = Button.new()
    _interact_btn.text = "INVESTIGATE"
    _interact_btn.visible = false
    _interact_btn.anchor_left = 1.0; _interact_btn.anchor_right = 1.0
    _interact_btn.anchor_top = 1.0; _interact_btn.anchor_bottom = 1.0
    _interact_btn.offset_left = -370; _interact_btn.offset_top = -126
    _interact_btn.offset_right = -36; _interact_btn.offset_bottom = -42
    _interact_btn.add_theme_font_size_override("font_size", 21)
    _interact_btn.add_theme_stylebox_override("normal", _make_hud_style())
    _interact_btn.pressed.connect(func():
        if not _focused_item.is_empty():
            _trigger_interaction(str(_focused_item["id"]))
    )
    canvas.add_child(_interact_btn)

    _flashlight_btn = Button.new()
    _flashlight_btn.text = "LIGHT: ON"
    _flashlight_btn.anchor_left = 1.0; _flashlight_btn.anchor_right = 1.0
    _flashlight_btn.anchor_top = 1.0; _flashlight_btn.anchor_bottom = 1.0
    _flashlight_btn.offset_left = -200; _flashlight_btn.offset_top = -204
    _flashlight_btn.offset_right = -36; _flashlight_btn.offset_bottom = -142
    _flashlight_btn.add_theme_font_size_override("font_size", 18)
    _flashlight_btn.add_theme_stylebox_override("normal", _make_hud_style())
    _flashlight_btn.pressed.connect(func():
        _flashlight_on = not _flashlight_on
        if _flashlight != null:
            _flashlight.visible = _flashlight_on
        _flashlight_btn.text = "LIGHT: ON" if _flashlight_on else "LIGHT: OFF"
        AudioDirector.play_sfx("res://assets/audio/sfx_flashlight_click.wav")
        GameState.trigger_haptic(18)
    )
    canvas.add_child(_flashlight_btn)

    _dialog_panel = PanelContainer.new()
    _dialog_panel.anchor_left = 0.5; _dialog_panel.anchor_right = 0.5
    _dialog_panel.anchor_top = 1.0; _dialog_panel.anchor_bottom = 1.0
    _dialog_panel.offset_left = -430; _dialog_panel.offset_top = -132
    _dialog_panel.offset_right = 430; _dialog_panel.offset_bottom = -28
    _dialog_panel.add_theme_stylebox_override("panel", _make_hud_style())
    _dialog_panel.gui_input.connect(func(ev: InputEvent):
        if ev is InputEventScreenTouch and ev.pressed:
            _dialog_panel.visible = false
            _dialog_timer = 0.0
    )
    canvas.add_child(_dialog_panel)

    _dialog_lbl = Label.new()
    _dialog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
    _dialog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _dialog_lbl.add_theme_font_size_override("font_size", 20)
    _dialog_panel.add_child(_dialog_lbl)

func _build_harmonic_tuner_ui() -> void:
    var canvas: CanvasLayer = CanvasLayer.new()
    canvas.layer = 20
    add_child(canvas)

    _tuner_backdrop = ColorRect.new()
    _tuner_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _tuner_backdrop.color = Color(0.01, 0.03, 0.05, 0.86)
    _tuner_backdrop.visible = false
    canvas.add_child(_tuner_backdrop)

    _tuner_panel = PanelContainer.new()
    _tuner_panel.visible = false
    _tuner_panel.anchor_left = 0.5; _tuner_panel.anchor_right = 0.5
    _tuner_panel.anchor_top = 0.5; _tuner_panel.anchor_bottom = 0.5
    _tuner_panel.offset_left = -560; _tuner_panel.offset_right = 560
    _tuner_panel.offset_top = -350; _tuner_panel.offset_bottom = 350
    var p_st: StyleBoxFlat = StyleBoxFlat.new()
    p_st.bg_color = Color(0.04, 0.07, 0.10, 0.99)
    p_st.border_color = Color(0.24, 0.84, 0.94, 0.95)
    p_st.set_border_width_all(3)
    p_st.set_corner_radius_all(12)
    p_st.set_content_margin_all(22)
    _tuner_panel.add_theme_stylebox_override("panel", p_st)
    canvas.add_child(_tuner_panel)

    var vb: VBoxContainer = VBoxContainer.new()
    vb.add_theme_constant_override("separation", 12)
    _tuner_panel.add_child(vb)

    var title: Label = Label.new()
    title.text = "ACOUSTIC RESONATOR RELAY — CONSTRUCTIVE WAVE INTERFERENCE"
    title.add_theme_font_size_override("font_size", 22)
    title.add_theme_color_override("font_color", Color(0.32, 0.92, 0.98))
    vb.add_child(title)

    var hint: Label = Label.new()
    hint.text = "REAL WAVE PHYSICS: Match the Piezolite signal's Frequency (1.8 Hz), Amplitude, and Phase so both waves overlap in constructive resonance (>= 94%)."
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD
    hint.add_theme_font_size_override("font_size", 16)
    hint.add_theme_color_override("font_color", Color(0.84, 0.91, 0.96))
    vb.add_child(hint)

    _tuner_view = HarmonicTunerScript.new()
    _tuner_view.custom_minimum_size = Vector2(0, 200)
    vb.add_child(_tuner_view)

    # Row 1: Frequency
    var r1: HBoxContainer = HBoxContainer.new()
    vb.add_child(r1)
    _freq_lbl = Label.new()
    _freq_lbl.text = "Frequency: 1.10 Hz"
    _freq_lbl.custom_minimum_size = Vector2(260, 0)
    _freq_lbl.add_theme_font_size_override("font_size", 18)
    r1.add_child(_freq_lbl)
    _freq_slider = HSlider.new()
    _freq_slider.min_value = 0.8; _freq_slider.max_value = 3.0; _freq_slider.step = 0.05; _freq_slider.value = 1.1
    _freq_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _freq_slider.value_changed.connect(func(_v: float): _update_tuner())
    r1.add_child(_freq_slider)

    # Row 2: Amplitude
    var r2: HBoxContainer = HBoxContainer.new()
    vb.add_child(r2)
    _amp_lbl = Label.new()
    _amp_lbl.text = "Amplitude: 0.45"
    _amp_lbl.custom_minimum_size = Vector2(260, 0)
    _amp_lbl.add_theme_font_size_override("font_size", 18)
    r2.add_child(_amp_lbl)
    _amp_slider = HSlider.new()
    _amp_slider.min_value = 0.20; _amp_slider.max_value = 1.00; _amp_slider.step = 0.05; _amp_slider.value = 0.45
    _amp_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _amp_slider.value_changed.connect(func(_v: float): _update_tuner())
    r2.add_child(_amp_slider)

    # Row 3: Phase Shift
    var r3: HBoxContainer = HBoxContainer.new()
    vb.add_child(r3)
    _phase_lbl = Label.new()
    _phase_lbl.text = "Phase Shift: 0 deg"
    _phase_lbl.custom_minimum_size = Vector2(260, 0)
    _phase_lbl.add_theme_font_size_override("font_size", 18)
    r3.add_child(_phase_lbl)
    _phase_slider = HSlider.new()
    _phase_slider.min_value = 0.0; _phase_slider.max_value = 180.0; _phase_slider.step = 5.0; _phase_slider.value = 0.0
    _phase_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _phase_slider.value_changed.connect(func(_v: float): _update_tuner())
    r3.add_child(_phase_slider)

    _tuner_status_lbl = Label.new()
    _tuner_status_lbl.text = "Status: Aligning transducer waveform..."
    _tuner_status_lbl.add_theme_font_size_override("font_size", 19)
    _tuner_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.42))
    vb.add_child(_tuner_status_lbl)

    var close_btn: Button = Button.new()
    close_btn.text = "CLOSE RELAY"
    close_btn.custom_minimum_size = Vector2(0, 54)
    close_btn.add_theme_font_size_override("font_size", 19)
    close_btn.add_theme_stylebox_override("normal", _make_hud_style())
    close_btn.pressed.connect(func():
        _tuner_backdrop.visible = false
        _tuner_panel.visible = false
    )
    vb.add_child(close_btn)

func _build_level2_finale_modal() -> void:
    var canvas: CanvasLayer = CanvasLayer.new()
    canvas.layer = 25
    add_child(canvas)

    _finale_backdrop = ColorRect.new()
    _finale_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _finale_backdrop.color = Color(0.01, 0.03, 0.06, 0.88)
    _finale_backdrop.visible = false
    canvas.add_child(_finale_backdrop)

    _finale_panel = PanelContainer.new()
    _finale_panel.visible = false
    _finale_panel.anchor_left = 0.5; _finale_panel.anchor_right = 0.5
    _finale_panel.anchor_top = 0.5; _finale_panel.anchor_bottom = 0.5
    _finale_panel.offset_left = -480; _finale_panel.offset_right = 480
    _finale_panel.offset_top = -250; _finale_panel.offset_bottom = 250
    var fst: StyleBoxFlat = StyleBoxFlat.new()
    fst.bg_color = Color(0.04, 0.08, 0.12, 0.99)
    fst.border_color = Color(0.32, 0.98, 0.72, 0.95)
    fst.set_border_width_all(3)
    fst.set_corner_radius_all(14)
    fst.set_content_margin_all(28)
    _finale_panel.add_theme_stylebox_override("panel", fst)
    canvas.add_child(_finale_panel)

    var vb: VBoxContainer = VBoxContainer.new()
    vb.add_theme_constant_override("separation", 16)
    _finale_panel.add_child(vb)

    var tl: Label = Label.new()
    tl.text = "CHAPTER I • LEVEL 2 COMPLETE — PINE RIDGE RAVINE"
    tl.add_theme_font_size_override("font_size", 24)
    tl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.72))
    vb.add_child(tl)

    var body: Label = Label.new()
    body.text = "As the monolith vault doors part, warm harmonic air rushes out from deep beneath the Himalayan fault line. Inside, a vast subterranean cavern hums with synchronized Piezolite pillars—and the echoes of voices that haven't spoken yet.

COMING NEXT — LEVEL 3: THE RESONANCE CHAMBER"
    body.autowrap_mode = TextServer.AUTOWRAP_WORD
    body.add_theme_font_size_override("font_size", 19)
    vb.add_child(body)

    var btn_row: HBoxContainer = HBoxContainer.new()
    btn_row.add_theme_constant_override("separation", 14)
    vb.add_child(btn_row)

    var keep_btn: Button = Button.new()
    keep_btn.text = "KEEP EXPLORING"
    keep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    keep_btn.custom_minimum_size = Vector2(0, 58)
    keep_btn.add_theme_font_size_override("font_size", 19)
    keep_btn.add_theme_stylebox_override("normal", _make_hud_style())
    keep_btn.pressed.connect(func():
        _finale_backdrop.visible = false
        _finale_panel.visible = false
    )
    btn_row.add_child(keep_btn)

    var menu_btn: Button = Button.new()
    menu_btn.text = "MAIN MENU & JOURNAL"
    menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    menu_btn.custom_minimum_size = Vector2(0, 58)
    menu_btn.add_theme_font_size_override("font_size", 19)
    menu_btn.add_theme_stylebox_override("normal", _make_hud_style())
    menu_btn.pressed.connect(func():
        get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
    )
    btn_row.add_child(menu_btn)

func _update_tuner() -> void:
    var f: float = _freq_slider.value
    var a: float = _amp_slider.value
    var p: float = _phase_slider.value
    _freq_lbl.text = "Frequency: %.2f Hz" % f
    _amp_lbl.text = "Amplitude: %.2f" % a
    _phase_lbl.text = "Phase Shift: %d deg" % int(p)

    var err_f: float = abs(f - 1.8) / 1.0
    var err_a: float = abs(a - 0.75) / 0.6
    var err_p: float = abs(p - 90.0) / 90.0
    var score: float = clamp((1.0 - (err_f * 0.45 + err_a * 0.25 + err_p * 0.30)) * 100.0, 0.0, 100.0)
    var is_lock: bool = (score >= 93.5)

    if _tuner_view != null:
        _tuner_view.call("set_params", f, a, p, score, is_lock)

    if is_lock:
        if not _vault_unlocked:
            _vault_unlocked = true
            AudioDirector.play_sfx("res://assets/audio/sfx_vault_unlock.wav")
            AudioDirector.set_mood("Discovery")
            GameState.trigger_haptic(140)
            GameState.unlock_journal(
                "sci_constructive_interference",
                "Constructive Wave Interference",
                "When two waves of identical frequency, amplitude, and phase overlap, their displacements add together—amplifying acoustic energy to trigger resonant mechanical locks.",
                true
            )
            GameState.mark_level_complete(2)
            GameState.set_objective("Walk through the unsealed Subterranean Vault doorway ahead.")
            _objective_lbl.text = "L2 OBJECTIVE: " + GameState.current_objective
            _show_narrative("RESONANCE LOCKED! The ancient monolith vault doors at the end of the ravine are sliding open!", 9.0)
        _tuner_status_lbl.text = "RESONANCE LOCKED (%d%%) — Subterranean Vault unsealed!" % int(round(score))
        _tuner_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.62))
    else:
        _tuner_status_lbl.text = "Resonance Match: %d%%  (Target: 1.80 Hz, 0.75 Amp, 90 deg Phase)" % int(round(score))

func _show_narrative(text: String, duration: float = 6.5) -> void:
    _dialog_lbl.text = text
    _dialog_panel.visible = true
    _dialog_timer = duration

func _trigger_interaction(id: String) -> void:
    GameState.trigger_haptic(30)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
    match id:
        "tent_log":
            GameState.unlock_journal(
                "anom_future_clipboard",
                "Expedition Camp Clipboard (Dated Tomorrow)",
                "Inside the abandoned ravine tent lies Dr. Aria Sen's own waterproof field log—bearing tomorrow's date and sketches of a subterranean vault door.",
                false
            )
            _show_narrative("FIELD CLIPBOARD: Your handwriting, your badge ID... dated TOMORROW. How long has this ravine been echoing time?", 8.5)
        "fault_vein":
            AudioDirector.play_sfx("res://assets/audio/sfx_piezolite_pulse.wav")
            GameState.unlock_journal(
                "sci_piezoelectricity",
                "Piezoelectric Effect in Silicate Minerals",
                "Real crystalline minerals like quartz generate measurable electric charge under tectonic compression—a phenomenon geologists study to monitor crustal stress.",
                true
            )
            _show_narrative("PIEZOLITE VEIN: Massive crystal veins pulse down the basalt cliff wall, carrying acoustic vibrations toward the sealed vault.", 7.5)
        "resonator_relay":
            _dialog_panel.visible = false
            _tuner_backdrop.visible = true
            _tuner_panel.visible = true
            _update_tuner()
        "vault_portal":
            if _vault_unlocked:
                _dialog_panel.visible = false
                _finale_backdrop.visible = true
                _finale_panel.visible = true
            else:
                _show_narrative("SEALED MONOLITH VAULT: Locked by an acoustic resonance seal. Tune the Resonator Relay nearby to open it.", 7.0)

func _try_direct_tap_raycast(screen_pos: Vector2) -> bool:
    if _camera == null:
        return false
    var from: Vector3 = _camera.project_ray_origin(screen_pos)
    var to: Vector3 = from + _camera.project_ray_normal(screen_pos) * 8.5
    var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
    var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return false
    var collider = hit.get("collider", null)
    if collider is Node and collider.has_meta("eoe_interact_id"):
        _trigger_interaction(str(collider.get_meta("eoe_interact_id")))
        return true
    return false

func _input(event: InputEvent) -> void:
    if (_tuner_panel != null and _tuner_panel.visible) or (_finale_panel != null and _finale_panel.visible):
        return
    if event is InputEventScreenTouch:
        var tev: InputEventScreenTouch = event
        if tev.pressed:
            var split_x: float = get_viewport().get_visible_rect().size.x * (0.32 if GameState.one_handed_mode else 0.40)
            if tev.position.x < split_x and _move_touch_id == -1:
                _move_touch_id = tev.index
                _move_origin = tev.position
                _move_vec = Vector2.ZERO
                _joystick.call("set_stick", Vector2.ZERO, true)
            elif _look_touch_id == -1:
                _look_touch_id = tev.index
                _look_start_pos = tev.position
                _look_start_time = Time.get_ticks_msec() * 0.001
        else:
            if tev.index == _move_touch_id:
                _move_touch_id = -1
                _move_vec = Vector2.ZERO
                _joystick.call("set_stick", Vector2.ZERO, false)
            if tev.index == _look_touch_id:
                var elapsed: float = (Time.get_ticks_msec() * 0.001) - _look_start_time
                if elapsed < 0.35 and tev.position.distance_to(_look_start_pos) < 28.0:
                    _try_direct_tap_raycast(tev.position)
                _look_touch_id = -1
    elif event is InputEventScreenDrag:
        var dev: InputEventScreenDrag = event
        if dev.index == _move_touch_id:
            var delta_pos: Vector2 = (dev.position - _move_origin) / 95.0
            _move_vec = delta_pos.limit_length(1.0)
            _joystick.call("set_stick", _move_vec, true)
        elif dev.index == _look_touch_id:
            _yaw -= dev.relative.x * GameState.camera_sensitivity
            _pitch = clamp(_pitch - dev.relative.y * GameState.camera_sensitivity, -65.0, 70.0)

func _physics_process(delta: float) -> void:
    if _fps_lbl != null:
        _fps_lbl.text = "FPS: %d" % Engine.get_frames_per_second()

    if _dialog_panel != null and _dialog_panel.visible and _dialog_timer > 0.0:
        _dialog_timer -= delta
        if _dialog_timer <= 0.0:
            _dialog_panel.visible = false

    _pulse_time += delta
    if _vault_unlocked and _vault_open_progress < 1.0:
        _vault_open_progress = min(1.0, _vault_open_progress + delta * 0.45)
        if _vault_door_left != null:
            _vault_door_left.position.x = lerpf(-1.05, -2.95, _vault_open_progress)
        if _vault_door_right != null:
            _vault_door_right.position.x = lerpf(1.05, 2.95, _vault_open_progress)
        if _vault_light != null:
            _vault_light.light_energy = 1.6 + _vault_open_progress * 3.8

    if _player == null:
        return

    _player.rotation_degrees.y = _yaw
    _cam_pivot.rotation_degrees.x = _pitch

    var speed: float = 4.1
    var move_len: float = _move_vec.length()
    var dir: Vector3 = (_player.transform.basis * Vector3(_move_vec.x, 0.0, _move_vec.y)).normalized()
    _player.velocity.x = dir.x * speed * move_len
    _player.velocity.z = dir.z * speed * move_len
    if not _player.is_on_floor():
        _player.velocity.y -= 9.8 * delta
    _player.move_and_slide()

    if move_len > 0.15 and _player.is_on_floor():
        _walk_bob_time += delta * 9.5 * move_len
        _cam_pivot.position.y = 0.65 + sin(_walk_bob_time) * 0.032
        _step_accum += delta * speed * move_len
        if _step_accum >= 1.85:
            _step_accum = 0.0
            var on_bridge: bool = abs(_player.position.x) < 1.5 and _player.position.z < -12.0 and _player.position.z > -24.0
            AudioDirector.play_footstep(on_bridge)
    else:
        _cam_pivot.position.y = move_toward(_cam_pivot.position.y, 0.65, delta * 0.4)

    _focused_item = {}
    var best_dist: float = 6.2
    var cam_pos: Vector3 = _camera.global_position
    var cam_fwd: Vector3 = -_camera.global_transform.basis.z
    for item in _interactables:
        var d_item: Dictionary = item
        var node: Node3D = d_item["node"]
        var to_item: Vector3 = node.global_position - cam_pos
        var dist: float = to_item.length()
        if dist < best_dist and cam_fwd.dot(to_item.normalized()) > 0.35:
            best_dist = dist
            _focused_item = d_item

    var modal_open: bool = (_tuner_panel != null and _tuner_panel.visible) or (_finale_panel != null and _finale_panel.visible)
    if not _focused_item.is_empty() and not modal_open:
        _interact_btn.text = str(_focused_item["label"])
        _interact_btn.visible = true
    else:
        _interact_btn.visible = false

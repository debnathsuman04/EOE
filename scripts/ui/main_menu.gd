extends Control

var _modal_backdrop: ColorRect
var _journal_panel: PanelContainer
var _settings_panel: PanelContainer
var _credits_panel: PanelContainer

var _journal_list: VBoxContainer
var _quality_btn: Button
var _onehand_btn: Button
var _haptics_btn: Button
var _volume_slider: HSlider

var _bg_cam: Camera3D
var _bg_cam_time: float = 0.0

var _intro_layer: Control
var _intro_top: TextureRect
var _intro_bot: TextureRect
var _intro_time: float = 0.0
var _intro_active: bool = false
var _shear_played: bool = false

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    AudioDirector.set_mood("Calm")
    _build_live_3d_backdrop()
    _build_editorial_ui()
    _build_modals()

    if not GameState.intro_played:
        GameState.intro_played = true
        _build_welcome_intro_overlay()
        _intro_active = true

func _add_menu_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
    var mi: MeshInstance3D = MeshInstance3D.new()
    var b: BoxMesh = BoxMesh.new()
    b.size = sz
    mi.mesh = b
    mi.material_override = mat
    mi.position = pos
    parent.add_child(mi)
    return mi

func _add_menu_pine(parent: Node3D, pos: Vector3, sc: float, bark: Material, fol: Material) -> void:
    var r: Node3D = Node3D.new()
    r.position = pos
    parent.add_child(r)
    var tr: MeshInstance3D = MeshInstance3D.new()
    var tc: CylinderMesh = CylinderMesh.new()
    tc.top_radius = 0.12 * sc; tc.bottom_radius = 0.24 * sc; tc.height = 3.8 * sc
    tr.mesh = tc; tr.material_override = bark; tr.position = Vector3(0, 1.9 * sc, 0)
    r.add_child(tr)
    for k in range(4):
        var cm: MeshInstance3D = MeshInstance3D.new()
        var cone: CylinderMesh = CylinderMesh.new()
        cone.top_radius = 0.04 * sc
        cone.bottom_radius = (2.1 - float(k) * 0.42) * sc
        cone.height = 1.9 * sc
        cone.radial_segments = 7
        cm.mesh = cone; cm.material_override = fol
        cm.position = Vector3(0, (2.2 + float(k) * 1.15) * sc, 0)
        cm.rotation_degrees.y = float(k) * 38.0
        r.add_child(cm)

func _build_live_3d_backdrop() -> void:
    # UPGRADED Twilight 3D Outpost Zero Vista (framed timber cabin, mullioned glow, pines, distant ravine beam)
    var svc: SubViewportContainer = SubViewportContainer.new()
    svc.set_anchors_preset(Control.PRESET_FULL_RECT)
    svc.stretch = true
    svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(svc)

    var sv: SubViewport = SubViewport.new()
    sv.size = Vector2i(1280, 720)
    sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    svc.add_child(sv)

    var root3d: Node3D = Node3D.new()
    sv.add_child(root3d)

    var wenv: WorldEnvironment = WorldEnvironment.new()
    var env: Environment = Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky: Sky = Sky.new()
    var smat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
    smat.sky_top_color = Color(0.04, 0.07, 0.13)
    smat.sky_horizon_color = Color(0.26, 0.33, 0.40)
    smat.ground_bottom_color = Color(0.03, 0.05, 0.07)
    smat.ground_horizon_color = Color(0.14, 0.19, 0.24)
    sky.sky_material = smat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.62
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.fog_enabled = true
    env.fog_light_color = Color(0.19, 0.25, 0.31)
    env.fog_density = 0.015
    wenv.environment = env
    root3d.add_child(wenv)

    var moon: DirectionalLight3D = DirectionalLight3D.new()
    moon.rotation_degrees = Vector3(-26.0, 38.0, 0.0)
    moon.light_color = Color(0.72, 0.84, 0.98)
    moon.light_energy = 1.25
    root3d.add_child(moon)

    # Closed double-sided Himalayan peaks silhouette
    var st: SurfaceTool = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var segs: int = 48
    for i in range(segs):
        var a0: float = (float(i) / float(segs)) * TAU
        var a1: float = (float(i + 1) / float(segs)) * TAU
        var h0: float = 9.0 + sin(a0 * 4.0) * 4.5 + cos(a0 * 7.0) * 3.0 + 4.5
        var h1: float = 9.0 + sin(a1 * 4.0) * 4.5 + cos(a1 * 7.0) * 3.0 + 4.5
        var p0: Vector3 = Vector3(cos(a0) * 32.0, -2.5, sin(a0) * 32.0)
        var p1: Vector3 = Vector3(cos(a1) * 32.0, -2.5, sin(a1) * 32.0)
        var p2: Vector3 = Vector3(cos(a1) * 58.0, h1, sin(a1) * 58.0)
        var p3: Vector3 = Vector3(cos(a0) * 58.0, h0, sin(a0) * 58.0)
        st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
        st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)
    st.generate_normals()
    var peak_mi: MeshInstance3D = MeshInstance3D.new()
    peak_mi.mesh = st.commit()
    var peak_mat: StandardMaterial3D = StandardMaterial3D.new()
    peak_mat.albedo_color = Color(0.11, 0.14, 0.18)
    peak_mat.roughness = 0.95
    peak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    peak_mi.material_override = peak_mat
    root3d.add_child(peak_mi)

    var fmat: StandardMaterial3D = StandardMaterial3D.new()
    fmat.albedo_color = Color(0.09, 0.11, 0.12)
    fmat.roughness = 0.94
    _add_menu_box(root3d, Vector3(0, -0.5, 0), Vector3(80, 1, 80), fmat)

    # Framed Outpost Zero Cabin (timber walls, overhanging steel roof, mullioned warm window, antenna)
    var wood_m: StandardMaterial3D = StandardMaterial3D.new()
    var wtex: Resource = load("res://assets/textures/wood_cabin_albedo.png")
    if wtex is Texture2D:
        wood_m.albedo_texture = wtex
        wood_m.uv1_scale = Vector3(2, 1.5, 1)
    wood_m.albedo_color = Color(0.55, 0.48, 0.44)
    wood_m.roughness = 0.85

    var roof_m: StandardMaterial3D = StandardMaterial3D.new()
    roof_m.albedo_color = Color(0.12, 0.14, 0.16)
    roof_m.roughness = 0.72

    var cab_root: Node3D = Node3D.new()
    cab_root.position = Vector3(4.6, 0.0, -7.8)
    cab_root.rotation_degrees.y = -18.0
    root3d.add_child(cab_root)

    _add_menu_box(cab_root, Vector3(0, 1.7, 0), Vector3(6.4, 3.4, 5.0), wood_m)
    _add_menu_box(cab_root, Vector3(0, 3.55, 0), Vector3(7.3, 0.28, 5.8), roof_m)
    _add_menu_box(cab_root, Vector3(-3.8, 3.8, -1.8), Vector3(0.16, 7.6, 0.16), roof_m)

    var win_mat: StandardMaterial3D = StandardMaterial3D.new()
    win_mat.albedo_color = Color(1.0, 0.80, 0.46)
    win_mat.emission_enabled = true
    win_mat.emission = Color(1.0, 0.72, 0.34)
    win_mat.emission_energy_multiplier = 2.8
    _add_menu_box(cab_root, Vector3(0.4, 1.9, 2.52), Vector3(2.8, 1.25, 0.08), win_mat)
    # Window mullions
    _add_menu_box(cab_root, Vector3(0.4, 1.9, 2.57), Vector3(0.08, 1.28, 0.06), roof_m)
    _add_menu_box(cab_root, Vector3(-0.3, 1.9, 2.57), Vector3(0.06, 1.28, 0.06), roof_m)
    _add_menu_box(cab_root, Vector3(1.1, 1.9, 2.57), Vector3(0.06, 1.28, 0.06), roof_m)
    _add_menu_box(cab_root, Vector3(0.4, 1.9, 2.57), Vector3(2.84, 0.07, 0.06), roof_m)

    var warm_light: OmniLight3D = OmniLight3D.new()
    warm_light.position = Vector3(0.4, 2.0, 3.4)
    warm_light.light_color = Color(1.0, 0.74, 0.38)
    warm_light.light_energy = 3.6
    warm_light.omni_range = 12.0
    cab_root.add_child(warm_light)

    # Silhouetted alpine pines framing Outpost Zero
    var bark_m: StandardMaterial3D = StandardMaterial3D.new()
    bark_m.albedo_color = Color(0.16, 0.12, 0.09)
    var fol_m: StandardMaterial3D = StandardMaterial3D.new()
    fol_m.albedo_color = Color(0.06, 0.12, 0.09)
    for pt in [Vector3(-1.5, 0, -10.5), Vector3(9.8, 0, -9.2), Vector3(11.4, 0, -5.0), Vector3(2.2, 0, -14.2), Vector3(-4.2, 0, -6.5)]:
        _add_menu_pine(root3d, pt, 1.05, bark_m, fol_m)

    # Distant cyan Piezolite Ravine Flare pillar on the right horizon
    var beam: MeshInstance3D = MeshInstance3D.new()
    var bcyl: CylinderMesh = CylinderMesh.new()
    bcyl.top_radius = 0.18; bcyl.bottom_radius = 0.55; bcyl.height = 18.0
    beam.mesh = bcyl
    beam.position = Vector3(13.2, 9.0, -16.5)
    var bmat: StandardMaterial3D = StandardMaterial3D.new()
    bmat.albedo_color = Color(0.18, 0.90, 1.0, 0.36)
    bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    bmat.emission_enabled = true
    bmat.emission = Color(0.16, 0.88, 1.0)
    bmat.emission_energy_multiplier = 2.6
    beam.material_override = bmat
    root3d.add_child(beam)

    var piezo_glow: OmniLight3D = OmniLight3D.new()
    piezo_glow.position = Vector3(13.2, 2.5, -16.5)
    piezo_glow.light_color = Color(0.16, 0.88, 1.0)
    piezo_glow.light_energy = 3.2
    piezo_glow.omni_range = 18.0
    root3d.add_child(piezo_glow)

    _bg_cam = Camera3D.new()
    _bg_cam.position = Vector3(-1.5, 2.3, 4.2)
    _bg_cam.fov = 50.0
    root3d.add_child(_bg_cam)
    if _bg_cam.is_inside_tree():
        _bg_cam.look_at(Vector3(4.2, 1.85, -7.8), Vector3.UP)

    var scrim: ColorRect = ColorRect.new()
    scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
    scrim.color = Color(0.03, 0.05, 0.07, 0.44)
    scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(scrim)

func _make_editorial_btn_style(primary: bool = false) -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.90, 0.87, 0.82, 0.96) if primary else Color(0.06, 0.08, 0.10, 0.82)
    sb.border_color = Color(0.94, 0.92, 0.88, 0.96) if primary else Color(0.45, 0.50, 0.56, 0.55)
    sb.set_border_width_all(1 if not primary else 2)
    sb.set_corner_radius_all(4)
    sb.set_content_margin_all(14)
    return sb

func _build_editorial_ui() -> void:
    var col: VBoxContainer = VBoxContainer.new()
    col.anchor_left = 0.06
    col.anchor_right = 0.48
    col.anchor_top = 0.08
    col.anchor_bottom = 0.90
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_theme_constant_override("separation", 12)
    add_child(col)

    var top_row: HBoxContainer = HBoxContainer.new()
    top_row.add_theme_constant_override("separation", 14)
    col.add_child(top_row)

    var icon_rect: TextureRect = TextureRect.new()
    var icon_tex: Resource = load("res://assets/icon.png")
    if icon_tex is Texture2D:
        icon_rect.texture = icon_tex
    icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon_rect.custom_minimum_size = Vector2(54, 54)
    top_row.add_child(icon_rect)

    var studio_lbl: Label = Label.new()
    studio_lbl.text = "S U P R A   S T U D I O"
    studio_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    studio_lbl.add_theme_font_size_override("font_size", 16)
    studio_lbl.add_theme_color_override("font_color", Color(0.76, 0.74, 0.70))
    top_row.add_child(studio_lbl)

    var title: Label = Label.new()
    title.text = "ECHOES OF EARTH"
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    col.add_child(title)

    var subtitle: Label = Label.new()
    subtitle.text = "CHAPTER I: THE AWAKENING  —  LEVELS 1 & 2"
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", Color(0.82, 0.44, 0.28))
    col.add_child(subtitle)

    var spacer: Control = Control.new()
    spacer.custom_minimum_size = Vector2(0, 10)
    col.add_child(spacer)

    var play_btn: Button = Button.new()
    play_btn.text = "LEVEL 1: OUTPOST ZERO"
    play_btn.custom_minimum_size = Vector2(0, 60)
    play_btn.add_theme_font_size_override("font_size", 21)
    play_btn.add_theme_color_override("font_color", Color(0.06, 0.08, 0.10))
    play_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(true))
    play_btn.pressed.connect(func():
        GameState.trigger_haptic(25)
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        get_tree().change_scene_to_file("res://scenes/level1_outpost_zero.tscn")
    )
    col.add_child(play_btn)

    var l2_unlocked: bool = GameState.completed_levels.has(1)
    var play_l2_btn: Button = Button.new()
    play_l2_btn.text = "LEVEL 2: PINE RIDGE RAVINE" if l2_unlocked else "LEVEL 2: PINE RIDGE RAVINE (PLAY)"
    play_l2_btn.custom_minimum_size = Vector2(0, 56)
    play_l2_btn.add_theme_font_size_override("font_size", 19)
    play_l2_btn.add_theme_color_override("font_color", Color(0.42, 0.95, 0.85))
    play_l2_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    play_l2_btn.pressed.connect(func():
        GameState.trigger_haptic(25)
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        get_tree().change_scene_to_file("res://scenes/level2_pine_ridge_ravine.tscn")
    )
    col.add_child(play_l2_btn)

    var journal_btn: Button = Button.new()
    journal_btn.text = "FIELD JOURNAL"
    journal_btn.custom_minimum_size = Vector2(0, 52)
    journal_btn.add_theme_font_size_override("font_size", 18)
    journal_btn.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
    journal_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    journal_btn.pressed.connect(_open_journal)
    col.add_child(journal_btn)

    var settings_btn: Button = Button.new()
    settings_btn.text = "SETTINGS"
    settings_btn.custom_minimum_size = Vector2(0, 52)
    settings_btn.add_theme_font_size_override("font_size", 18)
    settings_btn.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
    settings_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    settings_btn.pressed.connect(_open_settings)
    col.add_child(settings_btn)

    var credits_btn: Button = Button.new()
    credits_btn.text = "CREDITS & OFFLINE PRIVACY"
    credits_btn.custom_minimum_size = Vector2(0, 52)
    credits_btn.add_theme_font_size_override("font_size", 18)
    credits_btn.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
    credits_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    credits_btn.pressed.connect(_open_credits)
    col.add_child(credits_btn)

    var footer: Label = Label.new()
    footer.text = "v0.6.0  •  Offline-First  •  Zero Login  •  Created by Suman Debnath"
    footer.anchor_left = 0.06
    footer.anchor_right = 0.94
    footer.anchor_top = 0.92
    footer.anchor_bottom = 0.98
    footer.add_theme_font_size_override("font_size", 14)
    footer.add_theme_color_override("font_color", Color(0.62, 0.66, 0.70))
    add_child(footer)

func _build_welcome_intro_overlay() -> void:
    _intro_layer = Control.new()
    _intro_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(_intro_layer)

    var bg: ColorRect = ColorRect.new()
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.color = Color(0.051, 0.067, 0.078, 1.0)
    _intro_layer.add_child(bg)

    var top_tex: Resource = load("res://assets/textures/title_top.png")
    var bot_tex: Resource = load("res://assets/textures/title_bottom.png")

    _intro_top = TextureRect.new()
    _intro_top.set_anchors_preset(Control.PRESET_FULL_RECT)
    _intro_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _intro_top.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    if top_tex is Texture2D:
        _intro_top.texture = top_tex
    _intro_top.modulate = Color(1, 1, 1, 0.0)
    _intro_layer.add_child(_intro_top)

    _intro_bot = TextureRect.new()
    _intro_bot.set_anchors_preset(Control.PRESET_FULL_RECT)
    _intro_bot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _intro_bot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    if bot_tex is Texture2D:
        _intro_bot.texture = bot_tex
    _intro_bot.modulate = Color(1, 1, 1, 0.0)
    _intro_layer.add_child(_intro_bot)

    _intro_layer.gui_input.connect(func(ev: InputEvent):
        if ev is InputEventScreenTouch and ev.pressed and _intro_time > 0.4:
            _intro_active = false
            _intro_layer.visible = false
    )

func _process(delta: float) -> void:
    if _bg_cam != null and _bg_cam.is_inside_tree():
        _bg_cam_time += delta
        _bg_cam.position = Vector3(-1.5 + sin(_bg_cam_time * 0.16) * 2.0, 2.3 + cos(_bg_cam_time * 0.12) * 0.16, 4.2 + cos(_bg_cam_time * 0.14) * 1.0)
        _bg_cam.look_at(Vector3(4.2, 1.85, -7.8), Vector3.UP)

    if _intro_active and _intro_layer != null:
        _intro_time += delta
        if _intro_time < 0.85:
            var a: float = clamp(_intro_time / 0.85, 0.0, 1.0)
            _intro_top.modulate.a = a
            _intro_bot.modulate.a = a
            _intro_top.position.x = -12.0
            _intro_bot.position.x = 12.0
        elif _intro_time < 1.65:
            if not _shear_played:
                _shear_played = true
                AudioDirector.play_sfx("res://assets/audio/sfx_title_shear.wav")
                GameState.trigger_haptic(35)
            var t: float = clamp((_intro_time - 0.85) / 0.80, 0.0, 1.0)
            var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
            var tremor: float = sin(t * 28.0) * (1.0 - t) * 3.0
            _intro_top.position.x = lerpf(-12.0, 0.0, ease_out) + tremor
            _intro_bot.position.x = lerpf(12.0, 0.0, ease_out) - tremor
            _intro_top.modulate.a = 1.0
            _intro_bot.modulate.a = 1.0
        elif _intro_time < 2.75:
            _intro_top.position.x = 0.0
            _intro_bot.position.x = 0.0
        elif _intro_time < 3.55:
            var fade: float = 1.0 - clamp((_intro_time - 2.75) / 0.80, 0.0, 1.0)
            _intro_layer.modulate.a = fade
        else:
            _intro_active = false
            _intro_layer.visible = false

func _make_modal_panel() -> PanelContainer:
    var p: PanelContainer = PanelContainer.new()
    p.visible = false
    p.anchor_left = 0.14
    p.anchor_right = 0.86
    p.anchor_top = 0.12
    p.anchor_bottom = 0.88
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.05, 0.07, 0.09, 0.98)
    sb.border_color = Color(0.76, 0.74, 0.70, 0.65)
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(6)
    sb.set_content_margin_all(26)
    p.add_theme_stylebox_override("panel", sb)
    add_child(p)
    return p

func _close_all_modals() -> void:
    _modal_backdrop.visible = false
    _journal_panel.visible = false
    _settings_panel.visible = false
    _credits_panel.visible = false

func _build_modals() -> void:
    _modal_backdrop = ColorRect.new()
    _modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _modal_backdrop.color = Color(0.02, 0.03, 0.04, 0.84)
    _modal_backdrop.visible = false
    add_child(_modal_backdrop)

    _journal_panel = _make_modal_panel()
    var j_box: VBoxContainer = VBoxContainer.new()
    j_box.add_theme_constant_override("separation", 14)
    _journal_panel.add_child(j_box)

    var j_title: Label = Label.new()
    j_title.text = "FIELD JOURNAL — DR. ARIA SEN"
    j_title.add_theme_font_size_override("font_size", 24)
    j_title.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    j_box.add_child(j_title)

    var scroll: ScrollContainer = ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    j_box.add_child(scroll)

    _journal_list = VBoxContainer.new()
    _journal_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _journal_list.add_theme_constant_override("separation", 14)
    scroll.add_child(_journal_list)

    var j_close: Button = Button.new()
    j_close.text = "CLOSE JOURNAL"
    j_close.custom_minimum_size = Vector2(0, 56)
    j_close.add_theme_font_size_override("font_size", 19)
    j_close.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    j_close.pressed.connect(_close_all_modals)
    j_box.add_child(j_close)

    _settings_panel = _make_modal_panel()
    var s_box: VBoxContainer = VBoxContainer.new()
    s_box.add_theme_constant_override("separation", 16)
    _settings_panel.add_child(s_box)

    var s_title: Label = Label.new()
    s_title.text = "SETTINGS — GRAPHICS, TOUCH & AUDIO"
    s_title.add_theme_font_size_override("font_size", 24)
    s_title.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    s_box.add_child(s_title)

    _quality_btn = Button.new()
    _quality_btn.custom_minimum_size = Vector2(0, 58)
    _quality_btn.add_theme_font_size_override("font_size", 19)
    _quality_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    _quality_btn.pressed.connect(func():
        var order: Array = ["Low", "Medium", "High", "Ultra"]
        var idx: int = (order.find(GameState.graphics_preset) + 1) % order.size()
        GameState.apply_graphics_preset(str(order[idx]))
        _refresh_settings_labels()
    )
    s_box.add_child(_quality_btn)

    _onehand_btn = Button.new()
    _onehand_btn.custom_minimum_size = Vector2(0, 58)
    _onehand_btn.add_theme_font_size_override("font_size", 19)
    _onehand_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    _onehand_btn.pressed.connect(func():
        GameState.one_handed_mode = not GameState.one_handed_mode
        _refresh_settings_labels()
    )
    s_box.add_child(_onehand_btn)

    _haptics_btn = Button.new()
    _haptics_btn.custom_minimum_size = Vector2(0, 58)
    _haptics_btn.add_theme_font_size_override("font_size", 19)
    _haptics_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    _haptics_btn.pressed.connect(func():
        GameState.haptics_enabled = not GameState.haptics_enabled
        _refresh_settings_labels()
    )
    s_box.add_child(_haptics_btn)

    var vol_lbl: Label = Label.new()
    vol_lbl.text = "Master Volume"
    vol_lbl.add_theme_font_size_override("font_size", 18)
    s_box.add_child(vol_lbl)

    _volume_slider = HSlider.new()
    _volume_slider.min_value = 0.0
    _volume_slider.max_value = 1.0
    _volume_slider.step = 0.05
    _volume_slider.value = AudioDirector.master_volume
    _volume_slider.value_changed.connect(func(v: float):
        AudioDirector.master_volume = v
    )
    s_box.add_child(_volume_slider)

    var s_close: Button = Button.new()
    s_close.text = "CLOSE & SAVE"
    s_close.custom_minimum_size = Vector2(0, 56)
    s_close.add_theme_font_size_override("font_size", 19)
    s_close.add_theme_stylebox_override("normal", _make_editorial_btn_style(true))
    s_close.add_theme_color_override("font_color", Color(0.06, 0.08, 0.10))
    s_close.pressed.connect(func():
        SaveVault.save_progress()
        _close_all_modals()
    )
    s_box.add_child(s_close)

    _credits_panel = _make_modal_panel()
    var c_box: VBoxContainer = VBoxContainer.new()
    c_box.add_theme_constant_override("separation", 16)
    _credits_panel.add_child(c_box)

    var c_title: Label = Label.new()
    c_title.text = "CREDITS & OFFLINE PRIVACY"
    c_title.add_theme_font_size_override("font_size", 24)
    c_title.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    c_box.add_child(c_title)

    var info: Label = Label.new()
    info.text = "ECHOES OF EARTH v0.6.0
A SuPra Studio Original

Creator & Director: Suman Debnath
Studio: SuPra Studio
Engine: Godot 4.3 (Vulkan Mobile PBR)

Privacy & Security Guarantee:
• 100% Offline-First, Zero Login, Zero Ads, Zero Tracking.
• Zero Internet, Camera, Mic, or Location permissions.
• Local atomic save storage with SHA-256 integrity recovery."
    info.autowrap_mode = TextServer.AUTOWRAP_WORD
    info.add_theme_font_size_override("font_size", 19)
    c_box.add_child(info)

    var c_close: Button = Button.new()
    c_close.text = "CLOSE"
    c_close.custom_minimum_size = Vector2(0, 56)
    c_close.add_theme_font_size_override("font_size", 19)
    c_close.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    c_close.pressed.connect(_close_all_modals)
    c_box.add_child(c_close)

func _refresh_settings_labels() -> void:
    _quality_btn.text = "Graphics Quality: " + GameState.graphics_preset
    _onehand_btn.text = "One-Handed Mode: " + ("ON" if GameState.one_handed_mode else "OFF")
    _haptics_btn.text = "Vibration Feedback: " + ("ON" if GameState.haptics_enabled else "OFF")

func _open_journal() -> void:
    for child in _journal_list.get_children():
        child.queue_free()
    if GameState.journal_entries.is_empty():
        var empty_lbl: Label = Label.new()
        empty_lbl.text = "No entries recorded yet. Enter Outpost Zero or Pine Ridge Ravine to uncover scientific notes and Piezolite anomalies."
        empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
        empty_lbl.add_theme_font_size_override("font_size", 18)
        _journal_list.add_child(empty_lbl)
    else:
        for key in GameState.journal_entries.keys():
            var entry: Dictionary = GameState.journal_entries[key]
            var is_sci: bool = bool(entry.get("is_science", false))
            var tag: String = "[VERIFIED SCIENCE] " if is_sci else "[ANOMALY NOTE] "
            var lbl: Label = Label.new()
            lbl.text = tag + str(entry.get("title", "")) + "
" + str(entry.get("body", ""))
            lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
            lbl.add_theme_font_size_override("font_size", 18)
            lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.72) if is_sci else Color(0.95, 0.72, 0.48))
            _journal_list.add_child(lbl)
    _modal_backdrop.visible = true
    _journal_panel.visible = true

func _open_settings() -> void:
    _refresh_settings_labels()
    _modal_backdrop.visible = true
    _settings_panel.visible = true

func _open_credits() -> void:
    _modal_backdrop.visible = true
    _credits_panel.visible = true

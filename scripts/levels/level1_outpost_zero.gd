extends Node3D

const CircularJoystickScript: GDScript = preload("res://scripts/ui/circular_joystick.gd")
const SeismicRadarScript: GDScript = preload("res://scripts/ui/seismic_radar.gd")

var _player: CharacterBody3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = -4.0

var _move_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_vec: Vector2 = Vector2.ZERO

var _look_touch_id: int = -1
var _look_start_pos: Vector2 = Vector2.ZERO
var _look_start_time: float = 0.0

var _active_touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0

var _walk_bob_time: float = 0.0
var _step_accum: float = 0.0

var _interactables: Array = []
var _focused_item: Dictionary = {}

# World climax & dynamic elements
var _cabin_lamp: OmniLight3D
var _console_led_mat: StandardMaterial3D
var _perimeter_led_mat: StandardMaterial3D
var _ravine_flare_root: Node3D
var _ravine_flare_light: OmniLight3D
var _ravine_flare_active: bool = false
var _climax_timer: float = 0.0
var _beacon_pulse_time: float = 0.0
var _flashlight: SpotLight3D
var _flashlight_on: bool = false
var _flashlight_btn: Button
var _wind_player: AudioStreamPlayer

# HUD & Modals
var _objective_lbl: Label
var _fps_lbl: Label
var _dialog_panel: PanelContainer
var _dialog_lbl: Label
var _dialog_timer: float = 0.0
var _interact_btn: Button
var _joystick: Control

var _puzzle_backdrop: ColorRect
var _puzzle_panel: PanelContainer
var _puzzle_status_lbl: Label
var _radar_view: Control
var _station_sliders: Array = []
var _station_value_labels: Array = []
var _puzzle_solved: bool = false

var _finale_backdrop: ColorRect
var _finale_panel: PanelContainer

const STATION_DATA: Array = [
    {"name": "Station Alpha (North Ridge)", "dt": 2.5, "true_km": 21.0},
    {"name": "Station Beta (East Gorge)", "dt": 3.5, "true_km": 29.4},
    {"name": "Station Gamma (South Basin)", "dt": 2.0, "true_km": 16.8}
]

func _ready() -> void:
    _build_environment()
    _build_sculpted_ridge_terrain()
    _build_himalayan_peaks_ring()
    _build_outpost_zero_world()
    _start_himalayan_wind()
    _build_player()
    _build_touch_hud()
    _build_seismic_puzzle_ui()
    _build_finale_modal()

    AudioDirector.set_mood("Calm")
    GameState.set_curiosity_phase("Arrive")
    _show_narrative("06:14 AM — OUTPOST ZERO. Drag LEFT to walk, RIGHT to look. Walk inside and TAP any object directly to investigate.", 8.5)

func _build_environment() -> void:
    var world_env: WorldEnvironment = WorldEnvironment.new()
    var env: Environment = Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky: Sky = Sky.new()
    var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.11, 0.20, 0.34)
    sky_mat.sky_horizon_color = Color(0.56, 0.65, 0.72)
    sky_mat.ground_bottom_color = Color(0.09, 0.12, 0.14)
    sky_mat.ground_horizon_color = Color(0.32, 0.38, 0.42)
    sky_mat.sun_angle_max = 26.0
    sky.sky_material = sky_mat
    env.sky = sky

    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.72
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.fog_enabled = true
    env.fog_light_color = Color(0.54, 0.64, 0.70)
    env.fog_density = 0.0095

    if GameState.graphics_preset in ["High", "Ultra"]:
        env.glow_enabled = true
        env.glow_intensity = 0.50
        env.glow_bloom = 0.20

    world_env.environment = env
    add_child(world_env)

    var sun: DirectionalLight3D = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-24.0, 42.0, 0.0)
    sun.light_color = Color(1.0, 0.89, 0.74)
    sun.light_energy = 2.05
    sun.shadow_enabled = (GameState.graphics_preset != "Low")
    sun.shadow_bias = 0.03
    add_child(sun)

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

func _terrain_height(x: float, z: float) -> float:
    var dx: float = x
    var dz: float = z + 3.5
    var dist: float = sqrt(dx * dx + dz * dz)
    var flat_blend: float = clamp((dist - 9.5) / 10.0, 0.0, 1.0)
    flat_blend = flat_blend * flat_blend * (3.0 - 2.0 * flat_blend)
    var undulation: float = sin(x * 0.14) * cos(z * 0.12) * 2.2 + sin(x * 0.31 + z * 0.27) * 0.85
    var rim_rise: float = max(0.0, (dist - 16.0) * 0.42)
    return (undulation + rim_rise) * flat_blend

func _build_sculpted_ridge_terrain() -> void:
    # UPGRADE 5: Triplanar PBR mapping for crisp, non-stretched alpine rock & slate detail
    var mat_ground: StandardMaterial3D = _make_pbr_mat(
        "res://assets/textures/ground_slate_albedo.png",
        "res://assets/textures/ground_slate_normal.png",
        Color(0.24, 0.27, 0.25), 0.92, 0.03, Vector3(0.42, 0.42, 0.42)
    )
    mat_ground.uv1_triplanar = true
    mat_ground.uv1_world_triplanar = true
    mat_ground.normal_scale = 1.35

    var st: SurfaceTool = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var grid_n: int = 40
    var half_span: float = 38.0
    var step: float = (half_span * 2.0) / float(grid_n)

    for gz in range(grid_n):
        for gx in range(grid_n):
            var x0: float = -half_span + float(gx) * step
            var z0: float = -half_span + float(gz) * step
            var x1: float = x0 + step
            var z1: float = z0 + step

            var p00: Vector3 = Vector3(x0, _terrain_height(x0, z0), z0)
            var p10: Vector3 = Vector3(x1, _terrain_height(x1, z0), z0)
            var p01: Vector3 = Vector3(x0, _terrain_height(x0, z1), z1)
            var p11: Vector3 = Vector3(x1, _terrain_height(x1, z1), z1)

            var uv_scale: float = 0.25
            st.set_uv(Vector2(x0, z0) * uv_scale); st.add_vertex(p00)
            st.set_uv(Vector2(x1, z0) * uv_scale); st.add_vertex(p10)
            st.set_uv(Vector2(x1, z1) * uv_scale); st.add_vertex(p11)

            st.set_uv(Vector2(x0, z0) * uv_scale); st.add_vertex(p00)
            st.set_uv(Vector2(x1, z1) * uv_scale); st.add_vertex(p11)
            st.set_uv(Vector2(x0, z1) * uv_scale); st.add_vertex(p01)

    st.generate_normals()
    var mesh: ArrayMesh = st.commit()

    var mi: MeshInstance3D = MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat_ground
    add_child(mi)

    var sb: StaticBody3D = StaticBody3D.new()
    var cs: CollisionShape3D = CollisionShape3D.new()
    cs.shape = mesh.create_trimesh_shape()
    sb.add_child(cs)
    mi.add_child(sb)

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, with_collision: bool = true, interact_id: String = "") -> MeshInstance3D:
    var mi: MeshInstance3D = MeshInstance3D.new()
    var box: BoxMesh = BoxMesh.new()
    box.size = size
    mi.mesh = box
    mi.material_override = mat
    mi.position = pos
    parent.add_child(mi)
    if with_collision:
        var sb: StaticBody3D = StaticBody3D.new()
        if interact_id != "":
            sb.set_meta("eoe_interact_id", interact_id)
        var cs: CollisionShape3D = CollisionShape3D.new()
        var shape: BoxShape3D = BoxShape3D.new()
        shape.size = size
        cs.shape = shape
        sb.add_child(cs)
        mi.add_child(sb)
    return mi

func _add_layered_pine(pos: Vector3, scale_mul: float, bark_mat: Material, foliage_mats: Array) -> void:
    # UPGRADE 5: 5-tier jagged organic alpine pine with textured needle boughs
    var root: Node3D = Node3D.new()
    root.position = pos
    add_child(root)

    var trunk_mi: MeshInstance3D = MeshInstance3D.new()
    var trunk_mesh: CylinderMesh = CylinderMesh.new()
    trunk_mesh.top_radius = 0.13 * scale_mul
    trunk_mesh.bottom_radius = 0.30 * scale_mul
    trunk_mesh.height = 4.6 * scale_mul
    trunk_mi.mesh = trunk_mesh
    trunk_mi.material_override = bark_mat
    trunk_mi.position = Vector3(0, 2.3 * scale_mul, 0)
    root.add_child(trunk_mi)
    var t_sb: StaticBody3D = StaticBody3D.new()
    var t_cs: CollisionShape3D = CollisionShape3D.new()
    var t_sh: CylinderShape3D = CylinderShape3D.new()
    t_sh.radius = 0.42 * scale_mul
    t_sh.height = 4.6 * scale_mul
    t_cs.shape = t_sh
    t_cs.position = Vector3(0, 2.3 * scale_mul, 0)
    t_sb.add_child(t_cs)
    root.add_child(t_sb)

    var tiers: Array = [
        {"y": 2.4, "r": 2.45, "h": 2.1, "seg": 7, "tilt": 3.0},
        {"y": 3.5, "r": 2.05, "h": 2.0, "seg": 7, "tilt": -2.5},
        {"y": 4.6, "r": 1.62, "h": 1.9, "seg": 7, "tilt": 2.0},
        {"y": 5.6, "r": 1.18, "h": 1.7, "seg": 6, "tilt": -2.0},
        {"y": 6.5, "r": 0.68, "h": 1.45, "seg": 6, "tilt": 1.5}
    ]
    for i in range(tiers.size()):
        var td: Dictionary = tiers[i]
        var tier_mi: MeshInstance3D = MeshInstance3D.new()
        var cone: CylinderMesh = CylinderMesh.new()
        cone.top_radius = 0.05 * scale_mul
        cone.bottom_radius = float(td["r"]) * scale_mul
        cone.height = float(td["h"]) * scale_mul
        cone.radial_segments = int(td["seg"])
        tier_mi.mesh = cone
        tier_mi.material_override = foliage_mats[i % foliage_mats.size()]
        tier_mi.position = Vector3(0, float(td["y"]) * scale_mul, 0)
        tier_mi.rotation_degrees = Vector3(float(td["tilt"]), float(i) * 39.0, -float(td["tilt"]) * 0.7)
        root.add_child(tier_mi)

func _add_boulder(pos: Vector3, scale_vec: Vector3, rot_y: float, mat: Material) -> void:
    var mi: MeshInstance3D = MeshInstance3D.new()
    var sm: SphereMesh = SphereMesh.new()
    sm.radial_segments = 7
    sm.rings = 4
    sm.radius = 0.85
    sm.height = 1.35
    mi.mesh = sm
    mi.material_override = mat
    mi.position = pos
    mi.scale = scale_vec
    mi.rotation_degrees = Vector3(12.0, rot_y, -8.0)
    add_child(mi)


func _start_himalayan_wind() -> void:
    var wres: Resource = load("res://assets/audio/amb_himalayan_wind.wav")
    if wres is AudioStreamWAV:
        var wav: AudioStreamWAV = wres
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.get_length() * wav.mix_rate)
        _wind_player = AudioStreamPlayer.new()
        _wind_player.stream = wav
        _wind_player.volume_db = -10.0
        add_child(_wind_player)
        _wind_player.play()

func _build_himalayan_peaks_ring() -> void:
    # Majestic distant snow-capped Himalayan mountain range ringing the horizon
    var st: SurfaceTool = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var segs: int = 72
    var r_inner: float = 42.0
    var r_peak: float = 78.0
    var r_outer: float = 112.0
    var col_base: Color = Color(0.16, 0.20, 0.24)
    var col_snow: Color = Color(0.84, 0.88, 0.92)

    for i in range(segs):
        var a0: float = (float(i) / float(segs)) * TAU
        var a1: float = (float(i + 1) / float(segs)) * TAU
        var h0: float = 16.0 + sin(a0 * 4.0 + 0.3) * 7.5 + cos(a0 * 7.0) * 4.5 + 8.0
        var h1: float = 16.0 + sin(a1 * 4.0 + 0.3) * 7.5 + cos(a1 * 7.0) * 4.5 + 8.0
        var p_in0: Vector3 = Vector3(cos(a0) * r_inner, -4.0, sin(a0) * r_inner)
        var p_in1: Vector3 = Vector3(cos(a1) * r_inner, -4.0, sin(a1) * r_inner)
        var p_pk0: Vector3 = Vector3(cos(a0) * r_peak, h0, sin(a0) * r_peak)
        var p_pk1: Vector3 = Vector3(cos(a1) * r_peak, h1, sin(a1) * r_peak)
        var p_out0: Vector3 = Vector3(cos(a0) * r_outer, -6.0, sin(a0) * r_outer)
        var p_out1: Vector3 = Vector3(cos(a1) * r_outer, -6.0, sin(a1) * r_outer)

        # Front slope facing valley
        st.set_color(col_base); st.add_vertex(p_in0)
        st.set_color(col_base); st.add_vertex(p_in1)
        st.set_color(col_snow); st.add_vertex(p_pk1)
        st.set_color(col_base); st.add_vertex(p_in0)
        st.set_color(col_snow); st.add_vertex(p_pk1)
        st.set_color(col_snow); st.add_vertex(p_pk0)
        # Back slope closing the ridge cleanly
        st.set_color(col_snow); st.add_vertex(p_pk0)
        st.set_color(col_snow); st.add_vertex(p_pk1)
        st.set_color(col_base); st.add_vertex(p_out1)
        st.set_color(col_snow); st.add_vertex(p_pk0)
        st.set_color(col_base); st.add_vertex(p_out1)
        st.set_color(col_base); st.add_vertex(p_out0)

    st.generate_normals()
    var mi: MeshInstance3D = MeshInstance3D.new()
    mi.mesh = st.commit()
    var m: StandardMaterial3D = StandardMaterial3D.new()
    m.vertex_color_use_as_albedo = true
    m.roughness = 0.94
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = m
    add_child(mi)

func _build_outpost_zero_world() -> void:
    var mat_wood: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_cabin_albedo.png", "res://assets/textures/wood_cabin_normal.png", Color(0.38, 0.28, 0.20), 0.78, 0.04, Vector3(2, 1.5, 1))
    var mat_steel: StandardMaterial3D = _make_pbr_mat("res://assets/textures/steel_panel_albedo.png", "res://assets/textures/steel_panel_normal.png", Color(0.42, 0.46, 0.50), 0.36, 0.74, Vector3(2, 2, 1))
    var mat_bark: StandardMaterial3D = _make_pbr_mat("res://assets/textures/bark_pine_albedo.png", "res://assets/textures/bark_pine_normal.png", Color(0.28, 0.20, 0.14), 0.92, 0.02, Vector3(1, 2, 1))
    var mat_concrete: StandardMaterial3D = _make_pbr_mat("res://assets/textures/concrete_foundation_albedo.png", "res://assets/textures/concrete_foundation_normal.png", Color(0.34, 0.35, 0.36), 0.92, 0.04, Vector3(2, 1, 2))
    var mat_boulder: StandardMaterial3D = _make_pbr_mat("res://assets/textures/ground_slate_albedo.png", "res://assets/textures/ground_slate_normal.png", Color(0.28, 0.30, 0.32), 0.94, 0.04, Vector3(1.5, 1.5, 1.5))
    mat_boulder.albedo_color = Color(0.76, 0.78, 0.80)

    var mat_dark_timber: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_cabin_albedo.png", "res://assets/textures/wood_cabin_normal.png", Color(0.20, 0.15, 0.11), 0.85, 0.05, Vector3(1, 3, 1))
    mat_dark_timber.albedo_color = Color(0.48, 0.42, 0.38)

    var mat_roof_dark: StandardMaterial3D = StandardMaterial3D.new()
    mat_roof_dark.albedo_color = Color(0.14, 0.16, 0.18)
    mat_roof_dark.roughness = 0.72
    mat_roof_dark.metallic = 0.45

    # UPGRADE 4: Deep Stone/Concrete Foundation Plinth (anchors cabin solidly into ridge from all 360 deg!)
    _add_box(self, Vector3(0, -0.88, -6.5), Vector3(9.35, 1.60, 7.35), mat_concrete, true)

    # FLUSH Walkable Steel Cabin Floor (top at y = 0.02 — ZERO blocking lip!)
    _add_box(self, Vector3(0, -0.08, -6.5), Vector3(9.0, 0.20, 7.0), mat_steel)

    # Framed Outpost Zero Research Cabin (walls sealed tightly to roof at y = 4.24 — ZERO light leaks!)
    _add_box(self, Vector3(0, 2.14, -9.9), Vector3(9.0, 4.28, 0.32), mat_wood)
    _add_box(self, Vector3(-4.35, 2.14, -6.5), Vector3(0.32, 4.28, 7.0), mat_wood)
    # Right wall with panoramic window framing
    _add_box(self, Vector3(4.35, 0.75, -6.5), Vector3(0.32, 1.5, 7.0), mat_wood)
    _add_box(self, Vector3(4.35, 3.70, -6.5), Vector3(0.32, 1.18, 7.0), mat_wood)
    _add_box(self, Vector3(4.35, 2.14, -9.2), Vector3(0.32, 4.28, 1.6), mat_wood)
    _add_box(self, Vector3(4.35, 2.14, -3.8), Vector3(0.32, 4.28, 1.6), mat_wood)
    # Window sill, top trim, timber mullions & translucent tinted glass pane
    _add_box(self, Vector3(4.35, 1.52, -6.5), Vector3(0.42, 0.10, 4.0), mat_dark_timber, false)
    _add_box(self, Vector3(4.35, 3.12, -6.5), Vector3(0.42, 0.10, 4.0), mat_dark_timber, false)
    _add_box(self, Vector3(4.35, 2.32, -6.5), Vector3(0.10, 1.60, 0.08), mat_dark_timber, false)
    _add_box(self, Vector3(4.35, 2.32, -7.8), Vector3(0.10, 1.60, 0.08), mat_dark_timber, false)
    _add_box(self, Vector3(4.35, 2.32, -5.2), Vector3(0.10, 1.60, 0.08), mat_dark_timber, false)
    var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
    glass_mat.albedo_color = Color(0.62, 0.78, 0.86, 0.14)
    glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass_mat.roughness = 0.08
    glass_mat.metallic = 0.15
    _add_box(self, Vector3(4.35, 2.32, -6.5), Vector3(0.03, 1.55, 3.85), glass_mat, false)

    # LIVED-IN CABIN: Inspectable Corkboard Mystery Wall on West Wall (tappable clue!)
    var cork_mat: StandardMaterial3D = StandardMaterial3D.new()
    var cork_tex: Resource = load("res://assets/textures/corkboard_mystery.png")
    if cork_tex is Texture2D:
        cork_mat.albedo_texture = cork_tex
    else:
        cork_mat.albedo_color = Color(0.48, 0.35, 0.24)
    cork_mat.roughness = 0.86
    var corkboard: MeshInstance3D = _add_box(self, Vector3(-4.15, 2.05, -6.6), Vector3(0.08, 1.35, 2.15), cork_mat, true, "mystery_corkboard")
    _interactables.append({"node": corkboard, "id": "mystery_corkboard", "label": "INSPECT MYSTERY CORKBOARD"})

    # LIVED-IN CABIN: Steel Equipment Shelving Rack + Sample Canisters (Back-Left Corner)
    for sy in [0.45, 1.15, 1.85]:
        _add_box(self, Vector3(-3.65, sy, -9.15), Vector3(1.10, 0.06, 0.55), mat_steel, false)
    for sx in [-4.15, -3.15]:
        _add_box(self, Vector3(sx, 1.15, -9.15), Vector3(0.06, 2.25, 0.50), mat_steel, true)
    _add_box(self, Vector3(-3.80, 1.36, -9.15), Vector3(0.28, 0.36, 0.28), mat_dark_timber, false)
    _add_box(self, Vector3(-3.42, 1.32, -9.12), Vector3(0.22, 0.28, 0.22), mat_concrete, false)

    # LIVED-IN CABIN: Angled Field Swivel Chair & Industrial Floor Mat under Desk
    var mat_rubber: StandardMaterial3D = StandardMaterial3D.new()
    mat_rubber.albedo_color = Color(0.11, 0.13, 0.15)
    mat_rubber.roughness = 0.92
    _add_box(self, Vector3(0.0, 0.03, -7.2), Vector3(3.4, 0.02, 2.2), mat_rubber, false)
    var chair_root: Node3D = Node3D.new()
    chair_root.position = Vector3(-0.75, 0.02, -7.15)
    chair_root.rotation_degrees.y = 28.0
    add_child(chair_root)
    _add_box(chair_root, Vector3(0, 0.46, 0), Vector3(0.56, 0.08, 0.54), mat_rubber, true)
    _add_box(chair_root, Vector3(0, 0.78, 0.24), Vector3(0.54, 0.58, 0.08), mat_rubber, false)
    _add_box(chair_root, Vector3(0, 0.23, 0), Vector3(0.08, 0.44, 0.08), mat_steel, false)
    _add_box(chair_root, Vector3(0, 0.04, 0), Vector3(0.58, 0.06, 0.08), mat_steel, false)
    _add_box(chair_root, Vector3(0, 0.04, 0), Vector3(0.08, 0.06, 0.58), mat_steel, false)

    # Heavy structural corner posts
    for bx in [-4.28, 4.28]:
        for bz in [-9.84, -3.14]:
            _add_box(self, Vector3(bx, 2.16, bz), Vector3(0.36, 4.36, 0.36), mat_dark_timber)

    # Sealed Matte-Underside Roof + Perimeter Eaves Fascia (eliminates roof light leak!)
    _add_box(self, Vector3(0, 4.28, -6.5), Vector3(9.9, 0.28, 7.9), mat_roof_dark)
    _add_box(self, Vector3(0, 4.18, -10.25), Vector3(9.9, 0.34, 0.28), mat_roof_dark, false)
    _add_box(self, Vector3(0, 4.18, -2.75), Vector3(9.9, 0.34, 0.28), mat_roof_dark, false)
    _add_box(self, Vector3(-4.82, 4.18, -6.5), Vector3(0.28, 0.34, 7.9), mat_roof_dark, false)
    _add_box(self, Vector3(4.82, 4.18, -6.5), Vector3(0.28, 0.34, 7.9), mat_roof_dark, false)
    for rx in [-3.6, -1.8, 0.0, 1.8, 3.6]:
        _add_box(self, Vector3(rx, 4.46, -6.5), Vector3(0.18, 0.14, 7.9), mat_steel, false)

    # Exterior Seismic Antenna Mast + Blinking Red Beacon
    _add_box(self, Vector3(-5.8, 4.6, -8.8), Vector3(0.24, 9.2, 0.24), mat_steel)
    _add_box(self, Vector3(-5.8, 7.8, -8.8), Vector3(1.8, 0.10, 0.10), mat_steel, false)
    var beacon_mat: StandardMaterial3D = StandardMaterial3D.new()
    beacon_mat.albedo_color = Color(1.0, 0.22, 0.15)
    beacon_mat.emission_enabled = true
    beacon_mat.emission = Color(1.0, 0.22, 0.15)
    beacon_mat.emission_energy_multiplier = 3.2
    _add_box(self, Vector3(-5.8, 9.35, -8.8), Vector3(0.32, 0.32, 0.32), beacon_mat, false)

    # Hanging Warm Tungsten Cabin Lamp (flickers during Level 1 climax!)
    _add_box(self, Vector3(0, 3.85, -7.2), Vector3(0.06, 0.7, 0.06), mat_steel, false)
    var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
    bulb_mat.albedo_color = Color(1.0, 0.92, 0.75)
    bulb_mat.emission_enabled = true
    bulb_mat.emission = Color(1.0, 0.85, 0.58)
    bulb_mat.emission_energy_multiplier = 3.5
    _add_box(self, Vector3(0, 3.45, -7.2), Vector3(0.34, 0.18, 0.34), bulb_mat, false)

    _cabin_lamp = OmniLight3D.new()
    _cabin_lamp.position = Vector3(0.0, 3.25, -7.2)
    _cabin_lamp.light_color = Color(1.0, 0.83, 0.58)
    _cabin_lamp.light_energy = 2.8
    _cabin_lamp.omni_range = 12.5
    add_child(_cabin_lamp)

    # Detailed Scientific Field Desk (tabletop + 4 steel legs)
    _add_box(self, Vector3(0, 0.92, -8.3), Vector3(4.8, 0.12, 1.45), mat_wood)
    for lx in [-2.2, 2.2]:
        for lz in [-8.9, -7.7]:
            _add_box(self, Vector3(lx, 0.45, lz), Vector3(0.10, 0.90, 0.10), mat_steel)

    # UPGRADE 2: Emissive Seismograph Console Screen + Slanted Keyboard Deck + Status LEDs
    var console: MeshInstance3D = _add_box(self, Vector3(0, 1.32, -8.38), Vector3(1.56, 0.70, 0.64), mat_steel, true, "seismic_console")
    var screen_mat: StandardMaterial3D = StandardMaterial3D.new()
    var scr_tex: Resource = load("res://assets/textures/console_seismograph.png")
    if scr_tex is Texture2D:
        screen_mat.albedo_texture = scr_tex
        screen_mat.emission_enabled = true
        screen_mat.emission_texture = scr_tex
        screen_mat.emission_energy_multiplier = 1.35
    else:
        screen_mat.albedo_color = Color(0.05, 0.24, 0.30)
        screen_mat.emission_enabled = true
        screen_mat.emission = Color(0.14, 0.88, 0.96)
    screen_mat.roughness = 0.18
    _add_box(console, Vector3(0, 0.05, 0.33), Vector3(1.36, 0.54, 0.03), screen_mat, false)

    # Slanted dark-steel keyboard deck + 3 indicator LEDs
    var kb_mat: StandardMaterial3D = StandardMaterial3D.new()
    kb_mat.albedo_color = Color(0.14, 0.16, 0.18)
    kb_mat.roughness = 0.55
    var kb_deck: MeshInstance3D = _add_box(console, Vector3(0, -0.30, 0.46), Vector3(1.32, 0.06, 0.32), kb_mat, false)
    kb_deck.rotation_degrees.x = 12.0
    var keys_mat: StandardMaterial3D = StandardMaterial3D.new()
    keys_mat.albedo_color = Color(0.08, 0.09, 0.10)
    _add_box(kb_deck, Vector3(-0.10, 0.04, 0.0), Vector3(0.92, 0.02, 0.22), keys_mat, false)

    _console_led_mat = StandardMaterial3D.new()
    _console_led_mat.albedo_color = Color(1.0, 0.32, 0.22)
    _console_led_mat.emission_enabled = true
    _console_led_mat.emission = Color(1.0, 0.30, 0.20)
    _console_led_mat.emission_energy_multiplier = 3.0
    _add_box(kb_deck, Vector3(0.52, 0.04, -0.06), Vector3(0.06, 0.03, 0.04), _console_led_mat, false)
    _interactables.append({"node": console, "id": "seismic_console", "label": "USE SEISMIC CONSOLE"})

    # 2. INTERACTABLE: Vintage Reel-to-Reel Field Recorder (Left Desk)
    var recorder: MeshInstance3D = _add_box(self, Vector3(-1.6, 1.09, -8.1), Vector3(0.56, 0.22, 0.36), mat_steel, true, "field_recorder")
    var led_mat: StandardMaterial3D = StandardMaterial3D.new()
    led_mat.albedo_color = Color(0.95, 0.22, 0.15)
    led_mat.emission_enabled = true
    led_mat.emission = Color(1.0, 0.25, 0.15)
    led_mat.emission_energy_multiplier = 2.8
    _add_box(recorder, Vector3(0.18, 0.12, 0.10), Vector3(0.06, 0.04, 0.06), led_mat, false)
    for rx in [-0.12, 0.08]:
        var reel: MeshInstance3D = MeshInstance3D.new()
        var cyl: CylinderMesh = CylinderMesh.new()
        cyl.top_radius = 0.08; cyl.bottom_radius = 0.08; cyl.height = 0.04
        reel.mesh = cyl; reel.material_override = mat_dark_timber
        reel.position = Vector3(rx, 0.13, -0.02)
        recorder.add_child(reel)
    _interactables.append({"node": recorder, "id": "field_recorder", "label": "PLAY FIELD RECORDER"})

    # UPGRADE 1: Realistic Cylindrical Ceramic Coffee Mug + Curved Handle + Soft Billboard Steam Wisps
    var mug_root: Node3D = Node3D.new()
    mug_root.position = Vector3(1.45, 0.98, -8.0)
    add_child(mug_root)

    var mug_mat: StandardMaterial3D = StandardMaterial3D.new()
    mug_mat.albedo_color = Color(0.86, 0.84, 0.80)
    mug_mat.roughness = 0.30

    var mug_body: MeshInstance3D = MeshInstance3D.new()
    var mug_cyl: CylinderMesh = CylinderMesh.new()
    mug_cyl.top_radius = 0.052
    mug_cyl.bottom_radius = 0.045
    mug_cyl.height = 0.125
    mug_cyl.radial_segments = 24
    mug_body.mesh = mug_cyl
    mug_body.material_override = mug_mat
    mug_body.position = Vector3(0, 0.062, 0)
    mug_root.add_child(mug_body)

    # Dark coffee liquid surface inside the rim
    var coffee_mat: StandardMaterial3D = StandardMaterial3D.new()
    coffee_mat.albedo_color = Color(0.10, 0.05, 0.02)
    coffee_mat.roughness = 0.14
    var coffee_disc: MeshInstance3D = MeshInstance3D.new()
    var c_cyl: CylinderMesh = CylinderMesh.new()
    c_cyl.top_radius = 0.046; c_cyl.bottom_radius = 0.046; c_cyl.height = 0.006
    coffee_disc.mesh = c_cyl
    coffee_disc.material_override = coffee_mat
    coffee_disc.position = Vector3(0, 0.118, 0)
    mug_root.add_child(coffee_disc)

    # Curved handle (TorusMesh)
    var handle_mi: MeshInstance3D = MeshInstance3D.new()
    var torus: TorusMesh = TorusMesh.new()
    torus.inner_radius = 0.022
    torus.outer_radius = 0.036
    handle_mi.mesh = torus
    handle_mi.material_override = mug_mat
    handle_mi.position = Vector3(0.048, 0.065, 0)
    handle_mi.rotation_degrees = Vector3(90, 0, 0)
    mug_root.add_child(handle_mi)

    # Generous invisible tap collider for the coffee mug
    var mug_sb: StaticBody3D = StaticBody3D.new()
    mug_sb.set_meta("eoe_interact_id", "coffee_mug")
    var mug_cs: CollisionShape3D = CollisionShape3D.new()
    var mug_shape: BoxShape3D = BoxShape3D.new()
    mug_shape.size = Vector3(0.26, 0.24, 0.26)
    mug_cs.shape = mug_shape
    mug_cs.position = Vector3(0, 0.10, 0)
    mug_sb.add_child(mug_cs)
    mug_root.add_child(mug_sb)

    # Soft translucent billboard steam wisps (NO solid spheres!)
    var steam_tex: Resource = load("res://assets/textures/particle_steam.png")
    var steam: CPUParticles3D = CPUParticles3D.new()
    steam.position = Vector3(0, 0.13, 0)
    steam.amount = 14
    steam.lifetime = 2.2
    steam.direction = Vector3(0, 1, 0)
    steam.spread = 14.0
    steam.gravity = Vector3(0.02, 0.10, 0.01)
    steam.initial_velocity_min = 0.08
    steam.initial_velocity_max = 0.18
    steam.scale_amount_min = 0.65
    steam.scale_amount_max = 1.45

    var steam_grad: Gradient = Gradient.new()
    steam_grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
    steam_grad.colors = PackedColorArray([Color(0.95, 0.98, 1.0, 0.0), Color(0.95, 0.98, 1.0, 0.36), Color(0.95, 0.98, 1.0, 0.0)])
    steam.color_ramp = steam_grad

    var steam_quad: QuadMesh = QuadMesh.new()
    steam_quad.size = Vector2(0.14, 0.14)
    var steam_mat: StandardMaterial3D = StandardMaterial3D.new()
    steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    steam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    steam_mat.vertex_color_use_as_albedo = true
    steam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    if steam_tex is Texture2D:
        steam_mat.albedo_texture = steam_tex
    steam_quad.material = steam_mat
    steam.mesh = steam_quad
    mug_root.add_child(steam)
    _interactables.append({"node": mug_root, "id": "coffee_mug", "label": "INSPECT WARM COFFEE MUG"})

    # 4. INTERACTABLE: Multi-Crystal Piezolite Specimen Cluster (Right Pedestal)
    var pedestal: MeshInstance3D = _add_box(self, Vector3(2.85, 0.56, -6.1), Vector3(0.85, 1.12, 0.85), mat_steel, true, "piezolite_specimen")
    var piezo_shader: Resource = load("res://assets/shaders/piezolite_resonance.gdshader")
    var piezo_mat: Material = screen_mat
    if piezo_shader is Shader:
        var sm: ShaderMaterial = ShaderMaterial.new()
        sm.shader = piezo_shader
        sm.set_shader_parameter("albedo_tex", load("res://assets/textures/piezolite_albedo.png"))
        sm.set_shader_parameter("normal_tex", load("res://assets/textures/piezolite_normal.png"))
        piezo_mat = sm

    var shards: Array = [
        {"pos": Vector3(0.0, 0.92, 0.0), "size": Vector3(0.46, 0.88, 0.46), "rot": Vector3(4, 15, -3)},
        {"pos": Vector3(-0.22, 0.78, 0.14), "size": Vector3(0.28, 0.56, 0.28), "rot": Vector3(14, 48, 22)},
        {"pos": Vector3(0.24, 0.76, -0.10), "size": Vector3(0.26, 0.52, 0.26), "rot": Vector3(-16, -32, -18)},
        {"pos": Vector3(0.08, 0.72, 0.22), "size": Vector3(0.22, 0.42, 0.22), "rot": Vector3(22, 10, -8)}
    ]
    for sh in shards:
        var sh_dict: Dictionary = sh
        var pm: MeshInstance3D = MeshInstance3D.new()
        var prism: PrismMesh = PrismMesh.new()
        prism.size = sh_dict["size"]
        pm.mesh = prism
        pm.position = sh_dict["pos"]
        pm.rotation_degrees = sh_dict["rot"]
        pm.material_override = piezo_mat
        pedestal.add_child(pm)

    var piezo_light: OmniLight3D = OmniLight3D.new()
    piezo_light.position = Vector3(0, 1.15, 0)
    piezo_light.light_color = Color(0.16, 0.88, 0.96)
    piezo_light.light_energy = 2.0
    piezo_light.omni_range = 6.5
    pedestal.add_child(piezo_light)
    _interactables.append({"node": pedestal, "id": "piezolite_specimen", "label": "SCAN PIEZOLITE CLUSTER"})

    # UPGRADE 5: Textured Layered Pine Forest + Alpine Boulders + Outdoor Outpost Props
    var foliage_tex: Resource = load("res://assets/textures/pine_foliage_albedo.png")
    var foliage_mats: Array = []
    for fcol in [Color(0.88, 0.96, 0.90), Color(0.76, 0.88, 0.80), Color(0.68, 0.78, 0.72)]:
        var fm: StandardMaterial3D = StandardMaterial3D.new()
        fm.albedo_color = fcol
        if foliage_tex is Texture2D:
            fm.albedo_texture = foliage_tex
            fm.uv1_scale = Vector3(3.0, 2.0, 1.0)
        fm.roughness = 0.92
        foliage_mats.append(fm)

    var tree_coords: Array = [
        Vector3(-10.5, 0, -4.0), Vector3(-14.0, 0, -10.5), Vector3(-8.5, 0, -15.0),
        Vector3(9.6, 0, 3.2), Vector3(13.5, 0, -16.0), Vector3(7.5, 0, -16.0),
        Vector3(-12.0, 0, 5.5), Vector3(11.5, 0, 6.0), Vector3(-3.0, 0, -17.5),
        Vector3(2.5, 0, -18.5), Vector3(-16.5, 0, 0.5), Vector3(16.0, 0, -1.5),
        Vector3(-6.5, 0, 11.5), Vector3(5.5, 0, 12.5)
    ]
    for i in range(tree_coords.size()):
        var tc: Vector3 = tree_coords[i]
        var ty: float = _terrain_height(tc.x, tc.z) - 0.18
        var sc: float = 0.88 + float(i % 4) * 0.14
        _add_layered_pine(Vector3(tc.x, ty, tc.z), sc, mat_bark, foliage_mats)

    # Scattered 3D Alpine Boulders
    var boulders: Array = [
        {"p": Vector3(-7.2, 0, -1.8), "s": Vector3(1.4, 0.8, 1.1), "r": 25.0},
        {"p": Vector3(8.4, 0, -0.8), "s": Vector3(1.8, 1.0, 1.4), "r": 110.0},
        {"p": Vector3(-5.8, 0, -12.6), "s": Vector3(2.1, 1.2, 1.5), "r": 62.0},
        {"p": Vector3(9.2, 0, -12.8), "s": Vector3(1.6, 0.9, 1.3), "r": 195.0},
        {"p": Vector3(2.8, 0, 7.6), "s": Vector3(1.3, 0.7, 1.0), "r": 40.0},
        {"p": Vector3(-9.0, 0, 3.8), "s": Vector3(1.9, 1.1, 1.4), "r": 145.0}
    ]
    for bd in boulders:
        var b_dict: Dictionary = bd
        var bp: Vector3 = b_dict["p"]
        bp.y = _terrain_height(bp.x, bp.z) + 0.12
        _add_boulder(bp, b_dict["s"], float(b_dict["r"]), mat_boulder)

    # Weathered Field Supply Crates by Cabin Entrance
    _add_box(self, Vector3(-5.2, 0.38, -2.5), Vector3(0.85, 0.76, 0.85), mat_dark_timber, true)
    _add_box(self, Vector3(-5.0, 1.02, -2.6), Vector3(0.62, 0.52, 0.62), mat_steel, true)

    # Solar-Powered Perimeter Seismic Sensor Tripod outside the entrance
    var sp_x: float = 6.2
    var sp_z: float = -1.6
    var sp_y: float = _terrain_height(sp_x, sp_z)
    _add_box(self, Vector3(sp_x, sp_y + 0.85, sp_z), Vector3(0.14, 1.7, 0.14), mat_steel, true)
    var solar_mat: StandardMaterial3D = StandardMaterial3D.new()
    solar_mat.albedo_color = Color(0.08, 0.14, 0.24)
    solar_mat.metallic = 0.65
    solar_mat.roughness = 0.22
    var panel_mi: MeshInstance3D = _add_box(self, Vector3(sp_x, sp_y + 1.72, sp_z), Vector3(0.75, 0.05, 0.52), solar_mat, false)
    panel_mi.rotation_degrees.x = 28.0
    _perimeter_led_mat = StandardMaterial3D.new()
    _perimeter_led_mat.albedo_color = Color(1.0, 0.68, 0.18)
    _perimeter_led_mat.emission_enabled = true
    _perimeter_led_mat.emission = Color(1.0, 0.68, 0.18)
    _perimeter_led_mat.emission_energy_multiplier = 2.6
    _add_box(self, Vector3(sp_x, sp_y + 1.45, sp_z + 0.10), Vector3(0.09, 0.09, 0.09), _perimeter_led_mat, false)

    # UPGRADE 6: Pine Ridge Ravine Harmonic Flare (erupts outside cabin window on puzzle solve!)
    var fx: float = 13.8
    var fz: float = -8.2
    var fy: float = _terrain_height(fx, fz)
    _ravine_flare_root = Node3D.new()
    _ravine_flare_root.position = Vector3(fx, fy, fz)
    _ravine_flare_root.visible = false
    add_child(_ravine_flare_root)

    # Tall translucent cyan energy beam rising into the dawn sky
    var beam_mi: MeshInstance3D = MeshInstance3D.new()
    var beam_cyl: CylinderMesh = CylinderMesh.new()
    beam_cyl.top_radius = 0.28
    beam_cyl.bottom_radius = 0.72
    beam_cyl.height = 24.0
    beam_mi.mesh = beam_cyl
    var beam_mat: StandardMaterial3D = StandardMaterial3D.new()
    beam_mat.albedo_color = Color(0.22, 0.94, 1.0, 0.42)
    beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    beam_mat.emission_enabled = true
    beam_mat.emission = Color(0.20, 0.92, 1.0)
    beam_mat.emission_energy_multiplier = 3.4
    beam_mi.material_override = beam_mat
    beam_mi.position = Vector3(0, 12.0, 0)
    _ravine_flare_root.add_child(beam_mi)

    # SCULPTED Volcanic Basalt Crater + 7 Angled Piezolite Crystal Spires (replaces tilted cube!)
    var fissure_sb: StaticBody3D = StaticBody3D.new()
    fissure_sb.set_meta("eoe_interact_id", "ravine_flare")
    var fissure_cs: CollisionShape3D = CollisionShape3D.new()
    var fissure_shape: CylinderShape3D = CylinderShape3D.new()
    fissure_shape.radius = 1.65
    fissure_shape.height = 2.4
    fissure_cs.shape = fissure_shape
    fissure_cs.position = Vector3(0, 1.1, 0)
    fissure_sb.add_child(fissure_cs)
    _ravine_flare_root.add_child(fissure_sb)

    var spire_specs: Array = [
        {"p": Vector3(0.0, 1.15, 0.0), "s": Vector3(0.65, 2.35, 0.65), "r": Vector3(5, 12, -4)},
        {"p": Vector3(-0.62, 0.82, 0.35), "s": Vector3(0.45, 1.65, 0.45), "r": Vector3(18, 42, 24)},
        {"p": Vector3(0.68, 0.78, -0.28), "s": Vector3(0.42, 1.55, 0.42), "r": Vector3(-20, -35, -22)},
        {"p": Vector3(0.24, 0.72, 0.62), "s": Vector3(0.38, 1.40, 0.38), "r": Vector3(26, 15, -14)},
        {"p": Vector3(-0.35, 0.68, -0.58), "s": Vector3(0.40, 1.35, 0.40), "r": Vector3(-24, 65, 18)},
        {"p": Vector3(0.85, 0.52, 0.48), "s": Vector3(0.32, 1.05, 0.32), "r": Vector3(32, -20, -28)},
        {"p": Vector3(-0.88, 0.48, -0.18), "s": Vector3(0.34, 1.00, 0.34), "r": Vector3(-12, 80, 34)}
    ]
    for sp_item in spire_specs:
        var sp_d: Dictionary = sp_item
        var smi: MeshInstance3D = MeshInstance3D.new()
        var sp_prism: PrismMesh = PrismMesh.new()
        sp_prism.size = sp_d["s"]
        smi.mesh = sp_prism
        smi.position = sp_d["p"]
        smi.rotation_degrees = sp_d["r"]
        smi.material_override = piezo_mat
        _ravine_flare_root.add_child(smi)

    # Ring of dark jagged volcanic basalt boulders around the fissure base
    for bi in range(6):
        var bang: float = (float(bi) / 6.0) * TAU
        var rmi: MeshInstance3D = MeshInstance3D.new()
        var rsm: SphereMesh = SphereMesh.new()
        rsm.radial_segments = 6; rsm.rings = 3; rsm.radius = 0.68; rsm.height = 0.92
        rmi.mesh = rsm
        rmi.material_override = mat_boulder
        rmi.position = Vector3(cos(bang) * 1.15, 0.22, sin(bang) * 1.15)
        rmi.scale = Vector3(1.15, 0.72, 0.95)
        rmi.rotation_degrees = Vector3(10.0, rad_to_deg(bang), -8.0)
        _ravine_flare_root.add_child(rmi)

    _ravine_flare_light = OmniLight3D.new()
    _ravine_flare_light.position = Vector3(0, 3.2, 0)
    _ravine_flare_light.light_color = Color(0.18, 0.92, 1.0)
    _ravine_flare_light.light_energy = 4.5
    _ravine_flare_light.omni_range = 18.0
    _ravine_flare_root.add_child(_ravine_flare_light)

    # Rising flare energy motes
    var flare_parts: CPUParticles3D = CPUParticles3D.new()
    flare_parts.position = Vector3(0, 1.0, 0)
    flare_parts.amount = 28
    flare_parts.lifetime = 3.2
    flare_parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
    flare_parts.emission_sphere_radius = 1.2
    flare_parts.gravity = Vector3(0, 1.6, 0)
    flare_parts.mesh = steam_quad
    _ravine_flare_root.add_child(flare_parts)

    # Soft Atmospheric Dawn Mist Motes using the billboard wisp texture
    var dust: CPUParticles3D = CPUParticles3D.new()
    dust.position = Vector3(0, 2.2, -5.0)
    dust.amount = 30
    dust.lifetime = 6.5
    dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    dust.emission_box_extents = Vector3(10.0, 2.5, 10.0)
    dust.gravity = Vector3(0.05, 0.02, 0.03)
    dust.initial_velocity_min = 0.04
    dust.initial_velocity_max = 0.12
    var d_quad: QuadMesh = QuadMesh.new()
    d_quad.size = Vector2(0.18, 0.18)
    var d_mat: StandardMaterial3D = StandardMaterial3D.new()
    d_mat.albedo_color = Color(0.85, 0.94, 0.98, 0.28)
    d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    d_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    d_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    if steam_tex is Texture2D:
        d_mat.albedo_texture = steam_tex
    d_quad.material = d_mat
    dust.mesh = d_quad
    add_child(dust)

func _build_player() -> void:
    _player = CharacterBody3D.new()
    _player.position = Vector3(0, 1.0, 1.4)
    _player.floor_max_angle = deg_to_rad(48.0)
    var col: CollisionShape3D = CollisionShape3D.new()
    var cap: CapsuleShape3D = CapsuleShape3D.new()
    cap.radius = 0.36
    cap.height = 1.72
    col.shape = cap
    _player.add_child(col)

    _cam_pivot = Node3D.new()
    _cam_pivot.position = Vector3(0, 0.65, 0)
    _player.add_child(_cam_pivot)

    _camera = Camera3D.new()
    _camera.fov = 60.0
    _camera.near = 0.05
    _camera.far = 260.0
    _cam_pivot.add_child(_camera)

    # Tactical Flashlight mounted on camera (toggleable from HUD!)
    _flashlight = SpotLight3D.new()
    _flashlight.position = Vector3(0.16, -0.14, -0.10)
    _flashlight.light_color = Color(1.0, 0.95, 0.86)
    _flashlight.light_energy = 4.2
    _flashlight.spot_range = 24.0
    _flashlight.spot_angle = 36.0
    _flashlight.spot_attenuation = 1.15
    _flashlight.visible = false
    _camera.add_child(_flashlight)

    add_child(_player)

func _make_hud_panel_style() -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.04, 0.08, 0.11, 0.88)
    sb.border_color = Color(0.24, 0.78, 0.88, 0.85)
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(12)
    sb.set_content_margin_all(14)
    return sb

func _build_touch_hud() -> void:
    var canvas: CanvasLayer = CanvasLayer.new()
    canvas.layer = 10
    add_child(canvas)

    # Top-left Objective Banner
    var obj_panel: PanelContainer = PanelContainer.new()
    obj_panel.position = Vector2(24, 24)
    obj_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    canvas.add_child(obj_panel)

    _objective_lbl = Label.new()
    _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
    _objective_lbl.add_theme_font_size_override("font_size", 20)
    _objective_lbl.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
    obj_panel.add_child(_objective_lbl)

    # Top-right Menu Button + FPS Badge
    var top_right: HBoxContainer = HBoxContainer.new()
    top_right.anchor_left = 1.0
    top_right.anchor_right = 1.0
    top_right.offset_left = -260
    top_right.offset_top = 24
    top_right.offset_right = -24
    top_right.offset_bottom = 86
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
    menu_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    menu_btn.pressed.connect(func():
        GameState.trigger_haptic(20)
        get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
    )
    top_right.add_child(menu_btn)

    # Subtle Center Reticle Dot
    var dot: ColorRect = ColorRect.new()
    dot.color = Color(0.95, 0.99, 1.0, 0.78)
    dot.anchor_left = 0.5; dot.anchor_right = 0.5
    dot.anchor_top = 0.5; dot.anchor_bottom = 0.5
    dot.offset_left = -3; dot.offset_right = 3
    dot.offset_top = -3; dot.offset_bottom = 3
    dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(dot)

    # Sleek Circular Anti-Aliased Virtual Joystick (Bottom-Left)
    _joystick = CircularJoystickScript.new()
    _joystick.anchor_top = 1.0
    _joystick.anchor_bottom = 1.0
    _joystick.offset_left = 36
    _joystick.offset_top = -216
    _joystick.offset_right = 216
    _joystick.offset_bottom = -36
    _joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.add_child(_joystick)

    # Bottom-Right Contextual Action Button
    _interact_btn = Button.new()
    _interact_btn.text = "INVESTIGATE"
    _interact_btn.visible = false
    _interact_btn.anchor_left = 1.0; _interact_btn.anchor_right = 1.0
    _interact_btn.anchor_top = 1.0; _interact_btn.anchor_bottom = 1.0
    _interact_btn.offset_left = -360
    _interact_btn.offset_top = -126
    _interact_btn.offset_right = -36
    _interact_btn.offset_bottom = -42
    _interact_btn.add_theme_font_size_override("font_size", 22)
    _interact_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    _interact_btn.pressed.connect(_on_interact_pressed)
    canvas.add_child(_interact_btn)

    # Tactical Flashlight Toggle Button
    _flashlight_btn = Button.new()
    _flashlight_btn.text = "LIGHT: OFF"
    _flashlight_btn.anchor_left = 1.0; _flashlight_btn.anchor_right = 1.0
    _flashlight_btn.anchor_top = 1.0; _flashlight_btn.anchor_bottom = 1.0
    _flashlight_btn.offset_left = -200
    _flashlight_btn.offset_top = -204
    _flashlight_btn.offset_right = -36
    _flashlight_btn.offset_bottom = -142
    _flashlight_btn.add_theme_font_size_override("font_size", 18)
    _flashlight_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    _flashlight_btn.pressed.connect(func():
        _flashlight_on = not _flashlight_on
        if _flashlight != null:
            _flashlight.visible = _flashlight_on
        _flashlight_btn.text = "LIGHT: ON" if _flashlight_on else "LIGHT: OFF"
        AudioDirector.play_sfx("res://assets/audio/sfx_flashlight_click.wav")
        GameState.trigger_haptic(18)
    )
    canvas.add_child(_flashlight_btn)

    # Bottom-Center Auto-Dismiss / Tap-to-Dismiss Narrative Banner
    _dialog_panel = PanelContainer.new()
    _dialog_panel.anchor_left = 0.5; _dialog_panel.anchor_right = 0.5
    _dialog_panel.anchor_top = 1.0; _dialog_panel.anchor_bottom = 1.0
    _dialog_panel.offset_left = -430
    _dialog_panel.offset_top = -132
    _dialog_panel.offset_right = 430
    _dialog_panel.offset_bottom = -28
    _dialog_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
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
    _dialog_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
    _dialog_panel.add_child(_dialog_lbl)

func _build_seismic_puzzle_ui() -> void:
    var canvas: CanvasLayer = CanvasLayer.new()
    canvas.layer = 20
    add_child(canvas)

    _puzzle_backdrop = ColorRect.new()
    _puzzle_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    _puzzle_backdrop.color = Color(0.01, 0.03, 0.05, 0.84)
    _puzzle_backdrop.visible = false
    canvas.add_child(_puzzle_backdrop)

    _puzzle_panel = PanelContainer.new()
    _puzzle_panel.visible = false
    _puzzle_panel.anchor_left = 0.5; _puzzle_panel.anchor_right = 0.5
    _puzzle_panel.anchor_top = 0.5; _puzzle_panel.anchor_bottom = 0.5
    _puzzle_panel.offset_left = -560; _puzzle_panel.offset_right = 560
    _puzzle_panel.offset_top = -360; _puzzle_panel.offset_bottom = 360
    var p_style: StyleBoxFlat = StyleBoxFlat.new()
    p_style.bg_color = Color(0.04, 0.07, 0.10, 0.99)
    p_style.border_color = Color(0.24, 0.80, 0.90, 0.95)
    p_style.set_border_width_all(3)
    p_style.set_corner_radius_all(14)
    p_style.set_content_margin_all(22)
    _puzzle_panel.add_theme_stylebox_override("panel", p_style)
    canvas.add_child(_puzzle_panel)

    var root_box: VBoxContainer = VBoxContainer.new()
    root_box.add_theme_constant_override("separation", 12)
    _puzzle_panel.add_child(root_box)

    var title: Label = Label.new()
    title.text = "OUTPOST ZERO — SEISMIC TRIANGULATION CONSOLE"
    title.add_theme_font_size_override("font_size", 24)
    title.add_theme_color_override("font_color", Color(0.32, 0.90, 0.98))
    root_box.add_child(title)

    var formula: Label = Label.new()
    formula.text = "REAL SEISMOLOGY:  Distance (km) = Δt × 8.4 km/s  (Vp = 6.0, Vs = 3.5). Slide each station's radius until all 3 rings intersect."
    formula.autowrap_mode = TextServer.AUTOWRAP_WORD
    formula.add_theme_font_size_override("font_size", 17)
    formula.add_theme_color_override("font_color", Color(0.84, 0.91, 0.96))
    root_box.add_child(formula)

    # Live 2D Visual Seismic Triangulation Radar
    _radar_view = SeismicRadarScript.new()
    _radar_view.custom_minimum_size = Vector2(0, 210)
    root_box.add_child(_radar_view)

    _station_sliders.clear()
    _station_value_labels.clear()

    for i in range(STATION_DATA.size()):
        var st: Dictionary = STATION_DATA[i]
        var row: HBoxContainer = HBoxContainer.new()
        row.add_theme_constant_override("separation", 14)
        root_box.add_child(row)

        var lbl: Label = Label.new()
        lbl.text = "%s (Δt = %.1fs) -> 10.0 km" % [str(st["name"]), float(st["dt"])]
        lbl.custom_minimum_size = Vector2(450, 0)
        lbl.add_theme_font_size_override("font_size", 18)
        row.add_child(lbl)
        _station_value_labels.append(lbl)

        var slider: HSlider = HSlider.new()
        slider.min_value = 5.0
        slider.max_value = 40.0
        slider.step = 0.2
        slider.value = 10.0
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slider.custom_minimum_size = Vector2(0, 38)
        var idx: int = i
        slider.value_changed.connect(func(val: float):
            var st_i: Dictionary = STATION_DATA[idx]
            var lbl_i: Label = _station_value_labels[idx]
            lbl_i.text = "%s (Δt = %.1fs) -> %.1f km" % [str(st_i["name"]), float(st_i["dt"]), val]
            _check_seismic_solution()
        )
        row.add_child(slider)
        _station_sliders.append(slider)

    _puzzle_status_lbl = Label.new()
    _puzzle_status_lbl.text = "Status: Calibrating triangulation rings..."
    _puzzle_status_lbl.add_theme_font_size_override("font_size", 20)
    _puzzle_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.42))
    root_box.add_child(_puzzle_status_lbl)

    var close_btn: Button = Button.new()
    close_btn.text = "CLOSE CONSOLE"
    close_btn.custom_minimum_size = Vector2(0, 56)
    close_btn.add_theme_font_size_override("font_size", 20)
    close_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    close_btn.pressed.connect(func():
        _puzzle_backdrop.visible = false
        _puzzle_panel.visible = false
    )
    root_box.add_child(close_btn)

func _build_finale_modal() -> void:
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
    _finale_panel.offset_top = -260; _finale_panel.offset_bottom = 260
    var f_style: StyleBoxFlat = StyleBoxFlat.new()
    f_style.bg_color = Color(0.04, 0.08, 0.12, 0.99)
    f_style.border_color = Color(0.30, 0.96, 0.72, 0.95)
    f_style.set_border_width_all(3)
    f_style.set_corner_radius_all(16)
    f_style.set_content_margin_all(28)
    _finale_panel.add_theme_stylebox_override("panel", f_style)
    canvas.add_child(_finale_panel)

    var vb: VBoxContainer = VBoxContainer.new()
    vb.add_theme_constant_override("separation", 16)
    _finale_panel.add_child(vb)

    var t_lbl: Label = Label.new()
    t_lbl.text = "CHAPTER I • LEVEL 1 COMPLETE — OUTPOST ZERO"
    t_lbl.add_theme_font_size_override("font_size", 26)
    t_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.72))
    vb.add_child(t_lbl)

    var body: Label = Label.new()
    body.text = "Standing at the edge of the harmonic fissure, Dr. Aria Sen detects a 1.8 Hz Piezolite resonance echoing from deep inside the uncharted Pine Ridge Ravine—matching the timestamped recording from 14 days ago.

NEXT CHAPTER HOOK — LEVEL 2: PINE RIDGE RAVINE
Descend into the crystalline fault line and trace the origin of the signal."
    body.autowrap_mode = TextServer.AUTOWRAP_WORD
    body.add_theme_font_size_override("font_size", 20)
    body.add_theme_color_override("font_color", Color(0.90, 0.95, 0.98))
    vb.add_child(body)

    var btn_row: HBoxContainer = HBoxContainer.new()
    btn_row.add_theme_constant_override("separation", 16)
    vb.add_child(btn_row)

    var explore_btn: Button = Button.new()
    explore_btn.text = "KEEP EXPLORING"
    explore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    explore_btn.custom_minimum_size = Vector2(0, 62)
    explore_btn.add_theme_font_size_override("font_size", 20)
    explore_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    explore_btn.pressed.connect(func():
        _finale_backdrop.visible = false
        _finale_panel.visible = false
    )
    btn_row.add_child(explore_btn)

    var l2_btn: Button = Button.new()
    l2_btn.text = "DESCEND TO LEVEL 2: RAVINE"
    l2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l2_btn.custom_minimum_size = Vector2(0, 62)
    l2_btn.add_theme_font_size_override("font_size", 20)
    l2_btn.add_theme_color_override("font_color", Color(0.35, 0.98, 0.72))
    l2_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    l2_btn.pressed.connect(func():
        GameState.trigger_haptic(35)
        get_tree().change_scene_to_file("res://scenes/level2_pine_ridge_ravine.tscn")
    )
    btn_row.add_child(l2_btn)

func _activate_ravine_flare_climax() -> void:
    if _ravine_flare_active:
        return
    _ravine_flare_active = true
    _climax_timer = 2.4
    if _ravine_flare_root != null:
        _ravine_flare_root.visible = true
        _interactables.append({"node": _ravine_flare_root, "id": "ravine_flare", "label": "INSPECT HARMONIC FLARE (L2)"})
    if _console_led_mat != null:
        _console_led_mat.albedo_color = Color(0.28, 0.98, 0.62)
        _console_led_mat.emission = Color(0.28, 0.98, 0.62)
    AudioDirector.play_sfx("res://assets/audio/sfx_seismic_climax.wav")
    GameState.trigger_haptic(140)

func _check_seismic_solution() -> void:
    var matched: int = 0
    var vals: Array = []
    for i in range(STATION_DATA.size()):
        var st: Dictionary = STATION_DATA[i]
        var target_km: float = float(st["true_km"])
        var slider: HSlider = _station_sliders[i]
        var current_km: float = slider.value
        vals.append(current_km)
        if abs(current_km - target_km) <= 1.2:
            matched += 1

    var is_done: bool = (matched == 3)
    if _radar_view != null:
        _radar_view.call("update_radii", float(vals[0]), float(vals[1]), float(vals[2]), is_done)

    if is_done:
        if not _puzzle_solved:
            _puzzle_solved = true
            _activate_ravine_flare_climax()
            AudioDirector.set_mood("Discovery")
            GameState.unlock_journal(
                "sci_seismology_triangulation",
                "Seismic Triangulation (P-Wave vs S-Wave)",
                "Primary (P) waves travel through Earth's crust at ~6.0 km/s while Secondary (S) waves travel at ~3.5 km/s. Multiplying their arrival delay (Δt) by 8.4 km/s gives the exact distance to the epicenter; intersecting 3 stations pinpoints its location.",
                true
            )
            GameState.mark_level_complete(1)
            GameState.set_objective("Step outside & inspect the cyan Harmonic Flare erupting in Pine Ridge Ravine.")
            _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
            _show_narrative("SEISMIC SURGE! Look outside the cabin window—a cyan Piezolite harmonic flare just erupted in Pine Ridge Ravine!", 9.5)
        _puzzle_status_lbl.text = "EPICENTER LOCKED! Harmonic flare erupted outside in Pine Ridge Ravine."
        _puzzle_status_lbl.add_theme_color_override("font_color", Color(0.32, 0.98, 0.62))
    else:
        _puzzle_status_lbl.text = "Stations calibrated: %d / 3  (Tip: Multiply Δt by 8.4)" % matched

func _show_narrative(text: String, duration: float = 6.5) -> void:
    _dialog_lbl.text = text
    _dialog_panel.visible = true
    _dialog_timer = duration

func _trigger_interaction(id: String) -> void:
    GameState.trigger_haptic(30)
    AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")

    match id:
        "field_recorder":
            AudioDirector.set_mood("Tension")
            GameState.set_curiosity_phase("Investigate")
            GameState.unlock_journal(
                "anom_recorder_14days",
                "Outpost Zero Audio Tape #04",
                "The station's magnetic recorder captured Dr. Aria Sen's own voice arriving at Outpost Zero—timestamped 14 days BEFORE she was dispatched.",
                false
            )
            GameState.set_objective("Inspect the Piezolite cluster and triangulate the signal on the Seismic Console.")
            _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
            _show_narrative("AUDIO PLAYBACK: '...Aria Sen logging arrival at Outpost Zero...' — Wait. That's YOUR voice. Timestamped 14 days ago.", 8.0)
        "mystery_corkboard":
            GameState.unlock_journal(
                "anom_corkboard_map",
                "Outpost Zero Survey Corkboard",
                "Pinned topographic maps of Pine Ridge Fault connected by red string to a handwritten warning: 'TAPE #04 LOG: ARIA'S VOICE 14 DAYS EARLY?! DO NOT DESCEND ALONE.'",
                false
            )
            _show_narrative("MYSTERY CORKBOARD: Someone mapped the exact 2.4 km fault line beneath Outpost Zero—and pinned a note about YOUR voice recording.", 8.0)
        "coffee_mug":
            GameState.unlock_journal(
                "anom_warm_coffee",
                "Fresh Steam at an Abandoned Post",
                "Thermal equilibrium tells us a ceramic mug in 8°C dawn air cools within 20 minutes—meaning whoever made this coffee left moments before you arrived.",
                true
            )
            _show_narrative("COFFEE MUG: Still steaming hot in the freezing dawn air. Someone was sitting at this desk less than ten minutes ago.", 7.0)
        "piezolite_specimen":
            AudioDirector.play_sfx("res://assets/audio/sfx_piezolite_pulse.wav")
            GameState.unlock_journal(
                "anom_piezolite_vein",
                "Piezolite Mineral Resonance",
                "An unidentified crystalline silicate vibrating at 1.8 Hz in sync with geomagnetic fluctuations. Appears to store physical acoustic echoes.",
                false
            )
            _show_narrative("PIEZOLITE CLUSTER: The dark crystals hum softly under your palm, pulsing in exact rhythm with the station's seismograph.", 7.0)
        "seismic_console":
            _dialog_panel.visible = false
            _puzzle_backdrop.visible = true
            _puzzle_panel.visible = true
        "ravine_flare":
            AudioDirector.play_sfx("res://assets/audio/sfx_piezolite_pulse.wav")
            GameState.unlock_journal(
                "anom_ravine_flare",
                "Pine Ridge Harmonic Fissure",
                "Triangulating the 1.8 Hz wave triggered a luminous Piezolite resonance flare along the eastern fault line, revealing a descent path into Pine Ridge Ravine.",
                false
            )
            _dialog_panel.visible = false
            _finale_backdrop.visible = true
            _finale_panel.visible = true

func _on_interact_pressed() -> void:
    if _focused_item.is_empty():
        return
    _trigger_interaction(str(_focused_item["id"]))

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
    if (_puzzle_panel != null and _puzzle_panel.visible) or (_finale_panel != null and _finale_panel.visible):
        return

    if event is InputEventScreenTouch:
        var touch_ev: InputEventScreenTouch = event
        if touch_ev.pressed:
            _active_touches[touch_ev.index] = touch_ev.position
            var split_x: float = get_viewport().get_visible_rect().size.x * (0.32 if GameState.one_handed_mode else 0.40)
            if touch_ev.position.x < split_x and _move_touch_id == -1:
                _move_touch_id = touch_ev.index
                _move_origin = touch_ev.position
                _move_vec = Vector2.ZERO
                _joystick.call("set_stick", Vector2.ZERO, true)
            elif _look_touch_id == -1:
                _look_touch_id = touch_ev.index
                _look_start_pos = touch_ev.position
                _look_start_time = Time.get_ticks_msec() * 0.001
        else:
            _active_touches.erase(touch_ev.index)
            if touch_ev.index == _move_touch_id:
                _move_touch_id = -1
                _move_vec = Vector2.ZERO
                _joystick.call("set_stick", Vector2.ZERO, false)
            if touch_ev.index == _look_touch_id:
                var elapsed: float = (Time.get_ticks_msec() * 0.001) - _look_start_time
                if elapsed < 0.35 and touch_ev.position.distance_to(_look_start_pos) < 28.0:
                    _try_direct_tap_raycast(touch_ev.position)
                _look_touch_id = -1
            if _active_touches.size() < 2:
                _prev_pinch_dist = 0.0

    elif event is InputEventScreenDrag:
        var drag_ev: InputEventScreenDrag = event
        _active_touches[drag_ev.index] = drag_ev.position

        if _active_touches.size() == 2 and _move_touch_id == -1:
            var keys: Array = _active_touches.keys()
            var p0: Vector2 = _active_touches[keys[0]]
            var p1: Vector2 = _active_touches[keys[1]]
            var dist: float = p0.distance_to(p1)
            if _prev_pinch_dist > 0.0:
                var diff: float = _prev_pinch_dist - dist
                _camera.fov = clamp(_camera.fov + diff * 0.06, 28.0, 68.0)
            _prev_pinch_dist = dist
            return

        if drag_ev.index == _move_touch_id:
            var delta_pos: Vector2 = (drag_ev.position - _move_origin) / 95.0
            _move_vec = delta_pos.limit_length(1.0)
            _joystick.call("set_stick", _move_vec, true)
        elif drag_ev.index == _look_touch_id:
            _yaw -= drag_ev.relative.x * GameState.camera_sensitivity
            _pitch = clamp(_pitch - drag_ev.relative.y * GameState.camera_sensitivity, -65.0, 70.0)

func _physics_process(delta: float) -> void:
    if _fps_lbl != null:
        _fps_lbl.text = "FPS: %d" % Engine.get_frames_per_second()

    if _dialog_panel != null and _dialog_panel.visible and _dialog_timer > 0.0:
        _dialog_timer -= delta
        if _dialog_timer <= 0.0:
            _dialog_panel.visible = false

    # Subtle outdoor perimeter solar beacon pulse
    _beacon_pulse_time += delta
    if _perimeter_led_mat != null:
        _perimeter_led_mat.emission_energy_multiplier = 1.4 + 1.6 * abs(sin(_beacon_pulse_time * 2.2))

    # Dramatic Level 1 Climax: cabin lamp flicker + micro camera tremor + pulsing ravine flare
    var tremor_offset: Vector3 = Vector3.ZERO
    if _climax_timer > 0.0:
        _climax_timer = max(0.0, _climax_timer - delta)
        if _cabin_lamp != null:
            var flick: float = 0.55 + 2.4 * abs(sin(_climax_timer * 29.0) * cos(_climax_timer * 13.0))
            _cabin_lamp.light_energy = flick if _climax_timer > 0.05 else 2.8
        var mag: float = 0.025 * (_climax_timer / 2.4)
        tremor_offset = Vector3(sin(_climax_timer * 54.0) * mag, cos(_climax_timer * 47.0) * mag, 0.0)
    if _ravine_flare_active and _ravine_flare_light != null:
        _ravine_flare_light.light_energy = 3.8 + 1.4 * sin(_beacon_pulse_time * 3.6)

    if _player == null:
        return

    _player.rotation_degrees.y = _yaw
    _cam_pivot.rotation_degrees.x = _pitch

    var speed: float = 3.9
    var move_len: float = _move_vec.length()
    var dir: Vector3 = (_player.transform.basis * Vector3(_move_vec.x, 0.0, _move_vec.y)).normalized()
    _player.velocity.x = dir.x * speed * move_len
    _player.velocity.z = dir.z * speed * move_len
    if not _player.is_on_floor():
        _player.velocity.y -= 9.8 * delta
    _player.move_and_slide()

    var flat_pos: Vector2 = Vector2(_player.position.x, _player.position.z + 3.5)
    if flat_pos.length() > 24.0:
        var clamped: Vector2 = flat_pos.normalized() * 24.0
        _player.position.x = clamped.x
        _player.position.z = clamped.y - 3.5

    # Walk-bob + synced gravel/metal footstep foley + climax tremor
    var base_cam_y: float = 0.65
    if move_len > 0.15 and _player.is_on_floor():
        _walk_bob_time += delta * 9.5 * move_len
        base_cam_y = 0.65 + sin(_walk_bob_time) * 0.032
        _step_accum += delta * speed * move_len
        if _step_accum >= 1.85:
            _step_accum = 0.0
            var inside_cabin: bool = abs(_player.position.x) < 4.5 and _player.position.z < -3.0 and _player.position.z > -10.0
            AudioDirector.play_footstep(inside_cabin)
    else:
        base_cam_y = move_toward(_cam_pivot.position.y, 0.65, delta * 0.4)
    _cam_pivot.position = Vector3(tremor_offset.x, base_cam_y + tremor_offset.y, 0.0)

    # Contextual look-at interaction button (generous 6.0m reach)
    _focused_item = {}
    var best_dist: float = 6.0
    var cam_pos: Vector3 = _camera.global_position
    var cam_fwd: Vector3 = -_camera.global_transform.basis.z
    for item in _interactables:
        var item_dict: Dictionary = item
        var node: Node3D = item_dict["node"]
        if not node.visible:
            continue
        var to_item: Vector3 = node.global_position - cam_pos
        var d: float = to_item.length()
        if d < best_dist and cam_fwd.dot(to_item.normalized()) > 0.35:
            best_dist = d
            _focused_item = item_dict

    var modal_open: bool = (_puzzle_panel != null and _puzzle_panel.visible) or (_finale_panel != null and _finale_panel.visible)
    if not _focused_item.is_empty() and not modal_open:
        _interact_btn.text = str(_focused_item["label"])
        _interact_btn.visible = true
    else:
        _interact_btn.visible = false

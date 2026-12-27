extends Node3D

const CircularJoystickScript: GDScript = preload("res://scripts/ui/circular_joystick.gd")
const SeismicRadarScript: GDScript = preload("res://scripts/ui/seismic_radar.gd")

var _player: CharacterBody3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = -4.0
var _walk_bob_time: float = 0.0
var _step_accum: float = 0.0

# Touchscreen State (100% Native Android Touch + Direct 3D Tap)
var _move_touch_id: int = -1
var _look_touch_id: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _move_vec: Vector2 = Vector2.ZERO
var _look_start_pos: Vector2 = Vector2.ZERO
var _look_start_time: float = 0.0
var _active_touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0

# Interactive Objects
var _interactables: Array = []
var _focused_item: Dictionary = {}
var _puzzle_solved: bool = false

# HUD & Puzzle UI
var _hud: CanvasLayer
var _hud_root: Control
var _objective_lbl: Label
var _fps_lbl: Label
var _interact_btn: Button
var _dialog_panel: PanelContainer
var _dialog_lbl: Label
var _dialog_timer: float = 0.0
var _joystick: Control
var _puzzle_backdrop: ColorRect
var _puzzle_panel: PanelContainer
var _radar_view: Control
var _station_sliders: Array = []
var _puzzle_status_lbl: Label

const STATION_DATA: Array = [
    {"name": "Station Alpha (North Ridge)", "dt": 2.5, "true_km": 21.0},
    {"name": "Station Beta (East Gorge)",   "dt": 3.5, "true_km": 29.4},
    {"name": "Station Gamma (South Basin)", "dt": 2.0, "true_km": 16.8}
]

func _ready() -> void:
    GameState.current_chapter = 1
    GameState.current_level = 1
    GameState.set_curiosity_phase("Discover")
    AudioDirector.set_mood("Exploration")

    _build_hud()
    _build_lighting_and_atmosphere()
    _build_sculpted_ridge_terrain()
    _build_outpost_zero_world()
    _build_player()
    _show_narrative("06:14 AM — OUTPOST ZERO. Drag LEFT to walk, RIGHT to look. Walk inside and TAP any object directly to investigate.", 7.0)

func _make_hud_panel_style(border_col: Color = Color(0.24, 0.78, 0.88, 0.85)) -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.05, 0.08, 0.11, 0.94)
    sb.border_color = border_col
    sb.border_width_left = 2
    sb.border_width_right = 2
    sb.border_width_top = 2
    sb.border_width_bottom = 2
    sb.corner_radius_top_left = 12
    sb.corner_radius_top_right = 12
    sb.corner_radius_bottom_left = 12
    sb.corner_radius_bottom_right = 12
    return sb

func _build_lighting_and_atmosphere() -> void:
    var env: Environment = Environment.new()
    var sky: Sky = Sky.new()
    var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.10, 0.16, 0.27)
    sky_mat.sky_horizon_color = Color(0.64, 0.46, 0.36)
    sky_mat.ground_bottom_color = Color(0.06, 0.08, 0.10)
    sky_mat.ground_horizon_color = Color(0.25, 0.29, 0.32)
    sky.sky_material = sky_mat
    env.sky = sky
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = 0.62
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.05
    env.fog_enabled = true
    env.fog_light_color = Color(0.42, 0.47, 0.52)
    env.fog_density = 0.020

    var world_env: WorldEnvironment = WorldEnvironment.new()
    world_env.environment = env
    add_child(world_env)

    var sun: DirectionalLight3D = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-22, -40, 0)
    sun.light_color = Color(1.0, 0.85, 0.70)
    sun.light_energy = 1.65
    sun.shadow_enabled = true
    add_child(sun)

func _make_pbr_mat(albedo_path: String, normal_path: String, fallback_col: Color, roughness: float, metallic: float, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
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
    # Keep a natural flat outpost clearing around (0, -3.5) of radius ~10m,
    # then rise organically into surrounding Himalayan ridge slopes & cliffs.
    var dx: float = x
    var dz: float = z + 3.5
    var dist: float = sqrt(dx * dx + dz * dz)
    var flat_blend: float = clamp((dist - 9.5) / 10.0, 0.0, 1.0)
    flat_blend = flat_blend * flat_blend * (3.0 - 2.0 * flat_blend)
    var undulation: float = sin(x * 0.14) * cos(z * 0.12) * 2.2 + sin(x * 0.31 + z * 0.27) * 0.85
    var rim_rise: float = max(0.0, (dist - 16.0) * 0.42)
    return (undulation + rim_rise) * flat_blend

func _build_sculpted_ridge_terrain() -> void:
    var mat_ground: StandardMaterial3D = _make_pbr_mat(
        "res://assets/textures/ground_slate_albedo.png",
        "res://assets/textures/ground_slate_normal.png",
        Color(0.24, 0.27, 0.25), 0.90, 0.04, Vector3(1, 1, 1)
    )
    var st: SurfaceTool = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

    var grid_n: int = 36
    var half_span: float = 36.0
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

            var uv_scale: float = 0.22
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
    var root: Node3D = Node3D.new()
    root.position = pos
    add_child(root)

    # Tapered bark trunk
    var trunk_mi: MeshInstance3D = MeshInstance3D.new()
    var trunk_mesh: CylinderMesh = CylinderMesh.new()
    trunk_mesh.top_radius = 0.14 * scale_mul
    trunk_mesh.bottom_radius = 0.28 * scale_mul
    trunk_mesh.height = 4.0 * scale_mul
    trunk_mi.mesh = trunk_mesh
    trunk_mi.material_override = bark_mat
    trunk_mi.position = Vector3(0, 2.0 * scale_mul, 0)
    root.add_child(trunk_mi)

    # 4 layered pine tiers for realistic silhouette
    var tiers: Array = [
        {"y": 2.8, "r": 2.2, "h": 2.2},
        {"y": 4.2, "r": 1.75, "h": 2.0},
        {"y": 5.4, "r": 1.25, "h": 1.8},
        {"y": 6.4, "r": 0.72, "h": 1.5}
    ]
    for i in range(tiers.size()):
        var td: Dictionary = tiers[i]
        var tier_mi: MeshInstance3D = MeshInstance3D.new()
        var cone: CylinderMesh = CylinderMesh.new()
        cone.top_radius = 0.06 * scale_mul
        cone.bottom_radius = float(td["r"]) * scale_mul
        cone.height = float(td["h"]) * scale_mul
        cone.radial_segments = 10
        tier_mi.mesh = cone
        tier_mi.material_override = foliage_mats[i % foliage_mats.size()]
        tier_mi.position = Vector3(0, float(td["y"]) * scale_mul, 0)
        tier_mi.rotation_degrees.y = float(i) * 28.0
        root.add_child(tier_mi)

func _build_outpost_zero_world() -> void:
    var mat_wood: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_cabin_albedo.png", "res://assets/textures/wood_cabin_normal.png", Color(0.38, 0.28, 0.20), 0.78, 0.04, Vector3(2, 1.5, 1))
    var mat_steel: StandardMaterial3D = _make_pbr_mat("res://assets/textures/steel_panel_albedo.png", "res://assets/textures/steel_panel_normal.png", Color(0.42, 0.46, 0.50), 0.34, 0.78, Vector3(2, 2, 1))
    var mat_bark: StandardMaterial3D = _make_pbr_mat("res://assets/textures/bark_pine_albedo.png", "res://assets/textures/bark_pine_normal.png", Color(0.28, 0.20, 0.14), 0.92, 0.02, Vector3(1, 2, 1))
    var mat_dark_timber: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_cabin_albedo.png", "res://assets/textures/wood_cabin_normal.png", Color(0.22, 0.16, 0.12), 0.82, 0.05, Vector3(1, 3, 1))
    mat_dark_timber.albedo_color = Color(0.55, 0.48, 0.42)

    # FLUSH Walkable Steel Cabin Floor (top at y = 0.02 — ZERO blocking lip!)
    _add_box(self, Vector3(0, -0.08, -6.5), Vector3(9.0, 0.20, 7.0), mat_steel)

    # Framed Outpost Zero Research Cabin (corner posts, walls, observation window opening, roof ribs)
    _add_box(self, Vector3(0, 2.1, -9.9), Vector3(9.0, 4.2, 0.28), mat_wood)
    _add_box(self, Vector3(-4.35, 2.1, -6.5), Vector3(0.28, 4.2, 7.0), mat_wood)
    # Right wall with panoramic window framing
    _add_box(self, Vector3(4.35, 0.75, -6.5), Vector3(0.28, 1.5, 7.0), mat_wood)
    _add_box(self, Vector3(4.35, 3.65, -6.5), Vector3(0.28, 1.1, 7.0), mat_wood)
    _add_box(self, Vector3(4.35, 2.1, -9.2), Vector3(0.28, 4.2, 1.6), mat_wood)
    _add_box(self, Vector3(4.35, 2.1, -3.8), Vector3(0.28, 4.2, 1.6), mat_wood)
    # Heavy structural corner & ceiling beams
    for bx in [-4.25, 4.25]:
        for bz in [-9.8, -3.15]:
            _add_box(self, Vector3(bx, 2.15, bz), Vector3(0.32, 4.3, 0.32), mat_dark_timber)
    _add_box(self, Vector3(0, 4.25, -6.5), Vector3(9.8, 0.24, 7.8), mat_steel)
    for rx in [-3.6, -1.8, 0.0, 1.8, 3.6]:
        _add_box(self, Vector3(rx, 4.42, -6.5), Vector3(0.18, 0.14, 7.8), mat_steel, false)

    # Exterior Seismic Antenna Mast + Blinking Red Beacon
    _add_box(self, Vector3(-5.8, 4.6, -8.8), Vector3(0.24, 9.2, 0.24), mat_steel)
    _add_box(self, Vector3(-5.8, 7.8, -8.8), Vector3(1.8, 0.10, 0.10), mat_steel, false)
    var beacon_mat: StandardMaterial3D = StandardMaterial3D.new()
    beacon_mat.albedo_color = Color(1.0, 0.22, 0.15)
    beacon_mat.emission_enabled = true
    beacon_mat.emission = Color(1.0, 0.22, 0.15)
    beacon_mat.emission_energy_multiplier = 3.2
    _add_box(self, Vector3(-5.8, 9.35, -8.8), Vector3(0.32, 0.32, 0.32), beacon_mat, false)

    # Hanging Warm Tungsten Cabin Lamp
    _add_box(self, Vector3(0, 3.85, -7.2), Vector3(0.06, 0.7, 0.06), mat_steel, false)
    var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
    bulb_mat.albedo_color = Color(1.0, 0.92, 0.75)
    bulb_mat.emission_enabled = true
    bulb_mat.emission = Color(1.0, 0.85, 0.58)
    bulb_mat.emission_energy_multiplier = 3.5
    _add_box(self, Vector3(0, 3.45, -7.2), Vector3(0.34, 0.18, 0.34), bulb_mat, false)

    var lamp: OmniLight3D = OmniLight3D.new()
    lamp.position = Vector3(0.0, 3.25, -7.2)
    lamp.light_color = Color(1.0, 0.83, 0.58)
    lamp.light_energy = 2.8
    lamp.omni_range = 12.5
    add_child(lamp)

    # Detailed Scientific Field Desk (tabletop + 4 steel legs)
    _add_box(self, Vector3(0, 0.92, -8.3), Vector3(4.8, 0.12, 1.45), mat_wood)
    for lx in [-2.2, 2.2]:
        for lz in [-8.9, -7.7]:
            _add_box(self, Vector3(lx, 0.45, lz), Vector3(0.10, 0.90, 0.10), mat_steel)

    # 1. INTERACTABLE: Seismic Triangulation Console (Center Desk — Direct Tap Enabled!)
    var console: MeshInstance3D = _add_box(self, Vector3(0, 1.32, -8.3), Vector3(1.5, 0.68, 0.72), mat_steel, true, "seismic_console")
    var screen_mat: StandardMaterial3D = StandardMaterial3D.new()
    screen_mat.albedo_color = Color(0.05, 0.24, 0.30)
    screen_mat.emission_enabled = true
    screen_mat.emission = Color(0.14, 0.88, 0.96)
    screen_mat.emission_energy_multiplier = 1.9
    _add_box(console, Vector3(0, 0.06, 0.37), Vector3(1.22, 0.44, 0.04), screen_mat, false)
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

    # 3. INTERACTABLE: Warm Steaming Coffee Mug (Right Desk — Real-World Environmental Clue!)
    var mug_mat: StandardMaterial3D = StandardMaterial3D.new()
    mug_mat.albedo_color = Color(0.86, 0.84, 0.80)
    mug_mat.roughness = 0.28
    var mug_base: MeshInstance3D = _add_box(self, Vector3(1.45, 1.07, -8.0), Vector3(0.22, 0.20, 0.22), mug_mat, true, "coffee_mug")
    var steam: CPUParticles3D = CPUParticles3D.new()
    steam.position = Vector3(0, 0.14, 0)
    steam.amount = 14
    steam.lifetime = 1.8
    steam.direction = Vector3(0, 1, 0)
    steam.spread = 16.0
    steam.gravity = Vector3(0, 0.18, 0)
    steam.initial_velocity_min = 0.12
    steam.initial_velocity_max = 0.28
    var steam_mesh: SphereMesh = SphereMesh.new()
    steam_mesh.radius = 0.035; steam_mesh.height = 0.07
    var steam_mat: StandardMaterial3D = StandardMaterial3D.new()
    steam_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.35)
    steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    steam_mesh.material = steam_mat
    steam.mesh = steam_mesh
    mug_base.add_child(steam)
    _interactables.append({"node": mug_base, "id": "coffee_mug", "label": "INSPECT WARM COFFEE MUG"})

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
    piezo_light.light_energy = 2.2
    piezo_light.omni_range = 7.5
    pedestal.add_child(piezo_light)
    _interactables.append({"node": pedestal, "id": "piezolite_specimen", "label": "SCAN PIEZOLITE CLUSTER"})

    # Layered Pine Forest & Boulders framing the sculpted Himalayan ridge
    var foliage_mats: Array = []
    for fcol in [Color(0.08, 0.18, 0.12), Color(0.10, 0.22, 0.14), Color(0.07, 0.15, 0.10)]:
        var fm: StandardMaterial3D = StandardMaterial3D.new()
        fm.albedo_color = fcol
        fm.roughness = 0.92
        foliage_mats.append(fm)

    var tree_coords: Array = [
        Vector3(-10.5, 0, -4.0), Vector3(-14.0, 0, -10.5), Vector3(-8.5, 0, -15.0),
        Vector3(10.5, 0, -3.5), Vector3(13.5, 0, -11.0), Vector3(7.5, 0, -16.0),
        Vector3(-12.0, 0, 5.5), Vector3(11.5, 0, 6.0), Vector3(-3.0, 0, -17.5),
        Vector3(2.5, 0, -18.5), Vector3(-16.5, 0, 0.5), Vector3(16.0, 0, -1.5),
        Vector3(-6.5, 0, 11.5), Vector3(5.5, 0, 12.5)
    ]
    for i in range(tree_coords.size()):
        var tc: Vector3 = tree_coords[i]
        var ty: float = _terrain_height(tc.x, tc.z) - 0.15
        var sc: float = 0.88 + float(i % 4) * 0.14
        _add_layered_pine(Vector3(tc.x, ty, tc.z), sc, mat_bark, foliage_mats)

    # Atmospheric Dawn Mist / Dust Motes floating around the outpost
    var dust: CPUParticles3D = CPUParticles3D.new()
    dust.position = Vector3(0, 2.2, -5.0)
    dust.amount = 36
    dust.lifetime = 6.0
    dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    dust.emission_box_extents = Vector3(9.0, 2.4, 9.0)
    dust.gravity = Vector3(0.06, 0.02, 0.04)
    dust.initial_velocity_min = 0.05
    dust.initial_velocity_max = 0.15
    var d_mesh: SphereMesh = SphereMesh.new()
    d_mesh.radius = 0.025; d_mesh.height = 0.05
    var d_mat: StandardMaterial3D = StandardMaterial3D.new()
    d_mat.albedo_color = Color(0.85, 0.94, 0.98, 0.45)
    d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    d_mat.emission_enabled = true
    d_mat.emission = Color(0.55, 0.85, 0.92)
    d_mesh.material = d_mat
    dust.mesh = d_mesh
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
    _camera.fov = 62.0
    _camera.current = true
    _cam_pivot.add_child(_camera)
    add_child(_player)

func _build_hud() -> void:
    _hud = CanvasLayer.new()
    add_child(_hud)

    _hud_root = Control.new()
    _hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
    _hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hud.add_child(_hud_root)

    # Top-Left Objective Bar
    var obj_panel: PanelContainer = PanelContainer.new()
    obj_panel.position = Vector2(28, 24)
    obj_panel.custom_minimum_size = Vector2(720, 62)
    obj_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    _hud_root.add_child(obj_panel)

    var obj_margin: MarginContainer = MarginContainer.new()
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
    _fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.72))
    _hud_root.add_child(_fps_lbl)

    var menu_btn: Button = Button.new()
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

    # Subtle Center Reticle
    var reticle: ColorRect = ColorRect.new()
    reticle.color = Color(0.85, 0.96, 1.0, 0.8)
    reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    reticle.set_anchors_preset(Control.PRESET_CENTER)
    reticle.offset_left = -4
    reticle.offset_right = 4
    reticle.offset_top = -4
    reticle.offset_bottom = 4
    _hud_root.add_child(reticle)

    # Sleek Circular Anti-Aliased Virtual Joystick (Bottom-Left)
    _joystick = CircularJoystickScript.new()
    _joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    _joystick.offset_left = 48
    _joystick.offset_top = -248
    _joystick.offset_right = 248
    _joystick.offset_bottom = -48
    _hud_root.add_child(_joystick)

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

    # Auto-Dismiss / Tap-to-Dismiss Narrative Banner (Bottom-Center)
    _dialog_panel = PanelContainer.new()
    _dialog_panel.visible = false
    _dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    _dialog_panel.offset_left = -460
    _dialog_panel.offset_right = 460
    _dialog_panel.offset_top = -168
    _dialog_panel.offset_bottom = -58
    _dialog_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    _dialog_panel.gui_input.connect(func(ev: InputEvent):
        if ev is InputEventScreenTouch or ev is InputEventMouseButton:
            _dialog_panel.visible = false
    )
    _hud_root.add_child(_dialog_panel)

    var dmargin: MarginContainer = MarginContainer.new()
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
    _puzzle_panel.offset_left = -640
    _puzzle_panel.offset_right = 640
    _puzzle_panel.offset_top = -380
    _puzzle_panel.offset_bottom = 380
    _puzzle_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
    _hud_root.add_child(_puzzle_panel)

    var margin: MarginContainer = MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 30)
    margin.add_theme_constant_override("margin_right", 30)
    margin.add_theme_constant_override("margin_top", 22)
    margin.add_theme_constant_override("margin_bottom", 22)
    _puzzle_panel.add_child(margin)

    var root_box: VBoxContainer = VBoxContainer.new()
    root_box.add_theme_constant_override("separation", 12)
    margin.add_child(root_box)

    var hdr: Label = Label.new()
    hdr.text = "OUTPOST ZERO — SEISMIC TRIANGULATION CONSOLE"
    hdr.add_theme_font_size_override("font_size", 26)
    hdr.add_theme_color_override("font_color", Color(0.28, 0.90, 0.98))
    root_box.add_child(hdr)

    var formula: Label = Label.new()
    formula.text = "REAL SEISMOLOGY: Distance (km) = Δt × 8.4 km/s  (Vp = 6.0, Vs = 3.5). Slide each station's radius until all 3 rings turn green."
    formula.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    formula.add_theme_font_size_override("font_size", 18)
    root_box.add_child(formula)

    # Live Visual Topographic Radar Canvas
    _radar_view = SeismicRadarScript.new()
    _radar_view.custom_minimum_size = Vector2(0, 230)
    root_box.add_child(_radar_view)

    _station_sliders.clear()
    for i in range(STATION_DATA.size()):
        var st: Dictionary = STATION_DATA[i]
        var st_name: String = str(st["name"])
        var st_dt: float = float(st["dt"])

        var row: HBoxContainer = HBoxContainer.new()
        row.add_theme_constant_override("separation", 16)
        root_box.add_child(row)

        var lbl: Label = Label.new()
        lbl.custom_minimum_size = Vector2(460, 42)
        lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        lbl.add_theme_font_size_override("font_size", 19)
        lbl.text = "%s  (Δt = %.1fs)  ->  10.0 km" % [st_name, st_dt]
        row.add_child(lbl)

        var slider: HSlider = HSlider.new()
        slider.min_value = 5.0
        slider.max_value = 40.0
        slider.step = 0.2
        slider.value = 10.0
        slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slider.custom_minimum_size = Vector2(0, 48)
        slider.value_changed.connect(func(v: float):
            lbl.text = "%s  (Δt = %.1fs)  ->  %.1f km" % [st_name, st_dt, v]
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
    close_btn.custom_minimum_size = Vector2(0, 58)
    close_btn.add_theme_font_size_override("font_size", 20)
    close_btn.add_theme_stylebox_override("normal", _make_hud_panel_style())
    close_btn.pressed.connect(func():
        _puzzle_backdrop.visible = false
        _puzzle_panel.visible = false
    )
    root_box.add_child(close_btn)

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
        _radar_view.call("update_radii", vals[0], vals[1], vals[2], is_done)

    if is_done:
        _puzzle_solved = true
        _puzzle_status_lbl.text = "EPICENTER LOCKED! Harmonic source lies 2.4 km beneath Pine Ridge Fault."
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
        GameState.set_objective("LEVEL 1 COMPLETE — Open MENU -> Field Journal to review your discoveries.")
        _objective_lbl.text = "OBJECTIVE: " + GameState.current_objective
        _show_narrative("REVELATION: The epicenter isn't an earthquake—it's a rhythmic harmonic signal pulsing from an uncharted ravine below. Chapter I, Level 1 Complete!", 9.0)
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

func _on_interact_pressed() -> void:
    if _focused_item.is_empty():
        return
    _trigger_interaction(str(_focused_item["id"]))

func _try_direct_tap_raycast(screen_pos: Vector2) -> bool:
    if _camera == null:
        return false
    var from: Vector3 = _camera.project_ray_origin(screen_pos)
    var to: Vector3 = from + _camera.project_ray_normal(screen_pos) * 7.5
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
    if _puzzle_panel != null and _puzzle_panel.visible:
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

    # Keep player naturally inside the ridge bowl (radius 24m)
    var flat_pos: Vector2 = Vector2(_player.position.x, _player.position.z + 3.5)
    if flat_pos.length() > 24.0:
        var clamped: Vector2 = flat_pos.normalized() * 24.0
        _player.position.x = clamped.x
        _player.position.z = clamped.y - 3.5

    # Subtle realistic camera walk-bob + synced gravel/metal footstep foley
    if move_len > 0.15 and _player.is_on_floor():
        _walk_bob_time += delta * 9.5 * move_len
        _cam_pivot.position.y = 0.65 + sin(_walk_bob_time) * 0.032
        _step_accum += delta * speed * move_len
        if _step_accum >= 1.85:
            _step_accum = 0.0
            var inside_cabin: bool = abs(_player.position.x) < 4.5 and _player.position.z < -3.0 and _player.position.z > -10.0
            AudioDirector.play_footstep(inside_cabin)
    else:
        _cam_pivot.position.y = move_toward(_cam_pivot.position.y, 0.65, delta * 0.4)

    # Contextual look-at interaction button (generous 5.5m reach)
    _focused_item = {}
    var best_dist: float = 5.5
    var cam_pos: Vector3 = _camera.global_position
    var cam_fwd: Vector3 = -_camera.global_transform.basis.z
    for item in _interactables:
        var item_dict: Dictionary = item
        var node: Node3D = item_dict["node"]
        var to_item: Vector3 = node.global_position - cam_pos
        var d: float = to_item.length()
        if d < best_dist and cam_fwd.dot(to_item.normalized()) > 0.35:
            best_dist = d
            _focused_item = item_dict

    if not _focused_item.is_empty() and not _puzzle_panel.visible:
        _interact_btn.text = str(_focused_item["label"])
        _interact_btn.visible = true
    else:
        _interact_btn.visible = false

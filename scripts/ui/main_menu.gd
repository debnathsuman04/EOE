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

# Cinematic Ken-Burns Photorealistic 3D-Rendered Backdrop
var _bg_rect: TextureRect
var _bg_time: float = 0.0
var _motes_layer: Control
var _motes: Array = []

# Theatrical 60 FPS Tectonic Fault Welcome Intro Overlay
var _intro_layer: Control
var _intro_top: TextureRect
var _intro_bot: TextureRect
var _intro_time: float = 0.0
var _intro_active: bool = false
var _shear_played: bool = false

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    AudioDirector.set_mood("Calm")
    _build_rendered_backdrop()
    _build_editorial_ui()
    _build_modals()

    if not GameState.intro_played:
        GameState.intro_played = true
        _build_welcome_intro_overlay()
        _intro_active = true

func _build_rendered_backdrop() -> void:
    _bg_rect = TextureRect.new()
    _bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
    _bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    var tex: Resource = load("res://assets/textures/menu_vista.png")
    if tex is Texture2D:
        _bg_rect.texture = tex
    _bg_rect.pivot_offset = Vector2(640, 360)
    _bg_rect.scale = Vector2(1.06, 1.06)
    _bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_bg_rect)

    # Subtle drifting atmospheric snow/mist motes
    _motes_layer = Control.new()
    _motes_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    _motes_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_motes_layer)
    for i in range(22):
        var dot: ColorRect = ColorRect.new()
        var sz: float = 2.0 + float(i % 4)
        dot.size = Vector2(sz, sz)
        dot.color = Color(0.86, 0.94, 1.0, 0.25 + float(i % 3) * 0.12)
        dot.position = Vector2(float((i * 173) % 1280), float((i * 97) % 720))
        dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _motes_layer.add_child(dot)
        _motes.append({"node": dot, "vx": 12.0 + float(i % 5) * 4.0, "vy": 6.0 + float(i % 3) * 3.0})

    # Smooth feathered horizontal gradient scrim (zero hard vertical seam)
    var grad: Gradient = Gradient.new()
    grad.offsets = PackedFloat32Array([0.0, 0.34, 0.58, 0.82, 1.0])
    grad.colors = PackedColorArray([
        Color(0.02, 0.04, 0.07, 0.82),
        Color(0.02, 0.04, 0.07, 0.58),
        Color(0.02, 0.04, 0.07, 0.16),
        Color(0.02, 0.04, 0.07, 0.02),
        Color(0.02, 0.04, 0.07, 0.0)
    ])
    var grad_tex: GradientTexture2D = GradientTexture2D.new()
    grad_tex.gradient = grad
    grad_tex.fill = GradientTexture2D.FILL_LINEAR
    grad_tex.fill_from = Vector2(0.0, 0.5)
    grad_tex.fill_to = Vector2(1.0, 0.5)
    grad_tex.width = 256
    grad_tex.height = 16
    var scrim: TextureRect = TextureRect.new()
    scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
    scrim.texture = grad_tex
    scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    scrim.stretch_mode = TextureRect.STRETCH_SCALE
    scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(scrim)

func _make_editorial_btn_style(primary: bool = false) -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.92, 0.89, 0.84, 0.96) if primary else Color(0.05, 0.08, 0.11, 0.80)
    sb.border_color = Color(0.96, 0.94, 0.90, 0.96) if primary else Color(0.58, 0.66, 0.74, 0.50)
    sb.set_border_width_all(2 if primary else 1)
    sb.set_corner_radius_all(5)
    sb.set_content_margin_all(15)
    return sb

func _build_editorial_ui() -> void:
    var col: VBoxContainer = VBoxContainer.new()
    col.anchor_left = 0.06
    col.anchor_right = 0.45
    col.anchor_top = 0.10
    col.anchor_bottom = 0.88
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_theme_constant_override("separation", 13)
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
    studio_lbl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78))
    top_row.add_child(studio_lbl)

    var title: Label = Label.new()
    title.text = "ECHOES OF EARTH"
    title.add_theme_font_size_override("font_size", 46)
    title.add_theme_color_override("font_color", Color(0.96, 0.94, 0.90))
    col.add_child(title)

    var subtitle: Label = Label.new()
    subtitle.text = "CHAPTER I: THE AWAKENING"
    subtitle.add_theme_font_size_override("font_size", 16)
    subtitle.add_theme_color_override("font_color", Color(0.88, 0.56, 0.36))
    col.add_child(subtitle)

    var spacer: Control = Control.new()
    spacer.custom_minimum_size = Vector2(0, 12)
    col.add_child(spacer)

    var play_btn: Button = Button.new()
    play_btn.text = "PLAY CHAPTER I"
    play_btn.custom_minimum_size = Vector2(0, 66)
    play_btn.add_theme_font_size_override("font_size", 22)
    play_btn.add_theme_color_override("font_color", Color(0.05, 0.07, 0.09))
    play_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(true))
    play_btn.pressed.connect(func():
        GameState.trigger_haptic(25)
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        get_tree().change_scene_to_file("res://scenes/playable_chapter1.tscn")
    )
    col.add_child(play_btn)

    var journal_btn: Button = Button.new()
    journal_btn.text = "STORY JOURNAL"
    journal_btn.custom_minimum_size = Vector2(0, 56)
    journal_btn.add_theme_font_size_override("font_size", 19)
    journal_btn.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    journal_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    journal_btn.pressed.connect(_open_journal)
    col.add_child(journal_btn)

    var settings_btn: Button = Button.new()
    settings_btn.text = "SETTINGS"
    settings_btn.custom_minimum_size = Vector2(0, 56)
    settings_btn.add_theme_font_size_override("font_size", 19)
    settings_btn.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    settings_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    settings_btn.pressed.connect(_open_settings)
    col.add_child(settings_btn)

    var credits_btn: Button = Button.new()
    credits_btn.text = "CREDITS & PRIVACY"
    credits_btn.custom_minimum_size = Vector2(0, 56)
    credits_btn.add_theme_font_size_override("font_size", 19)
    credits_btn.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
    credits_btn.add_theme_stylebox_override("normal", _make_editorial_btn_style(false))
    credits_btn.pressed.connect(_open_credits)
    col.add_child(credits_btn)

    var footer: Label = Label.new()
    footer.text = "v0.8.0  •  Offline-First  •  Zero Login  •  Created by Suman Debnath"
    footer.anchor_left = 0.06
    footer.anchor_right = 0.94
    footer.anchor_top = 0.92
    footer.anchor_bottom = 0.98
    footer.add_theme_font_size_override("font_size", 14)
    footer.add_theme_color_override("font_color", Color(0.72, 0.76, 0.80))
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
    _bg_time += delta
    if _bg_rect != null:
        _bg_rect.pivot_offset = size * 0.5
        var sc: float = 1.06 + sin(_bg_time * 0.14) * 0.025
        _bg_rect.scale = Vector2(sc, sc)
        _bg_rect.position = Vector2(sin(_bg_time * 0.10) * 14.0, cos(_bg_time * 0.08) * 7.0)

    var vp_w: float = max(size.x, 1280.0)
    var vp_h: float = max(size.y, 720.0)
    for m in _motes:
        var md: Dictionary = m
        var n: ColorRect = md["node"]
        n.position.x += float(md["vx"]) * delta
        n.position.y += float(md["vy"]) * delta
        if n.position.x > vp_w:
            n.position.x = -6.0
        if n.position.y > vp_h:
            n.position.y = -6.0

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
    p.anchor_left = 0.14; p.anchor_right = 0.86
    p.anchor_top = 0.12; p.anchor_bottom = 0.88
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.05, 0.07, 0.09, 0.97)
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
    _modal_backdrop.color = Color(0.02, 0.03, 0.04, 0.82)
    _modal_backdrop.visible = false
    add_child(_modal_backdrop)

    _journal_panel = _make_modal_panel()
    var j_box: VBoxContainer = VBoxContainer.new()
    j_box.add_theme_constant_override("separation", 14)
    _journal_panel.add_child(j_box)

    var j_title: Label = Label.new()
    j_title.text = "STORY JOURNAL — DR. ARIA SEN"
    j_title.add_theme_font_size_override("font_size", 24)
    j_title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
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
    s_title.text = "SETTINGS"
    s_title.add_theme_font_size_override("font_size", 24)
    s_title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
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
    _volume_slider.min_value = 0.0; _volume_slider.max_value = 1.0; _volume_slider.step = 0.05
    _volume_slider.value = AudioDirector.master_volume
    _volume_slider.value_changed.connect(func(v: float): AudioDirector.master_volume = v)
    s_box.add_child(_volume_slider)

    var s_close: Button = Button.new()
    s_close.text = "CLOSE & SAVE"
    s_close.custom_minimum_size = Vector2(0, 56)
    s_close.add_theme_font_size_override("font_size", 19)
    s_close.add_theme_stylebox_override("normal", _make_editorial_btn_style(true))
    s_close.add_theme_color_override("font_color", Color(0.05, 0.07, 0.09))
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
    c_title.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
    c_box.add_child(c_title)

    var info: Label = Label.new()
    info.text = "ECHOES OF EARTH v0.8.0
A SuPra Studio Original

Creator & Director: Suman Debnath
Studio: SuPra Studio

Privacy Guarantee:
• 100% Offline-First, Zero Login, Zero Ads, Zero Tracking.
• Zero Internet, Camera, Mic, or Location permissions.
• Local atomic save storage with SHA-256 recovery."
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
        empty_lbl.text = "Your story journal is empty. Enter Outpost Zero Study and tap glowing objects around the room to uncover the mystery."
        empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
        empty_lbl.add_theme_font_size_override("font_size", 18)
        _journal_list.add_child(empty_lbl)
    else:
        for key in GameState.journal_entries.keys():
            var entry: Dictionary = GameState.journal_entries[key]
            var lbl: Label = Label.new()
            lbl.text = "• " + str(entry.get("title", "")) + "
" + str(entry.get("body", ""))
            lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
            lbl.add_theme_font_size_override("font_size", 18)
            lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84))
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

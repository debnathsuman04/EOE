extends Control

var _modal_backdrop: ColorRect
var _settings_panel: PanelContainer
var _journal_panel: PanelContainer
var _credits_panel: PanelContainer
var _journal_text: RichTextLabel

func _ready() -> void:
    GameState.apply_graphics_preset(GameState.graphics_preset)
    AudioDirector.set_mood("Exploration")
    _build_ui()

func _make_card_style() -> StyleBoxFlat:
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.055, 0.085, 0.12, 0.98)
    sb.border_color = Color(0.24, 0.78, 0.88, 0.85)
    sb.border_width_left = 2
    sb.border_width_right = 2
    sb.border_width_top = 2
    sb.border_width_bottom = 2
    sb.corner_radius_top_left = 14
    sb.corner_radius_top_right = 14
    sb.corner_radius_bottom_left = 14
    sb.corner_radius_bottom_right = 14
    return sb

func _build_ui() -> void:
    var bg: ColorRect = ColorRect.new()
    bg.color = Color(0.035, 0.055, 0.075, 1.0)
    bg.set_anchors_preset(PRESET_FULL_RECT)
    add_child(bg)

    var center: VBoxContainer = VBoxContainer.new()
    center.set_anchors_preset(PRESET_CENTER)
    center.offset_left = -380
    center.offset_right = 380
    center.offset_top = -310
    center.offset_bottom = 310
    center.add_theme_constant_override("separation", 18)
    add_child(center)

    var studio_lbl: Label = Label.new()
    studio_lbl.text = "SUPRA STUDIO PRESENTS"
    studio_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    studio_lbl.add_theme_font_size_override("font_size", 22)
    studio_lbl.add_theme_color_override("font_color", Color(0.28, 0.85, 0.92))
    center.add_child(studio_lbl)

    var title: Label = Label.new()
    title.text = "ECHOES OF EARTH"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 68)
    title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
    center.add_child(title)

    var subtitle: Label = Label.new()
    subtitle.text = "CHAPTER I: THE AWAKENING  •  LEVEL 1: OUTPOST ZERO"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 20)
    subtitle.add_theme_color_override("font_color", Color(0.68, 0.78, 0.84))
    center.add_child(subtitle)

    var spacer: Control = Control.new()
    spacer.custom_minimum_size = Vector2(0, 24)
    center.add_child(spacer)

    var play_btn: Button = _make_button("ENTER OUTPOST ZERO (PLAY)", true)
    play_btn.pressed.connect(func():
        GameState.trigger_haptic(30)
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        get_tree().change_scene_to_file("res://scenes/level1_outpost_zero.tscn")
    )
    center.add_child(play_btn)

    var journal_btn: Button = _make_button("FIELD JOURNAL (SCIENCE & ANOMALY NOTES)")
    journal_btn.pressed.connect(func():
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        _refresh_journal()
        _open_modal(_journal_panel)
    )
    center.add_child(journal_btn)

    var settings_btn: Button = _make_button("SETTINGS (GRAPHICS, TOUCH & AUDIO)")
    settings_btn.pressed.connect(func():
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        _open_modal(_settings_panel)
    )
    center.add_child(settings_btn)

    var credits_btn: Button = _make_button("CREDITS & OFFLINE PRIVACY")
    credits_btn.pressed.connect(func():
        AudioDirector.play_sfx("res://assets/audio/sfx_interact.wav")
        _open_modal(_credits_panel)
    )
    center.add_child(credits_btn)

    var footer: Label = Label.new()
    footer.text = "v0.4.0 Vertical Slice  •  Offline-First  •  Zero Login  •  Created by Suman Debnath"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.set_anchors_preset(PRESET_BOTTOM_WIDE)
    footer.offset_top = -54
    footer.offset_bottom = -16
    footer.add_theme_font_size_override("font_size", 18)
    footer.add_theme_color_override("font_color", Color(0.50, 0.60, 0.68))
    add_child(footer)

    _modal_backdrop = ColorRect.new()
    _modal_backdrop.color = Color(0.01, 0.02, 0.03, 0.88)
    _modal_backdrop.set_anchors_preset(PRESET_FULL_RECT)
    _modal_backdrop.visible = false
    add_child(_modal_backdrop)

    _build_settings_modal()
    _build_journal_modal()
    _build_credits_modal()

func _open_modal(panel: PanelContainer) -> void:
    _modal_backdrop.visible = true
    _settings_panel.visible = false
    _journal_panel.visible = false
    _credits_panel.visible = false
    panel.visible = true

func _close_modals() -> void:
    _modal_backdrop.visible = false
    _settings_panel.visible = false
    _journal_panel.visible = false
    _credits_panel.visible = false

func _make_button(label_text: String, primary: bool = false) -> Button:
    var btn: Button = Button.new()
    btn.text = label_text
    btn.custom_minimum_size = Vector2(0, 74)
    btn.add_theme_font_size_override("font_size", 24 if primary else 21)
    var sb: StyleBoxFlat = StyleBoxFlat.new()
    sb.bg_color = Color(0.08, 0.30, 0.36, 1.0) if primary else Color(0.10, 0.14, 0.19, 1.0)
    sb.border_color = Color(0.32, 0.92, 0.98, 0.9) if primary else Color(0.28, 0.38, 0.46, 0.8)
    sb.border_width_left = 2
    sb.border_width_right = 2
    sb.border_width_top = 2
    sb.border_width_bottom = 2
    sb.corner_radius_top_left = 10
    sb.corner_radius_top_right = 10
    sb.corner_radius_bottom_left = 10
    sb.corner_radius_bottom_right = 10
    btn.add_theme_stylebox_override("normal", sb)
    return btn

func _make_modal(title_text: String) -> Array:
    var panel: PanelContainer = PanelContainer.new()
    panel.visible = false
    panel.set_anchors_preset(PRESET_CENTER)
    panel.offset_left = -480
    panel.offset_right = 480
    panel.offset_top = -330
    panel.offset_bottom = 330
    panel.add_theme_stylebox_override("panel", _make_card_style())
    add_child(panel)

    var margin: MarginContainer = MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 32)
    margin.add_theme_constant_override("margin_right", 32)
    margin.add_theme_constant_override("margin_top", 26)
    margin.add_theme_constant_override("margin_bottom", 26)
    panel.add_child(margin)

    var box: VBoxContainer = VBoxContainer.new()
    box.add_theme_constant_override("separation", 16)
    margin.add_child(box)

    var h: Label = Label.new()
    h.text = title_text
    h.add_theme_font_size_override("font_size", 30)
    h.add_theme_color_override("font_color", Color(0.32, 0.90, 0.98))
    box.add_child(h)

    return [panel, box]

func _build_settings_modal() -> void:
    var res: Array = _make_modal("SETTINGS — GRAPHICS, TOUCH & AUDIO")
    _settings_panel = res[0]
    var box: VBoxContainer = res[1]

    var gfx_btn: Button = _make_button("Graphics Quality: " + GameState.graphics_preset)
    gfx_btn.pressed.connect(func():
        var order: Array = ["Low", "Medium", "High", "Ultra"]
        var idx: int = (order.find(GameState.graphics_preset) + 1) % order.size()
        GameState.apply_graphics_preset(order[idx])
        gfx_btn.text = "Graphics Quality: " + GameState.graphics_preset
    )
    box.add_child(gfx_btn)

    var hand_btn: Button = _make_button("One-Handed Mode: " + ("ON" if GameState.one_handed_mode else "OFF"))
    hand_btn.pressed.connect(func():
        GameState.one_handed_mode = not GameState.one_handed_mode
        hand_btn.text = "One-Handed Mode: " + ("ON" if GameState.one_handed_mode else "OFF")
        SaveVault.save_progress()
    )
    box.add_child(hand_btn)

    var hap_btn: Button = _make_button("Vibration Feedback: " + ("ON" if GameState.haptics_enabled else "OFF"))
    hap_btn.pressed.connect(func():
        GameState.haptics_enabled = not GameState.haptics_enabled
        hap_btn.text = "Vibration Feedback: " + ("ON" if GameState.haptics_enabled else "OFF")
        SaveVault.save_progress()
    )
    box.add_child(hap_btn)

    var vol_lbl: Label = Label.new()
    vol_lbl.text = "Master Volume"
    vol_lbl.add_theme_font_size_override("font_size", 20)
    box.add_child(vol_lbl)

    var vol_slider: HSlider = HSlider.new()
    vol_slider.min_value = 0.0
    vol_slider.max_value = 1.0
    vol_slider.step = 0.05
    vol_slider.value = AudioDirector.master_volume
    vol_slider.custom_minimum_size = Vector2(0, 44)
    vol_slider.value_changed.connect(func(v: float):
        AudioDirector.master_volume = v
        SaveVault.save_progress()
    )
    box.add_child(vol_slider)

    var close_btn: Button = _make_button("CLOSE & SAVE", true)
    close_btn.pressed.connect(_close_modals)
    box.add_child(close_btn)

func _build_journal_modal() -> void:
    var res: Array = _make_modal("FIELD JOURNAL — DR. ARIA SEN")
    _journal_panel = res[0]
    var box: VBoxContainer = res[1]

    _journal_text = RichTextLabel.new()
    _journal_text.bbcode_enabled = true
    _journal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _journal_text.add_theme_font_size_override("normal_font_size", 21)
    box.add_child(_journal_text)

    var close_btn: Button = _make_button("CLOSE JOURNAL", true)
    close_btn.pressed.connect(_close_modals)
    box.add_child(close_btn)

func _refresh_journal() -> void:
    if GameState.journal_entries.is_empty():
        _journal_text.text = "No entries recorded yet.

Explore Outpost Zero and tap the seismic console, field recorder, coffee mug, or Piezolite specimen to unlock Verified Science and Anomaly Notes."
        return
    var out: String = ""
    for id in GameState.journal_entries.keys():
        var e: Dictionary = GameState.journal_entries[id]
        var is_sci: bool = bool(e.get("is_verified_science", false))
        var badge: String = "[color=#4ce8ff][VERIFIED SCIENCE][/color]" if is_sci else "[color=#ffba5a][ANOMALY NOTE][/color]"
        out += "%s [b]%s[/b]
%s

" % [badge, str(e.get("title", "")), str(e.get("summary", ""))]
    _journal_text.text = out

func _build_credits_modal() -> void:
    var res: Array = _make_modal("CREDITS & SECURITY")
    _credits_panel = res[0]
    var box: VBoxContainer = res[1]

    var info: Label = Label.new()
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size", 21)
    info.text = "ECHOES OF EARTH v0.4.0
A SuPra Studio Original

Creator & Director: Suman Debnath
Studio: SuPra Studio
Engine: Godot 4.3 (Vulkan Mobile PBR)

Privacy & Security Guarantee:
- 100% Offline-First, Zero Login, Zero Ads, Zero Tracking.
- Zero Internet, Camera, Mic, or Location permissions.
- Local atomic save storage with SHA-256 integrity recovery."
    box.add_child(info)

    var close_btn: Button = _make_button("CLOSE", true)
    close_btn.pressed.connect(_close_modals)
    box.add_child(close_btn)

extends Control

var target_freq: float = 1.8
var target_amp: float = 0.75
var target_phase: float = 90.0

var user_freq: float = 1.1
var user_amp: float = 0.45
var user_phase: float = 0.0
var match_pct: float = 0.0
var locked: bool = false
var _anim_t: float = 0.0

func set_params(freq: float, amp: float, phase_deg: float, pct: float, is_locked: bool) -> void:
    user_freq = freq
    user_amp = amp
    user_phase = phase_deg
    match_pct = pct
    locked = is_locked
    queue_redraw()

func _process(delta: float) -> void:
    _anim_t += delta * 2.2
    queue_redraw()

func _draw() -> void:
    var w: float = size.x
    var h: float = size.y
    if w <= 2.0 or h <= 2.0:
        return

    draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.08, 1.0), true)
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.80, 0.90, 0.8), false, 2.0)

    # Oscilloscope grid
    for gx in range(1, 10):
        var lx: float = w * (float(gx) / 10.0)
        draw_line(Vector2(lx, 0), Vector2(lx, h), Color(0.14, 0.30, 0.36, 0.28), 1.0)
    var mid_y: float = h * 0.5
    draw_line(Vector2(0, mid_y), Vector2(w, mid_y), Color(0.22, 0.45, 0.52, 0.45), 1.5)

    var steps: int = 84
    var prev_t: Vector2 = Vector2.ZERO
    var prev_u: Vector2 = Vector2.ZERO
    var amp_px: float = h * 0.36

    var target_col: Color = Color(0.24, 0.90, 0.98, 0.85)
    var user_col: Color = Color(0.32, 0.98, 0.62, 0.95) if locked else Color(0.96, 0.68, 0.28, 0.92)

    for i in range(steps + 1):
        var u: float = float(i) / float(steps)
        var x: float = u * w
        var y_t: float = mid_y - sin(u * TAU * target_freq * 1.5 + deg_to_rad(target_phase) + _anim_t) * target_amp * amp_px
        var y_u: float = mid_y - sin(u * TAU * user_freq * 1.5 + deg_to_rad(user_phase) + _anim_t) * user_amp * amp_px
        var pt_t: Vector2 = Vector2(x, y_t)
        var pt_u: Vector2 = Vector2(x, y_u)
        if i > 0:
            draw_line(prev_t, pt_t, target_col, 2.5, true)
            draw_line(prev_u, pt_u, user_col, 2.5, true)
        prev_t = pt_t
        prev_u = pt_u

    draw_string(ThemeDB.fallback_font, Vector2(14, 24), "CYAN: PIEZOLITE 1.8 Hz SIGNAL   |   AMBER: TRANSDUCER   |   RESONANCE: %d%%" % int(round(match_pct)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.86, 0.94, 0.98))
    if locked:
        draw_string(ThemeDB.fallback_font, Vector2(14, h - 14), "CONSTRUCTIVE INTERFERENCE LOCKED — VAULT SEAL DISENGAGED", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.32, 0.98, 0.62))

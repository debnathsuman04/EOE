extends Control

var knob_offset: Vector2 = Vector2.ZERO
var is_active: bool = false

func set_stick(normalized_vec: Vector2, active: bool) -> void:
    knob_offset = normalized_vec * 54.0
    is_active = active
    queue_redraw()

func _draw() -> void:
    var center: Vector2 = size * 0.5
    var outer_r: float = min(size.x, size.y) * 0.45
    var knob_r: float = outer_r * 0.36

    # Soft translucent outer pad
    draw_circle(center, outer_r, Color(0.06, 0.12, 0.16, 0.32 if is_active else 0.18))
    draw_arc(center, outer_r, 0.0, TAU, 48, Color(0.32, 0.88, 0.96, 0.72 if is_active else 0.40), 2.5, true)
    # Crosshair ticks
    draw_line(center + Vector2(-10, 0), center + Vector2(10, 0), Color(0.6, 0.9, 0.95, 0.25), 1.5)
    draw_line(center + Vector2(0, -10), center + Vector2(0, 10), Color(0.6, 0.9, 0.95, 0.25), 1.5)
    # Glowing circular thumb knob
    var kpos: Vector2 = center + knob_offset
    draw_circle(kpos, knob_r, Color(0.28, 0.88, 0.96, 0.82 if is_active else 0.55))
    draw_arc(kpos, knob_r, 0.0, TAU, 32, Color(0.85, 0.98, 1.0, 0.95), 2.0, true)

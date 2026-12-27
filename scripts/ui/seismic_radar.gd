extends Control

var radii_km: Array = [10.0, 10.0, 10.0]
var true_radii_km: Array = [21.0, 29.4, 16.8]
var solved: bool = false

# Station normalized positions on radar map around epicenter (0.50, 0.48)
const STATION_POS: Array = [
    Vector2(0.30, 0.24),
    Vector2(0.76, 0.34),
    Vector2(0.46, 0.76)
]
const STATION_NAMES: Array = ["ALPHA", "BETA", "GAMMA"]

func update_radii(r0: float, r1: float, r2: float, is_solved: bool) -> void:
    radii_km = [r0, r1, r2]
    solved = is_solved
    queue_redraw()

func _draw() -> void:
    var w: float = size.x
    var h: float = size.y
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.08, 1.0), true)
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.20, 0.65, 0.75, 0.7), false, 2.0)

    # Topographic grid lines
    for gx in range(1, 8):
        var lx: float = w * (float(gx) / 8.0)
        draw_line(Vector2(lx, 0), Vector2(lx, h), Color(0.14, 0.32, 0.38, 0.28), 1.0)
    for gy in range(1, 5):
        var ly: float = h * (float(gy) / 5.0)
        draw_line(Vector2(0, ly), Vector2(w, ly), Color(0.14, 0.32, 0.38, 0.28), 1.0)

    var km_to_px: float = min(w, h) * 0.0115
    for i in range(3):
        var sp_norm: Vector2 = STATION_POS[i]
        var sp: Vector2 = Vector2(sp_norm.x * w, sp_norm.y * h)
        var cur_r: float = float(radii_km[i])
        var tru_r: float = float(true_radii_km[i])
        var r_px: float = cur_r * km_to_px
        var is_match: bool = abs(cur_r - tru_r) <= 1.2
        var ring_col: Color = Color(0.28, 0.98, 0.62, 0.90) if is_match else Color(0.24, 0.84, 0.96, 0.72)

        draw_arc(sp, r_px, 0.0, TAU, 64, ring_col, 2.5, true)
        draw_circle(sp, 6.0, ring_col)
        draw_string(ThemeDB.fallback_font, sp + Vector2(10, -6), str(STATION_NAMES[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ring_col)

    if solved:
        var epi: Vector2 = Vector2(0.50 * w, 0.48 * h)
        draw_circle(epi, 9.0, Color(0.30, 1.0, 0.65, 0.95))
        draw_arc(epi, 20.0, 0.0, TAU, 32, Color(0.30, 1.0, 0.65, 0.9), 2.5, true)
        draw_string(ThemeDB.fallback_font, epi + Vector2(16, 6), "EPICENTER LOCKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.35, 1.0, 0.68))

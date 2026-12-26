extends "res://scripts/VFXEffect.gd"
## Gojo signature VFX: Hollow Purple / Red / Blue Limitless spheres with glowing core.

func _draw() -> void:
	if not _use_procedural_ring:
		return
	var p := clampf(_elapsed / maxf(0.01, _life), 0.0, 1.0)
	var a := 1.0 - p
	var r := lerpf(16.0, _max_radius, p)
	# Inner white singularity + Red/Blue orbit + Hollow Purple outer corona
	draw_circle(Vector2.ZERO, r * 0.72, Color(_burst_color.r, _burst_color.g, _burst_color.b, a * 0.6))
	draw_circle(Vector2.ZERO, r * 0.38, Color(1.0, 0.92, 1.0, a * 0.9))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.78, 0.28, 1.0, a), 6.0 * a + 2.0)
	var red_pos := Vector2(cos(p * 8.0), sin(p * 8.0)) * (r * 0.55)
	var blue_pos := -red_pos
	draw_circle(red_pos, 10.0 * a + 4.0, Color(1.0, 0.15, 0.25, a))
	draw_circle(blue_pos, 10.0 * a + 4.0, Color(0.2, 0.65, 1.0, a))

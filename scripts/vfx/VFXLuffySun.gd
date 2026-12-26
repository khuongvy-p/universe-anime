extends "res://scripts/VFXEffect.gd"
## Luffy Gear 5 signature VFX: golden sun-god shockwave rings & cartoon white lightning.

func _draw() -> void:
	if not _use_procedural_ring:
		return
	var p := clampf(_elapsed / maxf(0.01, _life), 0.0, 1.0)
	var a := 1.0 - p
	var r := lerpf(14.0, _max_radius, p)
	draw_circle(Vector2.ZERO, r * 0.5, Color(1.0, 0.95, 0.72, a * 0.45))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(1.0, 0.88, 0.25, a), 8.0 * a + 2.0)
	draw_arc(Vector2.ZERO, r * 0.74, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, a * 0.85), 3.0 * a + 1.0)
	for i in 10:
		var ang := i * (TAU / 10.0) + p * 0.8
		var p1 := Vector2(cos(ang), sin(ang)) * (r * 0.45)
		var p2 := Vector2(cos(ang), sin(ang)) * (r * 1.32)
		draw_line(p1, p2, Color(1.0, 0.96, 0.55, a), 3.5 * a + 1.0)

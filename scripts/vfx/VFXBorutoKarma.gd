extends "res://scripts/VFXEffect.gd"
## Boruto signature VFX: spinning Rasengan spiral + jagged Karma lightning bolts.

func _draw() -> void:
	if not _use_procedural_ring:
		return
	var p := clampf(_elapsed / maxf(0.01, _life), 0.0, 1.0)
	var a := 1.0 - p
	var r := lerpf(12.0, _max_radius, p)
	# Outer cyan Rasengan rings
	var cyan := Color(0.25, 0.9, 1.0, a)
	draw_circle(Vector2.ZERO, r * 0.42, Color(0.6, 0.98, 1.0, a * 0.7))
	draw_arc(Vector2.ZERO, r * 0.65, p * 6.0, p * 6.0 + PI * 1.4, 24, cyan, 5.0 * a + 1.5)
	draw_arc(Vector2.ZERO, r * 0.9, -p * 5.0, -p * 5.0 + PI * 1.2, 24, Color(0.95, 0.35, 1.0, a), 3.5 * a + 1.0)
	# Jagged Karma lightning arcs
	for i in 6:
		var ang := i * (TAU / 6.0) + p * 2.2
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var p0 := dir * (r * 0.25)
		var p1 := dir * (r * 0.6) + perp * (10.0 if i % 2 == 0 else -10.0)
		var p2 := dir * (r * 1.15)
		draw_line(p0, p1, Color(0.5, 0.95, 1.0, a), 3.0 * a + 1.0)
		draw_line(p1, p2, Color(1.0, 0.4, 1.0, a), 2.5 * a + 1.0)

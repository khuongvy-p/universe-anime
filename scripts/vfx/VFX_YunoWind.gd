extends "res://scripts/VFXEffect.gd"
## Yuno signature VFX: emerald Wind Spirit crescents and swirling Spirit Dive blades.

func _draw() -> void:
	if not _use_procedural_ring:
		return
	var p := clampf(_elapsed / maxf(0.01, _life), 0.0, 1.0)
	var a := 1.0 - p
	var r := lerpf(14.0, _max_radius, p)
	var green := Color(0.22, 1.0, 0.55, a)
	var pale := Color(0.82, 1.0, 0.88, a)
	# Swirling wind arcs
	for i in 4:
		var start_a := p * 7.5 + i * (TAU / 4.0)
		draw_arc(Vector2.ZERO, r * (0.45 + 0.15 * i), start_a, start_a + 1.25, 18, green, 4.5 * a + 1.2)
	# Vertical tornado gusts
	for j in 3:
		var y_off := lerpf(32.0, -52.0, fmod(p + j * 0.33, 1.0))
		draw_arc(Vector2(0, y_off), r * 0.5, 0.0, PI, 16, pale, 2.5 * a + 1.0)

extends Node2D
class_name ArenaZTelegraph
## Renders clean 2.5D ground-plane danger telegraphs (Z-lane attack strips & bomber circles)
## so players can read exact Z-depth lanes and sidestep Up/Down cleanly.

var arena = null


func _ready() -> void:
	z_index = -6


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if arena == null:
		return
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.025)
	for e in arena.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if e.get("mob_archetype") == "bomber" and e.get("_bomb_armed"):
			var prog: float = clampf(1.0 - float(e._bomb_ticks) / 60.0, 0.0, 1.0)
			var rad: float = 135.0
			var ry: float = rad * 0.36
			var c: Vector2 = e.global_position
			var pts := PackedVector2Array()
			for i in 24:
				var a := TAU * float(i) / 24.0
				pts.append(Vector2(c.x + cos(a) * rad, c.y + sin(a) * ry))
			draw_colored_polygon(pts, Color(1.0, 0.14, 0.14, 0.16 + 0.22 * prog))
			var inner := PackedVector2Array()
			for i in 24:
				var a := TAU * float(i) / 24.0
				inner.append(Vector2(c.x + cos(a) * rad * prog, c.y + sin(a) * ry * prog))
			draw_colored_polygon(inner, Color(1.0, 0.30, 0.10, 0.24 + 0.26 * prog))
			pts.append(pts[0])
			draw_polyline(pts, Color(1.0, 0.24, 0.18, 0.85), 2.5)
			continue

		if not e.is_telegraphing:
			continue
		var epos: Vector2 = e.global_position
		var efacing: float = float(e.facing)
		var lane_h: float = 52.0 if str(e.ai_pending_move) == "melee" else 68.0
		var reach: float = 165.0 if str(e.ai_pending_move) == "melee" else (380.0 if (bool(e.is_boss) or str(e.get("mob_archetype")) == "ranger") else 185.0)
		var x0: float = epos.x - 16.0 * efacing
		var x1: float = epos.x + reach * efacing
		var rx: float = minf(x0, x1)
		var rw: float = absf(x1 - x0)
		var ry_top: float = epos.y - lane_h * 0.45
		var rh: float = lane_h * 0.90
		var strip_col := Color(1.0, 0.18, 0.22, 0.18 * pulse) if str(e.ai_pending_move) == "melee" else Color(1.0, 0.42, 0.12, 0.22 * pulse)
		var edge_col := Color(1.0, 0.30, 0.24, 0.65 * pulse)
		draw_rect(Rect2(rx, ry_top, rw, rh), strip_col)
		draw_line(Vector2(rx, ry_top), Vector2(rx + rw, ry_top), edge_col, 2.0)
		draw_line(Vector2(rx, ry_top + rh), Vector2(rx + rw, ry_top + rh), edge_col, 2.0)

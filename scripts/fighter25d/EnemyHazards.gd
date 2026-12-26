extends Node2D
class_name EnemyHazards
## Renders & ticks ground-plane AoE hazard telegraphs and eruptions for the 3 Otherworld Legends
## enemies: Asura (quake rings & golden sky lightning pillars), Dahana-Gharo (crimson lane beam
## & fire meteors), and Muno Wonda (abyssal water mortars & electric splash shockwaves).

var arena = null
var hazards: Array[Dictionary] = []


func _ready() -> void:
	z_index = -5


func clear_all() -> void:
	hazards.clear()
	queue_redraw()


func add_circle_blast(pos: Vector2, radius: float, telegraph_ticks: int, dmg: float, kind: String, col: Color, hits_air: bool = false) -> void:
	hazards.append({
		"shape": "circle",
		"pos": pos,
		"radius": radius,
		"warn": telegraph_ticks,
		"warn_max": maxi(1, telegraph_ticks),
		"active": 18 if kind == "pillar" else 14,
		"active_max": 18 if kind == "pillar" else 14,
		"dmg": dmg,
		"kind": kind,
		"col": col,
		"hits_air": hits_air,
		"fired": false,
	})


func add_lane_beam(origin: Vector2, dir_x: float, length: float, half_z: float, telegraph_ticks: int, dmg: float, col: Color) -> void:
	hazards.append({
		"shape": "beam",
		"pos": origin,
		"dir": 1.0 if dir_x >= 0.0 else -1.0,
		"length": length,
		"half_z": half_z,
		"warn": telegraph_ticks,
		"warn_max": maxi(1, telegraph_ticks),
		"active": 16,
		"active_max": 16,
		"dmg": dmg,
		"kind": "beam",
		"col": col,
		"hits_air": false,
		"fired": false,
	})


func step_hazards() -> void:
	var player = arena.player if arena != null else null
	for i in range(hazards.size() - 1, -1, -1):
		var h: Dictionary = hazards[i]
		var w: int = int(h["warn"])
		if w > 0:
			h["warn"] = w - 1
			if w - 1 == 0 and not bool(h["fired"]):
				h["fired"] = true
				_fire_hazard(h, player)
		else:
			h["active"] = int(h["active"]) - 1
			if int(h["active"]) <= 0:
				hazards.remove_at(i)
	queue_redraw()


func _fire_hazard(h: Dictionary, player) -> void:
	if arena == null:
		return
	var kind: String = str(h["kind"])
	var dmg: float = float(h["dmg"])
	var col: Color = h["col"]
	if kind in ["pillar", "quake"]:
		arena.trigger_shake(10.0, 12)
		if arena._backdrop != null and arena._backdrop.has_method("add_ground_crater"):
			arena._backdrop.add_ground_crater(h["pos"], minf(76.0, float(h["radius"]) * 0.65))
	elif kind == "beam":
		arena.trigger_shake(8.0, 10)
	else:
		arena.trigger_shake(6.0, 8)
	arena.trigger_flash(Color(col.r, col.g, col.b, 0.16), 4)

	if player == null or not is_instance_valid(player) or bool(player.dead):
		return
	if float(player.invuln_ticks) > 0.0:
		return
	if not bool(h["hits_air"]) and float(player.height) >= 90.0:
		return

	var ppos: Vector2 = player.global_position
	var hpos: Vector2 = h["pos"]
	var hit := false
	if str(h["shape"]) == "circle":
		var rad: float = float(h["radius"])
		var dx: float = absf(ppos.x - hpos.x)
		var dz: float = absf(ppos.y - hpos.y)
		if (dx * dx) / (rad * rad) + (dz * dz) / ((rad * 0.42) * (rad * 0.42)) <= 1.05:
			hit = true
	else:
		var dir_x: float = float(h["dir"])
		var fwd: float = (ppos.x - hpos.x) * dir_x
		var dz_b: float = absf(ppos.y - hpos.y)
		if fwd >= -20.0 and fwd <= float(h["length"]) and dz_b <= float(h["half_z"]):
			hit = true

	if hit:
		var push_d: float = signf(ppos.x - hpos.x)
		if push_d == 0.0:
			push_d = float(h.get("dir", 1.0))
		player.take_hit(dmg, push_d * 240.0, 180.0 if kind == "pillar" else 0.0, 0.06, 0.34, false)
		arena.spawn_callout(ppos + Vector2(0, -110), "-%d" % int(round(dmg)), col.lightened(0.28))


func _draw() -> void:
	for h in hazards:
		var col: Color = h["col"]
		var w: int = int(h["warn"])
		var hpos: Vector2 = h["pos"]
		if str(h["shape"]) == "circle":
			var rad: float = float(h["radius"])
			var ry: float = rad * 0.38
			if w > 0:
				var prog: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				_draw_ellipse(hpos, rad, ry, Color(1.0, 0.16, 0.16, 0.18 + 0.18 * prog), true)
				_draw_ellipse(hpos, rad * prog, ry * prog, Color(col.r, col.g, col.b, 0.30 + 0.25 * prog), true)
				_draw_ellipse(hpos, rad, ry, Color(1.0, 0.25, 0.22, 0.88), false, 2.5)
			else:
				var a: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				var kind: String = str(h["kind"])
				_draw_ellipse(hpos, rad * (1.25 - 0.25 * a), ry * (1.25 - 0.25 * a), Color(col.r, col.g, col.b, 0.48 * a), true)
				if kind == "pillar":
					var bw: float = rad * 0.82 * a
					draw_rect(Rect2(hpos.x - bw * 0.5, hpos.y - 680.0, bw, 680.0), Color(col.r, col.g, col.b, 0.72 * a))
					draw_rect(Rect2(hpos.x - bw * 0.22, hpos.y - 680.0, bw * 0.44, 680.0), Color(1.0, 0.98, 0.86, 0.92 * a))
				elif kind == "meteor":
					var bw_m: float = rad * 1.1 * a
					draw_rect(Rect2(hpos.x - bw_m * 0.5, hpos.y - 460.0, bw_m, 460.0), Color(1.0, 0.42, 0.12, 0.62 * a))
					_draw_ellipse(hpos, rad * 0.7, ry * 0.7, Color(1.0, 0.88, 0.35, 0.78 * a), true)
				elif kind == "water":
					# Rising blue splash spikes
					for k in range(-2, 3):
						var sx: float = hpos.x + float(k) * rad * 0.26
						var sh: float = (95.0 - absf(float(k)) * 16.0) * a
						draw_line(Vector2(sx, hpos.y), Vector2(sx + float(k) * 8.0, hpos.y - sh), Color(0.45, 0.88, 1.0, 0.85 * a), 8.0 * a)
				else:
					_draw_ellipse(hpos, rad * 1.15, ry * 1.15, Color(col.r, col.g, col.b, 0.65 * a), false, 4.0)
		else:
			var dir_x: float = float(h["dir"])
			var lng: float = float(h["length"])
			var hz: float = float(h["half_z"])
			var x0: float = hpos.x if dir_x >= 0.0 else hpos.x - lng
			var rect := Rect2(x0, hpos.y - hz, lng, hz * 2.0)
			if w > 0:
				var prog_b: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				draw_rect(rect, Color(1.0, 0.14, 0.18, 0.18 + 0.22 * prog_b))
				draw_line(Vector2(x0, hpos.y - hz), Vector2(x0 + lng, hpos.y - hz), Color(1.0, 0.32, 0.24, 0.85), 2.5)
				draw_line(Vector2(x0, hpos.y + hz), Vector2(x0 + lng, hpos.y + hz), Color(1.0, 0.32, 0.24, 0.85), 2.5)
			else:
				var ab: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				draw_rect(Rect2(x0, hpos.y - hz * 1.05 * ab, lng, hz * 2.1 * ab), Color(col.r, col.g, col.b, 0.78 * ab))
				draw_rect(Rect2(x0, hpos.y - hz * 0.42 * ab, lng, hz * 0.84 * ab), Color(1.0, 0.96, 0.72, 0.94 * ab))


func _draw_ellipse(c: Vector2, rx: float, ry: float, col: Color, filled: bool, width: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(c.x + cos(a) * rx, c.y + sin(a) * ry))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		draw_polyline(pts, col, width)


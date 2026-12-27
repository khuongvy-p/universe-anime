extends Node2D
class_name EnemyHazards
## Video-accurate ground-plane telegraphs & VFX for the 3 Otherworld Legends enemies:
## - Asura: quake boulder craters, flying-kick target ring, blazing gold sky pillars with star flare!
## - Dahana-Gharo: twin crimson laser beam, golden vortex spin ring, lotus fire meteor plumes!
## - Muno Wonda: widening red cone sound-waves, crackling blue lightning beam, water mortar geysers!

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
		"active": 20 if kind in ["pillar", "quake", "meteor"] else 16,
		"active_max": 20 if kind in ["pillar", "quake", "meteor"] else 16,
		"dmg": dmg,
		"kind": kind,
		"col": col,
		"hits_air": hits_air,
		"fired": false,
		"seed": randi() % 997,
	})


func add_lane_beam(origin: Vector2, dir_x: float, length: float, half_z: float, telegraph_ticks: int, dmg: float, col: Color, kind: String = "beam") -> void:
	hazards.append({
		"shape": "beam",
		"pos": origin,
		"dir": 1.0 if dir_x >= 0.0 else -1.0,
		"length": length,
		"half_z": half_z,
		"warn": telegraph_ticks,
		"warn_max": maxi(1, telegraph_ticks),
		"active": 18,
		"active_max": 18,
		"dmg": dmg,
		"kind": kind, # "beam" | "lightning" | "cone_wave"
		"col": col,
		"hits_air": false,
		"fired": false,
		"seed": randi() % 997,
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
		arena.trigger_shake(11.0, 12)
		if arena._backdrop != null and arena._backdrop.has_method("add_ground_crater"):
			arena._backdrop.add_ground_crater(h["pos"], minf(80.0, float(h["radius"]) * 0.7))
	elif kind in ["beam", "lightning"]:
		arena.trigger_shake(8.0, 10)
	elif kind == "meteor":
		arena.trigger_shake(9.0, 10)
	else:
		arena.trigger_shake(5.0, 7)
	arena.trigger_flash(Color(col.r, col.g, col.b, 0.14), 4)

	if dmg <= 0.0 or player == null or not is_instance_valid(player) or bool(player.dead):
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
		if (dx * dx) / (rad * rad) + (dz * dz) / ((rad * 0.44) * (rad * 0.44)) <= 1.05:
			hit = true
	else:
		var dir_x: float = float(h["dir"])
		var fwd: float = (ppos.x - hpos.x) * dir_x
		var dz_b: float = absf(ppos.y - hpos.y)
		var eff_hz: float = float(h["half_z"]) + (maxf(0.0, fwd) * 0.16 if kind == "cone_wave" else 0.0)
		if fwd >= -20.0 and fwd <= float(h["length"]) and dz_b <= eff_hz:
			hit = true

	if hit:
		var push_d: float = signf(ppos.x - hpos.x)
		if push_d == 0.0:
			push_d = float(h.get("dir", 1.0))
		player.take_hit(dmg, push_d, 240.0, 185.0 if kind in ["pillar", "quake"] else 0.0, 0.34, 0.06)
		arena.spawn_callout(ppos + Vector2(0, -110), "-%d" % int(round(dmg)), col.lightened(0.28))


func _draw() -> void:
	var now_t: float = Time.get_ticks_msec() * 0.015
	for h in hazards:
		var col: Color = h["col"]
		var w: int = int(h["warn"])
		var hpos: Vector2 = h["pos"]
		var seed_v: int = int(h.get("seed", 1))
		if str(h["shape"]) == "circle":
			var rad: float = float(h["radius"])
			var ry: float = rad * 0.38
			var kind: String = str(h["kind"])
			if w > 0:
				var prog: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				_draw_ellipse(hpos, rad, ry, Color(1.0, 0.14, 0.16, 0.18 + 0.18 * prog), true)
				_draw_ellipse(hpos, rad * prog, ry * prog, Color(col.r, col.g, col.b, 0.28 + 0.25 * prog), true)
				_draw_ellipse(hpos, rad, ry, Color(1.0, 0.24, 0.22, 0.90), false, 2.5)
				if kind == "pillar":
					# Crosshair target ticks like Asura Realm.mp4!
					draw_line(Vector2(hpos.x - rad * 0.9, hpos.y), Vector2(hpos.x + rad * 0.9, hpos.y), Color(1.0, 0.85, 0.35, 0.55), 1.5)
					draw_line(Vector2(hpos.x, hpos.y - ry * 0.9), Vector2(hpos.x, hpos.y + ry * 0.9), Color(1.0, 0.85, 0.35, 0.55), 1.5)
			else:
				var a: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				_draw_ellipse(hpos, rad * (1.22 - 0.22 * a), ry * (1.22 - 0.22 * a), Color(col.r, col.g, col.b, 0.44 * a), true)
				if kind == "pillar":
					# Tall flaming-gold sky pillar + sharp white cross star flare at base (matches Asura 182.6s!)
					var bw: float = rad * 0.85 * (0.45 + 0.55 * a)
					draw_rect(Rect2(hpos.x - bw * 0.55, hpos.y - 720.0, bw * 1.1, 720.0), Color(1.0, 0.45, 0.08, 0.65 * a))
					draw_rect(Rect2(hpos.x - bw * 0.36, hpos.y - 720.0, bw * 0.72, 720.0), Color(1.0, 0.86, 0.22, 0.86 * a))
					draw_rect(Rect2(hpos.x - bw * 0.16, hpos.y - 720.0, bw * 0.32, 720.0), Color(1.0, 1.0, 0.94, 0.98 * a))
					draw_line(Vector2(hpos.x - rad * 1.35 * a, hpos.y), Vector2(hpos.x + rad * 1.35 * a, hpos.y), Color(1.0, 0.98, 0.88, 0.95 * a), 4.0)
				elif kind == "quake":
					# Shattered grey stone boulders erupting radially (matches Asura 58.8s / 121.5s!)
					_draw_ellipse(hpos, rad * 1.05, ry * 1.05, Color(0.18, 0.16, 0.20, 0.78 * a), false, 3.0)
					for b_i in 6:
						var ba: float = float(b_i) * (TAU / 6.0) + float(seed_v % 5) * 0.2
						var lift: float = (1.0 - a) * 48.0 + 18.0
						var bp := Vector2(hpos.x + cos(ba) * rad * (0.35 + (1.0 - a) * 0.55), hpos.y + sin(ba) * ry * 0.65 - lift * (0.5 + 0.5 * a))
						var sz: float = 12.0 + float((b_i + seed_v) % 3) * 5.0
						draw_colored_polygon(PackedVector2Array([
							bp + Vector2(-sz * 0.6, sz * 0.4), bp + Vector2(-sz * 0.2, -sz * 0.7),
							bp + Vector2(sz * 0.7, -sz * 0.3), bp + Vector2(sz * 0.5, sz * 0.5)
						]), Color(0.36, 0.34, 0.40, 0.95 * a))
						draw_line(bp + Vector2(-sz * 0.2, -sz * 0.7), bp + Vector2(sz * 0.7, -sz * 0.3), Color(0.75, 0.72, 0.80, 0.85 * a), 1.8)
				elif kind == "meteor":
					# Blazing tapered flame tongues + glowing base core (matches Dahana 48.5s / 51.5s!)
					var bw_m: float = rad * 1.05 * a
					_draw_ellipse(hpos, rad * 0.95, ry * 0.95, Color(0.22, 0.06, 0.02, 0.65 * a), true)
					draw_rect(Rect2(hpos.x - bw_m * 0.28, hpos.y - 460.0 * a, bw_m * 0.56, 460.0 * a), Color(1.0, 0.34, 0.06, 0.42 * a))
					for f_i in 7:
						var off_f: float = float(f_i - 3) * rad * 0.21
						var fx: float = hpos.x + off_f
						var fh: float = (135.0 - absf(float(f_i - 3)) * 19.0 + sin(now_t * 2.1 + float(f_i)) * 14.0) * (0.45 + 0.65 * a)
						var fw: float = rad * 0.22 * a
						draw_colored_polygon(PackedVector2Array([
							Vector2(fx - fw, hpos.y), Vector2(fx - fw * 0.35, hpos.y - fh * 0.62),
							Vector2(fx + sin(now_t + float(f_i)) * 6.0, hpos.y - fh),
							Vector2(fx + fw * 0.4, hpos.y - fh * 0.55), Vector2(fx + fw, hpos.y),
						]), Color(1.0, 0.36 + (0.28 if f_i % 2 == 0 else 0.0), 0.06, 0.85 * a))
						draw_colored_polygon(PackedVector2Array([
							Vector2(fx - fw * 0.5, hpos.y), Vector2(fx, hpos.y - fh * 0.68), Vector2(fx + fw * 0.5, hpos.y),
						]), Color(1.0, 0.92, 0.42, 0.90 * a))
				elif kind == "vortex":
					# Golden swirling fire dance halo (matches Dahana 78.4s!)
					for ri in 3:
						var sc_r: float = 1.18 - float(ri) * 0.22
						_draw_ellipse(hpos, rad * sc_r, ry * sc_r, Color(1.0, 0.46 + float(ri) * 0.20, 0.14, (0.82 - float(ri) * 0.14) * a), false, (6.5 - float(ri) * 1.5) * a)
					for arm in 4:
						var ba: float = now_t * 0.9 + TAU * float(arm) / 4.0
						var spts := PackedVector2Array()
						for s in 10:
							var u: float = float(s) / 9.0
							var ang: float = ba + u * 1.5
							spts.append(Vector2(hpos.x + cos(ang) * rad * (0.45 + 0.72 * u), hpos.y + sin(ang) * ry * (0.45 + 0.72 * u) - u * 44.0 * a))
						draw_polyline(spts, Color(1.0, 0.86, 0.32, 0.82 * a), 4.2 * a)
				elif kind == "water":
					# Tapered jagged splash triangles + concentric puddle ripples + droplets (matches Muno 69.5s / 73.5s!)
					_draw_ellipse(hpos, rad * 1.05, ry * 1.05, Color(0.10, 0.42, 0.88, 0.48 * a), true)
					_draw_ellipse(hpos, rad * (1.28 - 0.28 * a), ry * (1.28 - 0.28 * a), Color(0.52, 0.92, 1.0, 0.72 * a), false, 2.5)
					for k in range(-2, 3):
						var sx: float = hpos.x + float(k) * rad * 0.26
						var sh: float = (118.0 - absf(float(k)) * 18.0) * (0.45 + 0.65 * a)
						var sw_b: float = 15.0 * a
						var tip_x: float = sx + float(k) * 14.0
						draw_colored_polygon(PackedVector2Array([
							Vector2(sx - sw_b, hpos.y), Vector2(tip_x, hpos.y - sh), Vector2(sx + sw_b, hpos.y),
						]), Color(0.18, 0.68, 1.0, 0.86 * a))
						draw_colored_polygon(PackedVector2Array([
							Vector2(sx - sw_b * 0.45, hpos.y), Vector2(tip_x, hpos.y - sh * 0.82), Vector2(sx + sw_b * 0.45, hpos.y),
						]), Color(0.84, 0.97, 1.0, 0.88 * a))
						draw_circle(Vector2(tip_x + float(k) * 6.0, hpos.y - sh - 10.0 * (1.0 - a)), 4.5 * a, Color(0.88, 0.98, 1.0, 0.85 * a))
				else:
					_draw_ellipse(hpos, rad * 1.15, ry * 1.15, Color(col.r, col.g, col.b, 0.68 * a), false, 4.0)
		else:
			var dir_x: float = float(h["dir"])
			var lng: float = float(h["length"])
			var hz: float = float(h["half_z"])
			var kind_b: String = str(h["kind"])
			var x0: float = hpos.x if dir_x >= 0.0 else hpos.x - lng
			var rect := Rect2(x0, hpos.y - hz, lng, hz * 2.0)
			if w > 0:
				var prog_b: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				draw_rect(rect, Color(1.0, 0.14, 0.18, 0.18 + 0.22 * prog_b))
				draw_line(Vector2(x0, hpos.y - hz), Vector2(x0 + lng, hpos.y - hz), Color(1.0, 0.30, 0.22, 0.88), 2.5)
				draw_line(Vector2(x0, hpos.y + hz), Vector2(x0 + lng, hpos.y + hz), Color(1.0, 0.30, 0.22, 0.88), 2.5)
			else:
				var ab: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				if kind_b == "cone_wave":
					# Smooth curved widening crimson crescent shockwaves (matches Muno 31.6s / 42.0s / 132.8s!)
					for wave_i in 5:
						var prog_w: float = clampf((1.0 - ab) * 1.15 + float(wave_i) * 0.18 - 0.10, 0.0, 1.0)
						var wx: float = hpos.x + dir_x * lerpf(42.0, lng, prog_w)
						var spread: float = lerpf(24.0, hz * 1.68, prog_w)
						var curve_d: float = lerpf(18.0, 48.0, prog_w)
						var arc := PackedVector2Array()
						for s in 17:
							var u: float = (float(s) / 16.0) * 2.0 - 1.0
							arc.append(Vector2(wx - dir_x * (u * u) * curve_d, hpos.y + u * spread - 46.0))
						var w_alpha: float = (1.0 - prog_w * 0.40) * ab
						draw_polyline(arc, Color(1.0, 0.14, 0.24, w_alpha * 0.42), 13.0 * ab)
						draw_polyline(arc, Color(1.0, 0.28, 0.36, w_alpha * 0.94), 5.0 * ab)
				elif kind_b == "lightning":
					# Irregular jagged electric arcs + glowing origin plasma orb (matches Muno 32.5s / 42.9s!)
					draw_circle(Vector2(hpos.x, hpos.y - 68.0), 28.0 * ab, Color(0.28, 0.78, 1.0, 0.58 * ab))
					draw_circle(Vector2(hpos.x, hpos.y - 68.0), 14.0 * ab, Color(0.95, 1.0, 1.0, 0.95 * ab))
					var l_rng := RandomNumberGenerator.new()
					l_rng.seed = seed_v * 37 + int(floor(now_t * 2.0))
					for bolt_i in 3:
						var pts := PackedVector2Array()
						var segs := 18
						for s in segs + 1:
							var u: float = float(s) / float(segs)
							var lx: float = hpos.x + dir_x * lng * u
							var amp: float = (0.0 if s == 0 else (hz * 0.85 if bolt_i == 0 else hz * 0.55))
							var jitter: float = l_rng.randf_range(-amp, amp)
							pts.append(Vector2(lx, hpos.y - 68.0 + jitter))
						draw_polyline(pts, Color(0.20, 0.72, 1.0, 0.52 * ab), (11.0 if bolt_i == 0 else 6.0) * ab)
						draw_polyline(pts, Color(0.92, 0.99, 1.0, 0.96 * ab), (3.4 if bolt_i == 0 else 2.0) * ab)
				else:
					# Blazing fiery beam with palm muzzle flare & tapered ember streaks (matches Dahana 58.3s / 60.5s!)
					var cy_b: float = hpos.y - 54.0
					var end_x: float = hpos.x + dir_x * lng
					draw_circle(Vector2(hpos.x, cy_b), hz * 0.95 * ab, Color(1.0, 0.42, 0.08, 0.65 * ab))
					draw_circle(Vector2(hpos.x, cy_b), hz * 0.50 * ab, Color(1.0, 0.96, 0.68, 0.95 * ab))
					draw_rect(Rect2(x0, cy_b - hz * 0.92 * ab, lng, hz * 1.84 * ab), Color(1.0, 0.24, 0.06, 0.34 * ab))
					draw_colored_polygon(PackedVector2Array([
						Vector2(hpos.x, cy_b - hz * 0.68 * ab), Vector2(end_x, cy_b - hz * 0.32 * ab),
						Vector2(end_x + dir_x * 26.0, cy_b),
						Vector2(end_x, cy_b + hz * 0.32 * ab), Vector2(hpos.x, cy_b + hz * 0.68 * ab),
					]), Color(1.0, 0.38, 0.10, 0.86 * ab))
					draw_colored_polygon(PackedVector2Array([
						Vector2(hpos.x, cy_b - hz * 0.28 * ab), Vector2(end_x, cy_b - hz * 0.10 * ab),
						Vector2(end_x + dir_x * 16.0, cy_b),
						Vector2(end_x, cy_b + hz * 0.10 * ab), Vector2(hpos.x, cy_b + hz * 0.28 * ab),
					]), Color(1.0, 0.96, 0.64, 0.96 * ab))
					for sp_i in 6:
						var ux: float = fposmod(now_t * 0.35 + float(sp_i) * 0.19, 1.0)
						var sx_b: float = lerpf(hpos.x, end_x, ux)
						var sy_b: float = cy_b + sin(float(sp_i) * 3.7 + now_t) * hz * 0.65
						draw_line(Vector2(sx_b, sy_b), Vector2(sx_b - dir_x * 28.0, sy_b), Color(1.0, 0.88, 0.32, 0.82 * ab), 2.5)


func _draw_ellipse(c: Vector2, rx: float, ry: float, col: Color, filled: bool, width: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(c.x + cos(a) * rx, c.y + sin(a) * ry))
	if filled:
		draw_colored_polygon(pts, col)
	else:
		draw_polyline(pts, col, width)

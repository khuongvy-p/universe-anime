extends Node2D
class_name EnemyHazards
## Video-accurate ground-plane telegraphs (z=-5) & additive blazing active VFX (global z=15)
## for the 3 Otherworld Legends bosses:
## - Asura: diagonal flame-lightning laser, quake boulder craters, flying-kick target ring, blazing gold crosshair sky pillars!
## - Dahana-Gharo: zig-zag angled crimson carpet + streaking comet firebolts, lotus fire meteor plumes, golden vortex spin ring, billowing flame nova!
## - Muno Wonda: widening red cone sound-waves, crackling blue lightning beam, scattered water mortar geysers, giant crimson crosshair ring burst!

var arena = null
var hazards: Array[Dictionary] = []
var _fg_fx: Node2D = null


class ActiveFxOverlay extends Node2D:
	var owner_hz = null

	func _draw() -> void:
		if owner_hz != null:
			owner_hz._draw_fg_active(self)


func _ready() -> void:
	z_index = -5
	_fg_fx = ActiveFxOverlay.new()
	_fg_fx.owner_hz = self
	_fg_fx.z_as_relative = false
	_fg_fx.z_index = 15
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fg_fx.material = mat
	add_child(_fg_fx)


func clear_all() -> void:
	hazards.clear()
	queue_redraw()
	if _fg_fx != null:
		_fg_fx.queue_redraw()


func add_circle_blast(pos: Vector2, radius: float, telegraph_ticks: int, dmg: float, kind: String, col: Color, hits_air: bool = false) -> void:
	var act_t: int = 24 if kind in ["flame_nova", "crosshair_ring"] else (20 if kind in ["pillar", "quake", "meteor"] else 16)
	hazards.append({
		"shape": "circle",
		"pos": pos,
		"radius": radius,
		"warn": telegraph_ticks,
		"warn_max": maxi(1, telegraph_ticks),
		"active": act_t,
		"active_max": act_t,
		"dmg": dmg,
		"kind": kind, # "pillar" | "quake" | "meteor" | "vortex" | "water" | "crosshair_ring" | "flame_nova"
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


func add_angled_bolt_line(p0: Vector2, p1: Vector2, telegraph_ticks: int, dmg: float, col: Color, kind: String = "firebolt", width_half: float = 28.0) -> void:
	var act_t: int = 22 if kind == "firebolt" else 18
	hazards.append({
		"shape": "line_bolt",
		"pos": p0,
		"p1": p1,
		"width_half": width_half,
		"warn": telegraph_ticks,
		"warn_max": maxi(1, telegraph_ticks),
		"active": act_t,
		"active_max": act_t,
		"dmg": dmg,
		"kind": kind, # "firebolt" | "diag_lightning"
		"col": col,
		"hits_air": false,
		"fired": false,
		"hit_done": false,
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
			if str(h["shape"]) == "line_bolt" and str(h["kind"]) == "firebolt" and not bool(h.get("hit_done", false)):
				_check_firebolt_sweep(h, player)
			h["active"] = int(h["active"]) - 1
			if int(h["active"]) <= 0:
				hazards.remove_at(i)
	queue_redraw()
	if _fg_fx != null:
		_fg_fx.queue_redraw()


func _dist_to_segment(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.001:
		return pt.distance_to(a)
	var t: float = clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)


func _check_firebolt_sweep(h: Dictionary, player) -> void:
	if arena == null or player == null or not is_instance_valid(player) or bool(player.dead):
		return
	var dmg: float = float(h["dmg"])
	if dmg <= 0.0 or float(player.invuln_ticks) > 0.0 or float(player.height) >= 90.0:
		return
	var p0: Vector2 = h["pos"]
	var p1: Vector2 = h["p1"]
	var prog: float = clampf(1.0 - float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
	var head: Vector2 = p0.lerp(p1, prog)
	var tail: Vector2 = p0.lerp(p1, maxf(0.0, prog - 0.24))
	var ppos: Vector2 = player.global_position
	var wh: float = float(h.get("width_half", 28.0))
	if _dist_to_segment(ppos, tail, head) <= wh:
		h["hit_done"] = true
		var col: Color = h["col"]
		var push_d: float = signf(p1.x - p0.x)
		if push_d == 0.0:
			push_d = signf(ppos.x - head.x)
		if push_d == 0.0:
			push_d = 1.0
		player.take_hit(dmg, push_d, 250.0, 0.0, 0.34, 0.06)
		arena.spawn_callout(ppos + Vector2(0, -110), "-%d" % int(round(dmg)), col.lightened(0.28))


func _fire_hazard(h: Dictionary, player) -> void:
	if arena == null:
		return
	var shape: String = str(h["shape"])
	var kind: String = str(h["kind"])
	var dmg: float = float(h["dmg"])
	var col: Color = h["col"]
	if kind in ["pillar", "quake", "flame_nova", "crosshair_ring"]:
		arena.trigger_shake(11.0, 12)
		if kind in ["pillar", "quake"] and arena._backdrop != null and arena._backdrop.has_method("add_ground_crater"):
			arena._backdrop.add_ground_crater(h["pos"], minf(80.0, float(h["radius"]) * 0.7))
	elif kind in ["beam", "lightning", "diag_lightning"]:
		arena.trigger_shake(8.5, 10)
	elif kind == "meteor":
		arena.trigger_shake(9.0, 10)
	elif kind == "firebolt":
		arena.trigger_shake(4.0, 5)
	else:
		arena.trigger_shake(5.0, 7)
	arena.trigger_flash(Color(col.r, col.g, col.b, 0.14 if kind != "firebolt" else 0.07), 4)

	if shape == "line_bolt" and kind == "firebolt":
		return

	if dmg <= 0.0 or player == null or not is_instance_valid(player) or bool(player.dead):
		return
	if float(player.invuln_ticks) > 0.0:
		return
	if not bool(h["hits_air"]) and float(player.height) >= 90.0:
		return

	var ppos: Vector2 = player.global_position
	var hpos: Vector2 = h["pos"]
	var hit := false
	if shape == "circle":
		var rad: float = float(h["radius"])
		var dx: float = absf(ppos.x - hpos.x)
		var dz: float = absf(ppos.y - hpos.y)
		var ry_fac: float = 0.48 if kind in ["crosshair_ring", "flame_nova"] else 0.44
		if (dx * dx) / (rad * rad) + (dz * dz) / ((rad * ry_fac) * (rad * ry_fac)) <= 1.05:
			hit = true
	elif shape == "line_bolt":
		var p1: Vector2 = h["p1"]
		if _dist_to_segment(ppos, hpos, p1) <= float(h.get("width_half", 30.0)):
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
		var launch_y: float = 210.0 if kind in ["pillar", "quake", "flame_nova", "crosshair_ring"] else 0.0
		player.take_hit(dmg, push_d, 260.0 if kind in ["flame_nova", "crosshair_ring"] else 240.0, launch_y, 0.34, 0.06)
		arena.spawn_callout(ppos + Vector2(0, -110), "-%d" % int(round(dmg)), col.lightened(0.28))


# --- GROUND LAYER (z = -5): telegraphs, scorched bases, boulders, water ripples ---
func _draw() -> void:
	var now_t: float = Time.get_ticks_msec() * 0.015
	for h in hazards:
		var col: Color = h["col"]
		var w: int = int(h["warn"])
		var hpos: Vector2 = h["pos"]
		var seed_v: int = int(h.get("seed", 1))
		var shape: String = str(h["shape"])
		if shape == "circle":
			var rad: float = float(h["radius"])
			var ry: float = rad * 0.38
			var kind: String = str(h["kind"])
			if w > 0:
				var prog: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				_draw_ellipse(self, hpos, rad, ry, Color(1.0, 0.14, 0.16, 0.17 + 0.18 * prog), true)
				_draw_ellipse(self, hpos, rad * prog, ry * prog, Color(col.r, col.g, col.b, 0.25 + 0.26 * prog), true)
				_draw_ellipse(self, hpos, rad, ry, Color(1.0, 0.24, 0.22, 0.94), false, 3.6 if kind in ["crosshair_ring", "flame_nova"] else 2.5)
				if kind == "pillar":
					draw_line(Vector2(hpos.x - rad * 0.9, hpos.y), Vector2(hpos.x + rad * 0.9, hpos.y), Color(1.0, 0.85, 0.35, 0.55), 1.5)
					draw_line(Vector2(hpos.x, hpos.y - ry * 0.9), Vector2(hpos.x, hpos.y + ry * 0.9), Color(1.0, 0.85, 0.35, 0.55), 1.5)
				elif kind == "crosshair_ring":
					var tick_c := Color(1.0, 0.14, 0.16, 0.98)
					draw_line(Vector2(hpos.x - rad * 1.12, hpos.y), Vector2(hpos.x - rad * 0.72, hpos.y), tick_c, 6.0)
					draw_line(Vector2(hpos.x + rad * 1.12, hpos.y), Vector2(hpos.x + rad * 0.72, hpos.y), tick_c, 6.0)
					draw_line(Vector2(hpos.x, hpos.y - ry * 1.18), Vector2(hpos.x, hpos.y - ry * 0.70), tick_c, 6.0)
					draw_line(Vector2(hpos.x, hpos.y + ry * 1.18), Vector2(hpos.x, hpos.y + ry * 0.70), tick_c, 6.0)
					_draw_ellipse(self, hpos, rad * 0.96, ry * 0.96, Color(1.0, 0.12, 0.14, 0.95), false, 4.5)
				elif kind == "flame_nova":
					_draw_ellipse(self, hpos, rad * (0.45 + 0.55 * prog), ry * (0.45 + 0.55 * prog), Color(1.0, 0.50, 0.14, 0.82), false, 4.0)
			else:
				var a: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				_draw_ellipse(self, hpos, rad * (1.22 - 0.22 * a), ry * (1.22 - 0.22 * a), Color(col.r, col.g, col.b, 0.34 * a), true)
				if kind == "quake":
					_draw_ellipse(self, hpos, rad * 1.05, ry * 1.05, Color(0.18, 0.16, 0.20, 0.78 * a), false, 3.0)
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
					_draw_ellipse(self, hpos, rad * 0.95, ry * 0.95, Color(0.22, 0.06, 0.02, 0.65 * a), true)
				elif kind == "flame_nova":
					_draw_ellipse(self, hpos, rad * (1.18 - 0.18 * a), ry * (1.18 - 0.18 * a), Color(0.45, 0.06, 0.02, 0.55 * a), true)
				elif kind == "crosshair_ring":
					_draw_ellipse(self, hpos, rad * (1.14 - 0.14 * a), ry * (1.14 - 0.14 * a), Color(0.08, 0.28, 0.52, 0.48 * a), true)
				elif kind == "water":
					_draw_ellipse(self, hpos, rad * 1.05, ry * 1.05, Color(0.10, 0.42, 0.88, 0.48 * a), true)
					_draw_ellipse(self, hpos, rad * (1.28 - 0.28 * a), ry * (1.28 - 0.28 * a), Color(0.52, 0.92, 1.0, 0.72 * a), false, 2.5)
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
				elif kind == "vortex":
					for ri in 3:
						var sc_r: float = 1.18 - float(ri) * 0.22
						_draw_ellipse(self, hpos, rad * sc_r, ry * sc_r, Color(1.0, 0.46 + float(ri) * 0.20, 0.14, (0.82 - float(ri) * 0.14) * a), false, (6.5 - float(ri) * 1.5) * a)
					for arm in 4:
						var ba: float = now_t * 0.9 + TAU * float(arm) / 4.0
						var spts := PackedVector2Array()
						for s in 10:
							var u: float = float(s) / 9.0
							var ang: float = ba + u * 1.5
							spts.append(Vector2(hpos.x + cos(ang) * rad * (0.45 + 0.72 * u), hpos.y + sin(ang) * ry * (0.45 + 0.72 * u) - u * 44.0 * a))
						draw_polyline(spts, Color(1.0, 0.86, 0.32, 0.82 * a), 4.2 * a)
		elif shape == "line_bolt":
			var p1: Vector2 = h["p1"]
			var dir_v: Vector2 = (p1 - hpos).normalized()
			var perp := Vector2(-dir_v.y, dir_v.x)
			var wh_l: float = float(h.get("width_half", 28.0))
			var kind_l: String = str(h["kind"])
			if w > 0:
				var prog_l: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				if kind_l == "firebolt":
					var hw: float = wh_l * 0.82
					draw_colored_polygon(PackedVector2Array([
						hpos + perp * hw, p1 + perp * hw, p1 - perp * hw, hpos - perp * hw
					]), Color(1.0, 0.12, 0.16, 0.16 + 0.24 * prog_l))
					draw_line(hpos + perp * hw, p1 + perp * hw, Color(1.0, 0.24, 0.20, 0.88), 2.2)
					draw_line(hpos - perp * hw, p1 - perp * hw, Color(1.0, 0.24, 0.20, 0.88), 2.2)
					draw_line(hpos, hpos.lerp(p1, prog_l), Color(1.0, 0.44, 0.18, 0.58), 6.5)
				else:
					draw_line(hpos, p1, Color(1.0, 0.12, 0.18, 0.34 + 0.55 * prog_l), 8.5 * prog_l + 3.0)
					draw_line(hpos, p1, Color(1.0, 0.38, 0.38, 0.96), 2.4)
					draw_circle(hpos + Vector2(0.0, -52.0), 10.0 + 10.0 * prog_l, Color(1.0, 0.32, 0.20, 0.65 * prog_l))
			elif kind_l == "firebolt":
				var al_g: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				draw_line(hpos, p1, Color(1.0, 0.14, 0.16, 0.20 * al_g), wh_l * 0.92)
		else:
			var dir_x: float = float(h["dir"])
			var lng: float = float(h["length"])
			var hz: float = float(h["half_z"])
			var x0: float = hpos.x if dir_x >= 0.0 else hpos.x - lng
			var rect := Rect2(x0, hpos.y - hz, lng, hz * 2.0)
			if w > 0:
				var prog_b: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				draw_rect(rect, Color(1.0, 0.14, 0.18, 0.18 + 0.22 * prog_b))
				draw_line(Vector2(x0, hpos.y - hz), Vector2(x0 + lng, hpos.y - hz), Color(1.0, 0.30, 0.22, 0.88), 2.5)
				draw_line(Vector2(x0, hpos.y + hz), Vector2(x0 + lng, hpos.y + hz), Color(1.0, 0.30, 0.22, 0.88), 2.5)


# --- ADDITIVE FOREGROUND VFX (global z = 15): bright energy ABOVE fighters' chests! ---
func _draw_fg_active(ci: CanvasItem) -> void:
	var now_t: float = Time.get_ticks_msec() * 0.015
	for h in hazards:
		if int(h["warn"]) > 0:
			continue
		var a: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
		var glow_a: float = clampf(a * 1.45, 0.0, 1.0)
		var hpos: Vector2 = h["pos"]
		var seed_v: int = int(h.get("seed", 1))
		var shape: String = str(h["shape"])
		if shape == "circle":
			var rad: float = float(h["radius"])
			var ry: float = rad * 0.38
			var kind: String = str(h["kind"])
			if kind == "pillar":
				var bw: float = rad * 0.90 * (0.45 + 0.55 * a)
				ci.draw_rect(Rect2(hpos.x - bw * 0.62, hpos.y - 720.0, bw * 1.24, 720.0), Color(1.0, 0.42, 0.06, 0.55 * glow_a))
				ci.draw_rect(Rect2(hpos.x - bw * 0.36, hpos.y - 720.0, bw * 0.72, 720.0), Color(1.0, 0.86, 0.22, 0.82 * glow_a))
				ci.draw_rect(Rect2(hpos.x - bw * 0.16, hpos.y - 720.0, bw * 0.32, 720.0), Color(1.0, 1.0, 0.94, 0.96 * glow_a))
				# Crisp white-gold star flare at impact base (matches Asura 182.6s!)
				ci.draw_circle(hpos, rad * 0.55 * glow_a, Color(1.0, 0.72, 0.22, 0.60 * glow_a))
				ci.draw_line(Vector2(hpos.x - rad * 1.48 * glow_a, hpos.y), Vector2(hpos.x + rad * 1.48 * glow_a, hpos.y), Color(1.0, 0.98, 0.86, 0.96 * glow_a), 5.0)
				ci.draw_line(Vector2(hpos.x, hpos.y - 54.0 * glow_a), Vector2(hpos.x, hpos.y + 42.0 * glow_a), Color(1.0, 0.98, 0.86, 0.92 * glow_a), 4.0)
			elif kind == "meteor":
				var bw_m: float = rad * 1.05 * a
				ci.draw_rect(Rect2(hpos.x - bw_m * 0.28, hpos.y - 460.0 * a, bw_m * 0.56, 460.0 * a), Color(1.0, 0.34, 0.06, 0.42 * glow_a))
				for f_i in 7:
					var off_f: float = float(f_i - 3) * rad * 0.21
					var fx: float = hpos.x + off_f
					var fh: float = (138.0 - absf(float(f_i - 3)) * 18.0 + sin(now_t * 2.1 + float(f_i)) * 14.0) * (0.45 + 0.65 * a)
					var fw: float = rad * 0.24 * a
					ci.draw_colored_polygon(PackedVector2Array([
						Vector2(fx - fw, hpos.y), Vector2(fx - fw * 0.35, hpos.y - fh * 0.62),
						Vector2(fx + sin(now_t + float(f_i)) * 6.0, hpos.y - fh),
						Vector2(fx + fw * 0.4, hpos.y - fh * 0.55), Vector2(fx + fw, hpos.y),
					]), Color(1.0, 0.36 + (0.28 if f_i % 2 == 0 else 0.0), 0.06, 0.85 * glow_a))
					ci.draw_colored_polygon(PackedVector2Array([
						Vector2(fx - fw * 0.5, hpos.y), Vector2(fx, hpos.y - fh * 0.68), Vector2(fx + fw * 0.5, hpos.y),
					]), Color(1.0, 0.92, 0.42, 0.92 * glow_a))
			elif kind == "flame_nova":
				# Layered swirling billowing crimson-gold flame ring wave (matches Dahana 82.6s–83.2s!)
				var prog_n: float = 1.0 - a
				var cur_rx: float = rad * (0.58 + 0.62 * prog_n)
				var cur_ry: float = ry * (0.58 + 0.62 * prog_n)
				_draw_ellipse(ci, hpos, cur_rx, cur_ry, Color(1.0, 0.16, 0.06, 0.72 * glow_a), false, 26.0 * (0.45 + 0.55 * a))
				_draw_ellipse(ci, hpos, cur_rx * 0.94, cur_ry * 0.94, Color(1.0, 0.52, 0.10, 0.86 * glow_a), false, 14.0 * (0.45 + 0.55 * a))
				_draw_ellipse(ci, hpos, cur_rx * 0.88, cur_ry * 0.88, Color(1.0, 0.92, 0.44, 0.92 * glow_a), false, 5.5 * (0.45 + 0.55 * a))
				# Sweeping curved fire ribbons spiraling upward off the ring
				for rb in 6:
					var ba_n: float = now_t * 0.75 + TAU * float(rb) / 6.0
					var arc_n := PackedVector2Array()
					for s_n in 11:
						var u_n: float = float(s_n) / 10.0
						var ang_n: float = ba_n + u_n * 1.15
						arc_n.append(Vector2(hpos.x + cos(ang_n) * cur_rx * (0.86 + 0.16 * u_n), hpos.y + sin(ang_n) * cur_ry * (0.86 + 0.16 * u_n) - u_n * 74.0 * a))
					ci.draw_polyline(arc_n, Color(1.0, 0.28, 0.06, 0.78 * glow_a), 16.0 * (0.5 + 0.5 * a))
					ci.draw_polyline(arc_n, Color(1.0, 0.86, 0.28, 0.90 * glow_a), 6.0 * (0.5 + 0.5 * a))
			elif kind == "crosshair_ring":
				# Blazing cyan-white chest plasma orb + bold radial lightning arcs (matches Muno 34.32s / 72.54s!)
				var orb_c := Vector2(hpos.x, hpos.y - 60.0)
				_draw_ellipse(ci, hpos, rad * (1.16 - 0.16 * a), ry * (1.16 - 0.16 * a), Color(0.22, 0.78, 1.0, 0.78 * glow_a), false, 16.0 * a)
				_draw_ellipse(ci, hpos, rad * (1.06 - 0.10 * a), ry * (1.06 - 0.10 * a), Color(0.84, 0.98, 1.0, 0.92 * glow_a), false, 5.0 * a)
				ci.draw_circle(orb_c, 64.0 * glow_a, Color(0.18, 0.68, 1.0, 0.55 * glow_a))
				ci.draw_circle(orb_c, 34.0 * glow_a, Color(0.55, 0.92, 1.0, 0.82 * glow_a))
				ci.draw_circle(orb_c, 18.0 * glow_a, Color(0.96, 1.0, 1.0, 1.0 * glow_a))
				var c_rng := RandomNumberGenerator.new()
				c_rng.seed = seed_v * 53 + int(floor(now_t * 2.5))
				for ray_i in 8:
					var ra: float = TAU * float(ray_i) / 8.0 + float(seed_v % 3) * 0.18
					var pts_c := PackedVector2Array()
					for s_i in 7:
						var u_c: float = float(s_i) / 6.0
						var px_c: float = lerpf(orb_c.x, hpos.x + cos(ra) * rad * 1.08, u_c) + c_rng.randf_range(-16.0, 16.0) * (1.0 - absf(u_c - 0.5))
						var py_c: float = lerpf(orb_c.y, hpos.y + sin(ra) * ry * 1.08, u_c) + c_rng.randf_range(-14.0, 14.0) * (1.0 - absf(u_c - 0.5))
						pts_c.append(Vector2(px_c, py_c))
					ci.draw_polyline(pts_c, Color(0.20, 0.78, 1.0, 0.82 * glow_a), 14.0 * (0.45 + 0.55 * a))
					ci.draw_polyline(pts_c, Color(0.94, 1.0, 1.0, 1.0 * glow_a), 4.8 * (0.45 + 0.55 * a))
		elif shape == "line_bolt":
			var p1: Vector2 = h["p1"]
			var dir_v: Vector2 = (p1 - hpos).normalized()
			var perp := Vector2(-dir_v.y, dir_v.x)
			var kind_l: String = str(h["kind"])
			if kind_l == "firebolt":
				# Tapered blazing comet fireball streaking down the red carpet! (matches Dahana 57.5s / 59.0s / 60.5s!)
				var prog_f: float = 1.0 - a
				var head_p: Vector2 = hpos.lerp(p1, prog_f) + Vector2(0.0, -48.0)
				var tail_p: Vector2 = hpos.lerp(p1, maxf(0.0, prog_f - 0.36)) + Vector2(0.0, -48.0)
				var mid_p: Vector2 = tail_p.lerp(head_p, 0.55)
				ci.draw_colored_polygon(PackedVector2Array([
					tail_p, mid_p + perp * 16.0, head_p + perp * 22.0, head_p + dir_v * 18.0, head_p - perp * 22.0, mid_p - perp * 16.0
				]), Color(1.0, 0.32, 0.04, 0.72 * glow_a))
				ci.draw_colored_polygon(PackedVector2Array([
					tail_p.lerp(head_p, 0.25), head_p + perp * 11.0, head_p + dir_v * 12.0, head_p - perp * 11.0
				]), Color(1.0, 0.84, 0.22, 0.94 * glow_a))
				ci.draw_circle(head_p, 28.0, Color(1.0, 0.42, 0.08, 0.72))
				ci.draw_circle(head_p, 15.0, Color(1.0, 0.94, 0.46, 0.96))
				ci.draw_circle(head_p, 8.0, Color(1.0, 1.0, 0.96, 1.0))
				for sp_f in 4:
					var su: float = float(sp_f + 1) * 0.20
					var sp_pos: Vector2 = head_p.lerp(tail_p, su) + perp * (sin(now_t * 3.0 + float(sp_f + seed_v)) * 12.0)
					ci.draw_circle(sp_pos, 4.5 - su * 2.0, Color(1.0, 0.88, 0.35, 0.88 * glow_a))
			else:
				# Chunky blazing orange-white diagonal flame lightning laser + star flares! (matches Asura 47.00s / 48.26s!)
				var a_muzzle: Vector2 = hpos + Vector2(0.0, -52.0)
				var b_end: Vector2 = p1 + Vector2(0.0, -52.0)
				ci.draw_circle(a_muzzle, 48.0 * glow_a, Color(1.0, 0.40, 0.08, 0.72 * glow_a))
				ci.draw_circle(a_muzzle, 22.0 * glow_a, Color(1.0, 1.0, 0.92, 1.0 * glow_a))
				ci.draw_line(a_muzzle - Vector2(58.0, 0.0) * glow_a, a_muzzle + Vector2(58.0, 0.0) * glow_a, Color(1.0, 0.96, 0.78, 0.95 * glow_a), 5.0)
				var dl_rng := RandomNumberGenerator.new()
				dl_rng.seed = seed_v * 41 + int(floor(now_t * 2.8))
				for b_idx in 3:
					var lpts := PackedVector2Array()
					for s_idx in 17:
						var u_l: float = float(s_idx) / 16.0
						var base_l: Vector2 = a_muzzle.lerp(b_end, u_l)
						var jit: float = 0.0 if (s_idx == 0 or s_idx == 16) else dl_rng.randf_range(-24.0 if b_idx == 0 else -16.0, 24.0 if b_idx == 0 else 16.0)
						lpts.append(base_l + perp * jit)
					ci.draw_polyline(lpts, Color(1.0, 0.34, 0.06, 0.75 * glow_a), (22.0 if b_idx == 0 else 12.0) * (0.45 + 0.55 * a))
					ci.draw_polyline(lpts, Color(1.0, 0.95, 0.68, 0.98 * glow_a), (7.5 if b_idx == 0 else 3.6) * (0.45 + 0.55 * a))
		else:
			var dir_x: float = float(h["dir"])
			var lng: float = float(h["length"])
			var hz: float = float(h["half_z"])
			var kind_b: String = str(h["kind"])
			var x0: float = hpos.x if dir_x >= 0.0 else hpos.x - lng
			if kind_b == "cone_wave":
				for wave_i in 5:
					var prog_w: float = clampf((1.0 - a) * 1.15 + float(wave_i) * 0.18 - 0.10, 0.0, 1.0)
					var wx: float = hpos.x + dir_x * lerpf(42.0, lng, prog_w)
					var spread: float = lerpf(24.0, hz * 1.68, prog_w)
					var curve_d: float = lerpf(18.0, 48.0, prog_w)
					var arc := PackedVector2Array()
					for s in 17:
						var u: float = (float(s) / 16.0) * 2.0 - 1.0
						arc.append(Vector2(wx - dir_x * (u * u) * curve_d, hpos.y + u * spread - 46.0))
					var w_alpha: float = (1.0 - prog_w * 0.40) * glow_a
					ci.draw_polyline(arc, Color(1.0, 0.14, 0.24, w_alpha * 0.55), 16.0 * (0.45 + 0.55 * a))
					ci.draw_polyline(arc, Color(1.0, 0.34, 0.42, w_alpha * 0.98), 6.0 * (0.45 + 0.55 * a))
			elif kind_b == "lightning":
				ci.draw_circle(Vector2(hpos.x, hpos.y - 68.0), 36.0 * glow_a, Color(0.24, 0.78, 1.0, 0.68 * glow_a))
				ci.draw_circle(Vector2(hpos.x, hpos.y - 68.0), 18.0 * glow_a, Color(0.95, 1.0, 1.0, 1.0 * glow_a))
				var l_rng := RandomNumberGenerator.new()
				l_rng.seed = seed_v * 37 + int(floor(now_t * 2.0))
				for bolt_i in 3:
					var pts := PackedVector2Array()
					for s in 19:
						var u: float = float(s) / 18.0
						var lx: float = hpos.x + dir_x * lng * u
						var amp: float = (0.0 if s == 0 else (hz * 0.85 if bolt_i == 0 else hz * 0.55))
						pts.append(Vector2(lx, hpos.y - 68.0 + l_rng.randf_range(-amp, amp)))
					ci.draw_polyline(pts, Color(0.20, 0.72, 1.0, 0.72 * glow_a), (14.0 if bolt_i == 0 else 8.0) * (0.45 + 0.55 * a))
					ci.draw_polyline(pts, Color(0.92, 0.99, 1.0, 1.0 * glow_a), (4.5 if bolt_i == 0 else 2.6) * (0.45 + 0.55 * a))
			else:
				var cy_b: float = hpos.y - 54.0
				var end_x: float = hpos.x + dir_x * lng
				ci.draw_circle(Vector2(hpos.x, cy_b), hz * 1.02 * glow_a, Color(1.0, 0.42, 0.08, 0.72 * glow_a))
				ci.draw_circle(Vector2(hpos.x, cy_b), hz * 0.52 * glow_a, Color(1.0, 0.96, 0.68, 0.98 * glow_a))
				ci.draw_rect(Rect2(x0, cy_b - hz * 0.92 * a, lng, hz * 1.84 * a), Color(1.0, 0.24, 0.06, 0.36 * glow_a))
				ci.draw_colored_polygon(PackedVector2Array([
					Vector2(hpos.x, cy_b - hz * 0.68 * a), Vector2(end_x, cy_b - hz * 0.32 * a),
					Vector2(end_x + dir_x * 26.0, cy_b),
					Vector2(end_x, cy_b + hz * 0.32 * a), Vector2(hpos.x, cy_b + hz * 0.68 * a),
				]), Color(1.0, 0.38, 0.10, 0.88 * glow_a))
				ci.draw_colored_polygon(PackedVector2Array([
					Vector2(hpos.x, cy_b - hz * 0.28 * a), Vector2(end_x, cy_b - hz * 0.10 * a),
					Vector2(end_x + dir_x * 16.0, cy_b),
					Vector2(end_x, cy_b + hz * 0.10 * a), Vector2(hpos.x, cy_b + hz * 0.28 * a),
				]), Color(1.0, 0.96, 0.64, 0.98 * glow_a))
				for sp_i in 6:
					var ux: float = fposmod(now_t * 0.35 + float(sp_i) * 0.19, 1.0)
					var sx_b: float = lerpf(hpos.x, end_x, ux)
					var sy_b: float = cy_b + sin(float(sp_i) * 3.7 + now_t) * hz * 0.65
					ci.draw_line(Vector2(sx_b, sy_b), Vector2(sx_b - dir_x * 28.0, sy_b), Color(1.0, 0.88, 0.32, 0.86 * glow_a), 3.0)


func _draw_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, filled: bool, width: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(c.x + cos(a) * rx, c.y + sin(a) * ry))
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		ci.draw_polyline(pts, col, width)

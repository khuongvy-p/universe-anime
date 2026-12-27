extends Node2D
class_name EnemyHazards
## Flipbook sprite-sheet VFX engine for the 3 Otherworld Legends bosses:
## Ground layer (z=-5, alpha): telegraphs, fissure craters, tumbling isometric stone boulders, water geysers, rotating crimson crosshair lock.
## Additive FG layer (global z=15, BLEND_MODE_ADD): undulating gold sky pillars, jagged diagonal lightning bolts, meteor fire clouds, comet firebolts, swirling flame nova, golden vortex, fanning crimson chevron waves, plasma electric bursts, falling mortar red ring chains!

var arena = null
var hazards: Array[Dictionary] = []
var _fg_fx: Node2D = null
static var _vfx_cache: Dictionary = {}
static var _vfx_meta: Dictionary = {}


class ActiveFxOverlay extends Node2D:
	var owner_hz = null

	func _draw() -> void:
		if owner_hz != null:
			owner_hz._draw_fg_active(self)


static func load_vfx_meta() -> Dictionary:
	if not _vfx_meta.is_empty():
		return _vfx_meta
	var p := "res://assets/mugen/enemy/vfx/vfx_meta.json"
	if FileAccess.file_exists(p):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if parsed is Dictionary:
			_vfx_meta = parsed as Dictionary
	return _vfx_meta


static func get_vfx_tex(key: String) -> Texture2D:
	if _vfx_cache.has(key):
		return _vfx_cache[key] as Texture2D
	var meta: Dictionary = load_vfx_meta()
	if not meta.has(key):
		return null
	var entry: Dictionary = meta[key]
	var path: String = str(entry.get("file", ""))
	if path.is_empty():
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var im := Image.load_from_file(abs_p)
			if im != null and not im.is_empty():
				tex = ImageTexture.create_from_image(im)
	if tex != null:
		_vfx_cache[key] = tex
	return tex


func _ready() -> void:
	z_index = -5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	load_vfx_meta()
	_fg_fx = ActiveFxOverlay.new()
	_fg_fx.owner_hz = self
	_fg_fx.z_as_relative = false
	_fg_fx.z_index = 15
	_fg_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	var act_t: int = 28 if kind in ["pillar", "quake", "meteor", "flame_nova", "crosshair_ring"] else 22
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
		"active": 22,
		"active_max": 22,
		"dmg": dmg,
		"kind": kind, # "beam" | "lightning" | "cone_wave"
		"col": col,
		"hits_air": false,
		"fired": false,
		"seed": randi() % 997,
	})


func add_angled_bolt_line(p0: Vector2, p1: Vector2, telegraph_ticks: int, dmg: float, col: Color, kind: String = "firebolt", width_half: float = 28.0) -> void:
	var act_t: int = 24 if kind == "firebolt" else 20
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
			arena._backdrop.add_ground_crater(h["pos"], minf(84.0, float(h["radius"]) * 0.72))
	elif kind in ["beam", "lightning", "diag_lightning"]:
		arena.trigger_shake(8.5, 10)
	elif kind == "meteor":
		arena.trigger_shake(9.5, 11)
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
		var launch_y: float = 215.0 if kind in ["pillar", "quake", "flame_nova", "crosshair_ring"] else 0.0
		player.take_hit(dmg, push_d, 260.0 if kind in ["flame_nova", "crosshair_ring"] else 240.0, launch_y, 0.34, 0.06)
		arena.spawn_callout(ppos + Vector2(0, -110), "-%d" % int(round(dmg)), col.lightened(0.28))


func _draw_flipbook(ci: CanvasItem, key: String, pos: Vector2, prog: float, scale_v: Vector2, rot: float = 0.0, tint: Color = Color.WHITE, override_idx: int = -1) -> bool:
	var tex: Texture2D = get_vfx_tex(key)
	var meta: Dictionary = load_vfx_meta()
	if tex == null or not meta.has(key):
		return false
	var e: Dictionary = meta[key]
	var nf: int = maxi(1, int(e.get("frames", 1)))
	var fw: float = float(e.get("fw", tex.get_width()))
	var fh: float = float(e.get("fh", tex.get_height()))
	var ax: float = float(e.get("ax", fw * 0.5))
	var ay: float = float(e.get("ay", fh * 0.5))
	var idx: int = override_idx if override_idx >= 0 else clampi(int(floor(clampf(prog, 0.0, 0.999) * float(nf))), 0, nf - 1)
	if bool(e.get("loop", false)) and override_idx < 0:
		idx = int(floor(prog * float(nf))) % nf
	ci.draw_set_transform(pos, rot, scale_v)
	ci.draw_texture_rect_region(tex, Rect2(-ax, -ay, fw, fh), Rect2(float(idx) * fw, 0.0, fw, fh), tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


# --- GROUND LAYER (z = -5, alpha): warning ellipses, fissure craters, boulders, water geysers, crosshair ring ---
func _draw() -> void:
	for h in hazards:
		var col: Color = h["col"]
		var w: int = int(h["warn"])
		var hpos: Vector2 = h["pos"]
		var shape: String = str(h["shape"])
		if shape == "circle":
			var rad: float = float(h["radius"])
			var ry: float = rad * 0.39
			var kind: String = str(h["kind"])
			if w > 0:
				var prog: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				if kind == "crosshair_ring":
					var sc_ch: float = rad / 104.0
					if _draw_flipbook(self, "muno_crosshair_warn", hpos, prog * 1.4, Vector2(sc_ch, sc_ch)):
						continue
				_draw_ellipse(self, hpos, rad, ry, Color(1.0, 0.14, 0.16, 0.18 + 0.18 * prog), true)
				_draw_ellipse(self, hpos, rad * prog, ry * prog, Color(col.r, col.g, col.b, 0.24 + 0.28 * prog), true)
				_draw_ellipse(self, hpos, rad, ry, Color(1.0, 0.24, 0.22, 0.94), false, 3.6 if kind == "flame_nova" else 2.6)
				if kind == "pillar":
					draw_line(Vector2(hpos.x - rad * 0.9, hpos.y), Vector2(hpos.x + rad * 0.9, hpos.y), Color(1.0, 0.86, 0.36, 0.62), 1.6)
					draw_line(Vector2(hpos.x, hpos.y - ry * 0.9), Vector2(hpos.x, hpos.y + ry * 0.9), Color(1.0, 0.86, 0.36, 0.62), 1.6)
				elif kind == "flame_nova":
					_draw_ellipse(self, hpos, rad * (0.45 + 0.55 * prog), ry * (0.45 + 0.55 * prog), Color(1.0, 0.52, 0.14, 0.82), false, 3.8)
			else:
				var prog_a: float = clampf(1.0 - float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				if kind == "quake":
					var sc_q: float = rad / 54.0
					_draw_flipbook(self, "asura_boulder_quake", hpos, prog_a, Vector2(sc_q, sc_q))
				elif kind == "water":
					var sc_w: float = rad / 42.0
					_draw_flipbook(self, "muno_water_geyser", hpos, prog_a, Vector2(sc_w, sc_w))
				elif kind == "pillar":
					# Crater crack ground decal under exploding sky pillar (matches Asura 182.82s!)
					var sc_pq: float = rad / 58.0
					_draw_flipbook(self, "asura_boulder_quake", hpos, clampf(prog_a * 0.92, 0.0, 0.95), Vector2(sc_pq, sc_pq), 0.0, Color(1.0, 1.0, 1.0, 0.88))
				elif kind == "meteor":
					_draw_ellipse(self, hpos, rad * 0.95, ry * 0.95, Color(0.24, 0.06, 0.02, 0.62 * (1.0 - prog_a)), true)
				elif kind == "flame_nova":
					_draw_ellipse(self, hpos, rad * (1.14 - 0.14 * (1.0 - prog_a)), ry * (1.14 - 0.14 * (1.0 - prog_a)), Color(0.38, 0.05, 0.02, 0.45 * (1.0 - prog_a)), true)
				elif kind == "crosshair_ring":
					_draw_ellipse(self, hpos, rad * 1.08, ry * 1.08, Color(0.06, 0.24, 0.48, 0.42 * (1.0 - prog_a)), true)
		elif shape == "line_bolt":
			var p1: Vector2 = h["p1"]
			var dir_v: Vector2 = (p1 - hpos).normalized()
			var perp := Vector2(-dir_v.y, dir_v.x)
			var wh_l: float = float(h.get("width_half", 28.0))
			var kind_l: String = str(h["kind"])
			if w > 0:
				var prog_l: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				if kind_l == "firebolt":
					var hw: float = wh_l * 0.84
					draw_colored_polygon(PackedVector2Array([
						hpos + perp * hw, p1 + perp * hw, p1 - perp * hw, hpos - perp * hw
					]), Color(1.0, 0.12, 0.16, 0.20 + 0.26 * prog_l))
					draw_line(hpos + perp * hw, p1 + perp * hw, Color(1.0, 0.26, 0.20, 0.90), 2.4)
					draw_line(hpos - perp * hw, p1 - perp * hw, Color(1.0, 0.26, 0.20, 0.90), 2.4)
					draw_line(hpos, hpos.lerp(p1, prog_l), Color(1.0, 0.48, 0.18, 0.65), 6.0)
				else:
					draw_line(hpos, p1, Color(1.0, 0.12, 0.18, 0.34 + 0.56 * prog_l), 8.5 * prog_l + 3.0)
					draw_line(hpos, p1, Color(1.0, 0.38, 0.38, 0.96), 2.4)
					draw_circle(hpos + Vector2(0.0, -52.0), 10.0 + 10.0 * prog_l, Color(1.0, 0.32, 0.20, 0.65 * prog_l))
			elif kind_l == "firebolt":
				var al_g: float = clampf(float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
				draw_line(hpos, p1, Color(1.0, 0.14, 0.16, 0.24 * al_g), wh_l * 0.90)
		else:
			var dir_x: float = float(h["dir"])
			var lng: float = float(h["length"])
			var hz: float = float(h["half_z"])
			var x0: float = hpos.x if dir_x >= 0.0 else hpos.x - lng
			var rect := Rect2(x0, hpos.y - hz, lng, hz * 2.0)
			if w > 0:
				var prog_b: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				draw_rect(rect, Color(1.0, 0.14, 0.18, 0.18 + 0.24 * prog_b))
				draw_line(Vector2(x0, hpos.y - hz), Vector2(x0 + lng, hpos.y - hz), Color(1.0, 0.30, 0.22, 0.88), 2.5)
				draw_line(Vector2(x0, hpos.y + hz), Vector2(x0 + lng, hpos.y + hz), Color(1.0, 0.30, 0.22, 0.88), 2.5)


# --- ADDITIVE FOREGROUND VFX (global z = 15): blazing animated flipbooks above actors! ---
func _draw_fg_active(ci: CanvasItem) -> void:
	for h in hazards:
		var w: int = int(h["warn"])
		var hpos: Vector2 = h["pos"]
		var shape: String = str(h["shape"])

		# Falling vertical chain of glowing red warning hoops for Muno mortar (matches 69.27s–69.81s!)
		if w > 0:
			if shape == "circle" and str(h["kind"]) == "water":
				var wp: float = clampf(1.0 - float(w) / float(h["warn_max"]), 0.0, 1.0)
				var sc_md: float = float(h["radius"]) / 34.0
				_draw_flipbook(ci, "muno_mortar_drop", hpos, wp, Vector2(sc_md, sc_md * 0.92))
			continue

		var prog: float = clampf(1.0 - float(h["active"]) / float(h["active_max"]), 0.0, 1.0)
		if shape == "circle":
			var rad: float = float(h["radius"])
			var kind: String = str(h["kind"])
			match kind:
				"pillar":
					var sc_p: float = maxf(1.32, rad / 52.0)
					_draw_flipbook(ci, "asura_sky_pillar", hpos, prog, Vector2(sc_p, sc_p))
				"meteor":
					var sc_m: float = maxf(1.22, rad / 62.0)
					_draw_flipbook(ci, "dahana_fire_meteor", hpos, prog, Vector2(sc_m, sc_m))
				"flame_nova":
					var sc_n: float = maxf(1.35, rad / 118.0)
					_draw_flipbook(ci, "dahana_flame_nova", hpos, prog, Vector2(sc_n, sc_n))
				"vortex":
					var sc_v: float = maxf(1.15, rad / 82.0)
					_draw_flipbook(ci, "dahana_golden_vortex", hpos, prog, Vector2(sc_v, sc_v))
				"crosshair_ring":
					var sc_cr: float = maxf(1.32, rad / 108.0)
					_draw_flipbook(ci, "muno_plasma_burst", hpos + Vector2(0.0, -48.0), prog, Vector2(sc_cr, sc_cr))
		elif shape == "line_bolt":
			var p1: Vector2 = h["p1"]
			var diff_v: Vector2 = p1 - hpos
			var ang: float = diff_v.angle()
			var dist: float = diff_v.length()
			var kind_l: String = str(h["kind"])
			if kind_l == "firebolt":
				var head_p: Vector2 = hpos.lerp(p1, prog) + Vector2(0.0, -48.0)
				_draw_flipbook(ci, "dahana_firebolt_comet", head_p, prog * 2.0, Vector2(1.24, 1.18), ang)
			else:
				var sx_dl: float = maxf(0.8, dist / 292.0)
				_draw_flipbook(ci, "asura_diag_bolt", hpos + Vector2(0.0, -52.0), prog, Vector2(sx_dl, 1.25), ang)
		else:
			var dir_x: float = float(h["dir"])
			var lng: float = float(h["length"])
			var hz: float = float(h["half_z"])
			var kind_b: String = str(h["kind"])
			if kind_b == "cone_wave":
				_draw_flipbook(ci, "muno_cone_wave", hpos + Vector2(0.0, -46.0), prog, Vector2(dir_x * (lng / 235.0), maxf(1.0, hz / 48.0)))
			elif kind_b == "lightning":
				# Cyan-tinted plasma sphere at chest + crackling jagged electric beam!
				_draw_flipbook(ci, "muno_plasma_burst", hpos + Vector2(0.0, -64.0), prog, Vector2(0.75, 0.72))
				_draw_flipbook(ci, "asura_diag_bolt", hpos + Vector2(0.0, -64.0), prog, Vector2(dir_x * (lng / 292.0), 1.32), 0.0, Color(0.32, 0.90, 1.0, 1.0))
			else:
				# Blazing palm fire beam reusing fiery comet/bolt tinted crimson-gold!
				_draw_flipbook(ci, "asura_diag_bolt", hpos + Vector2(0.0, -54.0), prog, Vector2(dir_x * (lng / 292.0), 1.55), 0.0, Color(1.0, 0.76, 0.36, 1.0))


func _draw_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, filled: bool, width: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(c.x + cos(a) * rx, c.y + sin(a) * ry))
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		ci.draw_polyline(pts, col, width)

extends Node2D
class_name ArenaBackdrop25D
## Lively 2.5D parallax arena backdrop featuring 4 distinct anime universe stages
## (Unlimited Void, Hidden Leaf Twilight, Clover Sky Sanctum, Onigashima Full Moon),
## Boss Phase 2 crimson eclipse mood, glowing perspective floor deck, and ambient particles.

const BG_ICE_PATH := "res://assets/backgrounds/domain_ice.png"
const BG_GOLD_PATH := "res://assets/backgrounds/domain_gold.png"

@export var sky_texture: Texture2D = null
@export var floor_rect: Rect2 = Rect2(-520, -170, 1040, 390)
@export var accent_color: Color = Color(0.35, 0.82, 1.0, 0.75)
@export var parallax_strength: float = 0.08
@export var universe_theme: String = "" # "" (Hub/default) | "gojo" | "boruto" | "yuno" | "luffy"
@export var camera_path: NodePath

var _sky_sprite: Sprite2D = null
var _particles: CPUParticles2D = null
var _fg_layer: Node2D = null
var _camera: Camera2D = null
var _base_sky_scale := Vector2(1.0, 1.0)
var _sky_tint: Color = Color.WHITE
var _floor_fill: Color = Color(0.05, 0.07, 0.13, 0.72)
var _phase2_blend: float = 0.0
var _phase2_target: float = 0.0
var _scars: Array[Dictionary] = []
var _time: float = 0.0
var _tex_ice: Texture2D = null
var _tex_gold: Texture2D = null


func _ready() -> void:
	z_index = -20
	if camera_path != NodePath():
		_camera = get_node_or_null(camera_path) as Camera2D

	_sky_sprite = Sprite2D.new()
	_sky_sprite.z_index = -30
	_sky_sprite.position = Vector2(0, -140)
	_sky_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sky_sprite)

	_particles = CPUParticles2D.new()
	_particles.z_index = -15
	_particles.position = Vector2(0, 60)
	_particles.amount = 42
	_particles.lifetime = 4.2
	_particles.preprocess = 2.0
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(floor_rect.size.x * 0.65, 220.0)
	_particles.direction = Vector2(0, -1)
	_particles.spread = 24.0
	_particles.gravity = Vector2(0, -8)
	_particles.initial_velocity_min = 14.0
	_particles.initial_velocity_max = 42.0
	_particles.scale_amount_min = 2.0
	_particles.scale_amount_max = 5.2
	_particles.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.68)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_particles.material = mat
	add_child(_particles)

	if not universe_theme.is_empty():
		set_universe_theme(universe_theme)
	elif sky_texture != null:
		set_theme_texture(sky_texture, accent_color)
	_fg_layer = Node2D.new()
	_fg_layer.z_index = 35
	_fg_layer.draw.connect(_draw_foreground)
	add_child(_fg_layer)
	queue_redraw()


func _get_bg(is_gold: bool) -> Texture2D:
	if is_gold:
		if _tex_gold == null:
			_tex_gold = load(BG_GOLD_PATH) as Texture2D
		return _tex_gold
	if _tex_ice == null:
		_tex_ice = load(BG_ICE_PATH) as Texture2D
	return _tex_ice


func set_theme_texture(tex: Texture2D, accent: Color) -> void:
	sky_texture = tex
	accent_color = accent
	if _sky_sprite != null and tex != null:
		_sky_sprite.texture = tex
		var ts := tex.get_size()
		if ts.x > 0 and ts.y > 0:
			var s := maxf(1650.0 / ts.x, 960.0 / ts.y)
			_base_sky_scale = Vector2(s, s)
			_sky_sprite.scale = _base_sky_scale
		_sky_sprite.modulate = _sky_tint
	if _particles != null:
		_particles.color = Color(accent.r, accent.g, accent.b, 0.68)
	queue_redraw()


func set_phase2_mood(active: bool) -> void:
	_phase2_target = 1.0 if active else 0.0


func add_wall_crack(side: float, y_pos: float) -> void:
	if _scars.size() >= 18:
		_scars.pop_front()
	var sgn := -1.0 if side < 0.0 else 1.0
	var wx := floor_rect.position.x if sgn < 0.0 else floor_rect.end.x
	var wy := clampf(y_pos - 40.0, floor_rect.position.y - 10.0, floor_rect.end.y - 20.0)
	_scars.append({"type": "wall", "x": wx, "y": wy, "dir": -sgn, "seed": _scars.size() * 17 + int(absf(y_pos))})


func add_ground_crater(world_pos: Vector2, radius: float = 52.0) -> void:
	if _scars.size() >= 18:
		_scars.pop_front()
	_scars.append({
		"type": "crater",
		"x": clampf(world_pos.x, floor_rect.position.x + 28.0, floor_rect.end.x - 28.0),
		"y": clampf(world_pos.y, floor_rect.position.y + 18.0, floor_rect.end.y - 16.0),
		"r": clampf(radius, 34.0, 92.0),
		"seed": _scars.size() * 31 + int(absf(world_pos.x)),
	})


func clear_scars() -> void:
	_scars.clear()


func set_universe_theme(slug: String) -> void:
	universe_theme = slug
	var tex: Texture2D = null
	var acc := accent_color
	var p_dir := Vector2(0, -1)
	var p_vel := Vector2(14.0, 42.0)
	match slug:
		"gojo":
			tex = _get_bg(false)
			_sky_tint = Color(0.56, 0.72, 1.0, 1.0)
			acc = Color(0.32, 0.85, 1.0, 0.92)
			_floor_fill = Color(0.03, 0.04, 0.11, 0.78)
			p_dir = Vector2(0, -1)
			p_vel = Vector2(18.0, 46.0)
		"boruto":
			tex = _get_bg(true)
			_sky_tint = Color(0.68, 0.60, 0.86, 1.0)
			acc = Color(0.28, 0.92, 1.0, 0.90)
			_floor_fill = Color(0.05, 0.05, 0.11, 0.78)
			p_dir = Vector2(-0.35, -1.0)
			p_vel = Vector2(20.0, 52.0)
		"yuno":
			tex = _get_bg(false)
			_sky_tint = Color(0.50, 0.96, 0.78, 1.0)
			acc = Color(0.26, 1.0, 0.62, 0.90)
			_floor_fill = Color(0.04, 0.10, 0.09, 0.75)
			p_dir = Vector2(0.85, -0.35)
			p_vel = Vector2(45.0, 95.0)
		"luffy":
			tex = _get_bg(true)
			_sky_tint = Color(1.0, 0.74, 0.56, 1.0)
			acc = Color(1.0, 0.84, 0.28, 0.92)
			_floor_fill = Color(0.09, 0.04, 0.06, 0.76)
			p_dir = Vector2(0.15, -1.0)
			p_vel = Vector2(22.0, 56.0)
		"asura":
			tex = _get_bg(true)
			_sky_tint = Color(0.84, 0.26, 0.38, 1.0)
			acc = Color(1.0, 0.32, 0.52, 0.94)
			_floor_fill = Color(0.09, 0.03, 0.07, 0.80)
			p_dir = Vector2(0.0, -1.0)
			p_vel = Vector2(26.0, 64.0)
		"dahana":
			tex = _get_bg(true)
			_sky_tint = Color(1.0, 0.56, 0.26, 1.0)
			acc = Color(1.0, 0.50, 0.18, 0.94)
			_floor_fill = Color(0.11, 0.04, 0.03, 0.78)
			p_dir = Vector2(0.25, -1.0)
			p_vel = Vector2(30.0, 68.0)
		"muno":
			tex = _get_bg(false)
			_sky_tint = Color(0.32, 0.52, 0.92, 1.0)
			acc = Color(0.24, 0.78, 1.0, 0.92)
			_floor_fill = Color(0.02, 0.05, 0.11, 0.82)
			p_dir = Vector2(-0.15, -1.0)
			p_vel = Vector2(18.0, 48.0)
		_:
			tex = sky_texture
			_sky_tint = Color.WHITE
			_floor_fill = Color(0.05, 0.07, 0.13, 0.72)

	if tex != null:
		set_theme_texture(tex, acc)
	if _particles != null:
		_particles.direction = p_dir
		_particles.initial_velocity_min = p_vel.x
		_particles.initial_velocity_max = p_vel.y
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_phase2_blend = lerpf(_phase2_blend, _phase2_target, minf(1.0, delta * 2.5))
	if _sky_sprite != null and _sky_sprite.texture != null:
		var breathe := 1.0 + 0.016 * sin(_time * 0.68)
		_sky_sprite.scale = _base_sky_scale * breathe
		var p2_tint := Color(1.0, 0.34, 0.34, 1.0)
		_sky_sprite.modulate = _sky_tint.lerp(p2_tint, _phase2_blend * 0.62)
		if _camera != null:
			_sky_sprite.position = Vector2(
				-_camera.global_position.x * parallax_strength,
				-140.0 - _camera.global_position.y * (parallax_strength * 0.5)
			)
	if _fg_layer != null:
		_fg_layer.queue_redraw()
	queue_redraw()


func _cam_x() -> float:
	return _camera.global_position.x if _camera != null else 0.0


func _draw() -> void:
	var r := floor_rect
	var cx := _cam_x()
	var eff_acc := accent_color.lerp(Color(1.0, 0.24, 0.28, 0.95), _phase2_blend * 0.78)

	# 1. Theme-specific far + mid 2.5D parallax silhouettes above horizon
	match universe_theme:
		"gojo":
			_draw_gojo_void(r, cx, eff_acc)
		"boruto":
			_draw_boruto_konoha(r, cx, eff_acc)
		"yuno":
			_draw_yuno_sanctum(r, cx, eff_acc)
		"luffy":
			_draw_luffy_onigashima(r, cx, eff_acc)

	# Dramatic subtle Phase 2 sky wash
	if _phase2_blend > 0.01:
		draw_rect(Rect2(-980, -680, 1960, r.position.y + 680), Color(0.55, 0.04, 0.08, 0.24 * _phase2_blend))

	# 2. Translucent 2.5D arena floor deck + soft horizon fog blend
	draw_rect(Rect2(r.position.x - 40.0, r.position.y - 46.0, r.size.x + 80.0, 46.0), Color(eff_acc.r * 0.16, eff_acc.g * 0.16, eff_acc.b * 0.22, 0.28))
	draw_rect(r, _floor_fill)

	# Extruded front cliff slab lip (gives genuine 2.5D physical floor thickness!)
	var slab_h := 54.0
	var slab_col := Color(_floor_fill.r * 0.45, _floor_fill.g * 0.45, _floor_fill.b * 0.52, 0.96)
	draw_rect(Rect2(r.position.x - 14.0, r.end.y, r.size.x + 28.0, slab_h), slab_col)
	draw_line(Vector2(r.position.x - 14.0, r.end.y + 4.0), Vector2(r.end.x + 14.0, r.end.y + 4.0), Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.55), 3.0)
	var step_x := 110.0
	var cur_x := r.position.x
	while cur_x <= r.end.x:
		draw_line(Vector2(cur_x, r.end.y + 2.0), Vector2(cur_x, r.end.y + slab_h), Color(0.0, 0.0, 0.0, 0.52), 2.0)
		cur_x += step_x

	# Physical beveled side boundary walls/pillars (real Wall Bounce anchors!)
	if not universe_theme.is_empty():
		var wall_col := Color(_floor_fill.r * 0.65, _floor_fill.g * 0.65, _floor_fill.b * 0.72, 0.92)
		for side in [-1.0, 1.0]:
			var wx := (r.position.x - 36.0) if side < 0.0 else r.end.x
			var w_rect := Rect2(wx, r.position.y - 110.0, 36.0, r.size.y + 110.0 + slab_h)
			draw_rect(w_rect, wall_col)
			draw_rect(w_rect, Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.42), false, 2.0)
			# Pillar cap
			draw_rect(Rect2(wx - 6.0, r.position.y - 122.0, 48.0, 16.0), Color(wall_col.r * 1.35, wall_col.g * 1.35, wall_col.b * 1.35, 0.96))
			var inner_x := r.position.x if side < 0.0 else r.end.x
			draw_line(Vector2(inner_x, r.position.y - 108.0), Vector2(inner_x, r.end.y), Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.65), 3.0)

	# Perspective grid lines (subtle stone-tile seams)
	var horizon_y := r.position.y
	var bottom_y := r.end.y
	var grid_col := Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.14)
	var rows := 6
	for i in range(rows + 1):
		var t := float(i) / float(rows)
		var y := lerpf(horizon_y, bottom_y, t * t * 0.55 + t * 0.45)
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), grid_col, 1.2 if i > 0 else 2.5)

	var cols := maxi(10, int(round(r.size.x / 110.0)))
	for j in range(cols + 1):
		var u := float(j) / float(cols)
		var top_x := lerpf(r.position.x + 65.0, r.end.x - 65.0, u)
		var bot_x := lerpf(r.position.x - 16.0, r.end.x + 16.0, u)
		draw_line(Vector2(top_x, horizon_y), Vector2(bot_x, bottom_y), grid_col, 1.1)

	# Theme center floor emblem (foreshortened oval rune)
	_draw_floor_emblem(r, eff_acc)

	# Persistent battle scars ("Sàn đấu biết đau" — wall fractures & ground craters!)
	_draw_scars(eff_acc)

	# Glowing horizon rim
	var pulse := 0.68 + 0.30 * sin(_time * 2.2)
	var rim := Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.85 * pulse)
	draw_line(Vector2(r.position.x, horizon_y), Vector2(r.end.x, horizon_y), rim, 4.0)


func _draw_foreground() -> void:
	if _fg_layer == null or universe_theme.is_empty():
		return
	# Outer framing pillars anchored OUTSIDE floor_rect so they never block playable lanes or crates
	var fpx_edge := -_cam_x() * 0.12
	var sil := Color(0.015, 0.015, 0.028, 0.68)
	var rim := Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
	var base_y := floor_rect.end.y + 120.0
	var left_px := floor_rect.position.x - 108.0 + fpx_edge
	var right_px := floor_rect.end.x + 50.0 + fpx_edge
	for px_info in [[left_px, 58.0], [right_px, 0.0]]:
		var px: float = float(px_info[0])
		var edge_off: float = float(px_info[1])
		_fg_layer.draw_rect(Rect2(px, base_y - 250.0, 58.0, 260.0), sil)
		_fg_layer.draw_rect(Rect2(px - 8.0, base_y - 262.0, 74.0, 18.0), sil)
		_fg_layer.draw_line(Vector2(px + edge_off, base_y - 245.0), Vector2(px + edge_off, base_y), rim, 2.0)
	# Faster 1.28x parallax cliff-edge bollards strictly BELOW the front slab (zero lane obstruction!)
	var fpx := -_cam_x() * 0.28
	var post_y := floor_rect.end.y + 40.0
	var post_x := floor_rect.position.x - 220.0
	while post_x <= floor_rect.end.x + 260.0:
		var bx := post_x + fpx
		_fg_layer.draw_rect(Rect2(bx, post_y, 26.0, 185.0), Color(0.012, 0.012, 0.022, 0.80))
		_fg_layer.draw_line(Vector2(bx, post_y), Vector2(bx + 26.0, post_y), Color(accent_color.r, accent_color.g, accent_color.b, 0.16), 2.0)
		post_x += 340.0
	# Foreground bottom abyss fade anchoring camera depth even on tall viewports
	_fg_layer.draw_rect(Rect2(floor_rect.position.x - 600.0, floor_rect.end.y + 54.0, floor_rect.size.x + 1200.0, 480.0), Color(0.01, 0.01, 0.02, 0.72))


func _draw_floor_emblem(r: Rect2, eff_acc: Color) -> void:
	if universe_theme.is_empty():
		return
	var fc := Vector2(0.0, lerpf(r.position.y, r.end.y, 0.48))
	var pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		pts.append(fc + Vector2(cos(a) * 165.0, sin(a) * 44.0))
		inner_pts.append(fc + Vector2(cos(a) * 105.0, sin(a) * 28.0))
	pts.append(pts[0])
	inner_pts.append(inner_pts[0])
	draw_polyline(pts, Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.28), 2.2)
	draw_polyline(inner_pts, Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.16), 1.4)


func _draw_scars(eff_acc: Color) -> void:
	for sc in _scars:
		var st := str(sc.get("type", ""))
		var sx := float(sc.get("x", 0.0))
		var sy := float(sc.get("y", 0.0))
		var seed_v := int(sc.get("seed", 1))
		if st == "crater":
			var rad := float(sc.get("r", 52.0))
			var ry := rad * 0.34
			var pit := PackedVector2Array()
			for i in 18:
				var a := TAU * float(i) / 18.0
				var jit := 0.88 + 0.18 * sin(a * 5.0 + float(seed_v))
				pit.append(Vector2(sx + cos(a) * rad * jit, sy + sin(a) * ry * jit))
			draw_colored_polygon(pit, Color(0.01, 0.01, 0.03, 0.68))
			pit.append(pit[0])
			draw_polyline(pit, Color(0.0, 0.0, 0.0, 0.82), 3.0)
			# Radiating tectonic fracture rays
			for ri in 7:
				var ang := TAU * float(ri) / 7.0 + float(seed_v % 5) * 0.25
				var p0 := Vector2(sx + cos(ang) * rad * 0.55, sy + sin(ang) * ry * 0.55)
				var p1 := Vector2(sx + cos(ang + 0.12) * rad * 1.15, sy + sin(ang + 0.12) * ry * 1.25)
				var p2 := Vector2(sx + cos(ang - 0.06) * rad * 1.65, sy + sin(ang - 0.06) * ry * 1.75)
				draw_polyline(PackedVector2Array([p0, p1, p2]), Color(0.02, 0.02, 0.04, 0.88), 2.6)
				draw_polyline(PackedVector2Array([p0, p1]), Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.26), 1.3)
		elif st == "wall":
			var d := float(sc.get("dir", 1.0))
			var origin := Vector2(sx, sy)
			draw_circle(origin, 10.0, Color(0.01, 0.01, 0.03, 0.72))
			for bi in 6:
				var spread := lerpf(-1.05, 1.05, float(bi) / 5.0)
				var len1 := 36.0 + float((seed_v + bi * 13) % 34)
				var len2 := len1 + 28.0 + float((seed_v + bi * 7) % 28)
				var p1 := origin + Vector2(d * cos(spread) * len1, sin(spread) * len1 * 0.85)
				var p2 := p1 + Vector2(d * cos(spread + 0.22) * (len2 - len1), sin(spread + 0.22) * (len2 - len1) * 0.75)
				draw_polyline(PackedVector2Array([origin, p1, p2]), Color(0.02, 0.02, 0.04, 0.90), 3.2)
				draw_polyline(PackedVector2Array([origin, p1]), Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.42), 1.4)


func _draw_gojo_void(r: Rect2, cx: float, eff_acc: Color) -> void:
	var hy := r.position.y
	# Far parallax rotating Infinity Rings
	var center := Vector2(-cx * 0.10, hy - 210.0)
	for ri in 3:
		var rad := 130.0 + float(ri) * 78.0
		var col := Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.26 - float(ri) * 0.06)
		var rot := _time * (0.18 if ri % 2 == 0 else -0.14)
		var segs := 48
		var arc := PackedVector2Array()
		for i in range(segs + 1):
			var a := rot + float(i) / float(segs) * TAU * (0.72 + float(ri) * 0.08)
			arc.append(center + Vector2(cos(a) * rad, sin(a) * rad))
		draw_polyline(arc, col, 3.0 if ri == 0 else 1.8)
	# Mid parallax floating obsidian shards framing arena
	var px := -cx * 0.18
	for s in [[-440, -190, 28, 130], [-290, -110, 18, 72], [310, -135, 22, 92], [455, -205, 32, 145]]:
		var sx := float(s[0]) + px
		var sy := hy + float(s[1]) + sin(_time * 1.1 + float(s[0]) * 0.02) * 8.0
		var sw := float(s[2])
		var sh := float(s[3])
		var poly := PackedVector2Array([
			Vector2(sx, sy - sh),
			Vector2(sx + sw, sy - sh * 0.35),
			Vector2(sx + sw * 0.65, sy),
			Vector2(sx - sw * 0.7, sy - sh * 0.25),
		])
		draw_colored_polygon(poly, Color(0.06, 0.10, 0.22, 0.80))
		poly.append(poly[0])
		draw_polyline(poly, Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.42), 1.6)


func _draw_boruto_konoha(r: Rect2, cx: float, eff_acc: Color) -> void:
	var hy := r.position.y
	# Warm twilight horizon band + setting sun
	draw_rect(Rect2(-980, hy - 140, 1960, 140), Color(0.95, 0.46, 0.22, 0.16))
	draw_circle(Vector2(-cx * 0.06, hy - 175), 92.0, Color(1.0, 0.74, 0.36, 0.30))
	draw_circle(Vector2(-cx * 0.06, hy - 175), 62.0, Color(1.0, 0.90, 0.62, 0.42))
	# Far parallax Hokage rock ridge
	var fpx := -cx * 0.09
	var ridge := PackedVector2Array([
		Vector2(-920 + fpx, hy), Vector2(-620 + fpx, hy - 165), Vector2(-390 + fpx, hy - 145),
		Vector2(-190 + fpx, hy - 205), Vector2(80 + fpx, hy - 185), Vector2(260 + fpx, hy - 220),
		Vector2(540 + fpx, hy - 160), Vector2(920 + fpx, hy),
	])
	draw_colored_polygon(ridge, Color(0.09, 0.07, 0.15, 0.82))
	# Mid parallax TBV Konoha skyline towers & glowing Karma strips
	var mpx := -cx * 0.18
	var towers := [
		[-540, 82, 165], [-430, 56, 220], [-340, 74, 145], [-210, 48, 128],
		[195, 58, 138], [285, 86, 190], [395, 62, 235], [485, 90, 160],
	]
	for t in towers:
		var tx := float(t[0]) + mpx
		var tw := float(t[1])
		var th := float(t[2])
		draw_rect(Rect2(tx, hy - th, tw, th), Color(0.06, 0.06, 0.13, 0.92))
		# Slanted roof highlight
		draw_line(Vector2(tx - 6, hy - th), Vector2(tx + tw + 6, hy - th), Color(1.0, 0.66, 0.30, 0.42), 2.5)
		# Small warm window dots
		for wy in range(18, int(th) - 24, 24):
			for wx in range(12, int(tw) - 10, 18):
				if ((int(tx) + wx + wy) % 3) != 0:
					draw_rect(Rect2(tx + wx, hy - th + wy, 6, 8), Color(1.0, 0.84, 0.42, 0.48))
		# Occasional vertical cyan Karma beacon
		if tw >= 80:
			draw_line(Vector2(tx + tw * 0.5, hy - th), Vector2(tx + tw * 0.5, hy - th - 58), Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.52), 2.2)


func _draw_yuno_sanctum(r: Rect2, cx: float, eff_acc: Color) -> void:
	var hy := r.position.y
	# Diagonal emerald-gold sunbeams
	for bi in 4:
		var bx := -380.0 + float(bi) * 260.0 - cx * 0.05 + sin(_time * 0.4 + bi) * 18.0
		var beam := PackedVector2Array([
			Vector2(bx - 55, hy - 540), Vector2(bx + 35, hy - 540),
			Vector2(bx + 170, hy), Vector2(bx + 20, hy),
		])
		draw_colored_polygon(beam, Color(0.45, 1.0, 0.72, 0.07))
	# Floating gothic Clover Kingdom sky islands & spires
	var islands := [
		[-380, -210, 160, 0.14],
		[220, -250, 190, 0.11],
		[455, -125, 130, 0.20],
		[-520, -100, 115, 0.18],
	]
	for isl in islands:
		var ix := float(isl[0]) - cx * float(isl[3])
		var iy := hy + float(isl[1]) + sin(_time * 0.9 + float(isl[0]) * 0.01) * 7.0
		var iw := float(isl[2])
		var rock := PackedVector2Array([
			Vector2(ix - iw * 0.5, iy), Vector2(ix + iw * 0.5, iy),
			Vector2(ix + iw * 0.22, iy + 52), Vector2(ix, iy + 86),
			Vector2(ix - iw * 0.28, iy + 48),
		])
		draw_colored_polygon(rock, Color(0.06, 0.14, 0.13, 0.88))
		draw_line(Vector2(ix - iw * 0.52, iy), Vector2(ix + iw * 0.52, iy), Color(eff_acc.r, eff_acc.g, eff_acc.b, 0.55), 2.5)
		# Tall citadel spire on island
		var spire := PackedVector2Array([
			Vector2(ix - 18, iy), Vector2(ix, iy - 125), Vector2(ix + 18, iy),
		])
		draw_colored_polygon(spire, Color(0.09, 0.20, 0.18, 0.92))
		draw_circle(Vector2(ix, iy - 125), 4.5, Color(0.65, 1.0, 0.78, 0.82))


func _draw_luffy_onigashima(r: Rect2, cx: float, eff_acc: Color) -> void:
	var hy := r.position.y
	# Massive glowing Onigashima Full Moon
	var mpos := Vector2(-cx * 0.06, hy - 215.0)
	draw_circle(mpos, 148.0, Color(1.0, 0.82, 0.36, 0.14))
	draw_circle(mpos, 108.0, Color(1.0, 0.94, 0.74, 0.42))
	draw_circle(mpos, 96.0, Color(1.0, 0.97, 0.84, 0.78))
	# Drifting stylized rounded cloud wisps across moon
	for ci in 3:
		var clx := fmod(_time * (14.0 + float(ci) * 6.0) + float(ci * 320), 1400.0) - 700.0 - cx * 0.10
		var cly := hy - 165.0 - float(ci * 48)
		var cc := Color(1.0, 0.94, 0.86, 0.24)
		draw_rect(Rect2(clx - 95, cly - 8, 190, 16), cc)
		draw_circle(Vector2(clx - 95, cly), 8.0, cc)
		draw_circle(Vector2(clx + 95, cly), 8.0, cc)
		draw_circle(Vector2(clx - 35, cly - 9), 15.0, cc)
		draw_circle(Vector2(clx + 22, cly - 12), 18.0, cc)
		draw_circle(Vector2(clx + 58, cly - 6), 11.0, cc)
	# Jagged Onigashima skull peaks far silhouette
	var fpx := -cx * 0.11
	var peaks := PackedVector2Array([
		Vector2(-920 + fpx, hy), Vector2(-640 + fpx, hy - 140), Vector2(-480 + fpx, hy - 95),
		Vector2(-320 + fpx, hy - 210), Vector2(-170 + fpx, hy - 100),
		Vector2(180 + fpx, hy - 105), Vector2(360 + fpx, hy - 225),
		Vector2(540 + fpx, hy - 125), Vector2(920 + fpx, hy),
	])
	draw_colored_polygon(peaks, Color(0.11, 0.05, 0.07, 0.88))
	# Iconic flanking crimson Torii Gate silhouettes
	var mpx := -cx * 0.19
	for gx in [-425.0, 425.0]:
		var gxv: float = float(gx)
		var tx: float = gxv + mpx
		var tcol := Color(0.55, 0.08, 0.10, 0.92)
		var gcol := Color(1.0, 0.78, 0.28, 0.42)
		draw_rect(Rect2(tx - 46, hy - 145, 14, 145), tcol)
		draw_rect(Rect2(tx + 32, hy - 145, 14, 145), tcol)
		draw_rect(Rect2(tx - 66, hy - 158, 132, 16), tcol)
		draw_rect(Rect2(tx - 54, hy - 128, 108, 10), tcol)
		draw_line(Vector2(tx - 68, hy - 158), Vector2(tx + 68, hy - 158), gcol, 2.2)
		# Warm glowing festival lantern under crossbeam
		var ly: float = hy - 104.0 + sin(_time * 2.1 + gxv) * 2.0
		draw_circle(Vector2(tx, ly), 12.0, Color(1.0, 0.62, 0.18, 0.34))
		draw_circle(Vector2(tx, ly), 6.0, Color(1.0, 0.86, 0.42, 0.92))

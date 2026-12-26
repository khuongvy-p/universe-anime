extends Node2D
class_name TimelineVFX
## Crisp 2.5D VFX entity spawned from flat move timelines.
## Supports Add/Sub/Normal blending, caster/world/screen binding, vortex pull, and periodic 2.5D hits.

var data: TimelineData = null
var caster = null
var arena = null
var cfg: Dictionary = {}
var facing: float = 1.0
var floor_z: float = 0.0
var bind_mode: String = "world"
var local_offset: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var accel: Vector2 = Vector2.ZERO
var base_scale: Vector2 = Vector2.ONE
var scale_rate: Vector2 = Vector2.ZERO
var rot_deg: float = 0.0
var rot_rate: float = 0.0
var tint: Color = Color.WHITE
var blend_mode: String = ""
var life_ticks: int = 20
var age_ticks: int = 0
var loop_anim: bool = false
var dead: bool = false

var frames: Array = []
var anim_idx: int = 0
var anim_tick: int = 0
var anim_loop_start: int = 0
var track: Array = []
var track_idx: int = 0
var pull_force: float = 0.0
var pull_radius: float = 260.0
var pull_z: float = 120.0
var hit_cfg: Dictionary = {}
var _hit_cd: int = 0
var _origin_pos: Vector2 = Vector2.ZERO
var _alpha_mul: float = 1.0
var _has_palfx: bool = false
var _last_anim_id: String = ""
var _hit_from: int = 0
var _hit_to: int = 99999
var _orbit_cfg: Array = []
var _orbit_angle: float = 0.0
var _cur_fsx: float = 1.0
var _cur_fsy: float = 1.0
var _cur_fh: bool = false
var _cur_fv: bool = false
var _cur_fang: float = 0.0
var _max_scale: float = 0.0

var _sprite: Sprite2D = null
static var _mat_add_soft: ShaderMaterial = null
static var _sh_add_soft: Shader = null
static var _mat_sub: CanvasItemMaterial = null
static var _sh_palfx_norm: Shader = null
static var _sh_palfx_add: Shader = null
static var _sh_palfx_sub: Shader = null
var _mat_palfx: ShaderMaterial = null

const ADD_SOFT_SHADER := """
shader_type canvas_item;
render_mode blend_add;
varying vec4 v_mod;
void vertex() {
	v_mod = COLOR;
}
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float src_a = tex.a * v_mod.a;
	if (src_a < 0.01) discard;
	vec3 rgb = tex.rgb * v_mod.rgb;
	float peak = max(max(rgb.r, rgb.g), rgb.b);
	if (peak > 0.0001) {
		float shoulder = (peak / (1.0 + peak * 0.46)) * 1.12;
		float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
		rgb = mix(vec3(lum), rgb, 1.18);
		rgb = clamp(rgb * (shoulder / peak), 0.0, 0.88);
	}
	COLOR = vec4(rgb, src_a);
}
"""

static func ensure_shared_resources() -> void:
	if _mat_add_soft == null:
		_sh_add_soft = Shader.new()
		_sh_add_soft.code = ADD_SOFT_SHADER
		_mat_add_soft = ShaderMaterial.new()
		_mat_add_soft.shader = _sh_add_soft
	if _mat_sub == null:
		_mat_sub = CanvasItemMaterial.new()
		_mat_sub.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
	if _sh_palfx_norm == null:
		_sh_palfx_norm = Shader.new()
		_sh_palfx_norm.code = "shader_type canvas_item;\n" + PALFX_BODY
	if _sh_palfx_add == null:
		_sh_palfx_add = Shader.new()
		_sh_palfx_add.code = "shader_type canvas_item;\nrender_mode blend_add;\n" + PALFX_BODY
	if _sh_palfx_sub == null:
		_sh_palfx_sub = Shader.new()
		_sh_palfx_sub.code = "shader_type canvas_item;\nrender_mode blend_sub;\n" + PALFX_BODY

const PALFX_BODY := """
uniform vec3 pf_add = vec3(0.0);
uniform vec3 pf_mul = vec3(1.0);
uniform float pf_color = 1.0;
uniform float pf_invert = 0.0;
uniform float alpha_mul = 1.0;
uniform float soft_add = 0.0;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float src_a = tex.a * alpha_mul;
	if (src_a < 0.02) discard;
	vec3 rgb = tex.rgb;
	float peak = max(max(rgb.r, rgb.g), rgb.b);
	float mask = smoothstep(0.02, 0.08, peak);
	float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
	rgb = mix(vec3(lum), rgb, pf_color);
	if (pf_invert > 0.5) {
		rgb = vec3(1.0) - rgb;
	}
	rgb = clamp(rgb * pf_mul + pf_add * mask, 0.0, 1.0);
	if (soft_add > 0.5) {
		float op = max(max(rgb.r, rgb.g), rgb.b);
		if (op > 0.0001) {
			float sh = (op / (1.0 + op * 0.46)) * 1.12;
			float olum = dot(rgb, vec3(0.299, 0.587, 0.114));
			rgb = mix(vec3(olum), rgb, 1.16);
			rgb = clamp(rgb * (sh / op), 0.0, 0.88);
		}
	}
	COLOR = vec4(rgb, src_a);
}
"""


func setup(td: TimelineData, p_cfg: Dictionary, p_caster, p_arena, p_facing: float) -> void:
	data = td
	cfg = p_cfg
	caster = p_caster
	arena = p_arena
	facing = p_facing
	bind_mode = str(cfg.get("bind", "world"))
	var pos_arr: Array = cfg.get("pos", [0.0, 0.0])
	local_offset = Vector2(float(pos_arr[0]) * facing, float(pos_arr[1]))
	var sc_arr: Array = cfg.get("scale", [1.0, 1.0])
	base_scale = Vector2(float(sc_arr[0]), float(sc_arr[1]))
	var sr_arr: Array = cfg.get("scale_rate", [0.0, 0.0])
	scale_rate = Vector2(float(sr_arr[0]), float(sr_arr[1]))
	var v_arr: Array = cfg.get("vel", [0.0, 0.0])
	vel = Vector2(float(v_arr[0]) * facing, float(v_arr[1]))
	var a_arr: Array = cfg.get("accel", [0.0, 0.0])
	accel = Vector2(float(a_arr[0]) * facing, float(a_arr[1]))
	rot_deg = float(cfg.get("ang", 0.0)) * facing
	rot_rate = float(cfg.get("rot_rate", 0.0)) * facing
	var t_arr: Array = cfg.get("tint", [1.0, 1.0, 1.0, 1.0])
	tint = Color(float(t_arr[0]), float(t_arr[1]), float(t_arr[2]), float(t_arr[3]))
	blend_mode = str(cfg.get("blend", "")).to_lower()
	life_ticks = maxi(1, int(cfg.get("life", 20)))
	loop_anim = bool(cfg.get("loop", false))
	pull_force = float(cfg.get("pull", 0.0))
	pull_radius = float(cfg.get("pull_radius", 260.0))
	pull_z = float(cfg.get("pull_z", 120.0))
	hit_cfg = cfg.get("hit", {})
	_hit_from = int(hit_cfg.get("from", 0)) if not hit_cfg.is_empty() else 0
	_hit_to = int(hit_cfg.get("to", 99999)) if not hit_cfg.is_empty() else 99999
	track = cfg.get("track", [])
	track_idx = 0
	_orbit_cfg = cfg.get("orbit", [])
	if _orbit_cfg.size() >= 4:
		_orbit_angle = float(_orbit_cfg[3])
	_max_scale = float(cfg.get("max_scale", 0.0))
	_alpha_mul = clampf(float(cfg.get("alpha", 1.0)), 0.0, 1.0)

	var z_off := int(cfg.get("z", 8))
	z_index = z_off
	if bind_mode == "screen":
		z_as_relative = false
		position = local_offset
		_origin_pos = local_offset
		floor_z = 0.0
	elif bind_mode == "p2" and arena != null and arena.has_method("get_nearest_enemy_pos"):
		z_as_relative = true
		var p2p: Vector2 = arena.get_nearest_enemy_pos(caster)
		floor_z = p2p.y
		_origin_pos = p2p + local_offset
		global_position = _origin_pos
	else:
		z_as_relative = true
		var base_p: Vector2 = caster.global_position if is_instance_valid(caster) else Vector2.ZERO
		var caster_h: float = float(caster.height) if is_instance_valid(caster) else 0.0
		floor_z = base_p.y
		_origin_pos = base_p + Vector2(local_offset.x, local_offset.y - caster_h)
		global_position = _origin_pos

	ensure_shared_resources()

	var pf: Dictionary = cfg.get("palfx", {})
	if not pf.is_empty():
		_has_palfx = true
		var sh: Shader = _sh_palfx_norm
		if blend_mode == "add":
			sh = _sh_palfx_add
		elif blend_mode == "sub":
			sh = _sh_palfx_sub
		_mat_palfx = ShaderMaterial.new()
		_mat_palfx.shader = sh
		var add_a: Array = pf.get("add", [0.0, 0.0, 0.0])
		var mul_a: Array = pf.get("mul", [256.0, 256.0, 256.0])
		_mat_palfx.set_shader_parameter("pf_add", Vector3(float(add_a[0]) / 255.0, float(add_a[1]) / 255.0, float(add_a[2]) / 255.0))
		_mat_palfx.set_shader_parameter("pf_mul", Vector3(float(mul_a[0]) / 256.0, float(mul_a[1]) / 256.0, float(mul_a[2]) / 256.0))
		_mat_palfx.set_shader_parameter("pf_color", clampf(float(pf.get("color", 256.0)) / 256.0, 0.0, 1.0))
		_mat_palfx.set_shader_parameter("pf_invert", 1.0 if int(pf.get("invert", 0)) != 0 else 0.0)
		_mat_palfx.set_shader_parameter("alpha_mul", tint.a * _alpha_mul)
		_mat_palfx.set_shader_parameter("soft_add", 1.0 if blend_mode == "add" else 0.0)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_last_anim_id = str(cfg.get("anim", ""))
	var act := data.get_action(_last_anim_id)
	frames = act.get("frames", [])
	anim_loop_start = int(act.get("loop", 0))
	if not track.is_empty():
		_apply_track_at(0)
	_draw_frame()


func _apply_track_at(t: int) -> void:
	while track_idx + 1 < track.size() and int(track[track_idx + 1][0]) <= t:
		track_idx += 1
	var kf: Array = track[track_idx]
	var dx := float(kf[1])
	var dy := float(kf[2])
	var sx := float(kf[3]) if kf.size() >= 5 else base_scale.x
	var sy := float(kf[4]) if kf.size() >= 5 else base_scale.y
	var has_ang := kf.size() >= 6
	var ang := float(kf[5]) if has_ang else 0.0
	# Smooth linear interpolation between keyframes for silky 60 FPS motion!
	if track_idx + 1 < track.size():
		var nxt: Array = track[track_idx + 1]
		var t0 := float(kf[0])
		var t1 := float(nxt[0])
		if t1 > t0:
			var u := clampf((float(t) - t0) / (t1 - t0), 0.0, 1.0)
			dx = lerpf(dx, float(nxt[1]), u)
			dy = lerpf(dy, float(nxt[2]), u)
			if nxt.size() >= 5:
				sx = lerpf(sx, float(nxt[3]), u)
				sy = lerpf(sy, float(nxt[4]), u)
			if has_ang and nxt.size() >= 6:
				ang = lerpf(ang, float(nxt[5]), u)
	dx *= facing
	if bind_mode == "screen":
		position = _origin_pos + Vector2(dx, dy)
	elif bind_mode == "caster" and is_instance_valid(caster):
		floor_z = caster.global_position.y
		global_position = caster.global_position + Vector2(dx, dy - float(caster.height))
	else:
		global_position = _origin_pos + Vector2(dx, dy)
	base_scale = Vector2(sx, sy)
	if has_ang:
		rot_deg = ang * facing
	if kf.size() >= 7:
		var aid := str(kf[6])
		if not aid.is_empty() and aid != _last_anim_id:
			var act := data.get_action(aid)
			if not act.is_empty():
				_last_anim_id = aid
				frames = act.get("frames", [])
				anim_loop_start = int(act.get("loop", 0))
				anim_idx = 0
				anim_tick = 0
				_draw_frame()


func _sync_transform() -> void:
	if _sprite == null:
		return
	_sprite.scale = Vector2(
		base_scale.x * _cur_fsx * facing * (-1.0 if _cur_fh else 1.0),
		base_scale.y * _cur_fsy * (-1.0 if _cur_fv else 1.0)
	)
	_sprite.rotation_degrees = rot_deg + _cur_fang * facing


func step_tick(dt: float) -> void:
	if dead:
		return
	age_ticks += 1
	if age_ticks > life_ticks:
		dead = true
		queue_free()
		return

	if not track.is_empty():
		_apply_track_at(age_ticks)
	elif _orbit_cfg.size() >= 4 and is_instance_valid(caster):
		# Real smooth 2.5D elliptical orbit around caster (for Blue Balls, shields, funnels!)
		var rx := float(_orbit_cfg[0])
		var ry := float(_orbit_cfg[1])
		var spd := float(_orbit_cfg[2])
		_orbit_angle += spd * dt
		var ox := cos(_orbit_angle) * rx
		var oy := sin(_orbit_angle) * ry - 58.0
		floor_z = caster.global_position.y
		global_position = caster.global_position + Vector2(ox, oy - float(caster.height))
		z_index = 20 if sin(_orbit_angle) >= 0.0 else -2
		rot_deg += rot_rate * dt
		base_scale += scale_rate
	else:
		base_scale += scale_rate
		if _max_scale > 0.0:
			base_scale = Vector2(
				signf(base_scale.x) * minf(absf(base_scale.x), _max_scale),
				signf(base_scale.y) * minf(absf(base_scale.y), _max_scale)
			)
		rot_deg += rot_rate * dt
		if bind_mode == "caster" and is_instance_valid(caster):
			floor_z = caster.global_position.y
			global_position = caster.global_position + Vector2(local_offset.x, local_offset.y - float(caster.height))
		elif bind_mode == "world":
			vel += accel * dt
			global_position += vel * dt
		elif bind_mode == "screen":
			vel += accel * dt
			position += vel * dt
		elif bind_mode == "p2":
			vel += accel * dt
			global_position += vel * dt
	# Update scale & rotation EVERY SINGLE TICK (fixes frozen spinning/growing VFX!)
	_sync_transform()

	if pull_force > 0.0 and arena != null and arena.has_method("apply_vortex_pull"):
		arena.apply_vortex_pull(global_position.x, floor_z, pull_force, pull_radius, pull_z, dt, caster)

	if not hit_cfg.is_empty() and age_ticks >= _hit_from and age_ticks <= _hit_to:
		if _hit_cd > 0:
			_hit_cd -= 1
		else:
			if arena != null and arena.has_method("check_vfx_hit"):
				var h_ok: bool = arena.check_vfx_hit(self, hit_cfg)
				if h_ok:
					_hit_cd = maxi(1, int(hit_cfg.get("every", 6)))

	# Fade gently in final 6 ticks for crisp cleanup
	if life_ticks - age_ticks < 6 and _sprite != null:
		var fade := clampf(float(life_ticks - age_ticks) / 6.0, 0.0, 1.0)
		_sprite.modulate.a = tint.a * _alpha_mul * fade
		if _has_palfx and _mat_palfx != null:
			_mat_palfx.set_shader_parameter("alpha_mul", tint.a * _alpha_mul * fade)
	queue_redraw()

	if not frames.is_empty():
		var fr: Dictionary = frames[anim_idx]
		var dur := maxi(1, int(fr.get("d", 1)))
		anim_tick += 1
		if anim_tick >= dur:
			anim_tick = 0
			anim_idx += 1
			if anim_idx >= frames.size():
				if loop_anim:
					anim_idx = clampi(anim_loop_start, 0, frames.size() - 1)
				else:
					dead = true
					queue_free()
					return
			_draw_frame()


func _draw_frame() -> void:
	if _sprite == null or frames.is_empty():
		return
	var fr: Dictionary = frames[anim_idx]
	var key := str(fr.get("k", ""))
	var tex := data.get_texture(key)
	if tex == null:
		_sprite.visible = false
		return
	_sprite.visible = true
	_sprite.texture = tex
	var meta := data.get_sprite_meta(key)
	var ax := float(meta.get("ax", 0))
	var ay := float(meta.get("ay", 0))
	var fx := float(fr.get("x", 0))
	var fy := float(fr.get("y", 0))
	var fh := bool(fr.get("fh", false))
	var fv := bool(fr.get("fv", false))
	var fsx := float(fr.get("sx", 1.0))
	var fsy := float(fr.get("sy", 1.0))
	var fang := float(fr.get("ang", 0.0))

	_cur_fh = fh
	_cur_fv = fv
	_cur_fsx = fsx
	_cur_fsy = fsy
	_cur_fang = fang
	_sprite.offset = Vector2(-ax + fx, -ay + fy)
	_sync_transform()

	var ft := str(fr.get("t", "")).to_upper()
	var mode := blend_mode
	if mode.is_empty():
		if ft == "S": mode = "sub"
		elif ft.begins_with("A"): mode = "add"
		else: mode = "normal"
	if _has_palfx and _mat_palfx != null:
		_sprite.material = _mat_palfx
		_sprite.modulate = Color.WHITE
	elif mode == "add":
		_sprite.material = _mat_add_soft
		_sprite.modulate = Color(tint.r, tint.g, tint.b, tint.a * _alpha_mul)
	elif mode == "sub":
		_sprite.material = _mat_sub
		_sprite.modulate = Color(tint.r, tint.g, tint.b, tint.a * _alpha_mul)
	else:
		_sprite.material = null
		_sprite.modulate = Color(tint.r, tint.g, tint.b, tint.a * _alpha_mul)


func _draw() -> void:
	# Ground-plane shadow/lane indicator for airborne projectiles & damaging VFX!
	if bind_mode == "screen":
		return
	var dy := floor_z - global_position.y
	if not hit_cfg.is_empty() or dy > 22.0:
		var rx := 34.0 if hit_cfg.is_empty() else clampf(float(hit_cfg.get("wx", 100.0)) * 0.34, 24.0, 90.0)
		var ry := rx * 0.30
		var col := Color(0.0, 0.0, 0.0, 0.36) if hit_cfg.is_empty() else Color(1.0, 0.34, 0.24, 0.22)
		var pts := PackedVector2Array()
		for i in 16:
			var a := TAU * float(i) / 16.0
			pts.append(Vector2(cos(a) * rx, dy + sin(a) * ry))
		draw_colored_polygon(pts, col)

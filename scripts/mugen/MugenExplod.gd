extends Node2D
class_name MugenExplod
## Authentic MUGEN 1.1 Explod runtime node (v5).
## Supports unclipped offsets, MUGEN 1.1 per-frame (sx, sy, ang), ASxxxDyyy alpha,
## true AIR+CNS trans (Normal/Add/Sub/Alpha), postype (p1/p2/front/back/left/right)
## mapped to exact 320x240 MUGEN coords centered above the arena floor, ModifyExplod & _dead guard.

const MUGEN_SCALE := 2.0
const SCREEN_LEFT := -320.0
const SCREEN_RIGHT := 320.0
const SCREEN_TOP := -310.0

var data: MugenData = null
var explod_id: int = 0
var owner_fighter: Node2D = null
var anim_id: String = ""
var frames: Array = []
var loop_start: int = 0
var elem_idx: int = 0
var elem_tick: int = 0
var total_ticks: int = 0
var removetime: int = -2
var bindtime: int = 1
var bind_target: Node2D = null
var bind_offset: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var accel: Vector2 = Vector2.ZERO
var facing_sign: float = 1.0
var vfacing_sign: float = 1.0
var draw_scale: Vector2 = Vector2.ONE
var draw_angle_deg: float = 0.0
var cns_trans: String = ""
var src_alpha: float = 1.0

var _sprite: Sprite2D = null
var _mat_add: CanvasItemMaterial = null
var _mat_sub: CanvasItemMaterial = null
var _dead: bool = false


func setup(mdata: MugenData, cfg: Dictionary, anchor: Node2D, anchor_facing: float, owner_ref: Node2D = null, postype: String = "p1") -> void:
	data = mdata
	explod_id = int(cfg.get("id", 0))
	owner_fighter = owner_ref if owner_ref != null else anchor
	anim_id = str(cfg.get("anim", ""))
	var act := data.get_action(anim_id)
	frames = act.get("frames", [])
	if frames.is_empty():
		_dead = true
		queue_free()
		return
	loop_start = int(act.get("loop_start", 0))
	removetime = int(cfg.get("removetime", -2))
	bindtime = int(cfg.get("bindtime", 1))
	bind_target = anchor if (postype == "p1" or postype == "p2") else null

	var pos_arr: Array = cfg.get("pos", [0.0, 0.0])
	facing_sign = anchor_facing * float(cfg.get("facing", 1))
	vfacing_sign = float(cfg.get("vfacing", 1))
	if postype == "left":
		global_position = Vector2(SCREEN_LEFT + float(pos_arr[0]) * MUGEN_SCALE, SCREEN_TOP + float(pos_arr[1]) * MUGEN_SCALE)
		facing_sign = float(cfg.get("facing", 1))
	elif postype == "right":
		global_position = Vector2(SCREEN_RIGHT + float(pos_arr[0]) * MUGEN_SCALE, SCREEN_TOP + float(pos_arr[1]) * MUGEN_SCALE)
		facing_sign = float(cfg.get("facing", 1))
	elif postype == "back":
		var bx := -320.0 if anchor_facing > 0.0 else 320.0
		global_position = Vector2(bx + float(pos_arr[0]) * anchor_facing * MUGEN_SCALE, SCREEN_TOP + float(pos_arr[1]) * MUGEN_SCALE)
	elif postype == "front":
		var fx_e := 320.0 if anchor_facing > 0.0 else -320.0
		global_position = Vector2(fx_e + float(pos_arr[0]) * anchor_facing * MUGEN_SCALE, SCREEN_TOP + float(pos_arr[1]) * MUGEN_SCALE)
	else:
		bind_offset = Vector2(float(pos_arr[0]) * anchor_facing * MUGEN_SCALE, float(pos_arr[1]) * MUGEN_SCALE)
		global_position = anchor.global_position + bind_offset

	var vel_arr: Array = cfg.get("vel", [0.0, 0.0])
	vel = Vector2(float(vel_arr[0]) * anchor_facing, float(vel_arr[1]))
	var acc_arr: Array = cfg.get("accel", [0.0, 0.0])
	accel = Vector2(float(acc_arr[0]) * anchor_facing, float(acc_arr[1]))
	var sc_arr: Array = cfg.get("scale", [1.0, 1.0])
	draw_scale = Vector2(float(sc_arr[0]), float(sc_arr[1]))
	draw_angle_deg = randf_range(0.0, 360.0) if bool(cfg.get("random_angle", false)) else float(cfg.get("angle", 0.0))
	var ontop: bool = bool(cfg.get("ontop", false))
	z_index = 40 if ontop else int(cfg.get("sprpriority", 3)) * 2
	cns_trans = str(cfg.get("trans", "")).strip_edges().to_lower()
	if cfg.has("alpha"):
		var aa: Array = cfg["alpha"]
		src_alpha = clampf(float(aa[0]) / 256.0, 0.05, 1.0)

	_mat_add = CanvasItemMaterial.new()
	_mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mat_sub = CanvasItemMaterial.new()
	_mat_sub.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = Color(1.0, 1.0, 1.0, src_alpha)
	add_child(_sprite)
	_apply_current_frame()


func apply_modify(cfg: Dictionary, anchor_facing: float) -> void:
	if _dead:
		return
	if cfg.has("pos"):
		var pa: Array = cfg["pos"]
		bind_offset = Vector2(float(pa[0]) * anchor_facing * MUGEN_SCALE, float(pa[1]) * MUGEN_SCALE)
	if cfg.has("vel"):
		var va: Array = cfg["vel"]
		vel = Vector2(float(va[0]) * anchor_facing, float(va[1]))
	if cfg.has("scale"):
		var sc: Array = cfg["scale"]
		draw_scale = Vector2(float(sc[0]), float(sc[1]))
	if cfg.has("angle"):
		draw_angle_deg = float(cfg["angle"])
	if cfg.has("alpha"):
		var aa: Array = cfg["alpha"]
		src_alpha = clampf(float(aa[0]) / 256.0, 0.05, 1.0)
	if cfg.has("trans"):
		cns_trans = str(cfg["trans"]).strip_edges().to_lower()
	if _sprite != null:
		_sprite.modulate.a = src_alpha
		_apply_current_frame()


func step_tick() -> void:
	if _dead or frames.is_empty():
		return
	total_ticks += 1
	if bindtime != 0 and is_instance_valid(bind_target) and (bindtime < 0 or total_ticks <= bindtime):
		global_position = bind_target.global_position + bind_offset
	else:
		vel += accel
		global_position += vel * MUGEN_SCALE

	if removetime > 0 and total_ticks >= removetime:
		_dead = true
		queue_free()
		return

	if elem_idx < 0 or elem_idx >= frames.size():
		if removetime == -2:
			_dead = true
			queue_free()
			return
		elem_idx = clampi(loop_start, 0, frames.size() - 1)
	var fr: Dictionary = frames[elem_idx]
	var dur := int(fr.get("d", 1))
	if dur == 0:
		elem_idx += 1
		if elem_idx >= frames.size():
			if removetime == -2:
				_dead = true
				queue_free()
				return
			elem_idx = clampi(loop_start, 0, frames.size() - 1)
		_apply_current_frame()
	elif dur > 0:
		elem_tick += 1
		if elem_tick >= dur:
			elem_tick = 0
			elem_idx += 1
			if elem_idx >= frames.size():
				if removetime == -2:
					_dead = true
					queue_free()
					return
				elem_idx = clampi(loop_start, 0, frames.size() - 1)
			_apply_current_frame()


func _apply_current_frame() -> void:
	if _sprite == null or elem_idx < 0 or elem_idx >= frames.size():
		return
	var fr: Dictionary = frames[elem_idx]
	var g := int(fr.get("g", -1))
	var i := int(fr.get("i", -1))
	if g < 0:
		_sprite.visible = false
		return
	var tex := data.get_texture(g, i)
	if tex == null:
		_sprite.visible = false
		return
	_sprite.visible = true
	_sprite.texture = tex
	var meta := data.get_sprite_meta(g, i)
	var ax := float(meta.get("ax", 0))
	var ay := float(meta.get("ay", 0))
	var fx := float(fr.get("x", 0))
	var fy := float(fr.get("y", 0))
	var fh: bool = bool(fr.get("fh", false))
	var fv: bool = bool(fr.get("fv", false))
	var f_sx := float(fr.get("sx", 1.0))
	var f_sy := float(fr.get("sy", 1.0))
	var f_ang := float(fr.get("ang", 0.0))

	var sx := MUGEN_SCALE * draw_scale.x * f_sx * facing_sign * (-1.0 if fh else 1.0)
	var sy := MUGEN_SCALE * draw_scale.y * f_sy * vfacing_sign * (-1.0 if fv else 1.0)
	_sprite.scale = Vector2(sx, sy)
	_sprite.offset = Vector2(-ax + fx, -ay + fy)
	_sprite.rotation_degrees = (draw_angle_deg + f_ang) * facing_sign

	var ft := str(fr.get("t", "")).to_upper()
	var mode := cns_trans
	var alpha_v := src_alpha
	if fr.has("as"):
		alpha_v = clampf(float(fr["as"]) / 256.0, 0.05, 1.0) * src_alpha
	if mode.is_empty():
		if ft == "S":
			mode = "sub"
		elif ft.begins_with("AS"):
			mode = "add" if int(fr.get("ad", 0)) >= 128 else "alpha"
		elif ft.begins_with("A"):
			mode = "add"
	if mode == "sub" or mode == "s":
		_sprite.material = _mat_sub
	elif ("add" in mode) or mode == "a":
		_sprite.material = _mat_add
	else:
		_sprite.material = null
	_sprite.modulate.a = alpha_v

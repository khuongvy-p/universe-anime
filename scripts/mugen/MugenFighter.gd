extends Node2D
class_name MugenFighter
## Authentic 60 Hz MUGEN 1.1 Fighter & Helper runtime (v5 — Video-Audited Parity).
## Adds: MUGEN 1.1 per-frame (sx, sy, ang), ASxxxDyyy alpha, char_scale-aware Clsn1/Clsn2,
## multi-hit HitDef re-arming, p1stateno/p2stateno/TargetState/TargetLifeAdd/LifeAdd,
## fvar storage, safe posadd p2dist warp, ChangeAnim elem, zoom, dur=0 advance, and _dead guard.

signal state_changed(sd: String, label: String)
signal hit_dealt(damage: float, is_combo_hit: bool)

const TICK_SEC := 1.0 / 60.0
const MUGEN_SCALE := 2.0

var data: MugenData = null
var is_helper: bool = false
var is_dummy: bool = false
var helper_id: int = 0
var root_fighter: MugenFighter = null
var parent_fighter: MugenFighter = null
var owner_fighter: MugenFighter = null
var arena_ref: Node = null
var opponent_ref: MugenFighter = null

var stateno: String = "0"
var state_time: int = 0
var state_type: String = "S"
var state_movetype: String = "I"
var state_physics: String = "S"

var anim_id: String = "0"
var anim_frames: Array = []
var anim_loop: int = 0
var anim_elem: int = 1
var anim_tick: int = 0
var anim_ended: bool = false

var vel: Vector2 = Vector2.ZERO
var facing: float = 1.0
var sprite_scale: Vector2 = Vector2.ONE
var angle_scale: Vector2 = Vector2.ONE
var _bind_ticks: int = 0
var _bind_offset: Vector2 = Vector2.ZERO
var _bind_target_node: Node2D = null
var _vars: Dictionary = {}
var _fvars: Dictionary = {}
var _palfx_ticks: int = 0
var _palfx_color: Color = Color.WHITE
var _explicit_trans: String = ""
var _explicit_alpha: float = 1.0
var _assert_noshadow: bool = false
var _assert_invisible: bool = false
var _anim_elem_time: int = 0
var _dyn_angle_deg: float = 0.0

var hp: float = 1250.0
var max_hp: float = 1250.0
var power: float = 3000.0
var max_power: float = 3000.0
var pause_ticks: int = 0
var hitstun_ticks: int = 0
var floor_y: float = 0.0

var _afterimage_ticks: int = 0
var _afterimage_col: Color = Color(0.25, 0.55, 1.0, 0.72)
var _active_hitdef: Dictionary = {}
var _hit_this_state: bool = false
var _hit_rearm_key: String = ""
var _fired_ctrls: Dictionary = {}

var _sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _mat_add: CanvasItemMaterial = null
var _mat_sub: CanvasItemMaterial = null
var _snd_players: Array[AudioStreamPlayer] = []
var _snd_cursor: int = 0
var _dead: bool = false
var _helper_life_ticks: int = 0
var _anim_ended_ticks: int = 0
var _state_has_cs: bool = false
var ctrl_available: bool = false
var invuln_ticks: int = 0
var invuln_attr: String = ""
var defence_multiplier: float = 1.0
var _posfreeze_ticks: int = 0


func init_fighter(mdata: MugenData, arena: Node, start_sd: String = "0", helper_mode: bool = false, helper_scale: Vector2 = Vector2.ONE, f_sign: float = 1.0, h_id: int = 0) -> void:
	data = mdata
	arena_ref = arena
	is_helper = helper_mode
	helper_id = h_id
	if not is_helper:
		root_fighter = self
		parent_fighter = self
		owner_fighter = self
	sprite_scale = helper_scale if is_helper else data.char_scale
	angle_scale = Vector2.ONE
	facing = f_sign
	floor_y = global_position.y

	_mat_add = CanvasItemMaterial.new()
	_mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mat_sub = CanvasItemMaterial.new()
	_mat_sub.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB

	if not is_helper:
		_shadow = Sprite2D.new()
		_shadow.z_index = -5
		var im := Image.create(64, 18, false, Image.FORMAT_RGBA8)
		for y in 18:
			for x in 64:
				var dx := (x - 31.5) / 30.0
				var dy := (y - 8.5) / 7.5
				var d := dx * dx + dy * dy
				if d <= 1.0:
					im.set_pixel(x, y, Color(0, 0, 0, (1.0 - d) * 0.5))
		_shadow.texture = ImageTexture.create_from_image(im)
		add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	for _k in 6:
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -3.0
		add_child(ap)
		_snd_players.append(ap)

	enter_state(start_sd)


func enter_state(new_sd: String) -> void:
	var sd := data.get_statedef(new_sd)
	if sd.is_empty():
		if is_helper:
			_dead = true
			queue_free()
			return
		new_sd = str(data.moves.get("idle", "0"))
		sd = data.get_statedef(new_sd)
	stateno = new_sd
	ctrl_available = int(sd.get("source_ctrl", -1)) != 0 if sd.has("source_ctrl") else new_sd in [str(data.moves.get("idle", "0")), str(data.moves.get("walk", "20")), "0", "11", "12", "20"]
	state_time = 0
	state_type = str(sd.get("type", "S"))
	state_movetype = str(sd.get("movetype", "I"))
	state_physics = str(sd.get("physics", "S"))
	anim_ended = false
	_anim_ended_ticks = 0
	_state_has_cs = false
	for cc in sd.get("ctrls", []):
		if str(cc.get("type", "")) in ["changestate", "selfstate"]:
			_state_has_cs = true
			break
	_active_hitdef = {}
	_hit_this_state = false
	_hit_rearm_key = ""
	_fired_ctrls.clear()
	_bind_ticks = 0
	_bind_target_node = null
	_dyn_angle_deg = 0.0
	angle_scale = Vector2.ONE
	_explicit_trans = ""
	_explicit_alpha = 1.0

	if sd.has("sprpriority"):
		z_index = int(sd.get("sprpriority", 2)) * 2
	var vs = sd.get("velset", null)
	if vs is Array and vs.size() >= 2:
		vel = Vector2(float(vs[0]) * facing, float(vs[1]))
	var a = sd.get("anim", null)
	if a != null and str(a) != "":
		set_anim(str(a))
	elif stateno == str(data.moves.get("idle", "0")) or stateno == "0":
		set_anim(str(data.moves.get("idle", "0")))
	elif stateno == str(data.moves.get("walk", "20")) or stateno == "20":
		set_anim(str(data.moves.get("walk", "20")))
	else:
		_draw_frame()
	state_changed.emit(stateno, str(sd.get("label", "")))


func set_anim(new_aid: String, start_elem: int = 1) -> void:
	var act := data.get_action(new_aid)
	if act.is_empty():
		return
	anim_id = new_aid
	anim_frames = act.get("frames", [])
	anim_loop = int(act.get("loop_start", 0))
	anim_elem = clampi(start_elem, 1, maxi(1, anim_frames.size()))
	anim_tick = 0
	_anim_elem_time = 0
	anim_ended = false
	_draw_frame()


func play_snd(key: String, vol: float = 255.0) -> void:
	if _snd_players.is_empty():
		return
	var stream := data.get_sound(key)
	if stream == null:
		return
	var ap := _snd_players[_snd_cursor]
	_snd_cursor = (_snd_cursor + 1) % _snd_players.size()
	ap.stream = stream
	ap.volume_db = linear_to_db(clampf(vol / 255.0, 0.05, 1.25))
	ap.play()


func stop_all_snd() -> void:
	for ap in _snd_players:
		ap.stop()


func get_active_clsn2() -> Array:
	if anim_frames.is_empty() or anim_elem < 1 or anim_elem > anim_frames.size():
		return []
	var fr: Dictionary = anim_frames[anim_elem - 1]
	return fr.get("c2", [])


func step_tick() -> void:
	if _dead:
		return
	if invuln_ticks > 0:
		invuln_ticks -= 1
		if invuln_ticks == 0: invuln_attr = ""
	if _posfreeze_ticks > 0: _posfreeze_ticks -= 1
	if pause_ticks > 0:
		pause_ticks -= 1
		return

	_assert_noshadow = false
	_assert_invisible = false

	if hitstun_ticks > 0:
		hitstun_ticks -= 1
		_step_physics()
		_step_anim()
		if hitstun_ticks == 0 and hp > 0.0:
			enter_state(str(data.moves.get("idle", "0")))
		return

	var prev_sd := stateno
	var sd := data.get_statedef(stateno)
	var ctrls: Array = sd.get("ctrls", [])
	for idx in ctrls.size():
		var c: Dictionary = ctrls[idx]
		if not _should_fire_ctrl(c, idx):
			continue
		_exec_ctrl(c, idx)
		if not is_inside_tree() or _dead:
			return
		if stateno != prev_sd:
			break

	if _bind_ticks > 0 and is_instance_valid(_bind_target_node):
		global_position = _bind_target_node.global_position + _bind_offset
		_bind_ticks -= 1
	else:
		_step_physics()

	if _shadow != null:
		_shadow.visible = not _assert_noshadow
	if _sprite != null:
		if _assert_invisible:
			_sprite.visible = false
		elif _palfx_ticks > 0:
			_palfx_ticks -= 1
			if _palfx_ticks > 0:
				_sprite.modulate = Color(_palfx_color.r, _palfx_color.g, _palfx_color.b, _explicit_alpha)
			else:
				_sprite.modulate = Color(1.0, 1.0, 1.0, _explicit_alpha)

	if _afterimage_ticks > 0:
		_afterimage_ticks -= 1
		if state_time % 3 == 0:
			_spawn_afterimage_ghost()

	_check_clsn_hit()
	_step_anim()
	state_time += 1
	_anim_elem_time += 1
	if is_helper:
		_helper_life_ticks += 1
		if _helper_life_ticks > 1200:
			_dead = true
			queue_free()
			return

	var idle_sd := str(data.moves.get("idle", "0"))
	var walk_sd := str(data.moves.get("walk", "20"))
	var dash_sd := str(data.moves.get("dash", "100"))
	if not is_helper:
		var is_base_loco := stateno in [idle_sd, walk_sd, "0", "20", "70000", "70020"]
		if not is_base_loco:
			# Recover stuck crouch / dash / whiff-only / missing-target / long-ended states!
			var is_dash := stateno in [dash_sd, "60", "66", "70", "100", "105", "2060", "2070", "70060", "70070"]
			var is_charge := stateno in ["500", "115"]
			var is_big_ult := stateno in ["3000", "3010", "3015", "73000", "73002"]
			if stateno == "11" and state_time >= 14:
				enter_state(idle_sd)
				return
			if is_dash and state_time >= 28 and global_position.y >= floor_y - 2.0:
				vel.x = 0.0
				enter_state(idle_sd)
				return
			if anim_ended:
				_anim_ended_ticks += 1
				var wait_cap := 160 if is_big_ult else 22
				if not is_charge and global_position.y >= floor_y - 2.0:
					if (not _state_has_cs and _anim_ended_ticks >= 3) or _anim_ended_ticks >= wait_cap:
						enter_state(idle_sd)
						return
			var max_st := 460 if is_big_ult else 240
			if not is_charge and state_time > max_st:
				global_position.y = floor_y
				vel = Vector2.ZERO
				enter_state(idle_sd)


func _cmp_val(lhs: float, op: String, rhs: float) -> bool:
	match op:
		"=": return is_equal_approx(lhs, rhs)
		"!=": return not is_equal_approx(lhs, rhs)
		"<": return lhs < rhs
		"<=": return lhs <= rhs
		">": return lhs > rhs
		">=": return lhs >= rhs
	return false


func _eval_trig_group(trig: Dictionary) -> bool:
	if trig.is_empty():
		return false
	if trig.has("always") and not bool(trig["always"]):
		return false
	if trig.has("hit_over") and hitstun_ticks > 0:
		return false
	if trig.has("time_var_eq"):
		var tv: Array = trig["time_var_eq"]
		var expected_tick := int(tv[2]) if int(_vars.get(int(tv[0]), 0)) == int(tv[1]) else int(tv[3])
		if state_time != expected_tick: return false
	if trig.has("not_movecontact") and _hit_this_state:
		return false
	if trig.has("on_hit") and not _hit_this_state:
		return false
	if trig.has("is_helper") and bool(trig["is_helper"]) != is_helper:
		return false
	if trig.has("time_eq") and state_time != int(trig["time_eq"]):
		return false
	if trig.has("time_range"):
		var t_rng: Array = trig["time_range"]
		if state_time < int(t_rng[0]) or state_time > int(t_rng[1]):
			return false
	if trig.has("time_gt") and state_time <= int(trig["time_gt"]):
		return false
	if trig.has("time_ge") and state_time < int(trig["time_ge"]):
		return false
	if trig.has("time_lt") and state_time >= int(trig["time_lt"]):
		return false
	if trig.has("time_le") and state_time > int(trig["time_le"]):
		return false
	if trig.has("time_mod"):
		var tm: Array = trig["time_mod"]
		if int(tm[0]) <= 0 or (state_time % int(tm[0])) != int(tm[1]):
			return false
	if trig.has("elem_eq") and (anim_elem != int(trig["elem_eq"]) or anim_tick != 0):
		return false
	if trig.has("elem_time"):
		var et: Array = trig["elem_time"]
		if anim_elem != int(et[0]) or not _cmp_val(float(_anim_elem_time), str(et[1]), float(et[2])):
			return false
	if trig.has("anim_end") and not anim_ended:
		return false
	if trig.has("stateno_cmp"):
		for sc in trig["stateno_cmp"]:
			var eq := (stateno == str(sc[1]))
			if str(sc[0]) == "=" and not eq: return false
			if str(sc[0]) == "!=" and eq: return false
	if trig.has("root_stateno_cmp"):
		var rf := root_fighter if is_instance_valid(root_fighter) else self
		for rsc in trig["root_stateno_cmp"]:
			var eq := (rf.stateno == str(rsc[1]))
			if str(rsc[0]) == "=" and not eq: return false
			if str(rsc[0]) == "!=" and eq: return false
	if trig.has("parent_stateno_cmp"):
		var pf := parent_fighter if is_instance_valid(parent_fighter) else self
		for psc in trig["parent_stateno_cmp"]:
			var eq := (pf.stateno == str(psc[1]))
			if str(psc[0]) == "=" and not eq: return false
			if str(psc[0]) == "!=" and eq: return false
	if trig.has("var_cmp"):
		for vc in trig["var_cmp"]:
			if not _cmp_val(float(_vars.get(int(vc[0]), 0)), str(vc[1]), float(vc[2])):
				return false
	if trig.has("root_var_cmp"):
		var rf := root_fighter if is_instance_valid(root_fighter) else self
		for vc in trig["root_var_cmp"]:
			if not _cmp_val(float(rf._vars.get(int(vc[0]), 0)), str(vc[1]), float(vc[2])):
				return false
	if trig.has("pos_y_cmp"):
		var rel_y := (global_position.y - floor_y) / MUGEN_SCALE
		for pc in trig["pos_y_cmp"]:
			var p_op := str(pc[0])
			var p_val := float(pc[1])
			# Grounded landing idiom ("pos y > 0") never triggers when floor is clamped to <= floor_y!
			if p_op == ">" and is_equal_approx(p_val, 0.0):
				if global_position.y >= floor_y - 1.0 and state_time >= 14 and vel.y >= 0.0:
					continue
				return false
			if not _cmp_val(rel_y, p_op, p_val):
				return false
	if trig.has("vel_cmp"):
		for vl in trig["vel_cmp"]:
			var cur := vel.x * facing if str(vl[0]) == "x" else vel.y
			if not _cmp_val(cur, str(vl[1]), float(vl[2])):
				return false
	if trig.has("p2dist_x_cmp") and opponent_ref != null and is_instance_valid(opponent_ref):
		var dx := (opponent_ref.global_position.x - global_position.x) * facing / MUGEN_SCALE
		for dc in trig["p2dist_x_cmp"]:
			if not _cmp_val(dx, str(dc[0]), float(dc[1])):
				return false
	if trig.has("p2dist_y_cmp") and opponent_ref != null and is_instance_valid(opponent_ref):
		var dy := (opponent_ref.global_position.y - global_position.y) / MUGEN_SCALE
		for dc in trig["p2dist_y_cmp"]:
			if not _cmp_val(dy, str(dc[0]), float(dc[1])):
				return false
	if trig.has("numexplod_zero") and arena_ref != null and arena_ref.has_method("count_explods_by_id"):
		for eid in trig["numexplod_zero"]:
			if int(arena_ref.count_explods_by_id(int(eid))) > 0:
				return false
	if trig.has("numexplod_pos") and arena_ref != null and arena_ref.has_method("count_explods_by_id"):
		for eid in trig["numexplod_pos"]:
			if int(arena_ref.count_explods_by_id(int(eid))) <= 0:
				return false
	if trig.has("numhelper_zero") and arena_ref != null and arena_ref.has_method("count_helpers_by_id"):
		for hid in trig["numhelper_zero"]:
			if int(arena_ref.count_helpers_by_id(int(hid))) > 0:
				return false
	if trig.has("numhelper_pos") and arena_ref != null and arena_ref.has_method("count_helpers_by_id"):
		for hid in trig["numhelper_pos"]:
			if int(arena_ref.count_helpers_by_id(int(hid))) <= 0:
				return false
	if trig.has("helper_dist_x_lt") and arena_ref != null and arena_ref.has_method("find_helper_by_id"):
		var hd: Array = trig["helper_dist_x_lt"]
		var other: Node2D = arena_ref.find_helper_by_id(int(hd[0]))
		if other == null or absf(global_position.x - other.global_position.x) / MUGEN_SCALE >= float(hd[1]):
			return false
	if trig.has("helper_dist_y_lt") and arena_ref != null and arena_ref.has_method("find_helper_by_id"):
		var hd: Array = trig["helper_dist_y_lt"]
		var other: Node2D = arena_ref.find_helper_by_id(int(hd[0]))
		if other == null or absf(global_position.y - other.global_position.y) / MUGEN_SCALE >= float(hd[1]):
			return false
	if trig.has("random_lt") and randi() % 1000 >= int(trig["random_lt"]):
		return false
	return true


func _should_fire_ctrl(c: Dictionary, idx: int) -> bool:
	var c_type := str(c.get("type", ""))
	if c_type == "destroyself":
		if not is_helper:
			return false
		# Guard compiler-dropped triggers that turned into {"always": true} (e.g. Boruto helpers)
		var ts_arr: Array = c.get("trigs", [])
		if ts_arr.size() == 1 and ts_arr[0] is Dictionary and ts_arr[0].size() == 1 and bool(ts_arr[0].get("always", false)):
			return false

	var matched := false
	var is_continuous_group := false
	var is_timemod_group := false
	if c.has("trigs"):
		var tlist: Array = c["trigs"]
		for g_idx in tlist.size():
			var tg: Dictionary = tlist[g_idx]
			if _eval_trig_group(tg):
				matched = true
				is_timemod_group = tg.has("time_mod")
				is_continuous_group = (not is_timemod_group) and not (tg.has("time_eq") or tg.has("elem_eq") or tg.has("anim_end"))
				break
	elif c.has("trig"):
		var tg: Dictionary = c["trig"]
		if _eval_trig_group(tg):
			matched = true
			is_timemod_group = tg.has("time_mod")
			is_continuous_group = (not is_timemod_group) and not (tg.has("time_eq") or tg.has("elem_eq") or tg.has("anim_end"))

	if not matched:
		return false
	if is_timemod_group:
		var km := "%d_tm%d" % [idx, state_time]
		if _fired_ctrls.has(km):
			return false
		_fired_ctrls[km] = true
		return true

	if is_continuous_group:
		if c_type in ["angledraw", "bindtoparent", "bindtoroot", "afterimage", "bgpalfx", "modifyexplod", "velset", "veladd", "velmul", "varadd", "fvaradd", "assertspecial", "statetypeset", "changestate", "selfstate", "destroyself", "turn", "hitdef"]:
			return true
		if c_type in ["playsnd", "explod", "helper", "superpause", "poweradd", "envshake", "removeexplod", "varset", "fvarset", "palfx", "allpalfx", "trans", "stopsnd", "targetstate", "targetlifeadd", "lifeadd", "zoom"]:
			if _fired_ctrls.has(idx):
				return false
			_fired_ctrls[idx] = true
			return true
	else:
		var k := "%d_t%d_e%d" % [idx, state_time, anim_elem]
		if _fired_ctrls.has(k):
			return false
		_fired_ctrls[k] = true
		return true
	return true


func _exec_ctrl(c: Dictionary, idx: int = 0) -> void:
	var t := str(c.get("type", ""))
	match t:
		"playsnd":
			play_snd(str(c.get("snd", "")), float(c.get("vol", 255.0)))
		"stopsnd":
			stop_all_snd()
		"explod":
			if arena_ref and arena_ref.has_method("spawn_explod"):
				arena_ref.spawn_explod(data, c, self, opponent_ref, facing)
		"modifyexplod":
			if arena_ref and arena_ref.has_method("modify_explods_by_id"):
				arena_ref.modify_explods_by_id(int(c.get("id", 0)), c, facing)
		"removeexplod":
			if arena_ref and arena_ref.has_method("remove_explods_by_id"):
				arena_ref.remove_explods_by_id(int(c.get("id", -1)), self)
		"helper":
			if arena_ref and arena_ref.has_method("spawn_helper"):
				arena_ref.spawn_helper(data, c, self, opponent_ref, facing)
		"bindtoparent":
			if is_helper and is_instance_valid(parent_fighter):
				var p_arr: Array = c.get("pos", [0.0, 0.0])
				_bind_ticks = maxi(1, int(c.get("time", 1)))
				_bind_target_node = parent_fighter
				_bind_offset = Vector2(float(p_arr[0]) * parent_fighter.facing * MUGEN_SCALE, float(p_arr[1]) * MUGEN_SCALE)
		"bindtoroot":
			if is_helper and is_instance_valid(root_fighter):
				var p_arr: Array = c.get("pos", [0.0, 0.0])
				_bind_ticks = maxi(1, int(c.get("time", 1)))
				_bind_target_node = root_fighter
				_bind_offset = Vector2(float(p_arr[0]) * root_fighter.facing * MUGEN_SCALE, float(p_arr[1]) * MUGEN_SCALE)
		"targetbind":
			if opponent_ref != null and is_instance_valid(opponent_ref) and _hit_this_state:
				var tb: Array = c.get("pos", [32.0, 0.0])
				opponent_ref.global_position = global_position + Vector2(float(tb[0]) * facing * MUGEN_SCALE, float(tb[1]) * MUGEN_SCALE)
		"targetstate":
			if opponent_ref != null and is_instance_valid(opponent_ref) and _hit_this_state:
				var ts := str(c.get("value", ""))
				if data.statedefs.has(ts):
					opponent_ref.enter_state(ts)
		"targetlifeadd":
			if opponent_ref != null and is_instance_valid(opponent_ref) and not opponent_ref.is_dummy:
				opponent_ref.hp = clampf(opponent_ref.hp + float(c.get("value", 0.0)), 0.0, opponent_ref.max_hp)
		"lifeadd":
			if not is_dummy:
				hp = clampf(hp + float(c.get("value", 0.0)), 0.0, max_hp)
		"varset":
			_vars[int(c.get("v", 0))] = int(c.get("value", 0))
		"varadd":
			var vi := int(c.get("v", 0))
			_vars[vi] = int(_vars.get(vi, 0)) + int(c.get("value", 0))
		"ctrlset":
			ctrl_available = int(c.get("value", "0")) != 0
		"nothitby":
			invuln_ticks = maxi(invuln_ticks, int(c.get("time", "1")))
			invuln_attr = str(c.get("value", "SCA,NA,SA,HA,NP,SP,HP,NT,ST,HT,AA,AP,AT"))
		"hitby":
			# Gojo's source HitBy controller accepts the complete SCA attack set.
			invuln_attr = ""
		"posfreeze":
			_posfreeze_ticks = maxi(_posfreeze_ticks, int(c.get("value", c.get("time", "1"))))
		"playerpush":
			set_meta("mugen_playerpush", int(c.get("value", "1")) != 0)
		"parentvarset":
			var parent := parent_fighter if is_instance_valid(parent_fighter) else root_fighter
			if is_instance_valid(parent): parent._vars[int(c.get("v", "0"))] = int(c.get("value", "0"))
		"varrandom":
			var bounds := str(c.get("range", "0,0")).split(",")
			if bounds.size() >= 2:
				_vars[int(c.get("v", "0"))] = randi_range(int(bounds[0]), int(bounds[1]))
		"varrangeset":
			var count := int(c.get("num", "0"))
			var start := int(c.get("first", "0"))
			for vi in count: _vars[start + vi] = int(c.get("value", "0"))
			var fcount := int(c.get("fnum", "0"))
			var fstart := int(c.get("ffirst", "0"))
			for fi in fcount: _fvars[fstart + fi] = float(c.get("fvalue", "0"))
		"defencemulset":
			defence_multiplier = float(c.get("value", "1"))
		"afterimagetime":
			_afterimage_ticks = maxi(_afterimage_ticks, int(c.get("time", "1")) * 3)
		"fvarset":
			_fvars[int(c.get("fv", 0))] = float(c.get("value", 0.0))
		"fvaradd":
			var fvi := int(c.get("fv", 0))
			_fvars[fvi] = float(_fvars.get(fvi, 0.0)) + float(c.get("value", 0.0))
		"turn":
			if opponent_ref != null and is_instance_valid(opponent_ref):
				facing = 1.0 if opponent_ref.global_position.x >= global_position.x else -1.0
				_draw_frame()
		"statetypeset":
			if c.has("statetype"): state_type = str(c["statetype"])
			if c.has("movetype"): state_movetype = str(c["movetype"])
			if c.has("physics"): state_physics = str(c["physics"])
		"assertspecial":
			var fls: Array = c.get("flags", [str(c.get("flag", ""))])
			for fl in fls:
				var s := str(fl).to_lower()
				if s == "noshadow": _assert_noshadow = true
				elif s == "invisible": _assert_invisible = true
		"palfx":
			_palfx_ticks = int(c.get("time", 4))
			var pa: Array = c.get("add", [0, 0, 0])
			var pm: Array = c.get("mul", [256, 256, 256])
			var r := clampf((float(pm[0]) / 256.0) + float(pa[0]) / 220.0, 0.15, 2.2)
			var g := clampf((float(pm[1]) / 256.0) + float(pa[1]) / 220.0, 0.15, 2.2)
			var b := clampf((float(pm[2]) / 256.0) + float(pa[2]) / 220.0, 0.15, 2.2)
			_palfx_color = Color(r, g, b, _explicit_alpha)
			if _sprite != null:
				_sprite.modulate = _palfx_color
		"allpalfx":
			if arena_ref and arena_ref.has_method("trigger_allpalfx"):
				arena_ref.trigger_allpalfx(c.get("add", [0, 0, 0]), int(c.get("time", 6)))
		"zoom":
			if arena_ref and arena_ref.has_method("trigger_zoom"):
				arena_ref.trigger_zoom(float(c.get("scale", 1.0)))
		"trans":
			_explicit_trans = str(c.get("trans", "default")).strip_edges().to_lower()
			if c.has("alpha"):
				var aa: Array = c["alpha"]
				_explicit_alpha = clampf(float(aa[0]) / 256.0, 0.08, 1.0)
			_apply_blend_material()
		"angledraw":
			var sx := angle_scale.x
			var sy := angle_scale.y
			if c.has("sx_base"):
				sx = float(c["sx_base"]) + float(state_time) * float(c.get("sx_rate", 0.0))
			if c.has("sy_base"):
				sy = float(c["sy_base"]) + float(state_time) * float(c.get("sy_rate", 0.0))
			angle_scale = Vector2(sx, sy)
			if c.has("ang_base"):
				_dyn_angle_deg = float(c["ang_base"]) + float(state_time) * float(c.get("ang_rate", 0.0))
			elif c.has("angle"):
				_dyn_angle_deg = float(c["angle"])
			_draw_frame()
		"afterimage":
			_afterimage_ticks = maxi(_afterimage_ticks, int(c.get("time", 6)) * 3)
			var pa: Array = c.get("paladd", [0, 0, 0])
			_afterimage_col = Color(clampf(0.4 + float(pa[0]) / 255.0, 0.1, 1.0), clampf(0.4 + float(pa[1]) / 255.0, 0.1, 1.0), clampf(0.6 + float(pa[2]) / 255.0, 0.1, 1.0), 0.68)
		"velset":
			if c.has("chase_x") and arena_ref and arena_ref.has_method("find_helper_by_id"):
				var cx: Array = c["chase_x"]
				var o: Node2D = arena_ref.find_helper_by_id(int(cx[0]))
				if o != null: vel.x = clampf(((o.global_position.x - global_position.x) / MUGEN_SCALE) / maxf(1.0, float(cx[1])), -22.0, 22.0)
			elif c.has("x"):
				var vx := float(c["x"])
				if absf(vx) <= 35.0:
					vel.x = vx * facing
				elif c.has("chase_y") and arena_ref and arena_ref.has_method("find_helper_by_id"):
					# Compiler dropped helper(ID),pos x expression and left raw helper ID as x!
					var cy_ref: Array = c["chase_y"]
					var o2: Node2D = arena_ref.find_helper_by_id(int(cy_ref[0]))
					if o2 != null: vel.x = clampf(((o2.global_position.x - global_position.x) / MUGEN_SCALE) / maxf(1.0, float(cy_ref[1])), -22.0, 22.0)
			if c.has("chase_y") and arena_ref and arena_ref.has_method("find_helper_by_id"):
				var cy: Array = c["chase_y"]
				var o: Node2D = arena_ref.find_helper_by_id(int(cy[0]))
				if o != null: vel.y = clampf(((o.global_position.y - global_position.y) / MUGEN_SCALE) / maxf(1.0, float(cy[1])), -22.0, 22.0)
			elif c.has("y"):
				var vy := float(c["y"])
				if absf(vy) <= 35.0:
					vel.y = vy
		"veladd":
			if c.has("x"):
				var ax := float(c["x"])
				if absf(ax) <= 35.0:
					vel.x += ax * facing
				elif c.has("chase_y") and arena_ref and arena_ref.has_method("find_helper_by_id"):
					var cy_ref: Array = c["chase_y"]
					var o2: Node2D = arena_ref.find_helper_by_id(int(cy_ref[0]))
					if o2 != null: vel.x += clampf(((o2.global_position.x - global_position.x) / MUGEN_SCALE) / maxf(1.0, float(cy_ref[1])), -6.0, 6.0)
			if c.has("y"):
				var ay := float(c["y"])
				if absf(ay) <= 35.0:
					vel.y += ay
		"velmul":
			if c.has("x"): vel.x *= float(c["x"])
			if c.has("y"): vel.y *= float(c["y"])
		"posadd":
			if c.has("p2dist_x_add") and opponent_ref != null and is_instance_valid(opponent_ref) and state_time == 0:
				var dx_m := (opponent_ref.global_position.x - global_position.x) / MUGEN_SCALE
				var step_x := clampf(dx_m + float(c["p2dist_x_add"]) * facing, -260.0, 260.0)
				global_position.x += step_x * MUGEN_SCALE
			elif c.has("x"):
				global_position.x += float(c["x"]) * facing * MUGEN_SCALE
			if c.has("y"):
				global_position.y += float(c["y"]) * MUGEN_SCALE
		"posset":
			if c.has("y") and float(c["y"]) == 0.0:
				global_position.y = floor_y
		"hitdef", "projectile":
			var rk := "%d_e%d_t%d" % [idx, anim_elem, int(state_time / 8.0)]
			if rk != _hit_rearm_key:
				_hit_rearm_key = rk
				# Re-arm multi-hit moves when a new HitDef fires on a new element or timemod interval!
				if _hit_this_state and (anim_elem > 1 or state_time > 0):
					var is_not_mc := false
					for tg in c.get("trigs", []):
						if tg.has("not_movecontact"): is_not_mc = true
					if not is_not_mc:
						_hit_this_state = false
			_active_hitdef = c
			if t == "projectile" and arena_ref and arena_ref.has_method("spawn_projectile_fx"):
				arena_ref.spawn_projectile_fx(data, c, self, opponent_ref, facing)
		"envshake":
			if arena_ref and arena_ref.has_method("trigger_envshake"):
				arena_ref.trigger_envshake(int(c.get("time", 10)), float(c.get("ampl", 5.0)))
		"bgpalfx":
			if arena_ref and arena_ref.has_method("trigger_bgpalfx"):
				var rgb: Array = c.get("add", [0, 0, 0])
				if bool(c.get("use_var", false)):
					var vval := int(_vars.get(int(c.get("var_idx", 12)), -100))
					rgb = [vval, vval, vval]
				arena_ref.trigger_bgpalfx(rgb, int(c.get("time", 2)))
		"superpause":
			if c.has("snd"):
				play_snd(str(c["snd"]), 255.0)
			if arena_ref and arena_ref.has_method("trigger_superpause"):
				arena_ref.trigger_superpause(self, int(c.get("time", 20)), int(c.get("movetime", 0)))
		"poweradd":
			if not is_helper:
				power = clampf(power + float(c.get("value", 0)), 0.0, max_power)
		"changeanim":
			var ca := str(c.get("value", "0"))
			var ce := int(c.get("elem", 1))
			var ca_key := "ca_%d" % idx
			if ca != anim_id or (ce > 1 and not _fired_ctrls.has(ca_key)):
				_fired_ctrls[ca_key] = true
				set_anim(ca, ce)
		"changestate", "selfstate":
			var tgt := str(c.get("value", "0"))
			if c.has("value_air") and global_position.y < floor_y - 2.0:
				tgt = str(c["value_air"])
			if is_helper and tgt == "0":
				if arena_ref and arena_ref.has_method("remove_explods_by_owner"):
					arena_ref.remove_explods_by_owner(self)
				_dead = true
				queue_free()
				return
			if tgt == "0" or data.statedefs.has(tgt):
				enter_state(tgt)
				if c.has("ctrl"):
					ctrl_available = int(c["ctrl"]) != 0
			elif not is_helper:
				enter_state(str(data.moves.get("idle", "0")))
		"destroyself":
			if is_helper:
				if bool(c.get("removeexplods", false)) and arena_ref and arena_ref.has_method("remove_explods_by_owner"):
					arena_ref.remove_explods_by_owner(self)
				_dead = true
				queue_free()


func _apply_blend_material() -> void:
	if _sprite == null:
		return
	var ft := ""
	var fr: Dictionary = {}
	if anim_elem >= 1 and anim_elem <= anim_frames.size():
		fr = anim_frames[anim_elem - 1]
		ft = str(fr.get("t", "")).to_upper()
	var mode := _explicit_trans
	var alpha_v := _explicit_alpha
	if fr.has("as"):
		alpha_v = clampf(float(fr["as"]) / 256.0, 0.05, 1.0) * _explicit_alpha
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


func _spawn_afterimage_ghost() -> void:
	if _sprite == null or _sprite.texture == null or arena_ref == null:
		return
	var g := Sprite2D.new()
	g.texture = _sprite.texture
	g.centered = false
	g.offset = _sprite.offset
	g.scale = _sprite.scale
	g.global_position = _sprite.global_position
	g.modulate = _afterimage_col
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g.z_index = z_index - 1
	arena_ref.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.25)
	tw.tween_callback(g.queue_free)


func _step_physics() -> void:
	if _posfreeze_ticks > 0:
		return
	vel.x = clampf(vel.x, -26.0, 26.0)
	vel.y = clampf(vel.y, -26.0, 26.0)
	global_position += vel * MUGEN_SCALE
	if state_physics == "S":
		vel.x *= 0.85
	elif state_physics == "A" or (not is_helper and global_position.y < floor_y):
		vel.y += 0.44

	if not is_helper:
		global_position.x = clampf(global_position.x, -460.0, 460.0)
		if global_position.y > floor_y:
			global_position.y = floor_y
			vel.y = 0.0
			var jump_sd := str(data.moves.get("jump", "40"))
			if stateno in [jump_sd, "40", "41", "50", "51", "70080"]:
				enter_state(str(data.moves.get("idle", "0")))
		if _shadow:
			_shadow.position = Vector2(0.0, floor_y - global_position.y)


func _step_anim() -> void:
	if anim_frames.is_empty():
		return
	if anim_elem < 1 or anim_elem > anim_frames.size():
		anim_elem = 1
	var fr: Dictionary = anim_frames[anim_elem - 1]
	var dur := int(fr.get("d", 1))
	if dur == 0:
		if anim_elem >= anim_frames.size():
			anim_ended = true
			anim_elem = clampi(anim_loop + 1, 1, anim_frames.size())
		else:
			anim_elem += 1
		_anim_elem_time = 0
		_draw_frame()
	elif dur > 0:
		anim_tick += 1
		if anim_tick >= dur:
			anim_tick = 0
			if anim_elem >= anim_frames.size():
				anim_ended = true
				anim_elem = clampi(anim_loop + 1, 1, anim_frames.size())
			else:
				anim_elem += 1
			_anim_elem_time = 0
			_draw_frame()


func _draw_frame() -> void:
	if _sprite == null or anim_frames.is_empty() or anim_elem < 1 or anim_elem > anim_frames.size():
		return
	var fr: Dictionary = anim_frames[anim_elem - 1]
	var g := int(fr.get("g", -1))
	var i := int(fr.get("i", -1))
	if g < 0:
		_sprite.visible = false
		return
	var tex := data.get_texture(g, i)
	if tex == null:
		_sprite.visible = false
		return
	_sprite.visible = not _assert_invisible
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

	var sx := MUGEN_SCALE * sprite_scale.x * angle_scale.x * f_sx * facing * (-1.0 if fh else 1.0)
	var sy := MUGEN_SCALE * sprite_scale.y * angle_scale.y * f_sy * (-1.0 if fv else 1.0)
	_sprite.scale = Vector2(sx, sy)
	_sprite.offset = Vector2(-ax + fx, -ay + fy)
	_sprite.rotation_degrees = (_dyn_angle_deg + f_ang) * facing
	_apply_blend_material()


func _check_clsn_hit() -> void:
	if _active_hitdef.is_empty() or _hit_this_state:
		return
	var target := opponent_ref
	if target == null and is_instance_valid(root_fighter):
		target = root_fighter.opponent_ref
	if target == null or not is_instance_valid(target):
		return
	if target.invuln_ticks > 0:
		return
	if anim_frames.is_empty() or anim_elem < 1 or anim_elem > anim_frames.size():
		return

	var fr: Dictionary = anim_frames[anim_elem - 1]
	var c1: Array = fr.get("c1", [])
	var c2: Array = target.get_active_clsn2()
	var target_rects: Array[Rect2] = []
	if not c2.is_empty():
		for b2 in c2:
			target_rects.append(target._world_rect(b2))
	else:
		target_rects.append(Rect2(target.global_position + Vector2(-32, -120), Vector2(64, 120)))

	var hit := false
	if not c1.is_empty():
		for b1 in c1:
			var r1 := _world_rect(b1)
			for r2 in target_rects:
				if r1.intersects(r2):
					hit = true
					break
			if hit:
				break
	elif is_helper and global_position.distance_to(target.global_position + Vector2(0, -45)) < 130.0:
		hit = true

	if hit:
		_hit_this_state = true
		var dmg := float(_active_hitdef.get("damage", 25.0))
		var hs := str(_active_hitdef.get("hitsound", ""))
		if not hs.is_empty():
			play_snd(hs, 255.0)
		if _active_hitdef.has("spark_anim") and arena_ref and arena_ref.has_method("spawn_explod"):
			var sxy: Array = _active_hitdef.get("sparkxy", [0.0, -30.0])
			arena_ref.spawn_explod(data, {
				"anim": str(_active_hitdef["spark_anim"]),
				"pos": [float(sxy[0]), float(sxy[1])],
				"postype": "p2", "ontop": true, "bindtime": 0, "removetime": -2,
			}, self, target, facing)
		var pt: Array = _active_hitdef.get("pausetime", [6, 8])
		pause_ticks = int(pt[0])
		target.receive_mugen_hit(_active_hitdef, facing, int(pt[1]))
		var st := int(_active_hitdef.get("shake_time", 0))
		if st > 0 and arena_ref and arena_ref.has_method("trigger_envshake"):
			arena_ref.trigger_envshake(st, float(_active_hitdef.get("shake_ampl", 5.0)))
		if is_instance_valid(root_fighter) and root_fighter != self:
			root_fighter.hit_dealt.emit(dmg, true)
		else:
			hit_dealt.emit(dmg, true)
		# Authentic p1stateno transition on hit (e.g. throws & Luffy Gear 5 chains!)
		if not is_helper and _active_hitdef.has("p1stateno"):
			var p1s := str(_active_hitdef["p1stateno"])
			if data.statedefs.has(p1s):
				enter_state(p1s)


func _world_rect(b: Array) -> Rect2:
	var x1 := float(b[0]) * sprite_scale.x * facing * MUGEN_SCALE
	var y1 := float(b[1]) * sprite_scale.y * MUGEN_SCALE
	var x2 := float(b[2]) * sprite_scale.x * facing * MUGEN_SCALE
	var y2 := float(b[3]) * sprite_scale.y * MUGEN_SCALE
	return Rect2(global_position + Vector2(minf(x1, x2), minf(y1, y2)), Vector2(absf(x2 - x1), absf(y2 - y1)))


func receive_mugen_hit(hdef: Dictionary, attacker_facing: float, stun_ticks: int) -> void:
	var dmg := float(hdef.get("damage", 25.0)) * defence_multiplier
	if not is_dummy:
		hp = maxf(0.0, hp - dmg)
	var gv: Array = hdef.get("gvel", [-3.0, 0.0])
	vel = Vector2(float(gv[0]) * -attacker_facing, float(gv[1]))
	var is_fall := bool(hdef.get("fall", false))
	if is_fall:
		var av: Array = hdef.get("avel", [-3.0, -4.0])
		vel = Vector2(float(av[0]) * -attacker_facing, float(av[1]))
	var ht := maxi(int(hdef.get("hittime", 14)), stun_ticks)
	hitstun_ticks = maxi(10, ht)
	if is_fall and data.actions.has("5050"):
		set_anim("5050")
	elif global_position.y < floor_y - 2.0 and data.actions.has("5020"):
		set_anim("5020")
	else:
		set_anim("5000")

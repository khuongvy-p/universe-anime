extends Node2D
class_name TimelineFighter25D
## True 2.5D Otherworld Legends fighter with MUGEN-grade combat feel:
## Guard/Blockstun, Super Armor & Break, Wallbounce, Ground Bounce, Juggle Gravity,
## Hitstop Vibration, Squash & Stretch, Counter-Hits, and Smart 2-Phase Boss AI.

signal hp_changed(cur: float, max_v: float)
signal armor_changed(cur: float, max_v: float)
signal power_changed(cur: float, max_v: float)
signal move_started(move_id: String, label: String)
signal defeated(fighter: TimelineFighter25D)

const TICK_SEC := 1.0 / 60.0

var data: TimelineData = null
var arena = null
var is_enemy: bool = false
var is_boss: bool = false
const ENEMY_KITS_SCRIPT := preload("res://scripts/fighter25d/EnemyBossKits.gd")

var mob_archetype: String = "" # "" | "grunt" | "ranger" | "shield" | "bomber"
var enemy_kit: String = "" # "" | "asura" | "dahana" | "muno"
var _kit_cd: int = 42
var _kit_state: String = ""
var _kit_ticks: int = 0
var _kit_phase2: bool = false
var _kit_last_move: String = ""
var _kit_neutral_mode: String = "stalk"
var _kit_neutral_ticks: int = 0
var _kit_warn_glow: float = 0.0
var _bomb_armed: bool = false
var _bomb_ticks: int = 0
var _arch_lbl: Label = null
var _arch_scale: float = 1.0
var is_assist: bool = false
var immortal: bool = false
var ai_speed_mult: float = 1.0
var boss_phase: int = 1
var _assist_life: int = 0
var _atk_spd_acc: float = 0.0
var fighter_name: String = ""
var facing: float = 1.0
var hp: float = 1200.0
var max_hp: float = 1200.0
var armor: float = 0.0
var max_armor: float = 0.0
var armor_regen_ticks: int = 0
var guard_broken_ticks: int = 0
var power: float = 1500.0
var max_power: float = 3000.0

var height: float = 0.0
var height_vel: float = 0.0
var floor_vel: Vector2 = Vector2.ZERO
var move_vel: Vector2 = Vector2.ZERO
var move_vel_ticks: int = 0
var kb_vel: Vector2 = Vector2.ZERO

var current_move: String = ""
var move_tick: int = 0
var move_duration: int = 0
var move_cancel_after: int = 0
var move_next: String = ""
var _fired_events: Dictionary = {}
var _shockwave_fired: bool = false
var _anim_id: String = "0"
var _anim_frames: Array = []
var _anim_idx: int = 0
var _anim_tick: int = 0
var _anim_loop: int = 0
var _walk_snd_cd: int = 0
var grab_target: TimelineFighter25D = null
var _grab_pin_pos: Vector2 = Vector2.ZERO
var _grab_pin_active: bool = false

var hurt_ticks: int = 0
var blockstun_ticks: int = 0
var down_ticks: int = 0
var invuln_ticks: int = 0
var vanish_cd: int = 0
var perfect_counter_ticks: int = 0
var hitstop_ticks: int = 0
var hitstop_dir: float = 1.0
var afterimage_ticks: int = 0
var afterimage_col: Color = Color(0.12, 0.22, 1.0, 0.85)
var palfx_ticks: int = 0
var palfx_col: Color = Color.WHITE
var base_tint: Color = Color.WHITE

# MUGEN combo physics state
var is_guarding: bool = false
var ai_guard_ticks: int = 0
var juggle_hits: int = 0
var wallbounced: bool = false
var groundbounced: bool = false
var last_hit_result: Dictionary = {}
var squash_scale: Vector2 = Vector2.ONE
var combo_hits_taken: int = 0
var combo_reset_ticks: int = 0

var _buffered_move: String = ""
var _buffer_ticks: int = 0
var _charge_hold: bool = false
var _guard_hold: bool = false

# Enemy / Boss AI fields
var ai_cd: float = 1.0
var ai_telegraph_ticks: int = 0
var ai_attacking_ticks: int = 0
var ai_ult_cd: float = 9.0
var ai_pending_move: String = ""
var _ai_blink_cd: float = 4.2
var _ai_alt_cd: float = 2.6
var is_telegraphing: bool = false
var ai_target = null
var _enemy_hp_bg: ColorRect = null
var _enemy_hp_fill: ColorRect = null
var _enemy_arm_fill: ColorRect = null
var _boss_aura: Node2D = null
var _dahana_shield: Node2D = null
var _phase2_triggered: bool = false
var dead: bool = false


class DahanaShieldAura extends Node2D:
	var ratio: float = 1.0
	var _spr: Sprite2D = null
	var _anim_t: float = 0.0

	func _ready() -> void:
		var tex: Texture2D = EnemyHazards.get_vfx_tex("dahana_shield_dome")
		if tex != null:
			_spr = Sprite2D.new()
			_spr.texture = tex
			_spr.hframes = 8
			_spr.scale = Vector2(1.12, 1.08)
			_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_spr.material = mat
			add_child(_spr)

	func update_shield(dt: float, p_ratio: float) -> void:
		ratio = p_ratio
		_anim_t += dt * 10.0
		if _spr != null:
			_spr.frame = int(floor(_anim_t)) % 8
			var low: bool = ratio < 0.35
			var pulse: float = (0.78 + 0.22 * sin(_anim_t * 1.8)) if low else 1.0
			_spr.modulate = Color(1.0, 0.56 if low else 1.0, 0.38 if low else 1.0, pulse)
		else:
			queue_redraw()

	func _draw() -> void:
		if _spr != null:
			return
		var t: float = Time.get_ticks_msec() * 0.008
		var rx: float = 68.0 + sin(t) * 2.0
		var ry: float = 86.0 + cos(t * 0.9) * 2.0
		var low: bool = ratio < 0.35
		var pulse: float = (0.78 + 0.22 * sin(t * 3.5)) if low else (0.86 + 0.14 * sin(t * 1.3))
		var rim_col := Color(1.0, 0.36 if low else 0.84, 0.18 if low else 0.32, 0.86 * pulse)
		var pts := PackedVector2Array()
		for i in 33:
			var a: float = TAU * float(i) / 32.0
			pts.append(Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, rim_col, 3.0)

var _shadow: Sprite2D = null
var _pivot: Node2D = null
var _sprite: Sprite2D = null
var _snd_players: Array[AudioStreamPlayer] = []
var _snd_cursor: int = 0


func setup(td: TimelineData, p_arena, enemy_mode: bool = false, start_tint: Color = Color.WHITE, hp_override: float = -1.0, boss_mode: bool = false) -> void:
	data = td
	arena = p_arena
	is_enemy = enemy_mode
	is_boss = boss_mode
	boss_phase = 1
	_phase2_triggered = false
	fighter_name = td.char_name
	base_tint = start_tint
	max_hp = hp_override if hp_override > 0.0 else td.max_hp
	hp = max_hp
	max_armor = 360.0 if is_boss else (180.0 if enemy_kit == "dahana" else (160.0 if mob_archetype == "shield" else 0.0))
	armor = max_armor
	match mob_archetype:
		"grunt": _arch_scale = 0.92
		"ranger": _arch_scale = 0.94
		"shield": _arch_scale = 1.08
		"bomber": _arch_scale = 0.98
		_: _arch_scale = 1.0
	max_power = td.max_power
	power = td.max_power * 0.5 if not is_enemy else 0.0

	_shadow = Sprite2D.new()
	_shadow.z_index = -4
	var im := Image.create(72, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 72:
			var dx := (x - 35.5) / 33.0
			var dy := (y - 10.5) / 9.0
			var dist := dx * dx + dy * dy
			if dist <= 1.0:
				im.set_pixel(x, y, Color(0, 0, 0, (1.0 - dist) * 0.58))
	_shadow.texture = ImageTexture.create_from_image(im)
	add_child(_shadow)

	_pivot = Node2D.new()
	add_child(_pivot)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = base_tint
	_pivot.add_child(_sprite)

	for _k in 6:
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -3.0
		add_child(ap)
		_snd_players.append(ap)

	if is_enemy and not is_boss:
		_enemy_hp_bg = ColorRect.new()
		_enemy_hp_bg.position = Vector2(-31, -138)
		_enemy_hp_bg.size = Vector2(62, 8)
		_enemy_hp_bg.color = Color(0.06, 0.03, 0.05, 0.9)
		_enemy_hp_bg.z_index = 20
		_enemy_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pivot.add_child(_enemy_hp_bg)
		_enemy_hp_fill = ColorRect.new()
		_enemy_hp_fill.position = Vector2(1, 1)
		_enemy_hp_fill.size = Vector2(60, 6)
		_enemy_hp_fill.color = Color(0.95, 0.22, 0.26, 1.0)
		_enemy_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_enemy_hp_bg.add_child(_enemy_hp_fill)
		if not mob_archetype.is_empty() or (not enemy_kit.is_empty() and not is_boss):
			_arch_lbl = Label.new()
			_arch_lbl.position = Vector2(-56, -156)
			_arch_lbl.size = Vector2(112, 16)
			_arch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_arch_lbl.add_theme_font_size_override("font_size", 10)
			_arch_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			_arch_lbl.add_theme_constant_override("outline_size", 3)
			if not enemy_kit.is_empty():
				match enemy_kit:
					"asura":
						_arch_lbl.text = "TU LA GIỚI"
						_arch_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.56))
					"dahana":
						_arch_lbl.text = "TINH ANH • HỎA VŨ"
						_arch_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.22))
					"muno":
						_arch_lbl.text = "TINH ANH • THỦY QUÁI"
						_arch_lbl.add_theme_color_override("font_color", Color(0.38, 0.86, 1.0))
			else:
				match mob_archetype:
					"grunt":
						_arch_lbl.text = "CẬN CHIẾN"
						_arch_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
					"ranger":
						_arch_lbl.text = "XẠ THỦ"
						_arch_lbl.add_theme_color_override("font_color", Color(0.40, 0.92, 1.0))
					"shield":
						_arch_lbl.text = "KHIÊN NẶNG"
						_arch_lbl.add_theme_color_override("font_color", Color(0.75, 0.86, 1.0))
					"bomber":
						_arch_lbl.text = "BỘC PHÁ"
						_arch_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.32))
			_pivot.add_child(_arch_lbl)

	if is_boss:
		_boss_aura = _make_boss_aura(Color(0.95, 0.18, 0.3, 0.0))
		_pivot.add_child(_boss_aura)

	if enemy_kit == "dahana":
		_dahana_shield = DahanaShieldAura.new()
		_dahana_shield.position = Vector2(0.0, -78.0)
		_dahana_shield.z_index = 6
		_pivot.add_child(_dahana_shield)

	play_anim(data.idle_anim)
	hp_changed.emit(hp, max_hp)
	armor_changed.emit(armor, max_armor)
	power_changed.emit(power, max_power)


func _make_boss_aura(col: Color) -> Node2D:
	var n := Node2D.new()
	n.z_index = -2
	var s := Sprite2D.new()
	var im := Image.create(116, 168, false, Image.FORMAT_RGBA8)
	for y in 168:
		for x in 116:
			var dx := (x - 58.0) / 50.0
			var dy := (y - 96.0) / 72.0
			var dist := dx * dx + dy * dy
			if dist < 1.0:
				var glow := pow(1.0 - dist, 1.35)
				im.set_pixel(x, y, Color(1.0, 0.24 + 0.35 * glow, 0.14, glow * 0.85))
	s.texture = ImageTexture.create_from_image(im)
	s.position = Vector2(0, -76)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	s.modulate = col
	n.add_child(s)
	return n


func play_anim(aid: String) -> void:
	if _anim_id == aid and not _anim_frames.is_empty():
		return
	var act := data.get_action(aid)
	if act.is_empty():
		return
	_anim_id = aid
	_anim_frames = act.get("frames", [])
	_anim_loop = int(act.get("loop", 0))
	_anim_idx = 0
	_anim_tick = 0
	_draw_frame()


func force_anim(aid: String) -> void:
	_anim_id = ""
	play_anim(aid)


func stop_long_sounds() -> void:
	for ap in _snd_players:
		if ap.playing and ap.stream != null and ap.stream.get_length() > 1.2:
			ap.stop()


func play_snd(key: String, vol: float = 1.0, pitch: float = 1.0) -> void:
	if _snd_players.is_empty() or key.is_empty():
		return
	var stream := data.get_sound(key)
	if stream == null:
		return
	var ap := _snd_players[_snd_cursor]
	_snd_cursor = (_snd_cursor + 1) % _snd_players.size()
	ap.stream = stream
	ap.volume_db = linear_to_db(clampf(vol, 0.05, 1.25))
	ap.pitch_scale = clampf(pitch, 0.45, 2.0)
	ap.play()


func set_guard_hold(held: bool) -> void:
	_guard_hold = held


func set_charge_hold(held: bool) -> void:
	_charge_hold = held


func queue_move(mid: String) -> void:
	if dead or guard_broken_ticks > 0:
		return
	if mid == "dash" and arena != null and arena.has_method("try_z_vanish"):
		if arena.try_z_vanish(self):
			return
	if mid == "combo_auto":
		if not is_enemy and not is_assist and perfect_counter_ticks > 0 and arena != null and arena.has_method("trigger_perfect_counter"):
			perfect_counter_ticks = 0
			arena.trigger_perfect_counter(self)
			return
		if height > 6.0:
			var cur_air := data.get_move(current_move) if current_move.begins_with("air_atk") else {}
			var next_air := str(cur_air.get("next", ""))
			mid = next_air if (not next_air.is_empty() and data.moves.has(next_air)) else "air_atk"
		elif current_move.begins_with("combo"):
			var cur_m := data.get_move(current_move)
			var next_c := str(cur_m.get("next", "combo1"))
			mid = next_c if (not next_c.is_empty() and data.moves.has(next_c)) else "combo1"
		else:
			mid = "combo1"
	if not data.moves.has(mid):
		return
	_buffered_move = mid
	_buffer_ticks = 14
	_try_consume_buffer()


func _try_consume_buffer() -> void:
	if _buffered_move.is_empty() or dead or hurt_ticks > 0 or down_ticks > 0 or blockstun_ticks > 0 or guard_broken_ticks > 0:
		return
	var can_start := current_move.is_empty() or (current_move == "charge") or (move_tick >= move_cancel_after)
	if _buffered_move == "dash" and current_move == "dash":
		return
	if not can_start:
		return
	var mv := data.get_move(_buffered_move)
	var cost := float(mv.get("power_cost", 0.0))
	if not is_enemy and cost > power:
		_buffered_move = ""
		_buffer_ticks = 0
		if arena != null and arena.has_method("flash_hint"):
			arena.flash_hint("Không đủ Năng lượng (cần %d, giữ [P] để tụ)!" % int(cost))
		return
	start_move(_buffered_move)
	_buffered_move = ""
	_buffer_ticks = 0


func start_move(mid: String) -> void:
	var mv := data.get_move(mid)
	if mv.is_empty():
		return
	var cost := float(mv.get("power_cost", 0.0))
	if cost >= 500.0:
		stop_long_sounds()
	if not is_enemy and cost > 0.0:
		power = maxf(0.0, power - cost)
		power_changed.emit(power, max_power)

	is_guarding = false
	grab_target = null
	current_move = mid
	move_tick = 0
	move_duration = maxi(1, int(mv.get("duration", 16)))
	move_cancel_after = int(mv.get("cancel_after", move_duration))
	move_next = str(mv.get("next", ""))
	_fired_events.clear()
	_shockwave_fired = false
	move_vel = Vector2.ZERO
	move_vel_ticks = 0
	floor_vel = Vector2.ZERO
	if mid == "dash":
		if not is_enemy and not is_assist and arena != null and arena.arena_mode != "free" and has_node("/root/GameManager"):
			if bool(get_node("/root/GameManager").has_dash_lightning) and arena.has_method("trigger_dash_lightning"):
				arena.trigger_dash_lightning(global_position, facing)
		var inp_dir: Vector2 = arena.get_move_input() if (not is_enemy and arena != null and arena.has_method("get_move_input")) else Vector2(facing, 0)
		if inp_dir.length_squared() < 0.05:
			inp_dir = Vector2(facing, 0)
		move_vel = inp_dir.normalized() * 800.0
		move_vel_ticks = 11
		facing = 1.0 if move_vel.x >= 0.0 else -1.0
		squash_scale = Vector2(1.16, 0.86)
	elif mid == "launcher":
		squash_scale = Vector2(0.88, 1.15)
	# Soft Z-Magnetism on melee attacks so near-aligned 2.5D swings feel crisp!
	if not is_enemy and not is_assist and mid in ["combo1", "combo2", "combo3", "combo4", "combo5", "launcher"]:
		if arena != null and arena.has_method("get_soft_z_target"):
			var dz_nudge: float = arena.get_soft_z_target(self, 175.0, 42.0)
			if absf(dz_nudge) > 1.0:
				global_position.y += clampf(dz_nudge, -10.0, 10.0)
				_clamp_to_arena()

	move_started.emit(mid, str(mv.get("label", mid)))
	_process_move_tick()


func _reset_combo_state() -> void:
	juggle_hits = 0
	wallbounced = false
	groundbounced = false
	combo_hits_taken = 0
	combo_reset_ticks = 0


func step_tick(dt: float, move_input: Vector2 = Vector2.ZERO) -> void:
	if dead:
		if not enemy_kit.is_empty():
			_step_anim()
		return
	vanish_cd = maxi(0, vanish_cd - 1)
	perfect_counter_ticks = maxi(0, perfect_counter_ticks - 1)

	if is_assist:
		_assist_life -= 1
		if _assist_life <= 0:
			dead = true
			var tw := create_tween()
			tw.tween_property(self, "modulate:a", 0.0, 0.25)
			tw.tween_callback(queue_free)
			return
		squash_scale = squash_scale.lerp(Vector2.ONE, 0.24)
		if afterimage_ticks > 0:
			afterimage_ticks -= 1
			if (afterimage_ticks % 2) == 0:
				_spawn_afterimage()
		if not current_move.is_empty():
			_process_move_tick()
		var a_vel := floor_vel
		if move_vel_ticks > 0:
			move_vel_ticks -= 1
			a_vel = move_vel
			if move_vel_ticks == 0:
				move_vel = Vector2.ZERO
		global_position += a_vel * dt
		_clamp_to_arena()
		_update_visual_pos()
		_step_anim()
		return

	# Recover squash & stretch smoothly
	squash_scale = squash_scale.lerp(Vector2.ONE, 0.24)

	# Hitstop freeze with classic MUGEN/SF vibration jitter!
	if hitstop_ticks > 0:
		hitstop_ticks -= 1
		if _pivot != null:
			var jitter := (5.0 if (hitstop_ticks % 2 == 0) else -5.0) * hitstop_dir
			_pivot.position = Vector2(jitter, -height)
		return

	if invuln_ticks > 0:
		invuln_ticks -= 1
	if _buffer_ticks > 0:
		_buffer_ticks -= 1
		if _buffer_ticks == 0:
			_buffered_move = ""
	if combo_reset_ticks > 0:
		combo_reset_ticks -= 1
		if combo_reset_ticks == 0:
			combo_hits_taken = 0

	# Boss / Dahana Golden Shield Super Armor regeneration (Luffy bruiser recovers slightly faster!)
	if (is_boss or enemy_kit == "dahana") and max_armor > 0.0 and guard_broken_ticks <= 0:
		if armor_regen_ticks > 0:
			armor_regen_ticks -= 1
		elif armor < max_armor:
			var regen_rate := 34.0 if (data != null and data.slug == "luffy") else 26.0
			armor = minf(max_armor, armor + regen_rate * dt)
			armor_changed.emit(armor, max_armor)

	if _dahana_shield != null:
		var show_sh: bool = (enemy_kit == "dahana" and armor > 0.0 and not dead and guard_broken_ticks <= 0)
		_dahana_shield.visible = show_sh
		if show_sh:
			(_dahana_shield as DahanaShieldAura).update_shield(dt, armor / maxf(1.0, max_armor))

	# Visual tint feedback (gold on armor tank, red telegraph, white hit flash)
	if palfx_ticks > 0:
		palfx_ticks -= 1
		if _sprite != null:
			_sprite.modulate = palfx_col if palfx_ticks > 0 else base_tint
	elif guard_broken_ticks > 0 and _sprite != null:
		_sprite.modulate = Color(1.5, 0.85, 0.35, 1.0) if (guard_broken_ticks % 10 < 5) else base_tint
	elif is_telegraphing and _sprite != null:
		_sprite.modulate = Color(2.3, 0.35, 0.35, 1.0) if (ai_telegraph_ticks % 6 < 3) else Color(1.6, 0.45, 0.45, 1.0)
	elif perfect_counter_ticks > 0 and _sprite != null:
		_sprite.modulate = Color(0.62, 1.28, 1.68, 1.0) if (perfect_counter_ticks % 8 < 4) else Color(0.82, 1.12, 1.38, 1.0)
	elif _sprite != null:
		var z_t := clampf(remap(global_position.y, -60.0, 230.0, 0.0, 1.0), 0.0, 1.0)
		var shade := lerpf(0.88, 1.0, z_t)
		var wg := _kit_warn_glow
		_sprite.modulate = Color(base_tint.r * shade + wg * 0.65, base_tint.g * shade + wg * 0.35, base_tint.b * shade + wg * 0.12, base_tint.a)

	if _boss_aura != null and _boss_aura.get_child_count() > 0:
		var au := _boss_aura.get_child(0) as Sprite2D
		if boss_phase >= 2:
			var pulse := 0.82 + 0.18 * sin(Time.get_ticks_msec() * 0.015)
			au.modulate = Color(1.0, 0.32, 0.18, pulse)
			au.scale = Vector2(1.06 + 0.09 * sin(Time.get_ticks_msec() * 0.012), 1.12)
		else:
			au.modulate = Color(1.0, 0.2, 0.2, 0.0)

	if afterimage_ticks > 0:
		afterimage_ticks -= 1
		if (afterimage_ticks % 2) == 0:
			_spawn_afterimage()

	# Vertical 2.5D altitude + Juggle Gravity + GROUND BOUNCE!
	if height > 0.0 or height_vel > 0.0:
		var grav_mult := 1.0 + float(juggle_hits) * 0.08 if hurt_ticks > 0 else 1.0
		height_vel -= data.gravity * grav_mult * dt
		height += height_vel * dt
		if height <= 0.0:
			var impact_vy := height_vel
			height = 0.0
			if hurt_ticks > 0 and impact_vy < -320.0 and not groundbounced:
				groundbounced = true
				height_vel = 360.0
				kb_vel.x *= 0.68
				hurt_ticks = maxi(hurt_ticks, 34)
				hitstop_ticks = maxi(hitstop_ticks, 4)
				squash_scale = Vector2(1.26, 0.72)
				if arena != null and arena.has_method("on_ground_bounce"):
					arena.on_ground_bounce(self)
				if arena != null and arena.has_method("on_soft_land"):
					arena.on_soft_land(self, absf(impact_vy) * 1.2)
			elif hurt_ticks > 0 and impact_vy < -190.0:
				height_vel = -impact_vy * 0.22
				kb_vel.x *= 0.58
				squash_scale = Vector2(1.16, 0.84)
				if arena != null and arena.has_method("on_soft_land"):
					arena.on_soft_land(self, absf(impact_vy) * 0.82)
			else:
				height_vel = 0.0
				squash_scale = Vector2(1.14, 0.86) if impact_vy < -170.0 else Vector2(1.06, 0.94)
				if impact_vy < -210.0 and arena != null and arena.has_method("on_soft_land"):
					arena.on_soft_land(self, absf(impact_vy))
				if down_ticks <= 0 and hurt_ticks > 0 and hp > 0.0 and guard_broken_ticks <= 0:
					hurt_ticks = 0
					down_ticks = 26
					force_anim(data.down_anim)
				elif hurt_ticks <= 0 and guard_broken_ticks <= 0:
					_reset_combo_state()

	# WALLBOUNCE check during heavy knockback!
	if arena != null and hurt_ticks > 0 and not wallbounced and absf(kb_vel.x) >= 240.0:
		var min_x: float = arena.FLOOR_RECT.position.x + 30.0
		var max_x: float = arena.FLOOR_RECT.end.x - 30.0
		if (global_position.x <= min_x + 4.0 and kb_vel.x < -180.0) or (global_position.x >= max_x - 4.0 and kb_vel.x > 180.0):
			wallbounced = true
			var bounce_dir := 1.0 if global_position.x <= min_x + 4.0 else -1.0
			kb_vel = Vector2(bounce_dir * 260.0, 0.0)
			height = maxf(height, 14.0)
			height_vel = maxf(height_vel, 340.0)
			hurt_ticks = maxi(hurt_ticks, 42)
			hitstop_ticks = maxi(hitstop_ticks, 6)
			squash_scale = Vector2(0.72, 1.28)
			if arena.has_method("on_wall_bounce"):
				arena.on_wall_bounce(self, -bounce_dir)

	# Guard break dizzy state (vulnerable for full juggle combo!)
	if guard_broken_ticks > 0:
		guard_broken_ticks -= 1
		is_guarding = false
		_kit_warn_glow = 0.0
		if not enemy_kit.is_empty() and _kit_state != "transform":
			_kit_state = ""
			_kit_cd = maxi(_kit_cd, 48)
		kb_vel = kb_vel.move_toward(Vector2.ZERO, 800.0 * dt)
		global_position += kb_vel * dt
		_clamp_to_arena()
		_update_visual_pos()
		play_anim("p2_hurt" if (enemy_kit == "asura" and _kit_phase2) else data.hurt_anim)
		_step_anim()
		if guard_broken_ticks == 0 and hp > 0.0:
			armor = max_armor
			armor_changed.emit(armor, max_armor)
			force_anim("p2_idle" if (enemy_kit == "asura" and _kit_phase2) else data.idle_anim)
		return

	if blockstun_ticks > 0:
		blockstun_ticks -= 1
		kb_vel = kb_vel.move_toward(Vector2.ZERO, 1050.0 * dt)
		global_position += kb_vel * dt
		_clamp_to_arena()
		_update_visual_pos()
		play_anim(data.guard_anim if not data.guard_anim.is_empty() else data.idle_anim)
		if blockstun_ticks == 0:
			is_guarding = false
			force_anim(data.idle_anim)
		return

	if down_ticks > 0:
		down_ticks -= 1
		kb_vel = kb_vel.move_toward(Vector2.ZERO, 950.0 * dt)
		global_position += kb_vel * dt
		_clamp_to_arena()
		_update_visual_pos()
		if down_ticks == 0 and hp > 0.0:
			_reset_combo_state()
			invuln_ticks = 18  # Brief wakeup grace like MUGEN!
			force_anim(data.idle_anim)
		return

	if hurt_ticks > 0:
		hurt_ticks -= 1
		_kit_warn_glow = 0.0
		if not enemy_kit.is_empty() and _kit_state != "transform":
			_kit_state = ""
			_kit_cd = maxi(_kit_cd, 32)
		kb_vel = kb_vel.move_toward(Vector2.ZERO, 580.0 * dt if height > 2.0 else 760.0 * dt)
		global_position += kb_vel * dt
		_clamp_to_arena()
		_update_visual_pos()
		if height > 4.0:
			play_anim(data.fall_anim if height_vel < 0 else data.air_hurt_anim)
		else:
			play_anim("p2_hurt" if (enemy_kit == "asura" and _kit_phase2) else data.hurt_anim)
		_step_anim()
		if hurt_ticks == 0 and height <= 1.0:
			_reset_combo_state()
			force_anim("p2_idle" if (enemy_kit == "asura" and _kit_phase2) else data.idle_anim)
		return

	# Enemy / Boss AI brain
	if is_enemy:
		if is_boss:
			_step_boss_ai(dt)
		else:
			_step_enemy_ai(dt)
	else:
		# Player guard / movement / buffered commands
		if not current_move.is_empty():
			is_guarding = false
			_try_consume_buffer()
			_process_move_tick()
			if arena != null and arena.arena_mode != "free" and has_node("/root/GameManager"):
				var aspd: float = float(get_node("/root/GameManager").attack_speed_multiplier)
				if aspd > 1.0 and not current_move.is_empty():
					_atk_spd_acc += aspd - 1.0
					if _atk_spd_acc >= 1.0:
						_atk_spd_acc -= 1.0
						_process_move_tick()
						_step_anim()
			if _charge_hold and current_move == "charge" and move_tick >= move_duration - 2:
				move_tick = 2
				_fired_events.clear()
		elif _guard_hold and height <= 1.0:
			is_guarding = true
			floor_vel = Vector2.ZERO
			play_anim(data.guard_anim if not data.guard_anim.is_empty() else data.idle_anim)
		else:
			is_guarding = false
			if move_input.length_squared() > 0.01:
				var vx := move_input.x * data.move_speed_x
				var vz := move_input.y * data.move_speed_z
				floor_vel = Vector2(vx, vz)
				if absf(move_input.x) > 0.05:
					facing = 1.0 if move_input.x > 0.0 else -1.0
				if height <= 1.0:
					play_anim(data.walk_anim)
					_walk_snd_cd -= 1
					if _walk_snd_cd <= 0:
						_walk_snd_cd = 18
						play_snd(data.walk_snd, 0.35)
			else:
				floor_vel = Vector2.ZERO
				if height <= 1.0:
					play_anim(data.idle_anim)
			_try_consume_buffer()

	var active_vel := floor_vel
	if move_vel_ticks > 0:
		move_vel_ticks -= 1
		active_vel = move_vel
		if move_vel_ticks == 0:
			move_vel = Vector2.ZERO
	global_position += (active_vel + kb_vel) * dt
	kb_vel = kb_vel.move_toward(Vector2.ZERO, 950.0 * dt)
	_clamp_to_arena()
	_update_visual_pos()
	_step_anim()


func _step_boss_ai(dt: float) -> void:
	if not enemy_kit.is_empty():
		ENEMY_KITS_SCRIPT.step_kit(self, dt)
		return
	if ai_target == null or not is_instance_valid(ai_target) or ai_target.dead:
		floor_vel = Vector2.ZERO
		is_guarding = false
		play_anim(data.idle_anim)
		return

	# Executing a real timeline move (e.g., boss special or Ultimate)
	if not current_move.is_empty():
		is_guarding = false
		_process_move_tick()
		return

	if ai_guard_ticks > 0:
		ai_guard_ticks -= 1
		is_guarding = true
		floor_vel = Vector2.ZERO
		play_anim(data.guard_anim if not data.guard_anim.is_empty() else data.idle_anim)
		return
	is_guarding = false

	var diff: Vector2 = ai_target.global_position - global_position
	var adx := absf(diff.x)
	var adz := absf(diff.y)
	var spd := (1.25 if boss_phase >= 2 else 1.0) * ai_speed_mult
	ai_cd -= dt * spd
	ai_ult_cd -= dt * spd

	if is_telegraphing:
		floor_vel = Vector2.ZERO
		ai_telegraph_ticks -= 1
		if ai_telegraph_ticks <= 0:
			is_telegraphing = false
			if ai_pending_move == "melee":
				ai_attacking_ticks = 16
				move_vel = Vector2(facing * 460.0, 0.0)
				move_vel_ticks = 10
				var m2 := data.get_move("combo2")
				force_anim(str(m2["anims"][0].get("anim", data.idle_anim)) if not m2.is_empty() and m2.get("anims", []).size() > 0 else data.idle_anim)
			elif not ai_pending_move.is_empty() and data.moves.has(ai_pending_move):
				start_move(ai_pending_move)
				ai_pending_move = ""
				ai_cd = 1.65 if boss_phase >= 2 else 2.2
		return

	if ai_attacking_ticks > 0:
		ai_attacking_ticks -= 1
		floor_vel = Vector2.ZERO
		if ai_attacking_ticks == 10 and arena != null and arena.has_method("enemy_strike"):
			arena.enemy_strike(self, 78.0 if boss_phase >= 2 else 62.0)
		if ai_attacking_ticks == 0:
			ai_cd = randf_range(0.95, 1.5) if boss_phase >= 2 else randf_range(1.25, 1.95)
			force_anim(data.idle_anim)
		return

	facing = 1.0 if diff.x >= 0.0 else -1.0

	# Phase 2 Ultimate when ready! (4 distinct boss personalities!)
	var slug := data.slug if data != null else ""
	_ai_blink_cd = maxf(0.0, _ai_blink_cd - dt * spd)
	_ai_alt_cd = maxf(0.0, _ai_alt_cd - dt * spd)

	if boss_phase >= 2 and ai_ult_cd <= 0.0 and adz <= 125.0:
		var ult_key := str(data.bindings.get("O", ""))
		if slug == "gojo" and randf() < 0.45 and data.moves.has(str(data.bindings.get("I", ""))):
			ult_key = str(data.bindings.get("I", ""))
		elif slug == "luffy" and randf() < 0.35 and data.moves.has(str(data.bindings.get("shift_I", ""))):
			ult_key = str(data.bindings.get("shift_I", ""))
		if not ult_key.is_empty() and data.moves.has(ult_key):
			ai_ult_cd = 11.0 if slug == "boruto" else 13.0
			is_telegraphing = true
			ai_telegraph_ticks = 34 if slug == "boruto" else 38
			ai_pending_move = ult_key
			if arena != null and arena.has_method("flash_hint"):
				arena.flash_hint("CẢNH BÁO! BOSS TUNG TUYỆT CHIÊU — [H] ĐỠ / [Space] Z-VANISH!")
			return

	# Reactive block (Gojo sharper tactical defense; Luffy rarely turtles)
	var guard_prob := 0.015 if slug == "gojo" else (0.004 if slug == "luffy" else 0.009)
	if adx <= 135.0 and adz <= 55.0 and not ai_target.current_move.is_empty() and guard_broken_ticks <= 0 and randf() < guard_prob:
		ai_guard_ticks = 22
		return

	# Personality-driven combat loop!
	match slug:
		"gojo":
			# LIMITLESS TACTICIAN: blinks behind player when cornered, keeps mid-far spacing, fires Red/Blue
			if adx < 115.0 and _ai_blink_cd <= 0.0 and ai_cd <= 0.35:
				_ai_blink_cd = 4.6
				var target_x: float = ai_target.global_position.x - ai_target.facing * 185.0
				global_position = Vector2(target_x, ai_target.global_position.y)
				_clamp_to_arena()
				afterimage_ticks = 16
				ai_cd = 0.55
				play_snd(data.vanish_snd, 0.78)
				if arena != null and arena.has_method("spawn_callout"):
					arena.spawn_callout(global_position + Vector2(0, -108), "LIMITLESS BLINK", Color(0.45, 0.88, 1.0))
				return
			if adx >= 155.0 and adz <= 72.0 and ai_cd <= 0.0:
				var pick_k := "U" if (randf() < 0.45 and data.moves.has(str(data.bindings.get("U", "")))) else "L"
				var mv_g := str(data.bindings.get(pick_k, ""))
				if not mv_g.is_empty() and data.moves.has(mv_g):
					is_telegraphing = true
					ai_telegraph_ticks = 22
					ai_pending_move = mv_g
					force_anim(data.idle_anim)
					return
			if adx <= 128.0 and adz <= 48.0 and ai_cd <= 0.0:
				is_telegraphing = true
				ai_telegraph_ticks = 20 if boss_phase >= 2 else 26
				ai_pending_move = "melee"
				var m1 := data.get_move("combo1")
				force_anim(str(m1["anims"][0].get("anim", data.idle_anim)) if not m1.is_empty() and m1.get("anims", []).size() > 0 else data.idle_anim)
			else:
				var want_back := (adx < 160.0 and _ai_blink_cd > 1.5)
				var tx_g := (-signf(diff.x) if want_back else signf(diff.x)) * (data.move_speed_x * 0.56 * spd) if (want_back or adx > 215.0) else 0.0
				var tz_g := signf(diff.y) * (data.move_speed_z * 0.70 * spd) if adz > 20.0 else 0.0
				floor_vel = Vector2(tx_g, tz_g)
				play_anim(data.walk_anim if floor_vel.length_squared() > 10.0 else data.idle_anim)

		"boruto":
			# SPEED BLITZ STRIKER: aggressive Z-flanks, short cooldowns, Raijin / Shiden / Rasengan!
			if ai_cd <= 0.0 and adx > 165.0 and _ai_alt_cd <= 0.0:
				_ai_alt_cd = 2.8
				var flank_z := signf(ai_target.global_position.y - global_position.y)
				if absf(flank_z) < 0.1: flank_z = 1.0 if randf() < 0.5 else -1.0
				move_vel = Vector2(facing * 720.0 * spd, flank_z * 190.0)
				move_vel_ticks = 11
				afterimage_ticks = 14
				ai_cd = 0.55
				return
			if adx >= 150.0 and adx <= 320.0 and adz <= 64.0 and ai_cd <= 0.0:
				var bk := "L" if randf() < 0.5 else ("shift_L" if randf() < 0.5 else "U")
				var mv_b := str(data.bindings.get(bk, ""))
				if not mv_b.is_empty() and data.moves.has(mv_b):
					is_telegraphing = true
					ai_telegraph_ticks = 18
					ai_pending_move = mv_b
					force_anim(data.idle_anim)
					return
			if adx <= 132.0 and adz <= 48.0 and ai_cd <= 0.0:
				is_telegraphing = true
				ai_telegraph_ticks = 16 if boss_phase >= 2 else 22
				ai_pending_move = "melee"
				var m1b := data.get_move("combo1")
				force_anim(str(m1b["anims"][0].get("anim", data.idle_anim)) if not m1b.is_empty() and m1b.get("anims", []).size() > 0 else data.idle_anim)
			else:
				var tx_b := signf(diff.x) * (data.move_speed_x * 0.72 * spd) if adx > 85.0 else 0.0
				var tz_b := signf(diff.y) * (data.move_speed_z * 0.85 * spd) if adz > 18.0 else 0.0
				floor_vel = Vector2(tx_b, tz_b)
				play_anim(data.walk_anim)

		"yuno":
			# AERIAL GALE ZONER: strafe glides along Z-axis, rains wind blades/arrows, tornado push-away up close!
			if adx <= 125.0 and adz <= 62.0 and _ai_alt_cd <= 0.0 and ai_cd <= 0.1:
				_ai_alt_cd = 4.2
				var y_def := str(data.bindings.get("U", data.bindings.get("I", "")))
				if not y_def.is_empty() and data.moves.has(y_def):
					is_telegraphing = true
					ai_telegraph_ticks = 20
					ai_pending_move = y_def
					force_anim(data.idle_anim)
					return
			if adx >= 165.0 and adz <= 80.0 and ai_cd <= 0.0:
				var yk_opts: Array[String] = ["L", "shift_U", "shift_L"]
				var yk: String = yk_opts[randi() % yk_opts.size()]
				var mv_y := str(data.bindings.get(yk, data.bindings.get("L", "")))
				if not mv_y.is_empty() and data.moves.has(mv_y):
					is_telegraphing = true
					ai_telegraph_ticks = 20
					ai_pending_move = mv_y
					force_anim(data.idle_anim)
					return
			if adx <= 125.0 and adz <= 48.0 and ai_cd <= 0.0:
				is_telegraphing = true
				ai_telegraph_ticks = 22 if boss_phase >= 2 else 28
				ai_pending_move = "melee"
				var m1y := data.get_move("combo1")
				force_anim(str(m1y["anims"][0].get("anim", data.idle_anim)) if not m1y.is_empty() and m1y.get("anims", []).size() > 0 else data.idle_anim)
			else:
				var strafe := sin(Time.get_ticks_msec() * 0.003) * 0.65
				var tx_y := (-signf(diff.x) if adx < 175.0 else signf(diff.x)) * (data.move_speed_x * 0.50 * spd) if (adx < 175.0 or adx > 290.0) else 0.0
				var tz_y := (signf(diff.y) * 0.72 + strafe * 0.45) * data.move_speed_z * spd
				floor_vel = Vector2(tx_y, tz_y)
				play_anim(data.walk_anim if floor_vel.length_squared() > 10.0 else data.idle_anim)

		"luffy":
			# RELENTLESS BRUISER: heavy pressure, charges right into close range with Gatling/Stomp/Red Hawk!
			if adx >= 170.0 and ai_cd <= 0.0:
				if randf() < 0.55 and adz <= 65.0:
					var lk := "C" if randf() < 0.45 else "L"
					var mv_l := str(data.bindings.get(lk, data.bindings.get("L", "")))
					if not mv_l.is_empty() and data.moves.has(mv_l):
						is_telegraphing = true
						ai_telegraph_ticks = 22
						ai_pending_move = mv_l
						force_anim(data.idle_anim)
						return
				move_vel = Vector2(facing * 680.0 * spd, 0.0)
				move_vel_ticks = 12
				afterimage_ticks = 12
				ai_cd = 0.72
				return
			if adx <= 135.0 and adz <= 52.0 and ai_cd <= 0.0:
				if _ai_alt_cd <= 0.0 and randf() < 0.48:
					_ai_alt_cd = 3.6
					var lk2 := "U" if randf() < 0.5 else "L"
					var mv_l2 := str(data.bindings.get(lk2, ""))
					if not mv_l2.is_empty() and data.moves.has(mv_l2):
						is_telegraphing = true
						ai_telegraph_ticks = 22
						ai_pending_move = mv_l2
						force_anim(data.idle_anim)
						return
				is_telegraphing = true
				ai_telegraph_ticks = 20 if boss_phase >= 2 else 26
				ai_pending_move = "melee"
				var m1l := data.get_move("combo1")
				force_anim(str(m1l["anims"][0].get("anim", data.idle_anim)) if not m1l.is_empty() and m1l.get("anims", []).size() > 0 else data.idle_anim)
			else:
				var tx_l := signf(diff.x) * (data.move_speed_x * 0.66 * spd) if adx > 90.0 else 0.0
				var tz_l := signf(diff.y) * (data.move_speed_z * 0.74 * spd) if adz > 20.0 else 0.0
				floor_vel = Vector2(tx_l, tz_l)
				play_anim(data.walk_anim)

		_:
			if adx <= 130.0 and adz <= 48.0:
				floor_vel = Vector2.ZERO
				play_anim(data.idle_anim)
				if ai_cd <= 0.0:
					is_telegraphing = true
					ai_telegraph_ticks = 22 if boss_phase >= 2 else 28
					ai_pending_move = "melee"
					var m1d := data.get_move("combo1")
					force_anim(str(m1d["anims"][0].get("anim", data.idle_anim)) if not m1d.is_empty() and m1d.get("anims", []).size() > 0 else data.idle_anim)
			else:
				var tx := signf(diff.x) * (data.move_speed_x * 0.56 * spd) if adx > 95.0 else 0.0
				var tz := signf(diff.y) * (data.move_speed_z * 0.68 * spd) if adz > 20.0 else 0.0
				floor_vel = Vector2(tx, tz)
				play_anim(data.walk_anim)


func _step_enemy_ai(dt: float) -> void:
	if not enemy_kit.is_empty():
		ENEMY_KITS_SCRIPT.step_kit(self, dt)
		return
	if ai_target == null or not is_instance_valid(ai_target) or ai_target.dead:
		floor_vel = Vector2.ZERO
		play_anim(data.idle_anim)
		return
	var diff: Vector2 = ai_target.global_position - global_position
	var adx := absf(diff.x)
	var adz := absf(diff.y)

	# Archetype: BOMBER (rushes in, arms 1.0s crimson ground circle, detonates AoE!)
	if mob_archetype == "bomber":
		if _bomb_armed:
			floor_vel = Vector2.ZERO
			_bomb_ticks -= 1
			if _sprite != null:
				_sprite.modulate = Color(2.6, 0.28, 0.22, 1.0) if (_bomb_ticks % 6 < 3) else Color(1.6, 0.75, 0.25, 1.0)
			if _bomb_ticks <= 0:
				_bomb_armed = false
				if arena != null and arena.has_method("detonate_bomber"):
					arena.detonate_bomber(self, 85.0)
				dead = true
				hp = 0.0
				defeated.emit(self)
				queue_free()
			return
		facing = 1.0 if diff.x >= 0.0 else -1.0
		if adx <= 112.0 and adz <= 52.0:
			_bomb_armed = true
			_bomb_ticks = 60
			floor_vel = Vector2.ZERO
			if arena != null and arena.has_method("spawn_callout"):
				arena.spawn_callout(global_position + Vector2(0, -110), "BỘC PHÁ!", Color(1.0, 0.28, 0.22))
			return
		floor_vel = Vector2(signf(diff.x) * data.move_speed_x * 0.56, signf(diff.y) * data.move_speed_z * 0.68)
		play_anim(data.walk_anim)
		return

	# Archetype: RANGER (keeps distance, aligns Z-lane, telegraphs & fires bolt!)
	if mob_archetype == "ranger":
		if is_telegraphing:
			floor_vel = Vector2.ZERO
			ai_telegraph_ticks -= 1
			if ai_telegraph_ticks <= 0:
				is_telegraphing = false
				ai_attacking_ticks = 14
				if arena != null and arena.has_method("spawn_enemy_bolt"):
					arena.spawn_enemy_bolt(self, 44.0)
			return
		if ai_attacking_ticks > 0:
			ai_attacking_ticks -= 1
			floor_vel = Vector2.ZERO
			if ai_attacking_ticks == 0:
				ai_cd = randf_range(2.1, 2.9)
				force_anim(data.idle_anim)
			return
		ai_cd -= dt
		facing = 1.0 if diff.x >= 0.0 else -1.0
		if adx >= 185.0 and adx <= 390.0 and adz <= 34.0 and ai_cd <= 0.0:
			floor_vel = Vector2.ZERO
			is_telegraphing = true
			ai_telegraph_ticks = 30
			ai_pending_move = "ranged"
			play_anim(data.idle_anim)
			return
		var rx_dir := -signf(diff.x) if adx < 175.0 else (signf(diff.x) if adx > 340.0 else 0.0)
		var rz_dir := signf(diff.y) if adz > 18.0 else 0.0
		floor_vel = Vector2(rx_dir * data.move_speed_x * 0.44, rz_dir * data.move_speed_z * 0.62)
		play_anim(data.walk_anim if floor_vel.length_squared() > 10.0 else data.idle_anim)
		return

	# Archetype: SHIELD (frontal guard stance while advancing; flank or Armor Break!)
	is_guarding = (mob_archetype == "shield" and guard_broken_ticks <= 0 and not is_telegraphing and ai_attacking_ticks <= 0 and adx <= 240.0 and adz <= 68.0)

	if is_telegraphing:
		floor_vel = Vector2.ZERO
		ai_telegraph_ticks -= 1
		if ai_telegraph_ticks <= 0:
			is_telegraphing = false
			ai_attacking_ticks = 16
			move_vel = Vector2(facing * 420.0, 0.0)
			move_vel_ticks = 10
			var m2 := data.get_move("combo2")
			force_anim(str(m2["anims"][0].get("anim", data.idle_anim)) if not m2.is_empty() and m2.get("anims", []).size() > 0 else data.idle_anim)
		return
	if ai_attacking_ticks > 0:
		ai_attacking_ticks -= 1
		floor_vel = Vector2.ZERO
		if ai_attacking_ticks == 10 and arena != null and arena.has_method("enemy_strike"):
			arena.enemy_strike(self, 55.0)
		if ai_attacking_ticks == 0:
			ai_cd = randf_range(1.6, 2.5)
			force_anim(data.idle_anim)
		return
	ai_cd -= dt
	facing = 1.0 if diff.x >= 0.0 else -1.0
	if adx <= 125.0 and adz <= 42.0:
		floor_vel = Vector2.ZERO
		play_anim(data.idle_anim)
		if ai_cd <= 0.0:
			is_telegraphing = true
			ai_telegraph_ticks = 30
			var m1 := data.get_move("combo1")
			force_anim(str(m1["anims"][0].get("anim", data.idle_anim)) if not m1.is_empty() and m1.get("anims", []).size() > 0 else data.idle_anim)
	else:
		var tx := signf(diff.x) * (data.move_speed_x * 0.42) if adx > 95.0 else 0.0
		var tz := signf(diff.y) * (data.move_speed_z * 0.55) if adz > 20.0 else 0.0
		floor_vel = Vector2(tx, tz)
		play_anim(data.walk_anim)


func _process_move_tick() -> void:
	var mv := data.get_move(current_move)
	if mv.is_empty():
		current_move = ""
		return
	for a_ev in mv.get("anims", []):
		if int(a_ev.get("t", 0)) == move_tick:
			force_anim(str(a_ev.get("anim", data.idle_anim)))
	var evs: Array = mv.get("events", [])
	for idx in evs.size():
		var ev: Dictionary = evs[idx]
		if int(ev.get("t", -1)) == move_tick and not _fired_events.has(idx):
			_fired_events[idx] = true
			_exec_event(ev)
	move_tick += 1
	if move_tick >= move_duration:
		grab_target = null
		_grab_pin_active = false
		current_move = ""
		move_tick = 0
		move_vel = Vector2.ZERO
		move_vel_ticks = 0
		play_anim(data.idle_anim)


func _exec_event(ev: Dictionary) -> void:
	var op := str(ev.get("op", ""))
	match op:
		"snd":
			play_snd(str(ev.get("key", "")), float(ev.get("vol", 1.0)))
		"vel":
			move_vel = Vector2(float(ev.get("vx", 0.0)) * facing, float(ev.get("vz", 0.0)))
			move_vel_ticks = maxi(1, int(ev.get("keep_dur", 6)))
		"pos_add":
			global_position += Vector2(float(ev.get("dx", 0.0)) * facing, 0.0)
			height = maxf(0.0, height - float(ev.get("dy", 0.0)))
			_clamp_to_arena()
		"tp_p2":
			if arena != null and arena.has_method("get_nearest_enemy_pos"):
				var p2p: Vector2 = arena.get_nearest_enemy_pos(self)
				global_position = Vector2(p2p.x + float(ev.get("dx", -52.0)) * facing, p2p.y)
				_clamp_to_arena()
		"grab_bind":
			if bool(ev.get("first", false)) and arena != null and arena.has_method("find_grab_target"):
				_grab_pin_active = false
				var gt: TimelineFighter25D = arena.find_grab_target(self, float(ev.get("wx", 175.0)), float(ev.get("lz", 78.0)))
				if is_instance_valid(gt):
					grab_target = gt
					_grab_pin_pos = gt.global_position
					_grab_pin_active = bool(ev.get("pin_world", false))
					if arena.has_method("spawn_callout"):
						arena.spawn_callout(gt.global_position + Vector2(0, -gt.height - 16.0), str(ev.get("callout", "GRAB!")), Color(0.55, 0.92, 1.0))
				elif bool(ev.get("abort_if_miss", false)):
					move_duration = mini(move_duration, move_tick + 8)
					return
			if is_instance_valid(grab_target) and not grab_target.dead:
				if bool(ev.get("pin_world", false)) or _grab_pin_active:
					if ev.has("pin_dx"):
						_grab_pin_pos = Vector2(global_position.x + float(ev.get("pin_dx", 0.0)) * facing, global_position.y)
					grab_target.global_position = _grab_pin_pos
					grab_target.height = maxf(0.0, -float(ev.get("dy", 0.0)))
				else:
					var gdx: float = float(ev.get("dx", 0.0)) * facing
					var gdy: float = float(ev.get("dy", 0.0))
					grab_target.global_position = global_position + Vector2(gdx, 0.0)
					grab_target.height = maxf(0.0, -gdy)
				grab_target.height_vel = 0.0
				grab_target.kb_vel = Vector2.ZERO
				grab_target.move_vel = Vector2.ZERO
				grab_target.floor_vel = Vector2.ZERO
				grab_target.hurt_ticks = 22
				grab_target.is_guarding = false
				grab_target.is_telegraphing = false
				grab_target.ai_telegraph_ticks = 0
				grab_target.ai_attacking_ticks = 0
				grab_target.facing = -facing
				grab_target.force_anim(grab_target.data.hurt_anim)
				grab_target._clamp_to_arena()
		"grab_throw":
			if is_instance_valid(grab_target) and not grab_target.dead and arena != null and arena.has_method("apply_throw_release"):
				if _grab_pin_active and not ev.has("dx"):
					grab_target.global_position = _grab_pin_pos
					grab_target.height = maxf(0.0, -float(ev.get("dy", 0.0)))
				else:
					var rdx: float = float(ev.get("dx", 46.0)) * facing
					var rdy: float = float(ev.get("dy", -14.0))
					grab_target.global_position = global_position + Vector2(rdx, 0.0)
					grab_target.height = maxf(0.0, -rdy)
				grab_target._clamp_to_arena()
				var t_ref: TimelineFighter25D = grab_target
				grab_target = null
				_grab_pin_active = false
				arena.apply_throw_release(self, t_ref, ev)
		"vfx":
			if arena != null and arena.has_method("spawn_vfx"):
				arena.spawn_vfx(data, ev, self, facing)
		"hit":
			if not is_enemy and not is_assist and not _shockwave_fired and current_move in ["combo3", "combo4", "combo5", "launcher"]:
				if arena != null and arena.arena_mode != "free" and has_node("/root/GameManager"):
					if bool(get_node("/root/GameManager").has_combo3_shockwave) and arena.has_method("trigger_combo_shockwave"):
						_shockwave_fired = true
						arena.trigger_combo_shockwave(self)
			if arena != null and arena.has_method("check_melee_hit"):
				arena.check_melee_hit(self, ev)
		"shake":
			if arena != null and arena.has_method("trigger_shake"):
				arena.trigger_shake(float(ev.get("amp", 6.0)), int(ev.get("ticks", 8)))
		"superpause":
			if arena != null and arena.has_method("trigger_superpause"):
				arena.trigger_superpause(self, int(ev.get("ticks", 14)))
		"bg_dim":
			if arena != null and arena.has_method("trigger_bg_dim"):
				var ca: Array = ev.get("color", [0.0, 0.0, 0.0, 0.7])
				arena.trigger_bg_dim(Color(float(ca[0]), float(ca[1]), float(ca[2]), float(ca[3])), int(ev.get("ticks", 30)))
		"flash":
			if arena != null and arena.has_method("trigger_flash"):
				var fa: Array = ev.get("color", [1.0, 1.0, 1.0, 0.7])
				arena.trigger_flash(Color(float(fa[0]), float(fa[1]), float(fa[2]), float(fa[3])), int(ev.get("ticks", 6)))
		"zoom":
			if arena != null and arena.has_method("trigger_zoom"):
				arena.trigger_zoom(float(ev.get("scale", 1.12)), int(ev.get("ticks", 30)))
		"cutin":
			if arena != null and arena.has_method("trigger_cutin"):
				arena.trigger_cutin(self, ev)
		"sky_cutscene":
			if arena != null and arena.has_method("trigger_sky_cutscene"):
				arena.trigger_sky_cutscene(self, ev)
		"afterimage":
			afterimage_ticks = maxi(afterimage_ticks, int(ev.get("ticks", 14)))
			var ac: Array = ev.get("color", [0.35, 0.8, 1.0, 0.7])
			afterimage_col = Color(float(ac[0]), float(ac[1]), float(ac[2]), float(ac[3]))
		"palfx":
			palfx_ticks = maxi(palfx_ticks, int(ev.get("ticks", 8)))
			var pc: Array = ev.get("color", [1.5, 1.5, 1.8, 1.0])
			palfx_col = Color(float(pc[0]), float(pc[1]), float(pc[2]), float(pc[3]))
		"invuln":
			invuln_ticks = maxi(invuln_ticks, int(ev.get("ticks", 12)))
		"power":
			if not is_enemy:
				power = clampf(power + float(ev.get("amount", 0.0)), 0.0, max_power)
				power_changed.emit(power, max_power)


func jump() -> void:
	if dead or hurt_ticks > 0 or down_ticks > 0 or blockstun_ticks > 0 or guard_broken_ticks > 0 or height > 2.0:
		return
	height_vel = data.jump_vel
	squash_scale = Vector2(0.86, 1.16)
	play_anim(data.jump_anim)


func gain_power(amount: float) -> void:
	if is_enemy:
		return
	power = clampf(power + amount, 0.0, max_power)
	power_changed.emit(power, max_power)


func take_hit(dmg: float, attacker_facing: float, kb_x: float, launch_y: float, stun_sec: float, hitstop_sec: float, armor_dmg: float = -1.0, unblockable: bool = false) -> bool:
	last_hit_result = {"hit": false, "blocked": false, "counter": false, "armor_hit": false, "armor_broken": false, "phase2": false}
	if dead or invuln_ticks > 0:
		return false

	# 1. FRONTAL GUARD / BLOCK CHECK (real MUGEN chip + blockstun + pushback!)
	var facing_attacker := (facing * attacker_facing < 0.0)
	if is_guarding and facing_attacker and height <= 4.0 and guard_broken_ticks <= 0 and not unblockable:
		var chip := maxf(3.0, dmg * 0.12)
		hp = maxf(1.0, hp - chip)
		blockstun_ticks = clampi(int(round(stun_sec * 34.0)), 10, 24)
		hitstop_ticks = maxi(2, int(round(hitstop_sec * 42.0)))
		hitstop_dir = attacker_facing
		kb_vel = Vector2(attacker_facing * maxf(140.0, kb_x * 0.65), 0.0)
		squash_scale = Vector2(0.88, 1.1)
		if is_boss and max_armor > 0.0:
			var ab := (dmg * 1.4) if armor_dmg < 0.0 else armor_dmg
			armor = maxf(0.0, armor - ab)
			armor_regen_ticks = 135
			armor_changed.emit(armor, max_armor)
			if armor <= 0.0:
				guard_broken_ticks = 165
				is_guarding = false
				blockstun_ticks = 0
				last_hit_result["armor_broken"] = true
		hp_changed.emit(hp, max_hp)
		last_hit_result["hit"] = true
		last_hit_result["blocked"] = not last_hit_result["armor_broken"]
		return true

	# 2. COUNTER HIT BONUS (hitting enemy while telegraphing or attacking!)
	var is_counter := (is_telegraphing or (not current_move.is_empty() and dmg >= 20.0)) and hurt_ticks <= 0 and guard_broken_ticks <= 0
	var final_dmg := dmg * (1.35 if is_counter else 1.0)
	last_hit_result["counter"] = is_counter
	last_hit_result["hit"] = true

	hp = maxf(0.0, hp - final_dmg)
	if immortal and hp <= maxf(1.0, max_hp * 0.05):
		hp = max_hp
		if arena != null and arena.has_method("spawn_callout"):
			arena.spawn_callout(global_position + Vector2(0, -height - 16.0), "LUYỆN TẬP: HỒI MÁU", Color(0.45, 0.95, 1.0))
	hp_changed.emit(hp, max_hp)
	if _enemy_hp_fill != null:
		_enemy_hp_fill.size.x = 60.0 * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)

	# 3. BOSS PHASE 2 TRIGGER (HP <= 50%)
	if is_boss and not _phase2_triggered and hp > 0.0 and hp <= max_hp * 0.5:
		_phase2_triggered = true
		boss_phase = 2
		armor = max_armor
		armor_changed.emit(armor, max_armor)
		invuln_ticks = 72
		hurt_ticks = 0
		guard_broken_ticks = 0
		ai_ult_cd = 1.6
		last_hit_result["phase2"] = true
		if arena != null and arena.has_method("on_boss_phase2"):
			arena.on_boss_phase2(self)
		return true

	# 4. BOSS / DAHANA GOLDEN SHIELD SUPER ARMOR ABSORPTION (takes damage, refuses flinch until broken!)
	if (is_boss or enemy_kit == "dahana") and max_armor > 0.0 and armor > 0.0 and guard_broken_ticks <= 0 and hp > 0.0:
		var ad := (final_dmg * (1.8 if (launch_y >= 300.0 or dmg >= 55.0) else 0.9)) if armor_dmg < 0.0 else armor_dmg
		armor = maxf(0.0, armor - ad)
		armor_regen_ticks = 140
		armor_changed.emit(armor, max_armor)
		palfx_ticks = 5
		palfx_col = Color(2.2, 1.65, 0.55, 1.0)
		hitstop_ticks = maxi(2, int(round(hitstop_sec * 50.0)))
		hitstop_dir = attacker_facing
		if armor <= 0.0:
			guard_broken_ticks = 175
			is_telegraphing = false
			ai_attacking_ticks = 0
			current_move = ""
			hurt_ticks = 34
			kb_vel = Vector2(attacker_facing * 260.0, 0.0)
			height_vel = maxf(height_vel, 220.0)
			last_hit_result["armor_broken"] = true
		else:
			last_hit_result["armor_hit"] = true
			return true

	# 5. FULL HITSTUN / LAUNCH / KNOCKBACK
	is_telegraphing = false
	ai_attacking_ticks = 0
	is_guarding = false
	current_move = ""
	move_vel_ticks = 0
	var extra_stun := 0.14 if is_counter else 0.0
	hurt_ticks = maxi(hurt_ticks, int(round((stun_sec + extra_stun) * 60.0)))
	hitstop_ticks = maxi(2, int(round((hitstop_sec + (0.04 if is_counter else 0.0)) * 60.0)))
	hitstop_dir = attacker_facing
	kb_vel = Vector2(attacker_facing * kb_x, 0.0)
	if launch_y > 0.0 or height > 4.0:
		height_vel = maxf(launch_y, 200.0 if height > 4.0 else launch_y)
		if height > 4.0:
			juggle_hits += 1
	palfx_ticks = 6
	palfx_col = Color(2.8, 2.5, 1.6, 1.0) if is_counter else Color(2.4, 2.4, 2.4, 1.0)
	squash_scale = Vector2(0.84, 1.18)

	# 6. Anti-infinite Boss Escape Burst after 10 hits in 1 combo!
	combo_hits_taken += 1
	combo_reset_ticks = 95
	if is_boss and combo_hits_taken >= 10 and guard_broken_ticks <= 0 and hp > 0.0:
		combo_hits_taken = 0
		armor = max_armor * 0.6
		armor_changed.emit(armor, max_armor)
		hurt_ticks = 0
		invuln_ticks = 32
		if arena != null and arena.has_method("on_boss_escape_burst"):
			arena.on_boss_escape_burst(self)

	if hp <= 0.0:
		dead = true
		_kit_state = ""
		_kit_warn_glow = 0.0
		if not enemy_kit.is_empty() and not data.down_anim.is_empty():
			force_anim(data.down_anim)
		defeated.emit(self)
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 1.35 if enemy_kit == "asura" else (0.95 if not enemy_kit.is_empty() else (0.85 if is_boss else 0.45)))
		tw.tween_callback(queue_free)
	return true


func _clamp_to_arena() -> void:
	if arena != null and arena.has_method("clamp_floor_pos"):
		global_position = arena.clamp_floor_pos(global_position)


func _update_visual_pos() -> void:
	var z_t := clampf(remap(global_position.y, -60.0, 230.0, 0.0, 1.0), 0.0, 1.0)
	var depth_s := lerpf(0.88, 1.08, z_t) * _arch_scale
	var hover_y: float = (sin(Time.get_ticks_msec() * 0.0042) * 5.0 - 4.0) if (enemy_kit == "dahana" and not dead and height <= 1.0) else 0.0
	if _pivot != null:
		_pivot.position = Vector2(0.0, -height + hover_y)
		_pivot.scale = squash_scale * depth_s
	if _sprite != null and not _anim_frames.is_empty():
		var fr_c: Dictionary = _anim_frames[clampi(_anim_idx, 0, _anim_frames.size() - 1)]
		var fh_c: bool = bool(fr_c.get("fh", false))
		var fsx_c: float = float(fr_c.get("sx", 1.0))
		_sprite.scale.x = data.base_scale * fsx_c * facing * (-1.0 if fh_c else 1.0)
	if _shadow != null:
		var sh_s := clampf(1.0 - height / 360.0, 0.32, 1.0) * depth_s
		_shadow.scale = Vector2(sh_s, sh_s)
		_shadow.modulate.a = clampf(1.0 - height / 420.0, 0.28, 1.0)


func _step_anim() -> void:
	if _anim_frames.is_empty():
		return
	var fr: Dictionary = _anim_frames[_anim_idx]
	var dur := maxi(1, int(fr.get("d", 1)))
	_anim_tick += 1
	if _anim_tick >= dur:
		_anim_tick = 0
		_anim_idx += 1
		if _anim_idx >= _anim_frames.size():
			_anim_idx = clampi(_anim_loop, 0, _anim_frames.size() - 1)
		_draw_frame()


func _draw_frame() -> void:
	if _sprite == null or _anim_frames.is_empty():
		return
	var fr: Dictionary = _anim_frames[_anim_idx]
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

	var s := data.base_scale
	_sprite.offset = Vector2(-ax + fx, -ay + fy + data.foot_shift_y)
	_sprite.scale = Vector2(s * fsx * facing * (-1.0 if fh else 1.0), s * fsy * (-1.0 if fv else 1.0))
	_sprite.rotation_degrees = fang * facing


func _spawn_afterimage() -> void:
	if _sprite == null or _sprite.texture == null or arena == null:
		return
	var g := Sprite2D.new()
	g.texture = _sprite.texture
	g.centered = false
	g.offset = _sprite.offset
	g.scale = _sprite.scale
	g.rotation_degrees = _sprite.rotation_degrees
	g.global_position = _sprite.global_position
	g.modulate = Color(afterimage_col.r * 0.45, afterimage_col.g * 0.55, afterimage_col.b * 1.45, afterimage_col.a)
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g.z_index = -1
	arena.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.28)
	tw.tween_callback(g.queue_free)

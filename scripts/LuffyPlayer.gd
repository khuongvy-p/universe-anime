extends BaseCharacter
class_name LuffyPlayer
## Data-driven player controller supporting all 4 universes via CharacterData,
## 0.15s combo input buffering, Z-Vanish, Air Launcher, Ultimate, and Soul Orb buffs.

signal energy_changed(current: float, maximum: float)
signal combo_hit(target: BaseCharacter, damage: float)
signal perfect_dodge()

enum State {
	IDLE,
	MOVE,
	DASH,
	COMBO1,
	COMBO2,
	COMBO3,
	AIR_LAUNCHER,
	AIR_COMBO,
	SKILL,
	ULTIMATE,
	HURT
}

const DEFAULT_VFX_SCENE := preload("res://scenes/VFXEffect.tscn")
const DEFAULT_PORTRAIT := preload("res://assets/characters/luffy/portrait.png")
const ASSIST_SCENE := preload("res://scenes/AssistSummon.tscn")
const PROJECTILE_SCENE := preload("res://scenes/SkillProjectile.tscn")
const DAMAGE_NUM_SCENE := preload("res://scenes/DamageNumber.tscn")
const SHOCKWAVE_SCRIPT := preload("res://scripts/GroundShockwave.gd")
const GOJO_MOVESET := preload("res://scripts/data/GojoMoveset.gd")

@export var character_data: CharacterData = null
@export var max_energy: float = 100.0
@export var dash_speed: float = 680.0
@export var input_buffer_time: float = 0.15

var state: State = State.IDLE
var energy: float = 60.0
var base_damage: float = 10.0
var controls_locked: bool = false
var _assist_cd: float = 0.0
var _skill_cd: float = 0.0
var _skill2_cd: float = 0.0
var _skill3_cd: float = 0.0
var _skill4_cd: float = 0.0
var _all_anim_names: Array[String] = []
var _special_anim_pool: Array[String] = []
var _browse_idx: int = 0
var _special_cursor: int = 0
var _last_anim_label: String = "idle"
var _move_timeline: Dictionary = {}
var _active_move_name: String = ""
var _last_fired_frame: int = -1
var _sound_by_name: Dictionary = {}
var _base_tint: Color = Color.WHITE
var _state_timer: float = 0.0
var _combo_buffer_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _afterimage_timer: float = 0.0
var _afterimages_left: int = 0
var _ult_tick_timer: float = 0.0
var _ult_hits_left: int = 0
var _sfx_player: AudioStreamPlayer = null
var _hit_sounds: Array[AudioStream] = []
var _ult_sound: AudioStream = null
var _target_ref: BaseCharacter = null
var _enemies_provider: Callable = Callable()


func _ready() -> void:
	if character_data == null and has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		gm.ensure_characters_loaded()
		character_data = gm.selected_character_data
	apply_character_data(character_data)
	super._ready()
	if sprite:
		sprite.modulate = _base_tint
		if not sprite.frame_changed.is_connected(_on_sprite_frame_changed):
			sprite.frame_changed.connect(_on_sprite_frame_changed)
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	_load_sounds()
	hit_landed.connect(_on_luffy_hit_landed)
	energy_changed.emit(energy, max_energy)
	play_anim("idle")
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").character_changed.connect(apply_character_data)


func apply_character_data(data: CharacterData) -> void:
	if data == null:
		return
	character_data = data
	max_health = data.max_hp
	health = max_health
	move_speed = data.move_speed
	base_damage = data.base_damage
	max_energy = data.max_energy
	_base_tint = data.tint_color
	if sprite != null:
		if data.sprite_frames != null:
			sprite.sprite_frames = data.sprite_frames
		sprite.modulate = _base_tint
		_index_all_animations()
		play_anim("idle")
	_load_sounds()
	health_changed.emit(health, max_health)
	energy_changed.emit(energy, max_energy)


func _index_all_animations() -> void:
	_all_anim_names.clear()
	_special_anim_pool.clear()
	_browse_idx = 0
	_special_cursor = 0
	if sprite == null or sprite.sprite_frames == null:
		return
	var sf := sprite.sprite_frames
	for nm in sf.get_animation_names():
		var s := str(nm)
		_all_anim_names.append(s)
		if s.begins_with("act_") and sf.get_frame_count(s) >= 5:
			var aid := int(s.substr(4))
			if (aid >= 1000 and aid < 4000) or (aid >= 70200 and aid < 73500):
				_special_anim_pool.append(s)
	_all_anim_names.sort()
	_special_anim_pool.sort()
	_last_anim_label = "idle (0/%d)" % _all_anim_names.size()
	# Load hand-crafted 10/10 frame-exact moveset when available
	if character_data != null and character_data.universe_id == CharacterData.UniverseId.JUJUTSU_KAISEN:
		_move_timeline = GOJO_MOVESET.get_moves()
	else:
		_move_timeline = {}
	_active_move_name = ""
	_last_fired_frame = -1


func get_anim_browser_status() -> String:
	return _last_anim_label


func _browse_anim(step: int) -> void:
	if _all_anim_names.is_empty():
		return
	_browse_idx = wrapi(_browse_idx + step, 0, _all_anim_names.size())
	var target_anim := _all_anim_names[_browse_idx]
	state = State.SKILL
	play_anim(target_anim)
	_state_timer = get_anim_duration(target_anim, 0.55, 1.0)
	_last_anim_label = "%s (%d/%d)" % [target_anim, _browse_idx + 1, _all_anim_names.size()]
	_spawn_vfx(visual_pivot.global_position + Vector2(0, -40), _accent_col(), 95.0, 0.28)


func _pick_next_special_anim(fallback_name: String) -> String:
	if _special_anim_pool.is_empty():
		return fallback_name
	var chosen := _special_anim_pool[_special_cursor % _special_anim_pool.size()]
	_special_cursor += 1
	_last_anim_label = "%s (%d/%d)" % [chosen, _special_cursor % max(1, _special_anim_pool.size()), _all_anim_names.size()]
	return chosen


func _get_base_modulate() -> Color:
	return _base_tint


func _dmg_mult() -> float:
	if has_node("/root/GameManager"):
		return get_node("/root/GameManager").damage_multiplier
	return 1.0


func _nrg_mult() -> float:
	if has_node("/root/GameManager"):
		return get_node("/root/GameManager").energy_gain_multiplier
	return 1.0


func _atk_spd_mult() -> float:
	var base := character_data.attack_speed_base if character_data else 1.0
	if has_node("/root/GameManager"):
		return base * get_node("/root/GameManager").attack_speed_multiplier
	return base


func _accent_col() -> Color:
	return character_data.accent_color if character_data else Color(1.0, 0.9, 0.35)


func _get_sound_folder() -> String:
	if character_data == null:
		return "res://assets/characters/luffy/sounds"
	match character_data.universe_id:
		CharacterData.UniverseId.BORUTO:
			return "res://assets/characters/boruto/sounds"
		CharacterData.UniverseId.JUJUTSU_KAISEN:
			return "res://assets/characters/gojo/sounds"
		CharacterData.UniverseId.BLACK_CLOVER:
			return "res://assets/characters/yuno/sounds"
		_:
			return "res://assets/characters/luffy/sounds"


func _load_sounds() -> void:
	_hit_sounds.clear()
	_sound_by_name.clear()
	_ult_sound = null
	var folder := _get_sound_folder()
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".wav"):
			var stream := load(folder + "/" + fname) as AudioStream
			if stream:
				_hit_sounds.append(stream)
				_sound_by_name[fname] = stream
				if "7300" in fname or "3000" in fname or "176" in fname or _ult_sound == null:
					_ult_sound = stream
		fname = dir.get_next()
	dir.list_dir_end()


func _play_named_sfx(fname: String) -> void:
	if _sfx_player == null:
		return
	var s := _sound_by_name.get(fname, null) as AudioStream
	if s == null:
		_play_hit_sfx()
		return
	_sfx_player.stream = s
	_sfx_player.pitch_scale = randf_range(0.96, 1.04)
	_sfx_player.play()


func _start_timeline_move(move_name: String) -> bool:
	if not _move_timeline.has(move_name):
		return false
	_active_move_name = move_name
	_last_fired_frame = -1
	play_anim(move_name)
	_fire_timeline_frame(0)
	return true


func _on_sprite_frame_changed() -> void:
	if _active_move_name.is_empty() or sprite == null:
		return
	if str(sprite.animation) != _active_move_name:
		return
	_fire_timeline_frame(sprite.frame)


func _fire_timeline_frame(frame_idx: int) -> void:
	if frame_idx == _last_fired_frame or not _move_timeline.has(_active_move_name):
		return
	_last_fired_frame = frame_idx
	var move: Dictionary = _move_timeline[_active_move_name]
	var events: Dictionary = move.get("events", {})
	if not events.has(frame_idx):
		return
	var ev: Dictionary = events[frame_idx]
	var dir := 1.0 if facing_right else -1.0

	if ev.has("vel_x"):
		velocity.x = dir * float(ev["vel_x"])
	if ev.has("vel_z"):
		z_velocity = float(ev["vel_z"])
	if ev.get("ghost", false):
		CombatJuice.spawn_afterimage(sprite, _ghost_color())
	if ev.has("sfx"):
		_play_named_sfx(str(ev["sfx"]))
	if ev.has("hitstop"):
		CombatJuice.hitstop(float(ev["hitstop"]))
	if ev.has("shake"):
		var sh: Array = ev["shake"]
		CombatJuice.camera_shake(float(sh[0]), float(sh[1]))
	if ev.has("zoom"):
		var zm: Array = ev["zoom"]
		CombatJuice.camera_zoom_punch(float(zm[0]), float(zm[1]))
	if ev.has("flash"):
		var fl: Array = ev["flash"]
		CombatJuice.trigger_screen_flash(fl[0], float(fl[1]), float(fl[2]))
	if ev.has("domain"):
		var dm: Array = ev["domain"]
		CombatJuice.trigger_domain_backdrop(dm[0], float(dm[1]))
	if ev.has("vfx"):
		var vx: Dictionary = ev["vfx"]
		var pos := visual_pivot.global_position + Vector2(dir * float(vx.get("ox", 40.0)), float(vx.get("oy", -42.0)))
		_spawn_vfx(pos, vx.get("color", _accent_col()), float(vx.get("radius", 95.0)), 0.32)
	if ev.has("ring"):
		var rg: Dictionary = ev["ring"]
		_spawn_ground_ring(global_position + Vector2(dir * float(rg.get("ox", 0.0)), 0.0), rg.get("color", _accent_col()), float(rg.get("rx", 160.0)), 0.44)
	if ev.has("hitbox"):
		var hb: Dictionary = ev["hitbox"]
		if hb.get("on", false):
			begin_attack(float(hb.get("dmg", 12.0)) * _dmg_mult(), float(hb.get("kb", 140.0)), float(hb.get("lz", 0.0)), float(hb.get("rx", 60.0)))
		else:
			end_attack()
	if ev.has("projectile"):
		var pc: Dictionary = ev["projectile"].duplicate()
		pc["dir"] = Vector2(dir, 0.0)
		pc["damage"] = float(pc.get("damage", 20.0)) * _dmg_mult()
		var root := get_tree().current_scene
		if root:
			var proj := PROJECTILE_SCENE.instantiate() as SkillProjectile
			root.add_child(proj)
			proj.global_position = visual_pivot.global_position + Vector2(dir * 52.0, -44.0)
			proj.setup(pc, self, _get_live_enemies)


func get_skill_cd() -> float:
	return _skill_cd


func get_assist_cd() -> float:
	return _assist_cd


func set_enemy_ref(enemy: BaseCharacter) -> void:
	_target_ref = enemy


func set_enemies_provider(cb: Callable) -> void:
	_enemies_provider = cb


func _get_live_enemies() -> Array[BaseCharacter]:
	var result: Array[BaseCharacter] = []
	if _enemies_provider.is_valid():
		var raw: Array = _enemies_provider.call()
		for e in raw:
			var bc := e as BaseCharacter
			if bc != null and is_instance_valid(bc) and bc.health > 0.0:
				result.append(bc)
	elif _target_ref != null and is_instance_valid(_target_ref) and _target_ref.health > 0.0:
		result.append(_target_ref)
	return result


func _play_hit_sfx() -> void:
	if _sfx_player == null or _hit_sounds.is_empty():
		return
	_sfx_player.stream = _hit_sounds[randi() % _hit_sounds.size()]
	_sfx_player.pitch_scale = randf_range(0.92, 1.1)
	_sfx_player.play()


func _spawn_vfx(world_pos: Vector2, color: Color, radius: float = 70.0, dur: float = 0.28) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var scene: PackedScene = DEFAULT_VFX_SCENE
	if character_data and character_data.skill_vfx_scene:
		scene = character_data.skill_vfx_scene
	var vfx := scene.instantiate()
	root.add_child(vfx)
	vfx.global_position = world_pos
	if vfx.has_method("setup_burst"):
		vfx.setup_burst(color, radius, dur)


func _spawn_ground_ring(world_pos: Vector2, color: Color, radius_x: float = 140.0, dur: float = 0.42) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var ring := Node2D.new()
	ring.set_script(SHOCKWAVE_SCRIPT)
	root.add_child(ring)
	ring.global_position = world_pos
	ring.call("setup", color, radius_x, dur)


func _ghost_color() -> Color:
	# Exact video-matched afterimage colors!
	if character_data == null:
		return Color(1.0, 0.25, 0.25, 0.8)
	match character_data.universe_id:
		CharacterData.UniverseId.JUJUTSU_KAISEN:
			return Color(0.16, 0.36, 1.0, 0.9) # Solid royal-blue Gojo afterimage!
		CharacterData.UniverseId.BORUTO:
			return Color(0.22, 0.92, 1.0, 0.88) # Electric cyan Boruto ghost
		CharacterData.UniverseId.BLACK_CLOVER:
			return Color(0.18, 1.0, 0.52, 0.88) # Emerald Spirit Dive Yuno ghost
		_:
			return Color(1.0, 0.94, 0.86, 0.9) # Gear 5 white steam ghost


func _on_luffy_hit_landed(target: BaseCharacter, damage: float, is_launcher: bool) -> void:
	_play_hit_sfx()
	var gain := (10.0 if not is_launcher else 14.0) * _nrg_mult()
	energy = minf(max_energy, energy + gain)
	energy_changed.emit(energy, max_energy)
	combo_hit.emit(target, damage)

	var fx_pos := target.visual_pivot.global_position + Vector2(0, -45)
	var accent := _accent_col()
	var is_big := (state == State.ULTIMATE or is_launcher or state == State.COMBO3)
	var root := get_tree().current_scene
	if root != null:
		var dn := DAMAGE_NUM_SCENE.instantiate()
		root.add_child(dn)
		dn.global_position = fx_pos + Vector2(randf_range(-16.0, 16.0), -26.0)
		if dn.has_method("setup"):
			dn.setup(damage, is_big)
	if state == State.ULTIMATE:
		CombatJuice.camera_shake(18.0, 0.26)
		CombatJuice.trigger_screen_flash(accent, 0.28, 0.14)
		_spawn_vfx(fx_pos, accent, 165.0, 0.38)
		_spawn_ground_ring(target.global_position, accent, 210.0, 0.48)
	elif state == State.COMBO3:
		CombatJuice.hitstop(0.08)
		CombatJuice.camera_shake(13.0, 0.24)
		CombatJuice.camera_zoom_punch(1.24, 0.28)
		CombatJuice.trigger_screen_flash(accent, 0.22, 0.12)
		_spawn_vfx(fx_pos, accent, 145.0, 0.34)
		_spawn_ground_ring(target.global_position, accent, 165.0, 0.42)
	elif is_launcher:
		CombatJuice.hitstop(0.07)
		CombatJuice.camera_shake(11.0, 0.22)
		CombatJuice.camera_zoom_punch(1.2, 0.26)
		_spawn_vfx(fx_pos, accent.lightened(0.2), 120.0, 0.3)
		_spawn_ground_ring(target.global_position, accent, 125.0, 0.35)
	else:
		CombatJuice.hitstop(0.05)
		CombatJuice.camera_shake(6.5, 0.13)
		_spawn_vfx(fx_pos, accent, 92.0, 0.22)


func _get_move_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.normalized()


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var code: Key = event.keycode
	if code == KEY_SPACE or code == KEY_SHIFT:
		_try_dash()
	elif code == KEY_J:
		_try_combo_attack()
	elif code == KEY_K:
		_try_launcher()
	elif code == KEY_I:
		_try_signature_skill()
	elif code == KEY_O:
		_try_skill2_rush()
	elif code == KEY_P:
		_try_skill3_barrage()
	elif code == KEY_H:
		_try_skill4_slam()
	elif code == KEY_U:
		_try_ultimate()
	elif code == KEY_Y:
		_try_ultimate2()
	elif code == KEY_L:
		_try_assist_summon()
	elif code == KEY_G:
		_play_direct_anim("red_max", 2.4, Color(1.0, 0.18, 0.28))
	elif code == KEY_T:
		_play_direct_anim("blue_max", 2.4, Color(0.18, 0.72, 1.0))
	elif code == KEY_V:
		_play_direct_anim("domain_void", 3.0, Color(0.75, 0.32, 1.0))
	elif code == KEY_F:
		_play_direct_anim("throw", 1.8, Color(0.35, 0.85, 1.0))
	elif code == KEY_BRACKETLEFT or code == KEY_N:
		_browse_anim(-1)
	elif code == KEY_BRACKETRIGHT or code == KEY_M:
		_browse_anim(1)


func _play_direct_anim(anim_name: String, dmg_mult: float, color: Color) -> void:
	if sprite == null or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return
	state = State.SKILL
	play_anim(anim_name)
	_state_timer = get_anim_duration(anim_name, 0.6, _atk_spd_mult())
	_play_hit_sfx()
	var dir := 1.0 if facing_right else -1.0
	if anim_name == "domain_void":
		CombatJuice.trigger_domain_backdrop(Color(0.03, 0.01, 0.14, 0.9), 2.2)
	begin_attack(base_damage * dmg_mult * _dmg_mult(), 240.0, 180.0, 96.0)
	_spawn_vfx(visual_pivot.global_position + Vector2(dir * 60.0, -45.0), color, 155.0, 0.38)
	_spawn_ground_ring(global_position + Vector2(dir * 45.0, 0.0), color, 220.0, 0.46)
	CombatJuice.trigger_screen_flash(color, 0.24, 0.14)
	CombatJuice.camera_shake(14.0, 0.24)


func _try_skill2_rush() -> void:
	if _skill2_cd > 0.0 or state in [State.ULTIMATE, State.HURT]:
		return
	_skill2_cd = 2.6
	state = State.SKILL
	if _start_timeline_move("skill2"):
		_state_timer = get_anim_duration("skill2", 0.55, _atk_spd_mult())
		return
	var s2_anim := _pick_next_special_anim("skill2")
	play_anim(s2_anim)
	_state_timer = get_anim_duration(s2_anim, 0.55, _atk_spd_mult())
	_play_hit_sfx()
	var dir := 1.0 if facing_right else -1.0
	velocity = Vector2(dir * 520.0, 0.0)
	var ac := _accent_col()
	begin_attack(base_damage * 2.2 * _dmg_mult(), 240.0, 140.0, 88.0)
	_spawn_vfx(visual_pivot.global_position + Vector2(dir * 75.0, -40.0), ac, 135.0, 0.36)
	_spawn_ground_ring(global_position + Vector2(dir * 70.0, 0.0), ac, 170.0, 0.42)
	CombatJuice.spawn_afterimage(sprite, _ghost_color())
	CombatJuice.camera_shake(11.0, 0.2)


func _try_skill3_barrage() -> void:
	if _skill3_cd > 0.0 or state in [State.ULTIMATE, State.HURT]:
		return
	_skill3_cd = 3.2
	state = State.SKILL
	if _start_timeline_move("skill3"):
		_state_timer = get_anim_duration("skill3", 0.45, _atk_spd_mult())
		return
	var s3_anim := _pick_next_special_anim("skill3")
	play_anim(s3_anim)
	_state_timer = get_anim_duration(s3_anim, 0.65, _atk_spd_mult())
	_play_hit_sfx()
	var dir := 1.0 if facing_right else -1.0
	var ac := _accent_col()
	CombatJuice.camera_zoom_punch(1.22, 0.35)
	CombatJuice.trigger_screen_flash(ac, 0.2, 0.14)
	for hit_i in 3:
		get_tree().create_timer(hit_i * 0.13).timeout.connect(func() -> void:
			if not is_instance_valid(self) or health <= 0.0:
				return
			_play_hit_sfx()
			_spawn_vfx(visual_pivot.global_position + Vector2(dir * (65.0 + hit_i * 22.0), -42.0), ac, 110.0, 0.26)
			for e in _get_live_enemies():
				if global_position.distance_to(e.global_position) < 200.0 and absf(global_position.y - e.global_position.y) < 55.0:
					var dmg := base_damage * 1.15 * _dmg_mult()
					e.take_hit(dmg, Vector2(dir * 95.0, 0.0), 110.0, self)
					hit_landed.emit(e, dmg, false)
		)


func _try_skill4_slam() -> void:
	if _skill4_cd > 0.0 or state in [State.ULTIMATE, State.HURT]:
		return
	_skill4_cd = 4.0
	state = State.SKILL
	var s4_anim := _pick_next_special_anim("skill4")
	play_anim(s4_anim)
	_state_timer = get_anim_duration(s4_anim, 0.72, _atk_spd_mult())
	_play_hit_sfx()
	var ac := _accent_col()
	CombatJuice.trigger_screen_flash(ac, 0.3, 0.18)
	CombatJuice.camera_shake(16.0, 0.32)
	_spawn_vfx(visual_pivot.global_position + Vector2(0, -45), ac, 185.0, 0.44)
	_spawn_ground_ring(global_position, ac, 240.0, 0.5)
	for e in _get_live_enemies():
		if global_position.distance_to(e.global_position) < 220.0:
			var push := (e.global_position - global_position).normalized()
			var dmg := base_damage * 2.8 * _dmg_mult()
			e.take_hit(dmg, push * 290.0, 340.0, self)
			hit_landed.emit(e, dmg, true)


func _try_ultimate2() -> void:
	if state == State.ULTIMATE or energy < 60.0:
		return
	energy = maxf(0.0, energy - 60.0)
	energy_changed.emit(energy, max_energy)
	state = State.ULTIMATE
	_state_timer = 1.65
	_ult_hits_left = 8
	_ult_tick_timer = 0.14
	is_invulnerable = true
	play_anim("ultimate2")
	var ac := _accent_col()
	var port: Texture2D = character_data.cutin_portrait if (character_data and character_data.cutin_portrait) else DEFAULT_PORTRAIT
	var title_txt := (character_data.ultimate_title + " MAX!") if character_data else "MAX ULTIMATE!"
	CombatJuice.trigger_domain_backdrop(Color(ac.r * 0.16, ac.g * 0.16, ac.b * 0.22, 0.88), 2.1)
	await CombatJuice.trigger_super_cutin(port, 0.9, title_txt)
	_spawn_ground_ring(global_position, ac, 300.0, 0.65)
	_spawn_vfx(visual_pivot.global_position + Vector2(0, -50), ac, 210.0, 0.55)
	CombatJuice.camera_shake(22.0, 0.45)


func _try_signature_skill() -> void:
	if _skill_cd > 0.0 or state in [State.ULTIMATE, State.HURT]:
		return
	_skill_cd = 2.0
	if _start_timeline_move("skill"):
		state = State.SKILL
		_state_timer = get_anim_duration("skill", 0.52, _atk_spd_mult())
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var dir := Vector2.RIGHT if facing_right else Vector2.LEFT
	var u := character_data.universe_id if character_data else CharacterData.UniverseId.ONE_PIECE
	var proj := PROJECTILE_SCENE.instantiate() as SkillProjectile
	root.add_child(proj)
	proj.global_position = visual_pivot.global_position + Vector2(dir.x * 46.0, -44.0)
	_play_hit_sfx()
	state = State.SKILL
	play_anim("skill")
	_state_timer = get_anim_duration("skill", 0.42, _atk_spd_mult())

	var cfg := {
		"dir": dir,
		"damage": base_damage * 2.1 * _dmg_mult(),
	}
	match u:
		CharacterData.UniverseId.BORUTO:
			# Vanishing Rasengan: fast spinning cyan/magenta orb
			cfg["shape"] = SkillProjectile.ShapeType.ORB
			cfg["speed"] = 580.0
			cfg["radius"] = 30.0
			cfg["color_main"] = Color(0.25, 0.92, 1.0)
			cfg["color_core"] = Color(1.0, 0.45, 1.0)
			cfg["launch_z"] = 140.0
		CharacterData.UniverseId.JUJUTSU_KAISEN:
			# Reversal: Red high-impact blast
			cfg["shape"] = SkillProjectile.ShapeType.ORB
			cfg["speed"] = 520.0
			cfg["radius"] = 40.0
			cfg["damage"] = base_damage * 2.6 * _dmg_mult()
			cfg["knockback"] = 360.0
			cfg["color_main"] = Color(1.0, 0.14, 0.25)
			cfg["color_core"] = Color(1.0, 0.88, 0.88)
			cfg["launch_z"] = 180.0
		CharacterData.UniverseId.BLACK_CLOVER:
			# Spirit Wind Slash: wide emerald crescent wave
			cfg["shape"] = SkillProjectile.ShapeType.CRESCENT
			cfg["speed"] = 620.0
			cfg["radius"] = 46.0
			cfg["color_main"] = Color(0.22, 1.0, 0.52)
			cfg["color_core"] = Color(0.88, 1.0, 0.92)
			cfg["launch_z"] = 280.0
		_:
			# Luffy Rubber Ray: golden punch beam
			cfg["shape"] = SkillProjectile.ShapeType.FIST_BEAM
			cfg["speed"] = 540.0
			cfg["radius"] = 34.0
			cfg["color_main"] = Color(1.0, 0.86, 0.22)
			cfg["color_core"] = Color(1.0, 1.0, 1.0)
			cfg["launch_z"] = 200.0
	proj.setup(cfg, self, _get_live_enemies)
	_spawn_vfx(proj.global_position, cfg["color_main"], 115.0, 0.32)
	_spawn_ground_ring(global_position, cfg["color_main"], 175.0, 0.44)
	CombatJuice.trigger_screen_flash(cfg["color_main"], 0.18, 0.12)
	CombatJuice.camera_shake(9.0, 0.16)


func _try_assist_summon() -> void:
	if _assist_cd > 0.0:
		return
	_assist_cd = 12.0
	var root := get_tree().current_scene
	if root == null:
		return
	var assist_data: CharacterData = null
	if has_node("/root/GameManager"):
		assist_data = get_node("/root/GameManager").get_assist_for(character_data)
	var summon := ASSIST_SCENE.instantiate() as AssistSummon
	root.add_child(summon)
	var off := -65.0 if facing_right else 65.0
	summon.global_position = global_position + Vector2(off, 0.0)
	summon.setup(assist_data, self, facing_right)


func _try_dash() -> void:
	if state in [State.ULTIMATE, State.DASH]:
		return
	# Z-Vanish check against any nearby telegraphing enemy (Gojo has wider Limitless window!)
	var d_range := character_data.dodge_range if character_data else 220.0
	for enemy in _get_live_enemies():
		if enemy.is_attacking_telegraph and global_position.distance_to(enemy.global_position) < d_range:
			_trigger_z_vanish(enemy)
			return

	# Soul Orb: Dash Lightning burst at departure point
	if has_node("/root/GameManager") and get_node("/root/GameManager").has_dash_lightning:
		_spawn_vfx(visual_pivot.global_position + Vector2(0, -35), Color(0.75, 0.45, 1.0), 115.0, 0.32)
		for enemy in _get_live_enemies():
			if global_position.distance_to(enemy.global_position) < 130.0:
				var dir := (enemy.global_position - global_position).normalized()
				enemy.take_hit(base_damage * 0.9 * _dmg_mult(), dir * 150.0, 90.0, self)
				hit_landed.emit(enemy, base_damage * 0.9 * _dmg_mult(), false)

	var input_dir := _get_move_input()
	if input_dir == Vector2.ZERO:
		input_dir = Vector2.RIGHT if facing_right else Vector2.LEFT
	_dash_dir = input_dir
	set_facing(_dash_dir.x >= 0.0 if absf(_dash_dir.x) > 0.01 else facing_right)
	state = State.DASH
	_state_timer = 0.22
	_afterimages_left = 4
	_afterimage_timer = 0.0
	is_invulnerable = true
	end_attack()
	play_anim("dash")


func _trigger_z_vanish(enemy: BaseCharacter) -> void:
	CombatJuice.trigger_vanish_flash(0.24)
	perfect_dodge.emit()
	_spawn_vfx(visual_pivot.global_position + Vector2(0, -40), Color(0.6, 0.9, 1.0), 90.0, 0.3)
	var behind_offset := -70.0 if enemy.facing_right else 70.0
	global_position = enemy.global_position + Vector2(behind_offset, 0.0)
	set_facing(enemy.facing_right)
	_spawn_vfx(visual_pivot.global_position + Vector2(0, -40), Color(1.0, 0.3, 0.3), 85.0, 0.28)
	state = State.IDLE
	_state_timer = 0.0
	is_invulnerable = true
	get_tree().create_timer(0.35).timeout.connect(func() -> void: is_invulnerable = false)


func _try_combo_attack() -> void:
	if state == State.ULTIMATE or state == State.HURT:
		return
	var spd := _atk_spd_mult()
	if z_height > 12.0 or state == State.AIR_LAUNCHER:
		state = State.AIR_COMBO
		if _start_timeline_move("air_combo"):
			_state_timer = get_anim_duration("air_combo", 0.36, spd)
			return
		play_anim("air_combo")
		_state_timer = get_anim_duration("air_combo", 0.34, spd)
		begin_attack(base_damage * 1.4 * _dmg_mult(), 90.0, 190.0, 58.0)
		return

	if state == State.IDLE or state == State.MOVE:
		state = State.COMBO1
		_combo_buffer_timer = 0.0
		if _start_timeline_move("combo1"):
			_state_timer = get_anim_duration("combo1", 0.36, spd)
			return
		play_anim("combo1")
		_state_timer = get_anim_duration("combo1", 0.34, spd)
		begin_attack(base_damage * _dmg_mult(), 120.0, 0.0, 58.0)
	elif state == State.COMBO1 or state == State.COMBO2:
		# 0.15s input buffering for responsive combos
		_combo_buffer_timer = input_buffer_time


func _try_launcher() -> void:
	if state in [State.ULTIMATE, State.HURT, State.AIR_LAUNCHER]:
		return
	var lz := character_data.launcher_z if character_data else 420.0
	state = State.AIR_LAUNCHER
	if _start_timeline_move("air_launcher"):
		_state_timer = get_anim_duration("air_launcher", 0.5, _atk_spd_mult())
		return
	play_anim("air_launcher")
	_state_timer = get_anim_duration("air_launcher", 0.46, _atk_spd_mult())
	begin_attack(base_damage * 1.6 * _dmg_mult(), 80.0, lz, 64.0)
	z_velocity = lz


func _try_ultimate() -> void:
	if state == State.ULTIMATE or energy < 50.0:
		return
	energy = maxf(0.0, energy - 50.0)
	energy_changed.emit(energy, max_energy)
	state = State.ULTIMATE
	_state_timer = 1.45
	_ult_hits_left = 6
	_ult_tick_timer = 0.14
	is_invulnerable = true
	if aura_sprite:
		aura_sprite.visible = true
		aura_sprite.modulate = _accent_col()
	play_anim("ultimate")
	if _sfx_player and _ult_sound:
		_sfx_player.stream = _ult_sound
		_sfx_player.play()
	var port: Texture2D = DEFAULT_PORTRAIT
	var title_txt := "ULTIMATE!"
	if character_data:
		if character_data.cutin_portrait:
			port = character_data.cutin_portrait
		title_txt = character_data.ultimate_title
	await CombatJuice.trigger_super_cutin(port, 0.85, title_txt)
	if _start_timeline_move("ultimate"):
		_state_timer = get_anim_duration("ultimate", 1.15, 1.0)
		_ult_hits_left = 0
		return

	var u := character_data.universe_id if character_data else CharacterData.UniverseId.ONE_PIECE
	var dir := Vector2.RIGHT if facing_right else Vector2.LEFT
	var root := get_tree().current_scene
	if u == CharacterData.UniverseId.JUJUTSU_KAISEN:
		# Gojo Infinite Void backdrop (layer=-1) + Hollow Purple sphere
		CombatJuice.trigger_domain_backdrop(Color(0.04, 0.01, 0.14, 0.88), 1.9)
		if root:
			var hp := PROJECTILE_SCENE.instantiate() as SkillProjectile
			root.add_child(hp)
			hp.global_position = visual_pivot.global_position + Vector2(dir.x * 60.0, -48.0)
			hp.setup({
				"dir": dir, "speed": 360.0, "damage": base_damage * 1.4 * _dmg_mult(),
				"radius": 68.0, "color_main": Color(0.75, 0.22, 1.0), "color_core": Color(1.0, 0.92, 1.0),
				"shape": SkillProjectile.ShapeType.PURPLE_SPHERE, "multi_hit": true, "lifetime": 1.6, "launch_z": 180.0
			}, self, _get_live_enemies)
	elif u == CharacterData.UniverseId.BORUTO:
		# Boruto Uzuhiko Rasengan vortex projectile
		if root:
			var uz := PROJECTILE_SCENE.instantiate() as SkillProjectile
			root.add_child(uz)
			uz.global_position = visual_pivot.global_position + Vector2(dir.x * 55.0, -42.0)
			uz.setup({
				"dir": dir, "speed": 430.0, "damage": base_damage * 1.3 * _dmg_mult(),
				"radius": 58.0, "color_main": Color(0.25, 0.92, 1.0), "color_core": Color(1.0, 0.45, 1.0),
				"shape": SkillProjectile.ShapeType.ORB, "multi_hit": true, "lifetime": 1.4, "launch_z": 150.0
			}, self, _get_live_enemies)
	elif u == CharacterData.UniverseId.BLACK_CLOVER:
		# Yuno Spirit Storm: massive emerald wind barrage
		CombatJuice.trigger_domain_backdrop(Color(0.02, 0.14, 0.08, 0.55), 1.6)
		if root:
			var ws := PROJECTILE_SCENE.instantiate() as SkillProjectile
			root.add_child(ws)
			ws.global_position = visual_pivot.global_position + Vector2(dir.x * 50.0, -42.0)
			ws.setup({
				"dir": dir, "speed": 490.0, "damage": base_damage * 1.3 * _dmg_mult(),
				"radius": 72.0, "color_main": Color(0.22, 1.0, 0.52), "color_core": Color(0.9, 1.0, 0.94),
				"shape": SkillProjectile.ShapeType.CRESCENT, "multi_hit": true, "lifetime": 1.4, "launch_z": 310.0
			}, self, _get_live_enemies)

	_spawn_vfx(visual_pivot.global_position + Vector2(60.0 if facing_right else -60.0, -50), _accent_col(), 145.0, 0.55)


func _spawn_combo3_shockwave() -> void:
	var dir := 1.0 if facing_right else -1.0
	var center := visual_pivot.global_position + Vector2(dir * 130.0, -40.0)
	_spawn_vfx(center, Color(0.35, 0.9, 1.0), 130.0, 0.35)
	for enemy in _get_live_enemies():
		if enemy.global_position.distance_to(global_position + Vector2(dir * 120.0, 0.0)) < 150.0:
			var dmg := base_damage * 1.5 * _dmg_mult()
			enemy.take_hit(dmg, Vector2(dir * 260.0, 0.0), 120.0, self)
			hit_landed.emit(enemy, dmg, false)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_state_timer = maxf(0.0, _state_timer - delta)
	_combo_buffer_timer = maxf(0.0, _combo_buffer_timer - delta)
	_assist_cd = maxf(0.0, _assist_cd - delta)
	_skill_cd = maxf(0.0, _skill_cd - delta)
	_skill2_cd = maxf(0.0, _skill2_cd - delta)
	_skill3_cd = maxf(0.0, _skill3_cd - delta)
	_skill4_cd = maxf(0.0, _skill4_cd - delta)
	# Ready-to-Ultimate JUS MUGEN aura cue
	if aura_sprite != null and state != State.ULTIMATE:
		aura_sprite.visible = energy >= 50.0
		if aura_sprite.visible:
			var ac := _accent_col()
			aura_sprite.modulate = Color(ac.r, ac.g, ac.b, 0.42 + 0.18 * sin(Time.get_ticks_msec() * 0.008))
	if controls_locked:
		velocity = Vector2.ZERO
		play_anim("idle")
		move_and_slide()
		return
	var move_input := _get_move_input()
	var spd := _atk_spd_mult()

	match state:
		State.IDLE, State.MOVE:
			velocity = move_input * move_speed + knockback_velocity
			if move_input.length() > 0.05:
				if absf(move_input.x) > 0.05:
					set_facing(move_input.x > 0.0)
				state = State.MOVE
				play_anim("run")
			else:
				state = State.IDLE
				play_anim("idle")

		State.DASH:
			velocity = _dash_dir * dash_speed
			_afterimage_timer -= delta
			if _afterimages_left > 0 and _afterimage_timer <= 0.0:
				CombatJuice.spawn_afterimage(sprite, _ghost_color())
				_afterimages_left -= 1
				_afterimage_timer = 0.045
			if _state_timer <= 0.0:
				is_invulnerable = false
				state = State.IDLE

		State.COMBO1:
			velocity = Vector2(28.0 if facing_right else -28.0, 0.0)
			if _state_timer <= 0.0:
				end_attack()
				if _combo_buffer_timer > 0.0:
					_combo_buffer_timer = 0.0
					state = State.COMBO2
					if _start_timeline_move("combo2"):
						_state_timer = get_anim_duration("combo2", 0.38, spd)
					else:
						play_anim("combo2")
						_state_timer = get_anim_duration("combo2", 0.36, spd)
						begin_attack(base_damage * 1.3 * _dmg_mult(), 140.0, 0.0, 64.0)
				else:
					_active_move_name = ""
					state = State.IDLE

		State.COMBO2:
			velocity = Vector2(36.0 if facing_right else -36.0, 0.0)
			if _state_timer <= 0.0:
				end_attack()
				if _combo_buffer_timer > 0.0:
					_combo_buffer_timer = 0.0
					state = State.COMBO3
					if _start_timeline_move("combo3"):
						_state_timer = get_anim_duration("combo3", 0.5, spd)
					else:
						play_anim("combo3")
						_state_timer = get_anim_duration("combo3", 0.46, spd)
						begin_attack(base_damage * 2.0 * _dmg_mult(), 290.0, 120.0, 76.0)
					if has_node("/root/GameManager") and get_node("/root/GameManager").has_combo3_shockwave:
						_spawn_combo3_shockwave()
				else:
					_active_move_name = ""
					state = State.IDLE

		State.COMBO3, State.AIR_LAUNCHER, State.AIR_COMBO, State.SKILL:
			velocity = move_input * (move_speed * 0.45) + Vector2(36.0 if facing_right else -36.0, 0.0)
			_afterimage_timer -= delta
			if _afterimage_timer <= 0.0 and state in [State.COMBO3, State.AIR_LAUNCHER, State.SKILL]:
				CombatJuice.spawn_afterimage(sprite, _ghost_color())
				_afterimage_timer = 0.07
			if _state_timer <= 0.0:
				end_attack()
				# Automatic Start -> Mid -> Remate MUGEN timeline chaining!
				if not _active_move_name.is_empty() and _move_timeline.has(_active_move_name):
					var nxt := str(_move_timeline[_active_move_name].get("next", ""))
					if not nxt.is_empty() and _start_timeline_move(nxt):
						_state_timer = get_anim_duration(nxt, 0.42, _atk_spd_mult())
						return
				_active_move_name = ""
				state = State.IDLE

		State.ULTIMATE:
			velocity = Vector2.ZERO
			_ult_tick_timer -= delta
			if _ult_hits_left > 0 and _ult_tick_timer <= 0.0:
				_ult_hits_left -= 1
				_ult_tick_timer = 0.17
				begin_attack(base_damage * 1.2 * _dmg_mult(), 95.0, 140.0 if _ult_hits_left == 0 else 40.0, 95.0)
				var fx_off := Vector2(85.0 if facing_right else -85.0, -45.0)
				_spawn_vfx(visual_pivot.global_position + fx_off, Color(1.0, 0.85, 0.25), 110.0, 0.25)
				CombatJuice.camera_shake(12.0, 0.16)
				for enemy in _get_live_enemies():
					if global_position.distance_to(enemy.global_position) < 230.0 and absf(global_position.y - enemy.global_position.y) < 60.0:
						var dir := 1.0 if facing_right else -1.0
						var kb := Vector2(dir * (280.0 if _ult_hits_left == 0 else 70.0), 0.0)
						var lz := 260.0 if _ult_hits_left == 0 else 40.0
						var dmg := base_damage * 1.2 * _dmg_mult()
						enemy.take_hit(dmg, kb, lz, self)
						hit_landed.emit(enemy, dmg, lz > 100.0)
			if _state_timer <= 0.0:
				end_attack()
				is_invulnerable = false
				if aura_sprite:
					aura_sprite.visible = false
				state = State.IDLE

		State.HURT:
			velocity = knockback_velocity
			if _state_timer <= 0.0:
				state = State.IDLE

	move_and_slide()


func take_hit(damage: float, kb_vec: Vector2, launch_z: float, attacker: BaseCharacter) -> void:
	var prev_hp := health
	super.take_hit(damage, kb_vec, launch_z, attacker)
	if health < prev_hp and state != State.ULTIMATE:
		end_attack()
		state = State.HURT
		_state_timer = 0.26
		play_anim("hurt")

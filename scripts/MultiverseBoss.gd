extends BaseCharacter
class_name MultiverseBoss
## Data-driven 2-phase Boss accepting any CharacterData.tres with Super Armor bar,
## distance-aware AI, Z-Vanish counter after 10 hits, and telegraphed Ultimate Cut-in.

signal armor_changed(current: float, maximum: float)
signal phase_changed(new_phase: int)

enum BossState { INTRO, IDLE, DASH, COMBO, RANGED, ULTIMATE_WARN, ULTIMATE_FIRE, STUNNED, PHASE_TRANSITION, DEAD }

const VFX_SCENE := preload("res://scenes/VFXEffect.tscn")
const DEFAULT_PORTRAIT := preload("res://assets/characters/luffy/portrait.png")

@export var character_data: CharacterData = null
@export var max_armor: float = 100.0
@export var difficulty_speed_mult: float = 1.0 # 1.0 normal, 1.3 nightmare
@export var immortal_practice: bool = false

var boss_state: BossState = BossState.IDLE
var phase: int = 1
var armor: float = 100.0
var _ai_timer: float = 1.6
var _state_timer: float = 0.0
var _combo_step: int = 0
var _hits_taken_chain: int = 0
var _player_ref: BaseCharacter = null
var _base_tint: Color = Color(0.95, 0.85, 1.0, 1.0)
var _warn_circle: ColorRect = null


func _ready() -> void:
	max_health = 380.0
	super._ready()
	if character_data != null:
		apply_boss_data(character_data)
	armor = max_armor
	armor_changed.emit(armor, max_armor)
	_build_warning_zone()
	set_facing(false)
	play_anim("idle")


func apply_boss_data(data: CharacterData) -> void:
	character_data = data
	if data == null:
		return
	max_health = maxf(340.0, data.max_hp * 2.5)
	health = max_health
	move_speed = data.move_speed * 0.72
	_base_tint = data.tint_color
	if sprite != null:
		if data.sprite_frames != null:
			sprite.sprite_frames = data.sprite_frames
		sprite.modulate = _base_tint
		play_anim("idle")
	health_changed.emit(health, max_health)


func _build_warning_zone() -> void:
	_warn_circle = ColorRect.new()
	_warn_circle.size = Vector2(240, 120)
	_warn_circle.position = Vector2(-120, -60)
	_warn_circle.color = Color(1.0, 0.12, 0.12, 0.38)
	_warn_circle.visible = false
	_warn_circle.z_index = -2
	add_child(_warn_circle)


func set_player_ref(p: BaseCharacter) -> void:
	_player_ref = p


func _get_base_modulate() -> Color:
	return _base_tint


func _spawn_vfx(pos: Vector2, col: Color, radius: float = 95.0, dur: float = 0.32) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var vfx := VFX_SCENE.instantiate()
	root.add_child(vfx)
	vfx.global_position = pos
	if vfx.has_method("setup_burst"):
		vfx.setup_burst(col, radius, dur)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if boss_state in [BossState.DEAD, BossState.INTRO]:
		velocity = knockback_velocity if boss_state == BossState.DEAD else Vector2.ZERO
		move_and_slide()
		return

	_state_timer = maxf(0.0, _state_timer - delta)
	var spd := difficulty_speed_mult * (1.2 if phase == 2 else 1.0)

	match boss_state:
		BossState.IDLE:
			velocity = knockback_velocity
			is_attacking_telegraph = false
			if _player_ref != null:
				set_facing(_player_ref.global_position.x >= global_position.x)
			_ai_timer -= delta * spd
			if _ai_timer <= 0.0:
				_choose_next_action(spd)
			play_anim("idle")

		BossState.DASH:
			var dir := Vector2.RIGHT if facing_right else Vector2.LEFT
			if _player_ref != null:
				dir = (_player_ref.global_position - global_position).normalized()
			velocity = dir * 420.0 * spd
			if _state_timer <= 0.0:
				_start_combo_step(1, spd)

		BossState.COMBO:
			velocity = Vector2((65.0 if facing_right else -65.0) * spd, 0.0)
			if _state_timer <= 0.0:
				end_attack()
				if _combo_step < 3:
					_start_combo_step(_combo_step + 1, spd)
				else:
					boss_state = BossState.IDLE
					is_attacking_telegraph = false
					_ai_timer = 1.4 / spd

		BossState.RANGED:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_fire_ranged_burst()
				boss_state = BossState.IDLE
				is_attacking_telegraph = false
				_ai_timer = 1.8 / spd

		BossState.ULTIMATE_WARN:
			velocity = Vector2.ZERO
			is_attacking_telegraph = true
			if _warn_circle:
				_warn_circle.visible = true
				_warn_circle.color.a = 0.28 + 0.22 * absf(sin(Time.get_ticks_msec() * 0.02))
			if _state_timer <= 0.0:
				_trigger_boss_ultimate()

		BossState.ULTIMATE_FIRE:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				if _warn_circle:
					_warn_circle.visible = false
				end_attack()
				is_attacking_telegraph = false
				boss_state = BossState.IDLE
				_ai_timer = 2.4 / spd

		BossState.STUNNED:
			velocity = knockback_velocity
			is_attacking_telegraph = false
			play_anim("hurt")
			if _state_timer <= 0.0 and z_height <= 1.0:
				armor = max_armor
				armor_changed.emit(armor, max_armor)
				boss_state = BossState.IDLE
				_ai_timer = 1.1

		BossState.PHASE_TRANSITION:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				is_invulnerable = false
				boss_state = BossState.ULTIMATE_WARN
				_state_timer = 1.05
				if _warn_circle:
					_warn_circle.visible = true

	move_and_slide()


func _choose_next_action(spd: float) -> void:
	if _player_ref == null:
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	set_facing(_player_ref.global_position.x >= global_position.x)

	if phase == 2 and randf() < 0.28:
		boss_state = BossState.ULTIMATE_WARN
		_state_timer = 1.0
		is_attacking_telegraph = true
		play_anim("ultimate")
	elif dist < 95.0:
		_start_combo_step(1, spd)
	elif dist <= 220.0:
		boss_state = BossState.DASH
		_state_timer = 0.34 / spd
		is_attacking_telegraph = true
		play_anim("dash")
	else:
		boss_state = BossState.RANGED
		_state_timer = 0.55 / spd
		is_attacking_telegraph = true
		play_anim("combo3")


func _start_combo_step(step: int, spd: float) -> void:
	_combo_step = step
	boss_state = BossState.COMBO
	_state_timer = 0.28 / spd
	is_attacking_telegraph = true
	play_anim("combo%d" % step)
	var dmg := 9.0 + step * 3.0
	begin_attack(dmg, 130.0 + step * 40.0, 90.0 if step == 3 else 0.0, 58.0)


func _fire_ranged_burst() -> void:
	var dir := 1.0 if facing_right else -1.0
	var burst_pos := global_position + Vector2(dir * 185.0, -35.0)
	_spawn_vfx(burst_pos, Color(0.95, 0.35, 0.35), 110.0, 0.36)
	CombatJuice.camera_shake(9.0, 0.18)
	if _player_ref != null and _player_ref.global_position.distance_to(global_position + Vector2(dir * 185.0, 0.0)) < 115.0:
		_player_ref.take_hit(14.0, Vector2(dir * 220.0, 0.0), 80.0, self)


func _trigger_boss_ultimate() -> void:
	boss_state = BossState.ULTIMATE_FIRE
	_state_timer = 0.55
	var port: Texture2D = DEFAULT_PORTRAIT
	if character_data and character_data.cutin_portrait:
		port = character_data.cutin_portrait
	await CombatJuice.trigger_super_cutin(port, 0.72)
	_spawn_vfx(global_position + Vector2(0, -40), Color(1.0, 0.2, 0.2), 180.0, 0.48)
	CombatJuice.camera_shake(18.0, 0.35)
	if _player_ref != null and _player_ref.global_position.distance_to(global_position) < 165.0:
		var dir := 1.0 if _player_ref.global_position.x >= global_position.x else -1.0
		_player_ref.take_hit(24.0, Vector2(dir * 320.0, 0.0), 210.0, self)


func _vanish_behind_player() -> void:
	if _player_ref == null:
		return
	_hits_taken_chain = 0
	var behind := -85.0 if _player_ref.facing_right else 85.0
	global_position = _player_ref.global_position + Vector2(behind, 0.0)
	set_facing(_player_ref.facing_right)
	_spawn_vfx(global_position + Vector2(0, -40), Color(0.95, 0.3, 0.95), 90.0, 0.28)
	boss_state = BossState.IDLE
	_ai_timer = 0.45


func take_hit(damage: float, kb_vec: Vector2, launch_z: float, _attacker: BaseCharacter) -> void:
	if boss_state == BossState.DEAD or is_invulnerable:
		return

	if not immortal_practice:
		health = maxf(0.0, health - damage)
	health_changed.emit(health, max_health)
	_flash_hit()

	_hits_taken_chain += 1
	if _hits_taken_chain >= 10 and boss_state != BossState.STUNNED:
		_vanish_behind_player()
		return

	# Check Phase 2 transition
	if phase == 1 and health > 0.0 and health <= max_health * 0.5:
		phase = 2
		_base_tint = Color(1.0, 0.45, 0.45, 1.0)
		if aura_sprite:
			aura_sprite.visible = true
			aura_sprite.modulate = Color(1.0, 0.25, 0.3, 0.95)
		is_invulnerable = true
		boss_state = BossState.PHASE_TRANSITION
		_state_timer = 1.5
		end_attack()
		CombatJuice.camera_shake(16.0, 0.4)
		_spawn_vfx(global_position + Vector2(0, -40), Color(1.0, 0.25, 0.25), 160.0, 0.45)
		if _player_ref != null:
			var push_dir := (_player_ref.global_position - global_position).normalized()
			_player_ref.knockback_velocity = push_dir * 380.0
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.BOSS_P2)
		phase_changed.emit(2)
		return

	# Check Death
	if health <= 0.0:
		boss_state = BossState.DEAD
		end_attack()
		is_attacking_telegraph = false
		if _warn_circle:
			_warn_circle.visible = false
		if aura_sprite:
			aura_sprite.visible = false
		play_anim("hurt")
		CombatJuice.trigger_ko_finish()
		died.emit(self)
		return

	# Super Armor check
	if boss_state == BossState.STUNNED:
		knockback_velocity = kb_vec
		if launch_z > 0.0:
			z_velocity = launch_z
		play_anim("hurt")
	else:
		armor = maxf(0.0, armor - damage * 1.65)
		armor_changed.emit(armor, max_armor)
		if armor <= 0.0:
			boss_state = BossState.STUNNED
			_state_timer = 3.0
			end_attack()
			is_attacking_telegraph = false
			if _warn_circle:
				_warn_circle.visible = false
			CombatJuice.hitstop(0.12)
			CombatJuice.camera_shake(14.0, 0.28)
			_spawn_vfx(global_position + Vector2(0, -45), Color(1.0, 0.9, 0.25), 125.0, 0.36)
			knockback_velocity = kb_vec * 0.8
			if launch_z > 0.0:
				z_velocity = launch_z


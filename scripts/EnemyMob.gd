extends BaseCharacter
class_name EnemyMob
## Basic dungeon minion AI: chases player, aligns Y-depth, flashes red, attacks.

enum MobState { CHASE, TELEGRAPH, ATTACK, HURT, DEAD }

var mob_state: MobState = MobState.CHASE
var _player_ref: BaseCharacter = null
var _state_timer: float = 0.0
var _attack_cd: float = 1.2
var _base_tint := Color(0.9, 0.45, 0.35, 1.0)


func _ready() -> void:
	max_health = 65.0
	move_speed = 135.0
	super._ready()
	if sprite:
		sprite.modulate = _base_tint
		sprite.scale = Vector2(0.85, 0.85)
	play_anim("idle")


func set_player_ref(p: BaseCharacter) -> void:
	_player_ref = p


func _get_base_modulate() -> Color:
	return _base_tint


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if mob_state == MobState.DEAD:
		velocity = knockback_velocity
		move_and_slide()
		return

	_state_timer = maxf(0.0, _state_timer - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)

	match mob_state:
		MobState.CHASE:
			if _player_ref == null or _player_ref.health <= 0.0:
				velocity = Vector2.ZERO
				play_anim("idle")
			else:
				var diff := _player_ref.global_position - global_position
				set_facing(diff.x >= 0.0)
				if absf(diff.x) < 75.0 and absf(diff.y) < 26.0 and _attack_cd <= 0.0:
					_start_telegraph()
				else:
					var target_offset := Vector2(-60.0 if diff.x >= 0.0 else 60.0, 0.0)
					var steer := (_player_ref.global_position + target_offset - global_position)
					velocity = steer.normalized() * move_speed + knockback_velocity
					play_anim("run")

		MobState.TELEGRAPH:
			velocity = knockback_velocity * 0.4
			is_attacking_telegraph = true
			if sprite:
				var blink := sin(Time.get_ticks_msec() * 0.035) > 0.0
				sprite.modulate = Color(2.4, 0.25, 0.25, 1.0) if blink else _base_tint
			if _state_timer <= 0.0:
				_start_attack()

		MobState.ATTACK:
			velocity = Vector2(70.0 if facing_right else -70.0, 0.0)
			if _state_timer <= 0.0:
				end_attack()
				is_attacking_telegraph = false
				if sprite:
					sprite.modulate = _base_tint
				_attack_cd = 1.6
				mob_state = MobState.CHASE

		MobState.HURT:
			velocity = knockback_velocity
			is_attacking_telegraph = false
			if _state_timer <= 0.0 and z_height <= 1.0:
				mob_state = MobState.CHASE
				if sprite:
					sprite.modulate = _base_tint

	move_and_slide()


func _start_telegraph() -> void:
	mob_state = MobState.TELEGRAPH
	_state_timer = 0.55
	is_attacking_telegraph = true
	end_attack()
	play_anim("combo1")


func _start_attack() -> void:
	mob_state = MobState.ATTACK
	_state_timer = 0.25
	is_attacking_telegraph = true
	play_anim("combo2")
	begin_attack(8.0, 120.0, 0.0, 52.0)


func take_hit(damage: float, kb_vec: Vector2, launch_z: float, attacker: BaseCharacter) -> void:
	if mob_state == MobState.DEAD:
		return
	super.take_hit(damage, kb_vec, launch_z, attacker)
	if health <= 0.0:
		mob_state = MobState.DEAD
		end_attack()
		is_attacking_telegraph = false
		play_anim("hurt")
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.4)
		tw.tween_callback(queue_free)
		return
	mob_state = MobState.HURT
	_state_timer = 0.28
	end_attack()
	is_attacking_telegraph = false
	play_anim("hurt")


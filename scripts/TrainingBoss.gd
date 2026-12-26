extends BaseCharacter
class_name TrainingBoss
## 2-phase training/final boss that receives Z-launch/knockback and telegraphs attacks.

enum BossState { IDLE, TELEGRAPH, ATTACK, HURT, DEAD }

@export var attack_interval: float = 3.0

var boss_state: BossState = BossState.IDLE
var phase: int = 1
var _ai_timer: float = 3.0
var _state_timer: float = 0.0
var _player_ref: BaseCharacter = null
var _base_tint := Color(0.55, 0.35, 0.65, 1.0)


func _ready() -> void:
	max_health = 320.0
	super._ready()
	if sprite:
		sprite.modulate = _base_tint
	set_facing(false)
	play_anim("idle")
	_ai_timer = attack_interval


func set_player_ref(p: BaseCharacter) -> void:
	_player_ref = p


func _get_base_modulate() -> Color:
	return _base_tint


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if boss_state == BossState.DEAD:
		velocity = knockback_velocity
		move_and_slide()
		return

	_state_timer = maxf(0.0, _state_timer - delta)

	match boss_state:
		BossState.IDLE:
			velocity = knockback_velocity
			if _player_ref != null:
				set_facing(_player_ref.global_position.x >= global_position.x)
				var d := _player_ref.global_position - global_position
				if phase == 2 and d.length() > 110.0:
					velocity += d.normalized() * 115.0
			_ai_timer -= delta
			if _ai_timer <= 0.0:
				_start_telegraph()
			play_anim("idle")

		BossState.TELEGRAPH:
			velocity = knockback_velocity * 0.5
			is_attacking_telegraph = true
			if sprite:
				var blink := sin(Time.get_ticks_msec() * 0.03) > 0.0
				sprite.modulate = Color(2.4, 0.35, 0.35, 1.0) if blink else _base_tint
			if _state_timer <= 0.0:
				_start_attack()

		BossState.ATTACK:
			velocity = Vector2((85.0 if phase == 2 else 55.0) * (1.0 if facing_right else -1.0), 0.0)
			if _state_timer <= 0.0:
				end_attack()
				is_attacking_telegraph = false
				if sprite:
					sprite.modulate = _base_tint
				boss_state = BossState.IDLE
				_ai_timer = attack_interval * (0.65 if phase == 2 else 1.0)

		BossState.HURT:
			velocity = knockback_velocity
			is_attacking_telegraph = false
			if _state_timer <= 0.0 and z_height <= 1.0:
				boss_state = BossState.IDLE
				if sprite:
					sprite.modulate = _base_tint

	move_and_slide()


func _start_telegraph() -> void:
	boss_state = BossState.TELEGRAPH
	_state_timer = 0.58 if phase == 2 else 0.72
	is_attacking_telegraph = true
	end_attack()
	play_anim("combo1")


func _start_attack() -> void:
	boss_state = BossState.ATTACK
	_state_timer = 0.32
	is_attacking_telegraph = true
	if sprite:
		sprite.modulate = Color(1.8, 0.35, 0.35, 1.0)
	play_anim("combo2")
	begin_attack(18.0 if phase == 2 else 12.0, 230.0 if phase == 2 else 200.0, 100.0 if phase == 2 else 80.0, 68.0)


func take_hit(damage: float, kb_vec: Vector2, launch_z: float, attacker: BaseCharacter) -> void:
	if boss_state == BossState.DEAD:
		return
	super.take_hit(damage, kb_vec, launch_z, attacker)
	if phase == 1 and health > 0.0 and health <= max_health * 0.5:
		phase = 2
		_base_tint = Color(0.95, 0.25, 0.32, 1.0)
		if aura_sprite:
			aura_sprite.visible = true
		CombatJuice.camera_shake(14.0, 0.35)
	if health <= 0.0:
		boss_state = BossState.DEAD
		end_attack()
		is_attacking_telegraph = false
		if aura_sprite:
			aura_sprite.visible = false
		play_anim("hurt")
		CombatJuice.trigger_ko_finish()
		return
	boss_state = BossState.HURT
	_state_timer = 0.28 if phase == 2 else 0.32
	end_attack()
	is_attacking_telegraph = false
	play_anim("hurt")

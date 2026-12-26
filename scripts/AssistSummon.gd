extends BaseCharacter
class_name AssistSummon
## Temporary ally summoned with L key: jumps in, performs one VFX-assisted launcher strike, vanishes.

const VFX_SCENE := preload("res://scenes/VFXEffect.tscn")

var _life_timer: float = 0.72
var _did_strike: bool = false
var _owner_player: BaseCharacter = null


func setup(data: CharacterData, owner_node: BaseCharacter, facing_r: bool) -> void:
	_owner_player = owner_node
	is_invulnerable = true
	if data != null and sprite != null:
		if data.sprite_frames != null:
			sprite.sprite_frames = data.sprite_frames
		sprite.modulate = Color(data.tint_color.r, data.tint_color.g, data.tint_color.b, 0.92)
	set_facing(facing_r)
	play_anim("air_launcher")
	z_velocity = 260.0
	_spawn_vfx(Color(0.55, 0.95, 1.0), 95.0)


func _spawn_vfx(col: Color, radius: float = 85.0) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var vfx := VFX_SCENE.instantiate()
	root.add_child(vfx)
	vfx.global_position = global_position + Vector2(0, -40)
	if vfx.has_method("setup_burst"):
		vfx.setup_burst(col, radius, 0.3)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_life_timer -= delta
	if not _did_strike and _life_timer < 0.52:
		_did_strike = true
		begin_attack(18.0, 120.0, 360.0, 74.0)
		_spawn_vfx(Color(1.0, 0.85, 0.25), 115.0)
		CombatJuice.camera_shake(9.0, 0.16)
	if _life_timer <= 0.15:
		end_attack()
	if _life_timer <= 0.0:
		_spawn_vfx(Color(0.8, 0.9, 1.0), 80.0)
		queue_free()


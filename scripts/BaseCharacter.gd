extends CharacterBody2D
class_name BaseCharacter
## 2.5D character base with fake Z-axis height, shadow, Hitbox/Hurtbox depth checks.

signal health_changed(current: float, maximum: float)
signal died(character: BaseCharacter)
signal hit_landed(target: BaseCharacter, damage: float, is_launcher: bool)

@export var max_health: float = 100.0
@export var move_speed: float = 260.0
@export var z_gravity: float = 1150.0
@export var facing_right: bool = true

var health: float = 100.0
var z_height: float = 0.0
var z_velocity: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var is_invulnerable: bool = false
var is_attacking_telegraph: bool = false
var _attack_damage: float = 10.0
var _attack_knockback: float = 160.0
var _attack_launch_z: float = 0.0
var _hit_targets_this_swing: Array[BaseCharacter] = []

@onready var ground_shadow: Sprite2D = $GroundShadow
@onready var visual_pivot: Node2D = $VisualPivot
@onready var sprite: AnimatedSprite2D = $VisualPivot/AnimatedSprite2D
@onready var aura_sprite: Sprite2D = $VisualPivot/AuraSprite
@onready var hitbox: Area2D = $VisualPivot/Hitbox
@onready var hurtbox: Area2D = $VisualPivot/Hurtbox
@onready var hitbox_shape: CollisionShape2D = $VisualPivot/Hitbox/CollisionShape2D


func _ready() -> void:
	health = max_health
	_ensure_shadow_texture()
	_ensure_aura_texture()
	if hitbox:
		hitbox.monitoring = false
		hitbox.area_entered.connect(_on_hitbox_area_entered)
	update_facing_visual()


func _ensure_shadow_texture() -> void:
	if ground_shadow == null or ground_shadow.texture != null:
		return
	var img := Image.create(64, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 64:
			var dx := (x - 31.5) / 30.0
			var dy := (y - 11.5) / 10.5
			var d := dx * dx + dy * dy
			if d <= 1.0:
				var alpha := (1.0 - d) * 0.48
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha))
	ground_shadow.texture = ImageTexture.create_from_image(img)


func _ensure_aura_texture() -> void:
	if aura_sprite == null or aura_sprite.texture != null:
		return
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var dx := (x - 47.5) / 44.0
			var dy := (y - 47.5) / 44.0
			var d := sqrt(dx * dx + dy * dy)
			if d < 1.0:
				var a := pow(1.0 - d, 2.0) * 0.55
				img.set_pixel(x, y, Color(1.0, 0.95, 0.7, a))
	aura_sprite.texture = ImageTexture.create_from_image(img)
	aura_sprite.visible = false


func _physics_process(delta: float) -> void:
	_update_z_axis(delta)
	if knockback_velocity.length() > 4.0:
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 950.0 * delta)
	else:
		knockback_velocity = Vector2.ZERO
	_update_shadow()


func _update_z_axis(delta: float) -> void:
	if z_height > 0.0 or z_velocity > 0.0:
		z_height += z_velocity * delta
		z_velocity -= z_gravity * delta
		if z_height <= 0.0:
			z_height = 0.0
			z_velocity = 0.0
			_on_landed()
	if visual_pivot:
		visual_pivot.position.y = -z_height


func _update_shadow() -> void:
	if ground_shadow == null:
		return
	var s := clampf(1.0 - z_height / 360.0, 0.42, 1.0)
	ground_shadow.scale = Vector2(s, s)
	ground_shadow.modulate.a = clampf(1.0 - z_height / 420.0, 0.35, 1.0)


func _on_landed() -> void:
	pass


func set_facing(right: bool) -> void:
	facing_right = right
	update_facing_visual()


func update_facing_visual() -> void:
	if sprite:
		sprite.flip_h = not facing_right
	if hitbox:
		hitbox.position.x = 46.0 if facing_right else -46.0


func play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation(anim_name):
		if sprite.animation != anim_name or not sprite.is_playing():
			sprite.play(anim_name)


func get_anim_duration(anim_name: String, fallback: float = 0.35, speed_mult: float = 1.0) -> float:
	if sprite == null or sprite.sprite_frames == null:
		return fallback
	if not sprite.sprite_frames.has_animation(anim_name):
		return fallback
	var sf := sprite.sprite_frames
	var fps := sf.get_animation_speed(anim_name)
	if fps <= 0.0:
		return fallback
	var total := 0.0
	for i in sf.get_frame_count(anim_name):
		total += sf.get_frame_duration(anim_name, i)
	return clampf((total / fps) / maxf(0.1, speed_mult), 0.18, 2.2)


func begin_attack(damage: float, knockback: float = 150.0, launch_z: float = 0.0, range_x: float = 46.0) -> void:
	_attack_damage = damage
	_attack_knockback = knockback
	_attack_launch_z = launch_z
	_hit_targets_this_swing.clear()
	if hitbox:
		hitbox.position.x = range_x if facing_right else -range_x
		hitbox.monitoring = true


func end_attack() -> void:
	if hitbox:
		hitbox.monitoring = false
	_hit_targets_this_swing.clear()


func _on_hitbox_area_entered(area: Area2D) -> void:
	if area.name != "Hurtbox":
		return
	var target := area.get_parent().get_parent() as BaseCharacter
	if target == null or target == self:
		return
	if target in _hit_targets_this_swing:
		return
	# Mandatory 2.5D depth & Z-height hit validation
	if absf(global_position.y - target.global_position.y) >= 35.0:
		return
	if absf(z_height - target.z_height) >= 50.0:
		return

	_hit_targets_this_swing.append(target)
	var dir := 1.0 if facing_right else -1.0
	target.take_hit(_attack_damage, Vector2(dir * _attack_knockback, 0.0), _attack_launch_z, self)
	hit_landed.emit(target, _attack_damage, _attack_launch_z > 0.0)


func take_hit(damage: float, kb_vec: Vector2, launch_z: float, _attacker: BaseCharacter) -> void:
	if is_invulnerable or health <= 0.0:
		return
	health = maxf(0.0, health - damage)
	knockback_velocity = kb_vec
	if launch_z > 0.0:
		z_velocity = launch_z
	health_changed.emit(health, max_health)
	_flash_hit()
	if health <= 0.0:
		died.emit(self)


func _flash_hit() -> void:
	if sprite == null:
		return
	var tw := create_tween()
	sprite.modulate = Color(2.2, 0.7, 0.7, 1.0)
	tw.tween_property(sprite, "modulate", _get_base_modulate(), 0.12)


func _get_base_modulate() -> Color:
	return Color.WHITE


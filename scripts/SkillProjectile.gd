extends Node2D
class_name SkillProjectile
## Signature projectile/wave fired by each character's unique [I] Special Skill or Ultimate.

enum ShapeType { ORB, CRESCENT, FIST_BEAM, PURPLE_SPHERE }

var direction: Vector2 = Vector2.RIGHT
var speed: float = 480.0
var damage: float = 20.0
var launch_z: float = 110.0
var knockback: float = 180.0
var lifetime: float = 1.2
var radius: float = 34.0
var color_main: Color = Color(0.3, 0.9, 1.0, 1.0)
var color_core: Color = Color(1.0, 1.0, 1.0, 1.0)
var shape_type: ShapeType = ShapeType.ORB
var owner_char: BaseCharacter = null
var multi_hit: bool = false
var pull_force: float = 0.0
var _hit_cooldowns: Dictionary = {}
var _elapsed: float = 0.0
var _enemies_provider: Callable = Callable()
var _has_real_sprite: bool = false


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func setup(cfg: Dictionary, owner_node: BaseCharacter, provider: Callable) -> void:
	owner_char = owner_node
	_enemies_provider = provider
	direction = cfg.get("dir", Vector2.RIGHT).normalized()
	speed = cfg.get("speed", 480.0)
	damage = cfg.get("damage", 20.0)
	launch_z = cfg.get("launch_z", 110.0)
	knockback = cfg.get("knockback", 180.0)
	lifetime = cfg.get("lifetime", 1.1)
	radius = cfg.get("radius", 34.0)
	color_main = cfg.get("color_main", Color(0.3, 0.9, 1.0))
	color_core = cfg.get("color_core", Color.WHITE)
	shape_type = cfg.get("shape", ShapeType.ORB)
	multi_hit = cfg.get("multi_hit", false)
	pull_force = cfg.get("pull_force", 0.0)
	var vfx_path := str(cfg.get("real_vfx_scene", ""))
	var vfx_anim := str(cfg.get("real_vfx_anim", ""))
	if not vfx_path.is_empty() and ResourceLoader.exists(vfx_path):
		var sc := load(vfx_path) as PackedScene
		if sc != null:
			var sp := sc.instantiate() as AnimatedSprite2D
			if sp != null and sp.sprite_frames != null and sp.sprite_frames.has_animation(vfx_anim):
				_has_real_sprite = true
				sp.set_script(null)
				var mat := CanvasItemMaterial.new()
				mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				sp.material = mat
				sp.scale = Vector2(2.15, 2.15)
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(sp)
				sp.play(vfx_anim)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()
		return
	global_position += direction * speed * delta
	_check_hits(delta)
	queue_redraw()


func _check_hits(delta: float) -> void:
	if not _enemies_provider.is_valid():
		return
	for k in _hit_cooldowns.keys():
		_hit_cooldowns[k] = float(_hit_cooldowns[k]) - delta
	var enemies: Array = _enemies_provider.call()
	for e in enemies:
		var target := e as BaseCharacter
		if target == null or not is_instance_valid(target) or target.health <= 0.0:
			continue
		# Gojo Lapse: Blue vortex pull!
		if pull_force > 0.0 and global_position.distance_to(target.global_position) < radius * 4.2:
			var pull_dir := (global_position - target.global_position).normalized()
			target.global_position += pull_dir * pull_force * delta
		var id := target.get_instance_id()
		if _hit_cooldowns.has(id) and (not multi_hit or float(_hit_cooldowns[id]) > 0.0):
			continue
		if absf(global_position.y - target.global_position.y) > radius + 34.0:
			continue
		if absf(global_position.x - target.global_position.x) < radius + 36.0:
			_hit_cooldowns[id] = 0.16 if multi_hit else 999.0
			target.take_hit(damage, direction * knockback, launch_z, owner_char)
			if owner_char:
				owner_char.hit_landed.emit(target, damage, launch_z > 100.0)


func _draw() -> void:
	if _has_real_sprite:
		# Subtle core glow behind real MUGEN VFX sprite
		draw_circle(Vector2.ZERO, radius * 0.65, Color(color_main.r, color_main.g, color_main.b, 0.25))
		return
	var spin := _elapsed * 12.0
	var s := 1.0 + 0.08 * sin(_elapsed * 20.0)
	match shape_type:
		ShapeType.ORB:
			# Boruto Vanishing Rasengan / Gojo Blue-Red
			draw_circle(Vector2.ZERO, radius * s, Color(color_main.r, color_main.g, color_main.b, 0.55))
			draw_circle(Vector2.ZERO, radius * 0.55, Color(color_core.r, color_core.g, color_core.b, 0.92))
			draw_arc(Vector2.ZERO, radius * 1.15, spin, spin + PI * 1.4, 24, color_main, 4.0)
			draw_arc(Vector2.ZERO, radius * 0.85, -spin, -spin + PI * 1.1, 20, color_core, 2.5)
		ShapeType.CRESCENT:
			# Yuno emerald wind slash
			var facing_ang := 0.0 if direction.x >= 0.0 else PI
			draw_arc(Vector2.ZERO, radius * 1.1, facing_ang - 1.0, facing_ang + 1.0, 20, color_main, 12.0)
			draw_arc(Vector2.ZERO, radius * 1.0, facing_ang - 0.85, facing_ang + 0.85, 18, color_core, 5.0)
		ShapeType.FIST_BEAM:
			# Luffy Rubber Ray / Bajrang fist trail
			var tail := -direction * 72.0
			draw_line(tail, Vector2.ZERO, Color(color_main.r, color_main.g, color_main.b, 0.65), radius * 1.15)
			draw_circle(Vector2.ZERO, radius * 0.92, color_main)
			draw_circle(Vector2.ZERO, radius * 0.52, color_core)
		ShapeType.PURPLE_SPHERE:
			# Gojo Hollow Purple massive void orb
			draw_circle(Vector2.ZERO, radius * 1.25 * s, Color(0.55, 0.12, 0.95, 0.45))
			draw_circle(Vector2.ZERO, radius * 0.92, color_main)
			draw_circle(Vector2.ZERO, radius * 0.45, color_core)
			draw_arc(Vector2.ZERO, radius * 1.35, spin, spin + TAU, 32, Color(0.95, 0.35, 1.0, 0.9), 5.0)


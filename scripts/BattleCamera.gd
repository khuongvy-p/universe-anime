extends Camera2D
## BattleCamera: receives shake and zoom punch commands from CombatJuice.

@export var target_path: NodePath
@export var follow_speed: float = 8.0
@export var base_zoom: Vector2 = Vector2(1.15, 1.15)

var _target: Node2D = null
var _shake_intensity: float = 0.0
var _shake_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _zoom_tween: Tween = null


func _ready() -> void:
	_rng.randomize()
	zoom = base_zoom
	if target_path != NodePath():
		_target = get_node_or_null(target_path) as Node2D
	if has_node("/root/CombatJuice"):
		get_node("/root/CombatJuice").register_camera(self)


func _process(delta: float) -> void:
	if _target != null:
		global_position = global_position.lerp(_target.global_position + Vector2(0, -35), minf(1.0, follow_speed * delta))

	if _shake_time > 0.0:
		_shake_time -= delta
		var t := maxf(0.0, _shake_time)
		offset = Vector2(
			_rng.randf_range(-_shake_intensity, _shake_intensity),
			_rng.randf_range(-_shake_intensity, _shake_intensity)
		) * clampf(t * 6.0, 0.25, 1.0)
	else:
		offset = Vector2.ZERO


func shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_time = maxf(_shake_time, duration)


func zoom_punch(target_scale: float, duration: float) -> void:
	if _zoom_tween and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_zoom_tween = create_tween()
	_zoom_tween.set_ignore_time_scale(true)
	_zoom_tween.tween_property(self, "zoom", Vector2(target_scale, target_scale), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_interval(maxf(0.1, duration - 0.3))
	_zoom_tween.tween_property(self, "zoom", base_zoom, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


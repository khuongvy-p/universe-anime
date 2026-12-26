extends Node2D
class_name DamageNumber
## Floating combat damage number: white for normal hits, big gold for crits/armor break.

var _text: String = "10"
var _color: Color = Color.WHITE
var _scale_mul: float = 1.0
var _vel: Vector2 = Vector2(0, -68)
var _life: float = 0.65
var _elapsed: float = 0.0
var _label: Label = null


func setup(amount: float, is_crit: bool = false) -> void:
	_text = str(int(round(amount)))
	if is_crit:
		_color = Color(1.0, 0.88, 0.18, 1.0)
		_scale_mul = 1.45
		_text += "!"
	else:
		_color = Color.WHITE
		_scale_mul = 1.0
	_vel = Vector2(randf_range(-28.0, 28.0), -82.0 if is_crit else -62.0)

	_label = Label.new()
	_label.text = _text
	_label.add_theme_font_size_override("font_size", int(24 * _scale_mul))
	_label.add_theme_color_override("font_color", _color)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	_label.position = Vector2(-18, -16)
	add_child(_label)
	scale = Vector2(1.35, 1.35)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _life:
		queue_free()
		return
	position += _vel * delta
	_vel.y += 120.0 * delta
	scale = scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	modulate.a = clampf(1.0 - (_elapsed / _life), 0.0, 1.0)


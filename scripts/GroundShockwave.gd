extends Node2D
class_name GroundShockwave
## Flat 2.5D elliptical ground shockwave ring (seen in all 4 Stardust/JUS MUGEN videos!).

var _color: Color = Color(1.0, 0.25, 0.25, 1.0)
var _max_rx: float = 130.0
var _life: float = 0.42
var _elapsed: float = 0.0


func _ready() -> void:
	z_index = -3
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func setup(color: Color, max_radius_x: float = 135.0, duration: float = 0.42) -> void:
	_color = color
	_max_rx = max_radius_x
	_life = duration
	_elapsed = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p := clampf(_elapsed / maxf(0.01, _life), 0.0, 1.0)
	var ease_p := 1.0 - pow(1.0 - p, 3.0)
	var rx := lerpf(18.0, _max_rx, ease_p)
	var ry := rx * 0.32
	var a := 1.0 - p
	var outer := Color(_color.r, _color.g, _color.b, a * 0.92)
	var inner := Color(1.0, 1.0, 1.0, a * 0.85)
	# Outer ring + bright inner rim in 2.5D perspective
	var pts := PackedVector2Array()
	var pts_in := PackedVector2Array()
	var segs := 32
	for i in range(segs + 1):
		var ang := i * (TAU / float(segs))
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
		pts_in.append(Vector2(cos(ang) * rx * 0.72, sin(ang) * ry * 0.72))
	draw_polyline(pts, outer, lerpf(10.0, 2.0, p))
	draw_polyline(pts_in, inner, lerpf(4.5, 1.0, p))


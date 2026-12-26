extends Node2D
## Animated night rooftop stage for the Gojo MUGEN arena.

const LEFT := -760.0
const RIGHT := 760.0
const ROOFLINE := 128.0

var _time := 0.0
var _far_blocks: Array[Dictionary] = []
var _near_blocks: Array[Dictionary] = []


func _ready() -> void:
	z_index = -30
	_build_skyline()
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if int(_time * 12.0) != int((_time - delta) * 12.0):
		queue_redraw()


func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6042026
	for layer in ["far", "near"]:
		var blocks: Array[Dictionary] = []
		var x := LEFT
		while x < RIGHT:
			var width := rng.randf_range(28.0, 72.0) if layer == "far" else rng.randf_range(42.0, 98.0)
			var height := rng.randf_range(46.0, 128.0) if layer == "far" else rng.randf_range(68.0, 164.0)
			var windows: Array[Dictionary] = []
			var wx := x + 7.0
			while wx < x + width - 5.0:
				var wy := ROOFLINE - height + 14.0
				while wy < ROOFLINE - 8.0:
					if rng.randf() > 0.38:
						windows.append({"p": Vector2(wx, wy), "phase": rng.randf_range(0.0, TAU), "warm": rng.randf() > 0.72})
					wy += 13.0
				wx += 11.0
			blocks.append({"rect": Rect2(x, ROOFLINE - height, width, height), "windows": windows, "shade": rng.randf_range(0.0, 0.035)})
			x += width + rng.randf_range(4.0, 14.0)
		if layer == "far":
			_far_blocks = blocks
		else:
			_near_blocks = blocks


func _draw() -> void:
	_draw_sky()
	_draw_clouds()
	_draw_city(_far_blocks, Color(0.035, 0.052, 0.105, 1.0), 0.48)
	_draw_city(_near_blocks, Color(0.025, 0.038, 0.078, 1.0), 1.0)
	_draw_rooftop()


func _draw_sky() -> void:
	var top := Color(0.04, 0.06, 0.14)
	var horizon := Color(0.2, 0.28, 0.45)
	var bands := 64
	for i in bands:
		var t := float(i) / float(bands - 1)
		var y := -520.0 + float(i) * 10.2
		draw_rect(Rect2(LEFT, y, RIGHT - LEFT, 11.0), top.lerp(horizon, pow(t, 1.7)))
	for i in 7:
		var alpha := 0.022 - float(i) * 0.002
		draw_rect(Rect2(LEFT, 70.0 + i * 8.0, RIGHT - LEFT, 8.0), Color(0.28, 0.48, 0.75, alpha))


func _draw_clouds() -> void:
	for i in 8:
		var base_x := -620.0 + i * 178.0
		var drift := fposmod(_time * (5.0 + float(i % 3) * 2.0) + i * 137.0, 1680.0) - 840.0
		var x := base_x + drift * 0.22
		var y := -260.0 + float((i * 47) % 180)
		var color := Color(0.19, 0.28, 0.45, 0.075 + 0.022 * sin(_time * 0.5 + i))
		draw_set_transform(Vector2(x, y), 0.0, Vector2(1.7, 0.42))
		draw_circle(Vector2.ZERO, 70.0, color)
		draw_set_transform(Vector2(x + 56.0, y + 8.0), 0.0, Vector2(1.35, 0.48))
		draw_circle(Vector2.ZERO, 50.0, color)
		draw_set_transform(Vector2(x - 54.0, y + 12.0), 0.0, Vector2(1.2, 0.43))
		draw_circle(Vector2.ZERO, 46.0, color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_city(blocks: Array[Dictionary], base_color: Color, light_strength: float) -> void:
	for block in blocks:
		var rect: Rect2 = block["rect"]
		var shade := float(block["shade"])
		draw_rect(rect, Color(base_color.r + shade, base_color.g + shade, base_color.b + shade, 1.0))
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 2.0), Color(0.15, 0.23, 0.38, 0.45 * light_strength))
		for window in block["windows"]:
			var pulse := 0.55 + 0.45 * sin(_time * 0.55 + float(window["phase"]))
			var tint := Color(0.42, 0.69, 1.0, 0.18 + pulse * 0.28) if not bool(window["warm"]) else Color(1.0, 0.62, 0.32, 0.13 + pulse * 0.2)
			tint.a *= light_strength
			draw_rect(Rect2(window["p"], Vector2(3.0, 5.0)), tint)


func _draw_rooftop() -> void:
	draw_rect(Rect2(LEFT, ROOFLINE, RIGHT - LEFT, 520.0), Color(0.045, 0.058, 0.09, 1.0))
	draw_rect(Rect2(LEFT, ROOFLINE, RIGHT - LEFT, 3.0), Color(0.36, 0.57, 0.79, 0.78))
	draw_rect(Rect2(LEFT, ROOFLINE + 4.0, RIGHT - LEFT, 2.0), Color(0.17, 0.25, 0.38, 0.85))
	for i in 11:
		var y := ROOFLINE + 18.0 + float(i) * 31.0
		var alpha := 0.16 - float(i) * 0.009
		draw_line(Vector2(LEFT, y), Vector2(RIGHT, y), Color(0.31, 0.4, 0.53, alpha), 1.0)
	for i in range(-9, 10):
		var top_x := float(i) * 88.0
		var bottom_x := top_x * 2.7
		draw_line(Vector2(top_x, ROOFLINE + 4.0), Vector2(bottom_x, 660.0), Color(0.3, 0.38, 0.5, 0.13), 1.0)
	# Low roof fixtures give the fighters a grounded silhouette without crossing their sprites.
	for x in [-690.0, -430.0, 430.0, 690.0]:
		draw_rect(Rect2(x, ROOFLINE - 15.0, 4.0, 15.0), Color(0.14, 0.21, 0.32, 0.9))
		draw_rect(Rect2(x - 5.0, ROOFLINE - 16.0, 14.0, 2.0), Color(0.25, 0.38, 0.56, 0.82))

extends Node2D
class_name HubPortalHall
## Cosmic Otherworld Legends–style Portal Hall (Room 2 of MultiverseHub).
## Draws deep nebula void, twinkling stars, dark stone rune floor, ancient pillars,
## and glowing left archway leading back to the Lounge.

const ROOM_RECT := Rect2(220, -340, 1280, 720)
const FLOOR_RECT := Rect2(250, -140, 1220, 480)

var _t: float = 0.0
var _stars: Array[Dictionary] = []
var _fog_tex: Texture2D = null


func _ready() -> void:
	z_index = -15
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	for _i in 85:
		_stars.append({
			"p": Vector2(rng.randf_range(ROOM_RECT.position.x, ROOM_RECT.end.x), rng.randf_range(ROOM_RECT.position.y, FLOOR_RECT.position.y + 40.0)),
			"s": rng.randf_range(1.2, 3.0),
			"ph": rng.randf_range(0.0, TAU),
			"col": Color(0.75, 0.88, 1.0) if rng.randf() < 0.6 else Color(0.95, 0.72, 1.0),
		})
	var fp := "res://assets/backgrounds/hub/prop_24.png"
	if ResourceLoader.exists(fp):
		_fog_tex = load(fp) as Texture2D


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# 1. Deep void cosmic backdrop
	draw_rect(Rect2(ROOM_RECT.position.x - 160, ROOM_RECT.position.y - 200, ROOM_RECT.size.x + 320, ROOM_RECT.size.y + 400), Color(0.025, 0.018, 0.055, 1.0))

	# Soft feathered nebula glows behind the 3 black holes (no hard circle edges!)
	for info in [
		[Vector2(610, -100), 270.0, Color(0.12, 0.45, 0.92, 0.045)],
		[Vector2(860, -118), 300.0, Color(0.72, 0.14, 0.46, 0.050)],
		[Vector2(1110, -100), 270.0, Color(0.12, 0.72, 0.44, 0.045)],
	]:
		var c: Vector2 = info[0]
		var rad: float = float(info[1])
		var col: Color = info[2]
		for k in range(1, 7):
			var frac: float = float(k) / 6.0
			draw_circle(c, rad * frac, Color(col.r, col.g, col.b, col.a * (1.25 - frac * 0.55)))

	# Twinkling starfield
	for st in _stars:
		var sp: Vector2 = st["p"]
		var ss: float = float(st["s"])
		var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 2.2 + float(st["ph"])))
		var sc: Color = st["col"]
		draw_circle(sp, ss, Color(sc.r, sc.g, sc.b, tw * 0.85))

	# Soft wispy cosmic mist near the floor horizon
	if _fog_tex != null:
		var dx := sin(_t * 0.25) * 32.0
		draw_texture_rect(_fog_tex, Rect2(310 + dx, -185, 520, 180), false, Color(0.32, 0.26, 0.78, 0.18))
		draw_texture_rect(_fog_tex, Rect2(860 - dx, -195, 520, 190), false, Color(0.62, 0.20, 0.56, 0.16))

	# 2. Ancient obsidian stone sanctuary floor with perspective tile seams
	var f := FLOOR_RECT
	draw_rect(f, Color(0.065, 0.058, 0.125, 0.96))
	# Extruded stone cliff slab front edge
	draw_rect(Rect2(f.position.x - 10, f.end.y, f.size.x + 20, 56), Color(0.025, 0.022, 0.048, 1.0))
	draw_line(Vector2(f.position.x - 10, f.end.y), Vector2(f.end.x + 10, f.end.y), Color(0.52, 0.44, 0.98, 0.65), 3.0)

	var grid_c := Color(0.45, 0.38, 0.88, 0.16)
	for i in range(9):
		var t := float(i) / 8.0
		var y := lerpf(f.position.y, f.end.y, t * t * 0.35 + t * 0.65)
		draw_line(Vector2(f.position.x, y), Vector2(f.end.x, y), grid_c, 1.5 if i > 0 else 3.0)
	for j in range(13):
		var u := float(j) / 12.0
		var tx := lerpf(f.position.x + 70.0, f.end.x - 70.0, u)
		var bx := lerpf(f.position.x - 18.0, f.end.x + 18.0, u)
		draw_line(Vector2(tx, f.position.y), Vector2(bx, f.end.y), grid_c, 1.3)

	# Glowing central astrolabe rune circle
	var cc := Vector2(860.0, 125.0)
	for info in [[185.0, 0.34, 0.25], [130.0, 0.34, 0.42]]:
		var rad: float = float(info[0])
		var ry: float = float(info[1])
		var al: float = float(info[2])
		var pts := PackedVector2Array()
		for i in 37:
			var a := TAU * float(i) / 36.0 + _t * 0.22
			pts.append(Vector2(cc.x + cos(a) * rad, cc.y + sin(a) * rad * ry))
		draw_polyline(pts, Color(0.58, 0.46, 1.0, al), 2.2)

	# Horizon rim glow
	var pulse := 0.7 + 0.3 * sin(_t * 2.0)
	draw_line(Vector2(f.position.x, f.position.y), Vector2(f.end.x, f.position.y), Color(0.58, 0.48, 1.0, 0.85 * pulse), 4.0)

	# 3. Ancient beveled flanking pillars along the back wall
	for px in [310.0, 715.0, 1005.0, 1380.0]:
		draw_rect(Rect2(px - 22, f.position.y - 175, 44, 185), Color(0.09, 0.08, 0.16, 1.0))
		draw_rect(Rect2(px - 28, f.position.y - 188, 56, 18), Color(0.14, 0.12, 0.24, 1.0))
		draw_rect(Rect2(px - 22, f.position.y - 175, 44, 185), Color(0.45, 0.38, 0.85, 0.35), false, 2.0)
		draw_line(Vector2(px, f.position.y - 150), Vector2(px, f.position.y - 15), Color(0.42, 0.85, 1.0, 0.28 * pulse), 2.5)

	# 4. Left archway floor runner connecting back to Lounge
	var arch_col := Color(1.0, 0.78, 0.30, 0.55 + 0.25 * pulse)
	draw_rect(Rect2(250, 42, 118, 92), Color(0.95, 0.72, 0.24, 0.18))
	draw_rect(Rect2(250, 42, 118, 92), arch_col, false, 2.5)
	draw_line(Vector2(262, 88), Vector2(318, 88), arch_col, 3.0)
	draw_line(Vector2(262, 88), Vector2(280, 74), arch_col, 3.0)
	draw_line(Vector2(262, 88), Vector2(280, 102), arch_col, 3.0)

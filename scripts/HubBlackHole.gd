extends Node2D
class_name HubBlackHole
## Animated Otherworld Legends–style black-hole vortex portal with rotating accretion arms,
## gravitational lensing ring, event horizon core, orbiting sparks, and floating title badge.

@export var primary_color: Color = Color(0.22, 0.85, 1.0, 1.0)
@export var secondary_color: Color = Color(0.55, 0.28, 1.0, 1.0)
@export var radius: float = 64.0
@export var title_text: String = "CỔNG MÊ CUNG"
@export var subtitle_text: String = ""

var _t: float = 0.0
var _title_lbl: Label = null
var _sub_lbl: Label = null


func _ready() -> void:
	z_index = 1
	_title_lbl = Label.new()
	_title_lbl.position = Vector2(-115, -radius * 1.15 - 42.0)
	_title_lbl.size = Vector2(230, 26)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.text = title_text
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", primary_color.lightened(0.35))
	_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_title_lbl.add_theme_constant_override("outline_size", 6)
	add_child(_title_lbl)

	if not subtitle_text.is_empty():
		_sub_lbl = Label.new()
		_sub_lbl.position = Vector2(-120, -radius * 1.15 - 20.0)
		_sub_lbl.size = Vector2(240, 18)
		_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_sub_lbl.text = subtitle_text
		_sub_lbl.add_theme_font_size_override("font_size", 11)
		_sub_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.98, 0.90))
		_sub_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		_sub_lbl.add_theme_constant_override("outline_size", 4)
		add_child(_sub_lbl)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := radius
	var pulse := 1.0 + 0.045 * sin(_t * 2.8)
	var ry := 0.86

	# 0. Ground reflection shadow halo underneath the floating rift
	var g_pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		g_pts.append(Vector2(cos(a) * r * 1.05, r * 0.88 + sin(a) * r * 0.24))
	draw_colored_polygon(g_pts, Color(primary_color.r, primary_color.g, primary_color.b, 0.16 + 0.05 * sin(_t * 3.1)))

	# 1. Outer gravitational halo glow
	for layer in [1.42, 1.24, 1.08]:
		var alpha := 0.09 if layer > 1.3 else (0.14 if layer > 1.15 else 0.24)
		var col := secondary_color.lerp(primary_color, 1.45 - layer)
		var pts := PackedVector2Array()
		for i in 32:
			var a := TAU * float(i) / 32.0
			pts.append(Vector2(cos(a) * r * layer * pulse, sin(a) * r * layer * ry * pulse))
		draw_colored_polygon(pts, Color(col.r, col.g, col.b, alpha))

	# 2. Tilted outer accretion ring + spinning spiral arms
	var arms := 6
	for arm in arms:
		var base_a := _t * 2.15 + TAU * float(arm) / float(arms)
		var arm_pts := PackedVector2Array()
		var arm_col := primary_color if (arm % 2 == 0) else secondary_color
		for s in 14:
			var u := float(s) / 13.0
			var rad := lerpf(r * 0.42, r * 1.20 * pulse, u)
			var ang := base_a - u * 1.95
			arm_pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * ry))
		draw_polyline(arm_pts, Color(arm_col.r, arm_col.g, arm_col.b, 0.68), 4.5 if arm % 2 == 0 else 3.2)

	# 3. Inner bright photon ring (closed seamless loop!)
	var ring := PackedVector2Array()
	for i in 37:
		var a := TAU * float(i) / 36.0
		var wobble := 1.0 + 0.025 * sin(a * 5.0 - _t * 5.5)
		ring.append(Vector2(cos(a) * r * 0.56 * wobble, sin(a) * r * 0.56 * ry * wobble))
	draw_polyline(ring, Color(1.0, 1.0, 1.0, 0.88), 2.6)

	# 4. Crisp pitch-black event horizon core (true black hole!)
	var core := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		core.append(Vector2(cos(a) * r * 0.46, sin(a) * r * 0.46 * ry))
	draw_colored_polygon(core, Color(0.015, 0.01, 0.03, 0.99))

	# 5. Subtle counter-spinning rune ring
	var rune_pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0 - _t * 0.65
		rune_pts.append(Vector2(cos(a) * r * 0.94, sin(a) * r * 0.94 * ry))
	draw_polyline(rune_pts, Color(primary_color.r, primary_color.g, primary_color.b, 0.42), 1.6)

	# 6. Orbiting cosmic sparks being pulled inward
	for k in 10:
		var phase := fposmod(_t * 0.85 + float(k) * 0.137, 1.0)
		var sr := lerpf(r * 1.48, r * 0.42, phase)
		var sa := float(k) * 2.399 + _t * (1.2 + phase * 2.8)
		var sp := Vector2(cos(sa) * sr, sin(sa) * sr * ry)
		var sc := Color(1.0, 1.0, 1.0, 0.9) if k % 3 == 0 else primary_color
		draw_circle(sp, lerpf(3.2, 1.2, phase), Color(sc.r, sc.g, sc.b, (1.0 - phase) * 0.92))

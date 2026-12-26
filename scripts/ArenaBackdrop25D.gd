extends Node2D
class_name ArenaBackdrop25D
## Lively 2.5D parallax arena backdrop using SongLongDaiChien domain backgrounds,
## perspective glowing floor grid, and rising ambient light particles.

@export var sky_texture: Texture2D = null
@export var floor_rect: Rect2 = Rect2(-520, -170, 1040, 390)
@export var accent_color: Color = Color(0.35, 0.82, 1.0, 0.75)
@export var parallax_strength: float = 0.08
@export var camera_path: NodePath

var _sky_sprite: Sprite2D = null
var _particles: CPUParticles2D = null
var _camera: Camera2D = null
var _base_sky_scale := Vector2(1.0, 1.0)
var _time: float = 0.0


func _ready() -> void:
	z_index = -20
	if camera_path != NodePath():
		_camera = get_node_or_null(camera_path) as Camera2D

	_sky_sprite = Sprite2D.new()
	_sky_sprite.z_index = -30
	_sky_sprite.position = Vector2(0, -140)
	_sky_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sky_sprite)

	_particles = CPUParticles2D.new()
	_particles.z_index = -15
	_particles.position = Vector2(0, 60)
	_particles.amount = 36
	_particles.lifetime = 4.2
	_particles.preprocess = 2.0
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(floor_rect.size.x * 0.55, 180.0)
	_particles.direction = Vector2(0, -1)
	_particles.spread = 22.0
	_particles.gravity = Vector2(0, -8)
	_particles.initial_velocity_min = 12.0
	_particles.initial_velocity_max = 36.0
	_particles.scale_amount_min = 2.0
	_particles.scale_amount_max = 5.0
	_particles.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.65)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_particles.material = mat
	add_child(_particles)

	if sky_texture != null:
		set_theme_texture(sky_texture, accent_color)
	queue_redraw()


func set_theme_texture(tex: Texture2D, accent: Color) -> void:
	sky_texture = tex
	accent_color = accent
	if _sky_sprite != null and tex != null:
		_sky_sprite.texture = tex
		var ts := tex.get_size()
		if ts.x > 0 and ts.y > 0:
			var s := maxf(1600.0 / ts.x, 900.0 / ts.y)
			_base_sky_scale = Vector2(s, s)
			_sky_sprite.scale = _base_sky_scale
	if _particles != null:
		_particles.color = Color(accent.r, accent.g, accent.b, 0.68)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _sky_sprite != null and _sky_sprite.texture != null:
		var breathe := 1.0 + 0.018 * sin(_time * 0.7)
		_sky_sprite.scale = _base_sky_scale * breathe
		if _camera != null:
			_sky_sprite.position = Vector2(
				-_camera.global_position.x * parallax_strength,
				-140.0 - _camera.global_position.y * (parallax_strength * 0.5)
			)
	queue_redraw()


func _draw() -> void:
	var r := floor_rect
	# Translucent 2.5D stone/energy deck floor
	draw_rect(r, Color(0.05, 0.07, 0.13, 0.72))

	# Perspective grid lines converging slightly toward the horizon
	var horizon_y := r.position.y
	var bottom_y := r.end.y
	var grid_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.22)
	var rows := 6
	for i in range(rows + 1):
		var t := float(i) / float(rows)
		# Non-linear spacing gives convincing 2.5D depth foreshortening
		var y := lerpf(horizon_y, bottom_y, t * t * 0.55 + t * 0.45)
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), grid_col, 1.5 if i > 0 else 3.0)

	var cols := 10
	for j in range(cols + 1):
		var u := float(j) / float(cols)
		var top_x := lerpf(r.position.x + 85.0, r.end.x - 85.0, u)
		var bot_x := lerpf(r.position.x - 20.0, r.end.x + 20.0, u)
		draw_line(Vector2(top_x, horizon_y), Vector2(bot_x, bottom_y), grid_col, 1.2)

	# Glowing horizon rim & arena border pulse
	var pulse := 0.65 + 0.3 * sin(_time * 2.2)
	var rim := Color(accent_color.r, accent_color.g, accent_color.b, 0.85 * pulse)
	draw_line(Vector2(r.position.x, horizon_y), Vector2(r.end.x, horizon_y), rim, 4.0)
	draw_rect(r, Color(accent_color.r, accent_color.g, accent_color.b, 0.45), false, 2.5)


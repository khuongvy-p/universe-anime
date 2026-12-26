extends AnimatedSprite2D
class_name VFXEffect
## Plays REAL extracted MUGEN VFX SpriteFrames with BLEND_MODE_ADD and self-frees on finish.
## Falls back to a procedural burst only when no SpriteFrames animation is assigned.

var _life: float = 0.35
var _elapsed: float = 0.0
var _use_procedural_ring: bool = true
var _burst_color: Color = Color(1.0, 0.9, 0.35, 1.0)
var _max_radius: float = 72.0


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_try_play_real_vfx("burst")


func _try_play_real_vfx(preferred: String) -> bool:
	if sprite_frames == null:
		return false
	var chosen := preferred
	if not sprite_frames.has_animation(chosen):
		for alt in ["burst", "hit", "ult"]:
			if sprite_frames.has_animation(alt):
				chosen = alt
				break
	if not sprite_frames.has_animation(chosen):
		return false
	_use_procedural_ring = false
	if not animation_finished.is_connected(queue_free):
		animation_finished.connect(queue_free)
	play(chosen)
	return true


func setup_real_anim(anim_name: String, scale_factor: float = 2.0, tint: Color = Color.WHITE) -> void:
	if _try_play_real_vfx(anim_name):
		modulate = tint
		scale = Vector2(scale_factor, scale_factor)
		return
	_use_procedural_ring = true
	queue_redraw()


func setup_burst(color: Color, radius: float = 72.0, duration: float = 0.32) -> void:
	_burst_color = color
	_max_radius = radius
	_life = duration
	_elapsed = 0.0
	var anim_key := "hit"
	if radius >= 120.0:
		anim_key = "ult"
	elif radius >= 80.0:
		anim_key = "burst"
	if _try_play_real_vfx(anim_key):
		modulate = Color(lerpf(1.0, color.r, 0.3), lerpf(1.0, color.g, 0.3), lerpf(1.0, color.b, 0.3), 1.0)
		var sc := clampf(radius / 38.0, 1.55, 3.2)
		scale = Vector2(sc, sc)
		return
	_use_procedural_ring = true
	queue_redraw()


func _process(delta: float) -> void:
	if not _use_procedural_ring:
		return
	_elapsed += delta
	if _elapsed >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if not _use_procedural_ring:
		return
	var p := clampf(_elapsed / maxf(0.01, _life), 0.0, 1.0)
	var r := lerpf(10.0, _max_radius, p)
	var a := 1.0 - p
	var c := Color(_burst_color.r, _burst_color.g, _burst_color.b, a)
	draw_circle(Vector2.ZERO, r * 0.55, Color(c.r, c.g, c.b, a * 0.45))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, c, lerpf(10.0, 2.0, p))

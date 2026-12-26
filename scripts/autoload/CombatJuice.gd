extends Node
## Global combat juice autoload for Jump Force MUGEN x Otherworld Legends demo.

var active_camera: Camera2D = null

var _fx_layer: CanvasLayer = null
var _vanish_rect: ColorRect = null
var _vanish_label: Label = null
var _cutin_dim: ColorRect = null
var _cutin_sprite: TextureRect = null
var _cutin_banner: Label = null
var _ko_flash: ColorRect = null
var _ko_label: Label = null
var _screen_flash: ColorRect = null

var _hitstop_token: int = 0
var _vanish_active: bool = false
var _ko_active: bool = false

const INVERT_SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    vec4 col = texture(screen_tex, SCREEN_UV);
    float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
    vec3 bw_inv = vec3(1.0 - step(0.45, luma));
    COLOR = vec4(mix(col.rgb, bw_inv, strength), 1.0);
}
"""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay_ui()


func _build_overlay_ui() -> void:
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 100
	_fx_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_fx_layer)

	# Fullscreen invert B&W flash for Z-Vanish
	_vanish_rect = ColorRect.new()
	_vanish_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vanish_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vanish_rect.visible = false
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = INVERT_SHADER_CODE
	mat.shader = sh
	mat.set_shader_parameter("strength", 1.0)
	_vanish_rect.material = mat
	_fx_layer.add_child(_vanish_rect)

	_vanish_label = Label.new()
	_vanish_label.text = "!"
	_vanish_label.set_anchors_preset(Control.PRESET_CENTER)
	_vanish_label.position = Vector2(-28, -110)
	_vanish_label.add_theme_font_size_override("font_size", 112)
	_vanish_label.add_theme_color_override("font_color", Color(1.0, 0.12, 0.12))
	_vanish_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_vanish_label.add_theme_constant_override("outline_size", 10)
	_vanish_label.visible = false
	_fx_layer.add_child(_vanish_label)

	# Super Cut-in dim + portrait
	_cutin_dim = ColorRect.new()
	_cutin_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutin_dim.color = Color(0.02, 0.02, 0.06, 0.78)
	_cutin_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_dim.visible = false
	_fx_layer.add_child(_cutin_dim)

	_cutin_sprite = TextureRect.new()
	_cutin_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cutin_sprite.size = Vector2(520, 340)
	_cutin_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_sprite.visible = false
	_fx_layer.add_child(_cutin_sprite)

	_cutin_banner = Label.new()
	_cutin_banner.text = "BAJRANG GUN!"
	_cutin_banner.add_theme_font_size_override("font_size", 56)
	_cutin_banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_cutin_banner.add_theme_color_override("font_outline_color", Color(0.2, 0.0, 0.0))
	_cutin_banner.add_theme_constant_override("outline_size", 10)
	_cutin_banner.visible = false
	_fx_layer.add_child(_cutin_banner)

	# K.O. overlay
	_ko_flash = ColorRect.new()
	_ko_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ko_flash.color = Color(0.9, 0.05, 0.05, 0.0)
	_ko_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ko_flash.visible = false
	_fx_layer.add_child(_ko_flash)

	_ko_label = Label.new()
	_ko_label.text = "K.O."
	_ko_label.set_anchors_preset(Control.PRESET_CENTER)
	_ko_label.position = Vector2(-170, -90)
	_ko_label.add_theme_font_size_override("font_size", 136)
	_ko_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.15))
	_ko_label.add_theme_color_override("font_outline_color", Color.WHITE)
	_ko_label.add_theme_constant_override("outline_size", 14)
	_ko_label.visible = false
	_fx_layer.add_child(_ko_label)

	# Fullscreen impact flash (for Combo3, Skill I, Armor Break, Ultimate)
	_screen_flash = ColorRect.new()
	_screen_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_screen_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_flash.visible = false
	_fx_layer.add_child(_screen_flash)


func register_camera(cam: Camera2D) -> void:
	active_camera = cam


func hitstop(duration: float = 0.05) -> void:
	if _ko_active or _vanish_active:
		return
	_hitstop_token += 1
	var my_token := _hitstop_token
	Engine.time_scale = 0.04
	await get_tree().create_timer(duration, true, false, true).timeout
	if my_token == _hitstop_token and not _ko_active and not _vanish_active:
		Engine.time_scale = 1.0


func camera_shake(intensity: float = 8.0, duration: float = 0.18) -> void:
	if active_camera and active_camera.has_method("shake"):
		active_camera.shake(intensity, duration)


func camera_zoom_punch(target_zoom: float = 1.25, duration: float = 0.6) -> void:
	if active_camera and active_camera.has_method("zoom_punch"):
		active_camera.zoom_punch(target_zoom, duration)


func spawn_afterimage(sprite_node: AnimatedSprite2D, tint_color: Color = Color(0.7, 0.9, 1.0, 0.65)) -> void:
	if sprite_node == null or sprite_node.sprite_frames == null:
		return
	var anim_name := sprite_node.animation
	if not sprite_node.sprite_frames.has_animation(anim_name):
		return
	var tex := sprite_node.sprite_frames.get_frame_texture(anim_name, sprite_node.frame)
	if tex == null:
		return

	var ghost := Sprite2D.new()
	ghost.texture = tex
	ghost.centered = sprite_node.centered
	ghost.offset = sprite_node.offset
	ghost.flip_h = sprite_node.flip_h
	ghost.flip_v = sprite_node.flip_v
	ghost.scale = sprite_node.global_scale
	ghost.global_position = sprite_node.global_position
	ghost.modulate = tint_color
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.z_index = -1

	var root := get_tree().current_scene
	if root == null:
		return
	root.add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.24)
	tw.tween_callback(ghost.queue_free)


func trigger_vanish_flash(duration: float = 0.22) -> void:
	if _vanish_active:
		return
	_vanish_active = true
	_vanish_rect.visible = true
	_vanish_label.visible = true
	Engine.time_scale = 0.05
	camera_shake(14.0, 0.25)

	await get_tree().create_timer(duration, true, false, true).timeout

	_vanish_rect.visible = false
	_vanish_label.visible = false
	_vanish_active = false
	if not _ko_active:
		Engine.time_scale = 1.0


func trigger_super_cutin(portrait_texture: Texture2D, duration: float = 0.9, title_text: String = "ULTIMATE!") -> void:
	var vp := get_viewport().get_visible_rect().size
	_cutin_dim.visible = true
	_cutin_dim.modulate.a = 0.0
	_cutin_sprite.texture = portrait_texture
	_cutin_sprite.visible = portrait_texture != null
	_cutin_sprite.position = Vector2(-560, vp.y * 0.5 - 170)
	_cutin_banner.text = title_text
	_cutin_banner.visible = true
	_cutin_banner.position = Vector2(vp.x + 80, vp.y * 0.5 + 85)

	camera_zoom_punch(1.28, duration + 0.35)
	var prev_paused := get_tree().paused
	get_tree().paused = true

	var tw := create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_cutin_dim, "modulate:a", 1.0, 0.14)
	tw.tween_property(_cutin_sprite, "position:x", vp.x * 0.5 - 260, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin_banner, "position:x", vp.x * 0.5 - 210, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(duration, true, false, true).timeout

	var tw_out := create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.tween_property(_cutin_sprite, "position:x", vp.x + 200, 0.18)
	tw_out.tween_property(_cutin_banner, "position:x", -600, 0.18)
	tw_out.tween_property(_cutin_dim, "modulate:a", 0.0, 0.22)
	await tw_out.finished

	_cutin_dim.visible = false
	_cutin_sprite.visible = false
	_cutin_banner.visible = false
	get_tree().paused = prev_paused


func trigger_ko_finish() -> void:
	if _ko_active:
		return
	_ko_active = true
	_ko_flash.visible = true
	_ko_flash.color.a = 0.72
	_ko_label.visible = true
	_ko_label.scale = Vector2(2.2, 2.2)
	Engine.time_scale = 0.2
	camera_shake(22.0, 0.55)

	var tw := create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(_ko_flash, "color:a", 0.0, 0.55)
	tw.tween_property(_ko_label, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(1.8, true, false, true).timeout
	Engine.time_scale = 1.0
	_ko_active = false


func trigger_domain_backdrop(color: Color = Color(0.04, 0.01, 0.12, 0.88), duration: float = 1.8) -> void:
	# Layer = -1 domain expansion backdrop (Infinite Void) so it never hides characters or HUD!
	var domain_layer := CanvasLayer.new()
	domain_layer.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(color.r, color.g, color.b, 0.0)
	domain_layer.add_child(rect)
	get_tree().current_scene.add_child(domain_layer)

	var tw := create_tween()
	tw.tween_property(rect, "color:a", color.a, 0.18)
	tw.tween_interval(maxf(0.2, duration - 0.5))
	tw.tween_property(rect, "color:a", 0.0, 0.32)
	tw.tween_callback(domain_layer.queue_free)


func trigger_screen_flash(color: Color = Color.WHITE, peak_alpha: float = 0.42, duration: float = 0.16) -> void:
	if _screen_flash == null:
		return
	_screen_flash.visible = true
	_screen_flash.color = Color(color.r, color.g, color.b, peak_alpha)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_screen_flash, "color:a", 0.0, duration)
	tw.tween_callback(func() -> void: _screen_flash.visible = false)


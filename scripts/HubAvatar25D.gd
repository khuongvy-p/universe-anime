extends CharacterBody2D
class_name HubAvatar25D
## Ultra-lightweight 2.5D lobby avatar driven by TimelineData (idle + walk frames only).
## Loads in <15ms and swaps live whenever the player changes fighter at a Hub pedestal.

const TIMELINE_PATHS := [
	"res://data/timelines/gojo_timeline.json",
	"res://data/timelines/boruto_timeline.json",
	"res://data/timelines/yuno_timeline.json",
	"res://data/timelines/luffy_timeline.json",
]

@export var move_speed: float = 300.0

var _td: TimelineData = null
var _td_cache: Dictionary = {}
var _shadow: Sprite2D = null
var _sprite: Sprite2D = null
var _anim_frames: Array = []
var _anim_id: String = ""
var _anim_idx: int = 0
var _anim_tick: int = 0
var _facing: float = 1.0
var _accum: float = 0.0


func _ready() -> void:
	_shadow = Sprite2D.new()
	_shadow.z_index = -2
	var im := Image.create(68, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 68:
			var dx := (x - 33.5) / 31.0
			var dy := (y - 9.5) / 8.5
			var d := dx * dx + dy * dy
			if d <= 1.0:
				im.set_pixel(x, y, Color(0.0, 0.0, 0.0, (1.0 - d) * 0.52))
	_shadow.texture = ImageTexture.create_from_image(im)
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	var idx := 3
	if has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		gm.ensure_characters_loaded()
		idx = clampi(int(gm.selected_roster_idx), 0, TIMELINE_PATHS.size() - 1)
		gm.character_changed.connect(_on_character_changed)
	_load_roster_avatar(idx)


func _on_character_changed(data: CharacterData) -> void:
	if has_node("/root/GameManager") and data != null:
		var gm := get_node("/root/GameManager")
		_load_roster_avatar(gm.roster_idx_for(data))


func _load_roster_avatar(idx: int) -> void:
	var ci := clampi(idx, 0, TIMELINE_PATHS.size() - 1)
	if not _td_cache.has(ci):
		var d := TimelineData.new()
		if d.load_json(TIMELINE_PATHS[ci]):
			for aid in [d.idle_anim, d.walk_anim]:
				var act := d.get_action(aid)
				for fr in act.get("frames", []):
					d.get_texture(str(fr.get("k", "")))
			_td_cache[ci] = d
		else:
			_td_cache[ci] = null
	_td = _td_cache[ci]
	_anim_id = ""
	if _td != null:
		_play_anim(_td.idle_anim)


func _play_anim(aid: String) -> void:
	if _td == null or (_anim_id == aid and not _anim_frames.is_empty()):
		return
	var act := _td.get_action(aid)
	if act.is_empty():
		return
	_anim_id = aid
	_anim_frames = act.get("frames", [])
	_anim_idx = 0
	_anim_tick = 0
	_draw_frame()


func _draw_frame() -> void:
	if _td == null or _sprite == null or _anim_frames.is_empty():
		return
	var fr: Dictionary = _anim_frames[clampi(_anim_idx, 0, _anim_frames.size() - 1)]
	var key := str(fr.get("k", ""))
	var tex := _td.get_texture(key)
	if tex == null:
		return
	var meta := _td.get_sprite_meta(key)
	var ax := float(meta.get("ax", 0.0))
	var ay := float(meta.get("ay", 0.0))
	var fx := float(fr.get("x", 0.0))
	var fy := float(fr.get("y", 0.0))
	var fh := bool(fr.get("fh", false))
	var s := _td.base_scale
	_sprite.texture = tex
	_sprite.offset = Vector2(-ax + fx, -ay + fy + _td.foot_shift_y)
	_sprite.scale = Vector2(s * _facing * (-1.0 if fh else 1.0), s)


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1.0
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	velocity = dir * move_speed
	move_and_slide()

	if _td != null:
		if dir.length_squared() > 0.01:
			if absf(dir.x) > 0.05:
				_facing = 1.0 if dir.x > 0.0 else -1.0
			_play_anim(_td.walk_anim)
		else:
			_play_anim(_td.idle_anim)
		_accum += minf(delta, 0.05)
		while _accum >= (1.0 / 60.0):
			_accum -= (1.0 / 60.0)
			if not _anim_frames.is_empty():
				var fr: Dictionary = _anim_frames[_anim_idx]
				var dur := maxi(1, int(fr.get("d", 1)))
				_anim_tick += 1
				if _anim_tick >= dur:
					_anim_tick = 0
					_anim_idx = (_anim_idx + 1) % _anim_frames.size()
					_draw_frame()


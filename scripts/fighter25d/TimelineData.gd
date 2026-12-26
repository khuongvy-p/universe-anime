extends RefCounted
class_name TimelineData
## Clean, flat timeline data loader for Godot 2.5D anime fighters.
## Zero CNS interpretation: loads pre-compiled sprite frames, WAV keys, and flat tick events.

var slug: String = ""
var char_name: String = ""
var universe: String = ""
var base_scale: float = 2.0
var foot_shift_y: float = 0.0
var max_hp: float = 1200.0
var max_power: float = 3000.0
var move_speed_x: float = 270.0
var move_speed_z: float = 165.0
var jump_vel: float = 520.0
var gravity: float = 1320.0

var idle_anim: String = "0"
var walk_anim: String = "20"
var walk_snd: String = ""
var vanish_snd: String = ""
var jump_anim: String = "40"
var hurt_anim: String = "5000"
var guard_anim: String = ""
var air_hurt_anim: String = "5020"
var fall_anim: String = "5050"
var down_anim: String = "5110"
var getup_anim: String = "5120"

var accent: Color = Color(0.32, 0.85, 1.0, 0.82)
var hud_hint: String = ""
var bindings: Dictionary = {}
var sprites: Dictionary = {}
var sounds: Dictionary = {}
var actions: Dictionary = {}
var moves: Dictionary = {}

var _tex_cache: Dictionary = {}
var _snd_cache: Dictionary = {}


func load_json(res_path: String) -> bool:
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		push_error("TimelineData: cannot open " + res_path)
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		push_error("TimelineData: invalid JSON " + res_path)
		return false
	slug = str(parsed.get("slug", ""))
	char_name = str(parsed.get("name", ""))
	universe = str(parsed.get("universe", ""))
	base_scale = float(parsed.get("scale", 2.0))
	foot_shift_y = float(parsed.get("foot_shift_y", 0.0))
	max_hp = float(parsed.get("max_hp", 1200.0))
	max_power = float(parsed.get("max_power", 3000.0))
	move_speed_x = float(parsed.get("move_speed_x", 270.0))
	move_speed_z = float(parsed.get("move_speed_z", 165.0))
	jump_vel = float(parsed.get("jump_vel", 520.0))
	gravity = float(parsed.get("gravity", 1320.0))
	idle_anim = str(parsed.get("idle_anim", "0"))
	walk_anim = str(parsed.get("walk_anim", "20"))
	walk_snd = str(parsed.get("walk_snd", ""))
	vanish_snd = str(parsed.get("vanish_snd", ""))
	jump_anim = str(parsed.get("jump_anim", "40"))
	hurt_anim = str(parsed.get("hurt_anim", "5000"))
	guard_anim = str(parsed.get("guard_anim", idle_anim))
	air_hurt_anim = str(parsed.get("air_hurt_anim", "5020"))
	fall_anim = str(parsed.get("fall_anim", "5050"))
	down_anim = str(parsed.get("down_anim", "5110"))
	getup_anim = str(parsed.get("getup_anim", "5120"))
	var acc: Array = parsed.get("accent", [0.32, 0.85, 1.0, 0.82])
	if acc.size() >= 4:
		accent = Color(float(acc[0]), float(acc[1]), float(acc[2]), float(acc[3]))
	hud_hint = str(parsed.get("hud_hint", ""))
	bindings = parsed.get("bindings", {})
	sprites = parsed.get("sprites", {})
	sounds = parsed.get("sounds", {})
	actions = parsed.get("actions", {})
	moves = parsed.get("moves", {})
	return true


func get_sprite_meta(key: String) -> Dictionary:
	return sprites.get(key, {})


func get_texture(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var meta: Dictionary = sprites.get(key, {})
	if meta.is_empty():
		_tex_cache[key] = null
		return null
	var p := str(meta.get("p", ""))
	var tex: Texture2D = null
	if ResourceLoader.exists(p):
		tex = load(p) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			var im := Image.load_from_file(abs_p)
			if im != null and not im.is_empty():
				tex = ImageTexture.create_from_image(im)
	_tex_cache[key] = tex
	return tex


func get_sound(key: String) -> AudioStream:
	if key.is_empty():
		return null
	if _snd_cache.has(key):
		return _snd_cache[key]
	if not sounds.has(key):
		_snd_cache[key] = null
		return null
	var p := str(sounds[key])
	var stream: AudioStream = null
	if ResourceLoader.exists(p):
		stream = load(p) as AudioStream
	if stream == null:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p) and ClassDB.class_has_method("AudioStreamWAV", "load_from_file"):
			stream = AudioStreamWAV.load_from_file(abs_p)
	_snd_cache[key] = stream
	return stream


func get_action(aid: String) -> Dictionary:
	return actions.get(aid, {})


func get_move(mid: String) -> Dictionary:
	return moves.get(mid, {})


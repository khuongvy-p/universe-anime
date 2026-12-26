extends CanvasLayer
class_name DialogueUI
## Arcade-style multiverse pre-boss dialogue with portraits, typewriter text, Space/ESC.

signal finished()

@onready var left_portrait: TextureRect = $Root/LeftPortrait
@onready var right_portrait: TextureRect = $Root/RightPortrait
@onready var speaker_label: Label = $Root/Box/VBox/Speaker
@onready var text_label: Label = $Root/Box/VBox/Line

var _lines: Array[Dictionary] = []
var _idx: int = 0
var _active: bool = false
var _type_tween: Tween = null


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func play_dialogue(lines: Array[Dictionary]) -> void:
	_lines = lines
	_idx = 0
	if _lines.is_empty():
		finished.emit()
		return
	visible = true
	_active = true
	_show_line()


func _show_line() -> void:
	if _idx >= _lines.size():
		_finish()
		return
	var entry: Dictionary = _lines[_idx]
	var sp: String = str(entry.get("speaker_name", ""))
	var tag: String = str(entry.get("universe_tag", ""))
	speaker_label.text = "%s  [%s]" % [sp, tag] if not tag.is_empty() else sp

	var side: String = str(entry.get("side", "left"))
	var port: Texture2D = entry.get("portrait_texture", null) as Texture2D
	if side == "left":
		if port:
			left_portrait.texture = port
		left_portrait.modulate = Color(1.0, 1.0, 1.0, 1.0)
		right_portrait.modulate = Color(0.45, 0.45, 0.5, 0.75)
	else:
		if port:
			right_portrait.texture = port
		right_portrait.modulate = Color(1.0, 1.0, 1.0, 1.0)
		left_portrait.modulate = Color(0.45, 0.45, 0.5, 0.75)

	var line_text: String = str(entry.get("text_line", ""))
	text_label.text = line_text
	text_label.visible_ratio = 0.0
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	_type_tween = create_tween()
	_type_tween.tween_property(text_label, "visible_ratio", 1.0, clampf(line_text.length() * 0.025, 0.25, 1.4))


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_finish()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			if text_label.visible_ratio < 0.99:
				if _type_tween and _type_tween.is_valid():
					_type_tween.kill()
				text_label.visible_ratio = 1.0
			else:
				_idx += 1
				_show_line()


func _finish() -> void:
	_active = false
	visible = false
	finished.emit()


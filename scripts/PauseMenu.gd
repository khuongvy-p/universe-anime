extends CanvasLayer
class_name PauseMenu
## ESC Pause Menu: Resume, Master Volume slider, Fullscreen toggle, Return to Hub.

@onready var resume_btn: Button = $Panel/VBox/ResumeBtn
@onready var vol_slider: HSlider = $Panel/VBox/VolRow/VolSlider
@onready var fs_btn: Button = $Panel/VBox/FullscreenBtn
@onready var hub_btn: Button = $Panel/VBox/HubBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	vol_slider.min_value = -24.0
	vol_slider.max_value = 0.0
	vol_slider.value = AudioServer.get_bus_volume_db(0)
	vol_slider.value_changed.connect(func(v: float) -> void:
		AudioServer.set_bus_volume_db(0, v)
	)
	resume_btn.pressed.connect(_close)
	fs_btn.pressed.connect(func() -> void:
		var mode := DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	)
	hub_btn.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		Engine.time_scale = 1.0
		get_tree().call_deferred("change_scene_to_file", "res://scenes/MultiverseHub.tscn")
	)


func toggle() -> void:
	if visible:
		_close()
	else:
		visible = true
		get_tree().paused = true


func _close() -> void:
	visible = false
	get_tree().paused = false


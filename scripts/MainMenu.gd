extends Control
## Animated main menu for Universe Anime (New Game / Continue / Settings / Quit).

@onready var play_btn: Button = $Center/VBox/PlayBtn
@onready var cont_btn: Button = $Center/VBox/ContinueBtn
@onready var gojo_btn: Button = $Center/VBox/GojoMugenBtn
@onready var fs_btn: Button = $Center/VBox/FullscreenBtn
@onready var quit_btn: Button = $Center/VBox/QuitBtn
@onready var title_label: Label = $Center/VBox/Title


func _ready() -> void:
	play_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/MultiverseHub.tscn")
	)
	cont_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/MultiverseHub.tscn")
	)
	if gojo_btn != null:
		gojo_btn.pressed.connect(func() -> void:
			GameManager.start_unified_run("free")
			get_tree().change_scene_to_file("res://scenes/Gojo25DArena.tscn")
		)
	fs_btn.pressed.connect(func() -> void:
		var m := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	)
	quit_btn.pressed.connect(func() -> void: get_tree().quit())


func _process(_delta: float) -> void:
	var pulse := 1.0 + 0.03 * sin(Time.get_ticks_msec() * 0.004)
	title_label.scale = Vector2(pulse, pulse)

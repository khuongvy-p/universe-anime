extends Node2D
## MultiverseHub: 4-universe lobby with pedestals (press E to switch character),
## Battle Portal (-> DungeonRoom), and Boss Rush Portal.

@onready var player: CharacterBody2D = $Actors/HubAvatar
@onready var prompt_label: Label = $HUD/Root/PromptLabel
@onready var active_char_label: Label = $HUD/Root/ActiveCharLabel
@onready var picker_panel: PanelContainer = $HUD/Root/CharPicker
@onready var picker_title: Label = $HUD/Root/CharPicker/VBox/Title
@onready var picker_list: VBoxContainer = $HUD/Root/CharPicker/VBox/List

@onready var battle_portal: Area2D = $BattlePortal
@onready var boss_rush_portal: Area2D = $BossRushPortal
@onready var training_portal: Area2D = $TrainingPortal
@onready var boss_rush_ui: BossRushUI = $BossRushUI

var _nearby_universe: int = -1
var _pedestals: Array[Dictionary] = []


func _ready() -> void:
	picker_panel.visible = false
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.HUB)
	_pedestals = [
		{"u": CharacterData.UniverseId.ONE_PIECE, "name": "ONE PIECE", "node": $Pedestals/OnePiece},
		{"u": CharacterData.UniverseId.BORUTO, "name": "BORUTO", "node": $Pedestals/SoloLeveling},
		{"u": CharacterData.UniverseId.JUJUTSU_KAISEN, "name": "JUJUTSU KAISEN", "node": $Pedestals/Naruto},
		{"u": CharacterData.UniverseId.BLACK_CLOVER, "name": "BLACK CLOVER", "node": $Pedestals/ShadowGarden},
	]
	battle_portal.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D:
			GameManager.start_unified_run("dungeon")
			get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	boss_rush_portal.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D:
			boss_rush_ui.open_selector()
	)
	training_portal.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D:
			GameManager.start_unified_run("free")
			get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	boss_rush_ui.start_boss_rush.connect(func(boss_data: CharacterData, diff: int) -> void:
		GameManager.start_unified_run("boss_rush", GameManager.roster_idx_for(boss_data), diff)
		get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	_refresh_active_label()
	GameManager.character_changed.connect(func(_d: CharacterData) -> void:
		if has_node("/root/SaveManager"):
			get_node("/root/SaveManager").record_selected_character(_d.character_name)
		_refresh_active_label()
	)


func _refresh_active_label() -> void:
	GameManager.ensure_characters_loaded()
	var c := GameManager.selected_character_data
	var essence := 0
	if has_node("/root/SaveManager"):
		essence = int(get_node("/root/SaveManager").data.get("soul_essence", 0))
	if c != null:
		active_char_label.text = "NHÂN VẬT: %s  |  TINH HOA: %d" % [c.character_name, essence]


func _process(_delta: float) -> void:
	_nearby_universe = -1
	var nearest_name := ""
	for p in _pedestals:
		var node := p["node"] as Node2D
		if player.global_position.distance_to(node.global_position) < 95.0:
			_nearby_universe = p["u"]
			nearest_name = p["name"]
			break
	if _nearby_universe >= 0:
		prompt_label.text = "Bấm [E] để chọn nhân vật vũ trụ %s" % nearest_name
	else:
		prompt_label.text = "WASD: Di chuyển | Đi tới bục vũ trụ bấm [E] đổi tướng | Bước vào CỔNG CHIẾN ĐẤU ở phía trên"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if picker_panel.visible:
			picker_panel.visible = false
		elif _nearby_universe >= 0:
			_open_picker(_nearby_universe as CharacterData.UniverseId)


func _open_picker(u: CharacterData.UniverseId) -> void:
	picker_panel.visible = true
	picker_title.text = "CHỌN NHÂN VẬT"
	for ch in picker_list.get_children():
		ch.queue_free()
	var chars := GameManager.get_characters_for_universe(u)
	for c in chars:
		var btn := Button.new()
		btn.text = "%s (HP %d | DMG %d)" % [c.character_name, int(c.max_hp), int(c.base_damage)]
		btn.pressed.connect(func() -> void:
			GameManager.select_character(c)
			picker_panel.visible = false
		)
		picker_list.add_child(btn)
	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.pressed.connect(func() -> void: picker_panel.visible = false)
	picker_list.add_child(close_btn)

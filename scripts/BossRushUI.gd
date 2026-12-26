extends CanvasLayer
class_name BossRushUI
## Boss Rush selector connected to BossRushPortal in MultiverseHub.

signal start_boss_rush(boss_data: CharacterData, difficulty: int)

@onready var boss_list: VBoxContainer = $Panel/VBox/BossList
@onready var diff_option: OptionButton = $Panel/VBox/DiffRow/DiffOption
@onready var close_btn: Button = $Panel/VBox/CloseBtn


func _ready() -> void:
	visible = false
	diff_option.clear()
	diff_option.add_item("Luyện tập (Boss bất tử)", 0)
	diff_option.add_item("Thường (1.0x tốc độ)", 1)
	diff_option.add_item("Ác mộng (1.3x tốc độ)", 2)
	diff_option.select(1)
	close_btn.pressed.connect(func() -> void: visible = false)


func open_selector() -> void:
	GameManager.ensure_characters_loaded()
	visible = true
	for ch in boss_list.get_children():
		ch.queue_free()
	for cd in GameManager.all_characters:
		var rank_str := ""
		if has_node("/root/SaveManager"):
			var ranks: Dictionary = get_node("/root/SaveManager").data.get("boss_rush_ranks", {})
			if ranks.has(cd.character_name):
				rank_str = "  [Hạng %s]" % str(ranks[cd.character_name])
		var btn := Button.new()
		btn.text = "%s%s" % [cd.character_name, rank_str]
		btn.pressed.connect(func() -> void:
			visible = false
			start_boss_rush.emit(cd, diff_option.get_selected_id())
		)
		boss_list.add_child(btn)


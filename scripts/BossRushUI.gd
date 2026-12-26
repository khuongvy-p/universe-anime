extends CanvasLayer
class_name BossRushUI
## Boss Rush selector connected to BossRushPortal in MultiverseHub.

signal start_boss_rush(boss_data: CharacterData, difficulty: int)
signal start_otherworld_boss(extra_idx: int, difficulty: int)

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
	var sep := HSeparator.new()
	boss_list.add_child(sep)
	var ow_hdr := Label.new()
	ow_hdr.text = "— BOSS OTHERWORLD LEGENDS —"
	ow_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ow_hdr.add_theme_font_size_override("font_size", 12)
	ow_hdr.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34))
	boss_list.add_child(ow_hdr)
	for entry in [
		[4, "Asura — Tu La Giới (2 Phase)", Color(1.0, 0.38, 0.56)],
		[5, "Dahana-Gharo — Hỏa Vũ", Color(1.0, 0.62, 0.24)],
		[6, "Muno Wonda — Thủy Quái Abyss", Color(0.38, 0.84, 1.0)],
	]:
		var obtn := Button.new()
		var eidx: int = int(entry[0])
		obtn.text = str(entry[1])
		obtn.add_theme_color_override("font_color", entry[2])
		obtn.pressed.connect(func() -> void:
			visible = false
			start_otherworld_boss.emit(eidx, diff_option.get_selected_id())
		)
		boss_list.add_child(obtn)


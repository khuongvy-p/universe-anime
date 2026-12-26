extends CanvasLayer
class_name SoulOrbPickerUI
## Presents 3 random Soul Orbs for the player to choose 1 upgrade.

signal orb_picked(orb: SoulOrbData)

@onready var cards_box: HBoxContainer = $Overlay/Panel/VBox/Cards


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func show_choices(orbs: Array[SoulOrbData]) -> void:
	visible = true
	get_tree().paused = true
	for child in cards_box.get_children():
		child.queue_free()

	for orb in orbs:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(236, 168)
		var r_tag := "[THƯỜNG]" if orb.rarity == 0 else ("[HIẾM]" if orb.rarity == 1 else "[HUYỀN THOẠI]")
		var r_col := Color(0.80, 0.86, 0.96) if orb.rarity == 0 else (Color(0.38, 0.88, 1.0) if orb.rarity == 1 else Color(1.0, 0.84, 0.24))
		btn.text = "%s\n%s\n\n%s" % [r_tag, orb.title, orb.description]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.05, 0.07, 0.14, 0.94)
		st.border_color = r_col
		st.set_border_width_all(3 if orb.rarity >= 2 else 2)
		st.set_corner_radius_all(10)
		st.set_content_margin_all(12)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_color_override("font_color", orb.orb_color.lightened(0.32))
		btn.pressed.connect(func() -> void:
			visible = false
			get_tree().paused = false
			orb_picked.emit(orb)
		)
		cards_box.add_child(btn)


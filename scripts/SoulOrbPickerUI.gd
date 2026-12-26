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
		btn.custom_minimum_size = Vector2(220, 150)
		btn.text = "%s\n\n%s" % [orb.title, orb.description]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.modulate = orb.orb_color.lightened(0.25)
		btn.pressed.connect(func() -> void:
			visible = false
			get_tree().paused = false
			orb_picked.emit(orb)
		)
		cards_box.add_child(btn)


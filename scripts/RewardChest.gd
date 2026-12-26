extends Area2D
class_name RewardChest
## Spawns after clearing waves; touching it opens the Soul Orb picker UI.

signal opened()

var _opened: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _opened:
		return
	if body is LuffyPlayer:
		_opened = true
		opened.emit()
		queue_free()


func _draw() -> void:
	draw_rect(Rect2(-26, -18, 52, 32), Color(0.62, 0.38, 0.14, 1.0))
	draw_rect(Rect2(-26, -18, 52, 10), Color(0.82, 0.56, 0.2, 1.0))
	draw_rect(Rect2(-6, -10, 12, 12), Color(1.0, 0.9, 0.3, 1.0))
	draw_rect(Rect2(-26, -18, 52, 32), Color(1.0, 0.85, 0.35, 0.9), false, 2.0)


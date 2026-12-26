extends Node2D
class_name ArenaProps
## Destructible 2.5D dungeon crates & walk-over pickups (Bento HP + Energy Orbs).

var arena = null
var crates: Array[Dictionary] = []
var pickups: Array[Dictionary] = []


func _ready() -> void:
	z_index = 2


func clear_all() -> void:
	crates.clear()
	pickups.clear()
	queue_redraw()


func spawn_crates(spots: Array) -> void:
	for sp in spots:
		var pos: Vector2 = sp
		crates.append({"pos": pos, "hp": 30.0, "hit_flash": 0})
	queue_redraw()


func damage_crates_in_box(cx: float, cz: float, half_w: float, half_z: float) -> bool:
	var broke := false
	for i in range(crates.size() - 1, -1, -1):
		var c: Dictionary = crates[i]
		var cp: Vector2 = c["pos"]
		if absf(cp.x - cx) <= half_w + 26.0 and absf(cp.y - cz) <= half_z + 18.0:
			c["hp"] = float(c["hp"]) - 35.0
			c["hit_flash"] = 6
			if float(c["hp"]) <= 0.0:
				broke = true
				var is_heal := (i % 2 == 0)
				pickups.append({"pos": cp, "type": "heal" if is_heal else "power", "age": 0.0})
				if arena != null and arena.has_method("spawn_callout"):
					arena.spawn_callout(cp + Vector2(0, -68), "VỠ THÙNG!", Color(1.0, 0.85, 0.35))
				crates.remove_at(i)
	queue_redraw()
	return broke


func step_pickups(dt: float, player_node) -> void:
	for c in crates:
		if int(c["hit_flash"]) > 0:
			c["hit_flash"] = int(c["hit_flash"]) - 1
	if player_node != null and is_instance_valid(player_node) and not player_node.dead:
		for i in range(pickups.size() - 1, -1, -1):
			var pk: Dictionary = pickups[i]
			pk["age"] = float(pk["age"]) + dt
			var pp: Vector2 = pk["pos"]
			if pp.distance_to(player_node.global_position) <= 56.0:
				if str(pk["type"]) == "heal":
					var amt: float = player_node.max_hp * 0.15
					player_node.hp = minf(player_node.max_hp, player_node.hp + amt)
					player_node.hp_changed.emit(player_node.hp, player_node.max_hp)
					if arena != null:
						arena.spawn_callout(pp + Vector2(0, -82), "+%d MÁU" % int(round(amt)), Color(0.32, 1.0, 0.48))
				else:
					player_node.gain_power(600.0)
					if arena != null:
						arena.spawn_callout(pp + Vector2(0, -82), "+600 NĂNG LƯỢNG", Color(0.35, 0.90, 1.0))
				pickups.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.005
	for c in crates:
		var cp: Vector2 = c["pos"]
		var flash := int(c["hit_flash"]) > 0
		# Ground shadow
		draw_rect(Rect2(cp.x - 24, cp.y - 4, 48, 10), Color(0, 0, 0, 0.42))
		# 2.5D wooden crate body + top lid + iron cross-brace
		var front_c := Color(1.0, 0.92, 0.72) if flash else Color(0.46, 0.28, 0.14)
		var top_c := Color(1.0, 0.96, 0.85) if flash else Color(0.64, 0.40, 0.20)
		draw_rect(Rect2(cp.x - 22, cp.y - 40, 44, 38), front_c)
		draw_rect(Rect2(cp.x - 22, cp.y - 52, 44, 14), top_c)
		draw_rect(Rect2(cp.x - 22, cp.y - 52, 44, 50), Color(0.20, 0.12, 0.06), false, 2.5)
		draw_line(Vector2(cp.x - 20, cp.y - 38), Vector2(cp.x + 20, cp.y - 4), Color(0.24, 0.14, 0.06), 3.0)
		draw_line(Vector2(cp.x + 20, cp.y - 38), Vector2(cp.x - 20, cp.y - 4), Color(0.24, 0.14, 0.06), 3.0)

	for pk in pickups:
		var pp: Vector2 = pk["pos"]
		var bob := sin(t + pp.x * 0.05) * 5.0
		var is_heal := str(pk["type"]) == "heal"
		var col := Color(0.28, 1.0, 0.46) if is_heal else Color(0.28, 0.88, 1.0)
		draw_circle(Vector2(pp.x, pp.y), 16.0, Color(col.r, col.g, col.b, 0.22))
		draw_circle(Vector2(pp.x, pp.y - 20.0 + bob), 12.0, col)
		draw_circle(Vector2(pp.x, pp.y - 20.0 + bob), 6.0, Color(1.0, 1.0, 1.0, 0.90))

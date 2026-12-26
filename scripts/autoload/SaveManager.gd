extends Node
## SaveManager: persists progress to user://save_data.json.

const SAVE_PATH := "user://save_data.json"

var data: Dictionary = {
	"selected_character_name": "Luffy Gear 5",
	"defeated_bosses": [],
	"boss_rush_ranks": {},
	"soul_essence": 0
}


func _ready() -> void:
	load_game()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in parsed.keys():
			data[k] = parsed[k]


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


func record_selected_character(char_name: String) -> void:
	data["selected_character_name"] = char_name
	save_game()


func record_boss_defeat(boss_name: String, rank: String = "B", essence_reward: int = 50) -> void:
	var defeated: Array = data.get("defeated_bosses", [])
	if not defeated.has(boss_name):
		defeated.append(boss_name)
		data["defeated_bosses"] = defeated

	var ranks: Dictionary = data.get("boss_rush_ranks", {})
	var order := {"C": 1, "B": 2, "A": 3, "S": 4}
	var old_rank: String = str(ranks.get(boss_name, ""))
	if order.get(rank, 0) > order.get(old_rank, 0):
		ranks[boss_name] = rank
		data["boss_rush_ranks"] = ranks

	data["soul_essence"] = int(data.get("soul_essence", 0)) + essence_reward
	save_game()


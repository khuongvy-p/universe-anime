extends Node
## Global run state: selected universe/character, active Soul Orb buffs, and room progression.

signal character_changed(data: CharacterData)
signal buffs_changed()

var selected_universe: CharacterData.UniverseId = CharacterData.UniverseId.ONE_PIECE
var selected_character_data: CharacterData = null
var selected_roster_idx: int = 3  # 0=Gojo, 1=Boruto, 2=Yuno, 3=Luffy (matches Gojo25DArena ROSTER)
var selected_form_idx: int = 0
var arena_mode: String = "free"   # "free" | "dungeon" | "boss_rush"
var boss_rush_roster_idx: int = -1
var active_buffs: Array[SoulOrbData] = []
var current_room_index: int = 0
var total_rooms: int = 3 # Room 1 -> Room 2 -> Boss Room
var is_boss_rush_mode: bool = false
var boss_rush_target: CharacterData = null
var boss_rush_difficulty: int = 1 # 0=practice, 1=normal, 2=nightmare

# Cached numeric modifiers calculated from active_buffs
var damage_multiplier: float = 1.0
var energy_gain_multiplier: float = 1.0
var attack_speed_multiplier: float = 1.0
var max_hp_multiplier: float = 1.0
var leech_percent: float = 0.0
var crit_chance: float = 0.0
var armor_break_multiplier: float = 1.0
var essence_multiplier: float = 1.0
var has_combo3_shockwave: bool = false
var has_dash_lightning: bool = false
var has_guard_explosion: bool = false
var has_vanish_counter_boost: bool = false
var has_style_dmg_boost: bool = false
var has_launcher_bonus: bool = false
var has_execute_bonus: bool = false
var pending_heal_percent: float = 0.0

var all_characters: Array[CharacterData] = []
var all_soul_orbs: Array[SoulOrbData] = []
var _chars_loaded: bool = false


func _ready() -> void:
	_init_soul_orbs()


func ensure_characters_loaded() -> void:
	if _chars_loaded:
		return
	_chars_loaded = true
	_init_characters()
	if selected_character_data == null and not all_characters.is_empty():
		selected_character_data = all_characters[0]
		selected_universe = selected_character_data.universe_id


func _init_characters() -> void:
	# Lightweight metadata-only definitions (zero legacy SpriteFrames/VFX preload!).
	# Combat scenes load exact TimelineData sprites lazily on demand.
	var defs := [
		["Luffy Gear 5", CharacterData.UniverseId.ONE_PIECE, 150.0, 290.0, 10.0, 100.0, "BAJRANG GUN!", "Rubber Ray", 1.05, 220.0, 430.0, Color(1.0, 0.9, 0.28, 1.0)],
		["Boruto Uzumaki", CharacterData.UniverseId.BORUTO, 140.0, 325.0, 11.0, 100.0, "UZUHIKO RASENGAN!", "Vanishing Rasengan", 1.24, 235.0, 420.0, Color(0.3, 0.92, 1.0, 1.0)],
		["Gojo Satoru", CharacterData.UniverseId.JUJUTSU_KAISEN, 155.0, 310.0, 13.0, 100.0, "HOLLOW PURPLE!", "Reversal: Red", 1.08, 300.0, 435.0, Color(0.75, 0.3, 1.0, 1.0)],
		["Yuno Royal Knight", CharacterData.UniverseId.BLACK_CLOVER, 145.0, 335.0, 12.0, 100.0, "SPIRIT STORM!", "Spirit Wind Slash", 1.16, 240.0, 490.0, Color(0.25, 1.0, 0.55, 1.0)],
	]
	for d in defs:
		var cd := CharacterData.new()
		cd.character_name = d[0]
		cd.universe_id = d[1]
		cd.max_hp = d[2]
		cd.move_speed = d[3]
		cd.base_damage = d[4]
		cd.max_energy = d[5]
		cd.ultimate_title = d[6]
		cd.skill_name = d[7]
		cd.attack_speed_base = d[8]
		cd.dodge_range = d[9]
		cd.launcher_z = d[10]
		cd.accent_color = d[11]
		all_characters.append(cd)


func _init_soul_orbs() -> void:
	var defs := [
		# Thường (0)
		["dmg_25", "Sức mạnh Haki", "+25% sát thương đòn đánh", SoulOrbData.EffectType.DAMAGE_UP, 0.25, 0, Color(1.0, 0.35, 0.25)],
		["nrg_35", "Hơi thở Mặt Trời", "+35% hồi năng lượng Ultimate", SoulOrbData.EffectType.ENERGY_REGEN_UP, 0.35, 0, Color(1.0, 0.85, 0.2)],
		["heal_35", "Thịt Nướng", "Hồi ngay 35% máu tối đa", SoulOrbData.EffectType.HEAL_PERCENT, 0.35, 0, Color(0.3, 1.0, 0.45)],
		["atk_spd_20", "Tốc độ Gear", "+20% tốc độ đánh (đồng bộ hình)", SoulOrbData.EffectType.ATTACK_SPEED_UP, 0.20, 0, Color(1.0, 0.6, 0.9)],
		["armor_hunt", "Thợ Săn Giáp", "+55% sát thương phá giáp", SoulOrbData.EffectType.ARMOR_BREAK_UP, 0.55, 0, Color(1.0, 0.72, 0.28)],
		["essence_plus", "Tinh Hoa Kép", "+60% Tinh Hoa khi thắng", SoulOrbData.EffectType.ESSENCE_MULT, 0.60, 0, Color(0.75, 0.85, 1.0)],
		# Hiếm (1)
		["shockwave", "Sóng Xung Kích", "Combo 3+/Hất tung phóng sóng tầm xa", SoulOrbData.EffectType.COMBO3_SHOCKWAVE, 1.0, 1, Color(0.35, 0.9, 1.0)],
		["dash_bolt", "Lôi Bộ", "Dash nổ sét tại chỗ (hồi 3s)", SoulOrbData.EffectType.DASH_LIGHTNING, 1.0, 1, Color(0.7, 0.45, 1.0)],
		["max_hp_25", "Thân Thể Sắt", "+25% máu tối đa & hồi phần tăng", SoulOrbData.EffectType.MAX_HP_UP, 0.25, 1, Color(0.36, 0.96, 0.62)],
		["leech_8", "Huyết Kiếm", "Hồi máu bằng 8% sát thương gây ra", SoulOrbData.EffectType.LEECH_ON_HIT, 0.08, 1, Color(1.0, 0.28, 0.42)],
		["crit_22", "Tâm Nhãn", "+22% chí mạng (1.7× sát thương)", SoulOrbData.EffectType.CRIT_CHANCE, 0.22, 1, Color(1.0, 0.88, 0.32)],
		["guard_nova", "Hỏa Bộc Khiên", "Đỡ đòn phát nổ đẩy lùi địch", SoulOrbData.EffectType.GUARD_EXPLOSION, 1.0, 1, Color(1.0, 0.54, 0.22)],
		# Huyền thoại (2)
		["vanish_spark", "Phản Chấn Tử Quang", "Phản công sau Z-Vanish +45% DMG", SoulOrbData.EffectType.VANISH_COUNTER_BOOST, 0.45, 2, Color(0.45, 0.96, 1.0)],
		["style_overdrive", "Đỉnh Cao Phong Cách", "Hạng S/SS/SSS tăng thêm +25% DMG", SoulOrbData.EffectType.STYLE_DMG_BOOST, 0.25, 2, Color(1.0, 0.22, 0.42)],
		["launcher_gale", "Bão Gió Hất Tung", "Chiêu K thêm lốc xoáy phụ +45 DMG", SoulOrbData.EffectType.LAUNCHER_BONUS, 45.0, 2, Color(0.32, 1.0, 0.72)],
		["executioner", "Đao Phủ", "+30% DMG lên địch dưới 40% máu", SoulOrbData.EffectType.EXECUTE_BONUS, 0.30, 2, Color(0.95, 0.32, 0.98)],
	]
	for d in defs:
		var orb := SoulOrbData.new()
		orb.id = d[0]
		orb.title = d[1]
		orb.description = d[2]
		orb.effect_type = d[3]
		orb.value = d[4]
		orb.rarity = d[5]
		orb.orb_color = d[6]
		all_soul_orbs.append(orb)


func roster_idx_for(data: CharacterData) -> int:
	if data == null:
		return 0
	var nm := data.character_name.to_lower()
	if "gojo" in nm: return 0
	if "boruto" in nm: return 1
	if "yuno" in nm: return 2
	if "luffy" in nm: return 3
	match data.universe_id:
		CharacterData.UniverseId.JUJUTSU_KAISEN: return 0
		CharacterData.UniverseId.BORUTO: return 1
		CharacterData.UniverseId.BLACK_CLOVER: return 2
		CharacterData.UniverseId.ONE_PIECE: return 3
	return 0


func select_character(data: CharacterData) -> void:
	if data == null:
		return
	selected_character_data = data
	selected_universe = data.universe_id
	selected_roster_idx = roster_idx_for(data)
	selected_form_idx = 0
	character_changed.emit(data)


func start_unified_run(mode: String, boss_idx: int = -1, difficulty: int = 1) -> void:
	ensure_characters_loaded()
	active_buffs.clear()
	pending_heal_percent = 0.0
	_recompute_modifiers()
	arena_mode = mode
	is_boss_rush_mode = (mode == "boss_rush")
	boss_rush_roster_idx = boss_idx
	boss_rush_difficulty = difficulty
	current_room_index = 2 if mode == "boss_rush" else 0
	buffs_changed.emit()


func get_characters_for_universe(u: CharacterData.UniverseId) -> Array[CharacterData]:
	ensure_characters_loaded()
	var res: Array[CharacterData] = []
	for c in all_characters:
		if c.universe_id == u:
			res.append(c)
	return res


func start_new_run(boss_rush: bool = false, boss_data: CharacterData = null, difficulty: int = 1) -> void:
	active_buffs.clear()
	_recompute_modifiers()
	is_boss_rush_mode = boss_rush
	boss_rush_target = boss_data
	boss_rush_difficulty = difficulty
	current_room_index = 2 if boss_rush else 0
	buffs_changed.emit()


func get_boss_for_run() -> CharacterData:
	ensure_characters_loaded()
	if boss_rush_target != null:
		return boss_rush_target
	for c in all_characters:
		if c != selected_character_data:
			return c
	return selected_character_data


func get_assist_for(data: CharacterData) -> CharacterData:
	ensure_characters_loaded()
	if data != null and data.assist_character_data != null:
		return data.assist_character_data
	for c in all_characters:
		if c != data:
			return c
	return data


func apply_soul_orb(orb: SoulOrbData, player = null) -> void:
	if orb == null:
		return
	if orb.effect_type == SoulOrbData.EffectType.HEAL_PERCENT:
		if player != null:
			player.health = minf(player.max_health, player.health + player.max_health * orb.value)
			player.health_changed.emit(player.health, player.max_health)
		else:
			pending_heal_percent += orb.value
	else:
		active_buffs.append(orb)
		_recompute_modifiers()
	buffs_changed.emit()


func get_random_orbs(count: int = 3) -> Array[SoulOrbData]:
	var pool := all_soul_orbs.duplicate()
	pool.shuffle()
	var picked: Array[SoulOrbData] = []
	for i in mini(count, pool.size()):
		picked.append(pool[i])
	return picked


func _recompute_modifiers() -> void:
	damage_multiplier = 1.0
	energy_gain_multiplier = 1.0
	attack_speed_multiplier = 1.0
	max_hp_multiplier = 1.0
	leech_percent = 0.0
	crit_chance = 0.0
	armor_break_multiplier = 1.0
	essence_multiplier = 1.0
	has_combo3_shockwave = false
	has_dash_lightning = false
	has_guard_explosion = false
	has_vanish_counter_boost = false
	has_style_dmg_boost = false
	has_launcher_bonus = false
	has_execute_bonus = false
	for b in active_buffs:
		match b.effect_type:
			SoulOrbData.EffectType.DAMAGE_UP:
				damage_multiplier += b.value
			SoulOrbData.EffectType.ENERGY_REGEN_UP:
				energy_gain_multiplier += b.value
			SoulOrbData.EffectType.ATTACK_SPEED_UP:
				attack_speed_multiplier += b.value
			SoulOrbData.EffectType.MAX_HP_UP:
				max_hp_multiplier += b.value
			SoulOrbData.EffectType.LEECH_ON_HIT:
				leech_percent += b.value
			SoulOrbData.EffectType.CRIT_CHANCE:
				crit_chance = minf(0.85, crit_chance + b.value)
			SoulOrbData.EffectType.ARMOR_BREAK_UP:
				armor_break_multiplier += b.value
			SoulOrbData.EffectType.ESSENCE_MULT:
				essence_multiplier += b.value
			SoulOrbData.EffectType.COMBO3_SHOCKWAVE:
				has_combo3_shockwave = true
			SoulOrbData.EffectType.DASH_LIGHTNING:
				has_dash_lightning = true
			SoulOrbData.EffectType.GUARD_EXPLOSION:
				has_guard_explosion = true
			SoulOrbData.EffectType.VANISH_COUNTER_BOOST:
				has_vanish_counter_boost = true
			SoulOrbData.EffectType.STYLE_DMG_BOOST:
				has_style_dmg_boost = true
			SoulOrbData.EffectType.LAUNCHER_BONUS:
				has_launcher_bonus = true
			SoulOrbData.EffectType.EXECUTE_BONUS:
				has_execute_bonus = true


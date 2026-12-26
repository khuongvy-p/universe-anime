extends Node2D
## DungeonRoom: WaveManager (2 waves per mob room -> RewardChest -> Portal)
## and Room 3 (Final Boss Room with MultiverseBoss, Armor bar, Boss Intro dialogue,
## VS banner, Boss Rush rank summary, SaveManager & AudioManager hooks).

const MOB_SCENE := preload("res://scenes/EnemyMob.tscn")
const BOSS_SCENE := preload("res://scenes/MultiverseBoss.tscn")
const CHEST_SCENE := preload("res://scenes/RewardChest.tscn")

@onready var actors: Node2D = $Actors
@onready var player: LuffyPlayer = $Actors/LuffyPlayer
@onready var portal_area: Area2D = $PortalArea
@onready var portal_visual: ColorRect = $PortalArea/Visual
@onready var room_label: Label = $HUD/Root/RoomLabel
@onready var player_hp_bar: ProgressBar = $HUD/Root/TopLeft/PlayerHP
@onready var player_energy_bar: ProgressBar = $HUD/Root/TopLeft/PlayerEnergy
@onready var boss_bar_wrap: VBoxContainer = $HUD/Root/BottomBoss
@onready var boss_title: Label = $HUD/Root/BottomBoss/BossTitle
@onready var boss_hp_bar: ProgressBar = $HUD/Root/BottomBoss/BossHP
@onready var boss_armor_bar: ProgressBar = $HUD/Root/BottomBoss/BossArmor
@onready var combo_label: Label = $HUD/Root/ComboLabel
@onready var vs_banner: Label = $HUD/Root/VSBanner
@onready var result_label: Label = $HUD/Root/ResultLabel
@onready var skill_hud: Label = $HUD/Root/SkillHUD
@onready var orb_picker: SoulOrbPickerUI = $SoulOrbPickerUI
@onready var dialogue_ui: DialogueUI = $DialogueUI
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var backdrop: ArenaBackdrop25D = $ArenaBackdrop25D

const GOLD_BG := preload("res://assets/backgrounds/domain_gold.png")
const ICE_BG := preload("res://assets/backgrounds/domain_ice.png")

var _live_enemies: Array[BaseCharacter] = []
var _wave_index: int = 0
var _max_waves: int = 2
var _portal_unlocked: bool = false
var _combo_count: int = 0
var _max_combo: int = 0
var _combo_timer: float = 0.0
var _perfect_dodges: int = 0
var _fight_time: float = 0.0
var _boss_fight_active: bool = false
var _is_boss_room: bool = false
var _current_boss_name: String = ""


func _ready() -> void:
	_is_boss_room = GameManager.current_room_index >= (GameManager.total_rooms - 1)
	player.set_enemies_provider(func() -> Array: return _live_enemies)

	player_hp_bar.max_value = player.max_health
	player_hp_bar.value = player.health
	player_energy_bar.max_value = player.max_energy
	player_energy_bar.value = player.energy
	player.health_changed.connect(func(c: float, m: float) -> void:
		player_hp_bar.max_value = m
		player_hp_bar.value = c
	)
	player.energy_changed.connect(func(c: float, m: float) -> void:
		player_energy_bar.max_value = m
		player_energy_bar.value = c
	)
	player.combo_hit.connect(_on_combo_hit)
	player.perfect_dodge.connect(func() -> void: _perfect_dodges += 1)
	orb_picker.orb_picked.connect(_on_orb_picked)
	portal_area.body_entered.connect(_on_portal_entered)

	combo_label.visible = false
	vs_banner.visible = false
	result_label.visible = false
	boss_bar_wrap.visible = _is_boss_room
	_set_portal_locked(true)

	if _is_boss_room:
		room_label.text = "PHÒNG BOSS — ĐỐI ĐẦU ĐA VŨ TRỤ"
		if backdrop != null:
			backdrop.set_theme_texture(GOLD_BG, Color(1.0, 0.78, 0.28, 0.85))
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.BOSS_P1)
		_spawn_and_intro_boss()
	else:
		room_label.text = "PHÒNG QUÁI %d / %d" % [GameManager.current_room_index + 1, GameManager.total_rooms - 1]
		if backdrop != null:
			backdrop.set_theme_texture(ICE_BG, Color(0.32, 0.85, 1.0, 0.82))
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.DUNGEON)
		_spawn_wave()


func _set_portal_locked(locked: bool) -> void:
	_portal_unlocked = not locked
	portal_visual.color = Color(0.55, 0.16, 0.18, 0.7) if locked else Color(0.25, 0.85, 1.0, 0.9)


func _spawn_wave() -> void:
	_wave_index += 1
	var count := randi_range(3, 4)
	for i in count:
		var mob := MOB_SCENE.instantiate() as EnemyMob
		actors.add_child(mob)
		mob.global_position = Vector2(randf_range(60.0, 380.0), randf_range(-100.0, 140.0))
		mob.set_player_ref(player)
		mob.died.connect(_on_enemy_died)
		_live_enemies.append(mob)


func _spawn_and_intro_boss() -> void:
	var boss_data := GameManager.get_boss_for_run()
	var boss := BOSS_SCENE.instantiate() as MultiverseBoss
	actors.add_child(boss)
	boss.global_position = Vector2(220.0, 35.0)
	boss.apply_boss_data(boss_data)
	boss.set_player_ref(player)
	boss.immortal_practice = (GameManager.is_boss_rush_mode and GameManager.boss_rush_difficulty == 0)
	boss.difficulty_speed_mult = 1.3 if (GameManager.is_boss_rush_mode and GameManager.boss_rush_difficulty == 2) else 1.0
	_current_boss_name = boss_data.character_name if boss_data else "MULTIVERSE BOSS"

	boss_title.text = _current_boss_name.to_upper()
	boss_hp_bar.max_value = boss.max_health
	boss_hp_bar.value = boss.health
	boss_armor_bar.max_value = boss.max_armor
	boss_armor_bar.value = boss.armor
	boss.health_changed.connect(func(c: float, m: float) -> void:
		boss_hp_bar.max_value = m
		boss_hp_bar.value = c
	)
	boss.armor_changed.connect(func(c: float, m: float) -> void:
		boss_armor_bar.max_value = m
		boss_armor_bar.value = c
	)
	boss.died.connect(_on_enemy_died)
	_live_enemies.append(boss)

	# Boss Intro: lock player, run dialogue, show diagonal VS banner for 1.2s
	player.controls_locked = true
	boss.boss_state = MultiverseBoss.BossState.INTRO
	GameManager.ensure_characters_loaded()
	var p_data := GameManager.selected_character_data
	var dlg_lines: Array[Dictionary] = [
		{
			"speaker_name": p_data.character_name if p_data else "HERO",
			"universe_tag": "MULTIVERSE",
			"portrait_texture": p_data.cutin_portrait if p_data else null,
			"side": "left",
			"text_line": "Không gian lại vỡ rồi... Lần này đối thủ là %s à!" % _current_boss_name,
		},
		{
			"speaker_name": _current_boss_name,
			"universe_tag": "BOSS",
			"portrait_texture": boss_data.cutin_portrait if boss_data else null,
			"side": "right",
			"text_line": "Cứ thử phá vỡ lớp giáp của ta trước đi!",
		},
	]
	dialogue_ui.play_dialogue(dlg_lines)
	await dialogue_ui.finished

	vs_banner.text = "%s\nVS\n%s" % [(p_data.character_name if p_data else "HERO").to_upper(), _current_boss_name.to_upper()]
	vs_banner.visible = true
	CombatJuice.camera_shake(10.0, 0.35)
	await get_tree().create_timer(1.2).timeout
	vs_banner.visible = false

	player.controls_locked = false
	boss.boss_state = MultiverseBoss.BossState.IDLE
	_boss_fight_active = true
	_fight_time = 0.0


func _on_enemy_died(enemy: BaseCharacter) -> void:
	_live_enemies.erase(enemy)
	if not _live_enemies.is_empty():
		return

	if _is_boss_room:
		_boss_fight_active = false
		var rank := _compute_rank()
		if has_node("/root/SaveManager"):
			get_node("/root/SaveManager").record_boss_defeat(_current_boss_name, rank, 80)
		result_label.visible = true
		result_label.text = "HẠ GỤC %s!  |  HẠNG: %s\nThời gian: %.1fs  |  Max Combo: %d  |  Z-Vanish: %d" % [_current_boss_name, rank, _fight_time, _max_combo, _perfect_dodges]
		room_label.text = "CHIẾN THẮNG! BƯỚC VÀO CỔNG ĐỂ VỀ SẢNH (ESC / R)"
		_set_portal_locked(false)
	elif _wave_index < _max_waves:
		await get_tree().create_timer(0.8).timeout
		_spawn_wave()
	else:
		call_deferred("_spawn_chest")
		_set_portal_locked(false)


func _compute_rank() -> String:
	var score := _max_combo * 2 + _perfect_dodges * 15
	if _fight_time < 35.0:
		score += 40
	elif _fight_time < 60.0:
		score += 20
	if score >= 75:
		return "S"
	if score >= 50:
		return "A"
	if score >= 28:
		return "B"
	return "C"


func _spawn_chest() -> void:
	var chest := CHEST_SCENE.instantiate() as RewardChest
	add_child(chest)
	chest.position = Vector2(0.0, 40.0)
	chest.opened.connect(func() -> void:
		orb_picker.show_choices(GameManager.get_random_orbs(3))
	)


func _on_orb_picked(orb: SoulOrbData) -> void:
	GameManager.apply_soul_orb(orb, player)
	room_label.text = "ĐÃ NHẬN: %s — HÃY BƯỚC VÀO CỔNG VŨ TRỤ!" % orb.title


func _on_portal_entered(body: Node2D) -> void:
	if not _portal_unlocked or not (body is LuffyPlayer):
		return
	if _is_boss_room:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/MultiverseHub.tscn")
	else:
		GameManager.current_room_index += 1
		get_tree().call_deferred("reload_current_scene")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		Engine.time_scale = 1.0
		get_tree().call_deferred("reload_current_scene")
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if not dialogue_ui.visible and not orb_picker.visible:
			pause_menu.toggle()


func _process(delta: float) -> void:
	if _boss_fight_active:
		_fight_time += delta
	if _combo_count > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
			combo_label.visible = false
	if skill_hud != null and player != null:
		var s_cd := player.get_skill_cd()
		var a_cd := player.get_assist_cd()
		var s_txt := "[I] %.1fs" % s_cd if s_cd > 0.05 else "[I] Sẵn sàng"
		var a_txt := "[L] %.1fs" % a_cd if a_cd > 0.05 else "[L] Assist"
		var u_txt := "[U] ULT!" if player.energy >= 50.0 else "[U] %d%%" % int(player.energy * 2.0)
		skill_hud.text = "[J] Combo [K] Hất [I/O/P/H] Skill %s [Y] MAX! %s [N/M] %s" % [
			u_txt, a_txt, player.get_anim_browser_status()
		]


func _on_combo_hit(_target: BaseCharacter, _damage: float) -> void:
	_combo_count += 1
	_max_combo = maxi(_max_combo, _combo_count)
	_combo_timer = 2.0
	combo_label.visible = true
	combo_label.text = "%d HIT%s" % [_combo_count, "S" if _combo_count > 1 else ""]
	combo_label.scale = Vector2(1.45, 1.45)
	var tw := combo_label.create_tween()
	tw.tween_property(combo_label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

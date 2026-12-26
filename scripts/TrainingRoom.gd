extends Node2D
## TrainingRoom: test every character, skill, combo, Ultimate, and live AIR animation
## with an immortal dummy, infinite energy, quick character swap, and frame counter.

const BOSS_SCENE := preload("res://scenes/MultiverseBoss.tscn")
const GOLD_BG := preload("res://assets/backgrounds/domain_gold.png")

@onready var actors: Node2D = $Actors
@onready var player: LuffyPlayer = $Actors/LuffyPlayer
@onready var backdrop: ArenaBackdrop25D = $ArenaBackdrop25D
@onready var dummy_hp_bar: ProgressBar = $HUD/Root/TopRight/DummyHP
@onready var dummy_armor_bar: ProgressBar = $HUD/Root/TopRight/DummyArmor
@onready var combo_label: Label = $HUD/Root/ComboLabel
@onready var anim_info_label: Label = $HUD/Root/AnimInfo
@onready var char_buttons: HBoxContainer = $HUD/Root/CharBar
@onready var pause_menu: PauseMenu = $PauseMenu

var _dummy: MultiverseBoss = null
var _combo_count: int = 0
var _combo_timer: float = 0.0
var _inf_energy: bool = true


func _ready() -> void:
	if backdrop:
		backdrop.set_theme_texture(GOLD_BG, Color(0.32, 0.88, 1.0, 0.82))
	_spawn_dummy()
	player.set_enemies_provider(func() -> Array: return [_dummy] if is_instance_valid(_dummy) else [])
	player.combo_hit.connect(_on_combo_hit)
	combo_label.visible = false

	# Quick character switch buttons right in Training Room
	GameManager.ensure_characters_loaded()
	for cd in GameManager.all_characters:
		var btn := Button.new()
		btn.text = cd.character_name
		btn.pressed.connect(func() -> void:
			GameManager.select_character(cd)
			player.apply_character_data(cd)
			player.energy = player.max_energy
			player.energy_changed.emit(player.energy, player.max_energy)
		)
		char_buttons.add_child(btn)


func _spawn_dummy() -> void:
	if is_instance_valid(_dummy):
		_dummy.queue_free()
	_dummy = BOSS_SCENE.instantiate() as MultiverseBoss
	actors.add_child(_dummy)
	_dummy.global_position = Vector2(160.0, 35.0)
	_dummy.immortal_practice = true
	_dummy.difficulty_speed_mult = 0.0
	_dummy.set_player_ref(player)
	var other_char := GameManager.get_boss_for_run()
	if other_char != null:
		_dummy.apply_boss_data(other_char)
	_dummy.boss_state = MultiverseBoss.BossState.STUNNED
	_dummy.armor = _dummy.max_armor
	dummy_hp_bar.max_value = _dummy.max_health
	dummy_hp_bar.value = _dummy.health
	dummy_armor_bar.max_value = _dummy.max_armor
	dummy_armor_bar.value = _dummy.armor
	_dummy.health_changed.connect(func(c: float, m: float) -> void:
		dummy_hp_bar.max_value = m
		dummy_hp_bar.value = c
	)
	_dummy.armor_changed.connect(func(c: float, m: float) -> void:
		dummy_armor_bar.max_value = m
		dummy_armor_bar.value = c
	)


func _process(delta: float) -> void:
	# Infinite energy so player can test Ultimate U / Y freely
	if _inf_energy and player != null:
		player.energy = player.max_energy
		player.energy_changed.emit(player.energy, player.max_energy)

	# Keep dummy standing nicely & auto-reset if knocked offscreen
	if is_instance_valid(_dummy):
		_dummy.global_position.x = clampf(_dummy.global_position.x, -420.0, 420.0)
		_dummy.global_position.y = clampf(_dummy.global_position.y, -140.0, 180.0)
		if _dummy.boss_state != MultiverseBoss.BossState.STUNNED and _dummy.z_height <= 1.0:
			_dummy.boss_state = MultiverseBoss.BossState.STUNNED

	if _combo_count > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
			combo_label.visible = false

	if player != null and player.sprite != null:
		var an := str(player.sprite.animation)
		var fc := 0
		if player.sprite.sprite_frames and player.sprite.sprite_frames.has_animation(an):
			fc = player.sprite.sprite_frames.get_frame_count(an)
		var kind := "[VFX]" if (an.begins_with("act_6") or an.begins_with("act_70")) else "[CHAR]"
		anim_info_label.text = "Anim: %s %s  |  Frame: %d/%d  |  %s\n[J/K/F/I/O/P/H/G/T/V/U/Y/L] Test chiêu  •  [N/M] Duyệt toàn bộ  •  [R] Reset Dummy  •  [ESC] Pause" % [
			an, kind, player.sprite.frame + 1, max(1, fc), player.get_anim_browser_status()
		]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			_spawn_dummy()
			player.global_position = Vector2(-140.0, 35.0)
		elif event.keycode == KEY_ESCAPE:
			pause_menu.toggle()


func _on_combo_hit(_target: BaseCharacter, _damage: float) -> void:
	_combo_count += 1
	_combo_timer = 2.0
	combo_label.visible = true
	combo_label.text = "%d HIT%s" % [_combo_count, "S" if _combo_count > 1 else ""]
	combo_label.scale = Vector2(1.45, 1.45)
	var tw := combo_label.create_tween()
	tw.tween_property(combo_label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


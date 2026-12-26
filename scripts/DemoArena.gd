extends Node2D
## DemoArena: connects Player, TrainingBoss, BattleCamera, Combo Counter & HUD.

@onready var player: LuffyPlayer = $Actors/LuffyPlayer
@onready var boss: TrainingBoss = $Actors/TrainingBoss
@onready var player_hp_bar: ProgressBar = $HUD/Root/TopLeft/PlayerHP
@onready var player_energy_bar: ProgressBar = $HUD/Root/TopLeft/PlayerEnergy
@onready var boss_hp_bar: ProgressBar = $HUD/Root/TopRight/BossHP
@onready var combo_label: Label = $HUD/Root/ComboLabel
@onready var hint_label: Label = $HUD/Root/HintLabel

var _combo_count: int = 0
var _combo_timer: float = 0.0
const COMBO_RESET_TIME: float = 2.0


func _ready() -> void:
	player.set_enemy_ref(boss)
	boss.set_player_ref(player)

	player_hp_bar.max_value = player.max_health
	player_hp_bar.value = player.health
	player_energy_bar.max_value = player.max_energy
	player_energy_bar.value = player.energy
	boss_hp_bar.max_value = boss.max_health
	boss_hp_bar.value = boss.health

	player.health_changed.connect(func(c: float, m: float) -> void:
		player_hp_bar.max_value = m
		player_hp_bar.value = c
	)
	player.energy_changed.connect(func(c: float, m: float) -> void:
		player_energy_bar.max_value = m
		player_energy_bar.value = c
	)
	boss.health_changed.connect(func(c: float, m: float) -> void:
		boss_hp_bar.max_value = m
		boss_hp_bar.value = c
	)
	player.combo_hit.connect(_on_combo_hit)
	combo_label.visible = false
	hint_label.text = "WASD: Di chuyen  |  Space/Shift: Dash / Z-Vanish  |  J: Combo 1-3  |  K: Hat tung (Z)  |  U: Ultimate  |  R: Choi lai"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _process(delta: float) -> void:
	if _combo_count > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_count = 0
			combo_label.visible = false


func _on_combo_hit(_target: BaseCharacter, _damage: float) -> void:
	_combo_count += 1
	_combo_timer = COMBO_RESET_TIME
	combo_label.visible = true
	combo_label.text = "%d HIT%s" % [_combo_count, "S" if _combo_count > 1 else ""]
	combo_label.scale = Vector2(1.45, 1.45)
	var tw := combo_label.create_tween()
	tw.tween_property(combo_label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

extends Node
## AudioManager: manages BGM/SFX channels and smooth state transitions (0.8s fade).

enum MusicState { NONE, HUB, DUNGEON, BOSS_P1, BOSS_P2 }

var current_state: MusicState = MusicState.NONE
var _bgm_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _fade_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	add_child(_bgm_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Master"
	add_child(_sfx_player)


func set_music_state(new_state: MusicState, stream: AudioStream = null) -> void:
	if new_state == current_state and stream == null:
		return
	current_state = new_state
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if stream == null:
		if _bgm_player.playing:
			_fade_tween = create_tween()
			_fade_tween.tween_property(_bgm_player, "volume_db", -40.0, 0.8)
			_fade_tween.tween_callback(_bgm_player.stop)
		return
	_fade_tween = create_tween()
	if _bgm_player.playing:
		_fade_tween.tween_property(_bgm_player, "volume_db", -40.0, 0.4)
		_fade_tween.tween_callback(func() -> void:
			_bgm_player.stream = stream
			_bgm_player.play()
		)
	else:
		_bgm_player.stream = stream
		_bgm_player.volume_db = -40.0
		_bgm_player.play()
	_fade_tween.tween_property(_bgm_player, "volume_db", -6.0, 0.4)


func play_sfx(stream: AudioStream, pitch_min: float = 0.94, pitch_max: float = 1.06) -> void:
	if stream == null or _sfx_player == null:
		return
	_sfx_player.stream = stream
	_sfx_player.pitch_scale = randf_range(pitch_min, pitch_max)
	_sfx_player.play()


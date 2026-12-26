extends Node
## AudioManager: manages looping BGM state crossfades (0.8s), arcade announcer stingers,
## and mute toggling across Hub / Dungeon / Boss Phase 1 / Boss Phase 2.

enum MusicState { NONE, HUB, DUNGEON, BOSS_P1, BOSS_P2 }

const BGM_PATHS := {
	MusicState.HUB: "res://assets/audio/bgm/bgm_hub.wav",
	MusicState.DUNGEON: "res://assets/audio/bgm/bgm_combat_drill.wav",
	MusicState.BOSS_P1: "res://assets/audio/bgm/bgm_combat_drill.wav",
	MusicState.BOSS_P2: "res://assets/audio/bgm/bgm_combat_drill.wav",
}

const ANNOUNCER_PATHS := {
	"fight": "res://assets/audio/sfx/ann_fight.wav",
	"ko": "res://assets/audio/sfx/ann_ko.wav",
	"phase2": "res://assets/audio/sfx/ann_phase2.wav",
	"victory": "res://assets/audio/sfx/ann_victory.wav",
	"defeat": "res://assets/audio/sfx/ann_defeat.wav",
}

var current_state: MusicState = MusicState.NONE
var bgm_muted: bool = false
var _style_intensity: float = 0.0
var _base_bgm_db: float = -10.5
var _bgm_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _ann_player: AudioStreamPlayer = null
var _fade_tween: Tween = null
var _bgm_cache: Dictionary = {}
var _ann_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -11.0
	add_child(_bgm_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Master"
	add_child(_sfx_player)

	_ann_player = AudioStreamPlayer.new()
	_ann_player.bus = "Master"
	_ann_player.volume_db = -2.5
	add_child(_ann_player)


func _load_wav(res_path: String, make_loop: bool = false) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = load(res_path) as AudioStream
	if stream == null:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p) and ClassDB.class_has_method("AudioStreamWAV", "load_from_file"):
			stream = AudioStreamWAV.load_from_file(abs_p)
	if make_loop and stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var ch := 2 if wav.stereo else 1
		wav.loop_end = maxi(1, wav.data.size() / (bytes_per_sample * ch))
	return stream


func get_bgm_stream(state: MusicState) -> AudioStream:
	if not BGM_PATHS.has(state):
		return null
	if _bgm_cache.has(state):
		return _bgm_cache[state]
	var s := _load_wav(str(BGM_PATHS[state]), true)
	_bgm_cache[state] = s
	return s


func toggle_bgm_mute() -> bool:
	bgm_muted = not bgm_muted
	if _bgm_player != null:
		_bgm_player.stream_paused = bgm_muted
	return bgm_muted


func set_style_intensity(norm: float) -> void:
	_style_intensity = clampf(norm, 0.0, 1.0)
	if _bgm_player != null and _bgm_player.playing and (_fade_tween == null or not _fade_tween.is_valid()):
		_bgm_player.volume_db = _base_bgm_db + _style_intensity * 4.0
		_bgm_player.pitch_scale = 1.0 + _style_intensity * 0.065


func set_music_state(new_state: MusicState, stream: AudioStream = null) -> void:
	if new_state == current_state and stream == null:
		return
	current_state = new_state
	var target_stream: AudioStream = stream if stream != null else get_bgm_stream(new_state)
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if target_stream == null:
		if _bgm_player.playing:
			_fade_tween = create_tween()
			_fade_tween.tween_property(_bgm_player, "volume_db", -40.0, 0.8)
			_fade_tween.tween_callback(_bgm_player.stop)
		return
	var target_db := -11.5 if new_state == MusicState.HUB else (-10.0 if new_state == MusicState.DUNGEON else (-8.5 if new_state == MusicState.BOSS_P1 else -7.0))
	var target_pitch := 1.0 if new_state != MusicState.BOSS_P2 else 1.05
	_base_bgm_db = target_db
	_fade_tween = create_tween()
	if _bgm_player.playing:
		_fade_tween.tween_property(_bgm_player, "volume_db", -40.0, 0.4)
		_fade_tween.tween_callback(func() -> void:
			if _bgm_player.stream != target_stream:
				_bgm_player.stream = target_stream
				_bgm_player.play()
			elif not _bgm_player.playing:
				_bgm_player.play()
			_bgm_player.pitch_scale = target_pitch
			_bgm_player.stream_paused = bgm_muted
		)
	else:
		_bgm_player.stream = target_stream
		_bgm_player.volume_db = -40.0
		_bgm_player.pitch_scale = target_pitch
		_bgm_player.play()
		_bgm_player.stream_paused = bgm_muted
	_fade_tween.tween_property(_bgm_player, "volume_db", target_db, 0.4)


func play_announcer(tag: String) -> void:
	if _ann_player == null or not ANNOUNCER_PATHS.has(tag):
		return
	if not _ann_cache.has(tag):
		_ann_cache[tag] = _load_wav(str(ANNOUNCER_PATHS[tag]), false)
	var s: AudioStream = _ann_cache[tag]
	if s != null:
		_ann_player.stream = s
		_ann_player.play()


func play_sfx(stream: AudioStream, pitch_min: float = 0.94, pitch_max: float = 1.06) -> void:
	if stream == null or _sfx_player == null:
		return
	_sfx_player.stream = stream
	_sfx_player.pitch_scale = randf_range(pitch_min, pitch_max)
	_sfx_player.play()

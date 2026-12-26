extends Node2D
## MUGEN × Otherworld Legends 2.5D Combat Arena (Core v2).
## Features: 1v1 Smart 2-Phase Boss Duel (default) or 3-Enemy Wave [M],
## Guard/Block [H], Super Armor & Armor Break, Wallbounce, Ground Bounce,
## B&W Impact Frames (GLSL shader), Directional Camera Shake, Dynamic Duel Camera,
## Counter-Hits, Boss Escape Burst, K.O. slow-mo, 4 fighters / 8 forms [1-4]/[F], [TAB] Move List.

const BG_ICE := preload("res://assets/backgrounds/domain_ice.png")
const ORB_PICKER_SCENE := preload("res://scenes/SoulOrbPickerUI.tscn")
const DIALOGUE_SCENE := preload("res://scenes/DialogueUI.tscn")
const ARENA_PROPS_SCRIPT := preload("res://scripts/fighter25d/ArenaProps.gd")
const ARENA_TELEGRAPH_SCRIPT := preload("res://scripts/fighter25d/ArenaZTelegraph.gd")
const ENEMY_HAZARDS_SCRIPT := preload("res://scripts/fighter25d/EnemyHazards.gd")
const FLOOR_RECT := Rect2(-520, -60, 1040, 290)
const FLOOR_RECT_DUNGEON := Rect2(-520, -60, 2120, 290)
const CANONICAL_NAMES := ["Gojo Satoru", "Boruto Uzumaki", "Yuno Royal Knight", "Luffy Gear 5", "Asura — Tu La Giới", "Dahana-Gharo — Hỏa Vũ", "Muno Wonda — Thủy Quái"]
const EXTRA_BOSS_DEFS := [
	{"slug": "asura", "path": "res://data/timelines/asura_timeline.json", "hp": 1850.0},
	{"slug": "dahana", "path": "res://data/timelines/dahana_timeline.json", "hp": 1550.0},
	{"slug": "muno", "path": "res://data/timelines/muno_timeline.json", "hp": 1480.0},
]
const ASSIST_COOLDOWN := 10.0

const ROSTER := [
	{"slug": "gojo",   "short": "[1] Gojo",     "forms": [
		{"label": "Gojo Satoru", "path": "res://data/timelines/gojo_timeline.json"}
	]},
	{"slug": "boruto", "short": "[2] Boruto",   "forms": [
		{"label": "Boruto TBV", "path": "res://data/timelines/boruto_timeline.json"}
	]},
	{"slug": "yuno",   "short": "[3] Yuno",     "forms": [
		{"label": "Yuno Base", "path": "res://data/timelines/yuno_timeline.json"},
		{"label": "Yuno Spirit Dive", "path": "res://data/timelines/yuno_sd_timeline.json"}
	]},
	{"slug": "luffy",  "short": "[4] Luffy",    "forms": [
		{"label": "Gear 5 (Nika)", "path": "res://data/timelines/luffy_timeline.json"},
		{"label": "Nightmare Luffy", "path": "res://data/timelines/luffy_nightmare_timeline.json"},
		{"label": "Gear 4 SnakeMan", "path": "res://data/timelines/luffy_snakeman_timeline.json"},
		{"label": "Base / Haki", "path": "res://data/timelines/luffy_base_timeline.json"}
	]},
]

const SKILL_KEYS := [
	["L", KEY_L, false], ["shift_L", KEY_L, true],
	["U", KEY_U, false], ["shift_U", KEY_U, true],
	["I", KEY_I, false], ["shift_I", KEY_I, true],
	["O", KEY_O, false], ["shift_O", KEY_O, true],
	["Q", KEY_Q, false], ["shift_Q", KEY_Q, true],
	["Z", KEY_Z, false], ["shift_Z", KEY_Z, true],
	["X", KEY_X, false], ["shift_X", KEY_X, true],
	["C", KEY_C, false], ["shift_C", KEY_C, true],
]

const IMPACT_SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float invert : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec4 c = texture(screen_tex, SCREEN_UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float bw = step(0.18, lum);
	float flash_bw = mix(bw, 1.0 - bw, invert);
	vec2 d = SCREEN_UV - vec2(0.5);
	float vig = smoothstep(0.18, 0.85, length(d));
	float final_bw = mix(flash_bw, 1.0 - flash_bw, vig * 0.25);
	vec3 out_rgb = mix(c.rgb, vec3(final_bw), strength);
	COLOR = vec4(out_rgb, strength);
}
"""

var roster_forms: Array = []
var roster_data: Array = []
var active_idx: int = 0
var active_form_idx: int = 0
var duel_mode: bool = true
var td: TimelineData = null
var player: TimelineFighter25D = null
var active_boss: TimelineFighter25D = null
var enemies: Array = []
var vfxs: Array = []

var _actors: Node2D = null
var _props_layer = null
var _telegraph_layer = null
var _hazards_layer = null
var _extra_boss_cache: Dictionary = {}
var _screen_fx: Node2D = null
var _zone_min_x: float = -520.0
var _zone_max_x: float = 520.0
var _go_lbl: Label = null
var _go_ticks: int = 0
var _backdrop: ArenaBackdrop25D = null
var _cam: Camera2D = null
var _bg_dim: ColorRect = null
var _flash_rect: ColorRect = null
var _impact_rect: ColorRect = null
var _impact_mat: ShaderMaterial = null
var _hud_layer: CanvasLayer = null
var _cutin_node: Control = null
var _cutin_tex: Texture2D = null
var _cutin_title: String = ""
var _cutin_sub: String = ""
var _cutin_col: Color = Color(0.2, 0.72, 1.0, 1.0)
var _cutin_bg: Color = Color(0.01, 0.02, 0.08, 0.72)
var _cutin_ticks: int = 0
var _cutin_total: int = 1
var _cutin_side: float = 1.0
var _cutin_speedlines: bool = true
var _cutin_full_cover: bool = false
var _sky_ticks: int = 0
var _sky_total: int = 1
var _sky_owner_td: TimelineData = null
var _sky_bg_frames: Array = []
var _sky_hero_frames: Array = []
var _sky_bg_idx: int = 0
var _sky_bg_t: int = 0
var _sky_hero_idx: int = 0
var _sky_hero_t: int = 0
var _sky_hero_scale: float = 2.0
var _sky_hero_fill: float = 0.0
var _sky_hero_shift: Vector2 = Vector2.ZERO
var _sky_tint: Color = Color.WHITE
var _sky_title: String = ""
var _sky_sub: String = ""
var _sky_col: Color = Color(1.0, 0.2, 0.2, 1.0)
var _sky_facing: float = 1.0

var arena_mode: String = "free"
var run_stage: int = 0
var run_boss_idx: int = -1
var run_diff: int = 1
var _boss_slot_active: int = -1
var _run_time: float = 0.0
var _run_max_combo: int = 0
var _run_vanishes: int = 0
var _intro_active: bool = false
var _intro_shown: bool = false
var _orb_active: bool = false
var _result_active: bool = false
var _vs_ticks: int = 0
var _pending_result_ticks: int = 0
var _pending_result_win: bool = false
var _finisher_prompt_ticks: int = 0
var _finisher_target: TimelineFighter25D = null
var _finisher_execute_ticks: int = 0
var _finisher_panel: PanelContainer = null
var _finisher_bar: ColorRect = null
var _assist_cd: float = 0.0
var _dash_bolt_cd: int = 0
var _assists: Array = []
var _orb_picker: SoulOrbPickerUI = null
var _dialogue_ui: DialogueUI = null
var _run_buffs_lbl: Label = null
var _assist_lbl: Label = null
var _vs_overlay: Control = null
var _vs_lbl: Label = null
var _result_panel: PanelContainer = null
var _result_title_lbl: Label = null
var _result_info_lbl: Label = null

var _title_lbl: Label = null
var _player_port_panel: PanelContainer = null
var _player_port_rect: TextureRect = null
var _hp_ghost: ColorRect = null
var _hp_ghost_pct: float = 1.0
var _hp_pct_now: float = 1.0
var _power_lv_lbl: Label = null
var _timer_lbl: Label = null
var _combo_sub_lbl: Label = null
var _combo_dmg_total: float = 0.0
var _combo_scale_now: float = 1.0
var _style_pts: float = 0.0
var _style_rank_idx: int = 0
var _style_idle_ticks: int = 0
var _style_recent: Array[String] = []
var _style_lbl: Label = null
var _style_word_lbl: Label = null
var _style_fill: ColorRect = null
const STYLE_RANKS := ["D", "C", "B", "A", "S", "SS", "SSS"]
const STYLE_WORDS := ["DEADLY", "CRUEL", "BRUTAL", "ANARCHIC", "SAVAGE", "SENSATIONAL", "SUPREME!"]
const STYLE_THRESH := [0.0, 100.0, 220.0, 380.0, 560.0, 780.0, 1000.0]
const STYLE_COLS := [
	Color(0.68, 0.72, 0.80),
	Color(0.32, 0.88, 0.82),
	Color(0.30, 0.72, 1.0),
	Color(0.28, 0.96, 0.56),
	Color(1.0, 0.86, 0.24),
	Color(1.0, 0.46, 0.18),
	Color(1.0, 0.18, 0.34),
]
const STYLE_PWR_MULT := [1.00, 1.05, 1.12, 1.20, 1.30, 1.40, 1.50]
var _boss_hp_ghost: ColorRect = null
var _boss_hp_pct: float = 1.0
var _boss_hp_ghost_pct: float = 1.0
var _portrait_cache: Dictionary = {}
var _help_lbl: Label = null
var _mode_btn: Button = null
var _form_btn: Button = null
var _form_tabs_box: HBoxContainer = null
var _movelist_btn: Button = null
var _mute_btn: Button = null
var _movelist_panel: PanelContainer = null
var _movelist_box: VBoxContainer = null
var _char_btns: Array[Button] = []
var _hp_bar: ProgressBar = null
var _power_bar: ProgressBar = null
var _combo_lbl: Label = null
var _wave_lbl: Label = null
var _move_lbl: Label = null
var _toast_lbl: Label = null
var _ko_lbl: Label = null

# Bottom-center Boss HP + Super Armor HUD
var _boss_hud: Control = null
var _boss_name_lbl: Label = null
var _boss_phase_lbl: Label = null
var _boss_hp_fill: ColorRect = null
var _boss_arm_fill: ColorRect = null

var _wave: int = 1
var _combo: int = 0
var _combo_timer: float = 0.0
var _toast_timer: float = 0.0
var _superpause_ticks: int = 0
var _superpause_owner = null
var _shake_amp: float = 0.0
var _shake_ticks: int = 0
var _shake_max_ticks: int = 1
var _shake_dir: Vector2 = Vector2.ZERO
static var _dust_oval: PackedVector2Array = PackedVector2Array()
var _zoom_target: float = 1.0
var _zoom_ticks: int = 0
var _bg_dim_ticks: int = 0
var _flash_ticks: int = 0
var _impact_ticks: int = 0
var _silence_ticks: int = 0
var _bus_saved_db: float = 0.0
var _boom_td: TimelineData = null
var _boom_key: String = ""
var _boom_vol: float = 1.0
var _boom_pitch: float = 1.0
var _accum: float = 0.0
var _wave_clear_cd: int = 0
var _slowmo_ticks: int = 0
var _slowmo_div: int = 0
var _ko_ticks: int = 0
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0


func _ready() -> void:
	for entry in ROSTER:
		var forms_arr: Array = []
		for fe in entry["forms"]:
			var d := TimelineData.new()
			if d.load_json(str(fe["path"])):
				forms_arr.append(d)
			else:
				push_error("Failed to load " + str(fe["path"]))
		if not forms_arr.is_empty():
			roster_forms.append(forms_arr)
			roster_data.append(forms_arr[0])
	if roster_data.is_empty():
		return

	if has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		var gm_mode: String = str(gm.arena_mode)
		if gm_mode == "dungeon" or gm_mode == "boss_rush":
			arena_mode = gm_mode
			active_idx = clampi(int(gm.selected_roster_idx), 0, roster_forms.size() - 1)
			var f_arr: Array = roster_forms[active_idx]
			active_form_idx = clampi(int(gm.selected_form_idx), 0, f_arr.size() - 1)
			run_boss_idx = int(gm.boss_rush_roster_idx)
			run_diff = int(gm.boss_rush_difficulty)
			run_stage = 0 if arena_mode == "dungeon" else 2
			duel_mode = (run_stage == 2)
			roster_data[active_idx] = f_arr[active_form_idx]
			td = f_arr[active_form_idx]
		else:
			arena_mode = "free"
			td = roster_data[0]
	else:
		td = roster_data[0]

	for _i in 6:
		var ap := AudioStreamPlayer.new()
		ap.volume_db = -2.5
		add_child(ap)
		_sfx_pool.append(ap)

	_cam = Camera2D.new()
	_cam.position = Vector2(0, 10)
	add_child(_cam)

	_backdrop = ArenaBackdrop25D.new()
	_backdrop.sky_texture = BG_ICE
	_backdrop.floor_rect = FLOOR_RECT_DUNGEON if arena_mode == "dungeon" else FLOOR_RECT
	_backdrop.accent_color = td.accent
	add_child(_backdrop)
	_backdrop._camera = _cam
	_backdrop.set_universe_theme(td.slug)
	RenderingServer.set_default_clear_color(Color(0.02, 0.03, 0.07, 1.0))

	_bg_dim = ColorRect.new()
	_bg_dim.position = Vector2(-1400, -900)
	_bg_dim.size = Vector2(2800, 1800)
	_bg_dim.color = Color(0, 0, 0, 0)
	_bg_dim.z_index = -3
	_bg_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_dim)

	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	add_child(_actors)

	_props_layer = ARENA_PROPS_SCRIPT.new()
	_props_layer.arena = self
	add_child(_props_layer)

	_telegraph_layer = ARENA_TELEGRAPH_SCRIPT.new()
	_telegraph_layer.arena = self
	add_child(_telegraph_layer)

	_hazards_layer = ENEMY_HAZARDS_SCRIPT.new()
	_hazards_layer.arena = self
	add_child(_hazards_layer)

	_screen_fx = Node2D.new()
	_screen_fx.z_index = 40
	add_child(_screen_fx)

	_flash_rect = ColorRect.new()
	_flash_rect.position = Vector2(-1400, -900)
	_flash_rect.size = Vector2(2800, 1800)
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.z_index = 55
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	_build_hud()
	_prewarm_vfx_and_fighter(td)
	_spawn_player()
	_spawn_wave(1)


func _prewarm_vfx_and_fighter(src_td: TimelineData) -> void:
	TimelineVFX.ensure_shared_resources()
	if src_td == null:
		return
	# Pre-warm ONLY core locomotion frames (<1 MB) so F6 starts instantaneously!
	# Heavy 1000x1000/1920x1080 VFX textures & WAVs stay lazy-cached on demand.
	for aid in [src_td.idle_anim, src_td.walk_anim, src_td.jump_anim, src_td.hurt_anim, src_td.guard_anim]:
		var act := src_td.get_action(aid)
		for fr in act.get("frames", []):
			src_td.get_texture(str(fr.get("k", "")))
	# Force Godot Forward+ shader pipeline compilation once on startup (invisible 2x2 rects)
	for sh in [TimelineVFX._sh_palfx_norm, TimelineVFX._sh_palfx_add, TimelineVFX._sh_palfx_sub]:
		if sh == null: continue
		var w := ColorRect.new()
		w.size = Vector2(2, 2)
		w.position = Vector2(-2000, -2000)
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("alpha_mul", 0.0)
		w.material = sm
		add_child(w)
		var tw := w.create_tween()
		tw.tween_interval(0.15)
		tw.tween_callback(w.queue_free)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	# Full-screen GLSL Impact Frame overlay (high-contrast B&W manga hit flash!)
	_impact_rect = ColorRect.new()
	_impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = IMPACT_SHADER_CODE
	_impact_mat = ShaderMaterial.new()
	_impact_mat.shader = sh
	_impact_mat.set_shader_parameter("strength", 0.0)
	_impact_rect.material = _impact_mat
	_impact_rect.visible = false
	root.add_child(_impact_rect)

	# Full-screen MUGEN × Otherworld Legends Cinematic Cut-in overlay (under impact/toast/KO)
	_cutin_node = Control.new()
	_cutin_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutin_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_node.visible = false
	_cutin_node.draw.connect(_draw_cutin)
	root.add_child(_cutin_node)
	root.move_child(_cutin_node, 0)

	_player_port_panel = PanelContainer.new()
	_player_port_panel.position = Vector2(18, 12)
	_player_port_panel.size = Vector2(64, 64)
	_player_port_panel.custom_minimum_size = Vector2(64, 64)
	var pp_st := StyleBoxFlat.new()
	pp_st.bg_color = Color(0.04, 0.05, 0.12, 0.92)
	pp_st.border_color = Color(0.35, 0.85, 1.0, 0.92)
	pp_st.set_border_width_all(2)
	pp_st.set_corner_radius_all(8)
	pp_st.set_content_margin_all(2)
	_player_port_panel.add_theme_stylebox_override("panel", pp_st)
	root.add_child(_player_port_panel)

	_player_port_rect = TextureRect.new()
	_player_port_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_port_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_player_port_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_port_panel.add_child(_player_port_rect)

	_title_lbl = Label.new()
	_title_lbl.position = Vector2(92, 9)
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_title_lbl.add_theme_constant_override("outline_size", 5)
	root.add_child(_title_lbl)

	var btn_box := HBoxContainer.new()
	btn_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_box.offset_left = -560.0
	btn_box.offset_right = -115.0
	btn_box.offset_top = 10.0
	btn_box.offset_bottom = 38.0
	btn_box.alignment = BoxContainer.ALIGNMENT_END
	btn_box.add_theme_constant_override("separation", 6)
	root.add_child(btn_box)
	for i in ROSTER.size():
		var b := Button.new()
		b.text = str(ROSTER[i]["short"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(102, 28)
		b.add_theme_font_size_override("font_size", 13)
		var ci := i
		b.pressed.connect(func() -> void: switch_fighter(ci))
		btn_box.add_child(b)
		_char_btns.append(b)

	# Prominent clickable Form Tabs right under [1-4] so ALL forms (Gear 5/Nightmare/SnakeMan/Base) are unmissable!
	_form_tabs_box = HBoxContainer.new()
	_form_tabs_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_form_tabs_box.offset_left = -620.0
	_form_tabs_box.offset_right = -20.0
	_form_tabs_box.offset_top = 44.0
	_form_tabs_box.offset_bottom = 72.0
	_form_tabs_box.alignment = BoxContainer.ALIGNMENT_END
	_form_tabs_box.add_theme_constant_override("separation", 6)
	root.add_child(_form_tabs_box)

	var hp_frame := ColorRect.new()
	hp_frame.position = Vector2(90, 32)
	hp_frame.size = Vector2(304, 24)
	hp_frame.color = Color(0.05, 0.06, 0.12, 0.92)
	hp_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_frame)

	_hp_ghost = ColorRect.new()
	_hp_ghost.position = Vector2(2, 2)
	_hp_ghost.size = Vector2(300, 20)
	_hp_ghost.color = Color(1.0, 0.85, 0.35, 0.90)
	_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_frame.add_child(_hp_ghost)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(92, 34)
	_hp_bar.size = Vector2(300, 20)
	_hp_bar.custom_minimum_size = Vector2(300, 20)
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	hp_bg.set_corner_radius_all(3)
	var hp_fg := StyleBoxFlat.new()
	hp_fg.bg_color = Color(0.18, 0.90, 0.44, 1.0)
	hp_fg.set_corner_radius_all(3)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fg)
	root.add_child(_hp_bar)

	_power_bar = ProgressBar.new()
	_power_bar.position = Vector2(92, 61)
	_power_bar.size = Vector2(246, 14)
	_power_bar.custom_minimum_size = Vector2(246, 14)
	_power_bar.show_percentage = false
	_power_bar.add_theme_font_size_override("font_size", 6)
	var pw_bg := StyleBoxFlat.new()
	pw_bg.bg_color = Color(0.06, 0.08, 0.14, 0.92)
	pw_bg.set_content_margin_all(0)
	pw_bg.set_corner_radius_all(3)
	var pw_fg := StyleBoxFlat.new()
	pw_fg.bg_color = Color(0.18, 0.80, 1.0, 1.0)
	pw_fg.set_content_margin_all(0)
	pw_fg.set_corner_radius_all(3)
	_power_bar.add_theme_stylebox_override("background", pw_bg)
	_power_bar.add_theme_stylebox_override("fill", pw_fg)
	root.add_child(_power_bar)

	for div_x in [82.0, 164.0]:
		var tk := ColorRect.new()
		tk.position = Vector2(div_x, 0.0)
		tk.size = Vector2(2.0, 14.0)
		tk.color = Color(0.02, 0.03, 0.07, 0.90)
		tk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_power_bar.add_child(tk)

	_power_lv_lbl = Label.new()
	_power_lv_lbl.position = Vector2(346, 59)
	_power_lv_lbl.text = "LV.3"
	_power_lv_lbl.add_theme_font_size_override("font_size", 14)
	_power_lv_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	_power_lv_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_power_lv_lbl.add_theme_constant_override("outline_size", 4)
	root.add_child(_power_lv_lbl)

	_move_lbl = Label.new()
	_move_lbl.position = Vector2(20, 86)
	_move_lbl.text = "Chiêu: -"
	_move_lbl.add_theme_font_size_override("font_size", 14)
	_move_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	_move_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_move_lbl.add_theme_constant_override("outline_size", 4)
	root.add_child(_move_lbl)

	var sub_btns := HBoxContainer.new()
	sub_btns.position = Vector2(20, 112)
	sub_btns.add_theme_constant_override("separation", 6)
	root.add_child(sub_btns)

	_mode_btn = Button.new()
	_mode_btn.focus_mode = Control.FOCUS_NONE
	_mode_btn.add_theme_font_size_override("font_size", 12)
	_mode_btn.pressed.connect(func() -> void: toggle_mode())
	sub_btns.add_child(_mode_btn)

	_form_btn = Button.new()
	_form_btn.focus_mode = Control.FOCUS_NONE
	_form_btn.add_theme_font_size_override("font_size", 12)
	_form_btn.pressed.connect(func() -> void: cycle_form())
	sub_btns.add_child(_form_btn)

	_movelist_btn = Button.new()
	_movelist_btn.focus_mode = Control.FOCUS_NONE
	_movelist_btn.add_theme_font_size_override("font_size", 12)
	_movelist_btn.pressed.connect(func() -> void: toggle_movelist())
	sub_btns.add_child(_movelist_btn)

	_mute_btn = Button.new()
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_mute_btn.text = "[N] Nhạc: BẬT"
	_mute_btn.pressed.connect(func() -> void: _toggle_bgm_mute())
	sub_btns.add_child(_mute_btn)

	_wave_lbl = Label.new()
	_wave_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_wave_lbl.offset_left = -260.0
	_wave_lbl.offset_right = -20.0
	_wave_lbl.offset_top = 14.0
	_wave_lbl.offset_bottom = 44.0
	_wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wave_lbl.add_theme_font_size_override("font_size", 17)
	_wave_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	_wave_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_wave_lbl.add_theme_constant_override("outline_size", 5)
	root.add_child(_wave_lbl)

	_timer_lbl = Label.new()
	_timer_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timer_lbl.offset_left = -64.0
	_timer_lbl.offset_right = 64.0
	_timer_lbl.offset_top = 12.0
	_timer_lbl.offset_bottom = 46.0
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 26)
	_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_timer_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_timer_lbl.add_theme_constant_override("outline_size", 7)
	_timer_lbl.visible = false
	root.add_child(_timer_lbl)

	_go_lbl = Label.new()
	_go_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_go_lbl.offset_left = -220.0
	_go_lbl.offset_right = -36.0
	_go_lbl.offset_top = 152.0
	_go_lbl.offset_bottom = 212.0
	_go_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_go_lbl.text = "GO  ➜"
	_go_lbl.add_theme_font_size_override("font_size", 42)
	_go_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	_go_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_go_lbl.add_theme_constant_override("outline_size", 8)
	_go_lbl.visible = false
	root.add_child(_go_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_lbl.offset_left = -360.0
	_combo_lbl.offset_right = -28.0
	_combo_lbl.offset_top = 82.0
	_combo_lbl.offset_bottom = 148.0
	_combo_lbl.pivot_offset = Vector2(332.0, 32.0)
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_lbl.add_theme_font_size_override("font_size", 46)
	_combo_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_lbl.add_theme_constant_override("outline_size", 8)
	_combo_lbl.visible = false
	root.add_child(_combo_lbl)

	_combo_sub_lbl = Label.new()
	_combo_sub_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_sub_lbl.offset_left = -360.0
	_combo_sub_lbl.offset_right = -30.0
	_combo_sub_lbl.offset_top = 138.0
	_combo_sub_lbl.offset_bottom = 162.0
	_combo_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_sub_lbl.add_theme_font_size_override("font_size", 15)
	_combo_sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
	_combo_sub_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_sub_lbl.add_theme_constant_override("outline_size", 5)
	_combo_sub_lbl.visible = false
	root.add_child(_combo_sub_lbl)

	# Sleek D -> SSS Style Rank meter on right edge under combo counter
	var st_wrap := Control.new()
	st_wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	st_wrap.offset_left = -220.0
	st_wrap.offset_right = -28.0
	st_wrap.offset_top = 166.0
	st_wrap.offset_bottom = 240.0
	st_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(st_wrap)

	_style_lbl = Label.new()
	_style_lbl.position = Vector2(0, -6)
	_style_lbl.size = Vector2(192, 48)
	_style_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_lbl.add_theme_font_size_override("font_size", 42)
	_style_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_style_lbl.add_theme_constant_override("outline_size", 8)
	_style_lbl.text = "D"
	_style_lbl.visible = false
	st_wrap.add_child(_style_lbl)

	_style_word_lbl = Label.new()
	_style_word_lbl.position = Vector2(0, 42)
	_style_word_lbl.size = Vector2(192, 18)
	_style_word_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_word_lbl.add_theme_font_size_override("font_size", 12)
	_style_word_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_style_word_lbl.add_theme_constant_override("outline_size", 4)
	_style_word_lbl.visible = false
	st_wrap.add_child(_style_word_lbl)

	var st_bg := ColorRect.new()
	st_bg.position = Vector2(68, 60)
	st_bg.size = Vector2(124, 6)
	st_bg.color = Color(0.06, 0.08, 0.14, 0.85)
	st_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_bg.name = "StyleBG"
	st_wrap.add_child(st_bg)
	_style_fill = ColorRect.new()
	_style_fill.size = Vector2(0, 6)
	_style_fill.color = STYLE_COLS[0]
	_style_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_bg.add_child(_style_fill)
	_style_fill.get_parent().visible = false

	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.offset_left = -320.0
	_toast_lbl.offset_right = 320.0
	_toast_lbl.offset_top = 104.0
	_toast_lbl.offset_bottom = 144.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 22)
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.38, 0.45))
	_toast_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_lbl.add_theme_constant_override("outline_size", 6)
	_toast_lbl.visible = false
	root.add_child(_toast_lbl)

	_ko_lbl = Label.new()
	_ko_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_ko_lbl.offset_left = -220.0
	_ko_lbl.offset_right = 220.0
	_ko_lbl.offset_top = -195.0
	_ko_lbl.offset_bottom = -55.0
	_ko_lbl.pivot_offset = Vector2(220.0, 70.0)
	_ko_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ko_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ko_lbl.text = "K.O.!"
	_ko_lbl.add_theme_font_size_override("font_size", 104)
	_ko_lbl.add_theme_color_override("font_color", Color(1.0, 0.2, 0.25))
	_ko_lbl.add_theme_color_override("font_outline_color", Color.WHITE)
	_ko_lbl.add_theme_constant_override("outline_size", 12)
	_ko_lbl.visible = false
	root.add_child(_ko_lbl)

	# Bottom-center Boss HP + Amber Super Armor Bar
	_boss_hud = Control.new()
	_boss_hud.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_boss_hud.offset_top = -108.0
	_boss_hud.offset_bottom = -56.0
	_boss_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_boss_hud)

	var b_wrap := Control.new()
	b_wrap.set_anchors_preset(Control.PRESET_CENTER)
	b_wrap.offset_left = -290.0
	b_wrap.offset_right = 290.0
	b_wrap.offset_top = -24.0
	b_wrap.offset_bottom = 24.0
	b_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hud.add_child(b_wrap)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.position = Vector2(0, 0)
	_boss_name_lbl.size = Vector2(460, 20)
	_boss_name_lbl.add_theme_font_size_override("font_size", 15)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88))
	_boss_name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_name_lbl.add_theme_constant_override("outline_size", 5)
	b_wrap.add_child(_boss_name_lbl)

	_boss_phase_lbl = Label.new()
	_boss_phase_lbl.position = Vector2(460, 0)
	_boss_phase_lbl.size = Vector2(120, 20)
	_boss_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_boss_phase_lbl.add_theme_font_size_override("font_size", 14)
	_boss_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.2))
	_boss_phase_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_phase_lbl.add_theme_constant_override("outline_size", 5)
	b_wrap.add_child(_boss_phase_lbl)

	var bhp_bg := ColorRect.new()
	bhp_bg.position = Vector2(0, 22)
	bhp_bg.size = Vector2(580, 14)
	bhp_bg.color = Color(0.08, 0.03, 0.05, 0.92)
	bhp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_wrap.add_child(bhp_bg)
	_boss_hp_ghost = ColorRect.new()
	_boss_hp_ghost.position = Vector2(2, 2)
	_boss_hp_ghost.size = Vector2(576, 10)
	_boss_hp_ghost.color = Color(1.0, 0.92, 0.52, 0.90)
	_boss_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bhp_bg.add_child(_boss_hp_ghost)
	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.position = Vector2(2, 2)
	_boss_hp_fill.size = Vector2(576, 10)
	_boss_hp_fill.color = Color(0.95, 0.16, 0.24, 1.0)
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bhp_bg.add_child(_boss_hp_fill)

	var bar_arm_bg := ColorRect.new()
	bar_arm_bg.position = Vector2(0, 38)
	bar_arm_bg.size = Vector2(580, 8)
	bar_arm_bg.color = Color(0.08, 0.06, 0.02, 0.92)
	bar_arm_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_wrap.add_child(bar_arm_bg)
	_boss_arm_fill = ColorRect.new()
	_boss_arm_fill.position = Vector2(1, 1)
	_boss_arm_fill.size = Vector2(578, 6)
	_boss_arm_fill.color = Color(1.0, 0.78, 0.16, 1.0)
	_boss_arm_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_arm_bg.add_child(_boss_arm_fill)

	# Collapsible clickable Move List drawer on the right edge
	_movelist_panel = PanelContainer.new()
	_movelist_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_movelist_panel.offset_left = -365.0
	_movelist_panel.offset_right = -10.0
	_movelist_panel.offset_top = 128.0
	_movelist_panel.offset_bottom = -58.0
	_movelist_panel.visible = false
	var mp_style := StyleBoxFlat.new()
	mp_style.bg_color = Color(0.03, 0.05, 0.11, 0.88)
	mp_style.border_color = Color(0.35, 0.82, 1.0, 0.55)
	mp_style.set_border_width_all(1)
	mp_style.set_corner_radius_all(6)
	mp_style.set_content_margin_all(8)
	_movelist_panel.add_theme_stylebox_override("panel", mp_style)
	root.add_child(_movelist_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_movelist_panel.add_child(scroll)

	_movelist_box = VBoxContainer.new()
	_movelist_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_movelist_box)

	var bar_bg := ColorRect.new()
	bar_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_bg.offset_top = -52.0
	bar_bg.offset_bottom = 0.0
	bar_bg.color = Color(0.02, 0.04, 0.09, 0.84)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_bg)

	_help_lbl = Label.new()
	_help_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_help_lbl.offset_left = 14.0
	_help_lbl.offset_right = -14.0
	_help_lbl.offset_top = -48.0
	_help_lbl.offset_bottom = -4.0
	_help_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_lbl.add_theme_font_size_override("font_size", 12)
	_help_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	root.add_child(_help_lbl)

	_run_buffs_lbl = Label.new()
	_run_buffs_lbl.position = Vector2(20, 144)
	_run_buffs_lbl.add_theme_font_size_override("font_size", 13)
	_run_buffs_lbl.add_theme_color_override("font_color", Color(0.68, 1.0, 0.80))
	_run_buffs_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_run_buffs_lbl.add_theme_constant_override("outline_size", 5)
	_run_buffs_lbl.visible = false
	root.add_child(_run_buffs_lbl)

	_assist_lbl = Label.new()
	_assist_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_assist_lbl.offset_left = -260.0
	_assist_lbl.offset_right = -18.0
	_assist_lbl.offset_top = -82.0
	_assist_lbl.offset_bottom = -56.0
	_assist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_assist_lbl.add_theme_font_size_override("font_size", 13)
	_assist_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	_assist_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_assist_lbl.add_theme_constant_override("outline_size", 4)
	_assist_lbl.text = "[V] Hỗ trợ: SẴN SÀNG"
	root.add_child(_assist_lbl)

	# Armor Break Finisher prompt ([O] within 1.5s!)
	_finisher_panel = PanelContainer.new()
	_finisher_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_finisher_panel.offset_left = -165.0
	_finisher_panel.offset_right = 165.0
	_finisher_panel.offset_top = -178.0
	_finisher_panel.offset_bottom = -118.0
	_finisher_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finisher_panel.visible = false
	var fp_st := StyleBoxFlat.new()
	fp_st.bg_color = Color(0.10, 0.03, 0.06, 0.94)
	fp_st.border_color = Color(1.0, 0.80, 0.22, 0.98)
	fp_st.set_border_width_all(3)
	fp_st.set_corner_radius_all(8)
	fp_st.set_content_margin_all(8)
	_finisher_panel.add_theme_stylebox_override("panel", fp_st)
	root.add_child(_finisher_panel)
	var fp_v := VBoxContainer.new()
	fp_v.alignment = BoxContainer.ALIGNMENT_CENTER
	fp_v.add_theme_constant_override("separation", 5)
	_finisher_panel.add_child(fp_v)
	var fp_lbl := Label.new()
	fp_lbl.text = "★ BẤM [O] KẾT LIỄU! ★"
	fp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fp_lbl.add_theme_font_size_override("font_size", 20)
	fp_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	fp_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	fp_lbl.add_theme_constant_override("outline_size", 6)
	fp_v.add_child(fp_lbl)
	var fp_bg := ColorRect.new()
	fp_bg.custom_minimum_size = Vector2(290, 7)
	fp_bg.color = Color(0.06, 0.04, 0.06, 0.92)
	fp_v.add_child(fp_bg)
	_finisher_bar = ColorRect.new()
	_finisher_bar.size = Vector2(290, 7)
	_finisher_bar.color = Color(1.0, 0.82, 0.18, 1.0)
	fp_bg.add_child(_finisher_bar)

	# Dramatic diagonal VS Banner shown right after Boss DialogueUI closes
	_vs_overlay = Control.new()
	_vs_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vs_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs_overlay.visible = false
	root.add_child(_vs_overlay)
	var vs_bg := ColorRect.new()
	vs_bg.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	vs_bg.offset_top = 240.0
	vs_bg.offset_bottom = 376.0
	vs_bg.color = Color(0.03, 0.04, 0.1, 0.88)
	vs_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs_overlay.add_child(vs_bg)
	_vs_lbl = Label.new()
	_vs_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vs_lbl.add_theme_font_size_override("font_size", 44)
	_vs_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
	_vs_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_vs_lbl.add_theme_constant_override("outline_size", 10)
	vs_bg.add_child(_vs_lbl)

	# Victory / Defeat Result Panel for Dungeon & Boss Rush modes
	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_preset(Control.PRESET_CENTER)
	_result_panel.offset_left = -260.0
	_result_panel.offset_right = 260.0
	_result_panel.offset_top = -170.0
	_result_panel.offset_bottom = 170.0
	_result_panel.visible = false
	var rp_st := StyleBoxFlat.new()
	rp_st.bg_color = Color(0.04, 0.05, 0.12, 0.94)
	rp_st.border_color = Color(1.0, 0.82, 0.28, 0.92)
	rp_st.set_border_width_all(3)
	rp_st.set_corner_radius_all(12)
	rp_st.set_content_margin_all(24)
	_result_panel.add_theme_stylebox_override("panel", rp_st)
	root.add_child(_result_panel)

	var rp_v := VBoxContainer.new()
	rp_v.alignment = BoxContainer.ALIGNMENT_CENTER
	rp_v.add_theme_constant_override("separation", 14)
	_result_panel.add_child(rp_v)

	_result_title_lbl = Label.new()
	_result_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title_lbl.add_theme_font_size_override("font_size", 32)
	_result_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_result_title_lbl.add_theme_constant_override("outline_size", 6)
	rp_v.add_child(_result_title_lbl)

	_result_info_lbl = Label.new()
	_result_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_info_lbl.add_theme_font_size_override("font_size", 17)
	_result_info_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	rp_v.add_child(_result_info_lbl)

	var rp_btns := HBoxContainer.new()
	rp_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	rp_btns.add_theme_constant_override("separation", 16)
	rp_v.add_child(rp_btns)

	var retry_b := Button.new()
	retry_b.text = "CHƠI LẠI [ENTER]"
	retry_b.custom_minimum_size = Vector2(180, 42)
	retry_b.pressed.connect(_retry_run)
	rp_btns.add_child(retry_b)

	var hub_b := Button.new()
	hub_b.text = "VỀ SẢNH [ESC]"
	hub_b.custom_minimum_size = Vector2(180, 42)
	hub_b.pressed.connect(_return_to_hub)
	rp_btns.add_child(hub_b)

	_orb_picker = ORB_PICKER_SCENE.instantiate() as SoulOrbPickerUI
	add_child(_orb_picker)
	_orb_picker.orb_picked.connect(_on_orb_picked)

	_dialogue_ui = DIALOGUE_SCENE.instantiate() as DialogueUI
	add_child(_dialogue_ui)
	_dialogue_ui.finished.connect(_on_dialogue_finished)

	_refresh_fighter_hud()
	_refresh_run_buffs_label()


func toggle_mode() -> void:
	duel_mode = not duel_mode
	_clear_fx()
	_combo = 0
	_combo_dmg_total = 0.0
	_combo_scale_now = 1.0
	_combo_lbl.visible = false
	if _combo_sub_lbl != null:
		_combo_sub_lbl.visible = false
	_spawn_player()
	_spawn_wave(1)
	_refresh_fighter_hud()
	flash_hint("CHẾ ĐỘ: %s" % ("1v1 BOSS DUEL (GIÁP + 2 PHASE)" if duel_mode else "3 QUÁI WAVE"))


func toggle_movelist() -> void:
	if _movelist_panel != null:
		_movelist_panel.visible = not _movelist_panel.visible


func _rebuild_movelist() -> void:
	if _movelist_box == null or td == null:
		return
	for ch in _movelist_box.get_children():
		ch.queue_free()
	var hdr := Label.new()
	hdr.text = "BỘ CHIÊU %s (%d chiêu)" % [td.char_name.to_upper(), td.moves.size()]
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", td.accent.lightened(0.25))
	_movelist_box.add_child(hdr)
	for cr in [["J", "combo_auto"], ["K", "launcher"], ["Space", "dash"], ["P", "charge"]]:
		_add_move_btn(str(cr[0]), str(cr[1]))
	for sk in SKILL_KEYS:
		var bk := str(sk[0])
		if td.bindings.has(bk) and td.moves.has(str(td.bindings[bk])):
			_add_move_btn(bk.replace("shift_", "Shift+"), str(td.bindings[bk]))


func _add_move_btn(key_lbl: String, mid: String) -> void:
	var mv: Dictionary = td.get_move(mid) if mid != "combo_auto" else {"label": "Chuỗi Combo đánh thường", "power_cost": 0}
	if mv.is_empty():
		return
	var cost := int(mv.get("power_cost", 0))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 12)
	b.text = "[%s] %s%s" % [key_lbl, str(mv.get("label", mid)), ("  (%d)" % cost) if cost > 0 else ""]
	b.pressed.connect(func() -> void:
		if player != null: player.queue_move(mid)
	)
	_movelist_box.add_child(b)


func _refresh_fighter_hud() -> void:
	if td == null:
		return
	if _title_lbl != null:
		_title_lbl.text = "%s" % td.char_name.to_upper()
		_title_lbl.add_theme_color_override("font_color", td.accent.lightened(0.25))
	if _player_port_panel != null:
		var ps := _player_port_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if ps != null:
			ps.border_color = td.accent.lightened(0.2)
	if _player_port_rect != null:
		_player_port_rect.texture = _get_portrait_tex(td)
	if _combo_lbl != null:
		_combo_lbl.add_theme_color_override("font_color", td.accent.lightened(0.2))
	if _backdrop != null:
		_backdrop.set_universe_theme(td.slug)
	if _timer_lbl != null:
		_timer_lbl.visible = (arena_mode != "free")
	if _mode_btn != null:
		_mode_btn.visible = (arena_mode == "free")
		_mode_btn.text = "[M] %s" % ("1v1 Boss" if duel_mode else "3 Quái")
	if _form_btn != null:
		var forms_arr: Array = roster_forms[active_idx] if active_idx < roster_forms.size() else []
		_form_btn.visible = forms_arr.size() > 1
		if forms_arr.size() > 1:
			_form_btn.text = "[F] Form (%d/%d)" % [active_form_idx + 1, forms_arr.size()]
	if _movelist_btn != null:
		_movelist_btn.text = "[TAB] Chiêu (%d)" % td.moves.size()
	if _help_lbl != null:
		var forms_arr2: Array = roster_forms[active_idx] if active_idx < roster_forms.size() else []
		var f_hint := " | F: Form" if forms_arr2.size() > 1 else ""
		var tail_hint := " | M: Đổi chế độ | [1-4]: Tướng" if arena_mode == "free" else " | [ESC]: Về Sảnh"
		_help_lbl.text = "WASD: 8 hướng | E: Nhảy | Space: Dash/Z-Vanish | H: Đỡ đòn | J: Combo | K: Hất tung | L/U/I/O & Q/Z/X/C (+Shift): Chiêu | P: Tụ lực | V: Hỗ trợ%s | TAB: %d chiêu%s" % [f_hint, td.moves.size(), tail_hint]
	for i in _char_btns.size():
		_char_btns[i].visible = (arena_mode == "free")
		_char_btns[i].modulate = Color(1.15, 1.15, 1.15, 1.0) if i == active_idx else Color(0.75, 0.78, 0.85, 0.88)
	if _form_tabs_box != null:
		for ch in _form_tabs_box.get_children():
			ch.queue_free()
		var f_list: Array = ROSTER[active_idx]["forms"] if active_idx < ROSTER.size() else []
		_form_tabs_box.visible = f_list.size() > 1
		if f_list.size() > 1:
			for fi in f_list.size():
				var fb := Button.new()
				fb.focus_mode = Control.FOCUS_NONE
				fb.text = "%s" % str(f_list[fi]["label"])
				fb.add_theme_font_size_override("font_size", 12)
				fb.custom_minimum_size = Vector2(118, 26)
				if fi == active_form_idx:
					fb.modulate = Color(1.35, 1.15, 0.55, 1.0)
				else:
					fb.modulate = Color(0.80, 0.84, 0.92, 0.88)
				var cfi := fi
				fb.pressed.connect(func() -> void: switch_fighter(active_idx, cfi))
				_form_tabs_box.add_child(fb)
	_rebuild_movelist()


func switch_fighter(idx: int, form_idx: int = 0) -> void:
	if idx < 0 or idx >= roster_forms.size():
		return
	var forms_arr: Array = roster_forms[idx]
	active_idx = idx
	active_form_idx = clampi(form_idx, 0, forms_arr.size() - 1)
	td = forms_arr[active_form_idx]
	roster_data[idx] = td
	_clear_fx()
	_combo = 0
	_combo_dmg_total = 0.0
	_combo_scale_now = 1.0
	_combo_lbl.visible = false
	if _combo_sub_lbl != null:
		_combo_sub_lbl.visible = false
	if _move_lbl != null:
		_move_lbl.text = "Chiêu: -"
	_prewarm_vfx_and_fighter(td)
	_spawn_player()
	_spawn_wave(1)
	_refresh_fighter_hud()
	flash_hint("%s" % td.char_name.to_upper())


func cycle_form() -> void:
	if active_idx < 0 or active_idx >= roster_forms.size():
		return
	var forms_arr: Array = roster_forms[active_idx]
	if forms_arr.size() <= 1:
		return
	var saved_pos := player.global_position if is_instance_valid(player) else Vector2(-190, 95)
	var saved_pow := player.power if is_instance_valid(player) else 3000.0
	active_form_idx = (active_form_idx + 1) % forms_arr.size()
	td = forms_arr[active_form_idx]
	roster_data[active_idx] = td
	_spawn_player()
	player.global_position = saved_pos
	player.power = saved_pow
	trigger_impact_frame(3)
	trigger_flash(td.accent, 8)
	trigger_shake(9.0, 10)
	_refresh_fighter_hud()
	flash_hint("BIẾN HÌNH: %s!" % td.char_name.to_upper())


func _spawn_player() -> void:
	if is_instance_valid(player):
		player.queue_free()
	player = TimelineFighter25D.new()
	player.position = Vector2(-190, 95)
	_actors.add_child(player)
	player.setup(td, self, false, Color.WHITE)
	player.power = td.max_power
	player.hp_changed.connect(func(c: float, m: float) -> void:
		_hp_bar.max_value = m
		_hp_bar.value = c
		_hp_pct_now = clampf(c / maxf(1.0, m), 0.0, 1.0)
		if _hp_pct_now > _hp_ghost_pct:
			_hp_ghost_pct = _hp_pct_now
	)
	player.power_changed.connect(func(c: float, m: float) -> void:
		_power_bar.max_value = m
		_power_bar.value = c
		if _power_lv_lbl != null:
			var lv := int(floor(c / 1000.0))
			_power_lv_lbl.text = "LV.%d" % lv
			_power_lv_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25) if lv >= 3 else (Color(0.35, 0.92, 1.0) if lv >= 1 else Color(0.68, 0.72, 0.80)))
	)
	player.move_started.connect(func(_mid: String, lbl: String) -> void:
		_move_lbl.text = "Chiêu: %s" % lbl
	)
	if arena_mode != "free":
		player.defeated.connect(_on_player_defeated)
	_hp_bar.max_value = player.max_hp
	_hp_bar.value = player.hp
	_hp_pct_now = 1.0
	_hp_ghost_pct = 1.0
	_power_bar.max_value = player.max_power
	_power_bar.value = player.power
	if _power_lv_lbl != null:
		_power_lv_lbl.text = "LV.%d" % int(floor(player.power / 1000.0))


func _spawn_wave(num: int) -> void:
	_wave = num
	_ko_ticks = 0
	if _ko_lbl != null:
		_ko_lbl.visible = false
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	active_boss = null
	if _backdrop != null:
		_backdrop.set_phase2_mood(false)

	if arena_mode == "dungeon" and run_stage < 2:
		if _hazards_layer != null:
			_hazards_layer.clear_all()
		if run_stage >= 1:
			for v in vfxs:
				if is_instance_valid(v):
					v.queue_free()
			vfxs.clear()
		duel_mode = false
		_wave_lbl.text = "PHÒNG QUÁI %d/2" % (run_stage + 1)
		if _boss_hud != null:
			_boss_hud.visible = false
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.DUNGEON)
		if _backdrop != null:
			_backdrop.floor_rect = FLOOR_RECT_DUNGEON
		var z_off := float(run_stage) * 560.0
		_zone_min_x = -520.0 + z_off
		_zone_max_x = 520.0 + z_off
		if _props_layer != null:
			_props_layer.clear_all()
			_props_layer.spawn_crates([Vector2(-80.0 + z_off, 175.0), Vector2(360.0 + z_off, -2.0)])
		if is_instance_valid(player):
			player.position = Vector2(-190.0 + z_off, 95)
			player.facing = 1.0
		if run_stage >= 1:
			_go_ticks = 95
		var m_spots := [Vector2(170.0 + z_off, 95), Vector2(290.0 + z_off, 20), Vector2(270.0 + z_off, 175)]
		var m_tints := [Color(0.95, 0.80, 0.62, 1.0), Color(0.58, 0.90, 1.0, 1.0), Color(0.76, 0.84, 0.98, 1.0)]
		var m_archs: Array[String] = ["grunt", "ranger", "shield"]
		if run_stage != 0:
			m_archs = ["bomber", "ranger", "shield"]
		for i in m_spots.size():
			var e := TimelineFighter25D.new()
			e.position = m_spots[i]
			e.ai_target = player
			e.facing = -1.0
			e.mob_archetype = m_archs[i % m_archs.size()]
			_actors.add_child(e)
			var edata: TimelineData = roster_data[(active_idx + 1 + i + run_stage) % roster_data.size()]
			var m_hp := (520.0 if e.mob_archetype == "shield" else (340.0 if e.mob_archetype == "ranger" else (320.0 if e.mob_archetype == "bomber" else 420.0))) + float(run_stage) * 110.0
			e.setup(edata, self, true, m_tints[i], m_hp, false)
			e.defeated.connect(_on_enemy_defeated)
			enemies.append(e)
		# Spawn iconic Otherworld Legends elite mini-boss in each Dungeon room!
		var elite_slug := "muno" if run_stage == 0 else "dahana"
		var el_td := _get_extra_boss_td(elite_slug)
		if el_td != null:
			var el := TimelineFighter25D.new()
			el.position = Vector2(390.0 + z_off, 138.0)
			el.ai_target = player
			el.facing = -1.0
			el.enemy_kit = elite_slug
			_actors.add_child(el)
			var el_hp := 520.0 if run_stage == 0 else 660.0
			el.setup(el_td, self, true, Color.WHITE, el_hp, false)
			el.defeated.connect(_on_enemy_defeated)
			enemies.append(el)
		return

	if arena_mode != "free" and run_stage == 2:
		_clear_fx()
		if _hazards_layer != null:
			_hazards_layer.clear_all()
		duel_mode = true
		var z_off_b := 1080.0 if arena_mode == "dungeon" else 0.0
		_zone_min_x = (-520.0 + z_off_b) if arena_mode == "dungeon" else FLOOR_RECT.position.x
		_zone_max_x = (520.0 + z_off_b) if arena_mode == "dungeon" else FLOOR_RECT.end.x
		if _backdrop != null:
			_backdrop.floor_rect = FLOOR_RECT_DUNGEON if arena_mode == "dungeon" else FLOOR_RECT
		if _props_layer != null:
			_props_layer.clear_all()
			if arena_mode == "dungeon":
				_props_layer.spawn_crates([Vector2(-320.0 + z_off_b, 175.0), Vector2(320.0 + z_off_b, -5.0)])
		_wave_lbl.text = "BOSS RUSH" if arena_mode == "boss_rush" else "PHÒNG BOSS"
		if is_instance_valid(player):
			player.position = Vector2(-190.0 + z_off_b, 95)
			player.facing = 1.0
			player.floor_vel = Vector2.ZERO
			player.move_vel = Vector2.ZERO
			player.move_vel_ticks = 0
			player.kb_vel = Vector2.ZERO
			player.current_move = ""
			player.hurt_ticks = 0
			player.force_anim(player.data.idle_anim)
		# Dungeon default boss = Asura (2-Phase Shadow Asura)! Boss Rush 4..6 = Asura/Dahana/Muno!
		var boss_slot := run_boss_idx
		if boss_slot < 0:
			boss_slot = 4 if arena_mode == "dungeon" else ((active_idx + 1) % roster_data.size())
		_boss_slot_active = boss_slot
		var btd: TimelineData = null
		var bhp := 1650.0
		var b_kit := ""
		if boss_slot >= 4 and boss_slot < 4 + EXTRA_BOSS_DEFS.size():
			var edef: Dictionary = EXTRA_BOSS_DEFS[boss_slot - 4]
			b_kit = str(edef["slug"])
			btd = _get_extra_boss_td(b_kit)
			bhp = float(edef["hp"])
		if btd == null:
			boss_slot = boss_slot % roster_data.size()
			_boss_slot_active = boss_slot
			b_kit = ""
			btd = roster_data[boss_slot]
		bhp *= (1.35 if run_diff == 2 else 1.0)
		var b := TimelineFighter25D.new()
		b.position = Vector2(190.0 + z_off_b, 95)
		b.ai_target = player
		b.facing = -1.0
		b.enemy_kit = b_kit
		b.immortal = (run_diff == 0)
		b.ai_speed_mult = 0.65 if run_diff == 0 else (1.3 if run_diff == 2 else 1.0)
		_actors.add_child(b)
		b.setup(btd, self, true, Color.WHITE if not b_kit.is_empty() else Color(0.95, 0.78, 0.85, 1.0), bhp, true)
		b.defeated.connect(_on_enemy_defeated)
		b.hp_changed.connect(_on_boss_hp_changed)
		b.armor_changed.connect(_on_boss_armor_changed)
		enemies.append(b)
		active_boss = b
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.BOSS_P1)
		if _backdrop != null:
			_backdrop.set_universe_theme(btd.slug)
		if _boss_hud != null:
			_boss_hud.visible = true
			var diff_tag := " [LUYỆN TẬP]" if run_diff == 0 else (" [ÁC MỘNG]" if run_diff == 2 else "")
			_boss_name_lbl.text = "BOSS: %s (%s)%s" % [btd.char_name.to_upper(), btd.universe.to_upper(), diff_tag]
			_boss_phase_lbl.text = "PHASE 1"
			_boss_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
			_on_boss_hp_changed(b.hp, b.max_hp)
			_on_boss_armor_changed(b.armor, b.max_armor)
		if not _intro_shown:
			_intro_shown = true
			_run_boss_intro(btd)
		return

	if duel_mode:
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.BOSS_P1)
		_wave_lbl.text = "BOSS %d" % _wave
		var boss_slot := (active_idx + _wave) % roster_data.size()
		var btd: TimelineData = roster_data[boss_slot]
		var b := TimelineFighter25D.new()
		b.position = Vector2(190, 95)
		b.ai_target = player
		b.facing = -1.0
		_actors.add_child(b)
		b.setup(btd, self, true, Color(0.95, 0.78, 0.85, 1.0), 1650.0 + float(_wave - 1) * 400.0, true)
		b.defeated.connect(_on_enemy_defeated)
		b.hp_changed.connect(_on_boss_hp_changed)
		b.armor_changed.connect(_on_boss_armor_changed)
		enemies.append(b)
		active_boss = b
		if _boss_hud != null:
			_boss_hud.visible = true
			_boss_name_lbl.text = "BOSS: %s (%s)" % [btd.char_name.to_upper(), btd.universe.to_upper()]
			_boss_phase_lbl.text = "PHASE 1"
			_boss_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
			_on_boss_hp_changed(b.hp, b.max_hp)
			_on_boss_armor_changed(b.armor, b.max_armor)
	else:
		_wave_lbl.text = "ĐỢT %d" % _wave
		if _boss_hud != null:
			_boss_hud.visible = false
		var spots := [Vector2(170, 95), Vector2(290, 20), Vector2(270, 175)]
		var tints := [Color(0.75, 0.55, 0.92, 1.0), Color(0.9, 0.5, 0.62, 1.0), Color(0.5, 0.72, 0.95, 1.0)]
		for i in spots.size():
			var e := TimelineFighter25D.new()
			e.position = spots[i]
			e.ai_target = player
			e.facing = -1.0
			_actors.add_child(e)
			var edata: TimelineData = roster_data[(active_idx + i) % roster_data.size()] if _wave >= 2 else td
			e.setup(edata, self, true, tints[i] if _wave < 2 else Color(0.95, 0.85, 0.92, 1.0), 480.0 + float(num - 1) * 120.0, false)
			e.defeated.connect(_on_enemy_defeated)
			enemies.append(e)


func _on_boss_hp_changed(c: float, m: float) -> void:
	_boss_hp_pct = clampf(c / maxf(1.0, m), 0.0, 1.0)
	if _boss_hp_pct > _boss_hp_ghost_pct:
		_boss_hp_ghost_pct = _boss_hp_pct
	if _boss_hp_fill != null:
		_boss_hp_fill.size.x = 576.0 * _boss_hp_pct


func _on_boss_armor_changed(c: float, m: float) -> void:
	if _boss_arm_fill != null:
		_boss_arm_fill.size.x = 578.0 * clampf(c / maxf(1.0, m), 0.0, 1.0)


func _on_enemy_defeated(e: TimelineFighter25D) -> void:
	if player != null and is_instance_valid(player):
		player.gain_power(380.0)
	if e.is_boss:
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_announcer("ko")
		_ko_ticks = 85
		_slowmo_ticks = 56
		trigger_impact_frame(5)
		trigger_flash(Color(1.0, 0.25, 0.3, 0.72), 14)
		trigger_zoom(1.24, 56)
		trigger_shake_dir(20.0, 26, Vector2(player.facing if is_instance_valid(player) else 1.0, -0.3))
		if _ko_lbl != null:
			_ko_lbl.visible = true
			_ko_lbl.scale = Vector2(1.45, 1.45)
		_wave_clear_cd = 95
	else:
		_wave_clear_cd = 75


func on_wall_bounce(f: TimelineFighter25D, wall_dir: float) -> void:
	trigger_impact_frame(3)
	trigger_shake_dir(14.0, 12, Vector2(wall_dir, 0.0))
	spawn_callout(f.global_position + Vector2(0, -f.height), "WALL BOUNCE!", Color(1.0, 0.62, 0.2))
	if _backdrop != null and _backdrop.has_method("add_wall_crack"):
		_backdrop.add_wall_crack(wall_dir, f.global_position.y)
	if f.is_enemy:
		add_style_points(120.0)
	_play_td_snd(f.data, f.data.vanish_snd if not f.data.vanish_snd.is_empty() else "", 0.85, 0.68)
	# Crisp impact burst using fighter's first hit spark
	var sp := _find_spark(f.data)
	if not sp.is_empty():
		spawn_vfx(f.data, {"anim": sp, "pos": [0.0, -56.0], "scale": [0.7, 0.7], "life": 18, "blend": "add", "bind": "world", "z": 24}, f, -wall_dir)


func on_ground_bounce(f: TimelineFighter25D) -> void:
	trigger_shake_dir(11.0, 9, Vector2(0.0, 1.0))
	spawn_callout(f.global_position, "GROUND BOUNCE!", Color(1.0, 0.85, 0.35))
	if _backdrop != null and _backdrop.has_method("add_ground_crater"):
		_backdrop.add_ground_crater(f.global_position, 52.0)
	if f.is_enemy:
		add_style_points(85.0)
	_play_td_snd(f.data, f.data.vanish_snd if not f.data.vanish_snd.is_empty() else "", 0.8, 0.62)


func on_soft_land(f: TimelineFighter25D, speed: float = 260.0) -> void:
	if _actors == null or not is_instance_valid(f):
		return
	if _dust_oval.is_empty():
		var pts := PackedVector2Array()
		for i in 12:
			var a := TAU * float(i) / 12.0
			pts.append(Vector2(cos(a) * 20.0, sin(a) * 7.0))
		_dust_oval = pts
	var s := clampf(speed / 300.0, 0.78, 1.52)
	var root := Node2D.new()
	root.global_position = f.global_position + Vector2(0.0, -2.0)
	root.z_index = -1
	_actors.add_child(root)
	var tw := root.create_tween()
	tw.set_parallel(true)
	# Subtle ground shock ring centered under feet
	var ring := Polygon2D.new()
	ring.polygon = _dust_oval
	ring.color = Color(0.95, 0.94, 0.88, clampf(0.32 * s, 0.24, 0.44))
	ring.scale = Vector2(1.0 * s, 0.72 * s)
	root.add_child(ring)
	tw.tween_property(ring, "scale", Vector2(2.85 * s, 1.45 * s), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.28)
	# Symmetric dust puffs kicking outward
	for side in [-1.0, 1.0]:
		var puff := Polygon2D.new()
		puff.polygon = _dust_oval
		puff.color = Color(0.94, 0.92, 0.86, clampf(0.56 * s, 0.38, 0.74))
		puff.position = Vector2(side * 14.0, -1.0)
		puff.scale = Vector2(0.62 * s, 0.72 * s)
		root.add_child(puff)
		tw.tween_property(puff, "position:x", side * 52.0 * s, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "position:y", -8.0 * s, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "scale", Vector2(1.42 * s, 0.52 * s), 0.30)
		tw.tween_property(puff, "modulate:a", 0.0, 0.30)
	tw.chain().tween_callback(root.queue_free)


func on_boss_phase2(b: TimelineFighter25D) -> void:
	if has_node("/root/AudioManager"):
		if arena_mode != "free":
			get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.BOSS_P2)
		get_node("/root/AudioManager").play_announcer("phase2")
	if _backdrop != null:
		_backdrop.set_phase2_mood(true)
	trigger_impact_frame(4)
	trigger_flash(Color(1.0, 0.25, 0.22, 0.72), 12)
	trigger_shake(16.0, 20)
	trigger_zoom(1.18, 42)
	if _boss_phase_lbl != null:
		_boss_phase_lbl.text = "PHASE 2!"
		_boss_phase_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	if is_instance_valid(player):
		var push_d := signf(player.global_position.x - b.global_position.x)
		if push_d == 0.0: push_d = -1.0
		player.kb_vel = Vector2(push_d * 420.0, 0.0)
	flash_hint("BOSS PHASE 2 — BẠO PHÁT SỨC MẠNH!")


func on_boss_escape_burst(b: TimelineFighter25D) -> void:
	trigger_flash(Color(0.9, 0.8, 1.0, 0.55), 8)
	trigger_shake(12.0, 12)
	spawn_callout(b.global_position + Vector2(0, -b.height), "ESCAPE BURST!", Color(0.95, 0.45, 1.0))
	if is_instance_valid(player):
		var push_d := signf(player.global_position.x - b.global_position.x)
		if push_d == 0.0: push_d = -1.0
		player.kb_vel = Vector2(push_d * 460.0, 0.0)
		player.hurt_ticks = maxi(player.hurt_ticks, 12)


func _find_spark(src_td: TimelineData) -> String:
	var c1 := src_td.get_move("combo1")
	if not c1.is_empty():
		for ev in c1.get("events", []):
			if ev.get("op") == "hit" and not str(ev.get("spark", "")).is_empty():
				return str(ev["spark"])
	return ""


func _play_td_snd(src_td: TimelineData, key: String, vol: float = 0.95, pitch: float = 1.0) -> void:
	if _sfx_pool.is_empty() or src_td == null or key.is_empty():
		return
	var stream := src_td.get_sound(key)
	if stream == null:
		return
	var ap := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	ap.stream = stream
	ap.volume_db = linear_to_db(clampf(vol, 0.05, 1.25))
	ap.pitch_scale = clampf(pitch, 0.45, 2.0)
	ap.play()


func clamp_floor_pos(p: Vector2) -> Vector2:
	var min_x := _zone_min_x if arena_mode == "dungeon" else FLOOR_RECT.position.x
	var max_x := _zone_max_x if arena_mode == "dungeon" else FLOOR_RECT.end.x
	return Vector2(
		clampf(p.x, min_x + 28.0, max_x - 28.0),
		clampf(p.y, FLOOR_RECT.position.y + 18.0, FLOOR_RECT.end.y - 16.0)
	)


func get_move_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and not event.echo):
		return
	if _dialogue_ui != null and _dialogue_ui._active:
		return
	var k: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if _result_active:
		if event.pressed:
			if k == KEY_ENTER or k == KEY_KP_ENTER:
				_retry_run()
			elif k == KEY_ESCAPE:
				_return_to_hub()
		return
	if _orb_active:
		return
	if _intro_active:
		if event.pressed and k == KEY_ESCAPE:
			_return_to_hub()
		return
	if k == KEY_P and player != null:
		player.set_charge_hold(event.pressed)
		if event.pressed: player.queue_move("charge")
		return
	if k == KEY_H and player != null:
		player.set_guard_hold(event.pressed)
		return
	if not event.pressed or player == null:
		return
	var shift := Input.is_key_pressed(KEY_SHIFT)
	match k:
		KEY_ESCAPE:
			_return_to_hub()
		KEY_TAB: toggle_movelist()
		KEY_N: _toggle_bgm_mute()
		KEY_M:
			if arena_mode == "free": toggle_mode()
		KEY_F: cycle_form()
		KEY_V: _summon_assist()
		KEY_1:
			if arena_mode == "free": switch_fighter(0)
		KEY_2:
			if arena_mode == "free": switch_fighter(1)
		KEY_3:
			if arena_mode == "free": switch_fighter(2)
		KEY_4:
			if arena_mode == "free": switch_fighter(3)
		KEY_R:
			if arena_mode == "free":
				_clear_fx()
				_combo = 0
				_combo_dmg_total = 0.0
				_combo_scale_now = 1.0
				_combo_lbl.visible = false
				if _combo_sub_lbl != null:
					_combo_sub_lbl.visible = false
				_spawn_player()
				_spawn_wave(1)
		KEY_E: player.jump()
		KEY_SPACE: player.queue_move("dash")
		KEY_J: player.queue_move("combo_auto")
		KEY_K: player.queue_move("launcher")
		_:
			if k == KEY_O and not shift and _finisher_prompt_ticks > 0 and is_instance_valid(_finisher_target) and not _finisher_target.dead:
				trigger_break_finisher()
				return
			for sk in SKILL_KEYS:
				if k == sk[1] and shift == bool(sk[2]):
					var bk := str(sk[0])
					if td.bindings.has(bk):
						player.queue_move(str(td.bindings[bk]))
					break


func _get_extra_boss_td(slug: String) -> TimelineData:
	if _extra_boss_cache.has(slug):
		return _extra_boss_cache[slug]
	for edef in EXTRA_BOSS_DEFS:
		if str(edef["slug"]) == slug:
			var d := TimelineData.new()
			if d.load_json(str(edef["path"])):
				_extra_boss_cache[slug] = d
				return d
	return null


func _clear_fx() -> void:
	if _hazards_layer != null:
		_hazards_layer.clear_all()
	for v in vfxs:
		if is_instance_valid(v): v.queue_free()
	vfxs.clear()
	for a in _assists:
		if is_instance_valid(a): a.queue_free()
	_assists.clear()
	if _backdrop != null and _backdrop.has_method("clear_scars"):
		_backdrop.clear_scars()
	_finisher_prompt_ticks = 0
	_finisher_execute_ticks = 0
	_finisher_target = null
	if _finisher_panel != null:
		_finisher_panel.visible = false
	if _style_pts > 0.0:
		_style_pts = 0.0
		_style_recent.clear()
		_refresh_style_hud()
	_superpause_ticks = 0
	_bg_dim_ticks = 0
	_flash_ticks = 0
	_impact_ticks = 0
	if _silence_ticks > 0:
		_silence_ticks = 0
		AudioServer.set_bus_volume_db(0, _bus_saved_db)
	_shake_ticks = 0
	_shake_max_ticks = 1
	_zoom_ticks = 0
	_slowmo_ticks = 0
	_ko_ticks = 0
	_cutin_ticks = 0
	_cutin_tex = null
	_sky_ticks = 0
	_sky_owner_td = null
	_sky_bg_frames = []
	_sky_hero_frames = []
	if _cutin_node != null:
		_cutin_node.visible = false
	_bg_dim.color = Color(0, 0, 0, 0)
	_flash_rect.color = Color(1, 1, 1, 0)
	if _impact_rect != null:
		_impact_rect.visible = false
		_impact_mat.set_shader_parameter("strength", 0.0)
	if _ko_lbl != null:
		_ko_lbl.visible = false


func get_nearest_enemy_pos(caster) -> Vector2:
	var c_enemy: bool = is_instance_valid(caster) and bool(caster.is_enemy)
	if c_enemy and is_instance_valid(player):
		return player.global_position
	var best: Vector2 = caster.global_position + Vector2(caster.facing * 180.0, 0.0) if is_instance_valid(caster) else Vector2(120, 95)
	var best_d := 1e9
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = e.global_position.distance_to(caster.global_position if is_instance_valid(caster) else Vector2.ZERO)
		if d < best_d:
			best_d = d
			best = e.global_position
	return best


func spawn_vfx(p_td: TimelineData, cfg: Dictionary, caster, f_sign: float) -> void:
	# Cap concurrent Explods so dense MUGEN supers stay locked at silky 60 FPS!
	if vfxs.size() >= 46:
		for i in vfxs.size():
			var old = vfxs[i]
			if is_instance_valid(old) and old.bind_mode != "screen" and old.track.is_empty() and old.hit_cfg.is_empty():
				old.dead = true
				old.queue_free()
				vfxs.remove_at(i)
				break
	var v := TimelineVFX.new()
	if str(cfg.get("bind", "world")) == "screen":
		_screen_fx.add_child(v)
	else:
		_actors.add_child(v)
	v.setup(p_td, cfg, caster, self, f_sign)
	vfxs.append(v)


func spawn_callout(world_pos: Vector2, text_s: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text_s
	lbl.position = world_pos + Vector2(-65, -138)
	lbl.z_index = 52
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	_actors.add_child(lbl)
	var tw := lbl.create_tween()
	tw.parallel().tween_property(lbl, "position:y", lbl.position.y - 42.0, 0.95)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.95)
	tw.tween_callback(lbl.queue_free)


func spawn_damage_number(world_pos: Vector2, dmg: float, col: Color = Color(1.0, 0.95, 0.4)) -> void:
	var lbl := Label.new()
	lbl.text = "%d" % int(round(dmg))
	lbl.position = world_pos + Vector2(randf_range(-16, 16), -110)
	lbl.z_index = 50
	lbl.add_theme_font_size_override("font_size", 24 if dmg >= 60 else 17)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	_actors.add_child(lbl)
	var tw := lbl.create_tween()
	tw.parallel().tween_property(lbl, "position:y", lbl.position.y - 44.0, 0.55)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.tween_callback(lbl.queue_free)


func _register_hit(target: TimelineFighter25D, cfg: Dictionary, attacker_facing: float, attacker_data: TimelineData = null) -> bool:
	var src_td := attacker_data if attacker_data != null else td
	var base_dmg := float(cfg.get("dmg", 25.0))
	var dmg := base_dmg
	if target.is_enemy and _combo >= 2 and not bool(cfg.get("no_scale", false)):
		var mv_cost := 0
		if is_instance_valid(player) and not player.current_move.is_empty() and src_td == td:
			mv_cost = int(src_td.get_move(player.current_move).get("power_cost", 0))
		var floor_s := 0.62 if (mv_cost >= 2000) else (0.55 if (mv_cost >= 1000 or base_dmg >= 90.0) else 0.40)
		_combo_scale_now = clampf(1.0 - float(_combo - 1) * 0.032, floor_s, 1.0)
		dmg *= _combo_scale_now
	elif target.is_enemy:
		_combo_scale_now = 1.0
	var armor_dmg_v := float(cfg.get("armor_dmg", -1.0))
	var is_crit := false
	if arena_mode != "free" and target.is_enemy and has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		dmg *= float(gm.damage_multiplier)
		if bool(gm.has_style_dmg_boost) and _style_rank_idx >= 4:
			dmg *= 1.25
		if bool(gm.has_execute_bonus) and target.hp <= target.max_hp * 0.40:
			dmg *= 1.30
		if float(gm.crit_chance) > 0.0 and randf() < float(gm.crit_chance):
			is_crit = true
			dmg *= 1.70
		if float(gm.armor_break_multiplier) > 1.01 and armor_dmg_v >= 0.0:
			armor_dmg_v *= float(gm.armor_break_multiplier)
		elif float(gm.armor_break_multiplier) > 1.01:
			armor_dmg_v = dmg * 1.35 * float(gm.armor_break_multiplier)
	var ok := target.take_hit(
		dmg, attacker_facing,
		float(cfg.get("kb_x", 160.0)), float(cfg.get("launch_y", 0.0)),
		float(cfg.get("stun", 0.35)), float(cfg.get("hitstop", 0.05)),
		armor_dmg_v, bool(cfg.get("unblockable", false))
	)
	if not ok:
		return false
	var res := target.last_hit_result
	var hs := str(cfg.get("snd", ""))
	var sh := float(cfg.get("shake", 0.0))
	var launch_y := float(cfg.get("launch_y", 0.0))
	var blow_dir := Vector2(attacker_facing, clampf(-launch_y / 420.0, -0.68, 0.25))

	if bool(res.get("blocked", false)):
		spawn_callout(target.global_position + Vector2(0, -target.height), "BLOCKED", Color(0.45, 0.88, 1.0))
		spawn_damage_number(target.global_position + Vector2(0, -target.height), maxf(3.0, dmg * 0.12), Color(0.55, 0.88, 1.0))
		_play_td_snd(src_td, hs, 0.65, 1.48)
		target.hitstop_ticks = 3
		if not target.is_enemy and arena_mode != "free" and has_node("/root/GameManager") and bool(get_node("/root/GameManager").has_guard_explosion):
			spawn_callout(target.global_position + Vector2(0, -110), "HỎA BỘC KHIÊN!", Color(1.0, 0.56, 0.22))
			trigger_flash(Color(1.0, 0.48, 0.18, 0.32), 6)
			for ae in enemies:
				if is_instance_valid(ae) and not ae.dead and ae.global_position.distance_to(target.global_position) <= 185.0:
					ae.kb_vel = Vector2(signf(ae.global_position.x - target.global_position.x) * 380.0, 0.0)
					ae.hp = maxf(1.0, ae.hp - 48.0)
					ae.hp_changed.emit(ae.hp, ae.max_hp)
		return true

	# Determine 3-tier hit impact: Light (3-4t, no shake) | Combo Finisher (7-9t, dir shake + mild zoom) | Break/Super (12-18t, dark bg + invert + audio silence beat)
	var atk_mv := ""
	var atk_cost := 0
	if is_instance_valid(player) and src_td == td and target.is_enemy:
		atk_mv = player.current_move
		if not atk_mv.is_empty():
			atk_cost = int(src_td.get_move(atk_mv).get("power_cost", 0))
	var is_super_break := bool(res.get("armor_broken", false)) or base_dmg >= 110.0 or (atk_cost >= 2000 and base_dmg >= 55.0)
	var is_finisher := (not is_super_break) and (base_dmg >= 45.0 or launch_y >= 260.0 or atk_mv in ["combo3", "combo4", "combo5", "launcher"])
	var tier := 3 if is_super_break else (2 if is_finisher else 1)

	if bool(res.get("armor_broken", false)):
		spawn_callout(target.global_position + Vector2(0, -target.height), "ARMOR BREAK!", Color(1.0, 0.78, 0.16))
		if target.is_boss and not target.dead:
			_finisher_prompt_ticks = 90
			_finisher_target = target
			if _finisher_panel != null:
				_finisher_panel.visible = true
		trigger_silence_beat(10)
		trigger_bg_dim(Color(0.0, 0.0, 0.02, 0.72), 24)
		trigger_impact_frame(5)
		trigger_flash(Color(1.0, 0.82, 0.25, 0.34), 8)
		trigger_zoom(1.15, 22)
		trigger_shake_dir(18.0, 16, blow_dir)
		_queue_boom_snd(src_td, hs, 1.12, 0.66)
		target.hitstop_ticks = 16
	elif tier == 3:
		trigger_silence_beat(9)
		trigger_bg_dim(Color(0.0, 0.0, 0.02, 0.68), 20)
		trigger_impact_frame(4)
		trigger_zoom(1.13, 18)
		trigger_shake_dir(maxf(14.0, sh), 13, blow_dir)
		_queue_boom_snd(src_td, hs, 1.08, 0.84)
		target.hitstop_ticks = 14
	elif bool(res.get("counter", false)):
		spawn_callout(target.global_position + Vector2(0, -target.height), "COUNTER!", Color(1.0, 0.35, 0.28))
		trigger_zoom(1.09, 14)
		trigger_shake_dir(maxf(8.5, sh), 9, blow_dir)
		_play_td_snd(src_td, hs, 1.04, 1.12)
		target.hitstop_ticks = 8
	elif tier == 2:
		trigger_zoom(1.07, 12)
		trigger_shake_dir(clampf(maxf(6.5, sh), 6.5, 11.5), 8, blow_dir)
		_play_td_snd(src_td, hs, 0.98, 0.94)
		target.hitstop_ticks = 8 if base_dmg >= 65.0 else 7
	else:
		# Light hit: 3-4t hitstop, small spark, NO camera shake!
		_play_td_snd(src_td, hs, 0.86, 1.02)
		target.hitstop_ticks = 4 if base_dmg >= 28.0 else 3

	if not target.is_enemy:
		# Player got hit by Boss! Style drops sharply!
		add_style_points(-240.0)
		trigger_shake_dir(maxf(7.0, sh), 9 if tier >= 2 else 5, blow_dir)
		spawn_damage_number(target.global_position + Vector2(0, -target.height), dmg, Color(1.0, 0.28, 0.28))
		return true

	# Style points: reward variety / airborne / armor break, penalize single-move spam!
	var s_delta := 28.0
	if not atk_mv.is_empty():
		if _style_recent.size() >= 1 and _style_recent[_style_recent.size() - 1] == atk_mv:
			s_delta = -32.0
		elif _style_recent.has(atk_mv):
			s_delta = 18.0
		else:
			s_delta = 85.0
		_style_recent.append(atk_mv)
		if _style_recent.size() > 3:
			_style_recent.pop_front()
	if target.height > 20.0:
		s_delta += 55.0
	if bool(res.get("armor_broken", false)):
		s_delta += 140.0
	add_style_points(s_delta)

	_combo += 1
	_run_max_combo = maxi(_run_max_combo, _combo)
	var dealt_final := dmg * (1.35 if bool(res.get("counter", false)) else 1.0)
	_combo_dmg_total += dealt_final
	_combo_timer = 2.2
	_combo_lbl.visible = true
	_combo_lbl.text = "%d HIT" % _combo
	_combo_lbl.scale = Vector2(1.26, 1.26)
	if _combo_sub_lbl != null:
		_combo_sub_lbl.visible = true
		_combo_sub_lbl.text = "%d DMG  •  %d%%" % [int(round(_combo_dmg_total)), int(round(_combo_scale_now * 100.0))]
	var sp := str(cfg.get("spark", ""))
	if not sp.is_empty():
		var sc := float(cfg.get("spark_sc", 0.5)) * (0.72 if tier == 1 else (1.05 if tier == 2 else 1.32))
		spawn_vfx(src_td, {
			"anim": sp, "pos": [0.0, -56.0], "scale": [sc, sc],
			"life": 14 if tier == 1 else 18, "blend": "add", "bind": "world", "z": 24,
		}, target, attacker_facing)
	var pg := float(cfg.get("pgain", 0.0))
	pg *= float(STYLE_PWR_MULT[clampi(_style_rank_idx, 0, STYLE_PWR_MULT.size() - 1)])
	if arena_mode != "free" and has_node("/root/GameManager"):
		pg *= float(get_node("/root/GameManager").energy_gain_multiplier)
	if pg > 0.0 and player != null:
		player.gain_power(pg)
	var d_col := Color(1.0, 0.32, 0.22) if is_crit else (Color(1.0, 0.78, 0.22) if bool(res.get("armor_hit", false)) else (Color(0.95, 0.45, 1.0) if tier >= 2 else Color(1.0, 0.92, 0.38)))
	if arena_mode != "free" and player != null and is_instance_valid(player) and has_node("/root/GameManager"):
		var gm2 := get_node("/root/GameManager")
		if float(gm2.leech_percent) > 0.0:
			player.hp = minf(player.max_hp, player.hp + dealt_final * float(gm2.leech_percent))
			player.hp_changed.emit(player.hp, player.max_hp)
		if atk_mv == "launcher" and bool(gm2.has_launcher_bonus) and target.height_vel >= 180.0:
			target.hp = maxf(1.0, target.hp - 45.0)
			target.hp_changed.emit(target.hp, target.max_hp)
			spawn_callout(target.global_position + Vector2(0, -138), "BÃO GIÓ!", Color(0.32, 1.0, 0.72))
	spawn_damage_number(target.global_position + Vector2(0, -target.height), dealt_final, d_col)
	return true


func get_soft_z_target(attacker: TimelineFighter25D, max_x: float, max_z: float) -> float:
	var best_dz := 0.0
	var best_d := 1e9
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var dx: float = (e.global_position.x - attacker.global_position.x) * attacker.facing
		var dz: float = e.global_position.y - attacker.global_position.y
		if dx >= -20.0 and dx <= max_x and absf(dz) <= max_z:
			var d := absf(dx) + absf(dz)
			if d < best_d:
				best_d = d
				best_dz = dz
	return best_dz


func find_grab_target(attacker: TimelineFighter25D, wx: float, lz: float) -> TimelineFighter25D:
	var targets: Array = [player] if attacker.is_enemy else enemies
	var best: TimelineFighter25D = null
	var best_d := 1e9
	for e in targets:
		if not is_instance_valid(e) or e.dead or e == attacker:
			continue
		var dx: float = e.global_position.x - attacker.global_position.x
		var dz: float = absf(e.global_position.y - attacker.global_position.y)
		if dz <= lz and absf(dx) <= wx and e.height <= 125.0:
			var d: float = absf(dx) + dz
			if d < best_d:
				best_d = d
				best = e
	return best


func apply_throw_release(attacker: TimelineFighter25D, target: TimelineFighter25D, cfg: Dictionary) -> bool:
	if not is_instance_valid(target) or target.dead:
		return false
	# Classic MUGEN Throw launches grabbed enemy even if Super Armor > 0!
	var saved_arm: float = target.armor
	target.armor = 0.0
	target.hurt_ticks = 0
	var ok: bool = _register_hit(target, cfg, attacker.facing, attacker.data)
	target.armor = maxf(0.0, saved_arm - float(cfg.get("armor_dmg", 110.0)))
	if target.is_boss and target.armor_changed.get_connections().size() > 0:
		target.armor_changed.emit(target.armor, target.max_armor)
	if ok:
		attacker.hitstop_ticks = maxi(attacker.hitstop_ticks, int(round(float(cfg.get("hitstop", 0.06)) * 60.0)))
		var c_lbl := str(cfg.get("callout", "THROW!"))
		var c_arr: Array = cfg.get("callout_col", [0.55, 0.92, 1.0])
		spawn_callout(target.global_position + Vector2(0, -target.height - 20.0), c_lbl, Color(float(c_arr[0]), float(c_arr[1]), float(c_arr[2])))
	return ok


func check_melee_hit(attacker: TimelineFighter25D, cfg: Dictionary) -> bool:
	var rx := float(cfg.get("rx", 56.0)) * attacker.facing
	var ox := float(cfg.get("ox", 0.0)) * attacker.facing
	var wx := float(cfg.get("wx", 90.0)) * 0.5
	var lz := float(cfg.get("lz", 54.0))
	var hmin := float(cfg.get("hmin", -20.0))
	var hmax := float(cfg.get("hmax", 160.0))
	var cx := attacker.global_position.x + ox + rx
	var cz := attacker.global_position.y
	if _props_layer != null and not attacker.is_enemy:
		_props_layer.damage_crates_in_box(cx, cz, wx + 24.0, lz)
	var targets: Array = [player] if attacker.is_enemy else enemies
	var hit_any := false
	for e in targets:
		if not is_instance_valid(e) or e.dead:
			continue
		if absf(e.global_position.x - cx) <= wx + 24.0 and absf(e.global_position.y - cz) <= lz:
			if e.height >= hmin and e.height <= hmax:
				if _register_hit(e, cfg, attacker.facing, attacker.data):
					attacker.hitstop_ticks = maxi(attacker.hitstop_ticks, int(round(float(cfg.get("hitstop", 0.05)) * 60.0)))
					hit_any = true
	return hit_any


func check_vfx_hit(vfx: TimelineVFX, cfg: Dictionary) -> bool:
	var wx := float(cfg.get("wx", 120.0)) * 0.5
	var lz := float(cfg.get("lz", 90.0))
	var hmin := float(cfg.get("hmin", -40.0))
	var hmax := float(cfg.get("hmax", 240.0))
	var from_enemy: bool = is_instance_valid(vfx.caster) and bool(vfx.caster.is_enemy)
	if _props_layer != null and not from_enemy:
		_props_layer.damage_crates_in_box(vfx.global_position.x, vfx.floor_z, wx + 26.0, lz)
	var targets: Array = [player] if from_enemy else enemies
	var hit_any := false
	for e in targets:
		if not is_instance_valid(e) or e.dead:
			continue
		var dx: float = absf(e.global_position.x - vfx.global_position.x)
		var dz: float = absf(e.global_position.y - vfx.floor_z)
		if dx <= wx + 26.0 and dz <= lz and e.height >= hmin and e.height <= hmax:
			if _register_hit(e, cfg, vfx.facing, vfx.data):
				hit_any = true
	return hit_any


func apply_vortex_pull(vx: float, vz: float, force: float, radius: float, pull_z: float, dt: float, caster) -> void:
	var from_enemy: bool = is_instance_valid(caster) and bool(caster.is_enemy)
	var targets: Array = [player] if from_enemy else enemies
	for e in targets:
		if not is_instance_valid(e) or e.dead or e == caster:
			continue
		var dx: float = vx - e.global_position.x
		var dz: float = vz - e.global_position.y
		if absf(dx) <= radius and absf(dz) <= pull_z:
			e.global_position.x += clampf(dx, -force * dt, force * dt)
			e.global_position.y += clampf(dz, -force * 0.55 * dt, force * 0.55 * dt)
			e.global_position = clamp_floor_pos(e.global_position)


func spawn_enemy_bolt(attacker: TimelineFighter25D, dmg: float = 44.0) -> void:
	if not is_instance_valid(attacker):
		return
	var f_sign: float = attacker.facing
	var start_pos := attacker.global_position + Vector2(f_sign * 34.0, 0.0)
	var bolt := Node2D.new()
	bolt.global_position = start_pos
	bolt.z_index = 24
	_actors.add_child(bolt)
	# Ground lane shadow under airborne projectile
	var sh := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		spts.append(Vector2(cos(a) * 18.0, sin(a) * 6.0))
	sh.polygon = spts
	sh.color = Color(0.25, 0.90, 1.0, 0.35)
	bolt.add_child(sh)
	var orb := Polygon2D.new()
	var opts := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		opts.append(Vector2(cos(a) * 14.0, -52.0 + sin(a) * 14.0))
	orb.polygon = opts
	orb.color = Color(0.32, 0.95, 1.0, 0.96)
	bolt.add_child(orb)
	var hit_done := [false]
	var tw := bolt.create_tween()
	tw.tween_method(func(p: float) -> void:
		if not is_instance_valid(bolt) or bool(hit_done[0]):
			return
		bolt.global_position.x = start_pos.x + f_sign * p * 410.0
		if is_instance_valid(player) and not player.dead:
			if absf(player.global_position.x - bolt.global_position.x) <= 34.0 and absf(player.global_position.y - start_pos.y) <= 34.0 and player.height < 85.0:
				hit_done[0] = true
				_register_hit(player, {"dmg": dmg, "kb_x": 180.0, "launch_y": 0.0, "stun": 0.24, "hitstop": 0.04, "shake": 6.0}, f_sign, attacker.data)
				bolt.queue_free()
	, 0.0, 1.0, 0.95)
	tw.tween_callback(func() -> void:
		if is_instance_valid(bolt):
			bolt.queue_free()
	)


func detonate_bomber(bomber: TimelineFighter25D, dmg: float = 85.0) -> void:
	if not is_instance_valid(bomber):
		return
	var origin := bomber.global_position
	var boom := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a) * 40.0, -34.0 + sin(a) * 32.0))
	boom.polygon = pts
	boom.color = Color(1.0, 0.36, 0.14, 0.92)
	boom.global_position = origin
	boom.z_index = 28
	_actors.add_child(boom)
	var tw := boom.create_tween()
	tw.set_parallel(true)
	tw.tween_property(boom, "scale", Vector2(3.4, 2.2), 0.28)
	tw.tween_property(boom, "modulate:a", 0.0, 0.30)
	tw.chain().tween_callback(boom.queue_free)
	trigger_shake(12.0, 10)
	if _backdrop != null and _backdrop.has_method("add_ground_crater"):
		_backdrop.add_ground_crater(origin, 58.0)
	if is_instance_valid(player) and not player.dead:
		var dx := absf(player.global_position.x - origin.x)
		var dz := absf(player.global_position.y - origin.y)
		if dx <= 135.0 and dz <= 58.0 and player.height < 95.0:
			_register_hit(player, {"dmg": dmg, "kb_x": 300.0, "launch_y": 240.0, "stun": 0.42, "hitstop": 0.08, "shake": 12.0, "unblockable": true}, signf(player.global_position.x - origin.x) if dx > 2.0 else 1.0, bomber.data)


func enemy_strike(attacker: TimelineFighter25D, dmg: float = 65.0) -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		return
	var forward := (player.global_position.x - attacker.global_position.x) * attacker.facing
	var dz := absf(player.global_position.y - attacker.global_position.y)
	if forward >= -30.0 and forward <= 155.0 and dz <= 52.0 and player.height < 90.0:
		_register_hit(player, {
			"dmg": dmg, "kb_x": 240.0, "launch_y": 0.0, "stun": 0.28, "hitstop": 0.055,
			"snd": "", "spark": "", "shake": 9.0,
		}, attacker.facing, attacker.data)


func try_z_vanish(fighter: TimelineFighter25D) -> bool:
	if fighter.is_enemy or fighter.vanish_cd > 0 or fighter.hurt_ticks > 0 or fighter.down_ticks > 0 or fighter.blockstun_ticks > 0:
		return false
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if (e.is_telegraphing and e.ai_telegraph_ticks <= 10) or not e.current_move.is_empty():
			var dist_x := absf(e.global_position.x - fighter.global_position.x)
			var dist_z := absf(e.global_position.y - fighter.global_position.y)
			if dist_x <= 240.0 and dist_z <= 95.0:
				var is_perfect: bool = (e.is_telegraphing and e.ai_telegraph_ticks <= 4) or (not e.current_move.is_empty() and e.move_tick >= 4 and e.move_tick <= 12)
				fighter.global_position = clamp_floor_pos(e.global_position + Vector2(-e.facing * 92.0, 0.0))
				fighter.facing = e.facing
				fighter.invuln_ticks = 30
				fighter.afterimage_ticks = 28 if is_perfect else 22
				fighter.gain_power(350.0 if is_perfect else 250.0)
				_run_vanishes += 1
				if is_perfect:
					_slowmo_ticks = 36
					fighter.perfect_counter_ticks = 120
					trigger_bg_dim(Color(0.05, 0.24, 0.52, 0.54), 48)
					trigger_impact_frame(2)
					trigger_flash(Color(0.55, 0.90, 1.0, 0.52), 8)
					flash_hint("NÉ HOÀN HẢO! BẤM [J] PHẢN CÔNG!")
				else:
					_slowmo_ticks = 16
					trigger_flash(Color(0.85, 0.96, 1.0, 0.48), 6)
					flash_hint("Z-VANISH! +250 NĂNG LƯỢNG")
				if not fighter.data.vanish_snd.is_empty():
					fighter.play_snd(fighter.data.vanish_snd, 0.95)
				fighter.vanish_cd = 90
				return true
	return false


func flash_hint(msg: String) -> void:
	if _sky_ticks > 0:
		return
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = 1.45


func trigger_impact_frame(ticks: int = 3) -> void:
	if ticks <= 0:
		return
	_impact_ticks = maxi(_impact_ticks, ticks)
	if _impact_rect != null:
		_impact_rect.visible = true
		_impact_mat.set_shader_parameter("invert", 1.0 if (ticks >= 3) else 0.0)
		_impact_mat.set_shader_parameter("strength", 0.92)


func trigger_silence_beat(ticks: int = 10) -> void:
	if _silence_ticks <= 0:
		_bus_saved_db = AudioServer.get_bus_volume_db(0)
	_silence_ticks = maxi(_silence_ticks, ticks)
	AudioServer.set_bus_volume_db(0, -48.0)


func _queue_boom_snd(src_td: TimelineData, key: String, vol: float, pitch: float) -> void:
	_boom_td = src_td
	_boom_key = key
	_boom_vol = vol
	_boom_pitch = pitch


func _exit_tree() -> void:
	if _silence_ticks > 0:
		_silence_ticks = 0
		AudioServer.set_bus_volume_db(0, _bus_saved_db)


func trigger_shake(amp: float, ticks: int) -> void:
	trigger_shake_dir(amp, ticks, Vector2.ZERO)


func trigger_shake_dir(amp: float, ticks: int, dir: Vector2) -> void:
	if amp >= _shake_amp:
		_shake_max_ticks = maxi(1, ticks)
	else:
		_shake_max_ticks = maxi(_shake_max_ticks, ticks)
	_shake_amp = maxf(_shake_amp, amp)
	_shake_ticks = maxi(_shake_ticks, ticks)
	_shake_dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.ZERO


func trigger_superpause(p_owner, ticks: int) -> void:
	_superpause_owner = p_owner
	_superpause_ticks = maxi(_superpause_ticks, ticks)
	trigger_impact_frame(3)


func trigger_bg_dim(col: Color, ticks: int) -> void:
	_bg_dim.color = col
	_bg_dim_ticks = maxi(_bg_dim_ticks, ticks)


func trigger_flash(col: Color, ticks: int) -> void:
	_flash_rect.color = col
	_flash_ticks = maxi(_flash_ticks, ticks)


func trigger_zoom(sc: float, ticks: int) -> void:
	_zoom_target = clampf(sc, 0.82, 1.28)
	_zoom_ticks = maxi(_zoom_ticks, ticks)


func trigger_cutin(owner_fighter, ev: Dictionary) -> void:
	if _cutin_node == null or owner_fighter == null or owner_fighter.data == null:
		return
	var sk := str(ev.get("sprite", ""))
	_cutin_tex = owner_fighter.data.get_texture(sk) if not sk.is_empty() else null
	_cutin_title = str(ev.get("title", "")).to_upper()
	_cutin_sub = str(ev.get("subtitle", "")).to_upper()
	var ca: Array = ev.get("color", [0.22, 0.72, 1.0, 1.0])
	_cutin_col = Color(float(ca[0]), float(ca[1]), float(ca[2]), float(ca[3]))
	var ba: Array = ev.get("bg_color", [0.01, 0.02, 0.08, 0.72])
	_cutin_bg = Color(float(ba[0]), float(ba[1]), float(ba[2]), float(ba[3]))
	_cutin_total = maxi(8, int(ev.get("ticks", 26)))
	_cutin_ticks = _cutin_total
	_cutin_side = 1.0 if float(owner_fighter.facing) >= 0.0 else -1.0
	_cutin_speedlines = bool(ev.get("speedlines", true))
	_cutin_full_cover = bool(ev.get("full_cover", false))
	_cutin_node.visible = true
	_cutin_node.queue_redraw()


func trigger_sky_cutscene(owner_fighter, ev: Dictionary) -> void:
	if _cutin_node == null or owner_fighter == null or owner_fighter.data == null:
		return
	_sky_owner_td = owner_fighter.data
	var bg_act := _sky_owner_td.get_action(str(ev.get("bg_anim", "")))
	_sky_bg_frames = bg_act.get("frames", [])
	_sky_bg_idx = 0
	_sky_bg_t = 0
	var hero_act := _sky_owner_td.get_action(str(ev.get("hero_anim", "")))
	_sky_hero_frames = hero_act.get("frames", [])
	_sky_hero_idx = 0
	_sky_hero_t = 0
	_sky_hero_scale = float(ev.get("hero_scale", 2.15))
	_sky_hero_fill = float(ev.get("hero_fill", 0.0))
	var sh_arr: Array = ev.get("hero_shift", [0.0, 0.0])
	_sky_hero_shift = Vector2(float(sh_arr[0]), float(sh_arr[1]))
	var ta: Array = ev.get("bg_tint", [1.0, 1.0, 1.0, 1.0])
	_sky_tint = Color(float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3]))
	var ca: Array = ev.get("color", [1.0, 0.25, 0.2, 1.0])
	_sky_col = Color(float(ca[0]), float(ca[1]), float(ca[2]), float(ca[3]))
	_sky_title = str(ev.get("title", "")).to_upper()
	_sky_sub = str(ev.get("subtitle", "")).to_upper()
	_sky_total = maxi(10, int(ev.get("ticks", 44)))
	_sky_ticks = _sky_total
	_sky_facing = 1.0 if float(owner_fighter.facing) >= 0.0 else -1.0
	if _toast_lbl != null:
		_toast_lbl.visible = false
	_cutin_node.visible = true
	_cutin_node.queue_redraw()


func _step_anim_arr(frs: Array, idx: int, tick: int) -> Vector2i:
	if frs.is_empty():
		return Vector2i(0, 0)
	var d := maxi(1, int(frs[idx].get("d", 1)))
	tick += 1
	if tick >= d:
		tick = 0
		idx = (idx + 1) % frs.size()
	return Vector2i(idx, tick)


func _draw_sky_cutscene(vs: Vector2) -> void:
	if _sky_ticks <= 0 or _sky_owner_td == null:
		return
	var elapsed := _sky_total - _sky_ticks
	var p_in := clampf(float(elapsed) / 4.0, 0.0, 1.0)
	var p_out := clampf(float(_sky_ticks) / 4.0, 0.0, 1.0)
	var alpha := minf(p_in, p_out)
	# 1. Full-screen opaque sky backdrop (completely cuts away from arena floor!)
	_cutin_node.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.08 * _sky_tint.r, 0.01 * _sky_tint.g, 0.02 * _sky_tint.b, alpha))
	if not _sky_bg_frames.is_empty():
		var bf: Dictionary = _sky_bg_frames[clampi(_sky_bg_idx, 0, _sky_bg_frames.size() - 1)]
		var btex := _sky_owner_td.get_texture(str(bf.get("k", "")))
		if btex != null:
			_cutin_node.draw_texture_rect(btex, Rect2(Vector2.ZERO, vs), false, Color(_sky_tint.r, _sky_tint.g, _sky_tint.b, alpha))
	# 2. Hero soaring high in the sky pumping colossal fist! (Falls back to crisp 9000,* portrait!)
	if not _sky_hero_frames.is_empty():
		var hf: Dictionary = _sky_hero_frames[clampi(_sky_hero_idx, 0, _sky_hero_frames.size() - 1)]
		var hk := str(hf.get("k", ""))
		var htex := _sky_owner_td.get_texture(hk)
		if htex != null:
			var tsz := htex.get_size()
			var max_dim := maxf(tsz.x, tsz.y)
			var fit_sc := _sky_hero_scale
			if _sky_hero_fill > 0.0:
				fit_sc = (vs.y * _sky_hero_fill) / maxf(1.0, max_dim)
			else:
				fit_sc = minf(_sky_hero_scale, (vs.y * 0.78) / maxf(1.0, max_dim))
				if max_dim < 180.0:
					fit_sc = _sky_hero_scale
			var dw := tsz.x * fit_sc
			var dh := tsz.y * fit_sc
			var bob := sin(float(elapsed) * 0.35) * 9.0
			var cx := vs.x * 0.50 + _sky_hero_shift.x * _sky_facing
			var cy := vs.y * 0.42 + bob + _sky_hero_shift.y
			# Mirror in place via canvas transform (negative Rect2.size.x shifts origin in Godot 4)
			var hflip := -1.0 if bool(hf.get("fh", false)) else 1.0
			var eff_f := _sky_facing * hflip
			_cutin_node.draw_set_transform(Vector2(cx, cy), 0.0, Vector2(eff_f, 1.0))
			_cutin_node.draw_texture_rect(htex, Rect2(Vector2(-dw * 0.5, -dh * 0.5), Vector2(dw, dh)), false, Color(1.0, 1.0, 1.0, alpha))
			_cutin_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var ptex := _get_portrait_tex(_sky_owner_td)
		if ptex != null:
			var ptsz := ptex.get_size()
			var sc_p := (vs.y * 0.74) / maxf(1.0, ptsz.y)
			var dw_p := ptsz.x * sc_p
			var dh_p := ptsz.y * sc_p
			var slide_p := (1.0 - p_in) * 140.0 * _sky_facing
			var bob_p := sin(float(elapsed) * 0.25) * 8.0
			_cutin_node.draw_texture_rect(ptex, Rect2(Vector2(vs.x * 0.50 - dw_p * 0.5 + slide_p, vs.y * 0.41 - dh_p * 0.5 + bob_p), Vector2(dw_p, dh_p)), false, Color(1.0, 1.0, 1.0, alpha))
	# 3. Cinema letterbox framing + raised slanted title banner (zero overlap with Boss HP bar!)
	var top_bar_h := 54.0
	var bot_bar_h := 114.0
	_cutin_node.draw_rect(Rect2(Vector2.ZERO, Vector2(vs.x, top_bar_h)), Color(0.02, 0.01, 0.04, 0.72 * alpha))
	_cutin_node.draw_rect(Rect2(Vector2(0.0, vs.y - bot_bar_h), Vector2(vs.x, bot_bar_h)), Color(0.02, 0.01, 0.04, 0.84 * alpha))
	_cutin_node.draw_line(Vector2(0.0, top_bar_h), Vector2(vs.x, top_bar_h), Color(_sky_col.r, _sky_col.g, _sky_col.b, 0.65 * alpha), 2.5)
	if not _sky_title.is_empty():
		var fnt := ThemeDB.fallback_font
		var b_top := vs.y - bot_bar_h - 86.0
		var b_bot := vs.y - bot_bar_h - 4.0
		var strip := PackedVector2Array([
			Vector2(-20.0, b_top + 8.0),
			Vector2(vs.x + 20.0, b_top - 4.0),
			Vector2(vs.x + 20.0, b_bot - 4.0),
			Vector2(-20.0, b_bot + 8.0),
		])
		_cutin_node.draw_colored_polygon(strip, Color(0.03, 0.02, 0.06, 0.84 * alpha))
		_cutin_node.draw_line(Vector2(-20.0, b_top + 8.0), Vector2(vs.x + 20.0, b_top - 4.0), Color(_sky_col.r, _sky_col.g, _sky_col.b, 0.92 * alpha), 3.5)
		_cutin_node.draw_line(Vector2(-20.0, b_bot + 8.0), Vector2(vs.x + 20.0, b_bot - 4.0), Color(_sky_col.r, _sky_col.g, _sky_col.b, 0.92 * alpha), 3.5)
		var ty := b_bot - 14.0
		if not _sky_sub.is_empty():
			_cutin_node.draw_string_outline(fnt, Vector2(0, ty - 40.0), _sky_sub, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 18, 5, Color(0, 0, 0, 0.96 * alpha))
			_cutin_node.draw_string(fnt, Vector2(0, ty - 40.0), _sky_sub, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 18, Color(_sky_col.r, _sky_col.g, _sky_col.b, alpha))
		_cutin_node.draw_string_outline(fnt, Vector2(0, ty), _sky_title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 42, 10, Color(0, 0, 0, 0.96 * alpha))
		_cutin_node.draw_string_outline(fnt, Vector2(0, ty), _sky_title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 42, 5, Color(_sky_col.r, _sky_col.g, _sky_col.b, 0.96 * alpha))
		_cutin_node.draw_string(fnt, Vector2(0, ty), _sky_title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 42, Color(1.0, 1.0, 1.0, alpha))


func _draw_cutin() -> void:
	if _cutin_node == null:
		return
	var vs := _cutin_node.size
	if vs.x < 10.0 or vs.y < 10.0:
		vs = Vector2(1152.0, 648.0)
	if _sky_ticks > 0:
		_draw_sky_cutscene(vs)
		return
	if _cutin_ticks <= 0:
		return
	var elapsed := _cutin_total - _cutin_ticks
	var p_in := clampf(float(elapsed) / 5.0, 0.0, 1.0)
	var ease_in := 1.0 - pow(1.0 - p_in, 3.0)
	var p_out := clampf(float(_cutin_ticks) / 5.0, 0.0, 1.0)
	var alpha := minf(ease_in, p_out)
	var slide_t := (1.0 - ease_in) * -1.0 + (1.0 - p_out) * 1.0

	# 1. Dramatic dimmed arena cutscene wash
	_cutin_node.draw_rect(Rect2(Vector2.ZERO, vs), Color(_cutin_bg.r, _cutin_bg.g, _cutin_bg.b, _cutin_bg.a * alpha))

	# 2. Slanted cinematic ribbon band across mid-screen
	var cy := vs.y * 0.48
	var half_h := vs.y * (0.27 if _cutin_full_cover else 0.19) * (0.45 + 0.55 * alpha)
	var skew := vs.y * 0.055 * _cutin_side
	var band := PackedVector2Array([
		Vector2(-40.0, cy - half_h - skew),
		Vector2(vs.x + 40.0, cy - half_h + skew),
		Vector2(vs.x + 40.0, cy + half_h + skew),
		Vector2(-40.0, cy + half_h - skew),
	])
	_cutin_node.draw_colored_polygon(band, Color(0.02, 0.03, 0.06, 0.90 * alpha))

	# Accent gradient wash inside band
	var wash := PackedVector2Array([
		Vector2(-40.0, cy - half_h * 0.72 - skew),
		Vector2(vs.x + 40.0, cy - half_h * 0.72 + skew),
		Vector2(vs.x + 40.0, cy + half_h * 0.72 + skew),
		Vector2(-40.0, cy + half_h * 0.72 - skew),
	])
	_cutin_node.draw_colored_polygon(wash, Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, 0.24 * alpha))

	# 3. Animated anime horizontal speedlines sweeping through the band
	if _cutin_speedlines:
		for i in 22:
			var frac := float(i) / 21.0
			var ly := lerpf(cy - half_h * 0.88, cy + half_h * 0.88, frac)
			var spd := 38.0 + float((i * 19) % 55)
			var seg_w := 140.0 + float((i * 47) % 290)
			var start_x := fmod(float(elapsed) * spd * _cutin_side + float(i * 173), vs.x + seg_w * 2.0) - seg_w
			var sl_col := Color(1.0, 1.0, 1.0, (0.34 if i % 4 == 0 else 0.16) * alpha)
			if i % 3 == 0:
				sl_col = Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, 0.50 * alpha)
			var dy_edge := (start_x / vs.x - 0.5) * skew * 2.0
			_cutin_node.draw_line(
				Vector2(start_x, ly + dy_edge),
				Vector2(start_x + seg_w * _cutin_side, ly + dy_edge + (seg_w / vs.x) * skew * 2.0 * _cutin_side),
				sl_col,
				4.5 if i % 5 == 0 else 2.2
			)

	# 4. Crisp neon + white cinematic rails
	var rail_top_l := Vector2(-40.0, cy - half_h - skew)
	var rail_top_r := Vector2(vs.x + 40.0, cy - half_h + skew)
	var rail_bot_l := Vector2(-40.0, cy + half_h - skew)
	var rail_bot_r := Vector2(vs.x + 40.0, cy + half_h + skew)
	_cutin_node.draw_line(rail_top_l, rail_top_r, Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, 0.95 * alpha), 9.0)
	_cutin_node.draw_line(rail_bot_l, rail_bot_r, Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, 0.95 * alpha), 9.0)
	_cutin_node.draw_line(rail_top_l + Vector2(0, 6), rail_top_r + Vector2(0, 6), Color(1, 1, 1, 0.85 * alpha), 2.5)
	_cutin_node.draw_line(rail_bot_l - Vector2(0, 6), rail_bot_r - Vector2(0, 6), Color(1, 1, 1, 0.85 * alpha), 2.5)

	# 5. Real MUGEN anime portrait sliding heroically across the band!
	if _cutin_tex != null:
		var tsz := _cutin_tex.get_size()
		if tsz.x > 0.0 and tsz.y > 0.0:
			var target_h := half_h * (2.22 if not _cutin_full_cover else 2.05)
			var is_wide := (tsz.x / tsz.y) > 1.85
			var sc := (vs.x * 0.72 / tsz.x) if is_wide else (target_h / tsz.y)
			if is_wide:
				sc = minf(sc, half_h * 2.15 / tsz.y)
			var dw := tsz.x * sc
			var dh := tsz.y * sc
			var base_cx := vs.x * (0.26 if _cutin_side >= 0.0 else 0.74)
			if is_wide:
				base_cx = vs.x * 0.50
			var drift := float(elapsed - _cutin_total / 2) * 1.15 * _cutin_side
			var px := base_cx - dw * 0.5 + slide_t * 360.0 * _cutin_side + drift
			var py := cy - dh * 0.52
			var rect := Rect2(Vector2(px, py), Vector2(dw, dh))
			# Bright outer rim silhouette glow
			_cutin_node.draw_texture_rect(_cutin_tex, Rect2(rect.position + Vector2(8.0 * _cutin_side, 2.0), rect.size), false, Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, 0.55 * alpha))
			_cutin_node.draw_texture_rect(_cutin_tex, rect, false, Color(1.0, 1.0, 1.0, alpha))

	# 6. Bold anime skill caption sliding opposite portrait (clear separation from portrait!)
	if not _cutin_title.is_empty():
		var fnt := ThemeDB.fallback_font
		var tx := vs.x * (0.54 if _cutin_side >= 0.0 else 0.07) - slide_t * 220.0 * _cutin_side
		var ty := cy + half_h * 0.14
		var is_wide_p := (_cutin_tex != null and _cutin_tex.get_size().x / maxf(1.0, _cutin_tex.get_size().y) > 1.85)
		if is_wide_p:
			tx = vs.x * 0.08 - slide_t * 180.0 * _cutin_side
			ty = cy + half_h * 0.72
		if not _cutin_sub.is_empty():
			_cutin_node.draw_string_outline(fnt, Vector2(tx, ty - 46.0), _cutin_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, 0.94 * alpha))
			_cutin_node.draw_string(fnt, Vector2(tx, ty - 46.0), _cutin_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, alpha))
		_cutin_node.draw_string_outline(fnt, Vector2(tx, ty), _cutin_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 12, Color(0, 0, 0, 0.96 * alpha))
		_cutin_node.draw_string_outline(fnt, Vector2(tx, ty), _cutin_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 6, Color(_cutin_col.r, _cutin_col.g, _cutin_col.b, 0.96 * alpha))
		_cutin_node.draw_string(fnt, Vector2(tx, ty), _cutin_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1.0, 1.0, 1.0, alpha))


func _process(delta: float) -> void:
	_accum += minf(delta, 0.05)
	while _accum >= TimelineFighter25D.TICK_SEC:
		_accum -= TimelineFighter25D.TICK_SEC
		step_60hz(TimelineFighter25D.TICK_SEC)


func _apply_pushboxes(dt: float) -> void:
	if not is_instance_valid(player) or player.dead:
		return
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if absf(player.global_position.y - e.global_position.y) < 34.0 and absf(player.height - e.height) < 60.0:
			var dx: float = player.global_position.x - e.global_position.x
			var adx: float = absf(dx)
			if adx < 52.0:
				var push: float = (52.0 - adx) * 8.0 * dt
				var sgn: float = -1.0 if dx < 0.0 else 1.0
				player.global_position = clamp_floor_pos(player.global_position + Vector2(sgn * push, 0.0))
				e.global_position = clamp_floor_pos(e.global_position - Vector2(sgn * push, 0.0))


func step_60hz(dt: float) -> void:
	if player == null or td == null:
		return

	if _result_active or _orb_active:
		return

	if _intro_active:
		if _vs_ticks > 0:
			_vs_ticks -= 1
			if _vs_lbl != null:
				_vs_lbl.scale = _vs_lbl.scale.lerp(Vector2.ONE, 0.22)
			if _vs_ticks == 0:
				if _vs_overlay != null:
					_vs_overlay.visible = false
				_intro_active = false
				if has_node("/root/AudioManager"):
					get_node("/root/AudioManager").play_announcer("fight")
				flash_hint("FIGHT!")
		return

	if arena_mode != "free":
		_run_time += dt
		if _timer_lbl != null:
			var secs := int(_run_time)
			_timer_lbl.text = "%02d:%02d" % [secs / 60, secs % 60]

	# Delayed Arcade damage drain ghost bars (player & boss)
	if _hp_ghost != null:
		_hp_ghost_pct = lerpf(_hp_ghost_pct, _hp_pct_now, 0.08) if _hp_ghost_pct > _hp_pct_now else _hp_pct_now
		_hp_ghost.size.x = 300.0 * clampf(_hp_ghost_pct, 0.0, 1.0)
	if _boss_hp_ghost != null:
		_boss_hp_ghost_pct = lerpf(_boss_hp_ghost_pct, _boss_hp_pct, 0.08) if _boss_hp_ghost_pct > _boss_hp_pct else _boss_hp_pct
		_boss_hp_ghost.size.x = 576.0 * clampf(_boss_hp_ghost_pct, 0.0, 1.0)

	if _assist_cd > 0.0:
		_assist_cd = maxf(0.0, _assist_cd - dt)
	if _dash_bolt_cd > 0:
		_dash_bolt_cd -= 1

	# Armor Break [O] finisher window countdown & climax payoff
	if _finisher_prompt_ticks > 0:
		if not is_instance_valid(_finisher_target) or _finisher_target.dead or _finisher_target.guard_broken_ticks <= 0:
			_finisher_prompt_ticks = 0
			_finisher_target = null
			if _finisher_panel != null:
				_finisher_panel.visible = false
		else:
			_finisher_prompt_ticks -= 1
			if _finisher_bar != null:
				_finisher_bar.size.x = 290.0 * (float(_finisher_prompt_ticks) / 90.0)
			if _finisher_prompt_ticks == 0 and _finisher_panel != null:
				_finisher_panel.visible = false
				_finisher_target = null
	if _finisher_execute_ticks > 0:
		_finisher_execute_ticks -= 1
		if _finisher_execute_ticks == 0 and is_instance_valid(_finisher_target) and not _finisher_target.dead:
			var ft := _finisher_target
			_finisher_target = null
			ft.armor = 0.0
			_register_hit(ft, {
				"dmg": 340.0, "kb_x": 380.0, "launch_y": 540.0,
				"stun": 0.9, "hitstop": 0.25, "unblockable": true, "no_scale": true,
				"spark": _find_spark(td), "spark_sc": 1.35, "shake": 20.0,
			}, player.facing if is_instance_valid(player) else 1.0, td)
			if _backdrop != null and _backdrop.has_method("add_ground_crater"):
				_backdrop.add_ground_crater(ft.global_position, 78.0)
	if _assist_lbl != null:
		if _assist_cd <= 0.0:
			_assist_lbl.text = "[V] Hỗ trợ: SẴN SÀNG"
			_assist_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
		else:
			_assist_lbl.text = "[V] Hỗ trợ: %.1fs" % _assist_cd
			_assist_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.88))

	if _pending_result_ticks > 0:
		_pending_result_ticks -= 1
		if _pending_result_ticks == 0:
			_show_result_panel(_pending_result_win)
			return

	if _silence_ticks > 0:
		_silence_ticks -= 1
		if _silence_ticks == 0:
			AudioServer.set_bus_volume_db(0, _bus_saved_db)
			if _boom_td != null and not _boom_key.is_empty():
				_play_td_snd(_boom_td, _boom_key, _boom_vol, _boom_pitch)
				_boom_td = null
				_boom_key = ""

	if _slowmo_ticks > 0:
		_slowmo_ticks -= 1
		_slowmo_div = (_slowmo_div + 1) % (4 if _ko_ticks > 0 else 3)
		if _slowmo_div != 0:
			return

	var inp := get_move_input()
	if _superpause_ticks > 0:
		_superpause_ticks -= 1
		if is_instance_valid(_superpause_owner):
			_superpause_owner.step_tick(dt, Vector2.ZERO)
	else:
		player.step_tick(dt, inp)
		for i in range(_assists.size() - 1, -1, -1):
			var a = _assists[i]
			if not is_instance_valid(a) or a.dead:
				_assists.remove_at(i)
			else:
				a.step_tick(dt, Vector2.ZERO)
		for i in range(enemies.size() - 1, -1, -1):
			var e = enemies[i]
			if not is_instance_valid(e) or e.dead:
				enemies.remove_at(i)
			else:
				e.step_tick(dt, Vector2.ZERO)
		_apply_pushboxes(dt)

	for i in range(vfxs.size() - 1, -1, -1):
		var v = vfxs[i]
		if not is_instance_valid(v) or v.dead:
			vfxs.remove_at(i)
		else:
			v.step_tick(dt)

	if enemies.is_empty() and _pending_result_ticks <= 0 and not _result_active:
		if _wave_clear_cd > 0:
			_wave_clear_cd -= 1
			if _wave_clear_cd == 0:
				if arena_mode == "free":
					_spawn_wave(_wave + 1)
					flash_hint("%s %d!" % ["BOSS" if duel_mode else "ĐỢT", _wave])
				elif arena_mode == "dungeon" and run_stage < 2:
					_open_orb_picker()
				else:
					_show_result_panel(true)
		else:
			_wave_clear_cd = 70

	if _ko_ticks > 0:
		_ko_ticks -= 1
		if _ko_lbl != null:
			_ko_lbl.scale = _ko_lbl.scale.lerp(Vector2.ONE, 0.14)
		if _ko_ticks == 0 and _ko_lbl != null:
			_ko_lbl.visible = false

	if _combo_timer > 0.0:
		_combo_timer -= dt
		_combo_lbl.scale = _combo_lbl.scale.lerp(Vector2.ONE, 0.22)
		if _combo_timer <= 0.0:
			_combo = 0
			_combo_dmg_total = 0.0
			_combo_scale_now = 1.0
			_combo_lbl.visible = false
			if _combo_sub_lbl != null:
				_combo_sub_lbl.visible = false

	# Gentle Style Rank decay when idle
	if _style_idle_ticks > 0:
		_style_idle_ticks -= 1
	elif _style_pts > 0.0:
		_style_pts = maxf(0.0, _style_pts - 0.38)
		_refresh_style_hud()

	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0:
			_toast_lbl.visible = false

	if _impact_ticks > 0:
		_impact_ticks -= 1
		if _impact_mat != null:
			_impact_mat.set_shader_parameter("invert", 1.0 if (_impact_ticks % 2 == 1) else 0.0)
		if _impact_ticks == 0 and _impact_rect != null:
			_impact_rect.visible = false
			_impact_mat.set_shader_parameter("strength", 0.0)

	if _bg_dim_ticks > 0:
		_bg_dim_ticks -= 1
	elif _bg_dim.color.a > 0.0:
		_bg_dim.color.a = maxf(0.0, _bg_dim.color.a - 0.06)

	if _flash_ticks > 0:
		_flash_ticks -= 1
	elif _flash_rect.color.a > 0.0:
		_flash_rect.color.a = maxf(0.0, _flash_rect.color.a - 0.14)

	if _cutin_ticks > 0:
		_cutin_ticks -= 1
		if _cutin_node != null:
			_cutin_node.queue_redraw()
			if _cutin_ticks == 0 and _sky_ticks == 0:
				_cutin_node.visible = false
				_cutin_tex = null

	if _sky_ticks > 0:
		_sky_ticks -= 1
		var bs := _step_anim_arr(_sky_bg_frames, _sky_bg_idx, _sky_bg_t)
		_sky_bg_idx = bs.x; _sky_bg_t = bs.y
		var hs := _step_anim_arr(_sky_hero_frames, _sky_hero_idx, _sky_hero_t)
		_sky_hero_idx = hs.x; _sky_hero_t = hs.y
		if _cutin_node != null:
			_cutin_node.queue_redraw()
			if _sky_ticks == 0 and _cutin_ticks == 0:
				_cutin_node.visible = false
				_sky_owner_td = null

	if _props_layer != null:
		_props_layer.step_pickups(dt, player)
	if _hazards_layer != null:
		_hazards_layer.step_hazards()

	if _go_ticks > 0:
		_go_ticks -= 1
		if _go_lbl != null:
			_go_lbl.visible = ((_go_ticks % 16) < 10)
			if _go_ticks == 0:
				_go_lbl.visible = false

	# Dynamic MUGEN Duel Camera (tracks midpoint + zooms in close; scrolls across 2120px dungeon!)
	var zone_cx := (_zone_min_x + _zone_max_x) * 0.5
	var cam_tgt := Vector2(clampf(player.global_position.x, _zone_min_x + 360.0, _zone_max_x - 360.0) if arena_mode == "dungeon" else clampf(player.global_position.x * 0.22, -110.0, 110.0), 10.0)
	var desired_zoom := _zoom_target
	if duel_mode and is_instance_valid(active_boss) and not active_boss.dead:
		var mid_x := (player.global_position.x + active_boss.global_position.x) * 0.5
		var dist_x := absf(player.global_position.x - active_boss.global_position.x)
		cam_tgt = Vector2(clampf(mid_x, zone_cx - 165.0, zone_cx + 165.0) if arena_mode == "dungeon" else clampf(mid_x * 0.55, -165.0, 165.0), 10.0)
		if _zoom_ticks <= 0:
			desired_zoom = clampf(remap(dist_x, 120.0, 720.0, 1.22, 0.96), 0.96, 1.22)
	if _zoom_ticks > 0:
		_zoom_ticks -= 1
	else:
		_zoom_target = lerpf(_zoom_target, desired_zoom, 0.08)
	_cam.zoom = _cam.zoom.lerp(Vector2(_zoom_target if _zoom_ticks > 0 else desired_zoom, _zoom_target if _zoom_ticks > 0 else desired_zoom), 0.14)
	_cam.position = _cam.position.lerp(cam_tgt, 0.12)

	# Directional camera shake along the blow vector with smooth decay!
	if _shake_ticks > 0:
		_shake_ticks -= 1
		var decay := clampf(float(_shake_ticks + 1) / float(maxi(1, _shake_max_ticks)), 0.22, 1.0)
		var amp_now := _shake_amp * decay
		var sign_k := 1.0 if (_shake_ticks % 2 == 0) else -1.0
		if _shake_dir.length_squared() > 0.01:
			_cam.offset = _shake_dir * amp_now * sign_k + Vector2(randf_range(-2.2, 2.2), randf_range(-2.2, 2.2)) * decay
		else:
			_cam.offset = Vector2(randf_range(-amp_now, amp_now), randf_range(-amp_now, amp_now))
		if _shake_ticks == 0:
			_shake_amp = 0.0
			_shake_max_ticks = 1
			_shake_dir = Vector2.ZERO
	else:
		_cam.offset = Vector2.ZERO
	_screen_fx.global_position = _cam.position


func _get_portrait_tex(src_td: TimelineData) -> Texture2D:
	if src_td == null:
		return null
	if _portrait_cache.has(src_td.slug):
		return _portrait_cache[src_td.slug]
	var out_tex: Texture2D = null
	for k in ["9000,5", "9000,2", "9000,3", "9000,6", "9000,1", "9000,0"]:
		if src_td.sprites.has(k):
			var tex := src_td.get_texture(k)
			if tex != null:
				var tw := tex.get_width()
				var th := tex.get_height()
				if th > 0 and float(tw) / float(th) > 2.1:
					var cw := mini(tw, int(round(float(th) * 1.75)))
					var cx := int(round(float(tw - cw) * 0.52))
					var raw_im := tex.get_image()
					if raw_im != null and not raw_im.is_empty():
						var crop := raw_im.get_region(Rect2i(cx, 0, cw, th))
						crop.convert(Image.FORMAT_RGBA8)
						_strip_outer_white(crop)
						out_tex = ImageTexture.create_from_image(crop)
					else:
						var at := AtlasTexture.new()
						at.atlas = tex
						at.region = Rect2(float(cx), 0.0, float(cw), float(th))
						out_tex = at
				else:
					out_tex = tex
				break
	_portrait_cache[src_td.slug] = out_tex
	return out_tex


func _strip_outer_white(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	if w <= 2 or h <= 2:
		return
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue: Array[Vector2i] = []
	for x in w:
		queue.append(Vector2i(x, 0))
		queue.append(Vector2i(x, h - 1))
	for y in h:
		queue.append(Vector2i(0, y))
		queue.append(Vector2i(w - 1, y))
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var idx := p.y * w + p.x
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var c := im.get_pixel(p.x, p.y)
		if c.a < 0.05 or (c.r > 0.88 and c.g > 0.88 and c.b > 0.88):
			im.set_pixel(p.x, p.y, Color(c.r, c.g, c.b, 0.0))
			queue.append(Vector2i(p.x + 1, p.y))
			queue.append(Vector2i(p.x - 1, p.y))
			queue.append(Vector2i(p.x, p.y + 1))
			queue.append(Vector2i(p.x, p.y - 1))


func _run_boss_intro(btd: TimelineData) -> void:
	if _dialogue_ui == null:
		return
	_impact_ticks = 0
	if _impact_rect != null:
		_impact_rect.visible = false
		_impact_mat.set_shader_parameter("strength", 0.0)
	_intro_active = true
	var p_tex := _get_portrait_tex(td)
	var b_tex := _get_portrait_tex(btd)
	if _dialogue_ui.left_portrait != null and p_tex != null:
		_dialogue_ui.left_portrait.texture = p_tex
	if _dialogue_ui.right_portrait != null and b_tex != null:
		_dialogue_ui.right_portrait.texture = b_tex
	var lines: Array[Dictionary] = [
		{
			"speaker_name": td.char_name.to_upper(),
			"universe_tag": td.universe.to_upper(),
			"portrait_texture": p_tex,
			"side": "left",
			"text_line": "Không ngờ lại đụng độ %s tại Khe Nứt Đa Vũ Trụ!" % btd.char_name,
		},
		{
			"speaker_name": btd.char_name.to_upper(),
			"universe_tag": btd.universe.to_upper(),
			"portrait_texture": b_tex,
			"side": "right",
			"text_line": "Tới đây đi! Hãy xem ai mới là kẻ mạnh nhất! [SPACE: Tiếp | ESC: Bỏ qua]",
		},
	]
	_dialogue_ui.play_dialogue(lines)


func _on_dialogue_finished() -> void:
	if _vs_overlay != null and _vs_lbl != null and is_instance_valid(active_boss):
		_vs_lbl.text = "%s   VS   %s" % [td.char_name.to_upper(), active_boss.data.char_name.to_upper()]
		_vs_lbl.pivot_offset = _vs_lbl.size * 0.5
		_vs_lbl.scale = Vector2(1.32, 1.32)
		_vs_overlay.visible = true
		_vs_ticks = 64
		trigger_flash(Color(1.0, 0.9, 0.5, 0.22), 6)
		trigger_shake(8.0, 10)
	else:
		_intro_active = false


func _open_orb_picker() -> void:
	if _orb_picker == null or not has_node("/root/GameManager"):
		run_stage += 1
		_spawn_wave(run_stage + 1)
		return
	_orb_active = true
	var gm := get_node("/root/GameManager")
	var orbs: Array[SoulOrbData] = gm.get_random_orbs(3)
	_orb_picker.show_choices(orbs)


func _on_orb_picked(orb: SoulOrbData) -> void:
	_orb_active = false
	if _orb_picker != null:
		_orb_picker.visible = false
	get_tree().paused = false
	if has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		gm.apply_soul_orb(orb, null)
		if orb.effect_type == SoulOrbData.EffectType.MAX_HP_UP and is_instance_valid(player):
			var bonus := player.max_hp * orb.value
			player.max_hp += bonus
			player.hp += bonus
			player.hp_changed.emit(player.hp, player.max_hp)
			spawn_callout(player.global_position + Vector2(0, -110), "+%d MÁU TỐI ĐA!" % int(round(bonus)), Color(0.36, 0.96, 0.62))
		if float(gm.pending_heal_percent) > 0.0 and is_instance_valid(player):
			var heal_pct: float = float(gm.pending_heal_percent)
			player.hp = minf(player.max_hp, player.hp + player.max_hp * heal_pct)
			player.hp_changed.emit(player.hp, player.max_hp)
			gm.pending_heal_percent = 0.0
			spawn_callout(player.global_position + Vector2(0, -110), "+%d%% MÁU!" % int(round(heal_pct * 100.0)), Color(0.35, 1.0, 0.5))
	_refresh_run_buffs_label()
	run_stage += 1
	_spawn_wave(run_stage + 1)
	if run_stage < 2:
		flash_hint("PHÒNG QUÁI %d/2 — %s!" % [run_stage + 1, orb.title.to_upper()])


func _refresh_run_buffs_label() -> void:
	if _run_buffs_lbl == null:
		return
	if arena_mode != "dungeon" or not has_node("/root/GameManager"):
		_run_buffs_lbl.visible = false
		return
	var gm := get_node("/root/GameManager")
	var parts: Array[String] = []
	if float(gm.damage_multiplier) > 1.01:
		parts.append("DMG +%.0f%%" % ((float(gm.damage_multiplier) - 1.0) * 100.0))
	if float(gm.energy_gain_multiplier) > 1.01:
		parts.append("Năng lượng +%.0f%%" % ((float(gm.energy_gain_multiplier) - 1.0) * 100.0))
	if float(gm.attack_speed_multiplier) > 1.01:
		parts.append("Tốc đánh +%.0f%%" % ((float(gm.attack_speed_multiplier) - 1.0) * 100.0))
	if bool(gm.has_combo3_shockwave):
		parts.append("Sóng Xung Kích")
	if bool(gm.has_dash_lightning):
		parts.append("Lôi Bộ")
	if float(gm.leech_percent) > 0.0:
		parts.append("Hút Máu")
	if float(gm.crit_chance) > 0.0:
		parts.append("Chí Mạng %.0f%%" % (float(gm.crit_chance) * 100.0))
	if bool(gm.has_guard_explosion):
		parts.append("Hỏa Bộc Khiên")
	if bool(gm.has_style_dmg_boost):
		parts.append("Đỉnh Cao Phong Cách")
	_run_buffs_lbl.visible = not parts.is_empty()
	_run_buffs_lbl.text = "Ngọc Hồn: " + " | ".join(parts)


func _on_player_defeated(_f: TimelineFighter25D) -> void:
	if arena_mode == "free" or _result_active or _pending_result_ticks > 0:
		return
	_slowmo_ticks = 48
	trigger_impact_frame(4)
	trigger_flash(Color(1.0, 0.15, 0.18, 0.65), 14)
	_pending_result_win = false
	_pending_result_ticks = 58


func _compute_rank() -> String:
	var hp_pct := (player.hp / maxf(1.0, player.max_hp)) if is_instance_valid(player) else 0.0
	var score := 0
	if _run_time <= 45.0: score += 2
	elif _run_time <= 85.0: score += 1
	if _run_max_combo >= 12: score += 2
	elif _run_max_combo >= 6: score += 1
	if _run_vanishes >= 2: score += 1
	if hp_pct >= 0.70: score += 2
	elif hp_pct >= 0.40: score += 1
	if score >= 5: return "S"
	if score >= 3: return "A"
	if score >= 2: return "B"
	return "C"


func _show_result_panel(victory: bool) -> void:
	if _result_active or _result_panel == null:
		return
	_result_active = true
	_slowmo_ticks = 0
	_ko_ticks = 0
	if _ko_lbl != null:
		_ko_lbl.visible = false
	_result_panel.visible = true
	var hp_pct := int(round((player.hp / maxf(1.0, player.max_hp)) * 100.0)) if is_instance_valid(player) else 0
	if victory:
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_announcer("victory")
		var rank := _compute_rank()
		var base_ess := 120 if rank == "S" else (90 if rank == "A" else (70 if rank == "B" else 50))
		var ess_mult: float = float(get_node("/root/GameManager").essence_multiplier) if has_node("/root/GameManager") else 1.0
		var essence := int(round(float(base_ess) * (1.5 if run_diff == 2 else 1.0) * ess_mult))
		var slot := clampi(_boss_slot_active, 0, CANONICAL_NAMES.size() - 1)
		var boss_save_name: String = CANONICAL_NAMES[slot]
		if has_node("/root/SaveManager") and run_diff != 0:
			get_node("/root/SaveManager").record_boss_defeat(boss_save_name, rank, essence)
		_result_title_lbl.text = "CHIẾN THẮNG!  HẠNG %s" % rank
		_result_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
		_result_info_lbl.text = "Hạ gục: %s\nThời gian: %.1fs   |   Combo cao nhất: %d HIT\nZ-Vanish: %d   |   Máu còn lại: %d%%\nTinh Hoa nhận được: +%d" % [
			boss_save_name, _run_time, _run_max_combo, _run_vanishes, hp_pct, (essence if run_diff != 0 else 0)
		]
	else:
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").play_announcer("defeat")
		_result_title_lbl.text = "THẤT BẠI"
		_result_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.3))
		var stage_txt := ("Phòng Quái %d/2" % (run_stage + 1)) if (arena_mode == "dungeon" and run_stage < 2) else "Phòng Boss"
		_result_info_lbl.text = "Dừng chân tại: %s\nThời gian: %.1fs   |   Combo cao nhất: %d HIT\nZ-Vanish: %d" % [
			stage_txt, _run_time, _run_max_combo, _run_vanishes
		]


func _summon_assist() -> void:
	if _assist_cd > 0.0 or _intro_active or _result_active or _orb_active or player == null or not is_instance_valid(player) or player.dead:
		return
	var ally_slot := (active_idx + 1) % roster_data.size()
	var atd: TimelineData = roster_data[ally_slot]
	if atd == null:
		return
	var ally := TimelineFighter25D.new()
	ally.is_assist = true
	ally._assist_life = 72
	ally.position = clamp_floor_pos(player.global_position + Vector2(-player.facing * 52.0, -24.0))
	var target_pos := get_nearest_enemy_pos(player)
	ally.facing = 1.0 if target_pos.x >= ally.position.x else -1.0
	_actors.add_child(ally)
	ally.setup(atd, self, false, Color(0.84, 0.96, 1.0, 1.0))
	var sig_mv := ""
	for cand in [str(atd.bindings.get("L", "")), str(atd.bindings.get("U", "")), "combo3", "combo1"]:
		if not cand.is_empty() and atd.moves.has(cand):
			sig_mv = cand
			break
	if not sig_mv.is_empty():
		ally.start_move(sig_mv)
	_assists.append(ally)
	_assist_cd = ASSIST_COOLDOWN
	trigger_flash(Color(0.45, 0.88, 1.0, 0.28), 6)
	spawn_callout(ally.global_position + Vector2(0, -110), "HỖ TRỢ: %s!" % atd.char_name.to_upper(), Color(0.45, 0.92, 1.0))


func _retry_run() -> void:
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").start_unified_run(arena_mode, run_boss_idx, run_diff)
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")


func _return_to_hub() -> void:
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").arena_mode = "free"
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", "res://scenes/MultiverseHub.tscn")


func _toggle_bgm_mute() -> void:
	if has_node("/root/AudioManager"):
		var muted: bool = get_node("/root/AudioManager").toggle_bgm_mute()
		if _mute_btn != null:
			_mute_btn.text = "[N] Nhạc: TẮT" if muted else "[N] Nhạc: BẬT"


func add_style_points(delta_pts: float) -> void:
	_style_pts = clampf(_style_pts + delta_pts, 0.0, 1150.0)
	if delta_pts > 0.0:
		_style_idle_ticks = 90
	_refresh_style_hud()


func _refresh_style_hud() -> void:
	var new_idx := 0
	for i in STYLE_THRESH.size():
		if _style_pts >= float(STYLE_THRESH[i]):
			new_idx = i
	_style_rank_idx = new_idx
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").set_style_intensity(float(_style_rank_idx) / 6.0)
	var active := _style_pts > 1.0
	if _style_lbl != null:
		_style_lbl.visible = active
		_style_lbl.text = str(STYLE_RANKS[_style_rank_idx])
		_style_lbl.add_theme_color_override("font_color", STYLE_COLS[_style_rank_idx])
	if _style_word_lbl != null:
		_style_word_lbl.visible = active
		_style_word_lbl.text = str(STYLE_WORDS[_style_rank_idx])
		_style_word_lbl.add_theme_color_override("font_color", STYLE_COLS[_style_rank_idx])
	if _style_fill != null:
		_style_fill.get_parent().visible = active
		var lo := float(STYLE_THRESH[_style_rank_idx])
		var hi := float(STYLE_THRESH[_style_rank_idx + 1]) if _style_rank_idx + 1 < STYLE_THRESH.size() else 1150.0
		var frac := clampf((_style_pts - lo) / maxf(1.0, hi - lo), 0.0, 1.0)
		_style_fill.size.x = 124.0 * frac
		_style_fill.color = STYLE_COLS[_style_rank_idx]


func trigger_break_finisher() -> void:
	if _finisher_prompt_ticks <= 0 or not is_instance_valid(_finisher_target) or _finisher_target.dead or player == null:
		return
	_finisher_prompt_ticks = 0
	if _finisher_panel != null:
		_finisher_panel.visible = false
	var ev := {
		"bg_anim": "", "hero_anim": "", "ticks": 46,
		"bg_tint": [0.35, 0.20, 0.85, 1.0],
		"color": [0.32, 0.86, 1.0, 1.0],
		"title": "HOLLOW EXECUTION!", "subtitle": "ARMOR BREAK FINISHER",
	}
	match td.slug:
		"gojo":
			ev["bg_tint"] = [0.28, 0.16, 0.72, 1.0]
			ev["color"] = [0.76, 0.36, 1.0, 1.0]
			ev["title"] = "HOLLOW PURPLE FINISHER!"
			ev["subtitle"] = "UNLIMITED VOID • EXECUTION"
		"boruto":
			ev["bg_tint"] = [0.08, 0.44, 0.78, 1.0]
			ev["color"] = [0.28, 0.94, 1.0, 1.0]
			ev["title"] = "UZUHIKO FINISHER!"
			ev["subtitle"] = "KARMA • PLANETARY EXECUTION"
		"yuno":
			ev["bg_tint"] = [0.08, 0.56, 0.36, 1.0]
			ev["color"] = [0.32, 1.0, 0.62, 1.0]
			ev["title"] = "SPIRIT STORM FINISHER!"
			ev["subtitle"] = "SAINT STAGE • EXECUTION"
		"luffy":
			ev["bg_anim"] = "73008" if td.actions.has("73008") else ""
			ev["hero_anim"] = "bajrang_sky_hero" if td.actions.has("bajrang_sky_hero") else ""
			ev["hero_fill"] = 0.94
			ev["bg_tint"] = [0.95, 0.72, 0.54, 1.0]
			ev["color"] = [1.0, 0.84, 0.24, 1.0]
			ev["title"] = "BAJRANG FINISHER!"
			ev["subtitle"] = "GEAR 5 • DRUMS OF LIBERATION"
	trigger_silence_beat(12)
	trigger_sky_cutscene(player, ev)
	trigger_superpause(player, 42)
	add_style_points(220.0)
	_finisher_execute_ticks = 42


func trigger_perfect_counter(attacker: TimelineFighter25D) -> void:
	if not is_instance_valid(attacker):
		return
	var target: TimelineFighter25D = null
	var best_d := 1e9
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			var d: float = e.global_position.distance_to(attacker.global_position)
			if d < best_d:
				best_d = d
				target = e
	attacker.start_move("launcher" if attacker.data.moves.has("launcher") else "combo3")
	attacker.afterimage_ticks = 18
	if is_instance_valid(target) and best_d <= 240.0:
		attacker.facing = 1.0 if target.global_position.x >= attacker.global_position.x else -1.0
		attacker.global_position = clamp_floor_pos(target.global_position + Vector2(-attacker.facing * 64.0, 0.0))
		spawn_callout(target.global_position + Vector2(0, -118), "PHẢN CÔNG!", Color(0.45, 0.95, 1.0))
		add_style_points(140.0)
		var pc_dmg := 95.0
		if arena_mode != "free" and has_node("/root/GameManager") and bool(get_node("/root/GameManager").has_vanish_counter_boost):
			pc_dmg *= 1.45
		_register_hit(target, {
			"dmg": pc_dmg, "kb_x": 120.0, "launch_y": 490.0,
			"stun": 0.65, "hitstop": 0.14, "armor_dmg": 140.0,
			"spark": _find_spark(attacker.data), "spark_sc": 0.85, "shake": 11.0,
		}, attacker.facing, attacker.data)
		# Crisp rising cyan-white crescent slash
		var sl := Line2D.new()
		sl.width = 14.0
		sl.default_color = Color(0.48, 0.95, 1.0, 0.96)
		for i in 12:
			var a := lerpf(-0.9, 1.35, float(i) / 11.0)
			sl.add_point(Vector2(cos(a) * 68.0 * attacker.facing, -58.0 - sin(a) * 86.0))
		sl.global_position = attacker.global_position
		sl.z_index = 28
		_actors.add_child(sl)
		var tw := sl.create_tween()
		tw.tween_property(sl, "modulate:a", 0.0, 0.34)
		tw.tween_callback(sl.queue_free)
	trigger_flash(Color(0.45, 0.92, 1.0, 0.32), 6)


func trigger_dash_lightning(origin: Vector2, f_sign: float) -> void:
	# Soul Orb Mutation: "Lôi Bộ" — electric burst at dash takeoff (3s cooldown to prevent spam).
	if _dash_bolt_cd > 0:
		return
	_dash_bolt_cd = 180
	var burst := Node2D.new()
	burst.global_position = origin
	burst.z_index = 22
	_actors.add_child(burst)
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a) * 28.0, sin(a) * 12.0))
	ring.polygon = pts
	ring.color = Color(0.75, 0.45, 1.0, 0.82)
	burst.add_child(ring)
	for bi in 4:
		var bolt := Line2D.new()
		bolt.width = 4.5
		bolt.default_color = Color(0.92, 0.78, 1.0, 0.95)
		var ang := float(bi) * PI * 0.5 + 0.35
		var end_p := Vector2(cos(ang) * 95.0, sin(ang) * 42.0 - 48.0)
		bolt.add_point(Vector2(0, -10))
		bolt.add_point(end_p * 0.45 + Vector2(randf_range(-16, 16), -26.0))
		bolt.add_point(end_p)
		burst.add_child(bolt)
	var tw := burst.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(4.8, 3.8), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(burst, "modulate:a", 0.0, 0.36)
	tw.chain().tween_callback(burst.queue_free)
	spawn_callout(origin + Vector2(0, -106), "LÔI BỘ!", Color(0.82, 0.55, 1.0))
	trigger_shake(6.0, 6)
	for e in enemies:
		if is_instance_valid(e) and not e.dead and e.global_position.distance_to(origin) <= 145.0:
			_register_hit(e, {"dmg": 55.0, "kb_x": 180.0, "launch_y": 140.0, "stun": 0.28, "hitstop": 0.04, "shake": 5.0}, f_sign, td)


func trigger_combo_shockwave(attacker: TimelineFighter25D) -> void:
	# Soul Orb Mutation: "Sóng xung kích" — forward cyan-gold energy wave on Combo 3+/Launcher!
	if not is_instance_valid(attacker):
		return
	var f_sign: float = attacker.facing
	var start_pos := attacker.global_position + Vector2(f_sign * 42.0, 0.0)
	var wave := Node2D.new()
	wave.global_position = start_pos
	wave.z_index = 26
	_actors.add_child(wave)
	var arc := Line2D.new()
	arc.width = 11.0
	arc.default_color = Color(0.32, 0.94, 1.0, 0.95)
	for i in 11:
		var t := (float(i) / 10.0) * 2.0 - 1.0
		arc.add_point(Vector2(-absf(t) * 26.0 * f_sign, -54.0 + t * 52.0))
	wave.add_child(arc)
	var core := Line2D.new()
	core.width = 4.5
	core.default_color = Color(1.0, 1.0, 1.0, 0.98)
	core.points = arc.points
	wave.add_child(core)
	var hit_ids: Dictionary = {}
	var tw := wave.create_tween()
	tw.tween_method(func(p: float) -> void:
		if not is_instance_valid(wave):
			return
		wave.global_position.x = start_pos.x + f_sign * p * 270.0
		wave.modulate.a = clampf(1.0 - p * 0.65, 0.0, 1.0)
		wave.scale = Vector2(1.0 + p * 0.45, 1.0 + p * 0.45)
		for e in enemies:
			if is_instance_valid(e) and not e.dead and not hit_ids.has(e.get_instance_id()):
				if absf(e.global_position.x - wave.global_position.x) <= 58.0 and absf(e.global_position.y - start_pos.y) <= 68.0:
					hit_ids[e.get_instance_id()] = true
					_register_hit(e, {"dmg": 62.0, "kb_x": 240.0, "launch_y": 160.0, "stun": 0.30, "hitstop": 0.04, "shake": 6.0}, f_sign, td)
	, 0.0, 1.0, 0.48)
	tw.tween_callback(wave.queue_free)
	spawn_callout(start_pos + Vector2(0, -112), "SÓNG XUNG KÍCH!", Color(0.35, 0.95, 1.0))

extends Node2D
## Authentic 60 Hz MUGEN 1.1 Arena (v7 — Pure Character-Folder Buttons ONLY!).
## NO invented buttons (no T, V, G, H, Q, F, C, B, N!).
## Uses ONLY the 7 real JUS MUGEN buttons from each character's .cmd file:
##   Directions: WASD / Arrow Keys (FF/BB double-tap dash, ↓↑ Super Jump, ↓→ / ↓← motions!)
##   Buttons:    J=a  |  K=b  |  L=c  |  U=x  |  I=y  |  O=z  |  P=s (Start/Charge, ↓+P Transform!)
##   System:     [1][2][3][4] Change Fighter  |  [TAB] Show/Hide Full .cmd Move List  |  [R] Reset  |  [ESC] Hub

const BG_GOLD := preload("res://assets/backgrounds/domain_gold.png")
const BG_ICE := preload("res://assets/backgrounds/domain_ice.png")

const PACKS := [
	{"slug": "gojo", "label": "Gojo Satoru", "json": "res://assets/mugen/gojo/gojo_mugen.json"},
	{"slug": "boruto", "label": "Boruto Uzumaki", "json": "res://assets/mugen/boruto/boruto_mugen.json"},
	{"slug": "yuno", "label": "Yuno Royal Knight", "json": "res://assets/mugen/yuno/yuno_mugen.json"},
	{"slug": "luffy", "label": "Luffy God Sun OP", "json": "res://assets/mugen/luffy/luffy_mugen.json"},
]

var _loaded_packs: Dictionary = {}
var mdata: MugenData = null
var mugen_input: MugenInput = MugenInput.new()
var player: MugenFighter = null
var dummy: MugenFighter = null
var helpers: Array = []
var explods: Array = []

var _accum: float = 0.0
var _shake_ticks: int = 0
var _shake_ampl: float = 0.0
var _superpause_ticks: int = 0
var _superpause_owner: MugenFighter = null
var _superpause_movetime: int = 0
var _bgpalfx_rect: ColorRect = null
var _bgpalfx_ticks: int = 0
var _allpalfx_rect: ColorRect = null
var _allpalfx_ticks: int = 0
var _target_zoom: float = 1.0
var _combo: int = 0
var _combo_reset_ticks: int = 0
var _combo_cursors: Dictionary = {}
var _last_cmd_echo: String = "(chưa bấm)"

var _cam: Camera2D = null
var _sky: Sprite2D = null
var _floor_rect: ColorRect = null
var _rim: ColorRect = null
var _gojo_backdrop: Node2D = null
var _hud_info: Label = null
var _cmd_bar_label: Label = null
var _cmd_panel: PanelContainer = null
var _cmd_full_label: Label = null
var _combo_label: Label = null
var _power_bar: ProgressBar = null
var _hp_bar: ProgressBar = null
var _enemy_hp_bar: ProgressBar = null
var _p1_name_label: Label = null
var _p2_name_label: Label = null
var _timer_label: Label = null
var _round_ticks: int = 99 * 60
var _ai_cooldown_ticks: int = 24
var _ai_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_ai_rng.randomize()
	_sky = Sprite2D.new()
	_sky.texture = BG_ICE
	_sky.z_index = -30
	_fit_sky(BG_ICE)
	_sky.position = Vector2(0, -120)
	add_child(_sky)

	_floor_rect = ColorRect.new()
	_floor_rect.position = Vector2(-1200, 130)
	_floor_rect.size = Vector2(2400, 900)
	_floor_rect.color = Color(0.05, 0.07, 0.13, 0.92)
	_floor_rect.z_index = -10
	add_child(_floor_rect)

	_rim = ColorRect.new()
	_rim.position = Vector2(-1200, 128)
	_rim.size = Vector2(2400, 3)
	_rim.color = Color(0.28, 0.84, 1.0, 0.8)
	_rim.z_index = -9
	add_child(_rim)

	_gojo_backdrop = load("res://scripts/mugen/MugenRooftopBackdrop.gd").new()
	_gojo_backdrop.visible = false
	add_child(_gojo_backdrop)

	_bgpalfx_rect = ColorRect.new()
	_bgpalfx_rect.position = Vector2(-1200, -800)
	_bgpalfx_rect.size = Vector2(2400, 1800)
	_bgpalfx_rect.color = Color(0, 0, 0, 0)
	_bgpalfx_rect.z_index = -2
	add_child(_bgpalfx_rect)

	_allpalfx_rect = ColorRect.new()
	_allpalfx_rect.position = Vector2(-1200, -800)
	_allpalfx_rect.size = Vector2(2400, 1800)
	_allpalfx_rect.color = Color(0, 0, 0, 0)
	_allpalfx_rect.z_index = 60
	add_child(_allpalfx_rect)

	_cam = Camera2D.new()
	_cam.position = Vector2(0, -10)
	add_child(_cam)

	_build_hud()
	_load_fighter("gojo")


func _fit_sky(tex: Texture2D) -> void:
	if _sky == null or tex == null:
		return
	_sky.texture = tex
	var ts := tex.get_size()
	if ts.x > 0 and ts.y > 0:
		var s := maxf(1440.0 / ts.x, 840.0 / ts.y)
		_sky.scale = Vector2(s, s)


func _get_pack(slug: String, path: String) -> MugenData:
	if _loaded_packs.has(slug):
		return _loaded_packs[slug]
	if not FileAccess.file_exists(ProjectSettings.globalize_path(path)):
		return null
	var md := MugenData.new()
	if md.load_json(path):
		_loaded_packs[slug] = md
		return md
	return null


func _load_fighter(slug: String) -> void:
	var cfg := {}
	for p in PACKS:
		if p["slug"] == slug:
			cfg = p
			break
	if cfg.is_empty():
		return
	var md := _get_pack(slug, str(cfg["json"]))
	if md == null:
		return
	mdata = md
	mugen_input.reset()
	_combo_cursors.clear()
	_clear_entities()
	var use_rooftop := slug == "gojo"
	_gojo_backdrop.visible = use_rooftop
	_sky.visible = not use_rooftop
	_floor_rect.visible = not use_rooftop
	_rim.visible = not use_rooftop
	if not use_rooftop:
		_fit_sky(BG_GOLD if slug == "luffy" else BG_ICE)

	var idle_sd := str(mdata.moves.get("idle", "0"))
	player = MugenFighter.new()
	player.position = Vector2(-140, 130)
	add_child(player)
	player.init_fighter(mdata, self, idle_sd, false, Vector2.ONE, 1.0)
	player.hit_dealt.connect(_on_hit)

	dummy = MugenFighter.new()
	dummy.position = Vector2(140, 130)
	dummy.modulate = Color(0.86, 0.89, 0.96)
	add_child(dummy)
	dummy.init_fighter(mdata, self, idle_sd, false, Vector2.ONE, -1.0)

	player.opponent_ref = dummy
	dummy.opponent_ref = player
	_round_ticks = 99 * 60
	_refresh_cmd_hud()


func _clear_entities() -> void:
	_superpause_ticks = 0
	_superpause_movetime = 0
	_superpause_owner = null
	_bgpalfx_ticks = 0
	_allpalfx_ticks = 0
	_shake_ticks = 0
	_target_zoom = 1.0
	if _bgpalfx_rect: _bgpalfx_rect.color = Color(0, 0, 0, 0)
	if _allpalfx_rect: _allpalfx_rect.color = Color(0, 0, 0, 0)
	if _cam:
		_cam.offset = Vector2.ZERO
		_cam.zoom = Vector2.ONE
	for h in helpers:
		if is_instance_valid(h): h.queue_free()
	helpers.clear()
	for ex in explods:
		if is_instance_valid(ex): ex.queue_free()
	explods.clear()
	if is_instance_valid(player): player.queue_free()
	if is_instance_valid(dummy): dummy.queue_free()


func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)

	var bar := HBoxContainer.new()
	bar.position = Vector2(20, 14)
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	for p in PACKS:
		var btn := Button.new()
		btn.text = p["label"]
		btn.focus_mode = Control.FOCUS_NONE
		var sl := str(p["slug"])
		btn.pressed.connect(func() -> void: _load_fighter(sl))
		bar.add_child(btn)
	var cmd_btn := Button.new()
	cmd_btn.text = "Lệnh .cmd [TAB]"
	cmd_btn.focus_mode = Control.FOCUS_NONE
	cmd_btn.pressed.connect(func() -> void:
		if _cmd_panel: _cmd_panel.visible = not _cmd_panel.visible
	)
	bar.add_child(cmd_btn)
	bar.visible = false

	_p1_name_label = Label.new()
	_p1_name_label.position = Vector2(20.0, 12.0)
	_p1_name_label.add_theme_font_size_override("font_size", 16)
	_p1_name_label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	_p1_name_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07))
	_p1_name_label.add_theme_constant_override("outline_size", 4)
	root.add_child(_p1_name_label)

	_p2_name_label = Label.new()
	_p2_name_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_p2_name_label.offset_left = -360.0
	_p2_name_label.offset_right = -20.0
	_p2_name_label.offset_top = 12.0
	_p2_name_label.offset_bottom = 36.0
	_p2_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_p2_name_label.add_theme_font_size_override("font_size", 16)
	_p2_name_label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	_p2_name_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07))
	_p2_name_label.add_theme_constant_override("outline_size", 4)
	root.add_child(_p2_name_label)

	_timer_label = Label.new()
	_timer_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_timer_label.offset_left = 0.0
	_timer_label.offset_right = 0.0
	_timer_label.offset_top = 8.0
	_timer_label.offset_bottom = 38.0
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 26)
	_timer_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.76))
	_timer_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07))
	_timer_label.add_theme_constant_override("outline_size", 6)
	root.add_child(_timer_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(20, 38)
	_hp_bar.size = Vector2(420, 24)
	_hp_bar.custom_minimum_size = Vector2(420, 24)
	_hp_bar.max_value = 1250.0
	_hp_bar.value = 1250.0
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.08, 0.1, 0.15, 0.92)))
	_hp_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.35, 0.89, 0.43, 1.0)))
	root.add_child(_hp_bar)

	_enemy_hp_bar = ProgressBar.new()
	_enemy_hp_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_enemy_hp_bar.offset_left = -440.0
	_enemy_hp_bar.offset_right = -20.0
	_enemy_hp_bar.offset_top = 38.0
	_enemy_hp_bar.offset_bottom = 62.0
	_enemy_hp_bar.custom_minimum_size = Vector2(420, 24)
	_enemy_hp_bar.max_value = 1250.0
	_enemy_hp_bar.value = 1250.0
	_enemy_hp_bar.show_percentage = false
	_enemy_hp_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	_enemy_hp_bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.08, 0.1, 0.15, 0.92)))
	_enemy_hp_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.89, 0.3, 0.35, 1.0)))
	root.add_child(_enemy_hp_bar)

	_power_bar = ProgressBar.new()
	_power_bar.position = Vector2(20, 68)
	_power_bar.size = Vector2(300, 12)
	_power_bar.custom_minimum_size = Vector2(300, 12)
	_power_bar.max_value = 3000.0
	_power_bar.value = 3000.0
	_power_bar.modulate = Color(0.3, 0.88, 1.0)
	_power_bar.show_percentage = false
	root.add_child(_power_bar)

	var ml_bg := ColorRect.new()
	ml_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ml_bg.offset_left = 14.0
	ml_bg.offset_right = -14.0
	ml_bg.offset_top = 106.0
	ml_bg.offset_bottom = 144.0
	ml_bg.color = Color(0.02, 0.04, 0.09, 0.62)
	ml_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ml_bg.visible = false
	root.add_child(ml_bg)

	_cmd_bar_label = Label.new()
	_cmd_bar_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cmd_bar_label.offset_left = 20.0
	_cmd_bar_label.offset_right = -20.0
	_cmd_bar_label.offset_top = 110.0
	_cmd_bar_label.offset_bottom = 142.0
	_cmd_bar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cmd_bar_label.add_theme_font_size_override("font_size", 13)
	_cmd_bar_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.72))
	_cmd_bar_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_cmd_bar_label.add_theme_constant_override("outline_size", 4)
	_cmd_bar_label.visible = false
	root.add_child(_cmd_bar_label)

	# Full .cmd Command List Overlay (toggled by [TAB] or button, clipped & scrollable)
	_cmd_panel = PanelContainer.new()
	_cmd_panel.position = Vector2(20, 152)
	_cmd_panel.size = Vector2(450, 420)
	_cmd_panel.custom_minimum_size = Vector2(450, 420)
	_cmd_panel.clip_contents = true
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.03, 0.05, 0.11, 0.9)
	pstyle.set_border_width_all(1)
	pstyle.border_color = Color(0.3, 0.72, 1.0, 0.5)
	pstyle.set_content_margin_all(8)
	_cmd_panel.add_theme_stylebox_override("panel", pstyle)
	_cmd_panel.visible = false
	root.add_child(_cmd_panel)
	var cmd_scroll := ScrollContainer.new()
	cmd_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cmd_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmd_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cmd_panel.add_child(cmd_scroll)
	_cmd_full_label = Label.new()
	_cmd_full_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmd_full_label.add_theme_font_size_override("font_size", 12)
	_cmd_full_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	cmd_scroll.add_child(_cmd_full_label)

	_combo_label = Label.new()
	_combo_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_label.offset_left = -250.0
	_combo_label.offset_right = -24.0
	_combo_label.offset_top = 165.0
	_combo_label.offset_bottom = 240.0
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label.add_theme_font_size_override("font_size", 48)
	_combo_label.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	_combo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_label.add_theme_constant_override("outline_size", 8)
	_combo_label.visible = false
	root.add_child(_combo_label)

	_hud_info = Label.new()
	_hud_info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hud_info.offset_left = 20.0
	_hud_info.offset_right = -20.0
	_hud_info.offset_top = -40.0
	_hud_info.offset_bottom = -8.0
	_hud_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_info.add_theme_font_size_override("font_size", 13)
	_hud_info.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_hud_info.visible = false
	root.add_child(_hud_info)


func _make_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.set_content_margin_all(0)
	return style


func _refresh_cmd_hud() -> void:
	if mdata == null:
		return
	_p1_name_label.text = mdata.name.to_upper()
	_p2_name_label.text = "CHALLENGER  •  " + mdata.name.to_upper()
	_cmd_bar_label.text = "%s (%s) — %d Spr | %d WAV | %d Act | %d SD  •  CHỈ DÙNG 7 NÚT MUGEN GỐC:  J=a   K=b   L=c   U=x   I=y   O=z   P=s   |   WASD / Mũi tên   |   [TAB] Xem lệnh .cmd gốc" % [
		mdata.name.to_upper(), mdata.universe, mdata.sprites.size(), mdata.sounds.size(),
		mdata.actions.size(), mdata.statedefs.size()
	]
	var lines: Array[String] = ["=== LỆNH .CMD GỐC: %s ===" % mdata.name.to_upper()]
	for r in mdata.cmd_rules:
		var raw_c := str(r.get("cmd", ""))
		var pretty := mugen_input.format_cmd_vn(raw_c)
		lines.append("%-12s  (%-10s)  →  %s  [SD %s]" % [pretty, raw_c, str(r.get("label", "")), str(r.get("sd", ""))])
	_cmd_full_label.text = "\n".join(lines)


func _on_hit(_dmg: float, _combo_hit: bool) -> void:
	_combo += 1
	_combo_reset_ticks = 90
	_combo_label.visible = true
	_combo_label.text = "%d HIT" % _combo


func count_explods_by_id(eid: int) -> int:
	var n := 0
	for ex in explods:
		if is_instance_valid(ex) and not ex._dead and ex.explod_id == eid:
			n += 1
	return n


func remove_explods_by_id(eid: int, owner_node: Node2D = null) -> void:
	for i in range(explods.size() - 1, -1, -1):
		var ex = explods[i]
		if not is_instance_valid(ex) or ex._dead:
			explods.remove_at(i)
			continue
		var match_id: bool = (eid < 0) or (ex.explod_id == eid)
		var match_owner: bool = (eid >= 0) or (owner_node == null) or (ex.owner_fighter == owner_node)
		if match_id and match_owner:
			ex._dead = true
			ex.queue_free()
			explods.remove_at(i)


func remove_explods_by_owner(owner_node: Node2D) -> void:
	for i in range(explods.size() - 1, -1, -1):
		var ex = explods[i]
		if not is_instance_valid(ex) or ex._dead:
			explods.remove_at(i)
			continue
		if ex.owner_fighter == owner_node:
			ex._dead = true
			ex.queue_free()
			explods.remove_at(i)


func modify_explods_by_id(eid: int, cfg: Dictionary, f_sign: float) -> void:
	for ex in explods:
		if is_instance_valid(ex) and not ex._dead and ex.explod_id == eid:
			ex.apply_modify(cfg, f_sign)


func count_helpers_by_id(hid: int) -> int:
	var n := 0
	for h in helpers:
		if is_instance_valid(h) and not h._dead and h.helper_id == hid:
			n += 1
	return n


func find_helper_by_id(hid: int) -> MugenFighter:
	for h in helpers:
		if is_instance_valid(h) and not h._dead and h.helper_id == hid:
			return h
	return null


func spawn_explod(md: MugenData, cfg: Dictionary, src: MugenFighter, opp: MugenFighter, f_sign: float) -> void:
	for i in range(explods.size() - 1, -1, -1):
		var e_chk = explods[i]
		if not is_instance_valid(e_chk) or e_chk._dead:
			explods.remove_at(i)
	while explods.size() >= 48:
		var old = explods.pop_front()
		if is_instance_valid(old):
			old._dead = true
			old.queue_free()
	var eid := int(cfg.get("id", 0))
	if eid > 0 and count_explods_by_id(eid) >= 8:
		return
	var ex := MugenExplod.new()
	var pt := str(cfg.get("postype", "p1")).to_lower()
	var anchor: Node2D = opp if (pt == "p2" and opp != null and is_instance_valid(opp)) else src
	add_child(ex)
	ex.setup(md, cfg, anchor, f_sign, src, pt)
	explods.append(ex)


func spawn_helper(md: MugenData, cfg: Dictionary, src: MugenFighter, opp: MugenFighter, f_sign: float) -> void:
	var sn := str(cfg.get("stateno", ""))
	if sn.is_empty() or not md.statedefs.has(sn):
		return
	var h := MugenFighter.new()
	var pt := str(cfg.get("postype", "p1")).to_lower()
	var p_arr: Array = cfg.get("pos", [0.0, 0.0])
	if pt == "left":
		h.global_position = Vector2(MugenExplod.SCREEN_LEFT + float(p_arr[0]) * MugenFighter.MUGEN_SCALE, MugenExplod.SCREEN_TOP + float(p_arr[1]) * MugenFighter.MUGEN_SCALE)
	elif pt == "right":
		h.global_position = Vector2(MugenExplod.SCREEN_RIGHT + float(p_arr[0]) * MugenFighter.MUGEN_SCALE, MugenExplod.SCREEN_TOP + float(p_arr[1]) * MugenFighter.MUGEN_SCALE)
	else:
		var anchor: Node2D = opp if (pt == "p2" and opp != null and is_instance_valid(opp)) else src
		var base_x := -320.0 * f_sign if pt == "back" else (320.0 * f_sign if pt == "front" else 0.0)
		h.global_position = anchor.global_position + Vector2((base_x + float(p_arr[0]) * f_sign) * MugenFighter.MUGEN_SCALE, float(p_arr[1]) * MugenFighter.MUGEN_SCALE)
	h.parent_fighter = src
	h.root_fighter = src.root_fighter if is_instance_valid(src.root_fighter) else src
	h.owner_fighter = h.root_fighter
	h.opponent_ref = opp
	var sc := Vector2(float(cfg.get("xscale", 1.0)), float(cfg.get("yscale", 1.0)))
	var hf := float(cfg.get("facing", 1)) if (pt == "left" or pt == "right") else f_sign * float(cfg.get("facing", 1))
	add_child(h)
	h.init_fighter(md, self, sn, true, sc, hf, int(cfg.get("id", 0)))
	helpers.append(h)


func spawn_projectile_fx(md: MugenData, cfg: Dictionary, src: MugenFighter, opp: MugenFighter, f_sign: float) -> void:
	var pa := str(cfg.get("projanim", ""))
	if pa.is_empty():
		return
	spawn_explod(md, {
		"anim": pa, "pos": cfg.get("offset", [35.0, -40.0]),
		"vel": cfg.get("vel", [6.0, 0.0]), "scale": [1.0, 1.0],
		"ontop": true, "removetime": int(cfg.get("projremovetime", 28)),
		"bindtime": 0, "trans": "",
	}, src, opp, f_sign)


func trigger_envshake(ticks: int, ampl: float) -> void:
	_shake_ticks = maxi(_shake_ticks, ticks)
	_shake_ampl = maxf(_shake_ampl, absf(ampl) * 2.2)


func trigger_bgpalfx(add_rgb: Array, ticks: int) -> void:
	var avg := (float(add_rgb[0]) + float(add_rgb[1]) + float(add_rgb[2])) / 3.0
	if avg < 0.0:
		_bgpalfx_rect.color = Color(0.0, 0.0, 0.0, clampf(-avg / 140.0, 0.0, 0.85))
	elif avg > 0.0:
		_bgpalfx_rect.color = Color(1.0, 1.0, 1.0, clampf(avg / 255.0, 0.0, 0.55))
	_bgpalfx_ticks = maxi(2, ticks)


func trigger_allpalfx(add_rgb: Array, ticks: int) -> void:
	var avg := (float(add_rgb[0]) + float(add_rgb[1]) + float(add_rgb[2])) / 3.0
	if avg > 0.0:
		_allpalfx_rect.color = Color(1.0, 1.0, 1.0, clampf(avg / 320.0, 0.0, 0.65))
	elif avg < 0.0:
		_allpalfx_rect.color = Color(0.0, 0.0, 0.0, clampf(-avg / 160.0, 0.0, 0.75))
	_allpalfx_ticks = maxi(2, ticks)


func trigger_zoom(sc: float) -> void:
	_target_zoom = clampf(sc, 0.85, 1.45)


func trigger_superpause(sp_owner: MugenFighter, ticks: int, movetime: int) -> void:
	_superpause_owner = sp_owner
	_superpause_ticks = mini(45, maxi(_superpause_ticks, ticks))
	_superpause_movetime = mini(45, movetime)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and not event.echo):
		return
	var k: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if not event.pressed:
		mugen_input.feed_key(k, false)
		return
	if k == KEY_ESCAPE:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/MultiverseHub.tscn")
		return
	if k == KEY_TAB:
		if _cmd_panel: _cmd_panel.visible = not _cmd_panel.visible
		get_viewport().set_input_as_handled()
		return
	if k == KEY_1: _load_fighter("gojo"); return
	if k == KEY_2: _load_fighter("boruto"); return
	if k == KEY_3: _load_fighter("yuno"); return
	if k == KEY_4: _load_fighter("luffy"); return
	if k == KEY_R and player != null and mdata != null:
		player.global_position = Vector2(-140, 130)
		dummy.global_position = Vector2(140, 130)
		player.hp = player.max_hp
		dummy.hp = dummy.max_hp
		player.power = 3000.0
		player._vars.clear()
		_ai_cooldown_ticks = 24
		_round_ticks = 99 * 60
		player.enter_state(str(mdata.moves.get("idle", "0")))
		dummy.enter_state(str(mdata.moves.get("idle", "0")))
		return
	mugen_input.feed_key(k, true)


func _eval_statedef_minus1() -> void:
	if player == null or mdata == null or player.hitstun_ticks > 0:
		return
	var airborne := player.global_position.y < player.floor_y - 4.0
	var idle_sd := str(mdata.moves.get("idle", "0"))
	var walk_sd := str(mdata.moves.get("walk", "20"))
	var can_act := (player.stateno in [idle_sd, walk_sd, "0", "11", "12", "20", "40", "50", "52", "60", "66", "70", "80", "81", "100", "101", "105", "115", "500", "900", "2060", "2070", "69999", "70000", "70020", "70060", "70070", "70080"]) or (player._hit_this_state and player.state_time > 6)

	for r in mdata.cmd_rules:
		var req_st := str(r.get("state", "any"))
		if req_st == "ground" and airborne:
			continue
		if req_st == "air" and not airborne:
			continue
		if player.power < float(r.get("power_gte", 0.0)):
			continue
		var blocked_cmd := str(r.get("not_cmd", ""))
		if not blocked_cmd.is_empty() and mugen_input.match_cmd(blocked_cmd, _command_window_ticks(blocked_cmd)):
			continue
		if r.has("req_var_gt"):
			var rv: Array = r["req_var_gt"]
			if int(player._vars.get(int(rv[0]), 0)) <= int(rv[1]):
				continue
		if r.has("req_var_eq"):
			var rv: Array = r["req_var_eq"]
			if int(player._vars.get(int(rv[0]), 0)) != int(rv[1]):
				continue
		if r.has("req_enemy_stateno") and dummy.stateno != str(r["req_enemy_stateno"]):
			continue
		var helper_zero: Array = r.get("req_helper_zero", [])
		var helper_blocked := false
		for hid in helper_zero:
			if count_helpers_by_id(int(hid)) > 0:
				helper_blocked = true
				break
		if helper_blocked:
			continue

		var cmd_s := str(r.get("cmd", ""))
		if not mugen_input.match_cmd(cmd_s, _command_window_ticks(cmd_s)):
			continue
		# Gojo's source .cmd uses ctrl on normals, specials, supers and dashes.
		# Never accept a command while the current state has no control.
		if not can_act or not player.ctrl_available:
			continue

		player.facing = 1.0 if player.global_position.x <= dummy.global_position.x else -1.0
		if r.has("set_var"):
			var sv: Array = r["set_var"]
			player._vars[int(sv[0])] = int(sv[1])

		var target_sd := str(r["sd"])
		if airborne and r.has("sd_air"):
			target_sd = str(r["sd_air"])
		elif r.has("combo") and not airborne:
			var cmb: Array = r["combo"]
			if player.stateno in cmb:
				var cur_i := int(_combo_cursors.get(cmd_s, 0))
				cur_i = (cur_i + 1) % cmb.size()
				_combo_cursors[cmd_s] = cur_i
				target_sd = str(cmb[cur_i])
			else:
				_combo_cursors[cmd_s] = 0
				target_sd = str(cmb[0])

		if target_sd == "40" or target_sd == "70080" or target_sd == "80" or target_sd == "81":
			player.vel.y = -9.5 if ("80" in target_sd or target_sd == "81") else -8.2
		elif target_sd in ["60", "100", "2060", "70060"]:
			player.vel.x = player.facing * 9.5
		elif target_sd in ["66", "70", "105", "2070", "70070"]:
			player.vel.x = -player.facing * 8.5

		player.enter_state(target_sd)
		_last_cmd_echo = "%s → %s [%s]" % [mugen_input.format_cmd_vn(cmd_s), str(r.get("label", "")), target_sd]
		return


func _command_window_ticks(cmd_s: String) -> int:
	if mdata != null:
		return mdata.command_window_ticks(cmd_s)
	return 15


func _step_opponent_ai() -> void:
	if not is_instance_valid(dummy) or not is_instance_valid(player) or dummy.hp <= 0.0:
		return
	dummy.facing = 1.0 if player.global_position.x >= dummy.global_position.x else -1.0
	if dummy.hitstun_ticks > 0 or dummy.pause_ticks > 0 or player.hp <= 0.0:
		return
	var idle_sd := str(mdata.moves.get("idle", "0"))
	var walk_sd := str(mdata.moves.get("walk", "20"))
	if dummy.stateno not in [idle_sd, walk_sd, "0", "20"]:
		return
	_ai_cooldown_ticks -= 1
	var distance := absf(player.global_position.x - dummy.global_position.x)
	if distance > 205.0:
		if dummy.stateno != walk_sd:
			dummy.enter_state(walk_sd)
		dummy.vel.x = dummy.facing * 2.8
		return
	if distance < 72.0 and _ai_cooldown_ticks <= 0 and _ai_rng.randf() < 0.18:
		dummy.vel.x = -dummy.facing * 5.2
		dummy.enter_state("66")
		_ai_cooldown_ticks = 28
		return
	dummy.vel.x = 0.0
	if dummy.stateno != idle_sd:
		dummy.enter_state(idle_sd)
	if _ai_cooldown_ticks > 0:
		return
	var moves: Array[String] = ["200", "209", "250", "254", "203"]
	if distance > 115.0:
		moves = ["1000", "1006", "2908", "2918", "2940"]
	moves = moves.filter(func(state_id: String) -> bool: return mdata.statedefs.has(state_id))
	if moves.is_empty():
		_ai_cooldown_ticks = 18
		return
	dummy.enter_state(moves[_ai_rng.randi_range(0, moves.size() - 1)])
	_ai_cooldown_ticks = _ai_rng.randi_range(34, 62)


func _process(delta: float) -> void:
	_accum += minf(delta, 0.05)
	while _accum >= MugenFighter.TICK_SEC:
		_accum -= MugenFighter.TICK_SEC
		_step_60hz()


func _step_60hz() -> void:
	if player == null or dummy == null or mdata == null:
		return
	player.power = 3000.0
	_power_bar.value = player.power
	_hp_bar.value = player.hp
	_enemy_hp_bar.value = dummy.hp
	_timer_label.text = "%02d" % int(ceili(float(_round_ticks) / 60.0))

	# 1. Sample pure 7-button MUGEN input relative to opponent facing (NOT walk direction!)
	var is_g5 := int(player._vars.get(16, 0)) > 0 and mdata.slug == "luffy"
	var idle_sd := "70000" if is_g5 else str(mdata.moves.get("idle", "0"))
	var walk_sd := "70020" if is_g5 else str(mdata.moves.get("walk", "20"))
	var jump_sd := "70080" if is_g5 else str(mdata.moves.get("jump", "40"))
	if player.stateno in [idle_sd, walk_sd, "0", "20", "70000", "70020"] and player.hitstun_ticks == 0:
		player.facing = 1.0 if player.global_position.x <= dummy.global_position.x else -1.0
	mugen_input.sample(player.facing)
	_eval_statedef_minus1()
	_step_opponent_ai()

	# 2. Walk / Jump (pure WASD / Arrow Keys; walking back keeps facing opponent so ↓← and ←← always work!)
	if player.stateno in [idle_sd, walk_sd, "0", "20", "70000", "70020"] and player.hitstun_ticks == 0:
		if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) and player.global_position.y >= player.floor_y - 2.0:
			player.vel.y = -8.5
			player.enter_state(jump_sd)
		else:
			var mx := 0.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mx -= 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mx += 1.0
			if mx != 0.0:
				player.vel.x = mx * (5.5 if is_g5 else 3.0)
				if player.stateno != walk_sd:
					player.enter_state(walk_sd)
			elif player.stateno == walk_sd:
				player.vel.x = 0.0
				player.enter_state(idle_sd)

	# 3. Step 60Hz fighter/helper/explod simulation
	var stepped_sp_owner: MugenFighter = null
	if _superpause_ticks > 0:
		_superpause_ticks -= 1
		if _superpause_movetime > 0 and is_instance_valid(_superpause_owner):
			_superpause_movetime -= 1
			stepped_sp_owner = _superpause_owner
			_superpause_owner.step_tick()
	else:
		_round_ticks = maxi(0, _round_ticks - 1)
		player.step_tick()
		dummy.step_tick()
		_apply_player_push()

	for i in range(helpers.size() - 1, -1, -1):
		var h = helpers[i]
		if not is_instance_valid(h) or h._dead: helpers.remove_at(i)
		elif h != stepped_sp_owner: h.step_tick()

	for i in range(explods.size() - 1, -1, -1):
		var ex = explods[i]
		if not is_instance_valid(ex) or ex._dead: explods.remove_at(i)
		else: ex.step_tick()
	if _bgpalfx_ticks > 0:
		_bgpalfx_ticks -= 1
		if _bgpalfx_ticks == 0:
			_bgpalfx_rect.color.a = maxf(0.0, _bgpalfx_rect.color.a - 0.08)
	elif _bgpalfx_rect.color.a > 0.0:
		_bgpalfx_rect.color.a = maxf(0.0, _bgpalfx_rect.color.a - 0.04)

	if _allpalfx_ticks > 0:
		_allpalfx_ticks -= 1
		if _allpalfx_ticks == 0:
			_allpalfx_rect.color.a = maxf(0.0, _allpalfx_rect.color.a - 0.14)
	elif _allpalfx_rect.color.a > 0.0:
		_allpalfx_rect.color.a = maxf(0.0, _allpalfx_rect.color.a - 0.1)

	_target_zoom = lerpf(_target_zoom, 1.0, 0.04)
	_cam.zoom = _cam.zoom.lerp(Vector2(_target_zoom, _target_zoom), 0.15)
	if _shake_ticks > 0:
		_shake_ticks -= 1
		_cam.offset = Vector2(randf_range(-_shake_ampl, _shake_ampl), randf_range(-_shake_ampl, _shake_ampl))
	else:
		_cam.offset = Vector2.ZERO

	if _combo_reset_ticks > 0:
		_combo_reset_ticks -= 1
		if _combo_reset_ticks == 0:
			_combo = 0
			_combo_label.visible = false

	_hud_info.text = "%s | SD=%s H=%d E=%d | Đệm:%s | Cuối:%s | [1-4]Tướng [TAB].cmd [R]Reset" % [
		mdata.name, player.stateno, helpers.size(), explods.size(),
		mugen_input.get_dir_hint(), _last_cmd_echo
	]


func _apply_player_push() -> void:
	if not is_instance_valid(player) or not is_instance_valid(dummy):
		return
	if not bool(player.get_meta("mugen_playerpush", true)) or not bool(dummy.get_meta("mugen_playerpush", true)):
		return
	if player.global_position.y < player.floor_y - 2.0 or dummy.global_position.y < dummy.floor_y - 2.0:
		return
	var dx := dummy.global_position.x - player.global_position.x
	var overlap := 56.0 - absf(dx)
	if overlap <= 0.0:
		return
	var dir := signf(dx)
	if is_zero_approx(dir): dir = 1.0
	var half := overlap * 0.5
	player.global_position.x = clampf(player.global_position.x - dir * half, -460.0, 460.0)
	dummy.global_position.x = clampf(dummy.global_position.x + dir * half, -460.0, 460.0)

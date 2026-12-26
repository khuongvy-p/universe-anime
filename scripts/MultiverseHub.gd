extends Node2D
## MultiverseHub: 2-room Otherworld Legends–inspired Lobby.
## Room 0 (Sảnh Nghỉ Ngơi): pixel-art lounge with bar, banquet table, VIP sofa, trophy rack,
## mini anime figurines, and 4 holographic hero selection pedestals ([E] to switch fighter).
## Room 1 (Sảnh Cổng): cosmic nebula chamber with 3 animated Black-Hole Vortex Portals
## (BattlePortal -> Dungeon, BossRushPortal -> Boss Rush, TrainingPortal -> Free Arena).

const LOUNGE_TEX := preload("res://assets/backgrounds/hub/lounge_room.png")
const BLACK_HOLE_SCRIPT := preload("res://scripts/HubBlackHole.gd")
const PORTAL_HALL_SCRIPT := preload("res://scripts/HubPortalHall.gd")

const LOUNGE_LIMITS := Rect2(-1280, -455, 1280, 910)
const PORTAL_LIMITS := Rect2(220, -340, 1280, 720)
const LOUNGE_SPAWN := Vector2(-640, 20)
const LOUNGE_RETURN_POS := Vector2(-240, 88)
const PORTAL_ENTRY_POS := Vector2(395, 88)

@onready var player: CharacterBody2D = $Actors/HubAvatar
@onready var cam: Camera2D = $BattleCamera
@onready var prompt_label: Label = $HUD/Root/PromptLabel
@onready var active_char_label: Label = $HUD/Root/ActiveCharLabel
@onready var picker_panel: PanelContainer = $HUD/Root/CharPicker
@onready var picker_title: Label = $HUD/Root/CharPicker/VBox/Title
@onready var picker_list: VBoxContainer = $HUD/Root/CharPicker/VBox/List

@onready var battle_portal: Area2D = $BattlePortal
@onready var boss_rush_portal: Area2D = $BossRushPortal
@onready var training_portal: Area2D = $TrainingPortal
@onready var boss_rush_ui: BossRushUI = $BossRushUI
@onready var to_portal_arch: Area2D = $ToPortalHall
@onready var to_lounge_arch: Area2D = $ToLounge

var current_room: int = 0 # 0 = Lounge, 1 = Portal Hall
var _nearby_universe: int = -1
var _pedestals: Array[Dictionary] = []
var _transitioning: bool = false
var _fade_rect: ColorRect = null
var _room_btn_lounge: Button = null
var _room_btn_portal: Button = null
var _room_badge_lbl: Label = null
var _portal_cooldown: float = 0.0
var _pedestal_fx: Array[Node2D] = []


func _ready() -> void:
	picker_panel.visible = false
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").set_music_state(AudioManager.MusicState.HUB)

	_build_lounge_art()
	_build_portal_hall_art()
	_build_room_hud()
	_style_pedestals()

	_pedestals = [
		{"u": CharacterData.UniverseId.ONE_PIECE, "name": "ONE PIECE", "node": $Pedestals/OnePiece},
		{"u": CharacterData.UniverseId.BORUTO, "name": "BORUTO", "node": $Pedestals/SoloLeveling},
		{"u": CharacterData.UniverseId.JUJUTSU_KAISEN, "name": "JUJUTSU KAISEN", "node": $Pedestals/Naruto},
		{"u": CharacterData.UniverseId.BLACK_CLOVER, "name": "BLACK CLOVER", "node": $Pedestals/ShadowGarden},
	]

	battle_portal.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D and _portal_cooldown <= 0.0 and current_room == 1:
			GameManager.start_unified_run("dungeon")
			get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	boss_rush_portal.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D and _portal_cooldown <= 0.0 and current_room == 1:
			boss_rush_ui.open_selector()
	)
	training_portal.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D and _portal_cooldown <= 0.0 and current_room == 1:
			GameManager.start_unified_run("free")
			get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	boss_rush_ui.start_boss_rush.connect(func(boss_data: CharacterData, diff: int) -> void:
		var b_idx := GameManager.roster_idx_for(boss_data)
		GameManager.start_unified_run("boss_rush", b_idx, diff)
		get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	boss_rush_ui.start_otherworld_boss.connect(func(extra_idx: int, diff: int) -> void:
		GameManager.start_unified_run("boss_rush", extra_idx, diff)
		get_tree().call_deferred("change_scene_to_file", "res://scenes/Gojo25DArena.tscn")
	)
	to_portal_arch.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D and current_room == 0 and not _transitioning and _portal_cooldown <= 0.0:
			switch_room(1)
	)
	to_lounge_arch.body_entered.connect(func(b: Node2D) -> void:
		if b is CharacterBody2D and current_room == 1 and not _transitioning and _portal_cooldown <= 0.0:
			switch_room(0)
	)

	_apply_room_camera(0, true)
	if cam != null:
		cam.base_zoom = Vector2(0.95, 0.95)
		cam.zoom = Vector2(0.95, 0.95)
	_refresh_active_label()
	GameManager.character_changed.connect(func(_d: CharacterData) -> void:
		if has_node("/root/SaveManager"):
			get_node("/root/SaveManager").record_selected_character(_d.character_name)
		_refresh_active_label()
	)


func _build_lounge_art() -> void:
	# Main Otherworld Legends pixel-art Lounge base (scaled 2x, nearest filter!)
	var base := Sprite2D.new()
	base.texture = LOUNGE_TEX
	base.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	base.position = Vector2(-640, -10)
	base.scale = Vector2(2.0, 2.0)
	base.z_index = -18
	add_child(base)

	# Sleek dark backdrop outside Lounge walls so wide viewports never show raw grey
	var outer := Polygon2D.new()
	outer.z_index = -25
	outer.polygon = PackedVector2Array([
		Vector2(-2200, -1000), Vector2(200, -1000),
		Vector2(200, 1000), Vector2(-2200, 1000),
	])
	outer.color = Color(0.035, 0.024, 0.055, 1.0)
	add_child(outer)

	# Place crisp Y-sorted furniture props inside Actors container so hero walks behind/in front!
	var actors := $Actors as Node2D
	var props := [
		["prop_00.png", Vector2(-1085, -70), 1.55, 0.0, false],   # Bar counter with trophies
		["prop_03.png", Vector2(-970, -125), 1.45, 0.0, false],   # Bar stool 1
		["prop_06.png", Vector2(-970, -78), 1.45, 0.0, false],    # Bar stool 2
		["prop_07.png", Vector2(-970, -32), 1.45, 0.0, false],    # Bar stool 3
		["prop_21.png", Vector2(-805, -242), 1.50, 0.0, false],   # Mini hero figurines shelf under TV
		["prop_19.png", Vector2(-882, -240), 1.50, 0.0, false],   # Left speaker
		["prop_20.png", Vector2(-728, -240), 1.50, 0.0, false],   # Right speaker
		["prop_10.png", Vector2(-325, -145), 1.45, 0.0, false],   # Tea & sword table on VIP sofa rug
		["prop_18.png", Vector2(-895, 195), 1.45, 0.0, false],    # Banquet table with roast turkey
		["prop_12.png", Vector2(-1090, 265), 1.50, 0.0, false],   # Trophy & weapon rack
		["prop_14.png", Vector2(-545, 255), 1.45, 0.0, false],    # Card / mahjong table
		["prop_15.png", Vector2(-545, 325), 1.45, 0.0, false],    # Wide blue sofa
		["prop_27.png", Vector2(-280, 280), 1.40, 0.0, false],    # Red welcome bench
		["prop_17.png", Vector2(-180, 88), 1.35, -PI * 0.5, true],# Glowing walkway carpet to Portal Hall
	]
	for item in props:
		var p_path := "res://assets/backgrounds/hub/" + str(item[0])
		if not ResourceLoader.exists(p_path):
			continue
		var tex := load(p_path) as Texture2D
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.position = item[1]
		var sc: float = float(item[2])
		sp.scale = Vector2(sc, sc)
		sp.rotation = float(item[3])
		if bool(item[4]):
			sp.z_index = -10
			sp.modulate = Color(1.0, 0.96, 0.85, 0.72)
			add_child(sp)
		else:
			sp.offset = Vector2(0, -tex.get_height() * 0.35)
			actors.add_child(sp)

	# Glowing archway sign above the right exit toward Sảnh Cổng
	var sign_lbl := Label.new()
	sign_lbl.position = Vector2(-315, 22)
	sign_lbl.size = Vector2(175, 44)
	sign_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_lbl.text = "SẢNH CỔNG ➜\n[HỐ ĐEN]"
	sign_lbl.add_theme_font_size_override("font_size", 15)
	sign_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	sign_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	sign_lbl.add_theme_constant_override("outline_size", 6)
	sign_lbl.z_index = 6
	add_child(sign_lbl)

	# Lounge neon corner title badge on the floor front
	var hall_tag := Label.new()
	hall_tag.position = Vector2(-780, -402)
	hall_tag.size = Vector2(280, 32)
	hall_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hall_tag.text = "✦ SẢNH NGHỈ NGƠI ✦"
	hall_tag.add_theme_font_size_override("font_size", 16)
	hall_tag.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	hall_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	hall_tag.add_theme_constant_override("outline_size", 6)
	hall_tag.z_index = 5
	add_child(hall_tag)


func _build_portal_hall_art() -> void:
	var hall := PORTAL_HALL_SCRIPT.new()
	add_child(hall)

	# Attach animated swirling Black-Hole Vortex visuals to the 3 direct-child portals!
	var portal_defs := [
		[battle_portal, Color(0.20, 0.84, 1.0), Color(0.32, 0.24, 1.0), 66.0, "CỔNG MÊ CUNG", "Muno • Dahana • Asura"],
		[boss_rush_portal, Color(1.0, 0.24, 0.38), Color(0.68, 0.14, 0.92), 74.0, "BOSS RUSH", "7 Boss • Xếp hạng S"],
		[training_portal, Color(0.24, 0.96, 0.56), Color(1.0, 0.80, 0.20), 62.0, "ĐẤU TRƯỜNG TỰ DO", "Tập combo • Thử chiêu"],
	]
	for pd in portal_defs:
		var node: Area2D = pd[0]
		var old_vis := node.get_node_or_null("Visual")
		if old_vis != null:
			old_vis.visible = false
		var old_lbl := node.get_node_or_null("Label")
		if old_lbl != null:
			old_lbl.visible = false
		var bh := BLACK_HOLE_SCRIPT.new()
		bh.primary_color = pd[1]
		bh.secondary_color = pd[2]
		bh.radius = float(pd[3])
		bh.title_text = str(pd[4])
		bh.subtitle_text = str(pd[5])
		node.add_child(bh)

	var hall_tag := Label.new()
	hall_tag.position = Vector2(720, -295)
	hall_tag.size = Vector2(280, 32)
	hall_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hall_tag.text = "✦ SẢNH CỔNG HỐ ĐEN ✦"
	hall_tag.add_theme_font_size_override("font_size", 17)
	hall_tag.add_theme_color_override("font_color", Color(0.75, 0.62, 1.0))
	hall_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	hall_tag.add_theme_constant_override("outline_size", 6)
	add_child(hall_tag)

	var back_lbl := Label.new()
	back_lbl.position = Vector2(246, 0)
	back_lbl.size = Vector2(150, 38)
	back_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_lbl.text = "⬅ VỀ SẢNH\nNGHỈ NGƠI"
	back_lbl.add_theme_font_size_override("font_size", 13)
	back_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.36))
	back_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	back_lbl.add_theme_constant_override("outline_size", 5)
	add_child(back_lbl)


func _style_pedestals() -> void:
	var pdefs := [
		[$Pedestals/OnePiece, Color(1.0, 0.82, 0.24), "ONE PIECE", "Luffy"],
		[$Pedestals/SoloLeveling, Color(0.32, 0.72, 1.0), "BORUTO", "Boruto"],
		[$Pedestals/Naruto, Color(0.45, 0.90, 1.0), "JUJUTSU", "Gojo"],
		[$Pedestals/ShadowGarden, Color(0.28, 0.96, 0.54), "BLACK CLOVER", "Yuno"],
	]
	for info in pdefs:
		var node: Node2D = info[0]
		var col: Color = info[1]
		var old_pad := node.get_node_or_null("Pad")
		if old_pad != null:
			old_pad.visible = false
		var old_lbl := node.get_node_or_null("Label") as Label
		if old_lbl != null:
			old_lbl.text = "%s\n[%s]" % [str(info[2]), str(info[3])]
			old_lbl.position = Vector2(-72, -62)
			old_lbl.size = Vector2(144, 34)
			old_lbl.add_theme_font_size_override("font_size", 12)
			old_lbl.add_theme_color_override("font_color", col.lightened(0.35))
			old_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			old_lbl.add_theme_constant_override("outline_size", 5)

		# Sleek glowing oval holographic rune disc
		var ring := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 28:
			var a := TAU * float(i) / 28.0
			pts.append(Vector2(cos(a) * 46.0, sin(a) * 20.0))
		ring.polygon = pts
		ring.color = Color(col.r, col.g, col.b, 0.24)
		ring.z_index = -3
		node.add_child(ring)

		var inner := Line2D.new()
		var ipts := PackedVector2Array()
		for i in 29:
			var a := TAU * float(i) / 28.0
			ipts.append(Vector2(cos(a) * 42.0, sin(a) * 18.0))
		inner.points = ipts
		inner.width = 2.5
		inner.default_color = Color(col.r, col.g, col.b, 0.90)
		inner.z_index = -2
		node.add_child(inner)
		_pedestal_fx.append(ring)


func _build_room_hud() -> void:
	var root := $HUD/Root as Control
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.offset_left = -360.0
	bar.offset_right = -20.0
	bar.offset_top = 14.0
	bar.offset_bottom = 50.0
	bar.add_theme_constant_override("separation", 10)
	root.add_child(bar)

	_room_btn_lounge = Button.new()
	_room_btn_lounge.text = "[1] Sảnh Nghỉ Ngơi"
	_room_btn_lounge.custom_minimum_size = Vector2(160, 32)
	_room_btn_lounge.pressed.connect(func() -> void: switch_room(0))
	bar.add_child(_room_btn_lounge)

	_room_btn_portal = Button.new()
	_room_btn_portal.text = "[2] Sảnh Cổng Hố Đen"
	_room_btn_portal.custom_minimum_size = Vector2(170, 32)
	_room_btn_portal.pressed.connect(func() -> void: switch_room(1))
	bar.add_child(_room_btn_portal)

	_room_badge_lbl = Label.new()
	_room_badge_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_room_badge_lbl.offset_left = -460.0
	_room_badge_lbl.offset_right = -20.0
	_room_badge_lbl.offset_top = 52.0
	_room_badge_lbl.offset_bottom = 74.0
	_room_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room_badge_lbl.add_theme_font_size_override("font_size", 12)
	_room_badge_lbl.add_theme_color_override("font_color", Color(0.80, 0.92, 1.0))
	_room_badge_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_room_badge_lbl.add_theme_constant_override("outline_size", 4)
	root.add_child(_room_badge_lbl)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fade_rect)


func _apply_room_camera(room_idx: int, instant: bool = false) -> void:
	current_room = room_idx
	var lim := LOUNGE_LIMITS if room_idx == 0 else PORTAL_LIMITS
	if cam != null:
		cam.limit_left = int(lim.position.x)
		cam.limit_right = int(lim.end.x)
		cam.limit_top = int(lim.position.y)
		cam.limit_bottom = int(lim.end.y)
		if instant:
			cam.global_position = player.global_position + Vector2(0, -35)
	if _room_btn_lounge != null:
		_room_btn_lounge.disabled = (room_idx == 0)
	if _room_btn_portal != null:
		_room_btn_portal.disabled = (room_idx == 1)
	if _room_badge_lbl != null:
		_room_badge_lbl.text = "Sảnh Nghỉ Ngơi • Sang phải / [2] qua Sảnh Cổng" if room_idx == 0 else "Sảnh Cổng Hố Đen • Vào hố đen / [1] về Sảnh"


func switch_room(target_room: int, instant: bool = false) -> void:
	if target_room == current_room or _transitioning:
		return
	_portal_cooldown = 0.75
	picker_panel.visible = false
	if instant or _fade_rect == null:
		player.global_position = PORTAL_ENTRY_POS if target_room == 1 else LOUNGE_RETURN_POS
		player.velocity = Vector2.ZERO
		_apply_room_camera(target_room, true)
		return
	_transitioning = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.16)
	tw.tween_callback(func() -> void:
		player.global_position = PORTAL_ENTRY_POS if target_room == 1 else LOUNGE_RETURN_POS
		player.velocity = Vector2.ZERO
		_apply_room_camera(target_room, true)
	)
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.20)
	tw.tween_callback(func() -> void: _transitioning = false)


func _refresh_active_label() -> void:
	GameManager.ensure_characters_loaded()
	var c := GameManager.selected_character_data
	var essence := 0
	if has_node("/root/SaveManager"):
		essence = int(get_node("/root/SaveManager").data.get("soul_essence", 0))
	if c != null:
		active_char_label.text = "NHÂN VẬT: %s  |  TINH HOA: %d" % [c.character_name, essence]


func _process(delta: float) -> void:
	if _portal_cooldown > 0.0:
		_portal_cooldown = maxf(0.0, _portal_cooldown - delta)
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.005)
	for r in _pedestal_fx:
		r.scale = Vector2(pulse, pulse)

	_nearby_universe = -1
	var nearest_name := ""
	if current_room == 0:
		for p in _pedestals:
			var node := p["node"] as Node2D
			if player.global_position.distance_to(node.global_position) < 88.0:
				_nearby_universe = p["u"]
				nearest_name = p["name"]
				break
	if _nearby_universe >= 0:
		prompt_label.text = "Bấm [E] để chọn nhân vật vũ trụ %s" % nearest_name
	elif current_room == 0:
		prompt_label.text = "WASD: Di chuyển | Lại gần bục tướng bấm [E] đổi nhân vật | Đi sang PHẢI hoặc bấm [2]/[TAB] vào Sảnh Cổng"
	else:
		prompt_label.text = "Bước vào HỐ ĐEN để xuất chiến (Cổng Mê Cung / Boss Rush / Đấu Trường) | Đi TRÁI hoặc bấm [1]/[TAB] về Sảnh Nghỉ"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				if picker_panel.visible:
					picker_panel.visible = false
				elif _nearby_universe >= 0 and current_room == 0:
					_open_picker(_nearby_universe as CharacterData.UniverseId)
			KEY_1:
				switch_room(0)
			KEY_2:
				switch_room(1)
			KEY_TAB:
				switch_room(1 if current_room == 0 else 0)


func _open_picker(u: CharacterData.UniverseId) -> void:
	picker_panel.visible = true
	picker_title.text = "CHỌN NHÂN VẬT"
	for ch in picker_list.get_children():
		ch.queue_free()
	var chars := GameManager.get_characters_for_universe(u)
	for c in chars:
		var btn := Button.new()
		btn.text = "%s (HP %d | DMG %d)" % [c.character_name, int(c.max_hp), int(c.base_damage)]
		btn.pressed.connect(func() -> void:
			GameManager.select_character(c)
			picker_panel.visible = false
		)
		picker_list.add_child(btn)
	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.pressed.connect(func() -> void: picker_panel.visible = false)
	picker_list.add_child(close_btn)

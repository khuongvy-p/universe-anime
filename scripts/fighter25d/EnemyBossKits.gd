extends RefCounted
class_name EnemyBossKits
## Natural, Otherworld Legends–paced Boss AI & frame-synced attack choreography for:
## - Asura (heavy 6-arm war god; P2 Shadow/Crimson transformation + sky lightning pillars)
## - Dahana-Gharo (graceful floating fire dancer; kites to lane for beams & lotus meteors)
## - Muno Wonda (creepy shambling water demon; puddle stalk teleport, red cone waves, lightning orb)
##
## Every attack uses explicit elapsed = total - tk matching exact timeline frame sums:
##   Windup / Telegraph (glow + ground warning) -> Active Strike -> Recover / Punish Window.


static func step_kit(f, _dt: float) -> void:
	var arena = f.arena
	var target = f.ai_target
	if arena == null or target == null or not is_instance_valid(target) or bool(target.dead):
		f.floor_vel = Vector2.ZERO
		f._kit_warn_glow = 0.0
		f.play_anim(_idle_of(f))
		return

	var hz = arena._hazards_layer if arena.get("_hazards_layer") != null else null
	var tpos: Vector2 = target.global_position
	var fpos: Vector2 = f.global_position
	var diff: Vector2 = tpos - fpos
	var adx: float = absf(diff.x)
	var adz: float = absf(diff.y)
	var spd: float = float(f.ai_speed_mult)
	var p2: bool = bool(f._kit_phase2)

	# Decay telegraph glow smoothly
	f._kit_warn_glow = maxf(0.0, float(f._kit_warn_glow) - 0.05)

	# Asura Phase 2 Shadow/Crimson transformation (113 ticks = 1.88s matching R11!)
	if str(f.enemy_kit) == "asura" and not p2 and (int(f.boss_phase) >= 2 or float(f.hp) <= float(f.max_hp) * 0.50):
		f._kit_phase2 = true
		f.boss_phase = 2
		f._kit_state = "transform"
		f._kit_ticks = 113
		f.invuln_ticks = 118
		f.floor_vel = Vector2.ZERO
		f._kit_warn_glow = 0.0
		f.force_anim("transform")
		if bool(f.is_boss):
			if not bool(f._phase2_triggered):
				f._phase2_triggered = true
				arena.on_boss_phase2(f)
		else:
			arena.spawn_callout(fpos + Vector2(0, -145), "HẮC ẢNH TU LA!", Color(1.0, 0.28, 0.36))
			arena.trigger_flash(Color(1.0, 0.16, 0.20, 0.30), 10)
		return

	# Active attack state machine (FACING LOCKED during every move!)
	if not str(f._kit_state).is_empty():
		f._kit_ticks = int(f._kit_ticks) - 1
		var st: String = str(f._kit_state)
		var tk: int = int(f._kit_ticks)
		_step_attack_state(f, st, tk, p2, spd, diff, tpos, fpos, arena, hz, target)
		return

	# --- NATURAL BOSS NEUTRAL GAME (stalk / circle / retreat / menacing pause!) ---
	f._kit_warn_glow = 0.0
	if adx > 22.0:
		f.facing = 1.0 if diff.x >= 0.0 else -1.0

	f._kit_cd = maxi(0, int(f._kit_cd) - 1)
	if int(f._kit_cd) <= 0:
		_pick_next_attack(f, adx, adz, p2)
		return

	f._kit_neutral_ticks = int(f._kit_neutral_ticks) - 1
	if int(f._kit_neutral_ticks) <= 0:
		_choose_neutral_mode(f, adx, adz)

	var move_spd_x: float = float(f.data.move_speed_x) * spd
	var move_spd_z: float = float(f.data.move_speed_z) * spd
	var t_sin: float = sin(Time.get_ticks_msec() * 0.0024 + float(f.get_instance_id() % 7))
	var vx: float = 0.0
	var vz: float = 0.0
	match str(f._kit_neutral_mode):
		"stalk":
			var want_x: float = 135.0 if str(f.enemy_kit) != "dahana" else 235.0
			vx = signf(diff.x) * move_spd_x * 0.50 if adx > want_x else 0.0
			vz = signf(diff.y) * move_spd_z * 0.62 if adz > 20.0 else 0.0
		"circle":
			var dir_c: float = 1.0 if adx > 240.0 else (-1.0 if adx < 130.0 else 0.0)
			vx = signf(diff.x) * dir_c * move_spd_x * 0.34
			vz = (1.0 if t_sin >= 0.0 else -1.0) * move_spd_z * 0.58
		"retreat":
			vx = -signf(diff.x) * move_spd_x * 0.52 if adx < 330.0 else 0.0
			vz = signf(diff.y) * move_spd_z * 0.38 if adz > 30.0 else t_sin * move_spd_z * 0.25
		"pause":
			vx = 0.0
			vz = 0.0

	f.floor_vel = Vector2(vx, vz)
	f.play_anim(_walk_of(f) if f.floor_vel.length_squared() > 14.0 else _idle_of(f))


static func _choose_neutral_mode(f, adx: float, _adz: float) -> void:
	var roll := randf()
	match str(f.enemy_kit):
		"dahana":
			if adx < 155.0:
				f._kit_neutral_mode = "retreat" if roll < 0.62 else "circle"
			elif roll < 0.45:
				f._kit_neutral_mode = "circle"
			elif roll < 0.72:
				f._kit_neutral_mode = "pause"
			else:
				f._kit_neutral_mode = "stalk"
			f._kit_neutral_ticks = randi_range(38, 66)
		"muno":
			if adx < 120.0 and roll < 0.42:
				f._kit_neutral_mode = "retreat"
			elif roll < 0.40:
				f._kit_neutral_mode = "stalk"
			elif roll < 0.72:
				f._kit_neutral_mode = "circle"
			else:
				f._kit_neutral_mode = "pause"
			f._kit_neutral_ticks = randi_range(44, 76)
		_: # asura
			if adx > 220.0:
				f._kit_neutral_mode = "stalk" if roll < 0.70 else "circle"
			elif roll < 0.42:
				f._kit_neutral_mode = "circle"
			elif roll < 0.66:
				f._kit_neutral_mode = "pause"
			else:
				f._kit_neutral_mode = "retreat"
			f._kit_neutral_ticks = randi_range(36, 64)


static func _pick_next_attack(f, adx: float, adz: float, p2: bool) -> void:
	var last_m: String = str(f._kit_last_move)
	var options: Array[String] = []
	match str(f.enemy_kit):
		"asura":
			if adx <= 195.0 and adz <= 76.0:
				options.append("asura_flurry")
				options.append("asura_flurry")
			if adx >= 150.0:
				options.append("asura_kick")
				options.append("asura_kick")
			options.append("asura_slam")
			if p2:
				options.append("asura_pillars")
				options.append("asura_pillars")
			if options.size() == 1:
				options.append("asura_flurry" if adx < 175.0 else "asura_kick")
		"dahana":
			if adz <= 80.0 and adx >= 145.0:
				options.append("dahana_beam")
				options.append("dahana_beam")
			if adx <= 195.0 and adz <= 76.0:
				options.append("dahana_spin")
				options.append("dahana_spin")
			options.append("dahana_meteor")
			if adx >= 120.0:
				options.append("dahana_beam")
			if options.size() == 1:
				options.append("dahana_spin" if adx < 160.0 else "dahana_beam")
		"muno":
			if adx > 250.0:
				options.append("muno_tp_out")
				options.append("muno_tp_out")
			if adx <= 215.0 and adz <= 74.0:
				options.append("muno_swipe")
				options.append("muno_swipe")
			if adx >= 145.0 and adz <= 80.0:
				options.append("muno_blast")
				options.append("muno_blast")
			options.append("muno_mortar")
			if options.size() == 1:
				options.append("muno_tp_out" if adx > 200.0 else "muno_swipe")

	# Avoid repeating the exact same attack twice in a row!
	var filtered: Array[String] = []
	for op in options:
		if op != last_m:
			filtered.append(op)
	var pool: Array[String] = filtered if not filtered.is_empty() else options
	var pick: String = pool[randi() % pool.size()]
	f._kit_last_move = pick
	f._kit_state = pick
	match pick:
		"asura_flurry":
			f._kit_ticks = 72 if p2 else 85
			f.force_anim("p2_atk_flurry" if p2 else "atk_flurry")
		"asura_slam":
			f._kit_ticks = 84 if p2 else 99
			f.force_anim("p2_atk_slam" if p2 else "atk_slam")
		"asura_kick":
			f._kit_ticks = 75 if p2 else 84
			f.force_anim("p2_atk_kick" if p2 else "atk_kick")
		"asura_pillars":
			f._kit_ticks = 79
			f.force_anim("p2_atk_pillar")
		"dahana_beam":
			f._kit_ticks = 111
			f.force_anim("atk_beam")
		"dahana_spin":
			f._kit_ticks = 75
			f.force_anim("atk_spin")
		"dahana_meteor":
			f._kit_ticks = 137
			f.force_anim("atk_meteor")
		"muno_tp_out":
			f._kit_ticks = 50
			f.force_anim("tp_out")
		"muno_swipe":
			f._kit_ticks = 83
			f.force_anim("atk_swipe")
		"muno_blast":
			f._kit_ticks = 92
			f.force_anim("atk_blast")
		"muno_mortar":
			f._kit_ticks = 84
			f.force_anim("atk_mortar")


static func _step_attack_state(f, st: String, tk: int, p2: bool, spd: float, diff: Vector2, tpos: Vector2, fpos: Vector2, arena, hz, target) -> void:
	match st:
		"transform": # 113t
			f.floor_vel = Vector2.ZERO
			if tk <= 0:
				_end_attack(f, 52)

		"asura_flurry": # P1=85t, P2=72t
			var tot: int = 72 if p2 else 85
			var el: int = tot - tk
			f._kit_warn_glow = 0.40 if el < 13 else (0.55 if el >= (tot - 36) and el < (tot - 22) else 0.0)
			var active_lunge: bool = (el >= 13 and el <= tot - 18)
			f.floor_vel = Vector2(float(f.facing) * (155.0 if p2 else 125.0), 0.0) if active_lunge else Vector2.ZERO
			if p2 and active_lunge and el % 5 == 0:
				f.afterimage_ticks = 5
			if el == (14 if not p2 else 12) or el == (28 if not p2 else 24):
				arena.enemy_strike(f, 44.0 if p2 else 34.0)
			elif el == (61 if not p2 else 50): # GIANT double-arm punch frame f11!
				arena.enemy_strike(f, 64.0 if p2 else 50.0)
			if tk <= 0:
				_end_attack(f, randi_range(68, 98) if p2 else randi_range(95, 132))

		"asura_slam": # P1=99t, P2=84t — arms raise -> jump -> CRUSH boulders -> kneel hold!
			var tot_s: int = 84 if p2 else 99
			var el_s: int = tot_s - tk
			f._kit_warn_glow = 0.48 if el_s < (46 if p2 else 52) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_s == (26 if p2 else 30) and hz != null:
				# Early readable ground quake circles!
				var sc_s: Color = Color(1.0, 0.22, 0.28) if p2 else Color(0.86, 0.34, 1.0)
				hz.add_circle_blast(fpos + Vector2(float(f.facing) * 105.0, 0), 98.0, 34 if p2 else 38, 56.0 if p2 else 46.0, "quake", sc_s)
				hz.add_circle_blast(tpos + Vector2(36, 0), 86.0, 42 if p2 else 46, 52.0 if p2 else 42.0, "quake", sc_s)
				hz.add_circle_blast(tpos + Vector2(-88, -22), 82.0, 48 if p2 else 52, 48.0, "quake", sc_s)
			if el_s == (42 if p2 else 49):
				f.height_vel = 340.0
			if tk <= 0:
				_end_attack(f, randi_range(76, 108) if p2 else randi_range(108, 145))

		"asura_kick": # P1=84t, P2=75t — crouch coil -> flying kick lunge -> stand tall!
			var tot_k: int = 75 if p2 else 84
			var el_k: int = tot_k - tk
			f._kit_warn_glow = 0.45 if el_k < 28 else 0.0
			if el_k == 20 and hz != null:
				hz.add_circle_blast(tpos, 74.0, 26, 0.0, "quake", Color(1.0, 0.34, 0.44))
			if el_k == (30 if p2 else 34):
				f.height_vel = 320.0
			if el_k >= (32 if p2 else 36) and el_k <= (52 if p2 else 58):
				f.floor_vel = Vector2(float(f.facing) * (450.0 if p2 else 400.0) * spd, clampf(diff.y * 2.0, -90.0, 90.0))
				if p2 and el_k % 4 == 0:
					f.afterimage_ticks = 5
				if el_k == (44 if p2 else 50):
					arena.enemy_strike(f, 58.0 if p2 else 46.0)
			else:
				f.floor_vel = Vector2.ZERO
			if tk <= 0:
				_end_attack(f, randi_range(70, 102) if p2 else randi_range(98, 134))

		"asura_pillars": # 79t — raise 6 arms summoning 3 blazing gold sky pillars!
			var el_p: int = 79 - tk
			f._kit_warn_glow = 0.60 if el_p < 44 else 0.0
			f.floor_vel = Vector2.ZERO
			if el_p == 18 and hz != null:
				var g_col := Color(1.0, 0.86, 0.24)
				hz.add_circle_blast(tpos, 84.0, 40, 70.0, "pillar", g_col, true)
				hz.add_circle_blast(tpos + Vector2(158.0, -24.0), 80.0, 48, 66.0, "pillar", g_col, true)
				hz.add_circle_blast(tpos + Vector2(-152.0, 30.0), 80.0, 56, 66.0, "pillar", g_col, true)
			if tk <= 0:
				_end_attack(f, randi_range(86, 118))

		"dahana_beam": # 111t — graceful raise -> crimson lane warn -> golden palm seal BLAST!
			var el_b: int = 111 - tk
			f._kit_warn_glow = 0.45 if (el_b >= 22 and el_b < 68) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_b == 26 and hz != null:
				hz.add_lane_beam(fpos + Vector2(float(f.facing) * 28.0, 0.0), float(f.facing), 600.0, 42.0, 42, 54.0 if bool(f.is_boss) else 40.0, Color(1.0, 0.36, 0.12), "beam")
			if tk <= 0:
				_end_attack(f, randi_range(94, 132))
				f._kit_neutral_mode = "retreat"
				f._kit_neutral_ticks = 45

		"dahana_spin": # 75t — windup -> 360 sleeve dance spin -> golden vortex -> settle!
			var el_sp: int = 75 - tk
			f._kit_warn_glow = 0.35 if el_sp < 16 else 0.0
			if el_sp >= 16 and el_sp <= 50:
				f.floor_vel = Vector2(float(f.facing) * 270.0 * spd, clampf(diff.y * 2.2, -90.0, 90.0))
			else:
				f.floor_vel = Vector2.ZERO
			if el_sp == 24 and hz != null:
				hz.add_circle_blast(fpos, 118.0, 12, 36.0 if not bool(f.is_boss) else 46.0, "vortex", Color(1.0, 0.68, 0.16))
			if el_sp == 38:
				arena.enemy_strike(f, 34.0 if not bool(f.is_boss) else 44.0)
			if tk <= 0:
				_end_attack(f, randi_range(88, 124))
				f._kit_neutral_mode = "retreat"
				f._kit_neutral_ticks = 42

		"dahana_meteor": # 137t — hood wrap -> lotus halo burst -> fire tongues!
			var el_m: int = 137 - tk
			f._kit_warn_glow = 0.50 if (el_m >= 38 and el_m < 96) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_m == 56 and hz != null:
				var f_col := Color(1.0, 0.45, 0.12)
				hz.add_circle_blast(tpos, 96.0, 44, 56.0 if bool(f.is_boss) else 40.0, "meteor", f_col)
				hz.add_circle_blast(tpos + Vector2(132.0, 26.0), 84.0, 54, 50.0 if bool(f.is_boss) else 36.0, "meteor", f_col)
			if tk <= 0:
				_end_attack(f, randi_range(98, 138))

		"muno_tp_out": # 50t — melt into blue puddle keeping skull high!
			f.floor_vel = Vector2.ZERO
			f.invuln_ticks = 4
			if tk <= 0:
				f._kit_state = "muno_tp_hide"
				f._kit_ticks = 28
				f.force_anim("tp_skull")

		"muno_tp_hide": # 28t — eerie hovering skull glides silently to flank player!
			var dest_x: float = clampf(tpos.x + (175.0 if tpos.x < fpos.x else -175.0), float(arena._zone_min_x) + 65.0, float(arena._zone_max_x) - 65.0)
			var dest := Vector2(dest_x, clampf(tpos.y, -45.0, 210.0))
			f.global_position = f.global_position.lerp(dest, 0.14)
			f.floor_vel = Vector2.ZERO
			f.invuln_ticks = 4
			if tk <= 0:
				f.global_position = dest
				f.facing = 1.0 if target.global_position.x >= f.global_position.x else -1.0
				f._kit_state = "muno_tp_in"
				f._kit_ticks = 50
				f.force_anim("tp_in")
				if hz != null:
					hz.add_circle_blast(f.global_position, 92.0, 22, 32.0, "water", Color(0.28, 0.78, 1.0))

		"muno_tp_in": # 50t — reform from blue puddle!
			f.floor_vel = Vector2.ZERO
			if tk <= 0:
				_end_attack(f, randi_range(66, 96))

		"muno_swipe": # 83t — coil -> stretched claw whip + red cone sound waves -> pull back!
			var el_sw: int = 83 - tk
			f._kit_warn_glow = 0.42 if el_sw < 40 else 0.0
			f.floor_vel = Vector2(float(f.facing) * 80.0, 0.0) if (el_sw >= 42 and el_sw <= 58) else Vector2.ZERO
			if el_sw == 40 and hz != null:
				hz.add_lane_beam(fpos + Vector2(float(f.facing) * 40.0, 0.0), float(f.facing), 360.0, 56.0, 14, 42.0 if bool(f.is_boss) else 32.0, Color(1.0, 0.22, 0.28), "cone_wave")
			if tk <= 0:
				_end_attack(f, randi_range(86, 122))

		"muno_blast": # 92t — glowing chest ribs -> crackling lightning bolts -> settle!
			var el_bl: int = 92 - tk
			f._kit_warn_glow = 0.52 if (el_bl >= 18 and el_bl < 62) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_bl == 24 and hz != null:
				hz.add_lane_beam(fpos + Vector2(float(f.facing) * 35.0, 0.0), float(f.facing), 540.0, 48.0, 38, 52.0 if bool(f.is_boss) else 38.0, Color(0.32, 0.88, 1.0), "lightning")
			if tk <= 0:
				_end_attack(f, randi_range(96, 134))

		"muno_mortar": # 84t — head dip -> spit water mortar circles!
			var el_mo: int = 84 - tk
			f._kit_warn_glow = 0.40 if el_mo < 42 else 0.0
			f.floor_vel = Vector2.ZERO
			if el_mo == 38 and hz != null:
				var w_col := Color(0.26, 0.80, 1.0)
				hz.add_circle_blast(tpos, 66.0, 40, 40.0 if bool(f.is_boss) else 28.0, "water", w_col)
				hz.add_circle_blast(tpos + Vector2(-112, -28), 60.0, 46, 34.0, "water", w_col)
				hz.add_circle_blast(tpos + Vector2(108, 26), 60.0, 52, 34.0, "water", w_col)
				hz.add_circle_blast(tpos + Vector2(28, -48), 58.0, 58, 32.0, "water", w_col)
				hz.add_circle_blast(tpos + Vector2(-56, 42), 58.0, 62, 32.0, "water", w_col)
			if tk <= 0:
				_end_attack(f, randi_range(92, 128))


static func _end_attack(f, next_cd: int) -> void:
	f._kit_state = ""
	f._kit_warn_glow = 0.0
	f._kit_cd = next_cd
	f._kit_neutral_ticks = 0


static func _idle_of(f) -> String:
	return "p2_idle" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.idle_anim)


static func _walk_of(f) -> String:
	return "p2_walk" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.walk_anim)

extends RefCounted
class_name EnemyBossKits
## Video-accurate Otherworld Legends Boss AI & frame-synced choreography for:
## - Asura (diagonal flame-lightning laser, high-leap dive-kick + crater, 5-6 circle earth-shatter roar, P2 Shadow transform + 5 sky crosshair pillars)
## - Dahana-Gharo (golden bubble shield dome when armor>0, zig-zag star dash + angled crimson carpet fireball bolts, tracking 4-meteor trail, expanding flame nova, vortex spin)
## - Muno Wonda (puddle skull-hover teleport, red cone waves -> electric lightning combo chain, 7-circle mortar rain, giant crimson crosshair ring burst)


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

	# Active attack state machine (FACING LOCKED except explicit blink waypoints!)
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
	# Avoid moonwalking backwards: play hover/idle when retreating against facing!
	var moving_back: bool = (absf(vx) > 8.0 and signf(vx) != float(f.facing))
	if f.floor_vel.length_squared() <= 14.0 or (moving_back and absf(vz) < 22.0):
		f.play_anim(_idle_of(f))
	else:
		f.play_anim(_walk_of(f))


static func _arena_bounds_x(arena) -> Vector2:
	if arena != null and str(arena.arena_mode) == "dungeon":
		return Vector2(float(arena._zone_min_x) + 88.0, float(arena._zone_max_x) - 88.0)
	return Vector2(-432.0, 432.0)


static func _clamp_pos_in_arena(p: Vector2, arena) -> Vector2:
	var bx: Vector2 = _arena_bounds_x(arena)
	return Vector2(clampf(p.x, bx.x, bx.y), clampf(p.y, -26.0, 198.0))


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
	var prev_m: String = str(f.get_meta("_kit_prev_move", ""))
	var options: Array[String] = []
	match str(f.enemy_kit):
		"asura":
			if adx <= 195.0 and adz <= 76.0:
				options.append("asura_flurry")
				options.append("asura_flurry")
			if adx >= 145.0:
				options.append("asura_kick")
				options.append("asura_diag_laser")
				options.append("asura_diag_laser")
			options.append("asura_roar")
			options.append("asura_slam")
			if p2:
				options.append("asura_pillars")
				options.append("asura_pillars")
		"dahana":
			if adx >= 120.0:
				options.append("dahana_dash_barrage")
				options.append("dahana_dash_barrage")
			if adx <= 210.0:
				options.append("dahana_nova")
				options.append("dahana_spin")
			else:
				options.append("dahana_nova")
			options.append("dahana_meteor")
			options.append("dahana_dash_barrage")
		"muno":
			if adx >= 220.0:
				options.append("muno_tp_out")
				options.append("muno_tp_out")
			if adx <= 220.0 and adz <= 82.0:
				options.append("muno_swipe")
				options.append("muno_ring_burst")
			if adx >= 145.0 and adz <= 82.0:
				options.append("muno_blast")
			options.append("muno_mortar")
			if adx <= 215.0:
				options.append("muno_ring_burst")

	# Avoid repeating either of the last 2 moves so bosses showcase their full video repertoire!
	var filt2: Array[String] = []
	var filt1: Array[String] = []
	for op in options:
		if op != last_m:
			filt1.append(op)
			if op != prev_m:
				filt2.append(op)
	var pool: Array[String] = filt2 if not filt2.is_empty() else (filt1 if not filt1.is_empty() else options)
	var pick: String = pool[randi() % pool.size()]
	f.set_meta("_kit_prev_move", last_m)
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
		"asura_diag_laser":
			f._kit_ticks = 64 if p2 else 74
			f.force_anim("p2_atk_pillar" if p2 else "atk_roar")
		"asura_roar":
			f._kit_ticks = 112 if p2 else 128
			f.force_anim("p2_atk_pillar" if p2 else "atk_roar")
		"asura_pillars":
			f._kit_ticks = 108
			f.force_anim("p2_atk_pillar")
		"dahana_dash_barrage":
			f._kit_ticks = 172
			f.force_anim("atk_beam")
		"dahana_beam":
			f._kit_ticks = 111
			f.force_anim("atk_beam")
		"dahana_spin":
			f._kit_ticks = 75
			f.force_anim("atk_spin")
		"dahana_meteor":
			f._kit_ticks = 144
			f.force_anim("atk_meteor")
		"dahana_nova":
			f._kit_ticks = 108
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
			f._kit_ticks = 96
			f.force_anim("atk_mortar")
		"muno_ring_burst":
			f._kit_ticks = 90
			f.force_anim("atk_blast")


static func _fire_dahana_fan(f, tpos: Vector2, arena, hz, spread_deg: float) -> void:
	if hz == null:
		return
	var origin: Vector2 = f.global_position
	var aim_dir: Vector2 = tpos - origin
	if aim_dir.length_squared() < 16.0:
		aim_dir = Vector2(float(f.facing), 0.0)
	else:
		aim_dir = aim_dir.normalized()
	var dmg: float = 42.0 if bool(f.is_boss) else 30.0
	for s_ang in [-spread_deg, spread_deg]:
		var rd: Vector2 = aim_dir.rotated(deg_to_rad(s_ang))
		var end_pt: Vector2 = origin + rd * 740.0
		hz.add_angled_bolt_line(origin, end_pt, 26, dmg, Color(1.0, 0.36, 0.12), "firebolt", 26.0)
	if spread_deg <= 1.0:
		hz.add_angled_bolt_line(origin, origin + aim_dir * 740.0, 26, dmg, Color(1.0, 0.36, 0.12), "firebolt", 28.0)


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
			elif el == (61 if not p2 else 50):
				arena.enemy_strike(f, 64.0 if p2 else 50.0)
			if tk <= 0:
				_end_attack(f, randi_range(68, 98) if p2 else randi_range(95, 132))

		"asura_slam": # P1=99t, P2=84t — double-impact boulder crater shockwave matching Asura 57.19s + 58.51s!
			var tot_s: int = 84 if p2 else 99
			var el_s: int = tot_s - tk
			f._kit_warn_glow = 0.48 if el_s < (46 if p2 else 52) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_s == (26 if p2 else 30) and hz != null:
				var sc_s: Color = Color(1.0, 0.22, 0.28) if p2 else Color(0.86, 0.34, 1.0)
				hz.add_circle_blast(fpos + Vector2(float(f.facing) * 105.0, 0), 102.0, 34 if p2 else 38, 56.0 if p2 else 46.0, "quake", sc_s)
				hz.add_circle_blast(tpos + Vector2(36, 0), 86.0, 42 if p2 else 46, 52.0 if p2 else 42.0, "quake", sc_s)
				hz.add_circle_blast(tpos + Vector2(-88, -22), 82.0, 48 if p2 else 52, 48.0, "quake", sc_s)
			if el_s == (42 if p2 else 49):
				f.height_vel = 360.0
			if el_s == (68 if p2 else 78) and hz != null:
				# Second erupting crater shockwave burst matching Asura 58.51s!
				hz.add_circle_blast(fpos + Vector2(float(f.facing) * 60.0, 8.0), 118.0, 4, 38.0 if p2 else 28.0, "quake", Color(1.0, 0.32, 0.38) if p2 else Color(0.86, 0.34, 1.0))
			if tk <= 0:
				_end_attack(f, randi_range(76, 108) if p2 else randi_range(108, 145))

		"asura_diag_laser": # P1=74t, P2=64t — thin red lock -> jagged orange-white diagonal flame lightning! (Asura 47.0s–48.26s)
			var tot_dl: int = 64 if p2 else 74
			var el_dl: int = tot_dl - tk
			f._kit_warn_glow = 0.52 if el_dl < (28 if p2 else 34) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_dl == 10 and hz != null:
				var dir_dl: Vector2 = tpos - fpos
				if dir_dl.length_squared() < 16.0:
					dir_dl = Vector2(float(f.facing), 0.15)
				dir_dl = dir_dl.normalized()
				var end_dl: Vector2 = fpos + dir_dl * 760.0
				var warn_dl: int = 28 if p2 else 34
				hz.add_angled_bolt_line(fpos + Vector2(float(f.facing) * 24.0, 0.0), end_dl, warn_dl, 62.0 if p2 else 48.0, Color(1.0, 0.42, 0.12), "diag_lightning", 30.0)
			if tk <= 0:
				_end_attack(f, randi_range(72, 104) if p2 else randi_range(96, 132))

		"asura_roar": # P1=128t, P2=112t — walks calmly raising 6 arms, scatters 6 staggered quake boulder circles! (Asura 119.9s–125.7s)
			var tot_r: int = 112 if p2 else 128
			var el_r: int = tot_r - tk
			f._kit_warn_glow = 0.48 if el_r < tot_r - 24 else 0.0
			var bx_r: Vector2 = _arena_bounds_x(arena)
			# Calm menace pace toward opposite side while raising arms
			var pace_dir: float = float(f.facing) * (0.42 if fpos.x > bx_r.x + 80.0 and fpos.x < bx_r.y - 80.0 else -0.42)
			f.floor_vel = Vector2(pace_dir * float(f.data.move_speed_x) * spd, sin(float(el_r) * 0.06) * 28.0)
			if p2 and el_r % 6 == 0:
				f.afterimage_ticks = 4
			var r_step: int = 15 if p2 else 17
			if hz != null and el_r >= 14 and el_r <= 14 + r_step * 5 and (el_r - 14) % r_step == 0:
				var idx_r: int = int((el_r - 14) / r_step)
				var col_r: Color = Color(1.0, 0.22, 0.28) if p2 else Color(0.86, 0.34, 1.0)
				var qp: Vector2 = tpos if idx_r % 2 == 0 else _clamp_pos_in_arena(tpos + Vector2(randf_range(-190.0, 190.0), randf_range(-62.0, 62.0)), arena)
				hz.add_circle_blast(qp, randf_range(76.0, 96.0), 36 if p2 else 42, 50.0 if p2 else 40.0, "quake", col_r)
			if tk <= 0:
				_end_attack(f, randi_range(78, 108) if p2 else randi_range(108, 146))

		"asura_kick": # P1=84t, P2=75t — high-hang leap + tracking red landing ring + boulder slam crater! (Asura 48.68s–59.18s)
			var tot_k: int = 75 if p2 else 84
			var el_k: int = tot_k - tk
			f._kit_warn_glow = 0.45 if el_k < 28 else 0.0
			if el_k == 18 and hz != null:
				hz.add_circle_blast(tpos, 84.0, 38 if p2 else 42, 46.0 if p2 else 36.0, "quake", Color(1.0, 0.34, 0.44))
			if el_k == (28 if p2 else 32):
				f.height_vel = 405.0
			if el_k >= (30 if p2 else 34) and el_k <= (52 if p2 else 58):
				f.floor_vel = Vector2(float(f.facing) * (460.0 if p2 else 410.0) * spd, clampf(diff.y * 2.2, -95.0, 95.0))
				if p2 and el_k % 4 == 0:
					f.afterimage_ticks = 5
				if el_k == (44 if p2 else 50):
					arena.enemy_strike(f, 58.0 if p2 else 46.0)
			else:
				f.floor_vel = Vector2.ZERO
			if tk <= 0:
				_end_attack(f, randi_range(70, 102) if p2 else randi_range(98, 134))

		"asura_pillars": # 108t — P2 Shadow dashes with crimson afterimages raining 5 staggered golden crosshair sky pillars! (Asura 181.6s–187.9s)
			var el_p: int = 108 - tk
			f._kit_warn_glow = 0.60 if el_p < 76 else 0.0
			if el_p >= 12 and el_p <= 76:
				f.floor_vel = Vector2(sin(float(el_p) * 0.09) * 145.0, cos(float(el_p) * 0.07) * 42.0)
				if el_p % 5 == 0:
					f.afterimage_ticks = 5
			else:
				f.floor_vel = Vector2.ZERO
			if hz != null and el_p in [14, 28, 42, 56, 70]:
				var g_col := Color(1.0, 0.86, 0.24)
				var off_idx: int = [14, 28, 42, 56, 70].find(el_p)
				var offsets: Array[Vector2] = [Vector2.ZERO, Vector2(148.0, -24.0), Vector2(-142.0, 28.0), Vector2(46.0, 42.0), Vector2(-68.0, -34.0)]
				var pp: Vector2 = _clamp_pos_in_arena(tpos + offsets[off_idx], arena)
				hz.add_circle_blast(pp, 82.0, 38, 66.0, "pillar", g_col, true)
			if tk <= 0:
				_end_attack(f, randi_range(86, 120))

		"dahana_dash_barrage": # 172t — Zig-zag star dash across 3 arena waypoints firing angled crimson carpet fireball bolts! (Dahana 56.5s–61.5s / 74.5s–77.2s / 120.7s–124.2s)
			var el_db: int = 172 - tk
			f._kit_warn_glow = 0.50 if el_db < 130 else 0.0
			f.floor_vel = Vector2.ZERO
			var bx_d: Vector2 = _arena_bounds_x(arena)
			if el_db in [6, 48, 90]:
				var wp_idx: int = [6, 48, 90].find(el_db)
				var waypoints: Array[Vector2] = [
					Vector2(bx_d.y - 30.0 if tpos.x < (bx_d.x + bx_d.y) * 0.5 else bx_d.x + 30.0, 75.0),
					Vector2((bx_d.x + bx_d.y) * 0.5, -18.0),
					Vector2(bx_d.x + 35.0 if tpos.x >= (bx_d.x + bx_d.y) * 0.5 else bx_d.y - 35.0, 118.0),
				]
				f.global_position = _clamp_pos_in_arena(waypoints[wp_idx], arena)
				f.facing = 1.0 if target.global_position.x >= f.global_position.x else -1.0
				f.afterimage_ticks = 10
				f.afterimage_col = Color(1.0, 0.42, 0.14, 0.72)
				f.force_anim("atk_beam")
				_fire_dahana_fan(f, target.global_position, arena, hz, 12.0 if wp_idx < 2 else 18.0)
			if el_db == 132:
				# Land near mid-range & open a clear punish rest window!
				f.force_anim("idle")
			if tk <= 0:
				_end_attack(f, randi_range(92, 126))
				f._kit_neutral_mode = "pause"
				f._kit_neutral_ticks = 42

		"dahana_beam": # 111t — kept for direct callers / palm laser blast
			var el_b: int = 111 - tk
			f._kit_warn_glow = 0.45 if (el_b >= 22 and el_b < 68) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_b == 26 and hz != null:
				hz.add_lane_beam(fpos + Vector2(float(f.facing) * 28.0, 0.0), float(f.facing), 600.0, 42.0, 42, 54.0 if bool(f.is_boss) else 40.0, Color(1.0, 0.36, 0.12), "beam")
			if tk <= 0:
				_end_attack(f, randi_range(94, 132))
				f._kit_neutral_mode = "retreat"
				f._kit_neutral_ticks = 45

		"dahana_spin": # 75t — graceful 360 sleeve dance spin inside golden vortex halo!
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

		"dahana_meteor": # 144t — glides in golden shield dropping 4 sequential tracking fire meteors! (Dahana 46.5s–52.2s)
			var el_m: int = 144 - tk
			f._kit_warn_glow = 0.50 if (el_m >= 18 and el_m < 118) else 0.0
			# Graceful floating lateral drift while dropping meteors!
			var drift_dir: float = -signf(diff.x) if absf(diff.x) < 170.0 else signf(diff.x)
			f.floor_vel = Vector2(drift_dir * 72.0, sin(float(el_m) * 0.07) * 44.0) if el_m < 116 else Vector2.ZERO
			if hz != null and el_m in [24, 52, 80, 108]:
				var f_col := Color(1.0, 0.45, 0.12)
				hz.add_circle_blast(tpos, 90.0, 38, 52.0 if bool(f.is_boss) else 36.0, "meteor", f_col)
			if tk <= 0:
				_end_attack(f, randi_range(96, 134))

		"dahana_nova": # 108t — huge expanding crimson AoE circle centered on self -> roaring flame nova ring! (Dahana 81.4s–83.2s)
			var el_n: int = 108 - tk
			f._kit_warn_glow = 0.58 if el_n < 58 else 0.0
			f.floor_vel = Vector2.ZERO
			if el_n == 8 and hz != null:
				hz.add_circle_blast(fpos, 185.0, 52, 60.0 if bool(f.is_boss) else 44.0, "flame_nova", Color(1.0, 0.28, 0.10))
			if tk <= 0:
				_end_attack(f, randi_range(96, 130))
				f._kit_neutral_mode = "retreat"
				f._kit_neutral_ticks = 40

		"muno_tp_out": # 50t — melt into blue puddle keeping skull high!
			f.floor_vel = Vector2.ZERO
			f.invuln_ticks = 4
			if tk <= 0:
				f._kit_state = "muno_tp_hide"
				f._kit_ticks = 28
				f.force_anim("tp_skull")

		"muno_tp_hide": # 28t — eerie hovering skull glides silently to flank player!
			var bx_m: Vector2 = _arena_bounds_x(arena)
			var dest_x: float = clampf(tpos.x + (175.0 if tpos.x < fpos.x else -175.0), bx_m.x, bx_m.y)
			var dest := Vector2(dest_x, clampf(tpos.y, -26.0, 198.0))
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

		"muno_swipe": # 83t — red crescent cone waves + video-accurate chain into muno_blast! (Muno 30.8s–32.72s)
			var el_sw: int = 83 - tk
			f._kit_warn_glow = 0.48 if el_sw < 42 else 0.0
			f.floor_vel = Vector2(float(f.facing) * 80.0, 0.0) if (el_sw >= 42 and el_sw <= 58) else Vector2.ZERO
			if el_sw == 40 and hz != null:
				hz.add_lane_beam(fpos + Vector2(float(f.facing) * 40.0, 0.0), float(f.facing), 360.0, 56.0, 14, 42.0 if bool(f.is_boss) else 32.0, Color(1.0, 0.22, 0.28), "cone_wave")
			# Chain cleanly into electric chest blast when player is in front!
			if tk == 12 and absf(diff.x) <= 275.0 and absf(diff.y) <= 95.0 and randf() < 0.65:
				f.facing = 1.0 if diff.x >= 0.0 else -1.0
				f._kit_last_move = "muno_blast"
				f._kit_state = "muno_blast"
				f._kit_ticks = 92
				f.force_anim("atk_blast")
				return
			if tk <= 0:
				_end_attack(f, randi_range(86, 122))

		"muno_blast": # 92t — glowing chest ribs -> crackling blue plasma lightning bolts!
			var el_bl: int = 92 - tk
			f._kit_warn_glow = 0.52 if (el_bl >= 18 and el_bl < 62) else 0.0
			f.floor_vel = Vector2.ZERO
			if el_bl == 24 and hz != null:
				hz.add_lane_beam(fpos + Vector2(float(f.facing) * 35.0, 0.0), float(f.facing), 540.0, 48.0, 38, 52.0 if bool(f.is_boss) else 38.0, Color(0.32, 0.88, 1.0), "lightning")
			if tk <= 0:
				_end_attack(f, randi_range(96, 134))

		"muno_mortar": # 96t — head dip -> 7 staggered scattered red mortar circles erupting into water geysers! (Muno 69.18s–70.58s)
			var el_mo: int = 96 - tk
			f._kit_warn_glow = 0.40 if el_mo < 66 else 0.0
			f.floor_vel = Vector2.ZERO
			if hz != null and el_mo in [18, 25, 32, 39, 46, 53, 60]:
				var w_col := Color(0.26, 0.80, 1.0)
				var m_idx: int = [18, 25, 32, 39, 46, 53, 60].find(el_mo)
				var m_offs: Array[Vector2] = [
					Vector2.ZERO, Vector2(-128, -32), Vector2(120, 26),
					Vector2(42, -52), Vector2(-64, 48), Vector2(165, -24), Vector2(-168, 22),
				]
				var mp: Vector2 = _clamp_pos_in_arena(tpos + m_offs[m_idx], arena)
				hz.add_circle_blast(mp, 56.0, 36, 36.0 if bool(f.is_boss) else 26.0, "water", w_col)
			if tk <= 0:
				_end_attack(f, randi_range(92, 128))

		"muno_ring_burst": # 90t — giant crimson crosshair ring centered on self -> exploding electric shockwave! (Muno 33.68s / 71.70s)
			var el_rb: int = 90 - tk
			f._kit_warn_glow = 0.56 if el_rb < 54 else 0.0
			f.floor_vel = Vector2.ZERO
			if el_rb == 8 and hz != null:
				hz.add_circle_blast(fpos, 178.0, 48, 54.0 if bool(f.is_boss) else 40.0, "crosshair_ring", Color(0.30, 0.86, 1.0))
			if tk <= 0:
				_end_attack(f, randi_range(94, 130))


static func _end_attack(f, next_cd: int) -> void:
	f._kit_state = ""
	f._kit_warn_glow = 0.0
	f._kit_cd = next_cd
	f._kit_neutral_ticks = 0


static func _idle_of(f) -> String:
	return "p2_idle" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.idle_anim)


static func _walk_of(f) -> String:
	return "p2_walk" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.walk_anim)

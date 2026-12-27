extends RefCounted
class_name EnemyBossKits
## Video-synced AI & attack choreography for Asura, Dahana-Gharo, and Muno Wonda.
## Every state duration matches the exact timeline action frame count * duration (no desync!).


static func step_kit(f, _dt: float) -> void:
	var arena = f.arena
	var target = f.ai_target
	if arena == null or target == null or not is_instance_valid(target) or bool(target.dead):
		f.floor_vel = Vector2.ZERO
		f.play_anim(_idle_of(f))
		return

	var hz = arena._hazards_layer if arena.get("_hazards_layer") != null else null
	var tpos: Vector2 = target.global_position
	var fpos: Vector2 = f.global_position
	var diff: Vector2 = tpos - fpos
	var adx: float = absf(diff.x)
	var adz: float = absf(diff.y)
	var spd: float = float(f.ai_speed_mult)

	# Asura Phase 2 Shadow/Crimson transformation (16 frames * 4 = 64 ticks matching R11!)
	if str(f.enemy_kit) == "asura" and not bool(f._kit_phase2) and (int(f.boss_phase) >= 2 or float(f.hp) <= float(f.max_hp) * 0.50):
		f._kit_phase2 = true
		f.boss_phase = 2
		f._kit_state = "transform"
		f._kit_ticks = 64
		f.invuln_ticks = 70
		f.floor_vel = Vector2.ZERO
		f.force_anim("transform")
		if bool(f.is_boss):
			if not bool(f._phase2_triggered):
				f._phase2_triggered = true
				arena.on_boss_phase2(f)
		else:
			arena.spawn_callout(fpos + Vector2(0, -145), "HẮC ẢNH TU LA!", Color(1.0, 0.28, 0.36))
			arena.trigger_flash(Color(1.0, 0.16, 0.20, 0.32), 8)
		return

	# Ongoing attack state (durations match exact JSON action ticks!)
	if not str(f._kit_state).is_empty():
		f._kit_ticks = int(f._kit_ticks) - 1
		var st: String = str(f._kit_state)
		var tk: int = int(f._kit_ticks)
		match st:
			"transform":
				f.floor_vel = Vector2.ZERO
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 18
					f.force_anim(_idle_of(f))

			"asura_flurry": # R02/R15: 45t / 42t
				f.floor_vel = Vector2(float(f.facing) * 165.0, 0.0) if (tk <= 34 and tk >= 12) else Vector2.ZERO
				if bool(f._kit_phase2) and tk % 5 == 0 and tk >= 12:
					f.afterimage_ticks = 6
				if tk == 28 or tk == 14:
					arena.enemy_strike(f, 52.0 if bool(f._kit_phase2) else 40.0)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 38 if bool(f._kit_phase2) else 56

			"asura_slam": # R04/R17: 48t / 45t — leap straight up, slam shattering boulder craters!
				f.floor_vel = Vector2.ZERO
				if tk == 28:
					f.height_vel = 360.0
				if tk == 14 and hz != null:
					var slam_c: Color = Color(1.0, 0.22, 0.28) if bool(f._kit_phase2) else Color(0.86, 0.34, 1.0)
					hz.add_circle_blast(fpos + Vector2(float(f.facing) * 95.0, 0), 96.0, 26, 56.0 if bool(f._kit_phase2) else 46.0, "quake", slam_c)
					hz.add_circle_blast(tpos + Vector2(36, 0), 86.0, 34, 52.0 if bool(f._kit_phase2) else 42.0, "quake", slam_c)
					hz.add_circle_blast(tpos + Vector2(-88, -22), 82.0, 40, 48.0, "quake", slam_c)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 48 if bool(f._kit_phase2) else 66

			"asura_kick": # R07/R20: 42t — jump high, dive diagonally with flying kick!
				if tk == 36:
					f.height_vel = 320.0
					if hz != null:
						hz.add_circle_blast(tpos, 72.0, 20, 0.0, "quake", Color(1.0, 0.35, 0.45))
				if tk <= 28 and tk >= 10:
					f.floor_vel = Vector2(float(f.facing) * 460.0 * spd, clampf(diff.y * 2.4, -100.0, 100.0))
					if bool(f._kit_phase2) and tk % 4 == 0:
						f.afterimage_ticks = 5
					if tk == 16:
						arena.enemy_strike(f, 58.0 if bool(f._kit_phase2) else 46.0)
				else:
					f.floor_vel = Vector2.ZERO
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 44 if bool(f._kit_phase2) else 64

			"asura_pillars": # R19: 48t — raise 6 arms summoning 3 blazing gold sky pillars!
				f.floor_vel = Vector2.ZERO
				if tk == 34 and hz != null:
					var g_col := Color(1.0, 0.86, 0.24)
					hz.add_circle_blast(tpos, 82.0, 34, 72.0, "pillar", g_col, true)
					hz.add_circle_blast(tpos + Vector2(155.0, -24.0), 78.0, 42, 68.0, "pillar", g_col, true)
					hz.add_circle_blast(tpos + Vector2(-150.0, 30.0), 78.0, 50, 68.0, "pillar", g_col, true)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 58

			"dahana_spin": # R07: 45t — 360 sleeve dance spin + golden vortex ring!
				if tk <= 36 and tk >= 12:
					f.floor_vel = Vector2(float(f.facing) * 290.0 * spd, clampf(diff.y * 2.5, -100.0, 100.0))
				else:
					f.floor_vel = Vector2.ZERO
				if tk == 28 and hz != null:
					hz.add_circle_blast(fpos, 118.0, 10, 38.0 if not bool(f.is_boss) else 48.0, "vortex", Color(1.0, 0.68, 0.16))
				if tk == 14:
					arena.enemy_strike(f, 36.0 if not bool(f.is_boss) else 46.0)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 54

			"dahana_beam": # R05+R06: 57t — raise palm seal, fire twin-tone crimson flame lane beam!
				f.floor_vel = Vector2.ZERO
				if tk == 40 and hz != null:
					hz.add_lane_beam(fpos + Vector2(float(f.facing) * 28.0, 0.0), float(f.facing), 600.0, 42.0, 26, 56.0 if bool(f.is_boss) else 40.0, Color(1.0, 0.36, 0.12), "beam")
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 62

			"dahana_meteor": # R09+R10: 54t — hood wrap -> lotus glyph erupts fire meteor plumes!
				f.floor_vel = Vector2.ZERO
				if tk == 36 and hz != null:
					var f_col := Color(1.0, 0.45, 0.12)
					hz.add_circle_blast(tpos, 94.0, 36, 58.0 if bool(f.is_boss) else 42.0, "meteor", f_col)
					hz.add_circle_blast(tpos + Vector2(130.0, 26.0), 82.0, 44, 52.0 if bool(f.is_boss) else 38.0, "meteor", f_col)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 68

			"muno_tp_out": # R01: 30t — sink smoothly into puddle (skull stays at head height!)
				f.floor_vel = Vector2.ZERO
				f.invuln_ticks = 4
				if tk <= 0:
					var dest_x: float = clampf(tpos.x + (165.0 if tpos.x < fpos.x else -165.0), float(arena._zone_min_x) + 60.0, float(arena._zone_max_x) - 60.0)
					f.global_position = Vector2(dest_x, clampf(tpos.y, -45.0, 210.0))
					f.facing = 1.0 if target.global_position.x >= f.global_position.x else -1.0
					f._kit_state = "muno_tp_in"
					f._kit_ticks = 30
					f.force_anim("tp_in")
					if hz != null:
						hz.add_circle_blast(f.global_position, 92.0, 18, 32.0, "water", Color(0.28, 0.78, 1.0))

			"muno_tp_in": # R02: 30t — emerge from blue puddle!
				f.floor_vel = Vector2.ZERO
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 28

			"muno_swipe": # R06: 44t — long-arm claw whip + red cone sound waves!
				f.floor_vel = Vector2(float(f.facing) * 85.0, 0.0) if (tk <= 26 and tk >= 12) else Vector2.ZERO
				if tk == 20 and hz != null:
					hz.add_lane_beam(fpos + Vector2(float(f.facing) * 40.0, 0.0), float(f.facing), 360.0, 56.0, 12, 42.0 if bool(f.is_boss) else 32.0, Color(1.0, 0.22, 0.28), "cone_wave")
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 48

			"muno_mortar": # R08: 52t — rain 6 small red water mortar circles across floor!
				f.floor_vel = Vector2.ZERO
				if tk == 36 and hz != null:
					var w_col := Color(0.26, 0.80, 1.0)
					hz.add_circle_blast(tpos, 66.0, 32, 40.0 if bool(f.is_boss) else 28.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(-110, -28), 60.0, 38, 34.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(105, 26), 60.0, 42, 34.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(28, -46), 58.0, 46, 32.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(-55, 42), 58.0, 50, 32.0, "water", w_col)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 64

			"muno_blast": # R10 reversed: 40t — open glowing ribs -> crackling blue lightning beam!
				f.floor_vel = Vector2.ZERO
				if tk == 28 and hz != null:
					hz.add_lane_beam(fpos + Vector2(float(f.facing) * 35.0, 0.0), float(f.facing), 540.0, 48.0, 18, 52.0 if bool(f.is_boss) else 38.0, Color(0.32, 0.88, 1.0), "lightning")
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 58
		return

	# Always face player cleanly when neutral!
	f.facing = 1.0 if diff.x >= 0.0 else -1.0
	f._kit_cd = maxi(0, int(f._kit_cd) - 1)
	if int(f._kit_cd) <= 0:
		match str(f.enemy_kit):
			"asura":
				var roll := randf()
				if bool(f._kit_phase2) and roll < 0.36:
					f._kit_state = "asura_pillars"
					f._kit_ticks = 48
					f.force_anim("p2_atk_pillar")
					return
				elif adx <= 165.0 and adz <= 64.0 and roll < 0.72:
					f._kit_state = "asura_flurry"
					f._kit_ticks = 42 if bool(f._kit_phase2) else 45
					f.force_anim("p2_atk_flurry" if bool(f._kit_phase2) else "atk_flurry")
					return
				elif adx >= 165.0 and roll < 0.68:
					f._kit_state = "asura_kick"
					f._kit_ticks = 42
					f.force_anim("p2_atk_kick" if bool(f._kit_phase2) else "atk_kick")
					return
				else:
					f._kit_state = "asura_slam"
					f._kit_ticks = 45 if bool(f._kit_phase2) else 48
					f.force_anim("p2_atk_slam" if bool(f._kit_phase2) else "atk_slam")
					return
			"dahana":
				var droll := randf()
				if adz <= 70.0 and adx >= 150.0 and droll < 0.55:
					f._kit_state = "dahana_beam"
					f._kit_ticks = 57
					f.force_anim("atk_beam")
					return
				elif adx <= 170.0 and adz <= 66.0 and droll < 0.76:
					f._kit_state = "dahana_spin"
					f._kit_ticks = 45
					f.force_anim("atk_spin")
					return
				else:
					f._kit_state = "dahana_meteor"
					f._kit_ticks = 54
					f.force_anim("atk_meteor")
					return
			"muno":
				var mroll := randf()
				if adx > 265.0 and mroll < 0.52:
					f._kit_state = "muno_tp_out"
					f._kit_ticks = 30
					f.force_anim("tp_out")
					return
				elif adx <= 210.0 and adz <= 62.0 and mroll < 0.54:
					f._kit_state = "muno_swipe"
					f._kit_ticks = 44
					f.force_anim("atk_swipe")
					return
				elif adx >= 145.0 and adz <= 70.0 and mroll < 0.80:
					f._kit_state = "muno_blast"
					f._kit_ticks = 40
					f.force_anim("atk_blast")
					return
				else:
					f._kit_state = "muno_mortar"
					f._kit_ticks = 52
					f.force_anim("atk_mortar")
					return

	var stop_x := 118.0 if str(f.enemy_kit) != "dahana" else 225.0
	var tx := signf(diff.x) * (float(f.data.move_speed_x) * 0.64 * spd) if adx > stop_x else 0.0
	var tz := signf(diff.y) * (float(f.data.move_speed_z) * 0.76 * spd) if adz > 18.0 else 0.0
	f.floor_vel = Vector2(tx, tz)
	f.play_anim(_walk_of(f) if f.floor_vel.length_squared() > 12.0 else _idle_of(f))


static func _idle_of(f) -> String:
	return "p2_idle" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.idle_anim)


static func _walk_of(f) -> String:
	return "p2_walk" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.walk_anim)

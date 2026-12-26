extends RefCounted
class_name EnemyBossKits
## Modular AI & attack choreography for the 3 Otherworld Legends enemies:
## - "asura": Phase 1 flurry/slam/flying kick; Phase 2 (<50% HP) transforms into Shadow/Crimson Asura + Sky Pillars!
## - "dahana": Flame whirlwind spin, crimson Z-lane laser beam, golden halo meteor eruptions!
## - "muno": Puddle sink teleport, long-arm claw swipe, mortar splash rain, electric shockwave!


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

	# Asura Phase 2 Shadow/Crimson transformation check!
	if str(f.enemy_kit) == "asura" and not bool(f._kit_phase2) and (int(f.boss_phase) >= 2 or float(f.hp) <= float(f.max_hp) * 0.50):
		f._kit_phase2 = true
		f.boss_phase = 2
		f._kit_state = "transform"
		f._kit_ticks = 58
		f.invuln_ticks = 64
		f.floor_vel = Vector2.ZERO
		f.force_anim("transform")
		if bool(f.is_boss):
			if not bool(f._phase2_triggered):
				f._phase2_triggered = true
				arena.on_boss_phase2(f)
		else:
			arena.spawn_callout(fpos + Vector2(0, -135), "HẮC ẢNH TU LA!", Color(1.0, 0.28, 0.36))
			arena.trigger_flash(Color(1.0, 0.16, 0.20, 0.32), 8)
		return

	# Execute ongoing kit state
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
			"asura_flurry":
				f.floor_vel = Vector2(float(f.facing) * 145.0, 0.0) if tk > 16 else Vector2.ZERO
				if tk == 28 or tk == 14:
					arena.enemy_strike(f, 52.0 if bool(f._kit_phase2) else 40.0)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 42 if bool(f._kit_phase2) else 62
			"asura_slam":
				f.floor_vel = Vector2.ZERO
				if tk == 36:
					f.height_vel = 290.0
				if tk == 22 and hz != null:
					var slam_c: Color = Color(1.0, 0.22, 0.28) if bool(f._kit_phase2) else Color(0.86, 0.32, 1.0)
					hz.add_circle_blast(fpos + Vector2(float(f.facing) * 95.0, 0), 96.0, 34, 58.0 if bool(f._kit_phase2) else 46.0, "quake", slam_c)
					hz.add_circle_blast(tpos + Vector2(40, 0), 86.0, 42, 54.0 if bool(f._kit_phase2) else 42.0, "quake", slam_c)
					hz.add_circle_blast(tpos + Vector2(-90, -24), 80.0, 48, 50.0, "quake", slam_c)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 52 if bool(f._kit_phase2) else 72
			"asura_kick":
				if tk == 38:
					f.height_vel = 310.0
				if tk <= 32 and tk >= 14:
					f.floor_vel = Vector2(float(f.facing) * 430.0 * spd, clampf(diff.y * 2.0, -90.0, 90.0))
					if tk == 22:
						arena.enemy_strike(f, 56.0 if bool(f._kit_phase2) else 44.0)
				else:
					f.floor_vel = Vector2.ZERO
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 48 if bool(f._kit_phase2) else 68
			"asura_pillars":
				f.floor_vel = Vector2.ZERO
				if tk == 38 and hz != null:
					var g_col := Color(1.0, 0.84, 0.24)
					hz.add_circle_blast(tpos, 82.0, 38, 72.0, "pillar", g_col, true)
					hz.add_circle_blast(tpos + Vector2(150.0, -26.0), 78.0, 46, 68.0, "pillar", g_col, true)
					hz.add_circle_blast(tpos + Vector2(-145.0, 32.0), 78.0, 52, 68.0, "pillar", g_col, true)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 64
			"dahana_spin":
				if tk > 14:
					f.floor_vel = Vector2(float(f.facing) * 280.0 * spd, clampf(diff.y * 2.4, -100.0, 100.0))
				else:
					f.floor_vel = Vector2.ZERO
				if tk == 32 or tk == 18:
					arena.enemy_strike(f, 38.0 if not bool(f.is_boss) else 46.0)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 58
			"dahana_beam":
				f.floor_vel = Vector2.ZERO
				if tk == 44 and hz != null:
					hz.add_lane_beam(fpos + Vector2(float(f.facing) * 30.0, 0.0), float(f.facing), 580.0, 42.0, 36, 56.0 if bool(f.is_boss) else 40.0, Color(1.0, 0.36, 0.14))
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 68
			"dahana_meteor":
				f.floor_vel = Vector2.ZERO
				if tk == 42 and hz != null:
					var f_col := Color(1.0, 0.45, 0.12)
					hz.add_circle_blast(tpos, 94.0, 40, 58.0 if bool(f.is_boss) else 42.0, "meteor", f_col)
					hz.add_circle_blast(tpos + Vector2(130.0, 28.0), 82.0, 48, 52.0 if bool(f.is_boss) else 38.0, "meteor", f_col)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 76
			"muno_tp_out":
				f.floor_vel = Vector2.ZERO
				f.invuln_ticks = 4
				if tk <= 0:
					var dest_x: float = clampf(tpos.x + (155.0 if tpos.x < fpos.x else -155.0), float(arena._zone_min_x) + 60.0, float(arena._zone_max_x) - 60.0)
					f.global_position = Vector2(dest_x, clampf(tpos.y, -45.0, 210.0))
					f.facing = 1.0 if target.global_position.x >= f.global_position.x else -1.0
					f._kit_state = "muno_tp_in"
					f._kit_ticks = 26
					f.force_anim("tp_in")
					if hz != null:
						hz.add_circle_blast(f.global_position, 92.0, 20, 32.0, "water", Color(0.28, 0.78, 1.0))
			"muno_tp_in":
				f.floor_vel = Vector2.ZERO
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 32
			"muno_swipe":
				f.floor_vel = Vector2(float(f.facing) * 90.0, 0.0) if tk > 18 else Vector2.ZERO
				if tk == 20:
					arena.enemy_strike(f, 48.0 if bool(f.is_boss) else 34.0)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 52
			"muno_mortar":
				f.floor_vel = Vector2.ZERO
				if tk == 34 and hz != null:
					var w_col := Color(0.26, 0.80, 1.0)
					hz.add_circle_blast(tpos, 68.0, 34, 42.0 if bool(f.is_boss) else 30.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(-95, -30), 64.0, 40, 38.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(95, 28), 64.0, 44, 38.0, "water", w_col)
					hz.add_circle_blast(tpos + Vector2(20, -48), 62.0, 48, 36.0, "water", w_col)
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 68
			"muno_blast":
				f.floor_vel = Vector2.ZERO
				if tk == 24 and hz != null:
					hz.add_circle_blast(fpos, 145.0, 26, 52.0 if bool(f.is_boss) else 36.0, "water", Color(0.35, 0.90, 1.0))
				if tk <= 0:
					f._kit_state = ""
					f._kit_cd = 62
		return

	# Cooldown & face player
	f.facing = 1.0 if diff.x >= 0.0 else -1.0
	f._kit_cd = maxi(0, int(f._kit_cd) - 1)
	if int(f._kit_cd) <= 0:
		match str(f.enemy_kit):
			"asura":
				var roll := randf()
				if bool(f._kit_phase2) and roll < 0.36:
					f._kit_state = "asura_pillars"
					f._kit_ticks = 52
					f.force_anim("p2_atk_pillar")
					return
				elif adx <= 155.0 and adz <= 64.0 and roll < 0.72:
					f._kit_state = "asura_flurry"
					f._kit_ticks = 42
					f.force_anim("p2_atk_flurry" if bool(f._kit_phase2) else "atk_flurry")
					return
				elif adx >= 165.0 and roll < 0.65:
					f._kit_state = "asura_kick"
					f._kit_ticks = 46
					f.force_anim("p2_atk_kick" if bool(f._kit_phase2) else "atk_kick")
					return
				else:
					f._kit_state = "asura_slam"
					f._kit_ticks = 50
					f.force_anim("p2_atk_slam" if bool(f._kit_phase2) else "atk_slam")
					return
			"dahana":
				var droll := randf()
				if adz <= 68.0 and adx >= 150.0 and droll < 0.55:
					f._kit_state = "dahana_beam"
					f._kit_ticks = 54
					f.force_anim("atk_beam")
					return
				elif adx <= 165.0 and adz <= 66.0 and droll < 0.75:
					f._kit_state = "dahana_spin"
					f._kit_ticks = 46
					f.force_anim("atk_spin")
					return
				else:
					f._kit_state = "dahana_meteor"
					f._kit_ticks = 56
					f.force_anim("atk_meteor")
					return
			"muno":
				var mroll := randf()
				if adx > 260.0 and mroll < 0.52:
					f._kit_state = "muno_tp_out"
					f._kit_ticks = 28
					f.force_anim("tp_out")
					return
				elif adx <= 185.0 and adz <= 62.0 and mroll < 0.55:
					f._kit_state = "muno_swipe"
					f._kit_ticks = 38
					f.force_anim("atk_swipe")
					return
				elif adx <= 155.0 and mroll < 0.78:
					f._kit_state = "muno_blast"
					f._kit_ticks = 38
					f.force_anim("atk_blast")
					return
				else:
					f._kit_state = "muno_mortar"
					f._kit_ticks = 48
					f.force_anim("atk_mortar")
					return

	# Approach movement
	var stop_x := 115.0 if str(f.enemy_kit) != "dahana" else 220.0
	var tx := signf(diff.x) * (float(f.data.move_speed_x) * 0.62 * spd) if adx > stop_x else 0.0
	var tz := signf(diff.y) * (float(f.data.move_speed_z) * 0.74 * spd) if adz > 18.0 else 0.0
	f.floor_vel = Vector2(tx, tz)
	f.play_anim(_walk_of(f) if f.floor_vel.length_squared() > 12.0 else _idle_of(f))


static func _idle_of(f) -> String:
	return "p2_idle" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.idle_anim)


static func _walk_of(f) -> String:
	return "p2_walk" if (str(f.enemy_kit) == "asura" and bool(f._kit_phase2)) else str(f.data.walk_anim)

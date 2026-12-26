extends RefCounted
class_name GojoMoveset
## 100% TRUE Shinjuku Gojo Satoru moveset matching TC_Gojo_Satoru.cns / Specials.cns / Supers.cns.
## Every action ID & frame index matches gojo_exact_frames.tres (exact MUGEN 1.1 offsets!).

static func get_moves() -> Dictionary:
	return {
		"combo1": {
			# A - 1 (Action 200, 7f)
			"cancel_from": 4,
			"events": {
				0: {"vel_x": 160.0, "sfx": "snd_0_13.wav"},
				1: {"ghost": true, "vel_x": 220.0},
				2: {
					"hitbox": {"on": true, "dmg": 11.0, "kb": 110.0, "lz": 0.0, "rx": 58.0},
					"vfx": {"ox": 56.0, "oy": -42.0, "color": Color(0.28, 0.72, 1.0), "radius": 88.0},
					"sfx": "snd_0_37.wav",
					"shake": [5.5, 0.11],
					"hitstop": 0.045,
				},
				4: {"hitbox": {"on": false}},
			},
		},
		"combo2": {
			# A - 2 (Action 201, 8f)
			"cancel_from": 4,
			"events": {
				0: {"ghost": true, "vel_x": 240.0, "sfx": "snd_0_41.wav"},
				2: {
					"hitbox": {"on": true, "dmg": 13.0, "kb": 130.0, "lz": 25.0, "rx": 62.0},
					"vfx": {"ox": 60.0, "oy": -44.0, "color": Color(0.22, 0.62, 1.0), "radius": 102.0},
					"sfx": "snd_0_42.wav",
					"shake": [7.0, 0.13],
					"hitstop": 0.055,
				},
				5: {"hitbox": {"on": false}},
			},
		},
		"combo3": {
			# A - 3 (Action 202, 6f)
			"cancel_from": 4,
			"events": {
				0: {"ghost": true, "vel_x": 260.0, "sfx": "snd_0_44.wav"},
				2: {
					"hitbox": {"on": true, "dmg": 18.0, "kb": 260.0, "lz": 130.0, "rx": 72.0},
					"vfx": {"ox": 68.0, "oy": -46.0, "color": Color(0.32, 0.72, 1.0), "radius": 135.0},
					"ring": {"ox": 48.0, "color": Color(0.35, 0.72, 1.0), "rx": 175.0},
					"flash": [Color(0.68, 0.85, 1.0), 0.2, 0.12],
					"zoom": [1.22, 0.26],
					"shake": [12.0, 0.22],
					"hitstop": 0.075,
					"sfx": "snd_0_51.wav",
				},
				5: {"hitbox": {"on": false}},
			},
		},
		"combo4": {
			# A - 4 (Action 203, 7f)
			"cancel_from": 5,
			"events": {
				0: {"ghost": true, "vel_x": 320.0},
				3: {
					"hitbox": {"on": true, "dmg": 26.0, "kb": 380.0, "lz": 200.0, "rx": 82.0},
					"vfx": {"ox": 74.0, "oy": -48.0, "color": Color(0.78, 0.28, 1.0), "radius": 155.0},
					"ring": {"ox": 54.0, "color": Color(0.75, 0.3, 1.0), "rx": 210.0},
					"flash": [Color(0.82, 0.55, 1.0), 0.26, 0.14],
					"zoom": [1.26, 0.3],
					"shake": [15.0, 0.26],
					"hitstop": 0.09,
					"sfx": "snd_0_51.wav",
				},
				6: {"hitbox": {"on": false}},
			},
		},
		"air_launcher": {
			# B - 1 (Action 205, 6f)
			"cancel_from": 4,
			"events": {
				0: {"ghost": true, "vel_z": 450.0, "vel_x": 160.0, "sfx": "snd_0_61.wav"},
				2: {
					"hitbox": {"on": true, "dmg": 19.0, "kb": 95.0, "lz": 460.0, "rx": 68.0},
					"vfx": {"ox": 52.0, "oy": -56.0, "color": Color(0.25, 0.82, 1.0), "radius": 122.0},
					"ring": {"ox": 16.0, "color": Color(0.25, 0.85, 1.0), "rx": 145.0},
					"zoom": [1.2, 0.24],
					"shake": [10.0, 0.2],
					"hitstop": 0.07,
					"sfx": "snd_0_62.wav",
				},
				5: {"hitbox": {"on": false}},
			},
		},
		"skill": {
			# Reversal: Red - Start (Action 1000, 9f) -> chains seamlessly to skill_end (1001, 6f)!
			"cancel_from": 7,
			"next": "skill_end",
			"events": {
				0: {"sfx": "snd_0_112.wav", "ghost": true},
				1: {"vfx": {"ox": 38.0, "oy": -48.0, "color": Color(1.0, 0.15, 0.28), "radius": 82.0}},
				4: {
					"projectile": {
						"shape": 0,
						"speed": 560.0,
						"damage": 34.0,
						"knockback": 390.0,
						"launch_z": 195.0,
						"radius": 48.0,
						"color_main": Color(1.0, 0.12, 0.26),
						"color_core": Color(1.0, 0.92, 0.92),
						"lifetime": 1.15,
						"real_vfx_scene": "res://scenes/vfx/VFXGojoLimitless.tscn",
						"real_vfx_anim": "red_orb",
					},
					"vfx": {"ox": 60.0, "oy": -46.0, "color": Color(1.0, 0.15, 0.28), "radius": 150.0},
					"ring": {"ox": 30.0, "color": Color(1.0, 0.18, 0.28), "rx": 195.0},
					"flash": [Color(1.0, 0.2, 0.28), 0.26, 0.14],
					"zoom": [1.22, 0.28],
					"shake": [12.0, 0.22],
					"vel_x": -110.0,
					"sfx": "snd_0_115.wav",
				},
			},
		},
		"skill_end": {
			# Reversal: Red - Remate (Action 1001, 6f)
			"cancel_from": 5,
			"events": {
				0: {"sfx": "snd_0_116.wav"},
				2: {"vfx": {"ox": 70.0, "oy": -44.0, "color": Color(1.0, 0.18, 0.26), "radius": 145.0}},
			},
		},
		"skill2": {
			# Amplification Technique: Lapse Blue - Start (1003, 6f) -> skill2_end (1005, 6f)!
			"cancel_from": 5,
			"next": "skill2_end",
			"events": {
				0: {"sfx": "snd_0_155.wav", "ghost": true, "vel_x": 80.0},
				1: {"sfx": "snd_0_5.wav", "vfx": {"ox": 46.0, "oy": -48.0, "color": Color(0.18, 0.72, 1.0), "radius": 92.0}},
				2: {
					"projectile": {
						"shape": 0,
						"speed": 260.0,
						"damage": 14.0,
						"knockback": 35.0,
						"launch_z": 110.0,
						"radius": 62.0,
						"color_main": Color(0.14, 0.68, 1.0),
						"color_core": Color(0.92, 0.99, 1.0),
						"lifetime": 1.45,
						"multi_hit": true,
						"pull_force": 380.0,
						"real_vfx_scene": "res://scenes/vfx/VFXGojoLimitless.tscn",
						"real_vfx_anim": "blue_vortex",
					},
					"ring": {"ox": 72.0, "color": Color(0.18, 0.8, 1.0), "rx": 215.0},
					"flash": [Color(0.22, 0.78, 1.0), 0.22, 0.14],
					"zoom": [1.22, 0.3],
					"shake": [11.0, 0.24],
					"sfx": "snd_0_60.wav",
				},
				4: {"sfx": "snd_0_27.wav"},
			},
		},
		"skill2_end": {
			# Amplification Technique: Lapse Blue - Remate (Action 1005, 6f)
			"cancel_from": 5,
			"events": {
				0: {"sfx": "snd_0_59.wav", "ghost": true},
				2: {
					"vfx": {"ox": 68.0, "oy": -42.0, "color": Color(0.16, 0.75, 1.0), "radius": 140.0},
					"ring": {"ox": 68.0, "color": Color(0.2, 0.82, 1.0), "rx": 200.0},
					"sfx": "snd_0_35.wav",
				},
			},
		},
		"skill3": {
			# Rough Combo - Start (1012, 6f) -> skill3_mid (1013, 24f) -> skill3_end (1014, 6f) = 36f!
			"cancel_from": 99,
			"next": "skill3_mid",
			"events": {
				0: {"ghost": true, "vel_x": 360.0, "sfx": "snd_0_41.wav"},
				2: {"hitbox": {"on": true, "dmg": 12.0, "kb": 90.0, "lz": 0.0, "rx": 66.0}, "vfx": {"ox": 56.0, "oy": -42.0, "color": Color(0.25, 0.72, 1.0), "radius": 100.0}},
				5: {"hitbox": {"on": false}},
			},
		},
		"skill3_mid": {
			# Rough Combo - Combeado (1013, 24f)
			"cancel_from": 99,
			"next": "skill3_end",
			"events": {
				2: {"ghost": true, "hitbox": {"on": true, "dmg": 8.0, "kb": 60.0, "lz": 20.0, "rx": 68.0}, "sfx": "snd_0_37.wav"},
				6: {"hitbox": {"on": true, "dmg": 8.0, "kb": 60.0, "lz": 20.0, "rx": 68.0}, "vfx": {"ox": 58.0, "oy": -44.0, "color": Color(0.32, 0.78, 1.0), "radius": 96.0}},
				10: {"ghost": true, "hitbox": {"on": true, "dmg": 9.0, "kb": 70.0, "lz": 40.0, "rx": 70.0}, "sfx": "snd_0_42.wav"},
				14: {"hitbox": {"on": true, "dmg": 10.0, "kb": 80.0, "lz": 60.0, "rx": 70.0}, "vfx": {"ox": 62.0, "oy": -44.0, "color": Color(0.45, 0.65, 1.0), "radius": 110.0}},
				18: {"hitbox": {"on": true, "dmg": 10.0, "kb": 80.0, "lz": 80.0, "rx": 72.0}, "sfx": "snd_0_44.wav"},
				22: {"hitbox": {"on": false}},
			},
		},
		"skill3_end": {
			# Rough Combo - Remate (1014, 6f)
			"cancel_from": 5,
			"events": {
				1: {"ghost": true, "vel_x": 220.0},
				2: {
					"hitbox": {"on": true, "dmg": 22.0, "kb": 340.0, "lz": 180.0, "rx": 82.0},
					"vfx": {"ox": 74.0, "oy": -46.0, "color": Color(0.75, 0.3, 1.0), "radius": 160.0},
					"ring": {"ox": 56.0, "color": Color(0.35, 0.78, 1.0), "rx": 220.0},
					"flash": [Color(0.75, 0.88, 1.0), 0.25, 0.14],
					"shake": [14.0, 0.25],
					"sfx": "snd_0_51.wav",
				},
				5: {"hitbox": {"on": false}},
			},
		},
		"ultimate": {
			# Hollow Purple (Action 2916, 9f)
			"cancel_from": 99,
			"events": {
				0: {"domain": [Color(0.03, 0.01, 0.14, 0.9), 2.3], "sfx": "snd_0_151.wav"},
				2: {"vfx": {"ox": -44.0, "oy": -54.0, "color": Color(0.18, 0.68, 1.0), "radius": 105.0}, "ghost": true},
				4: {"vfx": {"ox": 44.0, "oy": -54.0, "color": Color(1.0, 0.15, 0.25), "radius": 105.0}, "sfx": "snd_0_175.wav"},
				6: {
					"projectile": {
						"shape": 3,
						"speed": 380.0,
						"damage": 22.0,
						"knockback": 220.0,
						"launch_z": 210.0,
						"radius": 78.0,
						"color_main": Color(0.75, 0.2, 1.0),
						"color_core": Color(1.0, 0.94, 1.0),
						"lifetime": 1.65,
						"multi_hit": true,
					},
					"vfx": {"ox": 62.0, "oy": -48.0, "color": Color(0.8, 0.25, 1.0), "radius": 210.0},
					"ring": {"ox": 40.0, "color": Color(0.82, 0.28, 1.0), "rx": 310.0},
					"flash": [Color(0.88, 0.5, 1.0), 0.36, 0.22],
					"zoom": [1.3, 0.52],
					"shake": [22.0, 0.45],
					"sfx": "snd_0_176.wav",
				},
			},
		},
		"ultimate2": {
			# Hollow Purple 200% (Action 2918, 8f)
			"cancel_from": 99,
			"events": {
				0: {"domain": [Color(0.06, 0.0, 0.16, 0.92), 2.5], "sfx": "snd_0_155.wav"},
				3: {"vfx": {"ox": 0.0, "oy": -54.0, "color": Color(0.82, 0.22, 1.0), "radius": 175.0}, "ghost": true},
				5: {
					"projectile": {
						"shape": 3,
						"speed": 430.0,
						"damage": 30.0,
						"knockback": 340.0,
						"launch_z": 260.0,
						"radius": 105.0,
						"color_main": Color(0.82, 0.18, 1.0),
						"color_core": Color(1.0, 0.96, 1.0),
						"lifetime": 1.85,
						"multi_hit": true,
					},
					"ring": {"ox": 30.0, "color": Color(0.92, 0.35, 1.0), "rx": 380.0},
					"flash": [Color(0.95, 0.6, 1.0), 0.42, 0.26],
					"zoom": [1.32, 0.6],
					"shake": [26.0, 0.52],
					"sfx": "snd_0_176.wav",
				},
			},
		},
	}

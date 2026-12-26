extends RefCounted
class_name MugenData
## Loads compiled MUGEN 1.1 JSON + caches unclipped textures and WAV sounds lazily.

var slug: String = ""
var name: String = ""
var universe: String = ""
var res_root: String = ""
var char_scale: Vector2 = Vector2.ONE
var moves: Dictionary = {}
var cmd_rules: Array = []
var sprites: Dictionary = {}
var sounds: Dictionary = {}
var actions: Dictionary = {}
var statedefs: Dictionary = {}
var command_times: Dictionary = {}
var command_expressions: Dictionary = {}
var gojo_source_dir: String = ""

var _tex_cache: Dictionary = {}
var _snd_cache: Dictionary = {}


func load_json(res_path: String) -> bool:
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		push_error("MugenData: cannot open " + res_path)
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		push_error("MugenData: invalid JSON " + res_path)
		return false
	slug = str(parsed.get("slug", ""))
	name = str(parsed.get("name", ""))
	universe = str(parsed.get("universe", ""))
	res_root = str(parsed.get("res_root", ""))
	var cs = parsed.get("char_scale", [1.0, 1.0])
	if cs is Array and cs.size() >= 2:
		char_scale = Vector2(float(cs[0]), float(cs[1]))
	moves = parsed.get("moves", {})
	cmd_rules = parsed.get("cmd_rules", [])
	sprites = parsed.get("sprites", {})
	sounds = parsed.get("sounds", {})
	actions = parsed.get("actions", {})
	statedefs = parsed.get("statedefs", {})
	command_times.clear()
	command_expressions.clear()
	if slug == "gojo":
		gojo_source_dir = _resolve_gojo_source_dir()
		var cmd_path := _gojo_source_file("TC_Gojo_Satoru.cmd")
		_load_gojo_commands(cmd_path)
		var parsed_rules := _load_state_entry_rules(cmd_path)
		if not parsed_rules.is_empty():
			cmd_rules = parsed_rules
		_load_missing_source_controllers([
			_gojo_source_file("TC_Gojo_Satoru.cns"),
			_gojo_source_file("Specials.cns"),
			_gojo_source_file("Supers.cns"),
			_gojo_source_file("IA.cns"),
			_gojo_source_file("common1.cns"),
		])
		_load_actions_from_air(_gojo_source_file("TC_Gojo_Satoru.air"))
	return true


func _resolve_gojo_source_dir() -> String:
	var original := "F:/DulieucanhanOD/new game to make by unreal 5/TC_Gojo_Satoru"
	if FileAccess.file_exists(original + "/TC_Gojo_Satoru.def"):
		return original
	return "res://assets/mugen/gojo/source"


func _gojo_source_file(filename: String) -> String:
	return gojo_source_dir.path_join(filename)


func command_window_ticks(cmd: String, fallback: int = 15) -> int:
	return int(command_times.get(cmd.strip_edges().to_lower(), fallback))


func _load_gojo_commands(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("MugenData: Gojo .cmd source unavailable; using default input window")
		return
	var in_command := false
	var fields: Dictionary = {}
	for raw_line in file.get_as_text().split("\n"):
		var line := str(raw_line)
		var comment_at := line.find(";")
		if comment_at >= 0:
			line = line.substr(0, comment_at)
		line = line.strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("[") and line.ends_with("]"):
			if in_command:
				_store_command_time(fields)
			in_command = line.to_lower() == "[command]"
			fields.clear()
			continue
		if not in_command:
			continue
		var equals_at := line.find("=")
		if equals_at < 0:
			continue
		var key := line.substr(0, equals_at).strip_edges().to_lower()
		var value := line.substr(equals_at + 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
		fields[key] = value
	if in_command:
		_store_command_time(fields)


func _load_actions_from_air(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("MugenData: source AIR unavailable; using converted animation data")
		return
	var action_id := ""
	var air_actions: Dictionary = {}
	var frames: Array[Dictionary] = []
	var loop_start := 0
	var default_c1: Array = []
	var default_c2: Array = []
	var frame_c1: Array = []
	var frame_c2: Array = []
	var use_frame_c1 := false
	var use_frame_c2 := false
	var clsn_target := ""
	for raw_line in file.get_as_text().split("\n"):
		var line := str(raw_line)
		var comment_at := line.find(";")
		if comment_at >= 0: line = line.substr(0, comment_at)
		line = line.strip_edges()
		if line.is_empty(): continue
		if line.begins_with("[") and line.ends_with("]"):
			if line.to_lower().begins_with("[begin action "):
				if not action_id.is_empty(): air_actions[action_id] = {"loop_start": loop_start, "frames": frames}
				action_id = line.substr(14, line.length() - 15).strip_edges()
				frames = []
				loop_start = 0
				default_c1 = []
				default_c2 = []
				frame_c1 = []
				frame_c2 = []
				use_frame_c1 = false
				use_frame_c2 = false
			else:
				clsn_target = ""
			continue
		if action_id.is_empty(): continue
		if line.to_lower() == "loopstart":
			loop_start = frames.size()
			continue
		var lower := line.to_lower()
		if lower.begins_with("clsn1default:"):
			default_c1 = []
			clsn_target = "default1"
			continue
		if lower.begins_with("clsn2default:"):
			default_c2 = []
			clsn_target = "default2"
			continue
		if lower.begins_with("clsn1:"):
			frame_c1 = []
			use_frame_c1 = true
			clsn_target = "frame1"
			continue
		if lower.begins_with("clsn2:"):
			frame_c2 = []
			use_frame_c2 = true
			clsn_target = "frame2"
			continue
		if lower.begins_with("clsn1[") or lower.begins_with("clsn2["):
			var eq := line.find("=")
			if eq >= 0:
				var pieces := line.substr(eq + 1).split(",")
				if pieces.size() >= 4:
					var box := [int(pieces[0].strip_edges()), int(pieces[1].strip_edges()), int(pieces[2].strip_edges()), int(pieces[3].strip_edges())]
					match clsn_target:
						"default1": default_c1.append(box)
						"default2": default_c2.append(box)
						"frame1": frame_c1.append(box)
						"frame2": frame_c2.append(box)
			continue
		if not _is_air_frame(line): continue
		var cols := line.split(",", false)
		# Keep blank transform fields; AIR uses their positions to encode H/V/trans/scale.
		cols = line.split(",")
		if cols.size() < 5: continue
		var fr := {
			"g": int(cols[0].strip_edges()), "i": int(cols[1].strip_edges()),
			"x": int(cols[2].strip_edges()), "y": int(cols[3].strip_edges()),
			"d": int(cols[4].strip_edges()),
			"fh": false, "fv": false, "t": "",
			"c1": frame_c1.duplicate() if use_frame_c1 else default_c1.duplicate(),
			"c2": frame_c2.duplicate() if use_frame_c2 else default_c2.duplicate(),
		}
		var flip := str(cols[5]).strip_edges().to_upper() if cols.size() > 5 else ""
		fr["fh"] = "H" in flip
		fr["fv"] = "V" in flip
		var trans := str(cols[6]).strip_edges().to_upper() if cols.size() > 6 else ""
		fr["t"] = trans
		if trans.begins_with("AS") and trans.contains("D"):
			var alpha_parts := trans.trim_prefix("AS").split("D")
			if alpha_parts.size() == 2:
				fr["as"] = int(alpha_parts[0])
				fr["ad"] = int(alpha_parts[1])
		if cols.size() > 7 and not str(cols[7]).strip_edges().is_empty(): fr["sx"] = float(cols[7].strip_edges())
		if cols.size() > 8 and not str(cols[8]).strip_edges().is_empty(): fr["sy"] = float(cols[8].strip_edges())
		if cols.size() > 9 and not str(cols[9]).strip_edges().is_empty(): fr["ang"] = float(cols[9].strip_edges())
		frames.append(fr)
		frame_c1 = []
		frame_c2 = []
		use_frame_c1 = false
		use_frame_c2 = false
		clsn_target = ""
	if not action_id.is_empty(): air_actions[action_id] = {"loop_start": loop_start, "frames": frames}
	file.close()
	if not air_actions.is_empty():
		actions = air_actions


func _is_air_frame(line: String) -> bool:
	var first := line.get_slice(",", 0).strip_edges()
	return first.is_valid_int()


func _store_command_time(fields: Dictionary) -> void:
	var ticks := maxi(1, int(fields.get("time", "15")))
	var command_name := str(fields.get("name", "")).strip_edges().to_lower()
	var expression := str(fields.get("command", "")).strip_edges().to_lower()
	if not command_name.is_empty():
		command_times[command_name] = ticks
	if not expression.is_empty():
		command_times[expression] = ticks
	if not command_name.is_empty() and not expression.is_empty():
		command_expressions[command_name] = expression


func _load_state_entry_rules(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return out
	var in_minus_one := false
	var section_label := ""
	var fields: Dictionary = {}
	for raw_line in file.get_as_text().split("\n"):
		var line := str(raw_line)
		var comment_at := line.find(";")
		if comment_at >= 0:
			line = line.substr(0, comment_at)
		line = line.strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("[") and line.ends_with("]"):
			if in_minus_one and not fields.is_empty():
				_append_state_entry_rule(out, section_label, fields)
			var header := line.substr(1, line.length() - 2).strip_edges()
			in_minus_one = header.to_lower().begins_with("state -1,")
			section_label = header.substr(header.find(",") + 1).strip_edges() if in_minus_one else ""
			fields.clear()
			continue
		if not in_minus_one:
			continue
		var eq := line.find("=")
		if eq < 0:
			continue
		var key := line.substr(0, eq).strip_edges().to_lower()
		var value := line.substr(eq + 1).strip_edges()
		if key.begins_with("triggerall") or key.begins_with("trigger1"):
			if not fields.has("triggers"): fields["triggers"] = []
			(fields["triggers"] as Array).append(value)
		else:
			fields[key] = value
	if in_minus_one and not fields.is_empty():
		_append_state_entry_rule(out, section_label, fields)
	return out


func _append_state_entry_rule(out: Array[Dictionary], label: String, fields: Dictionary) -> void:
	if not fields.has("value"):
		return
	var command_name := ""
	var power_need := 0.0
	var block_command := ""
	var statetype := "any"
	var var_req: Array = []
	var enemy_stateno := ""
	var helper_zero: Array = []
	for raw_trigger in fields.get("triggers", []):
		var trigger := str(raw_trigger).strip_edges()
		if trigger.begins_with("command ="):
			command_name = _unquote(trigger.substr(trigger.find("=") + 1).strip_edges()).to_lower()
		elif trigger.begins_with("command !="):
			block_command = _unquote(trigger.substr(trigger.find("!=") + 2).strip_edges()).to_lower()
		elif trigger.begins_with("power >="):
			power_need = float(trigger.substr(trigger.find(">=") + 2).strip_edges())
		elif trigger.begins_with("statetype ="):
			statetype = "air" if _unquote(trigger.substr(trigger.find("=") + 1).strip_edges()).to_upper() == "A" else "ground"
		elif trigger.begins_with("statetype !="):
			if _unquote(trigger.substr(trigger.find("!=") + 2).strip_edges()).to_upper() == "A":
				statetype = "ground"
		elif trigger.to_lower().begins_with("var(") and trigger.find(") >") >= 0:
			var_req = [int(trigger.substr(4, trigger.find(")") - 4)), int(trigger.substr(trigger.find(">") + 1).strip_edges())]
		elif trigger.to_lower().begins_with("enemy,stateno ="):
			enemy_stateno = _unquote(trigger.substr(trigger.find("=") + 1).strip_edges())
		elif trigger.to_lower().begins_with("numhelper(") and trigger.find(") = 0") >= 0:
			helper_zero.append(int(trigger.substr(10, trigger.find(")") - 10)))
	if command_name.is_empty():
		return
	var expr := str(command_expressions.get(command_name, command_name)).strip_edges()
	if expr.to_upper() == "F, F": expr = "FF"
	if expr.to_upper() == "B, B": expr = "BB"
	var rule := {"label": label, "cmd": expr, "sd": str(fields["value"]), "state": statetype}
	if power_need > 0.0: rule["power_gte"] = power_need
	if not block_command.is_empty(): rule["not_cmd"] = str(command_expressions.get(block_command, block_command))
	if not var_req.is_empty(): rule["req_var_gt"] = var_req
	if not enemy_stateno.is_empty(): rule["req_enemy_stateno"] = enemy_stateno
	if not helper_zero.is_empty(): rule["req_helper_zero"] = helper_zero
	var value := str(fields["value"]).to_lower().replace(" ", "")
	if value.begins_with("ifelse(") and value.ends_with(")"):
		var pieces := value.trim_prefix("ifelse(").trim_suffix(")").split(",")
		if pieces.size() == 3:
			# MUGEN ifelse(condition, true_value, false_value); Y<0 means airborne.
			if "posy<0" in pieces[0]:
				rule["sd"] = pieces[2]
				rule["sd_air"] = pieces[1]
			elif pieces[1] == pieces[2]:
				rule["sd"] = pieces[1]
	# MUGEN uses the first matching State -1 block, so source ordering is retained.
	out.append(rule)


func _unquote(value: String) -> String:
	return value.strip_edges().trim_prefix("\"").trim_suffix("\"")


func _load_missing_source_controllers(paths: Array[String]) -> void:
	var supported := ["ctrlset", "nothitby", "hitby", "posfreeze", "playerpush", "parentvarset", "afterimagetime", "varrandom", "defencemulset", "changestate", "selfstate"]
	for path in paths:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var state_id := ""
		var controller: Dictionary = {}
		var in_statedef := false
		for raw_line in file.get_as_text().split("\n"):
			var line := str(raw_line)
			var comment_at := line.find(";")
			if comment_at >= 0: line = line.substr(0, comment_at)
			line = line.strip_edges()
			if line.is_empty(): continue
			if line.begins_with("[") and line.ends_with("]"):
				if not controller.is_empty(): _append_missing_controller(state_id, controller, supported)
				var header := line.substr(1, line.length() - 2).strip_edges()
				if header.to_lower().begins_with("statedef "):
					state_id = header.substr(8).strip_edges()
					in_statedef = true
					controller.clear()
				elif header.to_lower().begins_with("state "):
					in_statedef = false
					controller.clear()
				else:
					in_statedef = false
					controller.clear()
				continue
			if state_id.is_empty(): continue
			var eq := line.find("=")
			if eq < 0: continue
			var key := line.substr(0, eq).strip_edges().to_lower()
			var value := line.substr(eq + 1).strip_edges()
			if in_statedef:
				if key == "ctrl":
					if not statedefs.has(state_id): statedefs[state_id] = {"ctrls": []}
					var base_sd: Dictionary = statedefs[state_id]
					base_sd["source_ctrl"] = int(value)
					statedefs[state_id] = base_sd
				continue
			if key == "type":
				if not controller.is_empty(): _append_missing_controller(state_id, controller, supported)
				controller = {"type": value.to_lower(), "trigs": [], "all_trigs": []}
			elif not controller.is_empty() and (key.begins_with("trigger") or key == "persistent" or key == "ignorehitpause"):
				if key.begins_with("trigger"):
					if not controller.has("trigs"): controller["trigs"] = []
					if not controller.has("all_trigs"): controller["all_trigs"] = []
					if key == "triggerall":
						(controller["all_trigs"] as Array).append(_parse_source_trigger(value))
					else:
						(controller["trigs"] as Array).append(_parse_source_trigger(value))
			else:
				controller[key] = value
		if not controller.is_empty(): _append_missing_controller(state_id, controller, supported)
		file.close()


func _parse_source_trigger(raw: String) -> Dictionary:
	var s := raw.strip_edges().to_lower().replace(" ", "")
	if s == "1": return {"always": true}
	if s == "animtime=0" or s == "animtime<=0": return {"anim_end": true}
	if s == "hitover": return {"hit_over": true}
	if s == "ishelper": return {"is_helper": true}
	if s == "!ishelper": return {"is_helper": false}
	if s.begins_with("ifelse(var(2)=1,time=") and s.ends_with(")"):
		var conditional := s.trim_prefix("ifelse(").trim_suffix(")").split(",")
		if conditional.size() == 3:
			return {"time_var_eq": [2, 1, int(conditional[1].trim_prefix("time=")), int(conditional[2].trim_prefix("time="))]}
	var mod_match := s.split("%")
	if mod_match.size() == 2 and "=" in mod_match[1]:
		var mod_parts := mod_match[1].split("=")
		if mod_match[0] == "time" and mod_parts.size() == 2:
			return {"time_mod": [int(mod_parts[0]), int(mod_parts[1])]}
	for op in [">=", "<=", "!=", "=", ">", "<"]:
		var at := s.find(op)
		if at < 0: continue
		var lhs := s.substr(0, at)
		var rhs := s.substr(at + op.length())
		if lhs == "time":
			if not rhs.is_valid_int(): return {"always": false}
			match op:
				"=": return {"time_eq": int(rhs)}
				">": return {"time_gt": int(rhs)}
				">=": return {"time_ge": int(rhs)}
				"<": return {"time_lt": int(rhs)}
				"<=": return {"time_le": int(rhs)}
		if lhs == "var(2)" and op == "=": return {"var_cmp": [[2, "=", float(rhs)]]}
	return {"always": false}


func _append_missing_controller(state_id: String, source: Dictionary, supported: Array) -> void:
	var kind := str(source.get("type", "")).to_lower()
	if not supported.has(kind): return
	if not statedefs.has(state_id):
		statedefs[state_id] = {"label": "Source state %s" % state_id, "type": "S", "movetype": "I", "physics": "S", "ctrls": []}
	var sd: Dictionary = statedefs[state_id]
	var ctrls: Array = sd.get("ctrls", [])
	if kind in ["changestate", "selfstate"]:
		if source.has("ctrl"):
			for existing in ctrls:
				if str(existing.get("type", "")) == kind and str(existing.get("value", "")) == str(source.get("value", "")):
					existing["ctrl"] = int(source["ctrl"])
					return
		return
	var source_trigs: Array = source.get("trigs", [])
	if source_trigs.is_empty(): source_trigs = [{"always": true}]
	var combined_trigs: Array[Dictionary] = []
	for trigger_group in source_trigs:
		var combined: Dictionary = {}
		for always_trigger in source.get("all_trigs", []):
			combined.merge(always_trigger, true)
		combined.merge(trigger_group, true)
		combined_trigs.append(combined)
	var c := {"type": kind, "trigs": combined_trigs}
	for key in source.keys():
		if key in ["type", "trigs", "all_trigs", "ignorehitpause", "persistent"]: continue
		var value := str(source[key]).strip_edges()
		if key in ["value", "time", "v", "range", "x", "y", "pos", "attr", "reversal.attr", "hitsound", "ctrl", "first", "num", "ffirst", "fnum"]:
			c[key] = value
	ctrls.append(c)
	sd["ctrls"] = ctrls
	statedefs[state_id] = sd


func get_sprite_meta(g: int, i: int) -> Dictionary:
	return sprites.get("%d,%d" % [g, i], {})


func get_texture(g: int, i: int) -> Texture2D:
	var key := "%d,%d" % [g, i]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var meta: Dictionary = sprites.get(key, {})
	if meta.is_empty():
		_tex_cache[key] = null
		return null
	var p := str(meta.get("path", ""))
	var tex: Texture2D = null
	if ResourceLoader.exists(p):
		tex = load(p) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			var im := Image.load_from_file(abs_p)
			if im != null and not im.is_empty():
				tex = ImageTexture.create_from_image(im)
	_tex_cache[key] = tex
	return tex


func get_sound(key: String) -> AudioStream:
	if _snd_cache.has(key):
		return _snd_cache[key]
	if not sounds.has(key):
		_snd_cache[key] = null
		return null
	var p := str(sounds[key])
	var stream: AudioStream = null
	if ResourceLoader.exists(p):
		stream = load(p) as AudioStream
	if stream == null:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p) and ClassDB.class_has_method("AudioStreamWAV", "load_from_file"):
			stream = AudioStreamWAV.load_from_file(abs_p)
	_snd_cache[key] = stream
	return stream


func get_action(aid: String) -> Dictionary:
	return actions.get(aid, {})


func get_statedef(sd: String) -> Dictionary:
	return statedefs.get(sd, {})

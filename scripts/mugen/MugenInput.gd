extends RefCounted
class_name MugenInput
## Pure 7-button JUS MUGEN input ring buffer (exact .cmd semantics!).
## ONLY binds the 7 real buttons present in every character's .cmd file:
##   a=J | b=K | c=L | x=U | y=I | z=O | s=P   +   Directions (WASD / Arrow keys)
## Zero invented keys! Automatically reverses F / B based on fighter facing.

const MAX_HIST := 96
const BUTTON_MAP := {
	"a": KEY_J,
	"b": KEY_K,
	"c": KEY_L,
	"x": KEY_U,
	"y": KEY_I,
	"z": KEY_O,
	"s": KEY_P,
}

var history: Array[Dictionary] = []
var prev_btns: Dictionary = {"a": false, "b": false, "c": false, "x": false, "y": false, "z": false, "s": false}
var prev_dir: Dictionary = {"F": false, "B": false, "U": false, "D": false}
var _latched_btns: Dictionary = {"a": false, "b": false, "c": false, "x": false, "y": false, "z": false, "s": false}
var _latched_dirs: Dictionary = {"L": false, "R": false, "U": false, "D": false}
var _held_btns: Dictionary = {"a": false, "b": false, "c": false, "x": false, "y": false, "z": false, "s": false}
var _held_dirs: Dictionary = {"L": false, "R": false, "U": false, "D": false}


func reset() -> void:
	history.clear()
	for k in prev_btns.keys():
		prev_btns[k] = false
		_latched_btns[k] = false
		_held_btns[k] = false
	for k in prev_dir.keys():
		prev_dir[k] = false
	for k in _latched_dirs.keys():
		_latched_dirs[k] = false
		_held_dirs[k] = false


func feed_key(keycode: Key, pressed: bool) -> void:
	for bname in BUTTON_MAP.keys():
		if keycode == BUTTON_MAP[bname]:
			if pressed and not bool(_held_btns[bname]):
				_latched_btns[bname] = true
			_held_btns[bname] = pressed
			return
	if keycode == KEY_A or keycode == KEY_LEFT:
		if pressed and not bool(_held_dirs["L"]): _latched_dirs["L"] = true
		_held_dirs["L"] = pressed
	elif keycode == KEY_D or keycode == KEY_RIGHT:
		if pressed and not bool(_held_dirs["R"]): _latched_dirs["R"] = true
		_held_dirs["R"] = pressed
	elif keycode == KEY_W or keycode == KEY_UP:
		if pressed and not bool(_held_dirs["U"]): _latched_dirs["U"] = true
		_held_dirs["U"] = pressed
	elif keycode == KEY_S or keycode == KEY_DOWN:
		if pressed and not bool(_held_dirs["D"]): _latched_dirs["D"] = true
		_held_dirs["D"] = pressed


func sample(facing: float) -> void:
	var left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or bool(_held_dirs["L"])
	var right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or bool(_held_dirs["R"])
	var up := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or bool(_held_dirs["U"])
	var down := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or bool(_held_dirs["D"])

	var l_edge := bool(_latched_dirs["L"])
	var r_edge := bool(_latched_dirs["R"])
	var u_edge := bool(_latched_dirs["U"])
	var d_edge := bool(_latched_dirs["D"])
	_latched_dirs["L"] = false
	_latched_dirs["R"] = false
	_latched_dirs["U"] = false
	_latched_dirs["D"] = false

	var fwd := right if facing >= 0.0 else left
	var back := left if facing >= 0.0 else right
	var j_fwd := (r_edge if facing >= 0.0 else l_edge) or (fwd and not bool(prev_dir["F"]))
	var j_back := (l_edge if facing >= 0.0 else r_edge) or (back and not bool(prev_dir["B"]))
	var j_up := u_edge or (up and not bool(prev_dir["U"]))
	var j_down := d_edge or (down and not bool(prev_dir["D"]))

	var cur_b := {}
	var just_b := {}
	for bname in BUTTON_MAP.keys():
		var down_now := Input.is_key_pressed(BUTTON_MAP[bname]) or bool(_held_btns[bname])
		var latched := bool(_latched_btns[bname])
		_latched_btns[bname] = false
		cur_b[bname] = down_now or latched
		just_b[bname] = latched or (down_now and not bool(prev_btns[bname]))
		prev_btns[bname] = down_now

	var snap := {
		"F": fwd or j_fwd, "B": back or j_back, "U": up or j_up, "D": down or j_down,
		"jF": j_fwd,
		"jB": j_back,
		"jU": j_up,
		"jD": j_down,
		"b": cur_b,
		"jb": just_b,
	}
	prev_dir = {"F": fwd, "B": back, "U": up, "D": down}
	history.append(snap)
	if history.size() > MAX_HIST:
		history.pop_front()


func match_cmd(cmd_str: String, time_ticks: int = 15) -> bool:
	if history.is_empty():
		return false
	var last: Dictionary = history[history.size() - 1]
	var cs := cmd_str.strip_edges()
	var cs_upper := cs.to_upper()
	var first_tick := maxi(0, history.size() - maxi(1, time_ticks))

	# Simple single button ("a", "b", "c", "x", "y", "z", "s")
	if cs.length() == 1 and BUTTON_MAP.has(cs):
		return bool(last["jb"].get(cs, false))

	# Held direction + button ("/$D,s", "/$D,z")
	if cs.begins_with("/$"):
		var parts := cs.substr(2).split(",")
		if parts.size() == 1:
			return bool(last.get(parts[0].strip_edges().to_upper(), false))
		if parts.size() == 2:
			var d := parts[0].strip_edges().to_upper()
			var bt := parts[1].strip_edges().to_lower()
			return bool(last.get(d, false)) and bool(last["jb"].get(bt, false))
	# Forward/back + button commands from Gojo's .cmd.
	if cs.begins_with("/$F,") or cs.begins_with("/$B,") or cs.begins_with("/$U,") or cs.begins_with("/$D,"):
		var p := cs.substr(2).split(",")
		if p.size() == 2:
			var button := p[1].strip_edges().to_lower()
			return bool(last.get(p[0].strip_edges().to_upper(), false)) and bool(last["jb"].get(button, false))

	# Double-tap dash ("FF", "BB"). The source .cmd time is the full window.
	if cs_upper == "FF" or cs_upper == "BB":
		var d := "jF" if cs_upper == "FF" else "jB"
		if not bool(last.get(d, false)):
			return false
		for i in range(history.size() - 2, first_tick - 1, -1):
			if bool(history[i].get(d, false)):
				return true
		return false

	# Super Jump ("~D,U"): down must precede the fresh up input.
	if cs_upper == "~D,U":
		if not bool(last.get("jU", false)):
			return false
		for i in range(history.size() - 2, first_tick - 1, -1):
			if bool(history[i].get("D", false)):
				return true
		return false

	# Quarter-circle motions from the source .cmd. Require the directions in
	# order inside that command's declared time window; held directions may span
	# several ticks, as they can in MUGEN.
	if cs_upper.begins_with("~D,DF,F,") or cs_upper.begins_with("~D,DB,B,"):
		var is_fwd := cs_upper.begins_with("~D,DF,F,")
		var btn_part := cs.substr(8).strip_edges().to_lower()
		var buttons := btn_part.split("+")
		var button_edge := false
		for bb in buttons:
			if not bool(last["b"].get(bb, false)):
				return false
			if bool(last["jb"].get(bb, false)):
				button_edge = true
		if not button_edge:
			return false
		var middle := "DF" if is_fwd else "DB"
		var end_dir := "F" if is_fwd else "B"
		var sequence := [end_dir, middle, "D"]
		var cursor := history.size() - 1
		for token in sequence:
			var found := false
			for i in range(cursor, first_tick - 1, -1):
				if _matches_direction(history[i], str(token)):
					cursor = i - 1
					found = true
					break
			if not found:
				return false
		return true

	return false


func _matches_direction(snapshot: Dictionary, token: String) -> bool:
	var down := bool(snapshot.get("D", false))
	var forward := bool(snapshot.get("F", false))
	var back := bool(snapshot.get("B", false))
	match token:
		"D": return down and not forward and not back
		"DF": return down and forward
		"DB": return down and back
		"F": return forward and not down
		"B": return back and not down
	return false


func get_dir_hint() -> String:
	var tokens: Array[String] = []
	var start := maxi(0, history.size() - 48)
	var prev_sym := ""
	for i in range(start, history.size()):
		var s: Dictionary = history[i]
		var sym := ""
		if bool(s.get("D", false)): sym += "↓"
		if bool(s.get("U", false)): sym += "↑"
		if bool(s.get("B", false)): sym += "←"
		if bool(s.get("F", false)): sym += "→"
		if sym != "" and sym != prev_sym:
			tokens.append(sym)
			prev_sym = sym
	if tokens.size() > 4:
		tokens = tokens.slice(tokens.size() - 4)
	return "".join(tokens) if not tokens.is_empty() else "-"


func format_cmd_vn(cmd_str: String) -> String:
	var s := cmd_str.strip_edges().to_upper()
	s = s.replace("~D,DF,F,", "↓→").replace("~D,DB,B,", "↓←").replace("~D,U", "↓↑")
	s = s.replace("/$D,", "↓").replace("FF", "→→").replace("BB", "←←")
	for k in [["A", "J"], ["B", "K"], ["C", "L"], ["X", "U"], ["Y", "I"], ["Z", "O"], ["S", "P"]]:
		s = s.replace(k[0], k[1]) if (s.ends_with(k[0]) or ("+" in s)) else s
	return s


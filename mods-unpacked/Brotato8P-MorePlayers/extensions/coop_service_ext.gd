extends "res://singletons/coop_service.gd"

const EXTRA_PLAYER_COLORS = [
	Color("a1fced"), # P1 Cyan
	Color("f2ad87"), # P2 Peach
	Color("a9fca1"), # P3 Green
	Color("fcf08f"), # P4 Yellow
	Color("ff82d8"), # P5 Pink
	Color("7aa8ff"), # P6 Blue
	Color("ff7373"), # P7 Coral Red
	Color("c78cff"), # P8 Purple
	Color("ffc168"), # P9 Amber
	Color("68ffd1"), # P10 Mint
	Color("d4ff68"), # P11 Lime
	Color("ff9bb8"), # P12 Rose
	Color("73e8ff"), # P13 Sky
	Color("ffb085"), # P14 Apricot
	Color("b6ff9c"), # P15 Seafoam
	Color("e5a4ff"), # P16 Lavender
]


var _ext_hold_timers := {}


func _enter_tree() -> void:
	_ensure_player_colors()


func _ready() -> void:
	_ensure_player_colors()


func _ensure_player_colors() -> void:
	if player_colors.size() < EXTRA_PLAYER_COLORS.size():
		for i in range(player_colors.size(), EXTRA_PLAYER_COLORS.size()):
			player_colors.push_back(EXTRA_PLAYER_COLORS[i])


func get_max_players() -> int:
	if Utils.on_nintendo_nx:
		return 2
	var root = get_tree().get_root() if is_inside_tree() else null
	if root != null:
		var mp = root.get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")
		if mp != null and mp.has_method("get_max_players"):
			return mp.get_max_players()
	return 12


func get_player_color(player_index: int, value := 1.0) -> Color:
	_ensure_player_colors()
	var safe_idx = posmod(player_index, player_colors.size()) if player_colors.size() > 0 else 0
	var c: Color = player_colors[safe_idx]
	c.s = min(c.s + 0.5, 1.0)
	c.v = min(c.v * value, 1.0)
	return c


func get_remapped_player_device(player_index: int) -> int:
	if player_index < 0 or player_index >= connected_players.size():
		return -1
	var tree = get_tree() if is_inside_tree() else null
	var root = tree.get_root() if tree != null else null
	if root != null:
		var sc = tree.current_scene
		if sc == null or sc.name != "DifficultySelection":
			var mp = root.get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")
			if mp != null and "controlled_virtual_player_index" in mp:
				var target_idx: int = mp.controlled_virtual_player_index
				if target_idx > 0 and target_idx < connected_players.size():
					if player_index == 0:
						return connected_players[target_idx][0]
					elif player_index == target_idx:
						return connected_players[0][0]
	return connected_players[player_index][0]


func _remap_joypad_device(raw_device: int) -> int:
	if raw_device == 0:
		return GAMEPAD_REMAPPED_DEVICE_ID
	if raw_device >= 6:
		return raw_device + 10 # Physical joypads 6..15 -> remapped 16..25
	return raw_device


func _unmap_joypad_device(remapped_device: int) -> int:
	if remapped_device == GAMEPAD_REMAPPED_DEVICE_ID or remapped_device == KEYBOARD_REMAPPED_DEVICE_ID:
		return 0
	if remapped_device >= 16 and remapped_device < 26:
		return remapped_device - 10
	return remapped_device


func _input(event: InputEvent) -> void:
	# Clear parent _hold_timers populated by multilevel _input so parent _process is a no-op
	_hold_timers.clear()

	var device_to_add = event.device
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		device_to_add = _remap_joypad_device(event.device)
	elif event.device == 0:
		device_to_add = KEYBOARD_REMAPPED_DEVICE_ID

	if event is InputEventKey:
		var extra_kb_enabled := false
		var root = get_tree().get_root() if is_inside_tree() else null
		if root != null:
			var mp = root.get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")
			if mp != null and mp.has_method("is_extra_keyboard_enabled"):
				extra_kb_enabled = mp.is_extra_keyboard_enabled()

		# Check if this key matches one of the split-keyboard devices 8..11
		var matched_split_device := -1
		if extra_kb_enabled:
			for split_dev in range(8, 12):
				if InputMap.has_action("ui_accept_%s" % split_dev) and event.is_action_pressed("ui_accept_%s" % split_dev):
					if not is_device_assigned(split_dev):
						matched_split_device = split_dev
						break
		if matched_split_device >= 0:
			device_to_add = matched_split_device
		elif DebugService.coop_multiple_keyboard_inputs:
			var debug_device = _get_next_free_debug_device()
			if debug_device >= 0:
				device_to_add = debug_device

	if not Utils.on_nintendo_nx_or_ounce:
		var action_name = "ui_accept_%s" % device_to_add
		var is_accept_pressed := InputMap.has_action(action_name) and event.is_action_pressed(action_name)
		if not is_accept_pressed and event is InputEventJoypadButton and event.pressed:
			# Fallback for DirectInput / Switch Pro / DualSense controllers where South/East face button is button 0 or 1
			if event.button_index == JOY_BUTTON_0 or event.button_index == JOY_BUTTON_1:
				is_accept_pressed = true
		if is_accept_pressed and not _ext_hold_timers.has(device_to_add):
			_ext_hold_timers[device_to_add] = 0.0
			set_process(true)


func _is_device_accept_held(device: int) -> bool:
	var action_name = "ui_accept_%s" % device
	if InputMap.has_action(action_name) and Input.is_action_pressed(action_name):
		return true
	var is_kb_device: bool = (device == KEYBOARD_REMAPPED_DEVICE_ID) or (device >= 8 and device < 16) or (device >= 26)
	if not is_kb_device:
		var raw_dev = _unmap_joypad_device(device)
		if Input.is_joy_button_pressed(raw_dev, JOY_BUTTON_0) or Input.is_joy_button_pressed(raw_dev, JOY_BUTTON_1):
			return true
	return false


func _update_ext_connection_progress() -> void:
	connection_progress.clear()
	for hold_time in _ext_hold_timers.values():
		connection_progress.push_back(hold_time / HOLD_DURATION)
	emit_signal("connection_progress_updated", connection_progress)


func _process(_delta: float) -> void:
	# Derived _process runs before base coop_service._process() in Godot 3.x.
	# Clear vanilla _hold_timers so base _process() never duplicates _add_player().
	_hold_timers.clear()


func _tick_ext_hold_timers(delta: float) -> void:
	_hold_timers.clear()
	if _ext_hold_timers.empty():
		return
	if not listening_for_inputs or not _can_add_new_device():
		_ext_hold_timers.clear()
		_update_ext_connection_progress()
		return

	for device in _ext_hold_timers.keys():
		if not _is_device_accept_held(device) or is_device_assigned(device):
			var _erased = _ext_hold_timers.erase(device)
			continue
		_ext_hold_timers[device] += delta
		if _ext_hold_timers[device] < HOLD_DURATION:
			continue

		var _erased = _ext_hold_timers.erase(device)
		_update_ext_connection_progress()

		var is_kb_device: bool = (device == KEYBOARD_REMAPPED_DEVICE_ID) or (device >= 8 and device < 16) or (device >= 26)
		var unmapped_device = _unmap_joypad_device(device)
		var joy_name = "" if is_kb_device else Input.get_joy_name(unmapped_device)
		var joy_name_components = joy_name.to_lower().split(" ")

		if is_kb_device or joy_name.empty():
			_add_player(device, PlayerType.KEYBOARD_AND_MOUSE)
		elif "ps4" in joy_name_components or "ps5" in joy_name_components or "playstation" in joy_name_components or "dualsense" in joy_name_components:
			_add_player(device, PlayerType.GAMEPAD_PLAYSTATION)
		elif "nintendo" in joy_name_components or "switch" in joy_name_components:
			_add_player(device, PlayerType.GAMEPAD_SWITCH)
		else:
			_add_player(device, PlayerType.GAMEPAD_XBOX)
		break

	_update_ext_connection_progress()


func _get_next_free_debug_device() -> int:
	for device_id in range(FIRST_DEBUG_DEVICE_ID, FIRST_DEBUG_DEVICE_ID + 8):
		if not is_device_assigned(device_id):
			return device_id
	return -1


func _on_Input_joy_connection_changed(device: int, connected: bool) -> void:
	if connected or not listening_for_inputs:
		return
	var remapped = _remap_joypad_device(device)
	for player_index in connected_players.size():
		var player = connected_players[player_index]
		if player[0] != remapped:
			continue
		connected_players.remove(player_index)
		emit_signal("connected_players_updated", connected_players)
		break

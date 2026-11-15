extends "res://singletons/input_service.gd"

const EXTENDED_PHYSICAL_GAMEPADS = 16


func _emulate_action(device: int, input, action: String) -> void:
	var input_type = "axis" if input in [JOY_AXIS_0, JOY_AXIS_1] else "button"
	if not _is_input_pressed(device, input, input_type):
		return

	var remapped_device = device if device > 0 else CoopService.GAMEPAD_REMAPPED_DEVICE_ID
	if device >= 6:
		remapped_device = device + 10
	var suffix = ("_%s" % remapped_device) if CoopService.is_device_assigned(remapped_device) else ""

	var a = InputEventAction.new()
	a.action = action + suffix
	a.device = device
	a.pressed = true
	Input.parse_input_event(a)


func _process_input_timers(delta: float, input_range: Array, timeout_callback: FuncRef, input_type: String) -> void:
	var timers = _dpad_timers if input_type == "button" else _joystick_timers

	for device in timers.keys():
		var timer = timers[device]
		timer.try_advance(delta)
		if not timer.completed():
			continue
		timeout_callback.call_func(device)
		var _erased = timers.erase(device)
		for input in input_range:
			if not _is_input_pressed(device, input, input_type):
				continue
			timer.wait_time = _echo_interval
			timer.start()
			timers[device] = timer
			break

	for device in EXTENDED_PHYSICAL_GAMEPADS:
		if timers.has(device):
			continue
		for input in input_range:
			if _is_input_pressed(device, input, input_type):
				var timer := FixedTimer.new()
				timer.wait_time = _echo_delay
				timer.start()
				timers[device] = timer
				if input_type == "axis":
					timeout_callback.call_func(device)
				break


func _copy_device_actions() -> void:
	# Snapshot base action names before vanilla _copy_device_actions adds _0.._7
	var base_actions := []
	for action_name in InputMap.get_actions():
		base_actions.push_back(action_name)

	._copy_device_actions()

	# 1. Ensure all remapped devices 8..31 have valid InputMap actions so Input.is_action_* never errors
	for action_name in base_actions:
		var deadzone = InputMap.action_get_deadzone(action_name)
		var action_events = InputMap.get_action_list(action_name)

		# Physical gamepads 6..15 -> remapped devices 16..25
		for event in action_events:
			if event is InputEventJoypadButton:
				for remapped_device in range(16, 26):
					var new_event = InputEventJoypadButton.new()
					new_event.device = remapped_device - 10
					new_event.button_index = event.button_index
					new_event.pressed = event.pressed
					add_action(action_name, remapped_device, deadzone, new_event)
			elif event is InputEventJoypadMotion:
				for remapped_device in range(16, 26):
					var new_event = InputEventJoypadMotion.new()
					new_event.device = remapped_device - 10
					new_event.axis = event.axis
					new_event.axis_value = event.axis_value
					add_action(action_name, remapped_device, deadzone, new_event)

		# Ensure empty actions exist for virtual/split-keyboard devices 8..15 and 26..32
		for v_dev in range(8, 33):
			var new_action_name = action_name + "_" + str(v_dev)
			if not InputMap.has_action(new_action_name):
				InputMap.add_action(new_action_name, deadzone)

	# 2. Register split-keyboard bindings for devices 8..11 (TFGH, IJKL, Numpad)
	_register_split_keyboard_bindings()


func _register_split_keyboard_bindings() -> void:
	var split_mappings = {
		# Device 8: TFGH cluster
		KEY_T: [8, "up"],
		KEY_F: [8, "left"],
		KEY_G: [8, "down"],
		KEY_H: [8, "right"],
		KEY_Y: [8, "accept"],
		KEY_R: [8, "cancel"],
		KEY_V: [8, "select"],
		KEY_B: [8, "info"],
		# Device 9: IJKL cluster
		KEY_I: [9, "up"],
		KEY_J: [9, "left"],
		KEY_K: [9, "down"],
		KEY_L: [9, "right"],
		KEY_O: [9, "accept"],
		KEY_U: [9, "cancel"],
		KEY_M: [9, "select"],
		KEY_COMMA: [9, "info"],
		# Device 10: Numpad cluster
		KEY_KP_8: [10, "up"],
		KEY_KP_4: [10, "left"],
		KEY_KP_5: [10, "down"],
		KEY_KP_6: [10, "right"],
		KEY_KP_ENTER: [10, "accept"],
		KEY_KP_0: [10, "cancel"],
		KEY_KP_ADD: [10, "select"],
		KEY_KP_SUBTRACT: [10, "info"],
	}

	for key in split_mappings.keys():
		var remapped_device: int = split_mappings[key][0]
		var suffix: String = split_mappings[key][1]
		for prefix in ["ui", "move", "button_move"]:
			var action_name = prefix + "_" + suffix
			if not InputMap.has_action(action_name):
				continue
			var new_event = InputEventKey.new()
			new_event.device = 0
			new_event.scancode = key
			new_event.physical_scancode = key
			add_key_action(action_name, remapped_device, 0, new_event)

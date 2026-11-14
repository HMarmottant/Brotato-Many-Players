extends Node

const MOD_ID = "Brotato8P-MorePlayers"
const ARRAY_CAPACITY = 16
const MAX_REMAPPED_DEVICE_ID = 32
const HIGH_GAMEPAD_OFFSET = 10 # Physical joypads 6..15 map to remapped 16..25
const VIRTUAL_DEVICE_BASE = 8  # Virtual/extra-keyboard devices use 8..15 and 26..31

const PLAYER_COLORS = [
	Color("a1fced"), # P1 Cyan (Vanilla)
	Color("f2ad87"), # P2 Peach (Vanilla)
	Color("a9fca1"), # P3 Green (Vanilla)
	Color("fcf08f"), # P4 Yellow (Vanilla)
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

var virtual_devices := []
var controlled_virtual_player_index := -1
var _hud_layer: CanvasLayer = null
var _status_label: Label = null
var _status_timer := 0.0


func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	_create_overlay_label()
	call_deferred("_patch_couch_coop_qol")


func _create_overlay_label() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 120
	_hud_layer.name = "MorePlayersOverlay"
	add_child(_hud_layer)

	_status_label = Label.new()
	_status_label.rect_position = Vector2(20, 12)
	_status_label.modulate = Color(1, 1, 1, 0.9)
	_status_label.visible = false
	_hud_layer.add_child(_status_label)


func show_toast(msg: String, duration: float = 3.5) -> void:
	if _status_label == null:
		return
	_status_label.text = "[8P+ Co-op] " + msg
	_status_label.visible = true
	_status_timer = duration


func _process(delta: float) -> void:
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0 and _status_label != null:
			_status_label.visible = false
	_patch_couch_coop_qol()


func get_config() -> Node:
	var root = get_tree().get_root()
	if root == null:
		return null
	return root.get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPConfig")


func get_max_players() -> int:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_max_players"):
		return cfg.get_max_players()
	return 12


func get_capacity() -> int:
	return int(max(ARRAY_CAPACITY, get_max_players()))


func get_map_scale_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_map_scale_per_extra_player"):
		return cfg.get_map_scale_per_extra_player()
	return 0.15


func get_enemy_count_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_enemy_count_per_extra_player"):
		return cfg.get_enemy_count_per_extra_player()
	return 0.25


func get_enemy_hp_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_enemy_hp_per_extra_player"):
		return cfg.get_enemy_hp_per_extra_player()
	return 0.40


func get_enemy_dmg_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_enemy_dmg_per_extra_player"):
		return cfg.get_enemy_dmg_per_extra_player()
	return 0.10


func is_extra_keyboard_enabled() -> bool:
	var cfg = get_config()
	if cfg != null and cfg.has_method("is_extra_keyboard_enabled"):
		return cfg.is_extra_keyboard_enabled()
	return true


func is_follow_p1_enabled() -> bool:
	var cfg = get_config()
	if cfg != null and cfg.has_method("is_follow_p1_enabled"):
		return cfg.is_follow_p1_enabled()
	return true


func ensure_array_size(arr: Array, target_size: int, default_val = null, clone_subarrays: bool = false, clone_subdicts: bool = false) -> void:
	if arr == null:
		return
	while arr.size() < target_size:
		if clone_subarrays:
			arr.push_back([])
		elif clone_subdicts:
			arr.push_back({})
		else:
			arr.push_back(default_val)


func get_virtual_device_pool() -> Array:
	var pool := []
	for d in range(8, 16):
		pool.push_back(d)
	for d in range(26, 32):
		pool.push_back(d)
	return pool


func is_virtual_device(remapped_device: int) -> bool:
	return (remapped_device >= 8 and remapped_device < 16) or (remapped_device >= 26 and remapped_device < 32)


func get_next_free_virtual_device() -> int:
	for d in get_virtual_device_pool():
		if not CoopService.is_device_assigned(d):
			return d
	return -1


func add_virtual_player() -> bool:
	if not RunData.is_coop_run:
		return false
	if CoopService.connected_players.size() >= CoopService.get_max_players():
		show_toast("Max players (%d) reached!" % CoopService.get_max_players())
		return false
	# If P1 hasn't joined yet, add P1 as keyboard first
	if CoopService.connected_players.empty():
		CoopService._add_player(CoopService.KEYBOARD_REMAPPED_DEVICE_ID, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
		show_toast("Added Player 1 (Keyboard). Press F5 again to add more players!")
		return true
	var dev = get_next_free_virtual_device()
	if dev < 0:
		return false
	if not virtual_devices.has(dev):
		virtual_devices.push_back(dev)
	CoopService._add_player(dev, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
	var new_p_idx = CoopService.connected_players.size() - 1
	controlled_virtual_player_index = new_p_idx
	show_toast("Added Player %d (Virtual/Shared). Controlling P%d (Tab: Cycle, F9: Ready All)" % [new_p_idx + 1, new_p_idx + 1])
	return true


func remove_virtual_player() -> bool:
	if not RunData.is_coop_run or CoopService.connected_players.empty():
		return false
	for i in range(CoopService.connected_players.size() - 1, -1, -1):
		var dev = CoopService.connected_players[i][0]
		if is_virtual_device(dev):
			virtual_devices.erase(dev)
			CoopService._remove_player(dev)
			if controlled_virtual_player_index >= CoopService.connected_players.size():
				controlled_virtual_player_index = -1
			show_toast("Removed Player %d" % (i + 1))
			return true
	return false


func cycle_controlled_player() -> void:
	var count = CoopService.connected_players.size()
	if count <= 1:
		controlled_virtual_player_index = -1
		return
	controlled_virtual_player_index += 1
	if controlled_virtual_player_index >= count:
		controlled_virtual_player_index = -1
	if controlled_virtual_player_index < 0:
		show_toast("Controlling Player 1 (Default)")
	else:
		show_toast("Controlling Player %d with P1 inputs (Press Tab to cycle)" % (controlled_virtual_player_index + 1))


func _unhandled_key_input(event: InputEventKey) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not is_extra_keyboard_enabled():
		return
	if event.scancode == KEY_F5:
		if add_virtual_player():
			get_tree().set_input_as_handled()
	elif event.scancode == KEY_F6:
		if remove_virtual_player():
			get_tree().set_input_as_handled()
	elif event.scancode == KEY_TAB:
		if RunData.is_coop_run and CoopService.connected_players.size() > 1:
			cycle_controlled_player()
			get_tree().set_input_as_handled()


func clone_indexed_control(scene_root: Node, template_node: Node, base_name: String, new_one_based_index: int, register_unique: bool = true) -> Node:
	if template_node == null:
		return null
	var parent = template_node.get_parent()
	if parent == null:
		return null
	var new_name = "%s%d" % [base_name, new_one_based_index]
	var existing = parent.get_node_or_null(new_name)
	if existing != null:
		return existing

	var clone = template_node.duplicate()
	clone.name = new_name
	if "player_index" in clone:
		clone.player_index = new_one_based_index - 1
	parent.add_child(clone)
	if register_unique and scene_root != null:
		clone.owner = scene_root
		clone.unique_name_in_owner = true
	return clone


func clone_focus_emulator(scene_root: Node, template_fe: Node, new_one_based_index: int) -> Node:
	if template_fe == null or scene_root == null:
		return null
	var new_name = "FocusEmulator%d" % new_one_based_index
	var existing = scene_root.get_node_or_null(new_name)
	if existing != null:
		return existing

	var clone = template_fe.duplicate()
	clone.name = new_name
	clone.player_index = new_one_based_index - 1

	if "focus_base_data" in clone and clone.focus_base_data != null:
		var new_base_data := []
		for base_res in clone.focus_base_data:
			if base_res == null:
				continue
			var dup_res = base_res.duplicate()
			if "path" in dup_res:
				dup_res.path = _replace_index_4_in_nodepath(dup_res.path, new_one_based_index)
			for arr_prop in [
				"contain_horizontal_focus_exception_paths",
				"require_entry_from_control_paths",
				"focus_neighbour_top_paths",
				"focus_neighbour_bottom_paths",
				"focus_neighbour_left_paths",
				"focus_neighbour_right_paths"
			]:
				if arr_prop in dup_res and dup_res.get(arr_prop) != null:
					var old_arr: Array = dup_res.get(arr_prop)
					var new_arr := []
					for np in old_arr:
						new_arr.push_back(_replace_index_4_in_nodepath(np, new_one_based_index))
					dup_res.set(arr_prop, new_arr)
			new_base_data.push_back(dup_res)
		clone.focus_base_data = new_base_data

	scene_root.add_child(clone)
	clone.owner = scene_root
	return clone


func _replace_index_4_in_nodepath(np: NodePath, new_one_based_index: int) -> NodePath:
	var s = str(np)
	if s.empty():
		return np
	for prefix in [
		"UpgradesUIPlayerContainer",
		"CoopShopPlayerContainer",
		"PlayerContainer",
		"Inventory",
		"LockedPanel",
		"CoopJoinPanel",
		"Panel",
		"ItemPopup",
		"StatPopup"
	]:
		s = s.replace(prefix + "4", "%s%d" % [prefix, new_one_based_index])
	return NodePath(s)


func _patch_couch_coop_qol() -> void:
	var root = get_tree().get_root()
	if root == null:
		return
	var qol_dmg = root.get_node_or_null("ModLoader/CouchCoop-QoL/QoLDamage")
	if qol_dmg != null:
		var cap = get_capacity()
		if "_run_damage" in qol_dmg and qol_dmg._run_damage.size() < cap:
			ensure_array_size(qol_dmg._run_damage, cap, null, false, true)
		if "_run_last_seen" in qol_dmg and qol_dmg._run_last_seen.size() < cap:
			ensure_array_size(qol_dmg._run_last_seen, cap, null, false, true)

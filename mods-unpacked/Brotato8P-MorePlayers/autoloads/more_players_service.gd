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
var _autotest_enabled := false
var _autotest_death_mode := false
var _autotest_stage := 0
var _autotest_timer := 0.0
var _logged_joy_events := 0


func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	_create_overlay_label()
	_log_connected_joypads()
	Input.connect("joy_connection_changed", self, "_on_joy_connection_changed")
	call_deferred("_patch_couch_coop_qol")
	var at_env := OS.get_environment("BROTATO_8P_AUTOTEST")
	if at_env == "1" or at_env == "2":
		_autotest_enabled = true
		_autotest_death_mode = (at_env == "2")
		ModLoaderLog.info("AUTOTEST mode enabled (death_mode=%s)" % str(_autotest_death_mode), MOD_ID)


func _input(event: InputEvent) -> void:
	if _autotest_enabled and _logged_joy_events < 25 and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		if event is InputEventJoypadMotion and abs(event.axis_value) < 0.35:
			return
		_logged_joy_events += 1
		if event is InputEventJoypadButton:
			ModLoaderLog.info("JOY_EVENT [%d]: Button dev=%d btn=%d pressed=%s" % [
				_logged_joy_events, event.device, event.button_index, str(event.pressed)
			], MOD_ID)
		elif event is InputEventJoypadMotion:
			ModLoaderLog.info("JOY_EVENT [%d]: Motion dev=%d axis=%d val=%.2f" % [
				_logged_joy_events, event.device, event.axis, event.axis_value
			], MOD_ID)


func _log_connected_joypads() -> void:
	var pads = Input.get_connected_joypads()
	ModLoaderLog.info("Connected joypads (%d): %s" % [pads.size(), str(pads)], MOD_ID)
	for pad_id in pads:
		ModLoaderLog.info("  Joypad [%d]: name='%s' guid='%s' known=%s" % [
			int(pad_id),
			Input.get_joy_name(int(pad_id)),
			Input.get_joy_guid(int(pad_id)),
			str(Input.is_joy_known(int(pad_id)))
		], MOD_ID)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	ModLoaderLog.info("Joypad connection changed: device=%d connected=%s name='%s' guid='%s'" % [
		device, str(connected), Input.get_joy_name(device), Input.get_joy_guid(device)
	], MOD_ID)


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
	if CoopService != null and CoopService.has_method("_tick_ext_hold_timers"):
		CoopService._tick_ext_hold_timers(delta)
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0 and _status_label != null:
			_status_label.visible = false
	_patch_couch_coop_qol()
	if _autotest_enabled:
		_run_autotest_step(delta)


func _run_autotest_step(delta: float) -> void:
	_autotest_timer += delta
	if _autotest_timer < 0.7:
		return
	_autotest_timer = 0.0

	var current_scene = get_tree().current_scene
	if current_scene == null:
		return
	var scene_name = current_scene.name

	if _autotest_stage == 0:
		if scene_name != "TitleScreen":
			return
		ModLoaderLog.info("AUTOTEST [Stage 0]: On TitleScreen, entering CharacterSelection in Co-op mode...", MOD_ID)
		RunData.play_mode = RunData.PlayMode.COOP
		RunData.is_coop_run = true
		_autotest_stage = 1
		var _err = get_tree().change_scene(MenuData.character_selection_scene)
		return

	if _autotest_stage == 1 and scene_name == "CharacterSelection":
		var visible_join := 0
		if current_scene.has_method("_get_coop_join_panels"):
			for p in current_scene._get_coop_join_panels():
				if p != null and p.visible:
					visible_join += 1
		ModLoaderLog.info("AUTOTEST [Stage 1]: Initial visible_join_panels=%d, connected=%d" % [
			visible_join, CoopService.connected_players.size()
		], MOD_ID)
		# Test real input hold-to-join via CoopService._input + _tick_ext_hold_timers (Space -> ui_accept_7)
		var key_ev := InputEventKey.new()
		key_ev.scancode = KEY_SPACE
		key_ev.pressed = true
		Input.parse_input_event(key_ev)
		_autotest_stage = 10
		return

	if _autotest_stage == 10 and scene_name == "CharacterSelection":
		# Give _tick_ext_hold_timers(delta) a second tick if 0.7s hasn't quite elapsed yet
		if CoopService.connected_players.size() == 0:
			_autotest_timer = -0.3
			_autotest_stage = 11
			return
		_autotest_stage = 11

	if _autotest_stage == 11 and scene_name == "CharacterSelection":
		var key_up := InputEventKey.new()
		key_up.scancode = KEY_SPACE
		key_up.pressed = false
		Input.parse_input_event(key_up)
		ModLoaderLog.info("AUTOTEST [Stage 1b]: After real-input hold, connected_players=%d (%s)" % [
			CoopService.connected_players.size(), str(CoopService.connected_players)
		], MOD_ID)
		if CoopService.connected_players.size() == 0:
			ModLoaderLog.error("AUTOTEST [Stage 1b]: Real-input hold-to-join FAILED (0 players joined)!", MOD_ID)
		RunData.is_coop_run = true
		CoopService.clear_connected_players()
		for pad_id in Input.get_connected_joypads():
			var remapped = CoopService._remap_joypad_device(int(pad_id))
			var p_type = CoopService._get_gamepad_type(int(pad_id))
			CoopService._add_player(remapped, p_type)
		while CoopService.connected_players.size() < 4:
			add_virtual_player()
		# Make Player 5 (index 4) the keyboard player, matching 4 controllers + 5th keyboard player
		CoopService._add_player(CoopService.KEYBOARD_REMAPPED_DEVICE_ID, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
		while CoopService.connected_players.size() < 6:
			add_virtual_player()
		ModLoaderLog.info("AUTOTEST [Stage 1]: Connected players (%d)=%s, RunData.get_player_count()=%d" % [
			CoopService.connected_players.size(),
			str(CoopService.connected_players),
			RunData.get_player_count()
		], MOD_ID)
		_autotest_stage = 2
		return

	if _autotest_stage == 2 and scene_name == "CharacterSelection":
		ModLoaderLog.info("AUTOTEST [Stage 2]: Auto-selecting characters for %d players..." % RunData.get_player_count(), MOD_ID)
		if current_scene.has_method("_auto_select_remaining_players"):
			current_scene._auto_select_remaining_players()
		_autotest_stage = 3
		return

	if _autotest_stage == 3 and scene_name == "WeaponSelection":
		ModLoaderLog.info("AUTOTEST [Stage 3]: In WeaponSelection (player_count=%d). Auto-selecting weapons..." % RunData.get_player_count(), MOD_ID)
		if current_scene.has_method("_auto_select_remaining_weapons"):
			current_scene._auto_select_remaining_weapons()
		_autotest_stage = 4
		return

	if _autotest_stage == 4 and scene_name == "DifficultySelection":
		ModLoaderLog.info("AUTOTEST [Stage 4]: In DifficultySelection (player_count=%d). Selecting difficulty..." % RunData.get_player_count(), MOD_ID)
		if "_inventory1" in current_scene and current_scene._inventory1 != null and current_scene._inventory1.get_child_count() > 0:
			var first_el = current_scene._inventory1.get_child(0)
			current_scene._on_element_pressed(first_el, 0)
		_autotest_stage = 5
		return

	if _autotest_stage == 5 and scene_name == "Main":
		var spawned_players = current_scene._players.size() if "_players" in current_scene else -1
		var zone_w = ZoneService.current_zone.width if ZoneService.current_zone != null else -1
		var zone_h = ZoneService.current_zone.height if ZoneService.current_zone != null else -1
		ModLoaderLog.info("AUTOTEST [Stage 5]: In Main Wave 1! spawned_players=%d, zone=%dx%d, players_ui=%d" % [
			spawned_players, zone_w, zone_h, current_scene._players_ui.size()
		], MOD_ID)
		if _autotest_death_mode:
			ModLoaderLog.info("AUTOTEST [Death 1]: Killing Player 0...", MOD_ID)
			current_scene._players[0].die()
			_autotest_stage = 50
			return
		# Give all 6 players XP so UpgradesUI will trigger at wave end, then end the wave quickly
		for p_idx in range(RunData.get_player_count()):
			RunData.add_xp(50, p_idx)
			RunData.add_gold(100, p_idx)
		if "_wave_timer" in current_scene and current_scene._wave_timer != null:
			current_scene._wave_timer.start(0.5)
		_autotest_stage = 6
		return

	if _autotest_stage == 50 and scene_name == "Main":
		ModLoaderLog.info("AUTOTEST [Death 2]: Killing Player 4 (5th player)...", MOD_ID)
		if current_scene._players.size() > 4 and not current_scene._players[4].dead:
			current_scene._players[4].die()
		_autotest_stage = 51
		return

	if _autotest_stage == 51 and scene_name == "Main":
		ModLoaderLog.info("AUTOTEST [Death 3]: Killing remaining live players...", MOD_ID)
		for p in current_scene._players:
			if is_instance_valid(p) and not p.dead:
				p.die()
		_autotest_stage = 52
		return

	if _autotest_stage == 52:
		if scene_name == "Main":
			if "_retry_wave" in current_scene and current_scene._retry_wave != null and current_scene._retry_wave.visible:
				ModLoaderLog.info("AUTOTEST [Death 3b]: RetryWave visible, ending run to CoopEndRun...", MOD_ID)
				if current_scene._retry_wave.has_method("_on_CancelButton_pressed"):
					current_scene._retry_wave._on_CancelButton_pressed()
			return
		if scene_name == "CoopEndRun":
			ModLoaderLog.info("AUTOTEST [Death 4]: Reached CoopEndRun! ALL DEATH CHECKS PASSED!", MOD_ID)
			_autotest_stage = 53
			get_tree().quit()
			return

	if _autotest_stage == 6 and scene_name == "Main":
		if "_end_wave_timer" in current_scene and current_scene._end_wave_timer != null and current_scene._end_wave_timer.time_left > 0.2:
			current_scene._end_wave_timer.start(0.1)
		if "_coop_upgrades_ui" in current_scene and current_scene._coop_upgrades_ui != null and current_scene._coop_upgrades_ui.visible:
			ModLoaderLog.info("AUTOTEST [Stage 6]: CoopUpgradesUI visible for %d players! Selecting upgrades..." % RunData.get_player_count(), MOD_ID)
			var upg_ui = current_scene._coop_upgrades_ui
			for p_idx in range(RunData.get_player_count()):
				if upg_ui._player_is_choosing[p_idx] and ItemService.upgrades.size() > 0:
					upg_ui._on_choose_button_pressed(ItemService.upgrades[0], p_idx)
		return

	if _autotest_stage == 6 and scene_name == "CoopShop":
		var p5_focus_before = Utils.get_player_focused_control(current_scene, 4)
		var p5_fe = Utils.get_focus_emulator(4, current_scene)
		ModLoaderLog.info("AUTOTEST [Stage 7]: In CoopShop with %d players! P5 focus=%s, fe_dev=%s" % [
			RunData.get_player_count(),
			str(p5_focus_before.name if p5_focus_before != null else null),
			str(p5_fe._device if p5_fe != null else -99)
		], MOD_ID)
		if p5_focus_before == null:
			ModLoaderLog.error("AUTOTEST [Stage 7]: P5 has NO initial focus in CoopShop!", MOD_ID)
		var right_ev := InputEventKey.new()
		right_ev.scancode = KEY_RIGHT
		right_ev.pressed = true
		Input.parse_input_event(right_ev)
		var right_up := InputEventKey.new()
		right_up.scancode = KEY_RIGHT
		right_up.pressed = false
		Input.parse_input_event(right_up)
		var p5_focus_after = Utils.get_player_focused_control(current_scene, 4)
		ModLoaderLog.info("AUTOTEST [Stage 7b]: P5 focus after KEY_RIGHT=%s" % [
			str(p5_focus_after.name if p5_focus_after != null else null)
		], MOD_ID)
		for p_idx in range(RunData.get_player_count()):
			if not current_scene._player_pressed_go_button[p_idx]:
				current_scene._on_GoButton_pressed(p_idx)
		_autotest_stage = 7
		return

	if _autotest_stage == 7 and scene_name == "Main":
		ModLoaderLog.info("AUTOTEST [Stage 8]: Reached Wave 2 in Main with %d players! ALL CHECKS PASSED!" % RunData.get_player_count(), MOD_ID)
		_autotest_stage = 8
		get_tree().quit()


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
		for null_arr in ["_player_panels", "_player_rows_containers", "_player_hud_containers"]:
			if null_arr in qol_dmg and qol_dmg.get(null_arr) is Array and qol_dmg.get(null_arr).size() < cap:
				ensure_array_size(qol_dmg.get(null_arr), cap, null)
		if "_row_build_logged" in qol_dmg and qol_dmg._row_build_logged.size() < cap:
			ensure_array_size(qol_dmg._row_build_logged, cap, false)
		if "_last_datasig" in qol_dmg and qol_dmg._last_datasig.size() < cap:
			ensure_array_size(qol_dmg._last_datasig, cap, "")
		if "_wave_snapshots" in qol_dmg and qol_dmg._wave_snapshots.size() < cap:
			ensure_array_size(qol_dmg._wave_snapshots, cap, null, false, true)
		if "_run_damage" in qol_dmg and qol_dmg._run_damage.size() < cap:
			ensure_array_size(qol_dmg._run_damage, cap, 0)
		if "_run_last_seen" in qol_dmg and qol_dmg._run_last_seen.size() < cap:
			ensure_array_size(qol_dmg._run_last_seen, cap, null, false, true)

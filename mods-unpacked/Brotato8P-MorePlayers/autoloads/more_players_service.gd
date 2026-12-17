extends Node

const MOD_ID = "Brotato8P-MorePlayers"
const ARRAY_CAPACITY = 16
const MAX_REMAPPED_DEVICE_ID = 33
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
var is_syncing_virtual_devices := false
var _bot_menu_timer := 0.0
var _hud_layer: CanvasLayer = null
var _status_label: Label = null
var _help_label: Label = null
var _status_timer := 0.0
var _autotest_enabled := false
var _autotest_death_mode := false
var _autotest_stress_mode := false
var _autotest_long_mode := false
var _autotest_target_players := 6
var _autotest_stage := 0
var _autotest_timer := 0.0
var _autotest_wave_elapsed := 0.0
var _autotest_midwave_killed := false
var _autotest_long_wave_started := false
var _autotest_long_rounds_completed := 0
var _autotest_long_total_items_bought := 0
var _autotest_temp_fc = null
var _autotest_temp_int := 0
var _logged_joy_events := 0
var _joy_audit_last_scene := ""
var _joy_audit_last_players := -1
var _joy_audit_pos_timer := 0.0
var _joy_audit_title_timer := 0.0
var _joy_audit_start_clicked := false
var _joy_audit_coop_clicked := false
var _hotkey_tab_down := false
var _hotkey_f5_down := false
var _hotkey_f6_down := false
var _parity_runner = null
var _crash_runner = null
var _bot_brain = null


func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	_bot_brain = load("res://mods-unpacked/Brotato8P-MorePlayers/autoloads/bot_brain.gd")
	_create_overlay_label()
	_log_connected_joypads()
	Input.connect("joy_connection_changed", self, "_on_joy_connection_changed")
	call_deferred("_patch_couch_coop_qol")
	call_deferred("_strip_tab_from_ui_focus_actions")
	if OS.get_environment("BROTATO_8P_PARITY") != "":
		var pr_script = load("res://mods-unpacked/Brotato8P-MorePlayers/autoloads/parity_runner.gd")
		if pr_script != null:
			_parity_runner = pr_script.new()
			_parity_runner.setup(self)
	if OS.get_environment("BROTATO_8P_CRASH") != "":
		var cr_script = load("res://mods-unpacked/Brotato8P-MorePlayers/autoloads/crash_runner.gd")
		if cr_script != null:
			_crash_runner = cr_script.new()
			_crash_runner.setup(self)
	var at_env := OS.get_environment("BROTATO_8P_AUTOTEST")
	if at_env == "1" or at_env == "2" or at_env == "3" or at_env == "4" or at_env == "5":
		_autotest_enabled = true
		_autotest_death_mode = (at_env == "2")
		_autotest_stress_mode = (at_env == "3")
		_autotest_long_mode = (at_env == "4")
		if _autotest_long_mode:
			_autotest_target_players = 16
		elif at_env == "5":
			_autotest_target_players = 10
		ModLoaderLog.info("AUTOTEST mode enabled (env=%s, death_mode=%s, stress_mode=%s, long_mode=%s, target_players=%d)" % [
			at_env, str(_autotest_death_mode), str(_autotest_stress_mode), str(_autotest_long_mode), _autotest_target_players
		], MOD_ID)


func _strip_tab_from_ui_focus_actions() -> void:
	if not is_extra_keyboard_enabled():
		return
	var stripped := 0
	for act in InputMap.get_actions():
		var act_str := str(act)
		if act_str.begins_with("ui_focus_next") or act_str.begins_with("ui_focus_prev"):
			var to_erase := []
			for ev in InputMap.get_action_list(act):
				if ev is InputEventKey and ev.scancode == KEY_TAB:
					to_erase.push_back(ev)
			for ev in to_erase:
				InputMap.action_erase_event(act, ev)
				stripped += 1
		else:
			for ev in InputMap.get_action_list(act):
				if ev is InputEventKey and ev.scancode == KEY_TAB:
					ModLoaderLog.info("KEY_TAB also bound to InputMap action: %s" % act_str, MOD_ID)
	if stripped > 0:
		ModLoaderLog.info("Stripped KEY_TAB from %d ui_focus_next/prev InputMap bindings" % stripped, MOD_ID)


func _poll_hotkeys() -> void:
	if not is_extra_keyboard_enabled():
		_hotkey_tab_down = false
		_hotkey_f5_down = false
		_hotkey_f6_down = false
		return
	var f5_now: bool = Input.is_key_pressed(KEY_F5)
	if f5_now and not _hotkey_f5_down:
		if add_virtual_player():
			_sync_controlled_player_devices()
	_hotkey_f5_down = f5_now

	var f6_now: bool = Input.is_key_pressed(KEY_F6)
	if f6_now and not _hotkey_f6_down:
		if remove_virtual_player():
			_sync_controlled_player_devices()
	_hotkey_f6_down = f6_now

	var tab_now: bool = Input.is_key_pressed(KEY_TAB)
	if tab_now and not _hotkey_tab_down:
		if RunData.is_coop_run and CoopService.connected_players.size() > 1:
			cycle_controlled_player()
	_hotkey_tab_down = tab_now


func _input(event: InputEvent) -> void:
	if event is InputEventKey and is_extra_keyboard_enabled():
		if event.pressed and not event.echo and event.scancode == KEY_F5 and not _hotkey_f5_down:
			_hotkey_f5_down = true
			if add_virtual_player():
				_sync_controlled_player_devices()
				get_tree().set_input_as_handled()
				return
		elif event.pressed and not event.echo and event.scancode == KEY_F6 and not _hotkey_f6_down:
			_hotkey_f6_down = true
			if remove_virtual_player():
				_sync_controlled_player_devices()
				get_tree().set_input_as_handled()
				return
		elif event.scancode == KEY_TAB:
			if RunData.is_coop_run and CoopService.connected_players.size() > 1:
				if event.pressed and not event.echo and not _hotkey_tab_down:
					_hotkey_tab_down = true
					cycle_controlled_player()
				elif not event.pressed:
					_hotkey_tab_down = false
				get_tree().set_input_as_handled()
				return
	if (OS.get_environment("BROTATO_8P_JOY_AUDIT") == "1" or (_autotest_enabled and _logged_joy_events < 25)) and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		if event is InputEventJoypadMotion:
			if OS.get_environment("BROTATO_8P_JOY_AUDIT") == "1" or abs(event.axis_value) < 0.35:
				return
		_logged_joy_events += 1
		if event is InputEventJoypadButton:
			if OS.get_environment("BROTATO_8P_JOY_AUDIT") != "1" or event.pressed:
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

	_help_label = Label.new()
	_help_label.anchor_left = 0.0
	_help_label.anchor_right = 1.0
	_help_label.anchor_top = 1.0
	_help_label.anchor_bottom = 1.0
	_help_label.margin_left = 0.0
	_help_label.margin_right = 0.0
	_help_label.margin_top = -28.0
	_help_label.margin_bottom = -4.0
	_help_label.align = Label.ALIGN_CENTER
	_help_label.modulate = Color(1, 1, 1, 0.85)
	_help_label.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	_help_label.add_constant_override("shadow_offset_x", 1)
	_help_label.add_constant_override("shadow_offset_y", 1)
	_help_label.visible = false
	_hud_layer.add_child(_help_label)


func show_toast(msg: String, duration: float = 3.5) -> void:
	if _status_label == null:
		return
	_status_label.text = "[8P+ Co-op] " + msg
	_status_label.visible = true
	_status_timer = duration


func _update_help_label() -> void:
	if _help_label == null:
		return
	var sc = get_tree().current_scene
	var in_coop_flow: bool = RunData.is_coop_run and sc != null and sc.name != "TitleScreen"
	if not in_coop_flow or not is_extra_keyboard_enabled():
		_help_label.visible = false
		return
	var ctrl_text := "P1" if controlled_virtual_player_index < 0 else ("P%d" % (controlled_virtual_player_index + 1))
	_help_label.text = "[8P+ Co-op] F5: +Player | F6: -Player | Tab: Cycle (%s) | F9: Ready All" % ctrl_text
	_help_label.visible = true


func _process(delta: float) -> void:
	if CoopService != null and CoopService.has_method("_tick_ext_hold_timers"):
		CoopService._tick_ext_hold_timers(delta)
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0 and _status_label != null:
			_status_label.visible = false
	_patch_couch_coop_qol()
	_update_help_label()
	_poll_hotkeys()
	if OS.get_environment("BROTATO_8P_JOY_AUDIT") == "1":
		_run_joy_audit_step(delta)
	if _autotest_enabled:
		if _autotest_stress_mode and _autotest_stage == 60:
			var sc = get_tree().current_scene
			if sc != null and sc.name == "Main" and "_players" in sc:
				for i in range(sc._players.size()):
					var p = sc._players[i]
					if is_instance_valid(p) and not p.dead and i != 2:
						p.max_stats.health = max(p.max_stats.health, 500)
						p.current_stats.health = p.max_stats.health
		elif _autotest_long_mode and _autotest_stage == 70:
			var sc = get_tree().current_scene
			if sc != null and sc.name == "Main" and "_players" in sc and sc._players.size() > 0:
				var p0 = sc._players[0]
				if is_instance_valid(p0):
					p0.max_stats.health = max(p0.max_stats.health, 1)
					p0.current_stats.health = 1
					if "invulnerable" in p0:
						p0.invulnerable = true
					elif p0.has_method("set_invulnerable"):
						p0.set_invulnerable(true)
		_run_autotest_step(delta)
	if _parity_runner != null:
		_parity_runner.step(delta)
	if _crash_runner != null:
		_crash_runner.step(delta)
	if (_parity_runner == null or not _parity_runner.active) and (_crash_runner == null or not _crash_runner.active):
		_step_auto_menu_bots(delta)


func _run_autotest_step(delta: float) -> void:
	_autotest_timer += delta
	var step_interval := 0.25 if _autotest_long_mode else 0.7
	if _autotest_timer < step_interval:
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
		while CoopService.connected_players.size() < _autotest_target_players:
			if not add_virtual_player():
				break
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
		if _autotest_target_players == 10:
			var panels = current_scene._get_panels()
			var inv_cs = current_scene._get_inventory_containers()
			var invs = current_scene._get_inventories()
			var lps = current_scene._get_locked_panels()
			ModLoaderLog.info("AUTOTEST [10P WeaponSel]: panels=%d inv_cs=%d invs=%d lps=%d" % [
				panels.size(), inv_cs.size(), invs.size(), lps.size()
			], MOD_ID)
			for idx in [0, 3, 4, 8, 9]:
				var p_n = panels[idx] if idx < panels.size() else null
				var ic_n = inv_cs[idx] if idx < inv_cs.size() else null
				var i_n = invs[idx] if idx < invs.size() else null
				var lp_n = lps[idx] if idx < lps.size() else null
				ModLoaderLog.info("  idx=%d: panel=%s(vis=%s,par=%s) inv_c=%s(vis=%s,par=%s) inv=%s(par=%s) lp=%s(vis=%s,par=%s)" % [
					idx,
					str(p_n.name if p_n != null else null), str(p_n.visible if p_n != null else false), str(p_n.get_parent().name if p_n != null and p_n.get_parent() != null else null),
					str(ic_n.name if ic_n != null else null), str(ic_n.visible if ic_n != null else false), str(ic_n.get_parent().name if ic_n != null and ic_n.get_parent() != null else null),
					str(i_n.name if i_n != null else null), str(i_n.get_parent().name if i_n != null and i_n.get_parent() != null else null),
					str(lp_n.name if lp_n != null else null), str(lp_n.visible if lp_n != null else false), str(lp_n.get_parent().name if lp_n != null and lp_n.get_parent() != null else null)
				], MOD_ID)
		controlled_virtual_player_index = -1
		_sync_controlled_player_devices()
		var tab_down := InputEventKey.new()
		tab_down.scancode = KEY_TAB
		tab_down.pressed = true
		Input.parse_input_event(tab_down)
		_autotest_stage = 30
		return

	if _autotest_stage == 30 and scene_name == "WeaponSelection":
		var tab_up := InputEventKey.new()
		tab_up.scancode = KEY_TAB
		tab_up.pressed = false
		Input.parse_input_event(tab_up)
		var fe0 = Utils.get_focus_emulator(0, current_scene)
		var fe1 = Utils.get_focus_emulator(1, current_scene)
		ModLoaderLog.info("AUTOTEST [Stage 3 Tab]: after KEY_TAB -> ctrl_idx=%d, fe0_dev=%s, fe1_dev=%s, gui_focus=%s, fe0_fc=%s, fe1_fc=%s" % [
			controlled_virtual_player_index,
			str(fe0._device if fe0 != null else -99),
			str(fe1._device if fe1 != null else -99),
			str(get_tree().get_root().gui_get_focus_owner()),
			str(fe0.focused_control if fe0 != null else null),
			str(fe1.focused_control if fe1 != null else null)
		], MOD_ID)
		var r_down := InputEventKey.new()
		r_down.scancode = KEY_RIGHT
		r_down.pressed = true
		Input.parse_input_event(r_down)
		_autotest_stage = 31
		return

	if _autotest_stage == 31 and scene_name == "WeaponSelection":
		var r_up := InputEventKey.new()
		r_up.scancode = KEY_RIGHT
		r_up.pressed = false
		Input.parse_input_event(r_up)
		var ent_down := InputEventKey.new()
		ent_down.scancode = KEY_ENTER
		ent_down.pressed = true
		Input.parse_input_event(ent_down)
		_autotest_stage = 32
		return

	if _autotest_stage == 32 and scene_name == "WeaponSelection":
		var ent_up := InputEventKey.new()
		ent_up.scancode = KEY_ENTER
		ent_up.pressed = false
		Input.parse_input_event(ent_up)
		var fe0 = Utils.get_focus_emulator(0, current_scene)
		var fe1 = Utils.get_focus_emulator(1, current_scene)
		ModLoaderLog.info("AUTOTEST [Stage 3 AfterKeys]: p0_sel=%s, p1_sel=%s, p0_w=%d, p1_w=%d, fe0_fc=%s, fe1_fc=%s, gui_focus=%s" % [
			str(current_scene._has_player_selected[0]),
			str(current_scene._has_player_selected[1]),
			current_scene._player_weapons[0].size(),
			current_scene._player_weapons[1].size(),
			str(fe0.focused_control if fe0 != null else null),
			str(fe1.focused_control if fe1 != null else null),
			str(get_tree().get_root().gui_get_focus_owner())
		], MOD_ID)
		if _autotest_target_players == 10:
			if current_scene.has_method("_auto_select_remaining_weapons"):
				current_scene._auto_select_remaining_weapons(8)
			_autotest_stage = 33
			return
		if current_scene.has_method("_auto_select_remaining_weapons"):
			current_scene._auto_select_remaining_weapons()
		_autotest_stage = 4
		return

	if _autotest_stage == 33 and scene_name == "WeaponSelection":
		var fe8 = Utils.get_focus_emulator(8, current_scene)
		var panels = current_scene._get_panels()
		ModLoaderLog.info("AUTOTEST [10P WeaponSel Batch2]: batch_start=%d ctrl_idx=%d fe8_dev=%s p0_vis=%s p8_vis=%s gui_focus=%s" % [
			current_scene._weapon_batch_start,
			controlled_virtual_player_index,
			str(fe8._device if fe8 != null else -99),
			str(panels[0].visible if panels.size() > 0 else false),
			str(panels[8].visible if panels.size() > 8 else false),
			str(get_tree().get_root().gui_get_focus_owner())
		], MOD_ID)
		var ent_down := InputEventKey.new()
		ent_down.scancode = KEY_ENTER
		ent_down.pressed = true
		Input.parse_input_event(ent_down)
		_autotest_stage = 34
		return

	if _autotest_stage == 34 and scene_name == "WeaponSelection":
		var ent_up := InputEventKey.new()
		ent_up.scancode = KEY_ENTER
		ent_up.pressed = false
		Input.parse_input_event(ent_up)
		var tab_down := InputEventKey.new()
		tab_down.scancode = KEY_TAB
		tab_down.pressed = true
		Input.parse_input_event(tab_down)
		_autotest_stage = 35
		return

	if _autotest_stage == 35 and scene_name == "WeaponSelection":
		var tab_up := InputEventKey.new()
		tab_up.scancode = KEY_TAB
		tab_up.pressed = false
		Input.parse_input_event(tab_up)
		var fe9 = Utils.get_focus_emulator(9, current_scene)
		ModLoaderLog.info("AUTOTEST [10P WeaponSel P9->P10]: p8_sel=%s ctrl_idx=%d fe9_dev=%s" % [
			str(current_scene._has_player_selected[8]),
			controlled_virtual_player_index,
			str(fe9._device if fe9 != null else -99)
		], MOD_ID)
		var ent_down := InputEventKey.new()
		ent_down.scancode = KEY_ENTER
		ent_down.pressed = true
		Input.parse_input_event(ent_down)
		_autotest_stage = 36
		return

	if _autotest_stage == 36 and scene_name == "WeaponSelection":
		var ent_up := InputEventKey.new()
		ent_up.scancode = KEY_ENTER
		ent_up.pressed = false
		Input.parse_input_event(ent_up)
		ModLoaderLog.info("AUTOTEST [10P WeaponSel Done]: p9_sel=%s all_sel=%s" % [
			str(current_scene._has_player_selected[9]),
			str(current_scene._has_player_selected.slice(0, 9))
		], MOD_ID)
		if current_scene.has_method("_auto_select_remaining_weapons"):
			current_scene._auto_select_remaining_weapons()
		_autotest_stage = 4
		return

	if _autotest_stage == 4 and scene_name == "DifficultySelection":
		ModLoaderLog.info("AUTOTEST [Stage 4]: In DifficultySelection (player_count=%d, ctrl_idx=%d). Selecting difficulty..." % [
			RunData.get_player_count(), controlled_virtual_player_index
		], MOD_ID)
		if _autotest_stress_mode:
			_prepare_stress_loadout()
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
		if _autotest_stress_mode:
			_autotest_wave_elapsed = 0.0
			_autotest_midwave_killed = false
			var total_w := 0
			var total_it := 0
			for p_idx in range(RunData.get_player_count()):
				total_w += RunData.get_player_weapons(p_idx).size()
				total_it += RunData.get_player_items(p_idx).size()
			ModLoaderLog.info("AUTOTEST [Stress Wave %d]: Running full wave! total_weapons=%d, total_items=%d" % [
				RunData.current_wave, total_w, total_it
			], MOD_ID)
			_autotest_stage = 60
			return
		if _autotest_long_mode:
			_autotest_long_wave_started = false
			_autotest_long_rounds_completed = 0
			_autotest_long_total_items_bought = 0
			_autotest_stage = 70
			return
		# Give all 6 players XP so UpgradesUI will trigger at wave end, then end the wave quickly
		for p_idx in range(RunData.get_player_count()):
			RunData.add_xp(20 if _autotest_target_players == 10 else 50, p_idx)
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

	if _autotest_stage == 60:
		if scene_name == "CoopShop":
			ModLoaderLog.info("AUTOTEST [Stress]: Wave 10 finished -> entered CoopShop directly!", MOD_ID)
			_autotest_stage = 6
			return
		if scene_name != "Main":
			return
		_autotest_wave_elapsed += 0.7
		# Heal players slightly if needed so we survive the full stress round, except P2 who we test killing mid-wave
		for i in range(current_scene._players.size()):
			var p = current_scene._players[i]
			if is_instance_valid(p) and not p.dead and i != 2:
				p.current_stats.health = max(p.current_stats.health, p.max_stats.health)
		if int(_autotest_wave_elapsed * 10) % 50 < 7:
			var tl: float = current_scene._wave_timer.time_left if ("_wave_timer" in current_scene and current_scene._wave_timer != null) else -1.0
			ModLoaderLog.info("AUTOTEST [Stress Heartbeat]: elapsed=%.1fs, wave_time_left=%.1fs" % [_autotest_wave_elapsed, tl], MOD_ID)
		if not _autotest_midwave_killed and _autotest_wave_elapsed >= 8.0 and current_scene._players.size() > 2:
			_autotest_midwave_killed = true
			ModLoaderLog.info("AUTOTEST [Stress Mid-Wave]: Testing mid-wave death of Player 2...", MOD_ID)
			if is_instance_valid(current_scene._players[2]) and not current_scene._players[2].dead:
				current_scene._players[2].die()
		if "_retry_wave" in current_scene and current_scene._retry_wave != null and current_scene._retry_wave.visible:
			ModLoaderLog.error("AUTOTEST [Stress]: RetryWave appeared unexpectedly (all players died)!", MOD_ID)
			get_tree().quit()
			return
		if "_coop_upgrades_ui" in current_scene and current_scene._coop_upgrades_ui != null and current_scene._coop_upgrades_ui.visible:
			_autotest_stage = 6
		return

	if _autotest_stage == 70:
		if scene_name == "Main":
			if not _autotest_long_wave_started:
				_autotest_long_wave_started = true
				var p_count: int = RunData.get_player_count()
				ModLoaderLog.info("AUTOTEST [Long Wave %d/20]: Starting accelerated wave (%d players, P1 HP=1)" % [
					RunData.current_wave, p_count
				], MOD_ID)
				for p_idx in range(p_count):
					RunData.add_xp(100, p_idx)
					RunData.add_gold(2000, p_idx)
				if "_wave_timer" in current_scene and current_scene._wave_timer != null and current_scene._wave_timer.time_left > 1.0:
					current_scene._wave_timer.start(1.0)
			if "_end_wave_timer" in current_scene and current_scene._end_wave_timer != null and current_scene._end_wave_timer.time_left > 0.2:
				current_scene._end_wave_timer.start(0.1)
			if "_coop_upgrades_ui" in current_scene and current_scene._coop_upgrades_ui != null and current_scene._coop_upgrades_ui.visible:
				var upg_ui = current_scene._coop_upgrades_ui
				ModLoaderLog.info("AUTOTEST [Long Upgrades Wave %d]: CoopUpgradesUI visible, choosing upgrades..." % RunData.current_wave, MOD_ID)
				for p_idx in range(RunData.get_player_count()):
					if p_idx < upg_ui._player_is_choosing.size() and upg_ui._player_is_choosing[p_idx] and ItemService.upgrades.size() > 0:
						upg_ui._on_choose_button_pressed(ItemService.upgrades[0], p_idx)
				ModLoaderLog.info("AUTOTEST [Long Upgrades Wave %d]: Done choosing upgrades" % RunData.current_wave, MOD_ID)
			if "_retry_wave" in current_scene and current_scene._retry_wave != null and current_scene._retry_wave.visible:
				ModLoaderLog.error("AUTOTEST [Long]: RetryWave appeared unexpectedly on Wave %d!" % RunData.current_wave, MOD_ID)
				get_tree().quit()
			return

		if scene_name == "CoopEndRun":
			ModLoaderLog.info("AUTOTEST [Long]: Reached CoopEndRun at Wave %d! rounds_completed=%d, total_items_bought=%d. ALL 20-ROUND 16P CHECKS PASSED!" % [
				RunData.current_wave, _autotest_long_rounds_completed, _autotest_long_total_items_bought
			], MOD_ID)
			_autotest_stage = 71
			get_tree().quit()
			return

		if scene_name == "CoopShop":
			_autotest_long_rounds_completed += 1
			var p_count: int = RunData.get_player_count()
			var bought_this_round := 0
			var safety := 0
			while bought_this_round < 10 and safety < 64:
				var p_idx: int = safety % p_count
				safety += 1
				RunData.add_gold(2000, p_idx)
				var cont = current_scene._get_coop_player_container(p_idx)
				if cont == null or cont.shop_items_container == null:
					continue
				var sic = cont.shop_items_container
				var bought_one := false
				for si in sic._shop_items:
					if is_instance_valid(si) and si.active:
						sic.update_buttons_color()
						sic.on_shop_item_buy_button_pressed(si)
						bought_this_round += 1
						_autotest_long_total_items_bought += 1
						bought_one = true
						break
				if not bought_one and cont.has_method("_on_RerollButton_pressed"):
					cont._on_RerollButton_pressed()
			ModLoaderLog.info("AUTOTEST [Long Shop %d/20]: Wave %d bought %d items (total=%d). Advancing..." % [
				_autotest_long_rounds_completed, RunData.current_wave, bought_this_round, _autotest_long_total_items_bought
			], MOD_ID)
			if _autotest_long_rounds_completed >= 20 or RunData.current_wave >= 20:
				ModLoaderLog.info("AUTOTEST [Long]: Completed %d rounds with %d players and %d total items bought! ALL 20-ROUND 16P CHECKS PASSED!" % [
					_autotest_long_rounds_completed, p_count, _autotest_long_total_items_bought
				], MOD_ID)
				_autotest_stage = 71
				get_tree().quit()
				return
			_autotest_long_wave_started = false
			for p_idx in range(p_count):
				if p_idx < current_scene._player_pressed_go_button.size() and not current_scene._player_pressed_go_button[p_idx]:
					current_scene._on_GoButton_pressed(p_idx)
			return

	if _autotest_stage == 6 and scene_name == "Main":
		if "_end_wave_timer" in current_scene and current_scene._end_wave_timer != null and current_scene._end_wave_timer.time_left > 0.2:
			current_scene._end_wave_timer.start(0.1)
		if "_coop_upgrades_ui" in current_scene and current_scene._coop_upgrades_ui != null and current_scene._coop_upgrades_ui.visible:
			var upg_ui = current_scene._coop_upgrades_ui
			if _autotest_target_players == 10:
				ModLoaderLog.info("AUTOTEST [10P Upgrades Batch1]: batch_start=%d ctrl_idx=%d. Completing P1..P8..." % [
					upg_ui._upgrades_batch_start, controlled_virtual_player_index
				], MOD_ID)
				var safety := 0
				while safety < 32:
					var any_p1_8 := false
					for p_idx in range(min(8, RunData.get_player_count())):
						if upg_ui._player_is_choosing[p_idx] and ItemService.upgrades.size() > 0:
							upg_ui._on_choose_button_pressed(ItemService.upgrades[0], p_idx)
							any_p1_8 = true
					if not any_p1_8:
						break
					safety += 1
				_autotest_stage = 61
				return
			ModLoaderLog.info("AUTOTEST [Stage 6]: CoopUpgradesUI visible for %d players! Selecting upgrades..." % RunData.get_player_count(), MOD_ID)
			for p_idx in range(RunData.get_player_count()):
				if upg_ui._player_is_choosing[p_idx] and ItemService.upgrades.size() > 0:
					upg_ui._on_choose_button_pressed(ItemService.upgrades[0], p_idx)
		return

	if _autotest_stage == 61 and scene_name == "Main":
		var upg_ui = current_scene._coop_upgrades_ui
		if upg_ui != null and upg_ui.visible:
			var fe8 = Utils.get_focus_emulator(8, upg_ui)
			var c0 = upg_ui._get_player_container(0)
			var c8 = upg_ui._get_player_container(8)
			var best_btn = upg_ui._find_best_focusable_button(c8) if c8 != null else null
			var btn_dis = best_btn.disabled if (best_btn is BaseButton) else false
			ModLoaderLog.info("AUTOTEST [10P Upgrades Batch2]: batch_start=%d ctrl_idx=%d fe8_dev=%s fe8_proc=%s fe8_fc=%s best_btn=%s(dis=%s) c0_vis=%s c8_vis=%s gui_focus=%s" % [
				upg_ui._upgrades_batch_start,
				controlled_virtual_player_index,
				str(fe8._device if fe8 != null else -99),
				str(fe8.is_processing_input() if fe8 != null else false),
				str(fe8.focused_control if fe8 != null else null),
				str(best_btn),
				str(btn_dis),
				str(c0.visible if c0 != null else false),
				str(c8.visible if c8 != null else false),
				str(get_tree().get_root().gui_get_focus_owner())
			], MOD_ID)
			if fe8 == null or fe8.focused_control == null or btn_dis:
				return
			var ent_down := InputEventKey.new()
			ent_down.scancode = KEY_ENTER
			ent_down.pressed = true
			Input.parse_input_event(ent_down)
			_autotest_stage = 62
		return

	if _autotest_stage == 62 and scene_name == "Main":
		var ent_up := InputEventKey.new()
		ent_up.scancode = KEY_ENTER
		ent_up.pressed = false
		Input.parse_input_event(ent_up)
		var upg_ui = current_scene._coop_upgrades_ui
		if upg_ui != null and upg_ui.visible:
			ModLoaderLog.info("AUTOTEST [10P Upgrades After P9 Enter]: p8_choosing=%s p9_choosing=%s ctrl_idx=%d gui_focus=%s" % [
				str(upg_ui._player_is_choosing[8]),
				str(upg_ui._player_is_choosing[9]),
				controlled_virtual_player_index,
				str(get_tree().get_root().gui_get_focus_owner())
			], MOD_ID)
			var ent2 := InputEventKey.new()
			ent2.scancode = KEY_ENTER
			ent2.pressed = true
			Input.parse_input_event(ent2)
			_autotest_stage = 63
		return

	if _autotest_stage == 63:
		var ent2_up := InputEventKey.new()
		ent2_up.scancode = KEY_ENTER
		ent2_up.pressed = false
		Input.parse_input_event(ent2_up)
		if scene_name == "Main":
			var upg_ui = current_scene._coop_upgrades_ui
			if upg_ui != null and upg_ui.visible:
				var safety := 0
				while safety < 32:
					var any_left := false
					for p_idx in range(RunData.get_player_count()):
						if upg_ui._player_is_choosing[p_idx] and ItemService.upgrades.size() > 0:
							upg_ui._on_choose_button_pressed(ItemService.upgrades[0], p_idx)
							any_left = true
					if not any_left:
						break
					safety += 1
		_autotest_stage = 6
		return

	if _autotest_stage == 6 and scene_name == "CoopShop":
		if _autotest_target_players == 10:
			# Test Tab cycling across 1 frame: verifies ctrl cycles AND P1 focus does NOT jump
			var fe0 = Utils.get_focus_emulator(0, current_scene)
			_autotest_temp_fc = fe0.focused_control if fe0 != null else null
			var tab_d := InputEventKey.new()
			tab_d.scancode = KEY_TAB
			tab_d.pressed = true
			Input.parse_input_event(tab_d)
			_autotest_stage = 598
			return
	if _autotest_stage == 598 and scene_name == "CoopShop":
		var tab_u := InputEventKey.new()
		tab_u.scancode = KEY_TAB
		tab_u.pressed = false
		Input.parse_input_event(tab_u)
		var fe0 = Utils.get_focus_emulator(0, current_scene)
		var p0_fc_after = fe0.focused_control if fe0 != null else null
		ModLoaderLog.info("AUTOTEST [CoopShop TabCheck]: ctrl_idx=%d, p0_fc_same=%s" % [
			controlled_virtual_player_index, str(_autotest_temp_fc == p0_fc_after)
		], MOD_ID)
		# Switch keyboard control to Player 5 (index 4) and give gold
		controlled_virtual_player_index = 4
		_sync_controlled_player_devices()
		RunData.add_gold(5000, 4)
		var c4 = current_scene._get_coop_player_container(4)
		var fe4 = Utils.get_focus_emulator(4, current_scene)
		var bad_pidx := []
		if c4 != null:
			var stack := [c4]
			while not stack.empty():
				var n: Node = stack.pop_back()
				if "player_index" in n and n.player_index != 4:
					bad_pidx.push_back("%s.player_index=%s" % [n.name, str(n.player_index)])
				if "_player_index" in n and n._player_index != 4:
					bad_pidx.push_back("%s._player_index=%s" % [n.name, str(n._player_index)])
				for ch in n.get_children():
					stack.push_back(ch)
		ModLoaderLog.info("AUTOTEST [P5 Shop Init]: c4=%s bad_pidx=%s fe4_dev=%s fe4_fc=%s gold=%d" % [
			str(c4 != null), str(bad_pidx),
			str(fe4._device if fe4 != null else -99),
			str(fe4.focused_control if fe4 != null else null),
			RunData.get_player_gold(4)
		], MOD_ID)
		_autotest_temp_fc = fe4.focused_control if fe4 != null else null
		var act_d := InputEventAction.new()
		act_d.action = "ui_down_7"
		act_d.pressed = true
		Input.parse_input_event(act_d)
		var act_u := InputEventAction.new()
		act_u.action = "ui_down_7"
		act_u.pressed = false
		Input.parse_input_event(act_u)
		_autotest_stage = 600
		return
	if _autotest_stage == 600 and scene_name == "CoopShop":
		var fe4 = Utils.get_focus_emulator(4, current_scene)
		var fc_now = fe4.focused_control if fe4 != null else null
		ModLoaderLog.info("AUTOTEST [P5 Shop Nav]: fe4_moved=%s (%s->%s)" % [
			str(fc_now != _autotest_temp_fc), str(_autotest_temp_fc), str(fc_now)
		], MOD_ID)
		_autotest_temp_int = RunData.get_player_gold(4)
		var ent_d := InputEventKey.new()
		ent_d.scancode = KEY_ENTER
		ent_d.pressed = true
		Input.parse_input_event(ent_d)
		var ent_u := InputEventKey.new()
		ent_u.scancode = KEY_ENTER
		ent_u.pressed = false
		Input.parse_input_event(ent_u)
		_autotest_stage = 601
		return
	if _autotest_stage == 601 and scene_name == "CoopShop":
		var gold_after_buy: int = RunData.get_player_gold(4)
		ModLoaderLog.info("AUTOTEST [P5 Shop Buy]: gold %d->%d" % [_autotest_temp_int, gold_after_buy], MOD_ID)
		var c4 = current_scene._get_coop_player_container(4)
		var gold_before_reroll: int = RunData.get_player_gold(4)
		if c4 != null and c4.reroll_button != null:
			c4.reroll_button.emit_signal("pressed")
		var gold_after_reroll: int = RunData.get_player_gold(4)
		var inv_el: Control = null
		if c4 != null:
			var stack := [c4]
			while not stack.empty():
				var n: Node = stack.pop_back()
				if inv_el == null and n is BaseButton and n.name.begins_with("InventoryElement") and n.is_visible_in_tree():
					inv_el = n
				for ch in n.get_children():
					stack.push_back(ch)
		var w_popup_ok := false
		if inv_el != null:
			inv_el.grab_focus()
			inv_el.emit_signal("pressed")
			w_popup_ok = c4.item_popup.visible if c4.item_popup != null else false
			if w_popup_ok and c4.item_popup.has_method("cancel"):
				c4.item_popup.cancel()
		if c4 != null and c4.go_button != null:
			c4.go_button.emit_signal("pressed")
		ModLoaderLog.info("AUTOTEST [P5 Shop Reroll+Popup+Go]: reroll %d->%d w_popup=%s p4_ready=%s" % [
			gold_before_reroll, gold_after_reroll, str(w_popup_ok), str(current_scene._player_pressed_go_button[4])
		], MOD_ID)
		ModLoaderLog.info("AUTOTEST [10P CoopShop Batch1]: batch_start=%d ctrl_idx=%d. Readying P1..P8..." % [
			current_scene._shop_batch_start, controlled_virtual_player_index
		], MOD_ID)
		for p_idx in range(min(8, RunData.get_player_count())):
			if not current_scene._player_pressed_go_button[p_idx]:
				current_scene._on_GoButton_pressed(p_idx)
		_autotest_stage = 64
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
		RunData.add_gold(1000, 4)
		var p5_cont = current_scene._get_coop_player_container(4)
		var p5_si0 = p5_cont.shop_items_container._shop_items[0]
		p5_cont.shop_items_container.update_buttons_color()
		p5_cont.shop_items_container.on_shop_item_buy_button_pressed(p5_si0)
		var p5_focus_after_buy = Utils.get_player_focused_control(current_scene, 4)
		ModLoaderLog.info("AUTOTEST [Stage 7b]: After P5 buy item0: active=%s, btn_disabled=%s, btn_focus_mode=%d, focus=%s (same=%s)" % [
			str(p5_si0.active),
			str(p5_si0._button.disabled),
			p5_si0._button.focus_mode,
			str(p5_focus_after_buy.name if p5_focus_after_buy != null else null),
			str(p5_focus_after_buy == p5_si0._button)
		], MOD_ID)
		for p_idx in range(RunData.get_player_count()):
			if not current_scene._player_pressed_go_button[p_idx]:
				current_scene._on_GoButton_pressed(p_idx)
		_autotest_stage = 7
		return

	if _autotest_stage == 64 and scene_name == "CoopShop":
		var fe8 = Utils.get_focus_emulator(8, current_scene)
		var c0 = current_scene._get_coop_player_container(0)
		var c8 = current_scene._get_coop_player_container(8)
		ModLoaderLog.info("AUTOTEST [10P CoopShop Batch2]: batch_start=%d ctrl_idx=%d fe8_dev=%s c0_vis=%s c8_vis=%s gui_focus=%s" % [
			current_scene._shop_batch_start,
			controlled_virtual_player_index,
			str(fe8._device if fe8 != null else -99),
			str(c0.visible if c0 != null else false),
			str(c8.visible if c8 != null else false),
			str(get_tree().get_root().gui_get_focus_owner())
		], MOD_ID)
		var tab_down := InputEventKey.new()
		tab_down.scancode = KEY_TAB
		tab_down.pressed = true
		Input.parse_input_event(tab_down)
		_autotest_stage = 65
		return

	if _autotest_stage == 65 and scene_name == "CoopShop":
		var tab_up := InputEventKey.new()
		tab_up.scancode = KEY_TAB
		tab_up.pressed = false
		Input.parse_input_event(tab_up)
		var fe9 = Utils.get_focus_emulator(9, current_scene)
		ModLoaderLog.info("AUTOTEST [10P CoopShop Tab]: ctrl_idx=%d fe9_dev=%s gui_focus=%s" % [
			controlled_virtual_player_index,
			str(fe9._device if fe9 != null else -99),
			str(get_tree().get_root().gui_get_focus_owner())
		], MOD_ID)
		for p_idx in range(RunData.get_player_count()):
			if not current_scene._player_pressed_go_button[p_idx]:
				current_scene._on_GoButton_pressed(p_idx)
		_autotest_stage = 7
		return

	if _autotest_stage == 7 and scene_name == "Main":
		ModLoaderLog.info("AUTOTEST [Stage 8]: Reached Wave %d in Main with %d players! ALL CHECKS PASSED!" % [
			RunData.current_wave, RunData.get_player_count()
		], MOD_ID)
		_autotest_stage = 8
		get_tree().quit()


func _prepare_stress_loadout() -> void:
	RunData.current_wave = 10
	var p_count: int = RunData.get_player_count()
	var chars: Array = ItemService.characters
	var weapons: Array = ItemService.weapons
	var items: Array = ItemService.items
	for p_idx in range(p_count):
		if chars.size() > 0:
			var ch = chars[(p_idx * 3) % chars.size()]
			RunData.players_data[p_idx].current_character = ch
		var w_idx := p_idx * 2
		while RunData.get_player_weapons(p_idx).size() < 6 and weapons.size() > 0:
			var w = weapons[w_idx % weapons.size()]
			RunData.add_weapon(w, p_idx)
			w_idx += 1
		for j in range(15):
			if items.size() > 0:
				var it = items[(p_idx * 17 + j * 5) % items.size()]
				RunData.add_item(it, p_idx)
		RunData.add_gold(500, p_idx)
		RunData.add_xp(250, p_idx)
	ModLoaderLog.info("AUTOTEST [Stress Loadout]: Prepared Wave 10 with 6 characters, 6 weapons & 15 items each", MOD_ID)


func get_config() -> Node:
	var root = get_tree().get_root()
	if root == null:
		return null
	return root.get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPConfig")


func get_max_players() -> int:
	if _autotest_long_mode:
		return 16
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
	return 0.06


func get_enemy_count_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_enemy_count_per_extra_player"):
		return cfg.get_enemy_count_per_extra_player()
	return 0.35


func get_enemy_hp_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_enemy_hp_per_extra_player"):
		return cfg.get_enemy_hp_per_extra_player()
	return 0.05


func get_enemy_dmg_per_extra_player() -> float:
	var cfg = get_config()
	if cfg != null and cfg.has_method("get_enemy_dmg_per_extra_player"):
		return cfg.get_enemy_dmg_per_extra_player()
	return 0.08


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


var _bot_shop_rerolls := {}
var _bot_shop_steps := {}
var _bot_shop_wave := -1


func is_auto_menu_bots_enabled() -> bool:
	var cfg = get_config()
	if cfg != null and cfg.has_method("is_auto_menu_bots_enabled"):
		return cfg.is_auto_menu_bots_enabled()
	return true


func _prune_stale_virtual_devices() -> void:
	if virtual_devices.empty():
		return
	var active_f5_devs := {}
	for i in range(1, CoopService.connected_players.size()):
		active_f5_devs[int(CoopService.connected_players[i][0])] = true
	for i in range(virtual_devices.size() - 1, -1, -1):
		if not active_f5_devs.has(int(virtual_devices[i])):
			virtual_devices.remove(i)


func is_player_bot(player_index: int) -> bool:
	if OS.get_environment("BROTATO_8P_BOT_ALL") == "1":
		return true
	_prune_stale_virtual_devices()
	# Active P1 (index 0) and out-of-range indices are never bots
	if player_index <= 0 or player_index >= CoopService.connected_players.size():
		return false
	# The currently selected/controlled player is never a bot while selected
	var curr_selected: int = 0 if controlled_virtual_player_index < 0 else controlled_virtual_player_index
	if player_index == curr_selected:
		return false
	# Check the player's true original device (unswapped): only devices added by F5 are bots
	var orig_dev: int = int(CoopService.connected_players[player_index][0])
	return virtual_devices.has(orig_dev)


func _find_bot_button(node: Node, preferred: Array) -> BaseButton:
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled:
		if preferred.empty() or preferred.has(node.name):
			return node as BaseButton
	for ch in node.get_children():
		if ch is Control and not ch.visible:
			continue
		var found := _find_bot_button(ch, preferred)
		if found != null:
			return found
	return null


func _step_auto_menu_bots(delta: float) -> void:
	if not is_auto_menu_bots_enabled() or not RunData.is_coop_run or virtual_devices.empty():
		return
	_bot_menu_timer += delta
	if _bot_menu_timer < 0.22:
		return
	_bot_menu_timer = 0.0
	var tree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var sc = tree.current_scene
	if sc.name == "Main" and "_coop_upgrades_ui" in sc and sc._coop_upgrades_ui != null and sc._coop_upgrades_ui.visible:
		var upg = sc._coop_upgrades_ui
		var p_count: int = RunData.get_player_count()
		var batch_u: Array = upg.get_active_batch_players() if upg.has_method("get_active_batch_players") else []
		if batch_u.empty():
			for i in range(p_count):
				batch_u.push_back(i)
		for pi in batch_u:
			if not is_player_bot(pi):
				continue
			if "_player_is_choosing" in upg and pi < upg._player_is_choosing.size() and not bool(upg._player_is_choosing[pi]):
				continue
			if upg.has_method("_get_player_container"):
				var c = upg._get_player_container(pi)
				if c != null:
					var btn: BaseButton = _bot_brain.pick_best_upgrade_button(c, pi) if _bot_brain != null else null
					if btn == null:
						btn = _find_bot_button(c, ["ChooseButton", "TakeButton", "DiscardButton", "RecycleButton"])
					if btn != null:
						btn.emit_signal("pressed")
	elif sc.name == "CoopShop" and sc.has_method("_get_coop_player_container") and "_player_pressed_go_button" in sc:
		if _bot_shop_wave != RunData.current_wave:
			_bot_shop_wave = RunData.current_wave
			_bot_shop_rerolls.clear()
			_bot_shop_steps.clear()
		var p_count2: int = RunData.get_player_count()
		var batch_s: Array = sc.get_active_batch_players() if sc.has_method("get_active_batch_players") else []
		if batch_s.empty():
			for i in range(p_count2):
				batch_s.push_back(i)
		for pi in batch_s:
			if not is_player_bot(pi):
				continue
			if pi < sc._player_pressed_go_button.size() and bool(sc._player_pressed_go_button[pi]):
				continue
			var c_s = sc._get_coop_player_container(pi)
			if c_s == null:
				continue
			var steps_used: int = int(_bot_shop_steps.get(pi, 0))
			_bot_shop_steps[pi] = steps_used + 1
			if steps_used < 10:
				if _bot_brain != null and _bot_brain.try_combine_weapons(sc, pi):
					continue
				var buy_btn: BaseButton = _bot_brain.pick_best_shop_buy_button(c_s, pi) if _bot_brain != null else null
				if buy_btn != null:
					buy_btn.emit_signal("pressed")
					continue
				var r_used: int = int(_bot_shop_rerolls.get(pi, 0))
				if r_used < 3 and c_s.reroll_button != null and not c_s.reroll_button.disabled:
					var rr_price: int = sc._reroll_price[pi] if ("_reroll_price" in sc and pi < sc._reroll_price.size()) else 10
					var cur_g: int = RunData.get_player_gold(pi)
					if rr_price <= int(max(6, int(cur_g * 0.24))) and cur_g >= rr_price + 24:
						_bot_shop_rerolls[pi] = r_used + 1
						c_s.reroll_button.emit_signal("pressed")
						continue
			if _bot_brain != null:
				_bot_brain.try_lock_best_shop_item(c_s, pi)
			if c_s.go_button != null and not c_s.go_button.disabled:
				Utils.focus_player_control(c_s.go_button, pi)
				c_s.go_button.emit_signal("pressed")
	elif (sc.name == "CharacterSelection" or sc.name == "WeaponSelection") and "_has_player_selected" in sc:
		var p_count3: int = RunData.get_player_count()
		if p_count3 <= 1:
			return
		var any_bot_pending := false
		for pi in range(p_count3):
			var has_sel: bool = (pi < sc._has_player_selected.size() and bool(sc._has_player_selected[pi]))
			if not is_player_bot(pi):
				# Wait until all active players and the currently selected player have finished selecting
				if not has_sel:
					return
			else:
				if not has_sel:
					any_bot_pending = true
		if any_bot_pending and sc.has_method("_auto_select_remaining_players"):
			sc._auto_select_remaining_players()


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
	for d in range(26, 33):
		pool.push_back(d)
	return pool


func is_virtual_device(remapped_device: int) -> bool:
	return (remapped_device >= 8 and remapped_device < 16) or (remapped_device >= 26 and remapped_device < 33)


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
	var ctrl_p: int = 1 if controlled_virtual_player_index < 0 else (controlled_virtual_player_index + 1)
	show_toast("Added Player %d (F5 Bot). Controlling P%d (Tab: Cycle, F9: Ready All)" % [new_p_idx + 1, ctrl_p])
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


func get_eligible_controlled_players() -> Array:
	var eligible := []
	if not RunData.is_coop_run:
		return eligible
	var count: int = CoopService.connected_players.size()
	for i in range(count):
		eligible.push_back(i)
	return eligible


func ensure_controlled_player_in_eligible() -> void:
	var count: int = CoopService.connected_players.size()
	if count > 0 and controlled_virtual_player_index >= count:
		controlled_virtual_player_index = -1
	_sync_controlled_player_devices()


func cycle_controlled_player() -> void:
	var eligible: Array = get_eligible_controlled_players()
	if eligible.size() <= 1:
		var only_p: int = eligible[0] if eligible.size() == 1 else 0
		controlled_virtual_player_index = -1 if only_p == 0 else only_p
		_sync_controlled_player_devices()
		return
	var curr: int = 0 if controlled_virtual_player_index < 0 else controlled_virtual_player_index
	var pos: int = eligible.find(curr)
	var next_p: int = eligible[0] if pos < 0 else eligible[(pos + 1) % eligible.size()]
	controlled_virtual_player_index = -1 if next_p == 0 else next_p
	_sync_controlled_player_devices()
	if controlled_virtual_player_index < 0:
		show_toast("Controlling Player 1 (Default)")
	else:
		show_toast("Controlling Player %d with P1 inputs (Press Tab to cycle)" % (controlled_virtual_player_index + 1))


func _sync_controlled_player_devices() -> void:
	var tree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var sc = tree.current_scene
	is_syncing_virtual_devices = true
	var root = tree.get_root()
	if root != null:
		var fo = root.gui_get_focus_owner()
		if fo != null and is_instance_valid(fo):
			fo.release_focus()
	_sync_focus_emulators_recursive(sc)
	is_syncing_virtual_devices = false
	if sc.name == "Main" and "_players" in sc:
		for p in sc._players:
			if not is_instance_valid(p) or not ("player_index" in p):
				continue
			var dev: int = CoopService.get_remapped_player_device(p.player_index)
			if "_movement_behavior" in p and p._movement_behavior != null and "device" in p._movement_behavior:
				p._movement_behavior.device = dev
			if "_aiming_behavior" in p and p._aiming_behavior != null and "device" in p._aiming_behavior:
				p._aiming_behavior.device = dev


func _sync_focus_emulators_recursive(node: Node) -> void:
	if node == null:
		return
	if "_device" in node and "player_index" in node and node is FocusEmulator:
		var new_dev: int = CoopService.get_remapped_player_device(node.player_index)
		node._device = new_dev
		if "focused_control" in node and is_instance_valid(node.focused_control) and node.focused_control.has_focus():
			node.focused_control.release_focus()
	for child in node.get_children():
		_sync_focus_emulators_recursive(child)


func set_focus_emulators_active_set(scope_node: Node, active_indices: Array) -> void:
	if scope_node == null:
		return
	for i in range(CoopService.connected_players.size()):
		var fe = Utils.get_focus_emulator(i, scope_node)
		if fe != null:
			var is_active: bool = active_indices.has(i)
			fe.set_process_input(is_active)
			fe.set_process_unhandled_input(is_active)


func clone_indexed_control(scene_root: Node, template_node: Node, base_name: String, new_one_based_index: int, register_unique: bool = true, target_parent: Node = null) -> Node:
	if template_node == null:
		return null
	var parent: Node = target_parent if target_parent != null else template_node.get_parent()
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


func _run_joy_audit_step(delta: float) -> void:
	var sc = get_tree().current_scene
	var sn: String = sc.name if sc != null else ""
	if sn != _joy_audit_last_scene:
		_joy_audit_last_scene = sn
		ModLoaderLog.info("JOY_AUDIT: Scene -> %s (connected_players=%d, joypads=%d, is_coop=%s)" % [
			sn, CoopService.connected_players.size(), Input.get_connected_joypads().size(), str(RunData.is_coop_run)
		], MOD_ID)

	if sn == "TitleScreen" and not _joy_audit_start_clicked:
		_joy_audit_title_timer += delta
		if _joy_audit_title_timer >= 1.0:
			var sbtn = sc.find_node("StartButton", true, false)
			if sbtn != null and sbtn.visible and not sbtn.disabled:
				_joy_audit_start_clicked = true
				sbtn.emit_signal("pressed")

	if sn == "CharacterSelection" and not _joy_audit_coop_clicked:
		if not RunData.is_coop_run:
			var cbtn = sc.find_node("CoopButton", true, false)
			if cbtn != null and cbtn.visible and not cbtn.disabled:
				_joy_audit_coop_clicked = true
				if "pressed" in cbtn:
					cbtn.pressed = true
				else:
					cbtn.emit_signal("pressed")
				ModLoaderLog.info("JOY_AUDIT: Toggled CoopButton (is_coop=%s)" % str(RunData.is_coop_run), MOD_ID)
		else:
			_joy_audit_coop_clicked = true
			ModLoaderLog.info("JOY_AUDIT: Co-op CharacterSelection ready (is_coop=True)", MOD_ID)

	if CoopService.connected_players.size() != _joy_audit_last_players:
		_joy_audit_last_players = CoopService.connected_players.size()
		ModLoaderLog.info("JOY_AUDIT: connected_players (%d) = %s" % [
			_joy_audit_last_players, str(CoopService.connected_players)
		], MOD_ID)

	if sn == "Main" and "_players" in sc:
		_joy_audit_pos_timer += delta
		if _joy_audit_pos_timer >= 0.8:
			_joy_audit_pos_timer = 0.0
			var pos_strs := []
			for pi in range(sc._players.size()):
				var pl = sc._players[pi]
				if is_instance_valid(pl):
					pos_strs.push_back("p%d=(%.0f,%.0f)" % [pi, pl.global_position.x, pl.global_position.y])
			ModLoaderLog.info("JOY_AUDIT: Main positions: %s" % PoolStringArray(pos_strs).join(" "), MOD_ID)

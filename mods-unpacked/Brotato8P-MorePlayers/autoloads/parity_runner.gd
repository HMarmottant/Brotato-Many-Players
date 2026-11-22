extends Reference

# Programmatic 1P-baseline & multi-player parity test runner.
# Activated when BROTATO_8P_PARITY is set to "1", "4", "5", "8", "9", "13", or "16".

var mp: Node = null
var target_players := 1
var end_run_mode := false
var chest_mode := false
var active := false
var finished := false

var _phase := "init"
var _wait_frames := 0
var _timer := 0.0
var _elapsed := 0.0
var _failures := []
var _checks := 0

# Per-screen iteration state
var _player_queue := []
var _q_idx := 0
var _substep := 0
var _saved_fc = null
var _saved_gold := 0
var _batch_checked := -1
var _wave_ended_sent := false
var _nav_back_action := "ui_up"
var _shop_nav_steps := []
var _shop_nav_idx := 0


func setup(mp_node: Node) -> void:
	mp = mp_node
	var env := OS.get_environment("BROTATO_8P_PARITY")
	if env == "":
		return
	var parts := env.split(":")
	target_players = int(parts[0])
	if target_players < 1:
		target_players = 1
	end_run_mode = parts.has("endrun")
	chest_mode = parts.has("chest")
	active = true
	AudioServer.set_bus_mute(0, true)
	ModLoaderLog.info("PARITY [N=%d endrun=%s chest=%s]: Parity runner enabled" % [target_players, str(end_run_mode), str(chest_mode)], mp.MOD_ID)


func _pass() -> void:
	_checks += 1


func _fail(screen: String, p_idx: int, check_name: String, details: String) -> void:
	_checks += 1
	var msg := "%s|P%d|%s|%s" % [screen, p_idx + 1, check_name, details]
	_failures.push_back(msg)
	ModLoaderLog.error("PARITY FAIL [N=%d]: %s" % [target_players, msg], mp.MOD_ID)


func _done() -> void:
	if finished:
		return
	finished = true
	if _failures.empty():
		ModLoaderLog.info("PARITY_RESULT [N=%d] PASS (checks=%d, elapsed=%.1fs)" % [target_players, _checks, _elapsed], mp.MOD_ID)
	else:
		ModLoaderLog.error("PARITY_RESULT [N=%d] FAIL (%d/%d): %s" % [target_players, _failures.size(), _checks, str(_failures)], mp.MOD_ID)
	var tree = mp.get_tree() if mp != null else null
	if tree != null:
		tree.quit()


func _send_action(action_name: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap_action(action_base: String, dev: int) -> void:
	var act := action_base if dev < 0 else ("%s_%d" % [action_base, dev])
	if not InputMap.has_action(act):
		act = action_base
	_send_action(act, true)
	_send_action(act, false)


func _tap_key(scancode: int) -> void:
	var d := InputEventKey.new()
	d.scancode = scancode
	d.pressed = true
	Input.parse_input_event(d)
	var u := InputEventKey.new()
	u.scancode = scancode
	u.pressed = false
	Input.parse_input_event(u)


func _set_controlled_player(p_idx: int) -> void:
	if target_players <= 1:
		return
	mp.controlled_virtual_player_index = -1 if p_idx == 0 else p_idx
	mp._sync_controlled_player_devices()


func _get_dev(sc: Node, p_idx: int) -> int:
	if target_players <= 1:
		return -1
	var fe = Utils.get_focus_emulator(p_idx, sc)
	if fe != null and "_device" in fe:
		return fe._device
	return CoopService.get_remapped_player_device(p_idx)


func _get_fc(sc: Node, p_idx: int):
	if target_players <= 1:
		return sc.get_tree().get_root().gui_get_focus_owner()
	var fe = Utils.get_focus_emulator(p_idx, sc)
	if fe != null and "focused_control" in fe:
		return fe.focused_control
	return Utils.get_player_focused_control(sc, p_idx)


func _check_controls_layout(screen_name: String, controls: Array, batch_tag: int, target_center: float = 960.0, center_tol: float = 50.0) -> void:
	var min_x := 99999.0
	var max_x := -99999.0
	var vis_count := 0
	var rects := []
	for c in controls:
		if c == null or not is_instance_valid(c) or not c.visible:
			continue
		var r: Rect2 = c.get_global_rect()
		var gx_scale: float = c.get_global_transform().get_scale().x
		var scaled_w: float = r.size.x * gx_scale
		if scaled_w <= 1.0 or r.size.y <= 1.0:
			continue
		vis_count += 1
		min_x = min(min_x, r.position.x)
		max_x = max(max_x, r.position.x + scaled_w)
		rects.push_back(Rect2(r.position, Vector2(scaled_w, r.size.y)))
	if vis_count == 0:
		_fail(screen_name, -1, "layout_visible_b%d" % batch_tag, "no visible controls")
		return
	var center_x := (min_x + max_x) * 0.5
	var center_err := abs(center_x - target_center)
	if min_x < -4.0 or max_x > 1924.0:
		var last_c = controls[controls.size() - 1]
		var p_scale = last_c.get_parent().rect_scale.x if (last_c != null and last_c.get_parent() is Control) else -1.0
		_fail(screen_name, -1, "layout_bounds_b%d" % batch_tag, "min_x=%.1f max_x=%.1f (out of 0..1920, p_scale=%.3f)" % [min_x, max_x, p_scale])
	else:
		_pass()
	if center_err > center_tol:
		_fail(screen_name, -1, "layout_center_b%d" % batch_tag, "center_x=%.1f (err=%.1f > %.0f, min=%.1f max=%.1f)" % [center_x, center_err, center_tol, min_x, max_x])
	else:
		_pass()


func step(delta: float) -> void:
	if not active or finished:
		return
	_elapsed += delta
	if _elapsed > 150.0:
		_fail(_phase, -1, "timeout", "exceeded 150s")
		_done()
		return
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	_timer += delta

	var tree := mp.get_tree()
	if tree == null or tree.current_scene == null:
		return
	var sc := tree.current_scene
	var sname := sc.name

	# 1. TitleScreen -> CharacterSelection
	if _phase == "init" and sname == "TitleScreen":
		_phase = "char_sel"
		RunData.play_mode = RunData.PlayMode.SOLO if target_players <= 1 else RunData.PlayMode.COOP
		RunData.is_coop_run = (target_players > 1)
		var _err = tree.change_scene(MenuData.character_selection_scene)
		_wait_frames = 6
		return

	# 2. CharacterSelection
	if _phase == "char_sel" and sname == "CharacterSelection":
		if target_players > 1:
			if CoopService.connected_players.size() == 0:
				CoopService._add_player(CoopService.KEYBOARD_REMAPPED_DEVICE_ID, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
			while CoopService.connected_players.size() < target_players:
				if not mp.add_virtual_player():
					break
			mp._sync_controlled_player_devices()
			if CoopService.connected_players.size() != target_players:
				_fail("CharacterSelection", -1, "join_count", "expected=%d actual=%d" % [target_players, CoopService.connected_players.size()])
			else:
				_pass()
			_phase = "char_sel_check"
			_wait_frames = 3
			return
		else:
			var invs: Array = sc._get_inventories() if sc.has_method("_get_inventories") else []
			var inv = invs[0] if invs.size() > 0 else sc.get_node_or_null("%Inventory1")
			if inv != null and inv.get_child_count() > 0:
				inv.get_child(0).emit_signal("pressed")
		_phase = "weapon_sel_init"
		_wait_frames = 6
		return

	if _phase == "char_sel_check" and sname == "CharacterSelection":
		var panels: Array = sc._get_panels() if sc.has_method("_get_panels") else []
		if target_players >= 4:
			var layout_nodes := panels
			var target_cx := 900.0
			if panels.size() > 0 and panels[0] != null and panels[0].get_parent() != null:
				var hbox_p = panels[0].get_parent()
				layout_nodes = hbox_p.get_children()
				var ro = hbox_p.get_parent().get_node_or_null("RunOptionsPanel") if hbox_p.get_parent() != null else null
				if ro is Control and ro.visible:
					target_cx = (1856.0 - ro.rect_size.x - 47.0) * 0.5
			_check_controls_layout("CharacterSelection", layout_nodes, 0, target_cx, 120.0)
		ModLoaderLog.info("PARITY [N=%d]: CharacterSelection ok, selecting..." % target_players, mp.MOD_ID)
		if "displayed_elements" in sc and sc.displayed_elements.size() > 0 and sc.displayed_elements[0].size() > 0 and sc.has_method("_set_selected_element"):
			var well_rounded = sc.displayed_elements[0][0]
			for el in sc.displayed_elements[0]:
				if "my_id" in el and el.my_id == "character_well_rounded":
					well_rounded = el
					break
			var all_panels: Array = sc._get_panels() if sc.has_method("_get_panels") else []
			for pi in range(target_players):
				if "_has_player_selected" in sc and pi < sc._has_player_selected.size() and sc._has_player_selected[pi]:
					continue
				if "_player_characters" in sc and pi < sc._player_characters.size():
					sc._player_characters[pi] = well_rounded
				if pi < all_panels.size() and all_panels[pi] != null:
					all_panels[pi].visible = true
					all_panels[pi].set_data(well_rounded, pi)
				sc._set_selected_element(pi)
		elif sc.has_method("_auto_select_remaining_players"):
			sc._auto_select_remaining_players()
		_phase = "weapon_sel_init"
		_wait_frames = 6
		return

	# 3. WeaponSelection
	if _phase == "weapon_sel_init" and sname == "WeaponSelection":
		ModLoaderLog.info("PARITY [N=%d]: Entered WeaponSelection" % target_players, mp.MOD_ID)
		_batch_checked = -1
		_phase = "weapon_sel_batch"
		_wait_frames = 3
		return

	if _phase == "weapon_sel_batch" and sname == "WeaponSelection":
		var b_start: int = sc._weapon_batch_start if "_weapon_batch_start" in sc else 0
		if b_start != _batch_checked:
			if _substep != -99:
				_substep = -99
				_wait_frames = 3
				return
			_batch_checked = b_start
			if target_players > 1 and sc.has_method("_get_panels"):
				var panels: Array = sc._get_panels()
				var vis_panels := []
				for p in panels:
					if p != null and p.visible:
						vis_panels.push_back(p)
				_check_controls_layout("WeaponSelection", vis_panels, b_start)
				_player_queue = sc.get_active_batch_players() if sc.has_method("get_active_batch_players") else []
			else:
				_player_queue = [0]
			_q_idx = 0
			_substep = 0
			_wait_frames = 2
			return

		if _q_idx >= _player_queue.size():
			_wait_frames = 2
			return

		var p_idx: int = _player_queue[_q_idx]
		if _substep == 0:
			_set_controlled_player(p_idx)
			_substep = 1
			_wait_frames = 2
			return
		elif _substep == 1:
			var invs: Array = sc._get_inventories() if sc.has_method("_get_inventories") else []
			var inv_cnt: int = invs[p_idx].get_child_count() if (p_idx < invs.size() and invs[p_idx] != null) else 2
			if inv_cnt == 0 or ("_has_player_selected" in sc and p_idx < sc._has_player_selected.size() and bool(sc._has_player_selected[p_idx])):
				_pass()
				_q_idx += 1
				_substep = 0
				_wait_frames = 2
				return
			_saved_fc = _get_fc(sc, p_idx)
			if _saved_fc == null:
				_fail("WeaponSelection", p_idx, "initial_focus", "null")
			else:
				_pass()
			if inv_cnt <= 1:
				_pass()
				_tap_action("ui_accept", _get_dev(sc, p_idx))
				_substep = 4
				_wait_frames = 3
				return
			_tap_action("ui_down", _get_dev(sc, p_idx))
			_substep = 2
			_wait_frames = 2
			return
		elif _substep == 2:
			var fc_down = _get_fc(sc, p_idx)
			if fc_down == _saved_fc:
				_nav_back_action = "ui_left"
				_tap_action("ui_right", _get_dev(sc, p_idx))
				_substep = 21
				_wait_frames = 2
				return
			else:
				_pass()
				_nav_back_action = "ui_up"
			_tap_action(_nav_back_action, _get_dev(sc, p_idx))
			_substep = 3
			_wait_frames = 2
			return
		elif _substep == 21:
			var fc_right = _get_fc(sc, p_idx)
			if fc_right == _saved_fc:
				_fail("WeaponSelection", p_idx, "nav_down_or_right", "stayed on %s" % str(_saved_fc))
			else:
				_pass()
			_tap_action(_nav_back_action, _get_dev(sc, p_idx))
			_substep = 3
			_wait_frames = 2
			return
		elif _substep == 3:
			var fc_up = _get_fc(sc, p_idx)
			if fc_up != _saved_fc:
				_fail("WeaponSelection", p_idx, "nav_up_to_first", "expected=%s got=%s" % [str(_saved_fc), str(fc_up)])
			else:
				_pass()
			var act_w: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_w):
				act_w = "ui_accept"
			_send_action(act_w, true)
			_substep = 31
			_wait_frames = 1
			return
		elif _substep == 31:
			var act_w2: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_w2):
				act_w2 = "ui_accept"
			_send_action(act_w2, false)
			_substep = 4
			_wait_frames = 4
			return
		elif _substep == 4:
			var selected_ok: bool = true
			if "_has_player_selected" in sc and p_idx < sc._has_player_selected.size():
				selected_ok = bool(sc._has_player_selected[p_idx])
			if not selected_ok:
				_fail("WeaponSelection", p_idx, "select_first_after_down_up", "_has_player_selected=false")
				if sc.has_method("_set_selected_element"):
					sc._set_selected_element(p_idx)
			else:
				_pass()
			_q_idx += 1
			_substep = 0
			_wait_frames = 2
			if _q_idx >= _player_queue.size():
				ModLoaderLog.info("PARITY [N=%d]: WeaponSelection batch done (b=%d)" % [target_players, b_start], mp.MOD_ID)
			return

	# 4. DifficultySelection
	if (_phase == "weapon_sel_batch" or _phase == "diff_sel") and sname == "DifficultySelection":
		if _phase != "diff_sel":
			ModLoaderLog.info("PARITY [N=%d]: Entered DifficultySelection (fc=%s dev=%d)" % [target_players, str(_get_fc(sc, 0)), _get_dev(sc, 0)], mp.MOD_ID)
			_phase = "diff_sel"
			_wait_frames = 3
			return
		_set_controlled_player(0)
		_tap_action("ui_accept", _get_dev(sc, 0))
		_tap_key(KEY_F9)
		_wave_ended_sent = false
		_wait_frames = 10
		return

	# 5. Main Wave 1 -> trigger level up for all players & end wave
	if (_phase == "main_wave1" or _phase == "diff_sel") and sname == "Main":
		if not _wave_ended_sent:
			ModLoaderLog.info("PARITY [N=%d]: Entered Main Wave 1" % target_players, mp.MOD_ID)
			_wave_ended_sent = true
			if "_players" in sc:
				if sc._players.size() != target_players:
					_fail("Main", -1, "spawn_count", "expected=%d actual=%d" % [target_players, sc._players.size()])
				else:
					_pass()
			if end_run_mode:
				_phase = "wait_end_run"
				_timer = 0.0
				_wait_frames = 10
				return
			if chest_mode and "_consumables_to_process" in sc:
				var box_res = null
				for c_res in ItemService.consumables:
					if c_res != null and "my_id_hash" in c_res and c_res.my_id_hash == Keys.consumable_item_box_hash:
						box_res = c_res
						break
				if box_res != null:
					for i in range(target_players):
						if i < sc._consumables_to_process.size():
							sc._consumables_to_process[i].push_back(box_res)
				else:
					for i in range(target_players):
						RunData.add_xp(18, i)
			else:
				for i in range(target_players):
					RunData.add_xp(18, i)
			if "_wave_timer" in sc and sc._wave_timer != null:
				sc._wave_timer.start(0.5)
			elif sc.has_method("_on_wave_ended"):
				sc.call_deferred("_on_wave_ended")
			_phase = "upgrades_or_shop"
			_batch_checked = -1
			_wait_frames = 6
			return

	# 6. UpgradesUI (Level Up)
	if _phase == "upgrades_or_shop" and sname == "Main":
		if "_wave_timer" in sc and sc._wave_timer != null and sc._wave_timer.time_left > 1.0:
			sc._wave_timer.start(0.5)
		if "_end_wave_timer" in sc and sc._end_wave_timer != null and sc._end_wave_timer.time_left > 0.2:
			sc._end_wave_timer.start(0.1)
		var upg = sc._coop_upgrades_ui if (target_players > 1 and "_coop_upgrades_ui" in sc) else (sc._upgrades_ui if "_upgrades_ui" in sc else null)
		if upg == null or not upg.visible:
			_wait_frames = 2
			return
		var b_start: int = upg._upgrades_batch_start if "_upgrades_batch_start" in upg else 0
		if b_start != _batch_checked:
			if _substep != -99:
				_substep = -99
				_wait_frames = 3
				return
			_batch_checked = b_start
			if target_players >= 4 and upg.has_method("_get_player_container"):
				var vis_c := []
				for i in range(target_players):
					var c = upg._get_player_container(i)
					if c != null and c.visible:
						vis_c.push_back(c)
				_check_controls_layout("UpgradesUI", vis_c, b_start)
			var ui_parent = upg.get_parent()
			var mp_overlay = ui_parent.get_node_or_null("MPHudOverlay") if ui_parent != null else null
			if mp_overlay != null:
				if mp_overlay.get_index() >= upg.get_index():
					_fail("UpgradesUI", -1, "hud_overlay_z_order", "MPHudOverlay idx=%d >= upg idx=%d" % [mp_overlay.get_index(), upg.get_index()])
				else:
					_pass()
			if target_players > 1 and upg.has_method("get_active_batch_players"):
				_player_queue = upg.get_active_batch_players()
			else:
				_player_queue = [0]
			_q_idx = 0
			_substep = 0
			_wait_frames = 30
			return

		if _q_idx >= _player_queue.size():
			_wait_frames = 2
			return

		var p_idx: int = _player_queue[_q_idx]
		if _substep == 0:
			_set_controlled_player(p_idx)
			_substep = 1
			_wait_frames = 3
			return
		elif _substep == 1:
			_saved_fc = _get_fc(upg if target_players > 1 else sc, p_idx)
			if _saved_fc == null:
				_fail("UpgradesUI", p_idx, "initial_focus", "null")
			else:
				_pass()
			_tap_action("ui_down", _get_dev(upg if target_players > 1 else sc, p_idx))
			_substep = 2
			_wait_frames = 2
			return
		elif _substep == 2:
			var fc_down = _get_fc(upg if target_players > 1 else sc, p_idx)
			if fc_down == _saved_fc:
				_fail("UpgradesUI", p_idx, "nav_down", "stayed on %s" % str(_saved_fc))
			else:
				_pass()
			_tap_action("ui_up", _get_dev(upg if target_players > 1 else sc, p_idx))
			_substep = 3
			_wait_frames = 2
			return
		elif _substep == 3:
			var fc_up = _get_fc(upg if target_players > 1 else sc, p_idx)
			if fc_up != _saved_fc:
				_fail("UpgradesUI", p_idx, "nav_up_to_first", "expected=%s got=%s" % [str(_saved_fc), str(fc_up)])
			else:
				_pass()
			var act_u: String = "ui_accept" if _get_dev(upg if target_players > 1 else sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(upg if target_players > 1 else sc, p_idx))
			if not InputMap.has_action(act_u):
				act_u = "ui_accept"
			_send_action(act_u, true)
			_substep = 31
			_wait_frames = 1
			return
		elif _substep == 31:
			var act_u2: String = "ui_accept" if _get_dev(upg if target_players > 1 else sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(upg if target_players > 1 else sc, p_idx))
			if not InputMap.has_action(act_u2):
				act_u2 = "ui_accept"
			_send_action(act_u2, false)
			_substep = 4
			_wait_frames = 10
			return
		elif _substep == 4:
			var still_choosing := false
			if "_player_is_choosing" in upg and p_idx < upg._player_is_choosing.size():
				still_choosing = bool(upg._player_is_choosing[p_idx])
			if still_choosing:
				_fail("UpgradesUI", p_idx, "select_first_after_down_up", "still choosing after ui_accept")
				if _saved_fc != null and is_instance_valid(_saved_fc):
					_saved_fc.emit_signal("pressed")
			else:
				_pass()
			_q_idx += 1
			_substep = 0
			_wait_frames = 2
			return

	# 7. Shop / CoopShop
	if (_phase == "upgrades_or_shop" or _phase == "shop") and (sname == "CoopShop" or sname == "Shop"):
		if _phase != "shop":
			ModLoaderLog.info("PARITY [N=%d]: Entered %s" % [target_players, sname], mp.MOD_ID)
			_phase = "shop"
			_batch_checked = -1
			_wait_frames = 30
			return

		var b_start: int = sc._shop_batch_start if "_shop_batch_start" in sc else 0
		if b_start != _batch_checked:
			_batch_checked = b_start
			# Verify no info popups are covering the screen on initial shop load
			if target_players > 1:
				var pm_s = sc.get_node_or_null("PopupManager")
				if pm_s == null:
					pm_s = sc.get_node_or_null("%PopupManager")
				var vis_p_cnt := 0
				if pm_s != null and "_item_popups" in pm_s:
					for ip in pm_s._item_popups:
						if is_instance_valid(ip) and ip.visible:
							vis_p_cnt += 1
				if vis_p_cnt > 0:
					_fail("CoopShop", -1, "initial_popups_hidden", "visible=%d" % vis_p_cnt)
				else:
					_pass()
			if target_players > 1 and sc.has_method("_get_coop_player_container"):
				var vis_c := []
				for i in range(target_players):
					var c = sc._get_coop_player_container(i)
					if c != null and c.visible:
						vis_c.push_back(c)
				_check_controls_layout("CoopShop", vis_c, b_start)
				_player_queue = sc.get_active_batch_players() if sc.has_method("get_active_batch_players") else []
			else:
				_player_queue = [0]
			_q_idx = 0
			_substep = 0
			_wait_frames = 4
			return

		if _q_idx >= _player_queue.size():
			_wait_frames = 2
			return

		var p_idx: int = _player_queue[_q_idx]
		if _substep == 0:
			RunData.add_gold(5000, p_idx)
			if _q_idx == 1 and target_players >= 4:
				# Test Controller 0 (remapped dev 0) interaction on P2 before Tab cycling
				var orig_p1_dev = CoopService.connected_players[1]
				CoopService.connected_players[1] = [0, CoopService.PlayerType.GAMEPAD_XBOX]
				_set_controlled_player(0)
				_tap_action("ui_down", 0)
				_tap_action("ui_up", 0)
				_tap_action("ui_select", 0)
				CoopService.connected_players[1] = orig_p1_dev
				mp._sync_controlled_player_devices()
				var td := InputEventKey.new()
				td.scancode = KEY_TAB
				td.pressed = true
				Input.parse_input_event(td)
				_substep = 50
				_wait_frames = 2
				return
			_set_controlled_player(p_idx)
			_substep = 1
			_wait_frames = 3
			return
		elif _substep == 50:
			var tu := InputEventKey.new()
			tu.scancode = KEY_TAB
			tu.pressed = false
			Input.parse_input_event(tu)
			var eff: int = 0 if mp.controlled_virtual_player_index < 0 else mp.controlled_virtual_player_index
			if eff != p_idx:
				_fail(sname, p_idx, "tab_cycle", "expected=%d got=%d extra_kb=%s" % [p_idx, eff, str(mp.is_extra_keyboard_enabled())])
				_set_controlled_player(p_idx)
			else:
				_pass()
			if "_player_pressed_go_button" in sc and _player_queue.size() > 0:
				var prev_p: int = _player_queue[0]
				if not bool(sc._player_pressed_go_button[prev_p]):
					_fail(sname, prev_p, "tab_keeps_ready", "_player_pressed_go_button[%d] became false after Tab!" % prev_p)
				else:
					_pass()
			_substep = 1
			_wait_frames = 2
			return
		elif _substep == 1:
			if "_has_player_selected" in sc and p_idx < sc._has_player_selected.size() and bool(sc._has_player_selected[p_idx]):
				_pass()
				_q_idx += 1
				_substep = 0
				_wait_frames = 2
				return
			_saved_fc = _get_fc(sc, p_idx)
			if _saved_fc == null:
				_fail(sname, p_idx, "initial_focus", "null")
			else:
				_pass()
			if _q_idx == 0:
				var c0 = sc._get_coop_player_container(0) if sc.has_method("_get_coop_player_container") else null
				var sic0 = c0.shop_items_container if (c0 != null and "shop_items_container" in c0) else null
				if sic0 != null and "_shop_items" in sic0 and sic0._shop_items.size() >= 4 and "_button" in sic0._shop_items[0]:
					Utils.focus_player_control(sic0._shop_items[0]._button, p_idx)
					_shop_nav_steps = []
					_shop_nav_idx = 0
					_substep = 150
					_wait_frames = 2
					return
			_tap_action("ui_down", _get_dev(sc, p_idx))
			_substep = 2
			_wait_frames = 2
			return
		elif _substep == 150:
			var fcn = _get_fc(sc, p_idx)
			var si_f = _find_shop_item_for_control(fcn)
			_shop_nav_steps.append(str(si_f.name if si_f != null else (fcn.name if fcn != null else null)))
			if _shop_nav_idx < 4:
				_tap_action("ui_down", _get_dev(sc, p_idx))
				_shop_nav_idx += 1
				_wait_frames = 2
				return
			elif _shop_nav_idx < 8:
				_tap_action("ui_up", _get_dev(sc, p_idx))
				_shop_nav_idx += 1
				_wait_frames = 2
				return
			ModLoaderLog.info("PARITY_SHOP_NAV: seq=%s" % str(_shop_nav_steps), mp.MOD_ID)
			# seq[0]=ShopItem, seq[1]=ShopItem2, seq[2]=ShopItem3, seq[3]=ShopItem4, seq[4]=below, seq[5]=ShopItem4
			if _shop_nav_steps.size() >= 6 and _shop_nav_steps[3] == "ShopItem4" and _shop_nav_steps[5] == "ShopItem4":
				_pass()
			else:
				_fail(sname, p_idx, "shop_item4_nav", "seq=%s" % str(_shop_nav_steps))
			_saved_fc = _get_fc(sc, p_idx)
			_tap_action("ui_down", _get_dev(sc, p_idx))
			_substep = 2
			_wait_frames = 2
			return
		elif _substep == 2:
			var fc_down = _get_fc(sc, p_idx)
			if fc_down == _saved_fc:
				_fail(sname, p_idx, "nav_down", "stayed on %s" % str(_saved_fc))
			else:
				_pass()
			_tap_action("ui_up", _get_dev(sc, p_idx))
			_substep = 3
			_wait_frames = 2
			return
		elif _substep == 3:
			var fc_up = _get_fc(sc, p_idx)
			if fc_up != _saved_fc and not (fc_up is BaseButton and fc_up.name == "BuyButton"):
				_fail(sname, p_idx, "nav_up_to_first", "expected=%s got=%s" % [str(_saved_fc), str(fc_up)])
			else:
				_pass()
			# Test locking the focused shop item via ui_select (or LockButton in 1P Shop)
			if _q_idx == 0:
				var lock_si = _find_shop_item_for_control(fc_up)
				if lock_si != null and not ("locked" in lock_si and lock_si.locked):
					var lock_btn = lock_si.get_node_or_null("%LockButton")
					if target_players <= 1 and lock_btn is BaseButton and lock_btn.visible:
						lock_btn.pressed = true
						_substep = 302
						_wait_frames = 2
						return
					var sel_a: String = "ui_select" if _get_dev(sc, p_idx) < 0 else ("ui_select_%d" % _get_dev(sc, p_idx))
					if not InputMap.has_action(sel_a):
						sel_a = "ui_select"
					_send_action(sel_a, true)
					_substep = 301
					_wait_frames = 1
					return
			if fc_up is BaseButton and fc_up.disabled:
				_pass()
				_substep = 4
				_saved_gold = -1
				_wait_frames = 2
				return
			_saved_gold = RunData.get_player_gold(p_idx)
			var act_s: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_s):
				act_s = "ui_accept"
			_send_action(act_s, true)
			_substep = 31
			_wait_frames = 1
			return
		elif _substep == 301:
			var sel_a2: String = "ui_select" if _get_dev(sc, p_idx) < 0 else ("ui_select_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(sel_a2):
				sel_a2 = "ui_select"
			_send_action(sel_a2, false)
			_substep = 302
			_wait_frames = 3
			return
		elif _substep == 302:
			var fc_lock = _get_fc(sc, p_idx)
			var lock_si2 = _find_shop_item_for_control(fc_lock)
			var locked_ok := false
			if lock_si2 != null:
				if "locked" in lock_si2 and bool(lock_si2.locked):
					locked_ok = true
				if "item_data" in lock_si2 and lock_si2.item_data != null and "is_locked" in lock_si2.item_data and bool(lock_si2.item_data.is_locked):
					locked_ok = true
				var li = lock_si2.get_node_or_null("%LockIcon")
				if li != null and li.visible:
					locked_ok = true
			if not locked_ok:
				_fail(sname, p_idx, "lock_item_ui_select", "did not lock via ui_select (si=%s fc=%s fsi=%s)" % [
					str(lock_si2), str(fc_lock),
					str(sc._focused_shop_item[p_idx] if "_focused_shop_item" in sc and p_idx < sc._focused_shop_item.size() else null)
				])
			else:
				_pass()
			if fc_lock is BaseButton and fc_lock.disabled:
				_pass()
				_substep = 4
				_saved_gold = -1
				_wait_frames = 2
				return
			_saved_gold = RunData.get_player_gold(p_idx)
			var act_s3: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_s3):
				act_s3 = "ui_accept"
			_send_action(act_s3, true)
			_substep = 31
			_wait_frames = 1
			return
		elif _substep == 31:
			var act_s2: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_s2):
				act_s2 = "ui_accept"
			_send_action(act_s2, false)
			_substep = 4
			_wait_frames = 4
			return
		elif _substep == 4:
			if _saved_gold >= 0:
				var gold_now: int = RunData.get_player_gold(p_idx)
				if gold_now >= _saved_gold:
					var ch_id: String = str(RunData.get_player_character(p_idx).my_id) if RunData.get_player_character(p_idx) != null else "?"
					_fail(sname, p_idx, "buy_first_after_down_up", "gold unchanged (%d, char=%s, fc=%s)" % [gold_now, ch_id, str(_get_fc(sc, p_idx))])
				else:
					_pass()
			# Test Reroll + GoButton
			if target_players > 1 and sc.has_method("_get_coop_player_container"):
				var c = sc._get_coop_player_container(p_idx)
				var g_pre := RunData.get_player_gold(p_idx)
				if c != null and c.reroll_button != null:
					c.reroll_button.emit_signal("pressed")
				if RunData.get_player_gold(p_idx) >= g_pre:
					_fail(sname, p_idx, "reroll", "gold unchanged (%d)" % g_pre)
				else:
					_pass()
				if c != null and c.go_button != null:
					Utils.focus_player_control(c.go_button, p_idx)
					_substep = 41
					_wait_frames = 2
					return
			else:
				var go_btn = sc.get_node_or_null("%GoButton")
				if go_btn != null:
					go_btn.emit_signal("pressed")
			_q_idx += 1
			_substep = 0
			_wait_frames = 3
			return
		elif _substep == 41:
			var act_g: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_g):
				act_g = "ui_accept"
			_send_action(act_g, true)
			_substep = 42
			_wait_frames = 1
			return
		elif _substep == 42:
			var act_g2: String = "ui_accept" if _get_dev(sc, p_idx) < 0 else ("ui_accept_%d" % _get_dev(sc, p_idx))
			if not InputMap.has_action(act_g2):
				act_g2 = "ui_accept"
			_send_action(act_g2, false)
			_substep = 43
			_wait_frames = 2
			return
		elif _substep == 43:
			var ready_ok: bool = ("_player_pressed_go_button" in sc and p_idx < sc._player_pressed_go_button.size() and bool(sc._player_pressed_go_button[p_idx]))
			if not ready_ok:
				_fail(sname, p_idx, "go_button_ready", "_player_pressed_go_button=false")
				var c_fb = sc._get_coop_player_container(p_idx)
				if c_fb != null and c_fb.go_button != null:
					c_fb.go_button.emit_signal("pressed")
			else:
				_pass()
			if _q_idx == 0 and target_players >= 4 and _player_queue.size() >= 2:
				_saved_gold = _player_queue.size()
				_substep = 44
				_wait_frames = 2
				return
			_q_idx += 1
			_substep = 0
			_wait_frames = 3
			return
		elif _substep == 44:
			var td_fc := InputEventKey.new()
			td_fc.scancode = KEY_TAB
			td_fc.pressed = true
			Input.parse_input_event(td_fc)
			_substep = 45
			_wait_frames = 2
			return
		elif _substep == 45:
			var tu_fc := InputEventKey.new()
			tu_fc.scancode = KEY_TAB
			tu_fc.pressed = false
			Input.parse_input_event(tu_fc)
			if "_player_pressed_go_button" in sc and not bool(sc._player_pressed_go_button[p_idx]):
				_fail(sname, p_idx, "tab_full_cycle_ready", "_player_pressed_go_button[%d]=false rem=%d" % [p_idx, _saved_gold])
				var c_fb2 = sc._get_coop_player_container(p_idx)
				if c_fb2 != null and c_fb2.go_button != null:
					c_fb2.go_button.emit_signal("pressed")
			else:
				_pass()
			_saved_gold -= 1
			if _saved_gold > 0:
				_substep = 44
				_wait_frames = 2
				return
			_q_idx += 1
			_substep = 0
			_wait_frames = 3
			return

	# 8. Wave 2 Reached!
	if _phase == "shop" and sname == "Main":
		if "_players" in sc and sc._players.size() != target_players:
			_fail("MainWave2", -1, "spawn_count", "expected=%d actual=%d" % [target_players, sc._players.size()])
		else:
			_pass()
		_done()
		return

	# 9. EndRun Parity Mode (everyone dies -> RetryWave -> CoopEndRun)
	if _phase == "wait_end_run" and sname == "Main":
		if "_wave_timer" in sc and sc._wave_timer != null and sc._wave_timer.time_left > 18.0:
			_wait_frames = 5
			return
		var dead_c := 0
		if "_players" in sc:
			for p in sc._players:
				if is_instance_valid(p) and "dead" in p:
					if not p.dead:
						if p.has_method("die"):
							p.die(Entity.DieArgs.new())
						elif p.has_method("take_damage"):
							p.take_damage(9999)
					if p.dead:
						dead_c += 1
		if "_end_wave_timer" in sc and sc._end_wave_timer != null and sc._end_wave_timer.time_left > 0.2:
			sc._end_wave_timer.start(0.1)
		var ui_n = sc.get_node_or_null("UI")
		var retry_n = ui_n.get_node_or_null("RetryWave") if ui_n != null else null
		_q_idx += 1
		if _q_idx % 20 == 1:
			ModLoaderLog.info("PARITY [N=%d]: wait_end_run dead=%d tl=%.2f retry_v=%s" % [target_players, dead_c, sc._wave_timer.time_left if ("_wave_timer" in sc and sc._wave_timer != null) else -1.0, str(retry_n.visible if retry_n != null else false)], mp.MOD_ID)
		if retry_n != null and retry_n.visible:
			var btns := []
			for ch in retry_n.get_children():
				_collect_buttons(ch, btns)
			var end_btn: BaseButton = null
			for b in btns:
				if "cancel" in b.name.to_lower() or "ok" in b.name.to_lower() or "end" in b.name.to_lower():
					end_btn = b
					break
			if end_btn == null and btns.size() > 0:
				end_btn = btns[btns.size() - 1]
			if end_btn != null:
				ModLoaderLog.info("PARITY [N=%d]: RetryWave pressing %s" % [target_players, end_btn.name], mp.MOD_ID)
				end_btn.emit_signal("pressed")
				_wait_frames = 15
				return
		_wait_frames = 5
		return

	if (_phase == "wait_end_run" or _phase == "end_run") and (sname == "CoopEndRun" or sname == "EndRun"):
		if _phase != "end_run":
			_phase = "end_run"
			_wait_frames = 10
			return
		ModLoaderLog.info("PARITY [N=%d]: Entered %s" % [target_players, sname], mp.MOD_ID)
		var pcs: Array = sc.player_containers if "player_containers" in sc else []
		if pcs.size() < target_players:
			_fail(sname, -1, "player_containers_count", "expected>=%d actual=%d" % [target_players, pcs.size()])
		else:
			_pass()
		var vis_c := []
		for i in range(min(target_players, pcs.size())):
			var pc = pcs[i]
			if pc == null or not is_instance_valid(pc) or not pc.visible:
				_fail(sname, i, "container_visible", "null or hidden")
			else:
				_pass()
				vis_c.push_back(pc)
				if "player_index" in pc and pc.player_index != i:
					_fail(sname, i, "container_player_index", "expected=%d actual=%d" % [i, pc.player_index])
				else:
					_pass()
		_check_controls_layout(sname, vis_c, 0)
		for bname in ["RestartButton", "NewRunButton", "ExitButton"]:
			var b = sc.find_node(bname, true, false)
			if b == null or not (b is Control) or not b.is_visible_in_tree():
				_fail(sname, -1, "button_visible_" + bname, "missing or hidden")
			else:
				var br := Rect2(b.get_global_transform_with_canvas().origin, b.rect_size * b.get_global_transform_with_canvas().get_scale())
				if br.position.x < -4.0 or br.position.y < -4.0 or br.end.x > 1924.0 or br.end.y > 1084.0:
					_fail(sname, -1, "button_bounds_" + bname, "rect=%s" % str(br))
				else:
					_pass()
				for ci in range(vis_c.size()):
					var cr := Rect2(vis_c[ci].get_global_transform_with_canvas().origin, vis_c[ci].rect_size * vis_c[ci].get_global_transform_with_canvas().get_scale())
					if br.intersects(cr):
						_fail(sname, ci, "button_overlap_" + bname, "btn=%s container=%s" % [str(br), str(cr)])
					else:
						_pass()
		var elig: Array = mp.get_eligible_controlled_players()
		if elig.size() != target_players:
			_fail(sname, -1, "eligible_players", "expected=%d actual=%d" % [target_players, elig.size()])
		else:
			_pass()
		_done()


func _find_shop_item_for_control(ctrl: Node) -> Node:
	var cur: Node = ctrl
	while cur != null:
		if cur.has_method("_on_LockButton_toggled") or ("item_data" in cur) or ("_shop_item" in cur):
			return cur
		cur = cur.get_parent()
	return null


func _collect_buttons(node: Node, out: Array) -> void:
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled:
		out.push_back(node)
	for ch in node.get_children():
		_collect_buttons(ch, out)

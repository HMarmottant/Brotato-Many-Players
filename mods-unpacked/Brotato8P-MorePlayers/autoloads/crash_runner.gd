extends Reference

# Extensive multi-wave combat & transition crash/stress test runner.
# Activated when BROTATO_8P_CRASH is set (e.g. "11", "11:kill", "16").

var mp: Node = null
var target_players := 11
var kill_some := false
var kill_all := false
var well_rounded_only := false
var pref_only := false
var eng_test := false
var invuln_p0 := false
var invuln_all := false
var active := false
var finished := false

var _phase := "init"
var _wait_frames := 0
var _elapsed := 0.0
var _wave_num := 0
var _wave_combat_time := 0.0
var _wave_logged := false
var _end_wave_logged := false
var _last_scene := ""
var _killed_once := false
var _move_tick := 0
var _last_dead := 0
var _dumped_arrays := false
var _shop_focus_pi := -1
var _shop_accept_phase := 0


func setup(mp_node: Node) -> void:
	mp = mp_node
	var env := OS.get_environment("BROTATO_8P_CRASH")
	if env == "":
		return
	var parts := env.split(":")
	target_players = max(2, int(parts[0]))
	kill_some = parts.has("kill")
	kill_all = parts.has("killall")
	well_rounded_only = parts.has("wr")
	pref_only = parts.has("pref")
	eng_test = parts.has("eng")
	invuln_p0 = parts.has("invuln")
	invuln_all = parts.has("invulnall")
	active = true
	AudioServer.set_bus_mute(0, true)
	ModLoaderLog.info("CRASH_TEST [N=%d kill=%s]: Enabled" % [target_players, str(kill_some)], mp.MOD_ID)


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
	mp.controlled_virtual_player_index = -1 if p_idx == 0 else p_idx
	mp._sync_controlled_player_devices()


func _done(reason: String) -> void:
	if finished:
		return
	finished = true
	active = false
	ModLoaderLog.info("CRASH_TEST_RESULT [N=%d] PASS (%s, elapsed=%.1fs)" % [target_players, reason, _elapsed], mp.MOD_ID)
	var tree = mp.get_tree()
	if tree != null:
		tree.quit()


func _find_visible_button(node: Node, preferred: Array) -> BaseButton:
	if node is BaseButton and node.visible and not node.disabled:
		if preferred.empty() or preferred.has(node.name):
			return node as BaseButton
	for child in node.get_children():
		if child is Control and not child.visible:
			continue
		var found := _find_visible_button(child, preferred)
		if found != null:
			return found
	return null


func step(delta: float) -> void:
	if not active or finished:
		return
	_elapsed += delta
	if _phase == "combat":
		_wave_combat_time += delta
	if _elapsed > 140.0:
		_done("timeout_no_crash")
		return
	if _wait_frames > 0:
		_wait_frames -= 1
		return

	var tree = mp.get_tree()
	if tree == null or tree.current_scene == null:
		return
	var sc = tree.current_scene
	var sname: String = sc.name
	if sname != _last_scene:
		_last_scene = sname
		ModLoaderLog.info("CRASH_TEST [N=%d]: Scene -> %s (phase=%s wave=%d)" % [target_players, sname, _phase, _wave_num], mp.MOD_ID)

	# 1. TitleScreen -> CharacterSelection
	if _phase == "init" and sname == "TitleScreen":
		_phase = "char_sel"
		RunData.play_mode = RunData.PlayMode.COOP
		RunData.is_coop_run = true
		var _err = tree.change_scene(MenuData.character_selection_scene)
		_wait_frames = 6
		return

	# 2. CharacterSelection -> add N virtual players & select diverse characters
	if (_phase == "init" or _phase == "char_sel") and sname == "CharacterSelection":
		if _phase != "char_sel":
			_phase = "char_sel"
			_wait_frames = 6
			return
		if CoopService.connected_players.size() == 0:
			CoopService._add_player(CoopService.KEYBOARD_REMAPPED_DEVICE_ID, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
		while CoopService.connected_players.size() < target_players:
			if not mp.add_virtual_player():
				break
		mp._sync_controlled_player_devices()
		if "displayed_elements" in sc and sc.displayed_elements.size() > 0 and sc.displayed_elements[0].size() > 0 and sc.has_method("_set_selected_element"):
			var els: Array = sc.displayed_elements[0]
			var preferred_ids := ["character_glutton", "character_masochist", "character_poacher", "character_wildling", "character_baby"]
			var pref_els := []
			for pid in preferred_ids:
				for el in els:
					if "my_id" in el and el.my_id == pid:
						pref_els.push_back(el)
						break
			var all_panels: Array = sc._get_panels() if sc.has_method("_get_panels") else []
			for pi in range(target_players):
				if "_has_player_selected" in sc and pi < sc._has_player_selected.size() and sc._has_player_selected[pi]:
					continue
				var chosen = els[0]
				if well_rounded_only:
					for el in els:
						if "my_id" in el and el.my_id == "character_well_rounded":
							chosen = el
							break
				elif eng_test and pi == target_players - 1:
					for el in els:
						if "my_id" in el and el.my_id == "character_engineer":
							chosen = el
							break
				elif pref_only:
					chosen = pref_els[pi % pref_els.size()]
				else:
					chosen = pref_els[pi % pref_els.size()] if (pi < pref_els.size()) else els[(pi * 3) % els.size()]
				if "_player_characters" in sc and pi < sc._player_characters.size():
					sc._player_characters[pi] = chosen
				if pi < all_panels.size() and all_panels[pi] != null:
					all_panels[pi].visible = true
					all_panels[pi].set_data(chosen, pi)
				sc._set_selected_element(pi)
		elif sc.has_method("_auto_select_remaining_players"):
			sc._auto_select_remaining_players()
		_phase = "weapon_sel"
		_wait_frames = 8
		return

	# 3. WeaponSelection -> select first available weapon for all players
	if _phase == "weapon_sel" and sname == "WeaponSelection":
		var batch: Array = sc.get_active_batch_players() if sc.has_method("get_active_batch_players") else []
		if batch.empty():
			for i in range(target_players):
				batch.push_back(i)
		var invs: Array = sc._get_inventories() if sc.has_method("_get_inventories") else []
		for pi in batch:
			if "_has_player_selected" in sc and pi < sc._has_player_selected.size() and bool(sc._has_player_selected[pi]):
				continue
			if pi < invs.size() and invs[pi] != null and invs[pi].get_child_count() == 0:
				continue
			if sc.has_method("_set_selected_element"):
				sc._set_selected_element(pi)
		_wait_frames = 4
		return

	# 4. DifficultySelection
	if (_phase == "weapon_sel" or _phase == "diff_sel") and sname == "DifficultySelection":
		if _phase != "diff_sel":
			_phase = "diff_sel"
			_wait_frames = 6
			return
		_set_controlled_player(0)
		_tap_action("ui_accept", 7)
		_tap_action("ui_accept", -1)
		_tap_key(KEY_F9)
		_wait_frames = 10
		return

	# 5. Main Combat (Wave 1, Wave 2, Wave 3)
	if sname == "Main":
		if _phase == "diff_sel" or _phase == "shop":
			_phase = "combat"
			_wave_num += 1
			_wave_combat_time = 0.0
			_wave_logged = false
			_end_wave_logged = false
			_last_dead = 0
			var char_ids := []
			for i in range(RunData.players_data.size()):
				var pd = RunData.players_data[i]
				var cid := "<null>"
				if pd != null and pd.current_character != null:
					cid = str(pd.current_character.my_id)
				char_ids.append(cid)
			ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d started (players=%d, chars=%s)" % [target_players, _wave_num, sc._players.size() if "_players" in sc else -1, str(char_ids)], mp.MOD_ID)
			# Ensure XP + level-ups happen at wave 1 end
			for i in range(target_players):
				RunData.add_xp(120, i)
			if "_wave_timer" in sc and sc._wave_timer != null:
				ModLoaderLog.info("CRASH_TEST [N=%d]: wave_timer conns=%s" % [target_players, str(sc._wave_timer.get_signal_connection_list("timeout"))], mp.MOD_ID)
			if "_end_wave_timer" in sc and sc._end_wave_timer != null:
				ModLoaderLog.info("CRASH_TEST [N=%d]: end_wave_timer conns=%s" % [target_players, str(sc._end_wave_timer.get_signal_connection_list("timeout"))], mp.MOD_ID)
			_wait_frames = 5
			return

		if _phase == "combat":
			if (invuln_p0 or invuln_all) and "_players" in sc:
				var inv_cnt: int = sc._players.size() if invuln_all else min(1, sc._players.size())
				for ii in range(inv_cnt):
					var p_inv = sc._players[ii]
					if is_instance_valid(p_inv):
						if "max_stats" in p_inv and p_inv.max_stats != null:
							p_inv.max_stats.health = max(p_inv.max_stats.health, 9999)
						if "current_stats" in p_inv and p_inv.current_stats != null:
							p_inv.current_stats.health = 9999
			# Simulate periodic movement on P1 and occasionally cycle Tab during combat
			_move_tick += 1
			if "_wave_timer" in sc and sc._wave_timer != null:
				var tl_now: float = sc._wave_timer.time_left
				var dead_now := 0
				var dead_list := ""
				if "_players" in sc:
					for p in sc._players:
						if is_instance_valid(p) and "dead" in p and p.dead:
							dead_now += 1
							dead_list += str(p.player_index) + ","
				if dead_now != _last_dead:
					_last_dead = dead_now
					ModLoaderLog.info("CRASH_TEST [N=%d]: DEAD_CHANGED tl=%.2f dead=[%s]" % [target_players, tl_now, dead_list], mp.MOD_ID)
				if (_move_tick % 30 == 0) or (tl_now < 8.0 and _move_tick % 3 == 0):
					ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d tick tl=%.2f enemies=%d dead=%d" % [
						target_players, _wave_num, tl_now,
						sc._entity_spawner.enemies.size() if ("_entity_spawner" in sc and sc._entity_spawner != null and "enemies" in sc._entity_spawner) else -1,
						dead_now
					], mp.MOD_ID)
					if tl_now <= 0.0 and _wave_combat_time > 25.0:
						ModLoaderLog.error("CRASH_TEST_RESULT [N=%d] FAIL (wave_stuck_at_0, elapsed=%.1fs)" % [target_players, _elapsed], mp.MOD_ID)
						finished = true
						active = false
						tree.quit()
						return
			if _move_tick % 30 == 0:
				_tap_action("ui_right", -1)
			elif _move_tick % 30 == 15:
				_tap_action("ui_left", -1)
			if _move_tick % 90 == 0 and target_players > 1:
				_tap_key(KEY_TAB)

			# Optionally kill 2 or all players in Wave 1
			if (kill_some or kill_all) and not _killed_once and _wave_combat_time > 3.0 and "_players" in sc:
				_killed_once = true
				var k_cnt: int = sc._players.size() if kill_all else int(min(2, sc._players.size()))
				for ki in range(k_cnt):
					var pl = sc._players[sc._players.size() - 1 - ki]
					if is_instance_valid(pl) and pl.has_method("take_damage"):
						ModLoaderLog.info("CRASH_TEST [N=%d]: Damaging player idx=%d" % [target_players, pl.player_index], mp.MOD_ID)
						pl.take_damage(9999)

			# Spawn a crate consumable mid-wave if possible so ItemBoxUI / chest path is exercised
			if not _wave_logged and _wave_combat_time > 4.0:
				_wave_logged = true
				if "_players" in sc and sc._players.size() > 0:
					for p in sc._players:
						if is_instance_valid(p):
							RunData.add_gold(15, p.player_index)
				ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d mid-combat ok (time_left=%.1f)" % [
					target_players, _wave_num, sc._wave_timer.time_left if ("_wave_timer" in sc and sc._wave_timer != null) else -1.0
				], mp.MOD_ID)

			# Let Wave 1 run naturally for full 20s; shorten Wave 2+ after 8s of real combat
			if _wave_num >= 2 and _wave_combat_time > 8.0 and (not ("_cleaning_up" in sc) or not bool(sc._cleaning_up)) and "_wave_timer" in sc and sc._wave_timer != null and sc._wave_timer.time_left > 1.0:
				sc._wave_timer.start(0.5)

			if "_cleaning_up" in sc and bool(sc._cleaning_up):
				if not _end_wave_logged:
					_end_wave_logged = true
					ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d _cleaning_up=true" % [target_players, _wave_num], mp.MOD_ID)
				elif _move_tick % 60 == 0:
					var ew_t: float = sc._end_wave_timer.time_left if ("_end_wave_timer" in sc and sc._end_wave_timer != null) else -1.0
					var upg_chk = sc._coop_upgrades_ui if "_coop_upgrades_ui" in sc else null
					var upg_v: bool = upg_chk.visible if upg_chk != null else false
					var vis_ui := []
					var ui_node = sc.get_node_or_null("UI")
					if ui_node != null:
						for ch in ui_node.get_children():
							if "visible" in ch and ch.visible:
								vis_ui.append(ch.name)
					ModLoaderLog.info("CRASH_TEST [N=%d]: post_clean ew=%.2f upg_v=%s paused=%s vis_ui=%s" % [target_players, ew_t, str(upg_v), str(tree.paused), str(vis_ui)], mp.MOD_ID)
					var retry_node = ui_node.get_node_or_null("RetryWave") if ui_node != null else null
					if retry_node != null and retry_node.visible:
						_done("all_players_died_cleanly_retry_wave")
						return
					if _wave_combat_time > 26.0 and ew_t <= 0.0 and not upg_v:
						ModLoaderLog.error("CRASH_TEST_RESULT [N=%d] FAIL (stalled_post_clean, elapsed=%.1fs)" % [target_players, _elapsed], mp.MOD_ID)
						finished = true
						active = false
						tree.quit()
						return

			# Handle CoopUpgradesUI / UpgradesUI / ItemBoxUI at wave end
			var upg = sc._coop_upgrades_ui if (target_players > 1 and "_coop_upgrades_ui" in sc) else (sc._upgrades_ui if "_upgrades_ui" in sc else null)
			if upg != null and upg.visible:
				var batch_u: Array = upg.get_active_batch_players() if upg.has_method("get_active_batch_players") else []
				if batch_u.empty():
					for i in range(target_players):
						batch_u.push_back(i)
				ModLoaderLog.info("CRASH_TEST [N=%d]: UpgradesUI visible batch=%s" % [target_players, str(batch_u)], mp.MOD_ID)
				for pi in batch_u:
					if "_player_is_choosing" in upg and pi < upg._player_is_choosing.size() and not bool(upg._player_is_choosing[pi]):
						continue
					var c = upg._get_player_container(pi) if upg.has_method("_get_player_container") else null
					if c != null:
						var btn := _find_visible_button(c, ["ChooseButton", "TakeButton", "DiscardButton"])
						if btn == null:
							btn = _find_visible_button(c, [])
						if btn != null:
							btn.emit_signal("pressed")
				_wait_frames = 4
				return

			# Check if single/solo ItemBoxUI or CoopEndRun is visible
			var item_box = sc.get_node_or_null("%ItemBoxUI")
			if item_box != null and item_box.visible:
				var take_b = item_box.get_node_or_null("%TakeButton")
				if take_b != null:
					take_b.emit_signal("pressed")
				_wait_frames = 4
				return

			_wait_frames = 4
			return

	# 6. CoopShop
	if sname == "CoopShop" or sname == "Shop":
		if _phase != "shop":
			_phase = "shop"
			ModLoaderLog.info("CRASH_TEST [N=%d]: Entered %s after Wave %d" % [target_players, sname, _wave_num], mp.MOD_ID)
			_wait_frames = 10
			return
		if _wave_num >= 2:
			_done("survived_2_waves")
			return
		var batch_s: Array = sc.get_active_batch_players() if sc.has_method("get_active_batch_players") else []
		if batch_s.empty():
			for i in range(target_players):
				batch_s.push_back(i)
		if _shop_focus_pi >= 0:
			var f_pi := _shop_focus_pi
			var dev: int = CoopService.get_remapped_player_device(f_pi)
			var act := "ui_accept" if dev < 0 else ("ui_accept_%d" % dev)
			if not InputMap.has_action(act):
				act = "ui_accept"
			if _shop_accept_phase == 0:
				_send_action(act, true)
				_shop_accept_phase = 1
				_wait_frames = 1
				return
			_send_action(act, false)
			_shop_accept_phase = 0
			_shop_focus_pi = -1
			ModLoaderLog.info("CRASH_TEST [N=%d]: CoopShop sent accept pi=%d dev=%d ready=%s" % [target_players, f_pi, dev, str(sc._player_pressed_go_button.slice(0, target_players - 1)) if "_player_pressed_go_button" in sc else "?"], mp.MOD_ID)
			_wait_frames = 5
			return
		for pi in batch_s:
			if "_player_pressed_go_button" in sc and pi < sc._player_pressed_go_button.size() and bool(sc._player_pressed_go_button[pi]):
				continue
			RunData.add_gold(500, pi)
			var c = sc._get_coop_player_container(pi) if sc.has_method("_get_coop_player_container") else null
			if c != null and c.go_button != null:
				_set_controlled_player(pi)
				Utils.focus_player_control(c.go_button, pi)
				_shop_focus_pi = pi
				_wait_frames = 2
				return
		ModLoaderLog.info("CRASH_TEST [N=%d]: CoopShop ALL_BATCH_READY batch=%s ready=%s" % [target_players, str(batch_s), str(sc._player_pressed_go_button.slice(0, target_players - 1)) if "_player_pressed_go_button" in sc else "?"], mp.MOD_ID)
		_wait_frames = 10
		return

	# 7. CoopEndRun / EndRun (if everyone died)
	if "EndRun" in sname:
		ModLoaderLog.info("CRASH_TEST [N=%d]: Reached %s" % [target_players, sname], mp.MOD_ID)
		_done("end_run")

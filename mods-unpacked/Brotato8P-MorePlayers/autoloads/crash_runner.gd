extends Reference

# Extensive multi-wave combat & transition crash/stress test runner.
# Activated when BROTATO_8P_CRASH is set (e.g. "11", "11:kill", "16").

var mp: Node = null
var target_players := 11
var target_waves := 2
var target_diff := -1
var target_zone := -1
var buy_lots := false
var full_waves := false
var regular_mode := false
var kill_some := false
var kill_all := false
var well_rounded_only := false
var pref_only := false
var eng_test := false
var explorer_test := false
var events_test := false
var endscreen_test := false
var resume_test := false
var econ_mode := false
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
var _events_spawned_wave := -1
var _resume_tested := false
var _econ_gold_before_wave := 0
var _econ_cum_gold := 0
var _move_tick := 0
var _last_dead := 0
var _dumped_arrays := false
var _shop_focus_pi := -1
var _shop_accept_phase := 0
var _shop_bought_wave := -1
var _shop_buy_phase := 0
var _post_clean_time := 0.0


func setup(mp_node: Node) -> void:
	mp = mp_node
	var env := OS.get_environment("BROTATO_8P_CRASH")
	if env == "":
		return
	var parts := env.split(":")
	target_players = max(1, int(parts[0]))
	for pt in parts:
		if pt.begins_with("waves="):
			target_waves = max(1, int(pt.substr(6)))
		elif pt.begins_with("diff="):
			target_diff = clamp(int(pt.substr(5)), 0, 5)
		elif pt.begins_with("zone="):
			target_zone = clamp(int(pt.substr(5)), 0, 2)
	buy_lots = parts.has("buy")
	full_waves = parts.has("full")
	regular_mode = parts.has("regular")
	econ_mode = parts.has("econ")
	if regular_mode or econ_mode:
		full_waves = true
		buy_lots = true
	if econ_mode:
		regular_mode = true
		Engine.time_scale = 4.0
	kill_some = parts.has("kill")
	kill_all = parts.has("killall")
	well_rounded_only = parts.has("wr") or econ_mode
	pref_only = parts.has("pref")
	eng_test = parts.has("eng")
	explorer_test = parts.has("explorer")
	events_test = parts.has("events")
	endscreen_test = parts.has("endscreen")
	resume_test = parts.has("resume")
	if parts.has("resumeonly"):
		resume_test = true
		_phase = "resume_title"
	invuln_p0 = parts.has("invuln")
	invuln_all = parts.has("invulnall") or econ_mode
	active = true
	AudioServer.set_bus_mute(0, true)
	ModLoaderLog.info("CRASH_TEST [N=%d diff=%d zone=%d kill=%s explorer=%s events=%s]: Enabled" % [
		target_players, target_diff, target_zone, str(kill_some or kill_all), str(explorer_test), str(events_test)
	], mp.MOD_ID)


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
	Engine.time_scale = 1.0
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
	var max_elapsed: float = max(140.0, float(target_waves) * (80.0 if full_waves else 25.0))
	if _elapsed > max_elapsed:
		_done("timeout_no_crash")
		return
	var tree_early = mp.get_tree()
	if (invuln_p0 or invuln_all) and tree_early != null and tree_early.current_scene != null and tree_early.current_scene.name == "Main" and "_players" in tree_early.current_scene:
		var sc_e = tree_early.current_scene
		var inv_cnt_e: int = sc_e._players.size() if invuln_all else int(min(1, sc_e._players.size()))
		for ii in range(inv_cnt_e):
			var p_inv = sc_e._players[ii]
			if is_instance_valid(p_inv) and not p_inv.dead:
				if "max_stats" in p_inv and p_inv.max_stats != null:
					p_inv.max_stats.health = max(p_inv.max_stats.health, 9999)
				if "current_stats" in p_inv and p_inv.current_stats != null:
					p_inv.current_stats.health = 9999
	var tree = tree_early
	if _phase == "resume_title" and (_move_tick % 60 == 0):
		_move_tick += 1
		ModLoaderLog.info("CRASH_TEST [N=%d]: waiting_title wait=%d sc=%s" % [target_players, _wait_frames, str(tree.current_scene.name if tree != null and tree.current_scene != null else null)], mp.MOD_ID)
	elif _phase == "resume_title":
		_move_tick += 1
	if _wait_frames > 0:
		_wait_frames -= 1
		return

	if tree == null or tree.current_scene == null:
		return
	var sc = tree.current_scene
	var sname: String = sc.name
	if sname != _last_scene:
		_last_scene = sname
		ModLoaderLog.info("CRASH_TEST [N=%d]: Scene -> %s (phase=%s wave=%d)" % [target_players, sname, _phase, _wave_num], mp.MOD_ID)

	# 1. TitleScreen -> CharacterSelection (or Resume if resume_test is in resume_title phase)
	if _phase == "resume_title" and sname == "TitleScreen":
		CoopService.clear_connected_players()
		mp.virtual_devices.clear()
		var r_btn = sc.find_node("ContinueButton", true, false)
		if r_btn != null and r_btn is BaseButton and r_btn.visible and not r_btn.disabled:
			_phase = "coop_resume"
			ModLoaderLog.info("CRASH_TEST [N=%d]: Clicking ContinueButton (%s) on TitleScreen..." % [target_players, str(r_btn.get_path())], mp.MOD_ID)
			r_btn.emit_signal("pressed")
			_wait_frames = 10
		else:
			ModLoaderLog.info("CRASH_TEST [N=%d]: ContinueButton not ready/found (btn=%s vis=%s dis=%s)" % [
				target_players, str(r_btn), str(r_btn.visible if r_btn != null else false), str(r_btn.disabled if r_btn != null else true)
			], mp.MOD_ID)
			_wait_frames = 10
		return

	if _phase == "coop_resume" and sname == "CoopResume":
		ModLoaderLog.info("CRASH_TEST [N=%d]: In CoopResume! player_count=%d connected=%d. Pressing F9..." % [
			target_players, RunData.get_player_count(), CoopService.connected_players.size()
		], mp.MOD_ID)
		_tap_key(KEY_F9)
		_phase = "resumed_wait_shop"
		_wait_frames = 12
		return

	if _phase == "resumed_wait_shop" and (sname == "CoopShop" or sname == "Shop"):
		ModLoaderLog.info("CRASH_TEST [N=%d]: Successfully resumed into %s! player_count=%d connected=%d wave=%d" % [
			target_players, sname, RunData.get_player_count(), CoopService.connected_players.size(), RunData.current_wave
		], mp.MOD_ID)
		_phase = "shop"
		_wait_frames = 8
		return

	if _phase == "init" and sname == "TitleScreen":
		_phase = "char_sel"
		RunData.play_mode = RunData.PlayMode.SOLO if target_players <= 1 else RunData.PlayMode.COOP
		RunData.is_coop_run = (target_players > 1)
		var _err = tree.change_scene(MenuData.character_selection_scene)
		_wait_frames = 6
		return

	# 2. CharacterSelection -> add N virtual players & select diverse characters
	if (_phase == "init" or _phase == "char_sel") and sname == "CharacterSelection":
		if _phase != "char_sel":
			_phase = "char_sel"
			_wait_frames = 6
			return
		if target_players > 1:
			if CoopService.connected_players.size() == 0:
				CoopService._add_player(CoopService.KEYBOARD_REMAPPED_DEVICE_ID, CoopService.PlayerType.KEYBOARD_AND_MOUSE)
			while CoopService.connected_players.size() < target_players:
				if not mp.add_virtual_player():
					break
			mp._sync_controlled_player_devices()
		if target_players <= 1:
			var invs_s: Array = sc._get_inventories() if sc.has_method("_get_inventories") else []
			var inv_s = invs_s[0] if invs_s.size() > 0 else sc.get_node_or_null("%Inventory1")
			if inv_s != null and inv_s.get_child_count() > 0:
				inv_s.get_child(0).emit_signal("pressed")
			_phase = "weapon_sel"
			_wait_frames = 8
			return
		if target_zone >= 0 and sc.has_method("_setup_zone"):
			sc._setup_zone(target_zone)
			ModLoaderLog.info("CRASH_TEST [N=%d]: Selected zone=%d (%s)" % [target_players, target_zone, str(RunData.current_zone)], mp.MOD_ID)
		if "displayed_elements" in sc and sc.displayed_elements.size() > 0 and sc.displayed_elements[0].size() > 0 and sc.has_method("_set_selected_element"):
			var els: Array = sc.displayed_elements[0]
			var preferred_ids := ["character_glutton", "character_masochist", "character_poacher", "character_wildling", "character_baby"]
			if explorer_test:
				preferred_ids = [
					"character_explorer", "character_streamer", "character_romantic", "character_sick",
					"character_bull", "character_engineer", "character_old", "character_builder",
					"character_glutton", "character_masochist", "character_wildling", "character_poacher"
				]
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
				elif pref_only or explorer_test:
					chosen = pref_els[pi % pref_els.size()] if not pref_els.empty() else els[pi % els.size()]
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
		if target_players <= 1:
			var invs_w: Array = sc._get_inventories() if sc.has_method("_get_inventories") else []
			var inv_w = invs_w[0] if invs_w.size() > 0 else sc.get_node_or_null("%Inventory1")
			if inv_w != null and inv_w.get_child_count() > 0:
				inv_w.get_child(0).emit_signal("pressed")
			_wait_frames = 6
			return
		if sc.has_method("_auto_select_remaining_players"):
			sc._auto_select_remaining_players()
			_wait_frames = 6
			return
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
		if target_diff >= 0 and "_inventory1" in sc and sc._inventory1 != null and sc._inventory1.get_child_count() > 0:
			var idx: int = int(clamp(target_diff, 0, sc._inventory1.get_child_count() - 1))
			var inv_el = sc._inventory1.get_child(idx)
			if inv_el != null and sc.has_method("_on_element_pressed"):
				var diff_id: String = str(inv_el.item.my_id) if ("item" in inv_el and inv_el.item != null and "my_id" in inv_el.item) else str(idx)
				ModLoaderLog.info("CRASH_TEST [N=%d]: Selecting Danger %d (%s)" % [target_players, idx, diff_id], mp.MOD_ID)
				sc._on_element_pressed(inv_el, 0)
				_wait_frames = 10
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
			_post_clean_time = 0.0
			_last_dead = 0
			var char_ids := []
			for i in range(RunData.players_data.size()):
				var pd = RunData.players_data[i]
				var cid := "<null>"
				if pd != null and pd.current_character != null:
					cid = str(pd.current_character.my_id)
				char_ids.append(cid)
			ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d started (players=%d, chars=%s)" % [target_players, _wave_num, sc._players.size() if "_players" in sc else -1, str(char_ids)], mp.MOD_ID)
			if econ_mode:
				_econ_gold_before_wave = 0
				for ei in range(target_players):
					_econ_gold_before_wave += RunData.get_player_gold(ei)
			if regular_mode and Utils.has_method("get_stat"):
				var stat_parts := []
				for si in range(target_players):
					var shp := int(Utils.get_stat(Keys.stat_max_hp_hash, si))
					var sarm := int(Utils.get_stat(Keys.stat_armor_hash, si))
					var sdod := int(Utils.get_stat(Keys.stat_dodge_hash, si))
					var sreg := int(Utils.get_stat(Keys.stat_hp_regeneration_hash, si))
					var sspd := int(Utils.get_stat(Keys.stat_speed_hash, si))
					var swep := RunData.get_player_weapons(si).size()
					stat_parts.append("p%d(hp=%d,arm=%d,dod=%d,reg=%d,spd=%d,w=%d)" % [si, shp, sarm, sdod, sreg, sspd, swep])
				ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d stats: %s" % [target_players, _wave_num, PoolStringArray(stat_parts).join(" ")], mp.MOD_ID)
			# Ensure XP + level-ups happen at wave 1 end (skip in regular_mode)
			if not regular_mode:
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
					if tl_now <= 0.0 and _wave_combat_time > 70.0 and (not ("_cleaning_up" in sc) or not bool(sc._cleaning_up)):
						ModLoaderLog.error("CRASH_TEST_RESULT [N=%d] FAIL (wave_stuck_at_0, elapsed=%.1fs)" % [target_players, _elapsed], mp.MOD_ID)
						finished = true
						active = false
						tree.quit()
						return
			if not regular_mode:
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
					if is_instance_valid(pl) and not pl.dead:
						ModLoaderLog.info("CRASH_TEST [N=%d]: Killing player idx=%d" % [target_players, pl.player_index], mp.MOD_ID)
						if pl.has_method("die"):
							pl.die()
						elif pl.has_method("take_damage"):
							pl.take_damage(9999)

			# Spawn map events (Holes, Bullet Hell, Fog of War) and crate drops if events_test is enabled
			if events_test and _events_spawned_wave != _wave_num and _wave_combat_time > 1.5:
				_events_spawned_wave = _wave_num
				var gpe_cnt := 0
				var min_hx := 99999.0
				var max_hx := -99999.0
				var min_hy := 99999.0
				var max_hy := -99999.0
				if "_gpe_spawner" in sc and sc._gpe_spawner != null and sc._gpe_spawner.has_method("spawn_holes_full_scene"):
					sc._gpe_spawner.spawn_holes_full_scene()
					if "_gpe_container" in sc._gpe_spawner and sc._gpe_spawner._gpe_container != null:
						for gch in sc._gpe_spawner._gpe_container.get_children():
							if gch.get_child_count() > 0 and not (gch is Area2D):
								for sub in gch.get_children():
									if sub is Node2D:
										gpe_cnt += 1
										min_hx = min(min_hx, sub.global_position.x)
										max_hx = max(max_hx, sub.global_position.x)
										min_hy = min(min_hy, sub.global_position.y)
										max_hy = max(max_hy, sub.global_position.y)
							elif gch is Node2D:
								gpe_cnt += 1
								min_hx = min(min_hx, gch.global_position.x)
								max_hx = max(max_hx, gch.global_position.x)
								min_hy = min(min_hy, gch.global_position.y)
								max_hy = max(max_hy, gch.global_position.y)
				if "_bullets_generator" in sc and sc._bullets_generator != null and sc._bullets_generator.has_method("generate_bullet_hell"):
					sc._bullets_generator.generate_bullet_hell(sc._wave_timer.time_left if "_wave_timer" in sc and sc._wave_timer != null else 15.0)
				if "_fog_of_war" in sc and sc._fog_of_war != null and sc._fog_of_war.has_method("activate"):
					sc._fog_of_war.activate(true)
				ModLoaderLog.info("CRASH_TEST [N=%d]: Triggered Map Events on wave %d (holes=%d bounds=[%.0f..%.0f, %.0f..%.0f] max_pos=%s)" % [
					target_players, _wave_num, gpe_cnt, min_hx, max_hx, min_hy, max_hy, str(ZoneService.current_zone_max_position)
				], mp.MOD_ID)

			# Spawn a crate consumable mid-wave if possible so ItemBoxUI / chest path is exercised
			if not _wave_logged and _wave_combat_time > 4.0:
				_wave_logged = true
				if not regular_mode and "_players" in sc and sc._players.size() > 0:
					for p in sc._players:
						if is_instance_valid(p):
							RunData.add_gold(15, p.player_index)
				ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d mid-combat ok (time_left=%.1f)" % [
					target_players, _wave_num, sc._wave_timer.time_left if ("_wave_timer" in sc and sc._wave_timer != null) else -1.0
				], mp.MOD_ID)

			# Let Wave 1 run naturally; shorten Wave 2+ unless full_waves is set
			if not full_waves and _wave_num >= 2 and _wave_combat_time > 8.0 and (not ("_cleaning_up" in sc) or not bool(sc._cleaning_up)) and "_wave_timer" in sc and sc._wave_timer != null and sc._wave_timer.time_left > 1.0:
				sc._wave_timer.start(0.5)

			if "_cleaning_up" in sc and bool(sc._cleaning_up):
				_post_clean_time += delta
				if not _end_wave_logged:
					_end_wave_logged = true
					var alive_c := 0
					var dead_c := 0
					if "_players" in sc:
						for p in sc._players:
							if is_instance_valid(p) and "dead" in p:
								if p.dead:
									dead_c += 1
								else:
									alive_c += 1
					ModLoaderLog.info("CRASH_TEST [N=%d]: Wave %d ended (alive=%d/%d dead=%d)" % [target_players, _wave_num, alive_c, target_players, dead_c], mp.MOD_ID)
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
						if endscreen_test and retry_node.has_method("_on_CancelButton_pressed"):
							ModLoaderLog.info("CRASH_TEST [N=%d]: RetryWave visible -> clicking CancelButton to enter CoopEndRun..." % target_players, mp.MOD_ID)
							retry_node._on_CancelButton_pressed()
							_wait_frames = 10
							return
						_done("bots_wiped_wave_%d" % _wave_num if regular_mode else "all_players_died_cleanly_retry_wave")
						return
					if _post_clean_time > 15.0 and ew_t <= 0.0 and not upg_v:
						ModLoaderLog.error("CRASH_TEST_RESULT [N=%d] FAIL (stalled_post_clean, elapsed=%.1fs)" % [target_players, _elapsed], mp.MOD_ID)
						finished = true
						active = false
						tree.quit()
						return

			# Handle CoopUpgradesUI / UpgradesUI / ItemBoxUI at wave end
			var upg = sc._coop_upgrades_ui if (target_players > 1 and "_coop_upgrades_ui" in sc) else (sc._upgrades_ui if "_upgrades_ui" in sc else null)
			if upg != null and upg.visible:
				if target_players <= 1:
					var btn_s = _find_visible_button(upg, ["ChooseButton", "TakeButton", "DiscardButton"])
					if btn_s == null:
						btn_s = _find_visible_button(upg, [])
					if btn_s != null:
						btn_s.emit_signal("pressed")
					_wait_frames = 4
					return
				var batch_u: Array = upg.get_active_batch_players() if upg.has_method("get_active_batch_players") else []
				if batch_u.empty():
					for i in range(target_players):
						batch_u.push_back(i)
				ModLoaderLog.info("CRASH_TEST [N=%d]: UpgradesUI visible batch=%s" % [target_players, str(batch_u)], mp.MOD_ID)
				var smart_u := 0
				var fall_u := 0
				for pi in batch_u:
					if "_player_is_choosing" in upg and pi < upg._player_is_choosing.size() and not bool(upg._player_is_choosing[pi]):
						continue
					var c = upg._get_player_container(pi) if upg.has_method("_get_player_container") else null
					if c != null:
						var btn: BaseButton = mp._bot_brain.pick_best_upgrade_button(c, pi) if ("_bot_brain" in mp and mp._bot_brain != null) else null
						if btn != null:
							smart_u += 1
						else:
							fall_u += 1
							btn = _find_visible_button(c, ["ChooseButton", "TakeButton", "DiscardButton"])
							if btn == null:
								btn = _find_visible_button(c, [])
						if btn != null:
							btn.emit_signal("pressed")
				ModLoaderLog.info("CRASH_TEST [N=%d]: UpgradesUI picked smart=%d fallback=%d" % [target_players, smart_u, fall_u], mp.MOD_ID)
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
			var vis_shop_popups := _count_visible_popups(sc)
			ModLoaderLog.info("CRASH_TEST [N=%d]: Entered %s after Wave %d (visible_popups=%d)" % [target_players, sname, _wave_num, vis_shop_popups], mp.MOD_ID)
			if econ_mode:
				var g_after := 0
				var lvl_sum := 0
				for ei in range(target_players):
					g_after += RunData.get_player_gold(ei)
					lvl_sum += RunData.get_player_level(ei)
				var w_earned: int = max(0, g_after - _econ_gold_before_wave)
				_econ_cum_gold += w_earned
				ModLoaderLog.info("ECON_DATA [N=%d W=%d]: wave_total=%d wave_per_p=%.1f cum_total=%d cum_per_p=%.1f avg_lvl=%.2f bonus_g=%d hp_f=%.2f cnt_r=%.2f" % [
					target_players, _wave_num, w_earned, float(w_earned) / float(target_players),
					_econ_cum_gold, float(_econ_cum_gold) / float(target_players),
					float(lvl_sum) / float(target_players), RunData.bonus_gold,
					EntityService.factor_cache.get(Keys.enemy_health_hash, -1.0),
					mp.get_enemy_count_per_extra_player()
				], mp.MOD_ID)
			_wait_frames = 10
			return
		if target_players <= 1 and sname == "Shop":
			if _wave_num >= target_waves:
				_done("survived_%d_waves" % target_waves)
				return
			if buy_lots and _shop_bought_wave != _wave_num:
				var sic1 = sc.get_node_or_null("%ShopItemsContainer")
				if sic1 != null:
					var b1 := []
					_collect_buy_buttons(sic1, b1)
					for bb in b1:
						bb.emit_signal("pressed")
				_shop_bought_wave = _wave_num
				_wait_frames = 4
				return
			var go1 = sc.get_node_or_null("%GoButton")
			if go1 != null:
				go1.emit_signal("pressed")
			_wait_frames = 8
			return
		if resume_test and not _resume_tested and _wave_num >= 1:
			_resume_tested = true
			if RunData.has_method("get_serialized_state"):
				ProgressData.current_run_state = RunData.get_serialized_state()
			ProgressData.save()
			ModLoaderLog.info("CRASH_TEST [N=%d]: Saved run_state at wave %d, returning to TitleScreen to test Resume..." % [target_players, RunData.current_wave], mp.MOD_ID)
			_phase = "resume_title"
			var _err_r = tree.change_scene("res://ui/menus/title_screen/title_screen.tscn")
			ModLoaderLog.info("CRASH_TEST [N=%d]: change_scene(title) err=%d" % [target_players, _err_r], mp.MOD_ID)
			_wait_frames = 12
			return
		if _wave_num >= target_waves:
			if resume_test and not _resume_tested:
				pass
			else:
				_done("survived_%d_waves" % target_waves)
				return
		var batch_s: Array = sc.get_active_batch_players() if sc.has_method("get_active_batch_players") else []
		if batch_s.empty():
			for i in range(target_players):
				batch_s.push_back(i)
		if buy_lots and _shop_bought_wave != _wave_num:
			if regular_mode and "_bot_brain" in mp and mp._bot_brain != null:
				var bought_smart := 0
				for pi in batch_s:
					var c_sb = sc._get_coop_player_container(pi) if sc.has_method("_get_coop_player_container") else null
					if c_sb == null:
						continue
					for _c in range(3):
						if not mp._bot_brain.try_combine_weapons(sc, pi):
							break
					for _k in range(4):
						var s_btn: BaseButton = mp._bot_brain.pick_best_shop_buy_button(c_sb, pi)
						if s_btn == null:
							break
						s_btn.emit_signal("pressed")
						bought_smart += 1
						mp._bot_brain.try_combine_weapons(sc, pi)
					var max_passes: int = 5 if _wave_num >= 10 else 4
					if _shop_buy_phase < max_passes - 1 and c_sb.reroll_button != null and not c_sb.reroll_button.disabled:
						var rr_price: int = sc._reroll_price[pi] if ("_reroll_price" in sc and pi < sc._reroll_price.size()) else 10
						var cur_g: int = RunData.get_player_gold(pi)
						var rr_ratio: float = 0.26 if _wave_num >= 10 else 0.20
						if rr_price <= int(max(6, int(cur_g * rr_ratio))) and cur_g >= rr_price + 24:
							c_sb.reroll_button.emit_signal("pressed")
					elif _shop_buy_phase >= max_passes - 1:
						mp._bot_brain.try_lock_best_shop_item(c_sb, pi)
				_shop_buy_phase += 1
				var target_passes: int = 5 if _wave_num >= 10 else 4
				if _shop_buy_phase >= target_passes:
					var tot_items_s := 0
					var tot_weps_s := 0
					for pi in range(target_players):
						tot_items_s += RunData.get_player_items(pi).size()
						tot_weps_s += RunData.get_player_weapons(pi).size()
					ModLoaderLog.info("CRASH_TEST [N=%d]: CoopShop wave %d smart_buy last=%d tot_items=%d tot_weps=%d" % [target_players, _wave_num, bought_smart, tot_items_s, tot_weps_s], mp.MOD_ID)
					_shop_bought_wave = _wave_num
					_shop_buy_phase = 0
				_wait_frames = 4
				return
			if _shop_buy_phase == 0:
				var bought_p0 := 0
				for pi in batch_s:
					if not regular_mode:
						RunData.add_gold(5000, pi)
					var c_b = sc._get_coop_player_container(pi) if sc.has_method("_get_coop_player_container") else null
					if c_b != null and "shop_items_container" in c_b and c_b.shop_items_container != null:
						var b_btns := []
						_collect_buy_buttons(c_b.shop_items_container, b_btns)
						var cap_b: int = min(4, b_btns.size())
						for bi in range(cap_b):
							b_btns[bi].emit_signal("pressed")
							bought_p0 += 1
						if c_b.reroll_button != null and not c_b.reroll_button.disabled:
							c_b.reroll_button.emit_signal("pressed")
				ModLoaderLog.info("CRASH_TEST [N=%d]: CoopShop wave %d buy+reroll count=%d" % [target_players, _wave_num, bought_p0], mp.MOD_ID)
				_shop_buy_phase = 1
				_wait_frames = 4
				return
			else:
				var bought_p1 := 0
				for pi in batch_s:
					var c_b2 = sc._get_coop_player_container(pi) if sc.has_method("_get_coop_player_container") else null
					if c_b2 != null and "shop_items_container" in c_b2 and c_b2.shop_items_container != null:
						var b_btns2 := []
						_collect_buy_buttons(c_b2.shop_items_container, b_btns2)
						var cap_b2: int = min(4, b_btns2.size())
						for bi2 in range(cap_b2):
							b_btns2[bi2].emit_signal("pressed")
							bought_p1 += 1
				var tot_items := 0
				var tot_weps := 0
				for pi in range(target_players):
					tot_items += RunData.get_player_items(pi).size()
					tot_weps += RunData.get_player_weapons(pi).size()
				ModLoaderLog.info("CRASH_TEST [N=%d]: CoopShop wave %d post-reroll bought=%d tot_items=%d tot_weps=%d" % [target_players, _wave_num, bought_p1, tot_items, tot_weps], mp.MOD_ID)
				_shop_bought_wave = _wave_num
				_shop_buy_phase = 0
				_wait_frames = 4
				return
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
			if not regular_mode:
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

	# 7. CoopEndRun / EndRun (win at wave 20 or everyone died)
	if "EndRun" in sname:
		if _phase != "end_run_wait":
			_phase = "end_run_wait"
			_wait_frames = 8
			return
		var mc: Control = sc._margin_container if "_margin_container" in sc else null
		var row2: Control = sc._end_row2_hbox if "_end_row2_hbox" in sc else null
		var r_mc: Rect2 = mc.get_global_rect() if mc != null else Rect2()
		var r_row2: Rect2 = row2.get_global_rect() if row2 != null else Rect2()
		var mc_end_y: float = r_mc.position.y + r_mc.size.y * (mc.rect_scale.y if mc != null else 1.0)
		var row2_end_y: float = r_row2.position.y + r_row2.size.y * (mc.rect_scale.y if mc != null else 1.0)
		var vis_end_popups := _count_visible_popups(sc)
		ModLoaderLog.info("CRASH_TEST [N=%d]: Reached %s at wave %d (mc_pos=%s mc_size=%s mc_scale=%s mc_bottom=%.1f row2_bottom=%.1f visible_popups=%d)" % [
			target_players, sname, _wave_num,
			str(mc.rect_position if mc != null else Vector2.ZERO),
			str(mc.rect_size if mc != null else Vector2.ZERO),
			str(mc.rect_scale if mc != null else Vector2.ONE),
			mc_end_y, row2_end_y, vis_end_popups
		], mp.MOD_ID)
		_done("won_%d_waves" % _wave_num if _wave_num >= target_waves else "end_run_verified")


func _count_visible_popups(sc: Node) -> int:
	var pm = sc.get_node_or_null("PopupManager") if sc != null else null
	if pm == null:
		pm = sc.get_node_or_null("%PopupManager")
	if pm == null:
		return -1
	var cnt := 0
	if "_item_popups" in pm:
		for p in pm._item_popups:
			if is_instance_valid(p) and p.visible:
				cnt += 1
	if "_stat_popups" in pm:
		for p in pm._stat_popups:
			if is_instance_valid(p) and p.visible:
				cnt += 1
	return cnt


func _collect_buy_buttons(node: Node, out: Array) -> void:
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled and node.name == "BuyButton":
		out.push_back(node)
	for child in node.get_children():
		_collect_buy_buttons(child, out)

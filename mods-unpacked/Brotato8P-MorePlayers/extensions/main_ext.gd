extends "res://main.gd"

const CAPACITY = 16


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _ensure_main_arrays(cap: int) -> void:
	while _upgrades_to_process.size() < cap:
		_upgrades_to_process.push_back([])
	while _consumables_to_process.size() < cap:
		_consumables_to_process.push_back([])
	while _displayed_consumables_picked_up.size() < cap:
		_displayed_consumables_picked_up.push_back([])
	while _proj_on_death_stat_caches.size() < cap:
		_proj_on_death_stat_caches.push_back(null)
	while _player_is_under_half_health.size() < cap:
		_player_is_under_half_health.push_back(false)

	# Compatibility with CouchCoop-QoL if installed
	for null_arr_prop in ["_player_panels", "_player_rows_containers", "_player_hud_containers", "_wave_snapshots"]:
		if null_arr_prop in self and get(null_arr_prop) is Array:
			var arr: Array = get(null_arr_prop)
			while arr.size() < cap:
				arr.push_back(null)
	if "_row_build_logged" in self and get("_row_build_logged") is Array:
		var arr: Array = get("_row_build_logged")
		while arr.size() < cap:
			arr.push_back(false)
	if "_last_datasig" in self and get("_last_datasig") is Array:
		var arr: Array = get("_last_datasig")
		while arr.size() < cap:
			arr.push_back("")

	# Compatibility with _wl-ImprovedTooltips if installed
	if "_wl_track_player_values" in self and get("_wl_track_player_values") is Array:
		var arr: Array = get("_wl_track_player_values")
		while arr.size() < cap:
			arr.push_back({
				"gold": 0,
				"kill": 0,
				"burn_kill": 0,
				"crit_kill": 0,
				"evol_kill": 0,
				"muta_kill": 0,
			})
	if "_wl_track_next_boost" in self and get("_wl_track_next_boost") is Array:
		var arr: Array = get("_wl_track_next_boost")
		while arr.size() < cap:
			arr.push_back(1)
	if "_wl_track_hits" in self and get("_wl_track_hits") is Array:
		var arr: Array = get("_wl_track_hits")
		while arr.size() < cap:
			arr.push_back(0)
	for wl_float_arr in ["_wl_track_hit_free", "_wl_track_hit_time", "_wl_track_consumables"]:
		if wl_float_arr in self and get(wl_float_arr) is Array:
			var arr: Array = get(wl_float_arr)
			while arr.size() < cap:
				arr.push_back(0.0)


func _wl_is_valid_player_index(player_index: int) -> bool:
	return player_index >= 0 and player_index < RunData.get_player_count()


func _enter_tree() -> void:
	var p_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var cap: int = int(max(CAPACITY, max(CoopService.get_max_players(), p_count)))
	_ensure_main_arrays(cap)

	var mp = _get_mp_service()
	if mp != null and "controlled_virtual_player_index" in mp:
		mp.controlled_virtual_player_index = -1

	_clone_hud_and_world_ui_nodes(cap)


func _ready() -> void:
	pass


func _register_unique(node: Node) -> void:
	if node == null:
		return
	node.unique_name_in_owner = false
	node.owner = self
	node.unique_name_in_owner = true


func _clone_hud_and_world_ui_nodes(cap: int) -> void:
	var ttp4 = get_node_or_null("%UIThingsToProcessPlayerContainer4")
	var plbc4 = get_node_or_null("%PlayerLifeBarContainerP4")
	var lc4 = get_node_or_null("%LifeContainerP4")

	for i in range(5, cap + 1):
		if ttp4 != null and ttp4.get_parent() != null:
			var ttp_name = "UIThingsToProcessPlayerContainer%d" % i
			if ttp4.get_parent().get_node_or_null(ttp_name) == null:
				var ttp_clone = ttp4.duplicate()
				ttp_clone.name = ttp_name
				ttp4.get_parent().add_child(ttp_clone)
				_register_unique(ttp_clone)

		if plbc4 != null and plbc4.get_parent() != null:
			var plbc_name = "PlayerLifeBarContainerP%d" % i
			if plbc4.get_parent().get_node_or_null(plbc_name) == null:
				var plbc_clone = plbc4.duplicate()
				plbc_clone.name = plbc_name
				var bar_child = plbc_clone.get_node_or_null("PlayerLifeBarP4")
				if bar_child != null:
					bar_child.name = "PlayerLifeBarP%d" % i
				plbc4.get_parent().add_child(plbc_clone)
				_register_unique(plbc_clone)

		if lc4 != null and lc4.get_parent() != null:
			var lc_name = "LifeContainerP%d" % i
			if lc4.get_parent().get_node_or_null(lc_name) == null:
				var lc_clone = lc4.duplicate()
				lc_clone.name = lc_name
				var lb_src = lc4.get_node_or_null("UILifeBarP4")
				var lb = lc_clone.get_node_or_null("UILifeBarP4")
				if lb != null:
					lb.name = "UILifeBarP%d" % i
					if lb.get_node_or_null("MarginContainer") == null and lb_src != null and lb_src.get_node_or_null("MarginContainer") != null:
						lb.add_child(lb_src.get_node("MarginContainer").duplicate())
				var xb_src = lc4.get_node_or_null("UIXPBarP4")
				var xb = lc_clone.get_node_or_null("UIXPBarP4")
				if xb != null:
					xb.name = "UIXPBarP%d" % i
					if xb.get_node_or_null("MarginContainer") == null and xb_src != null and xb_src.get_node_or_null("MarginContainer") != null:
						xb.add_child(xb_src.get_node("MarginContainer").duplicate())
				var gd = lc_clone.get_node_or_null("UIGoldP4")
				if gd != null:
					gd.name = "UIGoldP%d" % i
				lc4.get_parent().add_child(lc_clone)
				_register_unique(lc_clone)
				_register_unique(lb)
				_register_unique(xb)
				_register_unique(gd)


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	_ensure_main_arrays(max(CAPACITY, players.size()))
	_clone_hud_and_world_ui_nodes(max(CAPACITY, players.size()))
	._on_EntitySpawner_players_spawned(players)
	if players.size() > 4:
		call_deferred("_arrange_multiplayer_hud", players.size())


func _arrange_multiplayer_hud(p_count: int) -> void:
	if _players_ui.size() < p_count:
		return
	var top_count: int = int(ceil(float(p_count) / 2.0))
	var bottom_count: int = p_count - top_count
	var scale_val: float = 0.72 if p_count <= 8 else (0.58 if p_count <= 12 else 0.46)

	for i in range(p_count):
		var p_ui = _players_ui[i]
		if p_ui == null or p_ui.hud_container == null:
			continue
		var hc: Control = p_ui.hud_container
		hc.anchor_left = 0.0
		hc.anchor_top = 0.0
		hc.anchor_right = 0.0
		hc.anchor_bottom = 0.0
		hc.rect_scale = Vector2(scale_val, scale_val)

		var is_top := i < top_count
		var row_idx: int = i if is_top else (i - top_count)
		var row_total: int = top_count if is_top else max(1, bottom_count)

		# Leave center-top gap for Wave/Timer display if on top row
		var usable_w := 1860.0
		var slot_w: float = usable_w / float(max(1, row_total))
		var x_pos: float = 24.0 + float(row_idx) * slot_w
		if is_top and abs(x_pos - 900.0) < 130.0:
			x_pos += 90.0 if x_pos >= 900.0 else -90.0
		var y_pos: float = 18.0 if is_top else (1080.0 - 175.0 * scale_val - 18.0)
		hc.rect_position = Vector2(x_pos, y_pos)


func _get_least_served_player_able_to_pick_up(consumable: Consumable, players: Array, received: Dictionary) -> Player:
	if consumable != null and consumable.consumable_data != null:
		var id_hash: int = consumable.consumable_data.my_id_hash
		var cap: int = int(max(CAPACITY, RunData.get_player_count()))
		if not received.has(id_hash):
			var arr := []
			for _i in range(cap):
				arr.push_back(0)
			received[id_hash] = arr
		else:
			var arr: Array = received[id_hash]
			while arr.size() < cap:
				arr.push_back(0)
	return ._get_least_served_player_able_to_pick_up(consumable, players, received)


func on_gold_picked_up(gold: Node, player_index: int) -> void:
	if RunData.get_player_count() <= 4:
		.on_gold_picked_up(gold, player_index)
		return

	if gold.already_picked_up:
		return

	gold.already_picked_up = true
	_active_golds.erase(gold)
	add_node_to_pool(gold, _gold_pool_id)

	if player_index >= 0:
		if ProgressData.settings.alt_gold_sounds:
			SoundManager.play(Utils.get_rand_element(gold_alt_pickup_sounds), -5, 0.2)
		else:
			SoundManager.play(Utils.get_rand_element(gold_pickup_sounds), 0, 0.2)

		var increase_effect: int = RunData.get_player_effect(Keys.increase_material_value_hash, player_index)
		var value = gold.value
		value += value * (increase_effect / 100.0)

		var boost = RunData.apply_common_gold_pickup_effects(gold.value, player_index)
		value *= boost
		gold.boosted *= boost

		if Utils.get_chance_success(RunData.get_player_effect(Keys.heal_when_pickup_gold_hash, player_index) / 100.0):
			RunData.emit_signal("healing_effect", 1, player_index, Keys.item_cute_monkey_hash)

		var dmg_when_pickup_gold_effect = RunData.get_player_effect(Keys.dmg_when_pickup_gold_hash, player_index)
		if dmg_when_pickup_gold_effect.size() > 0:
			handle_stat_damages(dmg_when_pickup_gold_effect, player_index)

		var highest_cd_weapon_that_should_reload = null
		for weapon in _players[player_index].current_weapons:
			for effect in weapon.effects:
				if effect.key_hash == Keys.reload_when_pickup_gold_hash:
					if not weapon._is_shooting and (highest_cd_weapon_that_should_reload == null or weapon._current_cooldown > highest_cd_weapon_that_should_reload._current_cooldown):
						highest_cd_weapon_that_should_reload = weapon

		if highest_cd_weapon_that_should_reload:
			highest_cd_weapon_that_should_reload._current_cooldown = 0

		for structure in _entity_spawner.structures:
			if structure is BuilderTurret:
				for effect in structure.effects:
					if effect.key_hash == Keys.reload_when_pickup_gold_hash:
						structure._cooldown = 0

		if RunData.get_player_effect_bool(Keys.reload_when_pickup_gold_hash, player_index):
			for weapon in _players[player_index].current_weapons:
				weapon._current_cooldown = 0

		var p_count: int = RunData.get_player_count()
		var player_gold := []
		var player_xp := []
		for _i in range(p_count):
			player_gold.push_back(0)
			player_xp.push_back(0)

		_next_gold_player = posmod(_next_gold_player, max(1, p_count))
		while value > 0:
			player_gold[_next_gold_player] += 1
			player_xp[_next_gold_player] += 1
			value -= 1
			_next_gold_player = (_next_gold_player + 1) % p_count

		for i in range(p_count):
			RunData.add_gold(player_gold[i], i)
			RunData.add_xp(player_xp[i], i)

		ProgressData.increment_stat("materials_collected")
		return

	if _cleaning_up:
		RunData.add_bonus_gold(gold.value)

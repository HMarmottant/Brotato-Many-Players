extends "res://singletons/run_data.gd"

const CAPACITY = 16

var _clamp_player_count_to_4: bool = false


func _enter_tree() -> void:
	_ensure_run_data_capacity(CAPACITY)


func _ready() -> void:
	_ensure_run_data_capacity(CAPACITY)


func get_player_count() -> int:
	if _clamp_player_count_to_4:
		return int(min(players_data.size(), 4))
	return players_data.size()


func get_real_player_count() -> int:
	return players_data.size()


func _ensure_run_data_capacity(min_size: int) -> void:
	var cap = int(max(CAPACITY, min_size))
	while _players_die_args.size() < cap:
		_players_die_args.push_back(Utils.default_die_args)
	while remove_speed_effect_cache.size() < cap:
		remove_speed_effect_cache.push_back({})
	while items_nb_cache.size() < cap:
		items_nb_cache.push_back({})
	while different_items_nb_cache.size() < cap:
		different_items_nb_cache.push_back({})
	while duplicate_items_cache.size() < cap:
		duplicate_items_cache.push_back(null)
	while max_consumable_stats_gained_this_wave.size() < cap:
		max_consumable_stats_gained_this_wave.push_back([])
	while tracked_item_effects.size() < cap:
		tracked_item_effects.push_back(init_tracked_effects())
	while _are_player_stats_dirty.size() < cap:
		_are_player_stats_dirty.push_back(false)
	while current_charmed_enemies.size() < cap:
		current_charmed_enemies.push_back(0)
	while steps_taken_this_wave.size() < cap:
		steps_taken_this_wave.push_back(0)
	while dino_egg_destroyed.size() < cap:
		dino_egg_destroyed.push_back(false)
	while locked_shop_items.size() < cap:
		locked_shop_items.push_back([])


func set_player_count(count: int, reset := false) -> void:
	_ensure_run_data_capacity(count)
	.set_player_count(count, reset)
	_ensure_run_data_capacity(count)


func _reset_per_wave_properties() -> void:
	._reset_per_wave_properties()
	_ensure_run_data_capacity(players_data.size())


func reset(restart: bool = false) -> void:
	_ensure_run_data_capacity(players_data.size())
	.reset(restart)
	_ensure_run_data_capacity(players_data.size())


func reset_wave_caches() -> void:
	_ensure_run_data_capacity(players_data.size())
	.reset_wave_caches()


func reset_run_caches() -> void:
	.reset_run_caches()
	_ensure_run_data_capacity(players_data.size())


func resume_from_state(state: Dictionary) -> void:
	.resume_from_state(state)
	_ensure_run_data_capacity(players_data.size())

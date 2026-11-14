extends "res://singletons/debug_service.gd"

const CAPACITY = 16


func _ensure_debug_arrays(cap: int = CAPACITY) -> void:
	while debug_items_added.size() < cap:
		debug_items_added.push_back(false)
	while debug_weapons_added.size() < cap:
		debug_weapons_added.push_back(false)
	while starting_weapons_removed.size() < cap:
		starting_weapons_removed.push_back(false)
	while perf_scenario_damage_added.size() < cap:
		perf_scenario_damage_added.push_back(false)


func _ready() -> void:
	_ensure_debug_arrays()


func reset_for_new_run() -> void:
	_ensure_debug_arrays()
	.reset_for_new_run()
	for i in range(4, debug_items_added.size()):
		debug_items_added[i] = false
		debug_weapons_added[i] = false
		starting_weapons_removed[i] = false
		perf_scenario_damage_added[i] = false


func handle_player_spawn_debug_options(player_index: int) -> void:
	_ensure_debug_arrays(max(CAPACITY, player_index + 1))
	.handle_player_spawn_debug_options(player_index)


func log_run_info(upgrades: Array = [], consumables: Array = []) -> void:
	var p_count: int = RunData.get_player_count()
	var cap: int = int(max(CAPACITY, p_count))
	var upg_copy := upgrades.duplicate()
	var cons_copy := consumables.duplicate()
	while upg_copy.size() < cap:
		upg_copy.push_back([])
	while cons_copy.size() < cap:
		cons_copy.push_back([])
	.log_run_info(upg_copy, cons_copy)

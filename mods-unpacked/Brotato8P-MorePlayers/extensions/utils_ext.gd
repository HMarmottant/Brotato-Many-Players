extends "res://singletons/utils.gd"

const CAPACITY = 16


func _enter_tree() -> void:
	_ensure_utils_capacity(CAPACITY)


func _ready() -> void:
	_ensure_utils_capacity(CAPACITY)


func _ensure_utils_capacity(min_size: int) -> void:
	while last_elt_selected.size() < min_size:
		last_elt_selected.push_back(null)
	while _stat_caches.size() < min_size:
		_stat_caches.push_back({})
	while _manual_aim_cache.size() < min_size:
		_manual_aim_cache.push_back(null)


func _process(_delta: float) -> void:
	var new_cache := []
	var cap = int(max(CAPACITY, _manual_aim_cache.size()))
	new_cache.resize(cap)
	set_deferred("_manual_aim_cache", new_cache)


func reset_last_elt_selected() -> void:
	var cap = int(max(CAPACITY, last_elt_selected.size()))
	last_elt_selected.clear()
	last_elt_selected.resize(cap)


func reset_stat_caches() -> void:
	var cap = int(max(CAPACITY, _stat_caches.size()))
	_stat_caches.clear()
	for _i in range(cap):
		_stat_caches.push_back({})


func reset_stat_cache(player_index: int) -> void:
	_ensure_utils_capacity(player_index + 1)
	if player_index >= 0 and player_index < _stat_caches.size():
		_stat_caches[player_index].clear()


func get_stat(stat_hsh: int, player_index: int) -> float:
	_ensure_utils_capacity(player_index + 1)
	return .get_stat(stat_hsh, player_index)


func is_manual_aim(player_index: int) -> bool:
	_ensure_utils_capacity(player_index + 1)
	return .is_manual_aim(player_index)

extends "res://singletons/temp_stats.gd"

const CAPACITY = 16


func _enter_tree() -> void:
	_ensure_capacity(CAPACITY)


func _ready() -> void:
	_ensure_capacity(CAPACITY)


func _ensure_capacity(min_size: int) -> void:
	while player_stats.size() < min_size:
		player_stats.push_back(init_stats())
	while are_player_stats_dirty.size() < min_size:
		are_player_stats_dirty.push_back(false)


func reset_player(player_index: int) -> void:
	_ensure_capacity(player_index + 1)
	.reset_player(player_index)


func set_stat(stat_hsh: int, value: int, player_index: int) -> void:
	_ensure_capacity(player_index + 1)
	.set_stat(stat_hsh, value, player_index)


func add_stat(stat_hsh: int, value: int, player_index: int) -> void:
	_ensure_capacity(player_index + 1)
	.add_stat(stat_hsh, value, player_index)


func remove_stat(stat_hsh: int, value: int, player_index: int) -> void:
	_ensure_capacity(player_index + 1)
	.remove_stat(stat_hsh, value, player_index)


func get_stat(stat_hash: int, player_index: int) -> float:
	if player_index != RunData.DUMMY_PLAYER_INDEX:
		_ensure_capacity(player_index + 1)
	return .get_stat(stat_hash, player_index)

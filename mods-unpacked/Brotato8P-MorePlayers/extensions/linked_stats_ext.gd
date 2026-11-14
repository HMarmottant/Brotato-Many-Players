extends "res://singletons/linked_stats.gd"

const LINKED_CAPACITY = 16


func _enter_tree() -> void:
	_ensure_linked_capacity(LINKED_CAPACITY)


func _ready() -> void:
	_ensure_linked_capacity(LINKED_CAPACITY)


func _ensure_linked_capacity(min_size: int) -> void:
	while player_stats.size() < min_size:
		player_stats.push_back(init_stats())
	while are_player_stats_dirty.size() < min_size:
		are_player_stats_dirty.push_back(false)
	while update_for_player_every_half_sec.size() < min_size:
		update_for_player_every_half_sec.push_back(false)


func reset_player(player_index: int) -> void:
	_ensure_linked_capacity(player_index + 1)
	.reset_player(player_index)

extends "res://global/stats_manager.gd"


func _ensure_stats_manager_queues() -> void:
	var cap: int = max(8, RunData.get_player_count())
	if "_structure_queues" in self and _structure_queues is Array:
		while _structure_queues.size() < cap:
			_structure_queues.push_back({})
	if "_pet_queues" in self and _pet_queues is Array:
		while _pet_queues.size() < cap:
			_pet_queues.push_back({})


func init(p_entity_spawner) -> void:
	_ensure_stats_manager_queues()
	.init(p_entity_spawner)


func _physics_process(delta: float) -> void:
	_ensure_stats_manager_queues()
	._physics_process(delta)

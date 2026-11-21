extends "res://global/stats_manager.gd"


func _ensure_stats_manager_queues() -> void:
	var cap: int = int(max(16, RunData.get_player_count()))
	if "_structure_queues" in self and _structure_queues is Array:
		while _structure_queues.size() < cap:
			_structure_queues.push_back({})
	if "_pet_queues" in self and _pet_queues is Array:
		while _pet_queues.size() < cap:
			_pet_queues.push_back({})


func _purge_freed_queue_entries() -> void:
	if "_player_queue" in self and _player_queue is Dictionary:
		var bad_p := []
		for p in _player_queue.keys():
			if not is_instance_valid(p):
				bad_p.push_back(p)
		for p in bad_p:
			_player_queue.erase(p)

	if "_weapon_queue" in self and _weapon_queue is Dictionary:
		var bad_w := []
		for w in _weapon_queue.keys():
			if not is_instance_valid(w):
				bad_w.push_back(w)
		for w in bad_w:
			_weapon_queue.erase(w)

	if "_structure_queues" in self and _structure_queues is Array:
		for sq in _structure_queues:
			if sq is Dictionary and not sq.empty():
				var bad_s := []
				for s in sq.keys():
					if not is_instance_valid(s):
						bad_s.push_back(s)
				for s in bad_s:
					sq.erase(s)

	if "_pet_queues" in self and _pet_queues is Array:
		for pq in _pet_queues:
			if pq is Dictionary and not pq.empty():
				var bad_pet := []
				for pet in pq.keys():
					if not is_instance_valid(pet):
						bad_pet.push_back(pet)
				for pet in bad_pet:
					pq.erase(pet)


func _enter_tree() -> void:
	_ensure_stats_manager_queues()


func init(p_entity_spawner) -> void:
	_ensure_stats_manager_queues()
	.init(p_entity_spawner)


func reload_stats(player: Player) -> void:
	_ensure_stats_manager_queues()
	if not is_instance_valid(player) or player.dead or _entity_spawner == null:
		return
	.reload_stats(player)


func _physics_process(delta: float) -> void:
	_ensure_stats_manager_queues()
	_purge_freed_queue_entries()
	._physics_process(delta)

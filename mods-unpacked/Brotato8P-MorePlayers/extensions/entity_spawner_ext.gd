extends "res://global/entity_spawner.gd"

const CAPACITY = 16
var _base_additional_enemies_rate := -1.0


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _ensure_spawner_arrays(cap: int) -> void:
	while lootworms.size() < cap:
		lootworms.push_back(null)
	while queues_to_spawn_structures.size() < cap:
		queues_to_spawn_structures.push_back([])
	while queues_to_spawn_pets.size() < cap:
		queues_to_spawn_pets.push_back([])


func _enter_tree() -> void:
	_ensure_spawner_arrays(CAPACITY)


func init(
	zone_min_pos: Vector2,
	zone_max_pos: Vector2,
	current_wave_data: WaveData,
	wave_timer: Timer
) -> void:
	var p_count: int = RunData.get_player_count()
	_ensure_spawner_arrays(max(CAPACITY, p_count))

	if p_count > 4 and current_wave_data != null:
		var mp = _get_mp_service()
		var extra_rate: float = mp.get_enemy_count_per_extra_player() if mp != null else 0.35
		if not current_wave_data.has_meta("mp_base_max_enemies"):
			current_wave_data.set_meta("mp_base_max_enemies", current_wave_data.max_enemies)
		var base_max: int = int(current_wave_data.get_meta("mp_base_max_enemies"))
		var extra_cap: int = int(round(float(base_max) * float(p_count - 4) * (extra_rate * 0.75)))
		current_wave_data.max_enemies = base_max + extra_cap

	.init(zone_min_pos, zone_max_pos, current_wave_data, wave_timer)

	if p_count > 4 and _players.size() == p_count:
		var center := zone_max_pos / 2.0
		var radius := min(260.0, 110.0 + float(p_count - 4) * 12.0)
		for i in range(p_count):
			var angle := (TAU * float(i)) / float(p_count)
			var pos := center + Vector2(cos(angle), sin(angle)) * radius
			if is_instance_valid(_players[i]):
				_players[i].global_position = pos


func on_group_spawn_timing_reached(group_data: WaveGroupData) -> void:
	var p_count: int = RunData.get_player_count()
	if p_count > 4:
		if _base_additional_enemies_rate < 0.0:
			_base_additional_enemies_rate = CoopService.additional_enemies_per_coop_player
		var mp = _get_mp_service()
		var extra_rate: float = mp.get_enemy_count_per_extra_player() if mp != null else 0.35
		var total_coop_factor: float = 3.0 * _base_additional_enemies_rate + float(p_count - 4) * extra_rate
		CoopService.additional_enemies_per_coop_player = total_coop_factor / float(max(1, p_count - 1))
		.on_group_spawn_timing_reached(group_data)
		CoopService.additional_enemies_per_coop_player = _base_additional_enemies_rate
	else:
		.on_group_spawn_timing_reached(group_data)

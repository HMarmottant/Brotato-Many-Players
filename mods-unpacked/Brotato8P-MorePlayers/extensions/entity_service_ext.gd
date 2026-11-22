extends "res://singletons/entity_service.gd"


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func get_final_enemy_damage(from_value: float, percent_modifier: int = 0) -> int:
	var cache_key: int = Keys.enemy_damage_hash
	var had_cache: bool = factor_cache.has(cache_key)
	var res: int = .get_final_enemy_damage(from_value, percent_modifier)
	var p_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	if not had_cache and p_count > 4 and factor_cache.has(cache_key):
		var mp = _get_mp_service()
		var extra_dmg_rate: float = mp.get_enemy_dmg_per_extra_player() if mp != null else 0.08
		var base_rate: float = CoopService.additional_enemy_damage_per_coop_player
		var vanilla_coop: float = max(0.01, 1.0 + float(p_count - 1) * base_rate)
		var custom_coop: float = max(0.01, 1.0 + 3.0 * base_rate + float(p_count - 4) * extra_dmg_rate)
		factor_cache[cache_key] = factor_cache[cache_key] * (custom_coop / vanilla_coop)
		var boost_factor: float = max(0.01, 1.0 + percent_modifier / 100.0)
		res = round(from_value * factor_cache[cache_key] * boost_factor) as int
	return res


func get_final_enemy_health(from_value: int, percent_modifier: int = 0) -> int:
	var cache_key: int = Keys.enemy_health_hash
	var had_cache: bool = factor_cache.has(cache_key)
	var res: int = .get_final_enemy_health(from_value, percent_modifier)
	var p_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	if not had_cache and p_count > 4 and factor_cache.has(cache_key):
		var mp = _get_mp_service()
		var extra_hp_rate: float = mp.get_enemy_hp_per_extra_player() if mp != null else 0.05
		var base_rate: float = CoopService.additional_enemy_health_per_coop_player
		var vanilla_coop: float = max(0.01, 1.0 + float(p_count - 1) * base_rate)
		var custom_coop: float = max(0.01, 1.0 + 3.0 * base_rate + float(p_count - 4) * extra_hp_rate)
		factor_cache[cache_key] = factor_cache[cache_key] * (custom_coop / vanilla_coop)
		var boost_factor: float = max(0.01, 1.0 + percent_modifier / 100.0)
		res = round(from_value * factor_cache[cache_key] * boost_factor) as int
	return res

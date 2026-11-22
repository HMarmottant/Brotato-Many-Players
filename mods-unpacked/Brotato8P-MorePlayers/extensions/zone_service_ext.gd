extends "res://singletons/zone_service.gd"


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func set_current_zone(p_current_zone: ZoneData) -> void:
	if p_current_zone != null:
		if not p_current_zone.has_meta("mp_base_width"):
			p_current_zone.set_meta("mp_base_width", p_current_zone.width)
			p_current_zone.set_meta("mp_base_height", p_current_zone.height)
		var base_w: int = int(p_current_zone.get_meta("mp_base_width"))
		var base_h: int = int(p_current_zone.get_meta("mp_base_height"))
		var p_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
		var scale_factor := 1.0
		if p_count > 4:
			var mp = _get_mp_service()
			var per_extra: float = mp.get_map_scale_per_extra_player() if mp != null else 0.06
			scale_factor = max(1.0, 1.0 + float(p_count - 4) * per_extra)
		p_current_zone.width = int(round(float(base_w) * scale_factor))
		p_current_zone.height = int(round(float(base_h) * scale_factor))
	.set_current_zone(p_current_zone)

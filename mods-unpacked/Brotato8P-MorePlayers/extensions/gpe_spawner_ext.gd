extends "res://global/gpe_spawner.gd"


func _get_authored_hole_scene_size(map_size: float) -> Vector2:
	var base_size := Vector2(2048.0, 1536.0)
	if ZoneService.current_zone != null and ZoneService.current_zone.has_meta("mp_base_width") and ZoneService.current_zone.has_meta("mp_base_height"):
		var bw := float(ZoneService.current_zone.get_meta("mp_base_width")) * float(Utils.TILE_SIZE)
		var bh := float(ZoneService.current_zone.get_meta("mp_base_height")) * float(Utils.TILE_SIZE)
		if bw > 0.0 and bh > 0.0:
			base_size = Vector2(bw, bh)
			var map_size_coef := 1.0 + (map_size / 100.0)
			if map_size_coef > 0.2:
				base_size = Vector2(bw / map_size_coef, bh / map_size_coef)
	if map_size >= 20.0:
		return base_size * 1.33
	elif map_size < 0.0:
		return base_size * 0.67
	return base_size


func spawn_holes_full_scene() -> void:
	var pos := Vector2.ONE
	var map_size := float(RunData.sum_all_player_effects(Keys.map_size_hash))
	var hole_instance: Node2D = null
	if map_size >= 20.0:
		hole_instance = holes_explorer_scene.pick_random().instance()
	elif map_size < 0.0:
		hole_instance = holes_old_scene.pick_random().instance()
	else:
		hole_instance = holes_scene.pick_random().instance()

	if hole_instance == null:
		return

	var authored_size := _get_authored_hole_scene_size(map_size)
	var actual_max: Vector2 = ZoneService.current_zone_max_position
	var scale_vec := Vector2.ONE
	if actual_max.x > 0.0 and actual_max.y > 0.0 and authored_size.x > 0.0 and authored_size.y > 0.0:
		scale_vec = Vector2(actual_max.x / authored_size.x, actual_max.y / authored_size.y)

	var map_center: Vector2 = ZoneService.get_map_center()
	var min_center_clearance := 260.0
	var edge_margin := 140.0
	var min_hole_dist := 220.0
	var placed_positions := []

	hole_instance.global_position = pos
	for child in hole_instance.get_children():
		if child is Node2D:
			var scaled_p := Vector2(child.position.x * scale_vec.x, child.position.y * scale_vec.y)
			if actual_max.x > edge_margin * 2.0 and actual_max.y > edge_margin * 2.0:
				scaled_p.x = clamp(scaled_p.x, edge_margin, actual_max.x - edge_margin)
				scaled_p.y = clamp(scaled_p.y, edge_margin, actual_max.y - edge_margin)
			var world_p := pos + scaled_p
			var to_center := world_p - map_center
			if to_center.length() < min_center_clearance:
				if to_center.length_squared() < 1.0:
					to_center = Vector2(1.0, 0.0)
				world_p = map_center + to_center.normalized() * min_center_clearance
				scaled_p = world_p - pos
			child.position = scaled_p
			placed_positions.push_back(world_p)

	_gpe_container.add_child(hole_instance)

	var area_scale: float = scale_vec.x * scale_vec.y
	if area_scale > 1.15 and placed_positions.size() > 0:
		var extra_count: int = int(clamp(round(float(placed_positions.size()) * (area_scale - 1.0)), 0.0, 120.0))
		for _i in range(extra_count):
			var best_pos := Vector2.ZERO
			var found := false
			for _try in range(60):
				var cand := Vector2(
					rand_range(edge_margin, max(edge_margin + 1.0, actual_max.x - edge_margin)),
					rand_range(edge_margin, max(edge_margin + 1.0, actual_max.y - edge_margin))
				)
				if cand.distance_to(map_center) < min_center_clearance + 40.0:
					continue
				var ok := true
				for existing_p in placed_positions:
					if cand.distance_squared_to(existing_p) < min_hole_dist * min_hole_dist:
						ok = false
						break
				if ok:
					best_pos = cand
					found = true
					break
			if found:
				placed_positions.push_back(best_pos)
				spawn_single_hole_at_position(best_pos)


func spawn_holes() -> Array:
	var actual_max: Vector2 = ZoneService.current_zone_max_position
	var area_scale := 1.0
	if actual_max.x > 2048.0 and actual_max.y > 1536.0:
		area_scale = max(1.0, (actual_max.x / 2048.0) * (actual_max.y / 1536.0))
	var target_count := int(clamp(round(10.0 * area_scale), 10.0, 90.0))
	var map_center: Vector2 = ZoneService.get_map_center()
	var min_center_clearance := 260.0

	var temp_hole = hole.instance()
	var radius: float = temp_hole.get_node("CollisionShape2D").shape.radius * 1.3
	temp_hole.queue_free()

	var result := []
	for _i in range(target_count):
		var valid_pos := false
		var pos := Vector2.ZERO
		var tries := 0
		while not valid_pos and tries < 60:
			tries += 1
			pos = ZoneService.get_rand_pos()
			if pos.distance_to(map_center) < min_center_clearance:
				continue
			valid_pos = true
			for existing in result:
				var min_dist: float = radius + existing.radius
				if pos.distance_squared_to(existing.center) < min_dist * min_dist:
					valid_pos = false
					break
		var hole_instance = hole.instance()
		hole_instance.global_position = pos
		result.append({
			"center": pos,
			"radius": radius
		})
		_gpe_container.add_child(hole_instance)
	return result

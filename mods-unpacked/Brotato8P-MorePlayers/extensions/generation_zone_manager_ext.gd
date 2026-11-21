extends "res://singletons/generation_zone_manager.gd"


func _generate_all_structures() -> void:
	._generate_all_structures()
	var parent_node = get_parent()
	if parent_node == null:
		return
	var max_pos: Vector2 = ZoneService.current_zone_max_position
	if max_pos.x <= 0.0 or max_pos.y <= 0.0:
		return
	var map_center: Vector2 = ZoneService.get_map_center()
	for child in parent_node.get_children():
		if child is CPUParticles2D and child.emission_shape == CPUParticles2D.EMISSION_SHAPE_RECTANGLE:
			child.position = map_center
			child.emission_rect_extents = max_pos * 0.5


func _generate_random(structure: RandomGenerationParent) -> void:
	var zone_rect: Rect2 = ZoneService.get_current_zone_rect()
	if zone_rect.size.x <= 2048.0 and zone_rect.size.y <= 1536.0:
		._generate_random(structure)
		return

	var grid_x: float = max(1.0, structure.grid_generation.x)
	var grid_y: float = max(1.0, structure.grid_generation.y)
	var max_x: float = zone_rect.size.x + (grid_x if structure.can_ride_border else 0.0)
	var max_y: float = zone_rect.size.y + (grid_y if structure.can_ride_border else 0.0)

	var positions := []
	var y := 0.0
	while y <= max_y:
		var x := 0.0
		while x <= max_x:
			positions.push_back(Vector2(x, y))
			x += grid_x
		y += grid_y

	var cell_quantity: int = positions.size()
	var filled_count: int = int(clamp(round(float(cell_quantity) * structure.density), 0.0, float(cell_quantity)))
	if not structure.spawn_on_ground or grid_x < 100.0:
		filled_count = int(min(filled_count, 280))
	var cell_map := []
	cell_map.resize(filled_count)
	cell_map.fill(true)
	var cell_map_empty := []
	cell_map_empty.resize(cell_quantity - filled_count)
	cell_map_empty.fill(false)
	cell_map.append_array(cell_map_empty)
	cell_map.shuffle()

	var container: Node = get_parent()._tile_map if structure.spawn_on_ground else get_parent()._entities_container
	var generated := []
	for i in range(cell_quantity):
		if cell_map[i]:
			var pos: Vector2 = positions[i]
			var structure_generated = structure._generate_element()
			container.add_child(structure_generated)
			structure_generated.global_position = pos + Vector2(
				rand_range(-structure.random_offset.x, structure.random_offset.x),
				rand_range(-structure.random_offset.y, structure.random_offset.y)
			)
			generated.append(structure_generated)

	if structure.spawn_on_ground:
		_group_by_texture(container, generated)

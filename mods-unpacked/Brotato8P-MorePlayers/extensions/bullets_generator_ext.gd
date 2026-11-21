extends "res://projectiles/bullet_hells/bullets_generator.gd"


func _ready() -> void:
	call_deferred("_b8p_fix_negative_axis_duplications")


func _b8p_fix_negative_axis_duplications() -> void:
	if not is_inside_tree():
		return
	yield(get_tree(), "idle_frame")
	if not is_inside_tree() or not is_active:
		return

	var rect: Rect2 = ZoneService.get_current_zone_rect()
	var target_duplications: int = duplications

	if duplication_constant_along == 1 and duplication_offset_position.x < 0:
		var span_x: float = max(0.0, global_position.x - rect.position.x)
		target_duplications = int(span_x / abs(duplication_offset_position.x)) + 1
	elif duplication_constant_along == 2 and duplication_offset_position.y < 0:
		var span_y: float = max(0.0, global_position.y - rect.position.y)
		target_duplications = int(span_y / abs(duplication_offset_position.y)) + 1
	else:
		return

	var current_children := get_child_count()
	if target_duplications > current_children:
		duplications = target_duplications
		for _i in range(current_children, target_duplications):
			var spawner = BulletSpawner.new()
			add_child(spawner)

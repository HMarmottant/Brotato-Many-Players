extends "res://zones/generation_elements/sprite_destructible.gd"


func _on_Area2D_body_entered(_body) -> void:
	if destroyed:
		return
	destroyed = true
	if is_instance_valid(area2d):
		area2d.set_deferred("monitoring", false)
		area2d.set_deferred("monitorable", false)
	call_deferred("destroy_sprite")


func destroy_sprite() -> void:
	destroyed = true
	if basic_sprites != null and "all_sprites" in basic_sprites:
		var texture_index: int = basic_sprites.all_sprites.find(texture)
		if texture_index >= 0 and texture_index < all_sprites_destroyed.size():
			texture = all_sprites_destroyed[texture_index]
	z_index = -1
	if is_instance_valid(area2d):
		area2d.set_deferred("monitoring", false)
		area2d.set_deferred("monitorable", false)
		area2d.queue_free()

extends "res://ui/menus/run/difficulty_selection/difficulty_selection.gd"


func _ready() -> void:
	var tree = get_tree()
	if tree != null and tree.get_root() != null:
		var mp = tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")
		if mp != null:
			mp.controlled_virtual_player_index = -1
			mp._sync_controlled_player_devices()
			mp.call_deferred("_sync_controlled_player_devices")


func _input(event: InputEvent) -> void:
	if not RunData.is_coop_run:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F9:
		if not difficulty_selected and _inventory1 != null and _inventory1.get_child_count() > 0:
			var focused = _latest_focused_element[0]
			if focused == null:
				focused = _inventory1.get_child(0)
			if focused is InventoryElement:
				_on_element_pressed(focused, 0)
				get_tree().set_input_as_handled()

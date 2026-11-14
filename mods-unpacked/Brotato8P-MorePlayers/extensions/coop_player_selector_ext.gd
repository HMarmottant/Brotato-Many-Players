extends "res://ui/menus/ingame/coop_player_selector.gd"

const CAPACITY = 16


func _enter_tree() -> void:
	var headings = get_node_or_null("MarginContainer/HBoxContainer/Headings")
	if headings == null:
		return
	var label4 = headings.get_node_or_null("CoopPlayerLabel4")
	if label4 == null:
		return

	for i in range(5, CAPACITY + 1):
		var new_name = "CoopPlayerLabel%d" % i
		if headings.get_node_or_null(new_name) != null:
			continue
		var clone = label4.duplicate()
		clone.name = new_name
		if "player_index" in clone:
			clone.player_index = i - 1
		headings.add_child(clone)

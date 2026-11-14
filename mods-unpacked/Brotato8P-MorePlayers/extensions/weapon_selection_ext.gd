extends "res://ui/menus/run/weapon_selection.gd"

const WEAPON_SEL_CAPACITY = 16

var _extra_locked_panels := []


func _enter_tree() -> void:
	var mp = _get_mp_service()
	if mp == null:
		return

	var locked4 = get_node_or_null("%LockedPanel4")
	_extra_locked_panels.clear()
	for i in range(5, WEAPON_SEL_CAPACITY + 1):
		if locked4 != null:
			var l_clone = mp.clone_indexed_control(self, locked4, "LockedPanel", i, true)
			if l_clone != null:
				l_clone.visible = false
				_extra_locked_panels.push_back(l_clone)


func _get_locked_panels() -> Array:
	var ret := [_locked_panel1, _locked_panel2, _locked_panel3, _locked_panel4]
	for l in _extra_locked_panels:
		if is_instance_valid(l):
			ret.push_back(l)
	return ret


func _ready() -> void:
	var p_count: int = RunData.get_player_count()
	if p_count > 4:
		var inventories = _get_inventories()
		var cols: int = int(max(2 if p_count <= 8 else 1, int(16 / max(1, p_count))))
		for inventory in inventories:
			if inventory != null:
				inventory.columns = cols
				inventory.queue_set_focus_neighbours()
		_apply_compact_weapon_selection_layout(p_count)


func _apply_compact_weapon_selection_layout(p_count: int) -> void:
	var slot_w: float = max(96.0, floor((1820.0 - float(p_count - 1) * 4.0) / float(p_count)))
	var panels := _get_panels()
	var inv_containers := _get_inventory_containers()
	var locked_panels := _get_locked_panels()

	if panels.size() > 0 and panels[0] != null and panels[0].get_parent() is HBoxContainer:
		panels[0].get_parent().add_constant_override("separation", 4)
	if inv_containers.size() > 0 and inv_containers[0] != null and inv_containers[0].get_parent() is HBoxContainer:
		inv_containers[0].get_parent().add_constant_override("separation", 4)

	for i in range(p_count):
		if i < panels.size() and panels[i] != null:
			var panel = panels[i]
			panel.rect_min_size.x = slot_w
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i < inv_containers.size() and inv_containers[i] != null:
			var ic = inv_containers[i]
			ic.rect_min_size.x = slot_w
			ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i < locked_panels.size() and locked_panels[i] != null:
			locked_panels[i].rect_min_size.x = slot_w


func _input(event: InputEvent) -> void:
	if not RunData.is_coop_run:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F9:
		_auto_select_remaining_weapons()
		get_tree().set_input_as_handled()


func _auto_select_remaining_weapons() -> void:
	var p_count: int = RunData.get_player_count()
	var panels := _get_panels()
	for player_index in range(p_count):
		if _has_player_selected[player_index]:
			continue
		var available_elements := []
		for el in displayed_elements[player_index]:
			if not el.is_locked and _get_item_disabled_update(el) == null:
				available_elements.push_back(el)
		if available_elements.empty():
			_set_selected_element(player_index)
			continue
		var required_picks: int = _get_required_pick_count(player_index)
		while _player_weapons[player_index].size() < required_picks:
			var picked = Utils.get_rand_element(available_elements)
			_player_weapons[player_index].push_back(picked)
			_picked_elements[player_index].push_back(null)
			if player_index < panels.size() and panels[player_index] != null:
				panels[player_index].visible = true
				panels[player_index].set_data(picked, player_index)
		_set_selected_element(player_index)

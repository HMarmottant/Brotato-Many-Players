extends "res://ui/menus/run/base_selection.gd"

const CAPACITY = 16

var _extra_panels := []
var _extra_inventories := []
var _saved_last_elt_selected := []
var _in_base_ready := false


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _ensure_selection_arrays(cap: int) -> void:
	while displayed_elements.size() < cap:
		displayed_elements.push_back([])
	while _has_player_selected.size() < cap:
		_has_player_selected.push_back(false)
	while _displayed_panel_data_element.size() < cap:
		_displayed_panel_data_element.push_back(null)
	while _latest_focused_element.size() < cap:
		_latest_focused_element.push_back(null)


func _enter_tree() -> void:
	_in_base_ready = true
	_ensure_selection_arrays(CAPACITY)
	if not enable_coop_panels:
		return

	var mp = _get_mp_service()
	if mp == null:
		return

	var panel4 = get_node_or_null("%Panel4")
	var inv4 = get_node_or_null("%Inventory4")
	var fe4 = get_node_or_null("FocusEmulator4")

	_extra_panels.clear()
	_extra_inventories.clear()

	var real_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var clone_limit: int = CoopService.get_max_players() if (get_script() != null and self.has_method("_update_character_selection_player_count_ui")) else real_count
	for i in range(5, min(CAPACITY, clone_limit) + 1):
		if panel4 != null:
			var p_clone = mp.clone_indexed_control(self, panel4, "Panel", i, true)
			if p_clone != null:
				_extra_panels.push_back(p_clone)
		if inv4 != null:
			var inv_clone = mp.clone_indexed_control(self, inv4, "Inventory", i, true)
			if inv_clone != null:
				_extra_inventories.push_back(inv_clone)
		if fe4 != null:
			mp.clone_focus_emulator(self, fe4, i)


func _ready() -> void:
	_in_base_ready = false
	RunData._clamp_player_count_to_4 = false

	var real_count: int = RunData.get_player_count()
	_ensure_selection_arrays(max(CAPACITY, real_count))

	if real_count > 4:
		var inventories = _get_inventories()
		for player_index in range(4, real_count):
			var did_focus := false
			if player_index < _saved_last_elt_selected.size() and _saved_last_elt_selected[player_index] != null:
				var last_elt = _saved_last_elt_selected[player_index]
				var element: InventoryElement = _find_inventory_element_by_id(last_elt.my_id_hash, player_index)
				if element != null:
					Utils.call_deferred("focus_player_control", element, player_index)
					did_focus = true
			if not did_focus and inventories.size() > 0:
				var inventory = inventories[player_index % inventories.size()]
				if inventory.get_child_count() > 0:
					var element = inventory.get_child(0)
					Utils.call_deferred("focus_player_control", element, player_index)
	_saved_last_elt_selected.clear()


func _set_base_ui_player_count(count: int, is_coop_run: bool, initialize: bool = false) -> void:
	_ensure_selection_arrays(max(CAPACITY, count))
	if count == 0 or not is_coop_run:
		var panels := _get_panels()
		for player_index in range(4, panels.size()):
			_clear_selected_element(player_index)

	._set_base_ui_player_count(count, is_coop_run, initialize)

	if initialize and _in_base_ready:
		_saved_last_elt_selected = Utils.last_elt_selected.duplicate()
		RunData._clamp_player_count_to_4 = true


func _get_panels() -> Array:
	var panels := [_panel1, _panel2, _panel3, _panel4]
	for p in _extra_panels:
		if is_instance_valid(p):
			panels.push_back(p)
	return panels


func _get_inventory_containers() -> Array:
	var containers := ._get_inventory_containers()
	if containers.size() >= 4:
		for inv in _extra_inventories:
			if is_instance_valid(inv):
				containers.push_back(inv)
	return containers

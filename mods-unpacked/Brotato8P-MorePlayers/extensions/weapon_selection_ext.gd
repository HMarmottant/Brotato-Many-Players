extends "res://ui/menus/run/weapon_selection.gd"

const WEAPON_SEL_CAPACITY = 16

var _extra_locked_panels := []
var _weapon_batch_start := 0
var _initial_inv_vis := []
var _initial_locked_vis := []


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
	_weapon_batch_start = 0
	var inv_containers := _get_inventory_containers()
	var locked_panels := _get_locked_panels()
	_initial_inv_vis.clear()
	_initial_locked_vis.clear()
	for i in range(p_count):
		_initial_inv_vis.push_back(inv_containers[i].visible if i < inv_containers.size() and inv_containers[i] != null else false)
		_initial_locked_vis.push_back(locked_panels[i].visible if i < locked_panels.size() and locked_panels[i] != null else false)
	if p_count > 4:
		_apply_compact_weapon_selection_layout(p_count)


func _process(_delta: float) -> void:
	if not RunData.is_coop_run:
		return
	var p_count: int = RunData.get_player_count()
	if p_count > 4:
		_fit_all_weapon_hboxes()
	if p_count <= 8:
		return
	var batch_end: int = int(min(p_count, _weapon_batch_start + 8))
	if batch_end >= p_count:
		return
	for i in range(_weapon_batch_start, batch_end):
		if i >= _has_player_selected.size() or not _has_player_selected[i]:
			return
	_weapon_batch_start += 8
	_apply_compact_weapon_selection_layout(p_count)


func get_active_batch_players() -> Array:
	var p_count: int = RunData.get_player_count()
	var batch_end: int = int(min(p_count, _weapon_batch_start + 8)) if p_count > 8 else p_count
	var ret := []
	for i in range(_weapon_batch_start, batch_end):
		ret.push_back(i)
	return ret


func _apply_compact_weapon_selection_layout(p_count: int) -> void:
	var batch_end: int = int(min(p_count, _weapon_batch_start + 8)) if p_count > 8 else p_count
	var visible_count: int = int(max(1, batch_end - _weapon_batch_start))
	var inventories = _get_inventories()
	var cols: int = int(clamp(int(16 / visible_count), 2, 8))
	for inventory in inventories:
		if inventory != null:
			inventory.columns = cols
			inventory.queue_set_focus_neighbours()

	var slot_w: float = max(96.0, floor((1820.0 - float(visible_count - 1) * 4.0) / float(visible_count)))
	var panels := _get_panels()
	var inv_containers := _get_inventory_containers()
	var locked_panels := _get_locked_panels()

	if panels.size() > 0 and panels[0] != null and panels[0].get_parent() is HBoxContainer:
		panels[0].get_parent().add_constant_override("separation", 4)
	if inv_containers.size() > 0 and inv_containers[0] != null and inv_containers[0].get_parent() is HBoxContainer:
		inv_containers[0].get_parent().add_constant_override("separation", 4)
	if locked_panels.size() > 0 and locked_panels[0] != null and locked_panels[0].get_parent() is HBoxContainer:
		locked_panels[0].get_parent().add_constant_override("separation", 4)

	var active_indices := []
	for i in range(p_count):
		var in_batch: bool = (i >= _weapon_batch_start and i < batch_end) if p_count > 8 else true
		if in_batch:
			active_indices.push_back(i)
		if i < panels.size() and panels[i] != null:
			var panel = panels[i]
			panel.visible = in_batch
			panel.rect_min_size.x = slot_w
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i < inv_containers.size() and inv_containers[i] != null:
			var ic = inv_containers[i]
			ic.visible = in_batch and (_initial_inv_vis[i] if i < _initial_inv_vis.size() else true) and (i >= _has_player_selected.size() or not _has_player_selected[i])
			ic.rect_min_size.x = slot_w
			ic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i < locked_panels.size() and locked_panels[i] != null:
			locked_panels[i].visible = in_batch and (_initial_locked_vis[i] if i < _initial_locked_vis.size() else false)
			locked_panels[i].rect_min_size.x = slot_w
		if in_batch and i < inventories.size() and inventories[i] != null and inventories[i].get_child_count() > 0:
			var fc = Utils.get_player_focused_control(self, i)
			if fc == null or not is_instance_valid(fc) or not fc.is_visible_in_tree():
				Utils.focus_player_control(inventories[i].get_child(0), i)

	_fit_all_weapon_hboxes()
	call_deferred("_fit_all_weapon_hboxes")

	var mp = _get_mp_service()
	if mp != null:
		mp.set_focus_emulators_active_set(self, active_indices)
		mp.ensure_controlled_player_in_eligible()
		mp.call_deferred("ensure_controlled_player_in_eligible")


func _fit_all_weapon_hboxes() -> void:
	var panels := _get_panels()
	var inv_containers := _get_inventory_containers()
	var locked_panels := _get_locked_panels()
	if panels.size() > 0 and panels[0] != null and panels[0].get_parent() is Control:
		_fit_and_center_hbox(panels[0].get_parent(), 1860.0)
	if inv_containers.size() > 0 and inv_containers[0] != null and inv_containers[0].get_parent() is Control:
		_fit_and_center_hbox(inv_containers[0].get_parent(), 1860.0)
	if locked_panels.size() > 0 and locked_panels[0] != null and locked_panels[0].get_parent() is Control:
		_fit_and_center_hbox(locked_panels[0].get_parent(), 1860.0)


func _fit_and_center_hbox(hbox: Control, avail_w: float) -> void:
	if hbox == null or not is_instance_valid(hbox):
		return
	var parent = hbox.get_parent()
	if parent == null:
		return
	var wrapper: Control = null
	if parent.name.begins_with("MPWeaponCenterWrapper"):
		wrapper = parent
	else:
		wrapper = Control.new()
		wrapper.name = "MPWeaponCenterWrapper_" + hbox.name
		wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrapper.size_flags_vertical = hbox.size_flags_vertical
		var idx := hbox.get_index()
		parent.remove_child(hbox)
		parent.add_child(wrapper)
		parent.move_child(wrapper, idx)
		wrapper.add_child(hbox)
	if hbox is HBoxContainer:
		if not hbox.is_connected("sort_children", self, "_fit_all_weapon_hboxes"):
			hbox.connect("sort_children", self, "_fit_all_weapon_hboxes")
		if hbox.alignment != BoxContainer.ALIGN_CENTER:
			hbox.alignment = BoxContainer.ALIGN_CENTER
	var nat_size: Vector2 = hbox.get_combined_minimum_size()
	var content_w := 0.0
	var vis_n := 0
	var sep: float = float(hbox.get_constant("separation")) if hbox is HBoxContainer else 0.0
	for ch in hbox.get_children():
		if ch is Control and ch.visible:
			content_w += max(ch.get_combined_minimum_size().x, ch.rect_size.x)
			vis_n += 1
	if vis_n > 1:
		content_w += sep * float(vis_n - 1)
	var est_w: float = float(vis_n) * 350.0 + sep * float(max(0, vis_n - 1))
	var used_w: float = max(max(nat_size.x, content_w), est_w if vis_n > 4 else 0.0)
	var nat_h: float = max(120.0, nat_size.y)
	var s: float = min(1.0, avail_w / max(1.0, used_w))
	if abs(wrapper.rect_min_size.x - avail_w) > 1.0 or abs(wrapper.rect_min_size.y - nat_h * s) > 1.0:
		wrapper.rect_min_size = Vector2(avail_w, nat_h * s)
	if abs(hbox.rect_scale.x - s) > 0.002:
		hbox.rect_scale = Vector2(s, s)
	var logical_w: float = max(avail_w, used_w)
	if abs(hbox.rect_size.x - logical_w) > 1.0 or abs(hbox.rect_size.y - nat_h) > 1.0:
		hbox.rect_size = Vector2(logical_w, nat_h)
	var drawn_w: float = logical_w * s
	var target_pos := Vector2((avail_w - drawn_w) * 0.5, 0.0)
	if hbox.rect_position.distance_to(target_pos) > 1.0:
		hbox.rect_position = target_pos


func _input(event: InputEvent) -> void:
	if not RunData.is_coop_run:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F9:
		_auto_select_remaining_weapons()
		get_tree().set_input_as_handled()


func _auto_select_remaining_players() -> void:
	_auto_select_remaining_weapons()


func _auto_select_remaining_weapons(limit_count: int = -1) -> void:
	var p_count: int = RunData.get_player_count()
	var end_idx: int = p_count if limit_count < 0 else int(min(p_count, limit_count))
	var panels := _get_panels()
	var default_pref := [
		"weapon_slingshot", "weapon_smg", "weapon_stick", "weapon_spear",
		"weapon_double_barrel_shotgun", "weapon_medical_gun", "weapon_shredder",
		"weapon_revolver", "weapon_chopper", "weapon_lightning_shiv", "weapon_cacti_club"
	]
	for player_index in range(end_idx):
		if _has_player_selected[player_index]:
			continue
		var ch = RunData.get_player_character(player_index)
		var cid: String = str(ch.my_id) if (ch != null and "my_id" in ch) else ""
		var preferred: Array = default_pref
		if cid in ["character_engineer", "character_builder", "character_old", "character_explorer", "character_streamer"]:
			preferred = ["weapon_wrench", "weapon_screwdriver"]
		elif cid == "character_ghost":
			preferred = ["weapon_ghost_flint", "weapon_ghost_axe", "weapon_ghost_scepter"]
		elif cid in ["character_wildling", "character_baby", "character_brawler", "character_loud", "character_crazy"]:
			preferred = ["weapon_stick", "weapon_spear", "weapon_slingshot", "weapon_chopper"]
		elif cid == "character_masochist":
			preferred = ["weapon_scissors", "weapon_medical_gun", "weapon_chopper", "weapon_stick"]
		elif cid in ["character_ranger", "character_hunter", "character_soldier", "character_cyborg", "character_renegade", "character_poacher", "character_saver"]:
			preferred = ["weapon_slingshot", "weapon_smg", "weapon_double_barrel_shotgun", "weapon_spear", "weapon_stick"]
		var available_elements := []
		var strong_elements := []
		for el in displayed_elements[player_index]:
			if not el.is_locked and _get_item_disabled_update(el) == null:
				available_elements.push_back(el)
				var wid: String = str(el.my_id) if "my_id" in el else ""
				for pref in preferred:
					if wid.begins_with(pref):
						strong_elements.push_back(el)
						break
		if available_elements.empty():
			_set_selected_element(player_index)
			continue
		var pool: Array = strong_elements if not strong_elements.empty() else available_elements
		var required_picks: int = _get_required_pick_count(player_index)
		while _player_weapons[player_index].size() < required_picks:
			var picked = Utils.get_rand_element(pool)
			_player_weapons[player_index].push_back(picked)
			_picked_elements[player_index].push_back(null)
			if player_index < panels.size() and panels[player_index] != null:
				panels[player_index].visible = true
				panels[player_index].set_data(picked, player_index)
		_set_selected_element(player_index)

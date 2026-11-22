extends "res://ui/menus/shop/coop_shop.gd"

const COOP_SHOP_CAPACITY = 16
const TWO_ROW_MIN_PLAYERS = 7

var _extra_player_containers := []
var _extra_stat_popups := []
var _shop_row2_hbox: HBoxContainer = null
var _last_shop_focus_sig := ""


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _enter_tree() -> void:
	var mp = _get_mp_service()
	if mp == null:
		return

	var c4 = get_node_or_null("%CoopShopPlayerContainer4")
	var sp4 = get_node_or_null("%StatPopup4")
	var fe4 = get_node_or_null("FocusEmulator4")

	_extra_player_containers.clear()
	_extra_stat_popups.clear()
	_shop_row2_hbox = null

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var row1_count: int = int(ceil(float(player_count) / 2.0)) if player_count >= TWO_ROW_MIN_PLAYERS else player_count
	if player_count >= TWO_ROW_MIN_PLAYERS and c4 != null and c4.get_parent() != null and c4.get_parent().get_parent() != null:
		var row1_hbox = c4.get_parent()
		var content_node = row1_hbox.get_parent()
		_shop_row2_hbox = HBoxContainer.new()
		_shop_row2_hbox.name = "HBoxContainerRow2"
		_shop_row2_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_node.add_child(_shop_row2_hbox)
		content_node.move_child(_shop_row2_hbox, row1_hbox.get_index() + 1)

	for i in range(5, min(COOP_SHOP_CAPACITY, player_count) + 1):
		if c4 != null:
			var dest_parent: Node = _shop_row2_hbox if (_shop_row2_hbox != null and i > row1_count) else null
			var c_clone = mp.clone_indexed_control(self, c4, "CoopShopPlayerContainer", i, true, dest_parent)
			if c_clone != null:
				c_clone.visible = (i - 1) < player_count
				_extra_player_containers.push_back(c_clone)
		if sp4 != null:
			var sp_clone = mp.clone_indexed_control(self, sp4, "StatPopup", i, true)
			if sp_clone != null:
				_extra_stat_popups.push_back(sp_clone)
		if fe4 != null:
			var fe_clone = mp.clone_focus_emulator(self, fe4, i)
			if fe_clone != null and _shop_row2_hbox != null and i > row1_count and "focus_base_data" in fe_clone and fe_clone.focus_base_data != null:
				for base_res in fe_clone.focus_base_data:
					if base_res != null and "path" in base_res:
						var p_str := str(base_res.path)
						if "HBoxContainer2" in p_str:
							base_res.path = NodePath(p_str.replace("HBoxContainer2", "HBoxContainerRow2"))


func _ready() -> void:
	var player_count: int = RunData.get_player_count()
	var total_containers: int = 4 + _extra_player_containers.size()
	for i in range(4, total_containers):
		var c = _get_coop_player_container(i)
		if c != null:
			c.visible = i < player_count
			_set_player_index_recursive(c, i)
			if "shop_items_container" in c and c.shop_items_container != null:
				if c.shop_items_container.has_signal("mouse_hovered_category") and not c.shop_items_container.is_connected("mouse_hovered_category", self, "on_mouse_hovered_category"):
					c.shop_items_container.connect("mouse_hovered_category", self, "on_mouse_hovered_category")
				if c.shop_items_container.has_signal("mouse_exited_category") and not c.shop_items_container.is_connected("mouse_exited_category", self, "on_mouse_exited_category"):
					c.shop_items_container.connect("mouse_exited_category", self, "on_mouse_exited_category")

	for i in range(4, player_count):
		if Utils.get_player_focused_control(self, i) == null:
			Utils.focus_player_control(_get_default_focus_control(i), i)

	if player_count > 4:
		call_deferred("_apply_coop_shop_layout", player_count)
	else:
		var mp = _get_mp_service()
		if mp != null:
			mp.call_deferred("ensure_controlled_player_in_eligible")


func get_active_batch_players() -> Array:
	var player_count: int = RunData.get_player_count()
	var ret := []
	for i in range(player_count):
		ret.push_back(i)
	return ret


func _apply_coop_shop_layout(player_count: int) -> void:
	if _player_container1 == null:
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return

	var mp = _get_mp_service()
	var prev_sync := false
	if mp != null:
		prev_sync = mp.is_syncing_virtual_devices
		mp.is_syncing_virtual_devices = true

	var active_indices := []
	for i in range(player_count):
		var c_node: Control = _get_coop_player_container(i)
		if c_node != null:
			active_indices.push_back(i)
			c_node.visible = true
			var fc = Utils.get_player_focused_control(self, i)
			if fc == null or not is_instance_valid(fc) or not fc.is_visible_in_tree():
				Utils.call_deferred("focus_player_control", _get_default_focus_control(i), i)

	_fit_shop_hbox()
	call_deferred("_fit_shop_hbox")
	_wire_coop_shop_focus_neighbours(player_count)
	call_deferred("_wire_coop_shop_focus_neighbours", player_count)

	if mp != null:
		mp.set_focus_emulators_active_set(self, active_indices)
		mp.ensure_controlled_player_in_eligible()
		mp.call_deferred("ensure_controlled_player_in_eligible")
		mp.is_syncing_virtual_devices = prev_sync


func _process(_delta: float) -> void:
	var player_count: int = RunData.get_player_count()
	if player_count <= 4:
		return
	var sig := ""
	for i in range(player_count):
		var c = _get_coop_player_container(i)
		if c == null or not ("shop_items_container" in c) or c.shop_items_container == null:
			continue
		for si in c.shop_items_container._shop_items:
			if is_instance_valid(si) and si.visible and ("active" in si and si.active):
				sig += "1"
			else:
				sig += "0"
	if sig != _last_shop_focus_sig:
		_last_shop_focus_sig = sig
		_wire_coop_shop_focus_neighbours(player_count)


func _wire_coop_shop_focus_neighbours(player_count: int) -> void:
	for i in range(player_count):
		var c = _get_coop_player_container(i)
		if c == null or not ("shop_items_container" in c) or c.shop_items_container == null:
			continue
		var active_btns := []
		for si in c.shop_items_container._shop_items:
			if not is_instance_valid(si) or not si.visible:
				continue
			if "active" in si and not si.active:
				continue
			var btn = si._button if "_button" in si else si.get_node_or_null("%BuyButton")
			if btn is Control and btn.visible and btn.focus_mode != Control.FOCUS_NONE:
				active_btns.push_back(btn)
		if active_btns.empty():
			continue
		for j in range(active_btns.size()):
			var cur: Control = active_btns[j]
			if j > 0:
				var prev_b: Control = active_btns[j - 1]
				cur.focus_neighbour_top = cur.get_path_to(prev_b)
			if j + 1 < active_btns.size():
				var next_b: Control = active_btns[j + 1]
				cur.focus_neighbour_bottom = cur.get_path_to(next_b)

		var last_btn: Control = active_btns[active_btns.size() - 1]
		var first_below: Control = null
		var top_row_below := []
		if "player_gear_container" in c and c.player_gear_container != null:
			var pgc = c.player_gear_container
			var inv_list := []
			if "weapons_container" in pgc and pgc.weapons_container != null and pgc.weapons_container.visible:
				inv_list.push_back(pgc.weapons_container)
			if "items_container" in pgc and pgc.items_container != null and pgc.items_container.visible:
				inv_list.push_back(pgc.items_container)
			for ic in inv_list:
				var grid = ic.get_node_or_null("%Elements") if ic.has_node("%Elements") else ic.find_node("Elements", true, false)
				if grid != null and grid.get_child_count() > 0:
					var cols: int = grid.columns if ("columns" in grid and grid.columns > 0) else 6
					for k in range(min(cols, grid.get_child_count())):
						var el = grid.get_child(k)
						if el is Control and el.visible and el.focus_mode != Control.FOCUS_NONE:
							if first_below == null:
								first_below = el
							top_row_below.push_back(el)
					if first_below != null:
						break
		if first_below == null and "reroll_button" in c and c.reroll_button is Control and c.reroll_button.visible:
			first_below = c.reroll_button
			top_row_below.push_back(c.reroll_button)
		if first_below != null:
			last_btn.focus_neighbour_bottom = last_btn.get_path_to(first_below)
			for el_b in top_row_below:
				el_b.focus_neighbour_top = el_b.get_path_to(last_btn)


func _measure_row_width(hbox: Node, sep: int) -> float:
	var content_w := 0.0
	var vis_n := 0
	for ch in hbox.get_children():
		if ch is Control and ch.visible:
			content_w += max(ch.get_combined_minimum_size().x, ch.rect_size.x)
			vis_n += 1
	if vis_n > 1:
		content_w += float(sep) * float(vis_n - 1)
	var est_w: float = float(vis_n) * 536.0 + float(max(0, vis_n - 1)) * float(sep)
	return max(max(hbox.get_combined_minimum_size().x, content_w), est_w if vis_n > 4 else 0.0)


func _fit_shop_hbox() -> void:
	if _player_container1 == null or not is_instance_valid(_player_container1):
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return
	var player_count: int = RunData.get_player_count()
	var sep := 16

	if _shop_row2_hbox != null and is_instance_valid(_shop_row2_hbox) and player_count >= TWO_ROW_MIN_PLAYERS:
		sep = 8
		if hbox is HBoxContainer:
			hbox.add_constant_override("separation", sep)
			hbox.alignment = BoxContainer.ALIGN_CENTER
		_shop_row2_hbox.add_constant_override("separation", sep)
		_shop_row2_hbox.alignment = BoxContainer.ALIGN_CENTER

		var w1: float = _measure_row_width(hbox, sep)
		var w2: float = _measure_row_width(_shop_row2_hbox, sep)
		var max_w: float = max(w1, w2)
		var row_h := 1080.0
		var row_sep := 180.0
		var total_h: float = row_h * 2.0 + row_sep
		var scale_xy: float = clamp(min(1880.0 / max(1.0, max_w), 1040.0 / total_h), 0.30, 1.0)
		var top_y: float = (1080.0 - total_h * scale_xy) * 0.5

		hbox.rect_scale = Vector2(scale_xy, scale_xy)
		hbox.rect_size = Vector2(w1, row_h)
		hbox.rect_position = Vector2((1920.0 - w1 * scale_xy) * 0.5, top_y)

		_shop_row2_hbox.rect_scale = Vector2(scale_xy, scale_xy)
		_shop_row2_hbox.rect_size = Vector2(w2, row_h)
		_shop_row2_hbox.rect_position = Vector2((1920.0 - w2 * scale_xy) * 0.5, top_y + (row_h + row_sep) * scale_xy)
		return

	var visible_count := 0
	for i in range(player_count):
		var c = _get_coop_player_container(i)
		if c != null and c.visible:
			visible_count += 1
	visible_count = int(max(1, visible_count))
	sep = 6 if visible_count > 4 else 16
	if hbox is HBoxContainer:
		hbox.add_constant_override("separation", sep)
		hbox.alignment = BoxContainer.ALIGN_CENTER
	var used_w: float = _measure_row_width(hbox, sep)
	var scale_x: float = clamp(1880.0 / max(1.0, used_w), 0.30, 1.0)
	var logical_w: float = used_w
	hbox.rect_scale = Vector2(scale_x, scale_x)
	hbox.rect_size = Vector2(logical_w, 1080.0)
	hbox.rect_position = Vector2((1920.0 - logical_w * scale_x) * 0.5, (1080.0 - 1080.0 * scale_x) * 0.5)


func _on_GoButton_focus_exited(player_index: int) -> void:
	var mp = _get_mp_service()
	if mp != null and mp.is_syncing_virtual_devices:
		return
	var c = _get_coop_player_container(player_index)
	var fc = Utils.get_player_focused_control(self, player_index)
	if c != null and c.go_button != null and fc == c.go_button:
		return
	._on_GoButton_focus_exited(player_index)


func _on_GoButton_pressed(player_index: int) -> void:
	._on_GoButton_pressed(player_index)


func _get_coop_player_container(player_index: int) -> CoopShopPlayerContainer:
	_find_nodes()
	if player_index < 4:
		return [_player_container1, _player_container2, _player_container3, _player_container4][player_index]
	var extra_idx := player_index - 4
	if extra_idx >= 0 and extra_idx < _extra_player_containers.size():
		return _extra_player_containers[extra_idx]
	return _player_container4


func _set_player_index_recursive(node: Node, p_idx: int) -> void:
	if node == null:
		return
	if "player_index" in node:
		node.player_index = p_idx
	if "_player_index" in node:
		node._player_index = p_idx
	for ch in node.get_children():
		_set_player_index_recursive(ch, p_idx)


func _get_stat_popup(player_index: int) -> StatPopup:
	_find_nodes()
	if player_index < 4:
		return [_stat_popup1, _stat_popup2, _stat_popup3, _stat_popup4][player_index]
	var extra_idx := player_index - 4
	if extra_idx >= 0 and extra_idx < _extra_stat_popups.size():
		return _extra_stat_popups[extra_idx]
	return _stat_popup4

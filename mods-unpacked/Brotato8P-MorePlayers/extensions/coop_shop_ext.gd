extends "res://ui/menus/shop/coop_shop.gd"

const COOP_SHOP_CAPACITY = 16

var _extra_player_containers := []
var _extra_stat_popups := []
var _shop_batch_start := 0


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

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	for i in range(5, min(COOP_SHOP_CAPACITY, player_count) + 1):
		if c4 != null:
			var c_clone = mp.clone_indexed_control(self, c4, "CoopShopPlayerContainer", i, true)
			if c_clone != null:
				c_clone.visible = (i - 1) < player_count
				_extra_player_containers.push_back(c_clone)
		if sp4 != null:
			var sp_clone = mp.clone_indexed_control(self, sp4, "StatPopup", i, true)
			if sp_clone != null:
				_extra_stat_popups.push_back(sp_clone)
		if fe4 != null:
			mp.clone_focus_emulator(self, fe4, i)


func _ready() -> void:
	var player_count: int = RunData.get_player_count()
	_shop_batch_start = 0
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
	var batch_end: int = int(min(player_count, _shop_batch_start + 8)) if player_count > 8 else player_count
	var ret := []
	for i in range(_shop_batch_start, batch_end):
		ret.push_back(i)
	return ret


func _apply_coop_shop_layout(player_count: int) -> void:
	if _player_container1 == null:
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return

	var batch_end: int = int(min(player_count, _shop_batch_start + 8)) if player_count > 8 else player_count
	var visible_count: int = int(max(1, batch_end - _shop_batch_start))

	var mp = _get_mp_service()
	var prev_sync := false
	if mp != null:
		prev_sync = mp.is_syncing_virtual_devices
		mp.is_syncing_virtual_devices = true

	var active_indices := []
	for i in range(player_count):
		var c_node: Control = _get_coop_player_container(i)
		if c_node != null:
			var in_batch := (i >= _shop_batch_start and i < batch_end) if player_count > 8 else true
			if in_batch:
				active_indices.push_back(i)
			c_node.visible = in_batch
			if in_batch:
				var fc = Utils.get_player_focused_control(self, i)
				if fc == null or not is_instance_valid(fc) or not fc.is_visible_in_tree():
					Utils.call_deferred("focus_player_control", _get_default_focus_control(i), i)

	_fit_shop_hbox()
	call_deferred("_fit_shop_hbox")

	if mp != null:
		mp.set_focus_emulators_active_set(self, active_indices)
		mp.ensure_controlled_player_in_eligible()
		mp.call_deferred("ensure_controlled_player_in_eligible")
		mp.is_syncing_virtual_devices = prev_sync


func _fit_shop_hbox() -> void:
	if _player_container1 == null or not is_instance_valid(_player_container1):
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return
	var player_count: int = RunData.get_player_count()
	var visible_count := 0
	for i in range(player_count):
		var c = _get_coop_player_container(i)
		if c != null and c.visible:
			visible_count += 1
	visible_count = int(max(1, visible_count))
	var sep: int = 6 if visible_count > 4 else 16
	if hbox is HBoxContainer:
		hbox.add_constant_override("separation", sep)
		hbox.alignment = BoxContainer.ALIGN_CENTER
	var content_w := 0.0
	var vis_n := 0
	for ch in hbox.get_children():
		if ch is Control and ch.visible:
			content_w += max(ch.get_combined_minimum_size().x, ch.rect_size.x)
			vis_n += 1
	if vis_n > 1:
		content_w += float(sep) * float(vis_n - 1)
	var est_w: float = float(visible_count) * 536.0 + float(max(0, visible_count - 1)) * float(sep)
	var used_w: float = max(max(hbox.get_combined_minimum_size().x, content_w), est_w if visible_count > 4 else 0.0)
	var scale_x: float = clamp(1880.0 / max(1.0, used_w), 0.30, 1.0)
	var logical_w: float = used_w
	hbox.rect_scale = Vector2(scale_x, scale_x)
	hbox.rect_size = Vector2(logical_w, 1080.0)
	hbox.rect_position = Vector2((1920.0 - logical_w * scale_x) * 0.5, (1080.0 - 1080.0 * scale_x) * 0.5)


func _on_GoButton_focus_exited(player_index: int) -> void:
	var mp = _get_mp_service()
	if mp != null and mp.is_syncing_virtual_devices:
		return
	var player_count: int = RunData.get_player_count()
	if player_count > 8:
		var batch_end: int = int(min(player_count, _shop_batch_start + 8))
		if player_index < _shop_batch_start or player_index >= batch_end:
			return
	var c = _get_coop_player_container(player_index)
	var fc = Utils.get_player_focused_control(self, player_index)
	if c != null and c.go_button != null and fc == c.go_button:
		return
	._on_GoButton_focus_exited(player_index)


func _on_GoButton_pressed(player_index: int) -> void:
	var player_count: int = RunData.get_player_count()
	if player_count > 8:
		var batch_end: int = int(min(player_count, _shop_batch_start + 8))
		if player_index < _shop_batch_start or player_index >= batch_end:
			return
	._on_GoButton_pressed(player_index)
	if player_count > 8:
		var batch_end: int = int(min(player_count, _shop_batch_start + 8))
		if batch_end < player_count:
			var all_ready := true
			for i in range(_shop_batch_start, batch_end):
				if i >= _player_pressed_go_button.size() or not _player_pressed_go_button[i]:
					all_ready = false
					break
			if all_ready:
				_shop_batch_start += 8
				call_deferred("_apply_coop_shop_layout", player_count)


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

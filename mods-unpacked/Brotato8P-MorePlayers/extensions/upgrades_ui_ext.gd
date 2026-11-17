extends "res://ui/menus/ingame/upgrades_ui.gd"

const CAPACITY = 16
const TWO_ROW_MIN_PLAYERS = 7

var _extra_player_containers := []
var _extra_stat_popups := []
var _upgrades_row2_hbox: HBoxContainer = null
var _last_choosing_sig := ""


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _ensure_upgrade_arrays(cap: int) -> void:
	while _weapons_inventory_enabled.size() < cap:
		_weapons_inventory_enabled.push_back(false)
	while _showing_option.size() < cap:
		_showing_option.push_back(null)
	while _player_is_choosing.size() < cap:
		_player_is_choosing.push_back(false)
	while _extra_items_to_process.size() < cap:
		_extra_items_to_process.push_back([])


func _enter_tree() -> void:
	_ensure_upgrade_arrays(CAPACITY)
	if not is_coop_ui:
		return

	var mp = _get_mp_service()
	if mp == null:
		return

	var c4 = get_node_or_null("%UpgradesUIPlayerContainer4")
	var sp4 = get_node_or_null("%StatPopup4")
	var fe4 = get_node_or_null("FocusEmulator4")

	_extra_player_containers.clear()
	_extra_stat_popups.clear()
	_upgrades_row2_hbox = null

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var row1_count: int = int(ceil(float(player_count) / 2.0)) if player_count >= TWO_ROW_MIN_PLAYERS else player_count
	if player_count >= TWO_ROW_MIN_PLAYERS and c4 != null and c4.get_parent() != null and c4.get_parent().get_parent() != null:
		var row1_hbox = c4.get_parent()
		var content_node = row1_hbox.get_parent()
		_upgrades_row2_hbox = HBoxContainer.new()
		_upgrades_row2_hbox.name = "HBoxContainerRow2"
		_upgrades_row2_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_node.add_child(_upgrades_row2_hbox)
		content_node.move_child(_upgrades_row2_hbox, row1_hbox.get_index() + 1)

	for i in range(5, min(CAPACITY, player_count) + 1):
		if c4 != null:
			var c_clone = mp.clone_indexed_control(self, c4, "UpgradesUIPlayerContainer", i, true)
			if c_clone != null:
				if _upgrades_row2_hbox != null and i > row1_count:
					c_clone.get_parent().remove_child(c_clone)
					_upgrades_row2_hbox.add_child(c_clone)
					c_clone.owner = self
					c_clone.unique_name_in_owner = true
				c_clone.visible = false
				_extra_player_containers.push_back(c_clone)
		if sp4 != null:
			var sp_clone = mp.clone_indexed_control(self, sp4, "StatPopup", i, true)
			if sp_clone != null:
				_extra_stat_popups.push_back(sp_clone)
		if fe4 != null:
			var fe_clone = mp.clone_focus_emulator(self, fe4, i)
			if fe_clone != null and _upgrades_row2_hbox != null and i > row1_count and "focus_base_data" in fe_clone and fe_clone.focus_base_data != null:
				for base_res in fe_clone.focus_base_data:
					if base_res != null and "path" in base_res:
						var p_str := str(base_res.path)
						if "HBoxContainer2" in p_str:
							base_res.path = NodePath(p_str.replace("HBoxContainer2", "HBoxContainerRow2"))

	if RunData.is_coop_run == is_coop_ui:
		RunData._clamp_player_count_to_4 = true


func _ready() -> void:
	if RunData.is_coop_run != is_coop_ui:
		return
	RunData._clamp_player_count_to_4 = false

	var player_count: int = RunData.get_player_count()
	_ensure_upgrade_arrays(max(CAPACITY, player_count))

	if RunData.is_coop_run:
		var total_containers: int = 4 + _extra_player_containers.size()
		for i in range(4, total_containers):
			var c = _get_player_container(i)
			if c != null:
				c.visible = i < player_count

	if player_count > 4:
		for player_index in range(4, player_count):
			var player_container := _get_player_container(player_index)
			if player_container == null:
				continue
			var _err = player_container.connect("choose_button_pressed", self, "_on_choose_button_pressed", [player_index])
			_err = player_container.connect("item_take_button_pressed", self, "_on_take_button_pressed", [player_index])
			_err = player_container.connect("item_discard_button_pressed", self, "_on_discard_button_pressed", [player_index])
			_err = player_container.connect("item_ban_button_pressed", self, "_on_ban_button_pressed", [player_index])

			var stat_popup = _get_extra_stat_popup(player_index)
			if stat_popup != null:
				if RunData.is_coop_run:
					stat_popup.parent_node_path = player_container.carousel.get_path()
				else:
					stat_popup.parent_node_path = _stats_container.get_path()
				_popup_manager.add_stat_popup(stat_popup, player_index)

			if RunData.is_coop_run:
				if "_coop_player_label" in player_container and player_container._coop_player_label != null:
					player_container._coop_player_label.player_index = player_index
				player_container.focus_emulator = Utils.get_focus_emulator(player_index, self)
				_popup_manager.connect_stats_container(player_container.primary_stats_container)
				_popup_manager.connect_stats_container(player_container.secondary_stats_container)
				_popup_manager.add_item_popup(player_container.item_popup, player_index)
				_popup_manager.connect_inventory_container(player_container.player_gear_container.weapons_container)
				_popup_manager.connect_inventory_container(player_container.player_gear_container.items_container)

			_setup_extra_weapons_inventory(player_index)

		if RunData.is_coop_run:
			connect("visibility_changed", self, "_on_coop_upgrades_visibility_changed")
			call_deferred("_apply_coop_upgrades_layout", player_count)


func _setup_extra_weapons_inventory(player_index: int) -> void:
	var weapons_container = _get_crate_weapons_container(player_index)
	if weapons_container == null or RunData.get_player_effect(Keys.effect_crate_give_weapon_hash, player_index) <= 0:
		return

	_weapons_inventory_enabled[player_index] = true
	var item_popup = _get_weapons_item_popup(player_index)

	if RunData.is_coop_run:
		weapons_container.visible = true
		item_popup.buttons_enabled = true
		weapons_container.reserve_column_count = 3
		weapons_container.reserve_row_count = 2
	else:
		_popup_manager.add_item_popup(item_popup, player_index)

	_popup_manager.connect_inventory_container(weapons_container)
	var _error = item_popup.connect("item_combine_button_pressed", self, "_on_weapon_combine_button_pressed", [player_index])
	_error = item_popup.connect("item_discard_button_pressed", self, "_on_weapon_discard_button_pressed", [player_index])
	_error = item_popup.connect("item_meca_upgrade_selected", self, "_on_weapon_meca_upgrade_selected", [player_index])
	_error = item_popup.connect("item_cancel_button_pressed", self, "_on_weapon_cancel_button_pressed", [player_index])
	_get_player_container(player_index).focus_blockers = [weapons_container, item_popup]


func get_active_batch_players() -> Array:
	var player_count: int = RunData.get_player_count()
	var ret := []
	for i in range(player_count):
		if i < _player_is_choosing.size() and bool(_player_is_choosing[i]):
			ret.push_back(i)
	return ret


func _find_first_focusable_button(node: Node, allow_disabled: bool = false, preferred_names: Array = []) -> Control:
	if node is Button and node.visible and (allow_disabled or not node.disabled):
		if preferred_names.empty() or preferred_names.has(node.name):
			return node as Control
	for child in node.get_children():
		if child is Control and not child.visible:
			continue
		var found := _find_first_focusable_button(child, allow_disabled, preferred_names)
		if found != null:
			return found
	return null


func _find_best_focusable_button(node: Node) -> Control:
	var action_names := ["ChooseButton", "TakeButton", "DiscardButton"]
	var btn := _find_first_focusable_button(node, false, action_names)
	if btn != null:
		return btn
	btn = _find_first_focusable_button(node, true, action_names)
	if btn != null:
		return btn
	btn = _find_first_focusable_button(node, false)
	if btn != null:
		return btn
	return _find_first_focusable_button(node, true)


func _on_coop_upgrades_visibility_changed() -> void:
	if not visible:
		_last_choosing_sig = ""
		return
	if not RunData.is_coop_run:
		return
	_last_choosing_sig = ""
	call_deferred("_refresh_coop_upgrades_batch_and_layout")


func _refresh_coop_upgrades_batch_and_layout() -> void:
	if not visible or not RunData.is_coop_run:
		return
	_apply_coop_upgrades_layout(RunData.get_player_count())


func _process(_delta: float) -> void:
	if not visible or not RunData.is_coop_run:
		return
	var player_count: int = RunData.get_player_count()
	var sig := ""
	for i in range(player_count):
		sig += "1" if (i < _player_is_choosing.size() and bool(_player_is_choosing[i])) else "0"

	if sig != _last_choosing_sig:
		_last_choosing_sig = sig
		var mp = _get_mp_service()
		if mp != null:
			mp.set_focus_emulators_active_set(self, get_active_batch_players())
			mp.ensure_controlled_player_in_eligible()

	var active_now := get_active_batch_players()
	for i in active_now:
		var c_node: Control = _get_player_container(i)
		if c_node != null and c_node.visible:
			var fe = Utils.get_focus_emulator(i, self)
			var fc = fe.focused_control if (fe != null and "focused_control" in fe) else Utils.get_player_focused_control(self, i)
			if fc == null or not is_instance_valid(fc) or not fc.is_visible_in_tree():
				var btn := _find_best_focusable_button(c_node)
				if btn != null:
					btn.focus_mode = Control.FOCUS_ALL
					if fe != null and fe.has_method("focus_control"):
						fe.focus_control(btn)
					else:
						Utils.focus_player_control(btn, i)
					if fe != null and ("focused_control" in fe) and fe.focused_control == null:
						fe.focused_control = btn
					var mp2 = _get_mp_service()
					if mp2 != null:
						mp2.ensure_controlled_player_in_eligible()


func _apply_coop_upgrades_layout(player_count: int) -> void:
	if _player_container1 == null:
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return

	var active_indices := get_active_batch_players()
	var mp = _get_mp_service()
	if mp != null:
		mp.set_focus_emulators_active_set(self, active_indices)

	for i in range(player_count):
		var c_node: Control = _get_player_container(i)
		if c_node != null:
			c_node.visible = true
			if active_indices.has(i):
				var fe = Utils.get_focus_emulator(i, self)
				var fc = fe.focused_control if (fe != null and "focused_control" in fe) else Utils.get_player_focused_control(self, i)
				if fc == null or not is_instance_valid(fc) or not fc.is_visible_in_tree():
					var btn := _find_best_focusable_button(c_node)
					if btn != null:
						btn.focus_mode = Control.FOCUS_ALL
						if fe != null and fe.has_method("focus_control"):
							fe.focus_control(btn)
						else:
							Utils.focus_player_control(btn, i)
						if fe != null and ("focused_control" in fe) and fe.focused_control == null:
							fe.focused_control = btn

	_fit_upgrades_hbox()
	call_deferred("_fit_upgrades_hbox")

	if mp != null:
		mp.ensure_controlled_player_in_eligible()
		mp.call_deferred("ensure_controlled_player_in_eligible")


func _measure_upgrades_row_width(hbox: Node, sep: int) -> float:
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


func _fit_upgrades_hbox() -> void:
	if _player_container1 == null or not is_instance_valid(_player_container1):
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return
	var player_count: int = RunData.get_player_count()
	var sep := 16

	if _upgrades_row2_hbox != null and is_instance_valid(_upgrades_row2_hbox) and player_count >= TWO_ROW_MIN_PLAYERS:
		sep = 8
		if hbox is HBoxContainer:
			hbox.add_constant_override("separation", sep)
			hbox.alignment = BoxContainer.ALIGN_CENTER
		_upgrades_row2_hbox.add_constant_override("separation", sep)
		_upgrades_row2_hbox.alignment = BoxContainer.ALIGN_CENTER

		var w1: float = _measure_upgrades_row_width(hbox, sep)
		var w2: float = _measure_upgrades_row_width(_upgrades_row2_hbox, sep)
		var max_w: float = max(w1, w2)
		var row_h := 1080.0
		var row_sep := 120.0
		var total_h: float = row_h * 2.0 + row_sep
		var scale_xy: float = clamp(min(1880.0 / max(1.0, max_w), 1040.0 / total_h), 0.30, 1.0)
		var top_y: float = (1080.0 - total_h * scale_xy) * 0.5

		hbox.rect_scale = Vector2(scale_xy, scale_xy)
		hbox.rect_size = Vector2(w1, row_h)
		hbox.rect_position = Vector2((1920.0 - w1 * scale_xy) * 0.5, top_y)

		_upgrades_row2_hbox.rect_scale = Vector2(scale_xy, scale_xy)
		_upgrades_row2_hbox.rect_size = Vector2(w2, row_h)
		_upgrades_row2_hbox.rect_position = Vector2((1920.0 - w2 * scale_xy) * 0.5, top_y + (row_h + row_sep) * scale_xy)
		return

	var visible_count := 0
	for i in range(player_count):
		var c = _get_player_container(i)
		if c != null and c.visible:
			visible_count += 1
	visible_count = int(max(1, visible_count))
	sep = 6 if visible_count > 4 else 16
	if hbox is HBoxContainer:
		hbox.add_constant_override("separation", sep)
		hbox.alignment = BoxContainer.ALIGN_CENTER
	var used_w: float = _measure_upgrades_row_width(hbox, sep)
	var scale_x: float = clamp(1880.0 / max(1.0, used_w), 0.30, 1.0)
	var logical_w: float = used_w
	hbox.rect_scale = Vector2(scale_x, scale_x)
	hbox.rect_size = Vector2(logical_w, 1080.0)
	hbox.rect_position = Vector2((1920.0 - logical_w * scale_x) * 0.5, (1080.0 - 1080.0 * scale_x) * 0.5)


func _get_player_container(player_index: int) -> UpgradesUIPlayerContainer:
	if player_index < 4:
		return [_player_container1, _player_container2, _player_container3, _player_container4][player_index]
	var extra_idx := player_index - 4
	if extra_idx >= 0 and extra_idx < _extra_player_containers.size():
		return _extra_player_containers[extra_idx]
	return _player_container4


func _get_extra_stat_popup(player_index: int):
	if player_index < 4:
		return [_stat_popup1, _stat_popup2, _stat_popup3, _stat_popup4][player_index]
	var extra_idx := player_index - 4
	if extra_idx >= 0 and extra_idx < _extra_stat_popups.size():
		return _extra_stat_popups[extra_idx]
	return _stat_popup4

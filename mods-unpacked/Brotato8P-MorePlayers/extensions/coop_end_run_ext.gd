extends "res://ui/menus/run/coop_end_run.gd"

const CAPACITY = 16
const TWO_ROW_MIN_PLAYERS = 7

var _extra_player_containers := []
var _extra_item_popups := []
var _extra_stat_popups := []
var _end_row2_hbox: HBoxContainer = null
var _focus_initialized := false


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _enter_tree() -> void:
	var mp = _get_mp_service()
	if mp == null:
		return

	var c4 = get_node_or_null("%PlayerContainer4")
	var ip4 = get_node_or_null("%ItemPopup4")
	var sp4 = get_node_or_null("%StatPopup4")
	var fe4 = get_node_or_null("FocusEmulator4")

	_extra_player_containers.clear()
	_extra_item_popups.clear()
	_extra_stat_popups.clear()
	_end_row2_hbox = null
	_focus_initialized = false

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var row1_count: int = int(ceil(float(player_count) / 2.0)) if player_count >= TWO_ROW_MIN_PLAYERS else player_count
	if player_count >= TWO_ROW_MIN_PLAYERS and c4 != null and c4.get_parent() != null and c4.get_parent().get_parent() != null:
		var row1_hbox = c4.get_parent()
		var vbox_node = row1_hbox.get_parent()
		_end_row2_hbox = HBoxContainer.new()
		_end_row2_hbox.name = "HBoxContainerRow2"
		_end_row2_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_end_row2_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_end_row2_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_end_row2_hbox.add_constant_override("separation", 4)
		_end_row2_hbox.alignment = BoxContainer.ALIGN_CENTER
		vbox_node.add_child(_end_row2_hbox)
		vbox_node.move_child(_end_row2_hbox, row1_hbox.get_index() + 1)

	for i in range(5, min(CAPACITY, player_count) + 1):
		if c4 != null:
			var dest_parent: Node = _end_row2_hbox if (_end_row2_hbox != null and i > row1_count) else null
			var c_clone = mp.clone_indexed_control(self, c4, "PlayerContainer", i, true, dest_parent)
			if c_clone != null:
				c_clone.visible = false
				_extra_player_containers.push_back(c_clone)
		if ip4 != null:
			var ip_clone = mp.clone_indexed_control(self, ip4, "ItemPopup", i, true)
			if ip_clone != null:
				_extra_item_popups.push_back(ip_clone)
		if sp4 != null:
			var sp_clone = mp.clone_indexed_control(self, sp4, "StatPopup", i, true)
			if sp_clone != null:
				_extra_stat_popups.push_back(sp_clone)
		if fe4 != null:
			var fe_clone = mp.clone_focus_emulator(self, fe4, i)
			if fe_clone != null and _end_row2_hbox != null and i > row1_count and "focus_base_data" in fe_clone and fe_clone.focus_base_data != null:
				for base_res in fe_clone.focus_base_data:
					if base_res != null and "path" in base_res:
						var p_str := str(base_res.path)
						if "HBoxContainer/PlayerContainer" in p_str:
							base_res.path = NodePath(p_str.replace("HBoxContainer/PlayerContainer", "HBoxContainerRow2/PlayerContainer"))

	RunData._clamp_player_count_to_4 = true


func _ready() -> void:
	RunData._clamp_player_count_to_4 = false

	for c in _extra_player_containers:
		if is_instance_valid(c) and not player_containers.has(c):
			player_containers.push_back(c)
	for ip in _extra_item_popups:
		if is_instance_valid(ip) and not item_popups.has(ip):
			item_popups.push_back(ip)
	for sp in _extra_stat_popups:
		if is_instance_valid(sp) and not stat_popups.has(sp):
			stat_popups.push_back(sp)

	var player_count: int = RunData.get_player_count()
	for i in range(4, player_containers.size()):
		player_containers[i].visible = i < player_count

	if player_count > 4:
		_margin_container.add_constant_override("margin_left", 8)
		_margin_container.add_constant_override("margin_right", 8)
		_margin_container.add_constant_override("margin_top", 8)
		_margin_container.add_constant_override("margin_bottom", 8)

		for player_index in range(4, player_count):
			var player_container = player_containers[player_index]
			if "player_index" in player_container:
				player_container.player_index = player_index

			var weapons_container = player_container.weapons_container
			var weapons = RunData.get_player_weapons(player_index)
			weapons_container.visible = not weapons.empty()
			weapons_container.set_data("WEAPONS", Category.WEAPON, weapons)

			var items_container = player_container.items_container
			var items = RunData.get_player_items(player_index)
			items_container.set_data("ITEMS", Category.ITEM, items, true, true)

			var item_popup = item_popups[player_index]
			item_popup.connect("popup_toggled", self, "_on_popup_toggled")
			item_popup.player_index = player_index
			item_popup.parent_node_path = player_container.carousel.get_path()
			_popup_manager.add_item_popup(item_popup, player_index)
			_popup_manager.connect_inventory_container(weapons_container)
			_popup_manager.connect_inventory_container(items_container)

			var stat_popup = stat_popups[player_index]
			stat_popup.parent_node_path = player_container.carousel.get_path()
			_popup_manager.add_stat_popup(stat_popup, player_index)
			_popup_manager.connect_stats_container(player_container.primary_stats_container)
			_popup_manager.connect_stats_container(player_container.secondary_stats_container)

			player_container.focus()

		_apply_compact_end_run_layout(player_count)
		call_deferred("_apply_compact_end_run_layout", player_count)
	else:
		var mp = _get_mp_service()
		if mp != null:
			mp.call_deferred("ensure_controlled_player_in_eligible")


func _process(_delta: float) -> void:
	var player_count: int = RunData.get_player_count()
	if player_count > 4:
		_update_end_run_layout_transform(player_count)


func _ensure_player_container_content_min_size(pc: Control, is_two_row: bool) -> float:
	if pc == null or not is_instance_valid(pc) or not pc.visible:
		return 0.0
	var base_content_h := 560.0 if is_two_row else 660.0
	if "primary_stats_container" in pc and pc.primary_stats_container != null:
		pc.primary_stats_container.rect_min_size.y = base_content_h
		if "min_height" in pc.primary_stats_container:
			pc.primary_stats_container.min_height = int(base_content_h - 40.0)
	if "secondary_stats_container" in pc and pc.secondary_stats_container != null:
		pc.secondary_stats_container.rect_min_size.y = base_content_h
		if "min_height" in pc.secondary_stats_container:
			pc.secondary_stats_container.min_height = int(base_content_h - 40.0)

	var needed_content_h := base_content_h
	if "carousel" in pc and pc.carousel != null:
		var content_ctrl = pc.carousel.get_node_or_null("Content")
		if content_ctrl is Control:
			for ch in content_ctrl.get_children():
				if ch is Control and ch.visible:
					needed_content_h = max(needed_content_h, ch.get_combined_minimum_size().y)
			if content_ctrl.rect_min_size.y != needed_content_h:
				content_ctrl.rect_min_size.y = needed_content_h

	var inner_margin = pc.get_node_or_null("MarginContainer")
	if is_two_row and inner_margin is MarginContainer:
		inner_margin.add_constant_override("margin_top", 10)
		inner_margin.add_constant_override("margin_bottom", 10)
		inner_margin.add_constant_override("margin_left", 10)
		inner_margin.add_constant_override("margin_right", 10)

	return max(pc.get_combined_minimum_size().y, needed_content_h + 75.0)


func _update_end_run_layout_transform(player_count: int) -> void:
	if _player_container1 == null or not is_instance_valid(_player_container1):
		return
	var hbox1 = _player_container1.get_parent()
	if not (hbox1 is Control):
		return

	var is_two_row := player_count >= TWO_ROW_MIN_PLAYERS and _end_row2_hbox != null and is_instance_valid(_end_row2_hbox)
	if hbox1 is HBoxContainer:
		hbox1.add_constant_override("separation", 4)
		hbox1.alignment = BoxContainer.ALIGN_CENTER
		hbox1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if is_two_row:
		_end_row2_hbox.add_constant_override("separation", 4)
		_end_row2_hbox.alignment = BoxContainer.ALIGN_CENTER
		_end_row2_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_end_row2_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel_vbox = hbox1.get_parent()
	if panel_vbox is VBoxContainer:
		panel_vbox.add_constant_override("separation", 8)

	var outer_vbox = _margin_container.get_node_or_null("VBoxContainer") if _margin_container != null else null
	if outer_vbox is VBoxContainer:
		outer_vbox.add_constant_override("separation", 10)

	var row1_h := 0.0
	var row1_w := 0.0
	var row1_vis := 0
	for ch in hbox1.get_children():
		if ch is Control and ch.visible:
			row1_h = max(row1_h, _ensure_player_container_content_min_size(ch, is_two_row))
			row1_w += max(430.0, ch.get_combined_minimum_size().x)
			row1_vis += 1
	if row1_vis > 1:
		row1_w += 4.0 * float(row1_vis - 1)

	var row2_h := 0.0
	var row2_w := 0.0
	var row2_vis := 0
	if is_two_row:
		for ch in _end_row2_hbox.get_children():
			if ch is Control and ch.visible:
				row2_h = max(row2_h, _ensure_player_container_content_min_size(ch, is_two_row))
				row2_w += max(430.0, ch.get_combined_minimum_size().x)
				row2_vis += 1
		if row2_vis > 1:
			row2_w += 4.0 * float(row2_vis - 1)

	hbox1.rect_min_size.y = row1_h
	if is_two_row:
		_end_row2_hbox.rect_min_size.y = row2_h

	if _margin_container != null and is_instance_valid(_margin_container):
		_margin_container.anchor_left = 0.0
		_margin_container.anchor_top = 0.0
		_margin_container.anchor_right = 0.0
		_margin_container.anchor_bottom = 0.0

		var prog_h := 0.0
		if _progress_margin_container != null and is_instance_valid(_progress_margin_container) and _progress_margin_container.visible:
			prog_h = max(210.0, _progress_margin_container.get_combined_minimum_size().y) + 8.0

		var panel_h: float = row1_h + (row2_h + 8.0 if is_two_row else 0.0) + prog_h + 16.0
		var est_h: float = 16.0 + 45.0 + 10.0 + panel_h + 10.0 + 65.0
		var est_w: float = max(1860.0, max(row1_w, row2_w) + 32.0)

		var min_sz: Vector2 = _margin_container.get_combined_minimum_size()
		var content_w: float = max(min_sz.x, est_w)
		var content_h: float = max(min_sz.y, est_h)
		var scale_xy: float = clamp(min(1896.0 / max(1.0, content_w), 1052.0 / max(1.0, content_h)), 0.25, 1.0)

		_margin_container.rect_pivot_offset = Vector2.ZERO
		_margin_container.rect_scale = Vector2(scale_xy, scale_xy)
		_margin_container.rect_size = Vector2(content_w, content_h)
		_margin_container.rect_position = Vector2(
			(1920.0 - content_w * scale_xy) * 0.5,
			(1080.0 - content_h * scale_xy) * 0.5
		)


func _apply_compact_end_run_layout(player_count: int) -> void:
	_update_end_run_layout_transform(player_count)
	if not _focus_initialized:
		_focus_initialized = true
		var active_indices := []
		for i in range(player_count):
			active_indices.push_back(i)
		var mp = _get_mp_service()
		if mp != null:
			mp.set_focus_emulators_active_set(self, active_indices)
			mp.ensure_controlled_player_in_eligible()
			mp.call_deferred("ensure_controlled_player_in_eligible")

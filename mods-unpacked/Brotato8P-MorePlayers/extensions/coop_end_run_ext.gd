extends "res://ui/menus/run/coop_end_run.gd"

const CAPACITY = 16
const TWO_ROW_MIN_PLAYERS = 7

var _extra_player_containers := []
var _extra_item_popups := []
var _extra_stat_popups := []
var _end_row2_hbox: HBoxContainer = null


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

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var row1_count: int = int(ceil(float(player_count) / 2.0)) if player_count >= TWO_ROW_MIN_PLAYERS else player_count
	if player_count >= TWO_ROW_MIN_PLAYERS and c4 != null and c4.get_parent() != null and c4.get_parent().get_parent() != null:
		var row1_hbox = c4.get_parent()
		var vbox_node = row1_hbox.get_parent()
		_end_row2_hbox = HBoxContainer.new()
		_end_row2_hbox.name = "HBoxContainerRow2"
		_end_row2_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox_node.add_child(_end_row2_hbox)
		vbox_node.move_child(_end_row2_hbox, row1_hbox.get_index() + 1)

	for i in range(5, min(CAPACITY, player_count) + 1):
		if c4 != null:
			var c_clone = mp.clone_indexed_control(self, c4, "PlayerContainer", i, true)
			if c_clone != null:
				if _end_row2_hbox != null and i > row1_count:
					c_clone.get_parent().remove_child(c_clone)
					_end_row2_hbox.add_child(c_clone)
					c_clone.owner = self
					c_clone.unique_name_in_owner = true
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
		_margin_container.add_constant_override("margin_left", 0)
		_margin_container.add_constant_override("margin_right", 0)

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

		call_deferred("_apply_compact_end_run_layout", player_count)
	else:
		var mp = _get_mp_service()
		if mp != null:
			mp.call_deferred("ensure_controlled_player_in_eligible")


func _apply_compact_end_run_layout(player_count: int) -> void:
	if _player_container1 == null or not is_instance_valid(_player_container1):
		return
	var hbox1 = _player_container1.get_parent()
	if not (hbox1 is Control):
		return
	if hbox1 is HBoxContainer:
		hbox1.add_constant_override("separation", 4)
		hbox1.alignment = BoxContainer.ALIGN_CENTER
	if _end_row2_hbox != null and is_instance_valid(_end_row2_hbox):
		_end_row2_hbox.add_constant_override("separation", 4)
		_end_row2_hbox.alignment = BoxContainer.ALIGN_CENTER

	if _margin_container != null and is_instance_valid(_margin_container):
		var row1_count: int = int(ceil(float(player_count) / 2.0)) if player_count >= TWO_ROW_MIN_PLAYERS else player_count
		var est_w: float = float(row1_count) * 405.0 + float(max(0, row1_count - 1)) * 4.0 + 20.0
		var est_h: float = (639.0 * 2.0 + 221.0 + 160.0) if player_count >= TWO_ROW_MIN_PLAYERS else 1080.0
		var content_w: float = max(max(_margin_container.get_combined_minimum_size().x, _margin_container.rect_size.x), est_w)
		var content_h: float = max(max(_margin_container.get_combined_minimum_size().y, _margin_container.rect_size.y), est_h)
		var scale_xy: float = clamp(min(1900.0 / max(1.0, content_w), 1060.0 / max(1.0, content_h)), 0.30, 1.0)
		_margin_container.rect_pivot_offset = Vector2.ZERO
		_margin_container.rect_scale = Vector2(scale_xy, scale_xy)
		_margin_container.rect_size = Vector2(content_w, content_h)
		_margin_container.rect_position = Vector2((1920.0 - content_w * scale_xy) * 0.5, (1080.0 - content_h * scale_xy) * 0.5)

	var active_indices := []
	for i in range(player_count):
		active_indices.push_back(i)
	var mp = _get_mp_service()
	if mp != null:
		mp.set_focus_emulators_active_set(self, active_indices)
		mp.ensure_controlled_player_in_eligible()
		mp.call_deferred("ensure_controlled_player_in_eligible")

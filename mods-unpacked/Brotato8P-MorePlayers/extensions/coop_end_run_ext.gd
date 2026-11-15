extends "res://ui/menus/run/coop_end_run.gd"

const CAPACITY = 16

var _extra_player_containers := []
var _extra_item_popups := []
var _extra_stat_popups := []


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

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	for i in range(5, min(CAPACITY, player_count) + 1):
		if c4 != null:
			var c_clone = mp.clone_indexed_control(self, c4, "PlayerContainer", i, true)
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
			mp.clone_focus_emulator(self, fe4, i)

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


func _apply_compact_end_run_layout(player_count: int) -> void:
	var slot_w: float = max(100.0, floor((1860.0 - float(player_count - 1) * 4.0) / float(player_count)))
	if _player_container1 != null and _player_container1.get_parent() is HBoxContainer:
		_player_container1.get_parent().add_constant_override("separation", 4)
	for i in range(player_count):
		if i < player_containers.size() and player_containers[i] != null:
			player_containers[i].rect_min_size.x = slot_w
			player_containers[i].size_flags_horizontal = Control.SIZE_EXPAND_FILL

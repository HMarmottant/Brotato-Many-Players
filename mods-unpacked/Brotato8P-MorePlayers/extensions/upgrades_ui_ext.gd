extends "res://ui/menus/ingame/upgrades_ui.gd"

const CAPACITY = 16

var _extra_player_containers := []
var _extra_stat_popups := []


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

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	for i in range(5, min(CAPACITY, player_count) + 1):
		if c4 != null:
			var c_clone = mp.clone_indexed_control(self, c4, "UpgradesUIPlayerContainer", i, true)
			if c_clone != null:
				c_clone.visible = false
				_extra_player_containers.push_back(c_clone)
		if sp4 != null:
			var sp_clone = mp.clone_indexed_control(self, sp4, "StatPopup", i, true)
			if sp_clone != null:
				_extra_stat_popups.push_back(sp_clone)
		if fe4 != null:
			mp.clone_focus_emulator(self, fe4, i)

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


func _apply_coop_upgrades_layout(player_count: int) -> void:
	if _player_container1 == null:
		return
	var hbox = _player_container1.get_parent()
	if not (hbox is Control):
		return
	if hbox is HBoxContainer:
		hbox.add_constant_override("separation", 6 if player_count > 4 else 16)
	var scale_x: float = clamp(4.0 / float(player_count), 0.24, 1.0)
	hbox.rect_scale = Vector2(scale_x, scale_x)
	hbox.rect_position = Vector2(0.0, (1080.0 - 1080.0 * scale_x) * 0.5)
	hbox.rect_size = Vector2(1920.0 / scale_x, 1080.0)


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

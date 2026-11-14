extends "res://ui/menus/global/popup_manager.gd"

const CAPACITY = 16


func _enter_tree() -> void:
	_ensure_capacity(CAPACITY)


func _ensure_capacity(cap: int) -> void:
	while _item_popups.size() < cap:
		_item_popups.push_back(null)
	while _elements_hovered.size() < cap:
		_elements_hovered.push_back(null)
	while _elements_focused.size() < cap:
		_elements_focused.push_back(null)
	while _elements_pressed.size() < cap:
		_elements_pressed.push_back(null)
	while _stat_popups.size() < cap:
		_stat_popups.push_back(null)


func add_item_popup(item_popup: ItemPopup, player_index: int) -> void:
	_ensure_capacity(max(CAPACITY, player_index + 1))
	.add_item_popup(item_popup, player_index)


func add_stat_popup(stat_popup: StatPopup, player_index: int) -> void:
	_ensure_capacity(max(CAPACITY, player_index + 1))
	.add_stat_popup(stat_popup, player_index)


func reset_focus(player_index: int) -> void:
	_ensure_capacity(max(CAPACITY, player_index + 1))
	.reset_focus(player_index)

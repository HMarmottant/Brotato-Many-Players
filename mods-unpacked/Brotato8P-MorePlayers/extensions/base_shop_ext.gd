extends "res://ui/menus/shop/base_shop.gd"

const CAPACITY = 16


func _ensure_shop_arrays(cap: int) -> void:
	while _shop_items.size() < cap:
		_shop_items.push_back([])
	while _focused_shop_item.size() < cap:
		_focused_shop_item.push_back(null)
	while _latest_focused_shop_item.size() < cap:
		_latest_focused_shop_item.push_back(null)
	while _player_pressed_go_button.size() < cap:
		_player_pressed_go_button.push_back(false)
	while _reroll_focus_neighbour_left.size() < cap:
		_reroll_focus_neighbour_left.push_back(null)
	while _has_bonus_free_reroll.size() < cap:
		_has_bonus_free_reroll.push_back(false)
	while _reroll_price.size() < cap:
		_reroll_price.push_back(0)
	while _initial_free_rerolls.size() < cap:
		_initial_free_rerolls.push_back(0)
	while _free_rerolls.size() < cap:
		_free_rerolls.push_back(0)
	while _item_steals.size() < cap:
		_item_steals.push_back(0)
	while _recent_mutations.size() < cap:
		_recent_mutations.push_back([])
	while _reroll_count.size() < cap:
		_reroll_count.push_back(0)
	while _paid_reroll_count.size() < cap:
		_paid_reroll_count.push_back(0)
	while _reroll_discount.size() < cap:
		_reroll_discount.push_back(0)
	while _pause_press_received.size() < cap:
		_pause_press_received.push_back(false)
	while _dismantle_press_item.size() < cap:
		_dismantle_press_item.push_back(null)
	while _ban_press_item.size() < cap:
		_ban_press_item.push_back(null)


func _enter_tree() -> void:
	_ensure_shop_arrays( max(CAPACITY, RunData.get_player_count()) )


func on_paused() -> void:
	.on_paused()
	_ensure_shop_arrays( max(CAPACITY, RunData.get_player_count()) )


func on_unpaused() -> void:
	.on_unpaused()
	_ensure_shop_arrays( max(CAPACITY, RunData.get_player_count()) )


func _input(event: InputEvent) -> void:
	._input(event)
	if not RunData.is_coop_run or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F9:
		for player_index in range(RunData.get_player_count()):
			if not _player_pressed_go_button[player_index]:
				_on_GoButton_pressed(player_index)
		get_tree().set_input_as_handled()

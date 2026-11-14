extends "res://singletons/progress_data_loader_v3.gd"


func _init(save_dir: String = "", current_profile_id: int = 0).(save_dir, current_profile_id) -> void:
	pass


func serialize_run_state(state: Dictionary) -> Dictionary:
	var has_extra_locked: bool = state.has("locked_shop_items") and state.locked_shop_items.size() > 4
	var has_extra_shop: bool = state.has("shop_items") and state.shop_items.size() > 4
	if not has_extra_locked and not has_extra_shop:
		return .serialize_run_state(state)

	var safe_state: Dictionary = state.duplicate()
	safe_state["locked_shop_items"] = [[], [], [], []]
	safe_state["shop_items"] = [[], [], [], []]
	var result: Dictionary = .serialize_run_state(safe_state)
	if not state.get("has_run_state", false) or not ("current_background" in state):
		return result

	if state.has("locked_shop_items"):
		result.locked_shop_items = []
		for player_index in range(state.locked_shop_items.size()):
			var arr := []
			for locked_item in state.locked_shop_items[player_index]:
				arr.push_back([locked_item[0].serialize(), locked_item[1]])
			result.locked_shop_items.push_back(arr)

	if state.has("shop_items"):
		result.shop_items = []
		for player_index in range(state.shop_items.size()):
			var arr := []
			for shop_item in state.shop_items[player_index]:
				arr.push_back([shop_item[0].serialize(), shop_item[1]])
			result.shop_items.push_back(arr)

	return result


func deserialize_run_state(state: Dictionary) -> Dictionary:
	var has_extra_locked: bool = state.has("locked_shop_items") and state.locked_shop_items.size() > 4
	var has_extra_shop: bool = state.has("shop_items") and state.shop_items.size() > 4
	if not has_extra_locked and not has_extra_shop:
		return .deserialize_run_state(state)

	var safe_state: Dictionary = state.duplicate()
	safe_state["locked_shop_items"] = [[], [], [], []]
	safe_state["shop_items"] = [[], [], [], []]
	var result: Dictionary = .deserialize_run_state(safe_state)
	if not state.get("has_run_state", false):
		return result

	if state.has("locked_shop_items"):
		result.locked_shop_items = []
		for player_index in range(state.locked_shop_items.size()):
			var arr := []
			for locked_item in state.locked_shop_items[player_index]:
				var item_data = ItemService.get_element_safe(ItemService.items, locked_item[0].my_id)
				var weapon_data = ItemService.get_element_safe(ItemService.weapons, locked_item[0].my_id)
				if item_data != null:
					item_data = item_data.duplicate()
					item_data.deserialize_and_merge(locked_item[0])
					arr.push_back([item_data, locked_item[1]])
				if weapon_data != null:
					weapon_data = weapon_data.duplicate()
					weapon_data.deserialize_and_merge(locked_item[0])
					arr.push_back([weapon_data, locked_item[1]])
			result.locked_shop_items.push_back(arr)

	if state.has("shop_items"):
		result.shop_items = []
		for player_index in range(state.shop_items.size()):
			var arr := []
			for shop_item in state.shop_items[player_index]:
				if shop_item[0] is String:
					continue
				var item_data = ItemService.get_element_safe(ItemService.items, shop_item[0].my_id)
				var weapon_data = ItemService.get_element_safe(ItemService.weapons, shop_item[0].my_id)
				if item_data != null:
					item_data = item_data.duplicate()
					item_data.deserialize_and_merge(shop_item[0])
					arr.push_back([item_data, shop_item[1]])
				if weapon_data != null:
					weapon_data = weapon_data.duplicate()
					weapon_data.deserialize_and_merge(shop_item[0])
					arr.push_back([weapon_data, shop_item[1]])
			result.shop_items.push_back(arr)

	return result

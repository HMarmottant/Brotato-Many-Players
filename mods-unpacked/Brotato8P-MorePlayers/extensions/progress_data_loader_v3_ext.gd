extends "res://singletons/progress_data_loader_v3.gd"

const MP_MOD_ID = "Brotato8P-MorePlayers"
const MP_RUN_SUFFIX = "_moreplayers.json"
const VANILLA_MAX_PLAYERS = 4
const PER_PLAYER_ARRAY_KEYS = [
	"locked_shop_items",
	"shop_items",
	"tracked_item_effects",
	"free_rerolls",
	"initial_free_rerolls",
	"item_steals",
	"paid_reroll_count",
	"reroll_count",
]


func _init(save_dir: String = "", current_profile_id: int = 0).(save_dir, current_profile_id) -> void:
	pass


func _get_mp_run_save_path() -> String:
	if run_save_path.ends_with(".json"):
		return run_save_path.substr(0, run_save_path.length() - 5) + MP_RUN_SUFFIX
	return run_save_path + MP_RUN_SUFFIX


func _is_mp_run_state(state) -> bool:
	if not (state is Dictionary):
		return false
	if not state.get("has_run_state", false):
		return false
	if not state.has("players_data") or not (state.players_data is Array):
		return false
	return state.players_data.size() > VANILLA_MAX_PLAYERS


func _has_oversized_arrays(state) -> bool:
	if not (state is Dictionary):
		return false
	if state.has("players_data") and state.players_data is Array and state.players_data.size() > VANILLA_MAX_PLAYERS:
		return true
	for key in PER_PLAYER_ARRAY_KEYS:
		if state.has(key) and state[key] is Array and state[key].size() > VANILLA_MAX_PLAYERS:
			return true
	return false


func _trim_state_for_vanilla(state: Dictionary) -> Dictionary:
	var trimmed: Dictionary = state.duplicate()
	for key in PER_PLAYER_ARRAY_KEYS:
		if trimmed.has(key) and trimmed[key] is Array and trimmed[key].size() > VANILLA_MAX_PLAYERS:
			trimmed[key] = trimmed[key].slice(0, VANILLA_MAX_PLAYERS - 1)
	return trimmed


func _read_json_dict(path: String) -> Dictionary:
	var f := File.new()
	if not f.file_exists(path):
		return {}
	if f.open(path, File.READ) != OK:
		return {}
	var text := f.get_as_text()
	f.close()
	if text.empty():
		return {}
	var parsed := JSON.parse(text)
	if parsed.error != OK or not (parsed.result is Dictionary):
		return {}
	return parsed.result


func _write_json_atomic(path: String, data: Dictionary) -> bool:
	var tmp_path := path + ".tmp"
	var f := File.new()
	if f.open(tmp_path, File.WRITE) != OK:
		return false
	f.store_string(JSON.print(data))
	f.close()
	var dir := Directory.new()
	if dir.file_exists(path):
		dir.remove(path)
	var err := dir.rename(tmp_path, path)
	if err != OK:
		# Fallback: direct write
		if f.open(path, File.WRITE) != OK:
			return false
		f.store_string(JSON.print(data))
		f.close()
		dir.remove(tmp_path)
	return true


func _remove_file_if_exists(path: String) -> void:
	var dir := Directory.new()
	if dir.file_exists(path):
		dir.remove(path)


func _clean_legacy_mp_backups() -> void:
	var base_prefix := run_save_path.replace(".json", "_")
	var dir_path := run_save_path.get_base_dir()
	var dir := Directory.new()
	if dir.open(dir_path) != OK:
		return
	dir.list_dir_begin(true, true)
	var fname := dir.get_next()
	var to_remove := []
	while fname != "":
		var full := dir_path.plus_file(fname)
		if full.begins_with(base_prefix) and full.ends_with(".json.bak"):
			var parsed := _read_json_dict(full)
			var rs = parsed.get("current_run_state", null)
			if _has_oversized_arrays(rs):
				to_remove.push_back(full)
		fname = dir.get_next()
	dir.list_dir_end()
	for p in to_remove:
		_remove_file_if_exists(p)
		ModLoaderLog.info("Removed legacy >4P run backup for vanilla safety: %s" % p, MP_MOD_ID)


func _migrate_legacy_run_file_if_needed() -> void:
	var parsed := _read_json_dict(run_save_path)
	if parsed.empty() or not parsed.has("current_run_state"):
		return
	var rs = parsed.get("current_run_state", null)
	if not (rs is Dictionary):
		return
	if _is_mp_run_state(rs):
		var mp_path := _get_mp_run_save_path()
		var f := File.new()
		if not f.file_exists(mp_path):
			_write_json_atomic(mp_path, parsed)
			ModLoaderLog.info("Migrated legacy >4P run save to separate file: %s" % mp_path, MP_MOD_ID)
		_write_json_atomic(run_save_path, {"current_run_state": {"has_run_state": false}})
		_clean_legacy_mp_backups()
	elif _has_oversized_arrays(rs):
		parsed["current_run_state"] = _trim_state_for_vanilla(rs)
		_write_json_atomic(run_save_path, parsed)
		_clean_legacy_mp_backups()
		ModLoaderLog.info("Sanitized legacy oversized arrays in vanilla run save: %s" % run_save_path, MP_MOD_ID)


func _has_valid_mp_run_file() -> bool:
	var mp_path := _get_mp_run_save_path()
	var parsed := _read_json_dict(mp_path)
	if parsed.empty() or not parsed.has("current_run_state"):
		return false
	var rs = parsed.get("current_run_state", null)
	return rs is Dictionary and rs.get("has_run_state", false)


func load_run_save_file(path: String = "") -> void:
	var target_path := path if path != "" else run_save_path
	if target_path == run_save_path:
		_migrate_legacy_run_file_if_needed()
		if _has_valid_mp_run_file():
			var mp_path := _get_mp_run_save_path()
			ModLoaderLog.info("Loading >4P run save from separate file: %s" % mp_path, MP_MOD_ID)
			.load_run_save_file(mp_path)
			return
	.load_run_save_file(target_path)


func _serialize_mp_run_state(state: Dictionary) -> Dictionary:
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


func serialize_run_state(state: Dictionary) -> Dictionary:
	var mp_path := _get_mp_run_save_path()
	if _is_mp_run_state(state):
		var serialized := _serialize_mp_run_state(state)
		_write_json_atomic(mp_path, {"current_run_state": serialized})
		# Return an empty vanilla run state so run_v3_X.json stays 100% vanilla-safe if the mod is disabled/uninstalled
		return {"has_run_state": false}
	_remove_file_if_exists(mp_path)
	if _has_oversized_arrays(state):
		return .serialize_run_state(_trim_state_for_vanilla(state))
	return .serialize_run_state(state)


func deserialize_run_state(state: Dictionary) -> Dictionary:
	var has_extra_locked: bool = state.has("locked_shop_items") and state.locked_shop_items.size() > VANILLA_MAX_PLAYERS
	var has_extra_shop: bool = state.has("shop_items") and state.shop_items.size() > VANILLA_MAX_PLAYERS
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

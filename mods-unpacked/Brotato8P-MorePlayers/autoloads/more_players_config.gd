extends Node

const MOD_ID = "Brotato8P-MorePlayers"

signal config_changed(option_id, value)

var _options_values := {}
var _registered := false


func _ready() -> void:
	_options_values = _default_values()
	call_deferred("_register_options")


func _default_values() -> Dictionary:
	return {
		"max_players": 12,
		"map_scale_per_extra_player": 0.15,
		"enemy_count_per_extra_player": 0.25,
		"enemy_hp_per_extra_player": 0.40,
		"enemy_dmg_per_extra_player": 0.10,
		"enable_extra_keyboard_players": true,
		"follow_p1_for_virtual_players": true,
		"bot_auto_select_menus": true,
	}


func _register_options() -> void:
	if _registered:
		return
	var mod_options = _get_mod_options_manager()
	if mod_options == null:
		ModLoaderLog.info("ModOptions not found - using built-in defaults", MOD_ID)
		_registered = true
		return

	var config = {
		"tab_title": "8P+ Co-op",
		"info_text": "Configure 5-16+ player shared-map co-op, arena size scaling after 4 players, enemy difficulty scaling after 4 players, and extra keyboard/virtual player controls (F5 = Add Player, F6 = Remove Player, Tab = Cycle Active Menu Player, F9 = Ready All Virtual Players).",
		"options": [
			{
				"type": "slider",
				"id": "max_players",
				"label": "Max Players Allowed (4 - 16)",
				"min": 4.0,
				"max": 16.0,
				"step": 1.0,
				"default": 12.0,
				"display_as_integer": true
			},
			{
				"type": "slider",
				"id": "map_scale_per_extra_player",
				"label": "Map Size Scale per Player > 4 (+0.15 = +15% per extra player)",
				"min": 0.0,
				"max": 0.50,
				"step": 0.05,
				"default": 0.15
			},
			{
				"type": "slider",
				"id": "enemy_count_per_extra_player",
				"label": "Extra Enemy Count Multiplier per Player > 4",
				"min": 0.0,
				"max": 1.0,
				"step": 0.05,
				"default": 0.25
			},
			{
				"type": "slider",
				"id": "enemy_hp_per_extra_player",
				"label": "Extra Enemy HP Multiplier per Player > 4",
				"min": 0.0,
				"max": 1.50,
				"step": 0.05,
				"default": 0.40
			},
			{
				"type": "slider",
				"id": "enemy_dmg_per_extra_player",
				"label": "Extra Enemy Damage Multiplier per Player > 4",
				"min": 0.0,
				"max": 1.0,
				"step": 0.05,
				"default": 0.10
			},
			{
				"type": "toggle",
				"id": "enable_extra_keyboard_players",
				"label": "Enable Split-Keyboard & F5/F6 Extra Player Hotkeys",
				"default": true
			},
			{
				"type": "toggle",
				"id": "follow_p1_for_virtual_players",
				"label": "Virtual Players (F5) Basic Bot AI in Waves (Dodge, Loot & Follow)",
				"default": true
			},
			{
				"type": "toggle",
				"id": "bot_auto_select_menus",
				"label": "Virtual Players (F5) Auto-Select Level-Ups, Chest Items & Shop",
				"default": true
			}
		]
	}

	mod_options.register_mod_options(MOD_ID, config)
	_load_all_values(mod_options)
	mod_options.connect("config_changed", self, "_on_config_changed")
	_registered = true
	ModLoaderLog.info("Registered options with ModOptions", MOD_ID)


func _get_mod_options_manager():
	var root = get_tree().get_root()
	if root == null:
		return null
	var mod_loader = root.get_node_or_null("ModLoader")
	if mod_loader == null:
		return null
	var mod_options_mod = mod_loader.get_node_or_null("Oudstand-ModOptions")
	if mod_options_mod == null:
		return null
	return mod_options_mod.get_node_or_null("ModOptions")


func _load_all_values(mod_options) -> void:
	var defaults = _default_values()
	for key in defaults.keys():
		var val = mod_options.get_value(MOD_ID, key)
		_options_values[key] = val if val != null else defaults[key]


func _on_config_changed(mod_id: String, option_id: String, _new_value) -> void:
	if mod_id != MOD_ID:
		return
	var mod_options = _get_mod_options_manager()
	if mod_options != null:
		var defaults = _default_values()
		var val = mod_options.get_value(MOD_ID, option_id)
		_options_values[option_id] = val if val != null else defaults.get(option_id)
	emit_signal("config_changed", option_id, get_val(option_id))


func get_val(key: String):
	return _options_values.get(key, _default_values().get(key))


func get_max_players() -> int:
	return int(clamp(int(get_val("max_players")), 4, 16))


func get_map_scale_per_extra_player() -> float:
	return float(get_val("map_scale_per_extra_player"))


func get_enemy_count_per_extra_player() -> float:
	return float(get_val("enemy_count_per_extra_player"))


func get_enemy_hp_per_extra_player() -> float:
	return float(get_val("enemy_hp_per_extra_player"))


func get_enemy_dmg_per_extra_player() -> float:
	return float(get_val("enemy_dmg_per_extra_player"))


func is_extra_keyboard_enabled() -> bool:
	return bool(get_val("enable_extra_keyboard_players"))


func is_follow_p1_enabled() -> bool:
	return bool(get_val("follow_p1_for_virtual_players"))


func is_auto_menu_bots_enabled() -> bool:
	return bool(get_val("bot_auto_select_menus"))

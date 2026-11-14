extends Node

const MOD_ID = "Brotato8P-MorePlayers"
const MOD_DIR = "Brotato8P-MorePlayers"

const AUTOLOADS = [
	["MPConfig", "autoloads/more_players_config.gd"],
	["MPService", "autoloads/more_players_service.gd"],
]

const EXTENSIONS = [
	"coop_service_ext.gd",
	"input_service_ext.gd",
	"run_data_ext.gd",
	"utils_ext.gd",
	"temp_stats_ext.gd",
	"linked_stats_ext.gd",
	"zone_service_ext.gd",
	"entity_service_ext.gd",
	"popup_manager_ext.gd",
	"base_selection_ext.gd",
	"character_selection_ext.gd",
	"weapon_selection_ext.gd",
	"difficulty_selection_ext.gd",
	"entity_spawner_ext.gd",
	"player_movement_behavior_ext.gd",
	"main_ext.gd",
	"upgrades_ui_ext.gd",
	"base_shop_ext.gd",
	"coop_shop_ext.gd",
	"coop_player_selector_ext.gd",
	"coop_end_run_ext.gd",
]


func _init() -> void:
	var mod_dir_path = ModLoaderMod.get_unpacked_dir().plus_file(MOD_DIR)
	_setup_autoloads(mod_dir_path)
	_install_extensions(mod_dir_path)
	ModLoaderLog.info("Init done", MOD_ID)


func _ready() -> void:
	ModLoaderLog.info("Ready", MOD_ID)


func _setup_autoloads(mod_dir_path: String) -> void:
	for entry in AUTOLOADS:
		var node_name: String = entry[0]
		var rel_path: String = entry[1]
		var full_path: String = mod_dir_path.plus_file(rel_path)
		var script = load(full_path)
		if script == null:
			ModLoaderLog.error("Missing autoload script: %s" % full_path, MOD_ID)
			continue
		var node = script.new()
		node.name = node_name
		add_child(node)


func _install_extensions(mod_dir_path: String) -> void:
	var ext_dir = mod_dir_path.plus_file("extensions")
	for ext_file in EXTENSIONS:
		ModLoaderMod.install_script_extension(ext_dir.plus_file(ext_file))

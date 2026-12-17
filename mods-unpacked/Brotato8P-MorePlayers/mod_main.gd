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
	"progress_data_loader_v3_ext.gd",
	"debug_service_ext.gd",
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
	"stats_manager_ext.gd",
	"player_movement_behavior_ext.gd",
	"main_ext.gd",
	"upgrades_ui_ext.gd",
	"base_shop_ext.gd",
	"coop_shop_ext.gd",
	"coop_resume_ext.gd",
	"coop_player_selector_ext.gd",
	"coop_end_run_ext.gd",
	"gpe_spawner_ext.gd",
	"bullets_generator_ext.gd",
	"generation_zone_manager_ext.gd",
	"sprite_destructible_ext.gd",
]


func _init() -> void:
	if _try_relaunch_without_steam_4p_controller_limit():
		return
	var mod_dir_path = ModLoaderMod.get_unpacked_dir().plus_file(MOD_DIR)
	_setup_autoloads(mod_dir_path)
	_install_extensions(mod_dir_path)
	ModLoaderLog.info("Init done", MOD_ID)


func _try_relaunch_without_steam_4p_controller_limit() -> bool:
	if OS.get_name() != "Windows":
		return false
	if OS.get_environment("BROTATO_8P_SDL_READY") == "1":
		return false

	var pads = Input.get_connected_joypads()
	var has_steam_virtual_pad := false
	for pad_id in pads:
		var guid = Input.get_joy_guid(int(pad_id)).to_lower()
		if "de280000ff11" in guid:
			has_steam_virtual_pad = true
			break

	var ignore_devs = OS.get_environment("SDL_GAMECONTROLLER_IGNORE_DEVICES")
	var rawinput = OS.get_environment("SDL_JOYSTICK_RAWINPUT")
	var corr = OS.get_environment("SDL_JOYSTICK_RAWINPUT_CORRELATE_XINPUT")
	var needs_rawinput_unlock: bool = (pads.size() >= 4) and (rawinput != "1" or corr != "0")
	var needs_steam_unlock: bool = has_steam_virtual_pad or (ignore_devs != "")
	if not needs_rawinput_unlock and not needs_steam_unlock:
		return false

	ModLoaderLog.info("Relaunching with SDL raw multi-controller environment (bypassing Windows/Steam 4-XInput-slot limit)...", MOD_ID)
	OS.set_environment("BROTATO_8P_SDL_READY", "1")
	OS.set_environment("SteamAppId", "1942280")
	OS.set_environment("SteamGameId", "1942280")
	OS.set_environment("SDL_GAMECONTROLLER_ALLOW_STEAM_VIRTUAL_GAMEPAD", "0")
	OS.set_environment("SDL_GAMECONTROLLER_IGNORE_DEVICES", "")
	OS.set_environment("SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT", "")
	OS.set_environment("SDL_JOYSTICK_RAWINPUT", "1")
	OS.set_environment("SDL_JOYSTICK_RAWINPUT_CORRELATE_XINPUT", "0")

	var exe_path = OS.get_executable_path()
	var quoted_args := []
	for arg in OS.get_cmdline_args():
		var s := str(arg).replace("\"", "\\\"")
		quoted_args.push_back("\"%s\"" % s)
	var args_str := ""
	if quoted_args.size() > 0:
		args_str = " " + PoolStringArray(quoted_args).join(" ")
	var cmd_str = "ping 127.0.0.1 -n 2 > nul && \"%s\"%s" % [exe_path, args_str]
	var _pid = OS.execute("cmd.exe", ["/c", cmd_str], false)
	OS.kill(OS.get_process_id())
	return true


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

extends "res://ui/menus/shop/coop_resume.gd"

const CAPACITY = 16


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _enter_tree() -> void:
	while ps_device_colors.size() < CAPACITY:
		ps_device_colors.push_back(4278767051)


func _ready() -> void:
	var mp = _get_mp_service()
	if mp != null:
		mp.show_toast("Hold Join for P1, or press F9 to resume remaining slots as Bots", 5.0)


func _input(event: InputEvent) -> void:
	if not RunData.is_coop_run:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F9:
		call_deferred("_auto_resume_remaining_players")
		get_tree().set_input_as_handled()


func _auto_resume_remaining_players() -> void:
	var mp = _get_mp_service()
	if mp == null or not is_inside_tree():
		return
	var target_count: int = RunData.get_player_count()
	ModLoaderLog.info("CoopResume: auto-resuming to target_count=%d (current=%d)" % [target_count, CoopService.connected_players.size()], mp.MOD_ID)
	var safety := 0
	while CoopService.connected_players.size() < target_count and safety < CAPACITY:
		safety += 1
		if not mp.add_virtual_player():
			break
	if is_inside_tree():
		mp.call_deferred("_sync_controlled_player_devices")

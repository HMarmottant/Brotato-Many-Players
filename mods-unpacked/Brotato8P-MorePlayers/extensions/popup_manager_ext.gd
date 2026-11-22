extends "res://ui/menus/global/popup_manager.gd"

const CAPACITY = 16

var _allowed_popup_players := {}
var _mouse_moved := false


func _get_mp_service() -> Node:
	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return null
	return tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")


func _is_coop_gated_scene() -> bool:
	if not RunData.is_coop_run or RunData.get_player_count() <= 1:
		return false
	var tree = get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var sname: String = tree.current_scene.name
	return sname == "CoopShop" or sname == "CoopEndRun"


func _is_popup_allowed(player_index: int) -> bool:
	if not _is_coop_gated_scene():
		return true
	var mp = _get_mp_service()
	if mp != null and mp.is_player_bot(player_index):
		return false
	return bool(_allowed_popup_players.get(player_index, false)) or _mouse_moved


func _hide_player_popups(player_index: int) -> void:
	if player_index >= 0 and player_index < _item_popups.size() and is_instance_valid(_item_popups[player_index]) and _item_popups[player_index].visible:
		_item_popups[player_index].hide()
	if player_index >= 0 and player_index < _stat_popups.size() and is_instance_valid(_stat_popups[player_index]) and _stat_popups[player_index].visible:
		_stat_popups[player_index].hide()


func _hide_all_uninteracted_popups() -> void:
	if not _is_coop_gated_scene():
		return
	var cap: int = int(max(_item_popups.size(), _stat_popups.size()))
	for i in range(cap):
		if not _is_popup_allowed(i):
			_hide_player_popups(i)


func _enter_tree() -> void:
	_allowed_popup_players.clear()
	_mouse_moved = false
	_ensure_capacity(CAPACITY)


func _ready() -> void:
	set_process_input(true)
	set_process(true)
	call_deferred("_hide_all_uninteracted_popups")


func _process(_delta: float) -> void:
	_hide_all_uninteracted_popups()


func _input(event: InputEvent) -> void:
	if not _is_coop_gated_scene():
		return
	var mp = _get_mp_service()
	if mp != null and mp.is_syncing_virtual_devices:
		return

	if event is InputEventMouseMotion:
		if event.relative.length_squared() > 0.1:
			_mouse_moved = true
		return

	if event is InputEventMouseButton and event.pressed:
		_mouse_moved = true
		for pi in range(RunData.get_player_count()):
			if CoopService.get_remapped_player_device(pi) == CoopService.KEYBOARD_REMAPPED_DEVICE_ID:
				if mp == null or not mp.is_player_bot(pi):
					_allowed_popup_players[pi] = true
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.scancode in [KEY_TAB, KEY_F5, KEY_F6, KEY_F9]:
			return
		for pi in range(RunData.get_player_count()):
			var dev: int = CoopService.get_remapped_player_device(pi)
			if dev == CoopService.KEYBOARD_REMAPPED_DEVICE_ID or (dev >= 8 and dev < 12):
				if mp == null or not mp.is_player_bot(pi):
					_allowed_popup_players[pi] = true
		return

	var is_joy_btn: bool = event is InputEventJoypadButton and event.pressed
	var is_joy_motion: bool = event is InputEventJoypadMotion and abs(event.axis_value) > 0.45
	if is_joy_btn or is_joy_motion:
		var remapped_dev: int = CoopService._remap_joypad_device(event.device)
		for pi in range(RunData.get_player_count()):
			if CoopService.get_remapped_player_device(pi) == remapped_dev:
				if mp == null or not mp.is_player_bot(pi):
					_allowed_popup_players[pi] = true
				break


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
	if _is_coop_gated_scene() and not _is_popup_allowed(player_index) and is_instance_valid(item_popup):
		item_popup.hide()


func add_stat_popup(stat_popup: StatPopup, player_index: int) -> void:
	_ensure_capacity(max(CAPACITY, player_index + 1))
	.add_stat_popup(stat_popup, player_index)
	if _is_coop_gated_scene() and not _is_popup_allowed(player_index) and is_instance_valid(stat_popup):
		stat_popup.hide()


func reset_focus(player_index: int) -> void:
	_ensure_capacity(max(CAPACITY, player_index + 1))
	.reset_focus(player_index)

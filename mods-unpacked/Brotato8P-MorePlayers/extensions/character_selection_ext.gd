extends "res://ui/menus/run/character_selection.gd"

const CHAR_SEL_CAPACITY = 16

var _extra_coop_join_panels := []
var _extra_locked_panels := []


func _enter_tree() -> void:
	while _player_characters.size() < CHAR_SEL_CAPACITY:
		_player_characters.push_back(null)
	while ps_device_colors.size() < CHAR_SEL_CAPACITY:
		ps_device_colors.push_back(4278767051)

	var mp = _get_mp_service()
	if mp == null:
		return

	var join4 = get_node_or_null("%CoopJoinPanel4")
	var locked4 = get_node_or_null("%LockedPanel4")

	_extra_coop_join_panels.clear()
	_extra_locked_panels.clear()

	for i in range(5, CHAR_SEL_CAPACITY + 1):
		if join4 != null:
			var j_clone = mp.clone_indexed_control(self, join4, "CoopJoinPanel", i, true)
			if j_clone != null:
				j_clone.visible = false
				_extra_coop_join_panels.push_back(j_clone)
		if locked4 != null:
			var l_clone = mp.clone_indexed_control(self, locked4, "LockedPanel", i, true)
			if l_clone != null:
				l_clone.visible = false
				_extra_locked_panels.push_back(l_clone)


func _get_coop_join_panels() -> Array:
	var ret := [_coop_join_panel1, _coop_join_panel2, _coop_join_panel3, _coop_join_panel4]
	for j in _extra_coop_join_panels:
		if is_instance_valid(j):
			ret.push_back(j)
	var max_p: int = int(min(ret.size(), CoopService.get_max_players()))
	ret.resize(max_p)
	return ret


func _get_locked_panels() -> Array:
	var ret := [_locked_panel1, _locked_panel2, _locked_panel3, _locked_panel4]
	for l in _extra_locked_panels:
		if is_instance_valid(l):
			ret.push_back(l)
	var max_p: int = int(min(ret.size(), CoopService.get_max_players()))
	ret.resize(max_p)
	return ret


func _play_mode_init(mode: int, initialize: bool) -> void:
	._play_mode_init(mode, initialize)
	_update_character_selection_player_count_ui()


func _update_character_selection_player_count_ui() -> void:
	._update_character_selection_player_count_ui()

	var player_count: int = RunData.get_real_player_count() if RunData.has_method("get_real_player_count") else RunData.get_player_count()
	var max_p: int = CoopService.get_max_players()
	var connected_joypads: int = Input.get_connected_joypads().size()
	var min_slots: int = 5 if max_p > 4 else 4
	var visible_slots: int = int(min(max_p, max(min_slots, max(connected_joypads + 1, player_count + 1))))

	var coop_join_panels := _get_coop_join_panels()
	for player_index in range(coop_join_panels.size()):
		var is_player_connected := player_index < player_count
		var coop_join_panel = coop_join_panels[player_index]
		if coop_join_panel != null:
			coop_join_panel.visible = RunData.is_coop_run and (not is_player_connected) and (player_index < visible_slots)

	_apply_dynamic_panel_widths(visible_slots if RunData.is_coop_run else 1)


func _apply_dynamic_panel_widths(visible_slots: int) -> void:
	var panels := _get_panels()
	var join_panels := _get_coop_join_panels()
	var locked_panels := _get_locked_panels()

	var hbox = _panel1.get_parent() if _panel1 != null else null
	if hbox is HBoxContainer:
		hbox.add_constant_override("separation", 4 if visible_slots > 4 else 12)

	var slot_w := 350.0
	if visible_slots > 4:
		slot_w = max(96.0, floor((1820.0 - float(visible_slots - 1) * 4.0) / float(visible_slots)))

	for panel in panels:
		if panel == null:
			continue
		if not RunData.is_coop_run:
			panel._small(false)
			panel.rect_min_size.x = 0
		elif visible_slots <= 4:
			panel._small(true)
			panel.rect_min_size.x = 0
			if "_scroll_name" in panel and panel._scroll_name != null:
				panel._scroll_name.rect_min_size.x = 225
		else:
			panel._small(true)
			panel.rect_min_size.x = slot_w
			if "_leftPanel" in panel and panel._leftPanel != null:
				panel._leftPanel.rect_min_size.x = min(200.0, slot_w)
			if "_rightPanel" in panel and panel._rightPanel != null:
				panel._rightPanel.rect_min_size.x = min(350.0, slot_w)
			if "_scroll_name" in panel and panel._scroll_name != null:
				panel._scroll_name.rect_min_size.x = max(60.0, slot_w - 24.0)

	for jp in join_panels:
		if jp != null:
			jp.rect_min_size.x = min(300.0, slot_w) if visible_slots > 4 else 300.0

	for lp in locked_panels:
		if lp != null:
			lp.rect_min_size.x = min(300.0, slot_w) if visible_slots > 4 else 300.0

	if RunData.is_coop_run and hbox is HBoxContainer:
		_center_coop_panels_hbox(hbox)
		call_deferred("_center_coop_panels_hbox", hbox)


func _process(_delta: float) -> void:
	if RunData.is_coop_run and _panel1 != null and is_instance_valid(_panel1):
		var hbox = _panel1.get_parent()
		if hbox is Control:
			_center_coop_panels_hbox(hbox)


func _center_coop_panels_hbox(hbox: Control) -> void:
	if hbox == null or not is_instance_valid(hbox):
		return
	var desc_cont = hbox.get_parent()
	if desc_cont == null or not is_instance_valid(desc_cont):
		return

	var avail_w := 1856.0
	var run_opts = desc_cont.get_node_or_null("RunOptionsPanel")
	if run_opts is Control and run_opts.visible:
		avail_w = max(600.0, 1856.0 - run_opts.rect_size.x - 47.0)
		var target_ro_x: float = 1856.0 - run_opts.rect_size.x
		if abs(run_opts.rect_position.x - target_ro_x) > 1.0:
			run_opts.rect_position.x = target_ro_x

	if hbox is HBoxContainer and hbox.alignment != BoxContainer.ALIGN_CENTER:
		hbox.alignment = BoxContainer.ALIGN_CENTER
	var nat_size: Vector2 = hbox.get_combined_minimum_size()
	var s: float = min(1.0, avail_w / max(1.0, nat_size.x))
	var target_size := Vector2(max(avail_w, nat_size.x), 500.0)
	var drawn_w: float = target_size.x * s
	var target_pos := Vector2((avail_w - drawn_w) * 0.5, (500.0 - 500.0 * s) * 0.5)
	if abs(hbox.rect_scale.x - s) > 0.002:
		hbox.rect_scale = Vector2(s, s)
	if hbox.rect_size.distance_to(target_size) > 1.0:
		hbox.rect_size = target_size
	if hbox.rect_position.distance_to(target_pos) > 1.0:
		hbox.rect_position = target_pos


func _on_ZoneSelectionButton_item_selected(index: int) -> void:
	._on_ZoneSelectionButton_item_selected(index)
	var panels := _get_panels()
	for i in range(4, panels.size()):
		if panels[i] != null and panels[i].has_method("_update_bg"):
			panels[i]._update_bg()


func _setup_zone(zone_id: int) -> void:
	._setup_zone(zone_id)
	var panels := _get_panels()
	for i in range(4, panels.size()):
		if panels[i] != null and panels[i].has_method("_update_bg"):
			panels[i]._update_bg()


func _on_CoopButton_focus_entered() -> void:
	var player_index = FocusEmulatorSignal.get_player_index(_coop_button)
	if player_index < 0:
		if RunData.is_coop_run and RunData.get_player_count() == 0 and _coop_button != null:
			_coop_button.release_focus()
		return
	._on_CoopButton_focus_entered()


func _input(event: InputEvent) -> void:
	if not RunData.is_coop_run:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F9:
		_auto_select_remaining_players()
		get_tree().set_input_as_handled()


func _auto_select_remaining_players() -> void:
	var p_count: int = RunData.get_player_count()
	if p_count <= 0:
		return
	var available_elements := []
	for displayed_element in displayed_elements[0]:
		if not displayed_element.is_locked and _get_item_disabled_update(displayed_element) == null:
			available_elements.push_back(displayed_element)
	if available_elements.empty():
		return

	var panels := _get_panels()
	for player_index in range(p_count):
		if _has_player_selected[player_index]:
			continue
		var character = Utils.get_rand_element(available_elements)
		_player_characters[player_index] = character
		if player_index < panels.size() and panels[player_index] != null:
			panels[player_index].visible = true
			panels[player_index].set_data(character, player_index)
		_set_selected_element(player_index)

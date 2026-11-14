extends "res://entities/units/movement_behaviors/player_movement_behavior.gd"


func get_movement() -> Vector2:
	var movement: Vector2 = .get_movement()
	if movement != Vector2.ZERO or not RunData.is_coop_run or _parent == null:
		return movement

	var tree = get_tree()
	if tree == null or tree.get_root() == null:
		return movement
	var mp = tree.get_root().get_node_or_null("ModLoader/Brotato8P-MorePlayers/MPService")
	if mp == null or not mp.is_follow_p1_enabled():
		return movement
	if not mp.virtual_devices.has(device):
		return movement
	if not ("_players_ref" in _parent) or _parent._players_ref == null or _parent._players_ref.empty():
		return movement

	var leader: Node2D = null
	for p in _parent._players_ref:
		if is_instance_valid(p) and not p.dead and p != _parent:
			leader = p
			break
	if leader == null:
		return movement

	var p_idx: int = _parent.player_index if "player_index" in _parent else 1
	var p_count: int = int(max(2, _parent._players_ref.size()))
	var angle: float = (TAU * float(p_idx)) / float(p_count)
	var target_pos: Vector2 = leader.global_position + Vector2(cos(angle), sin(angle)) * 95.0
	var diff: Vector2 = target_pos - _parent.global_position
	if diff.length() > 28.0:
		return diff.normalized()
	return Vector2.ZERO

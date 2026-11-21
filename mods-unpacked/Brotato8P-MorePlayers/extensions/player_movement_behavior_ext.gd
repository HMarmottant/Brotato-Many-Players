extends "res://entities/units/movement_behaviors/player_movement_behavior.gd"

var _bot_dir := Vector2.ZERO
var _dirs_16 := []
var _think_tick := 0
var _orbit_sign := 1.0
var _orbit_init := false
var _flip_cd := 0.0


func _ensure_dirs() -> void:
	if not _dirs_16.empty():
		return
	for i in range(16):
		var a: float = (TAU * float(i)) / 16.0
		_dirs_16.push_back(Vector2(cos(a), sin(a)))


static func _dist_sq_point_to_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var ab_sq: float = ab.length_squared()
	if ab_sq < 0.001:
		return p.distance_squared_to(a)
	var t: float = clamp((p - a).dot(ab) / ab_sq, 0.0, 1.0)
	var proj: Vector2 = a + ab * t
	return p.distance_squared_to(proj)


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
	var p_idx: int = _parent.player_index if "player_index" in _parent else -1
	if not mp.is_player_bot(p_idx):
		return movement

	_ensure_dirs()
	_think_tick += 1
	if not _orbit_init:
		_orbit_init = true
		_orbit_sign = 1.0 if (p_idx % 2 == 0) else -1.0
	if _flip_cd > 0.0:
		_flip_cd -= 0.016

	var hp_ratio := 1.0
	if "current_stats" in _parent and _parent.current_stats != null and "max_stats" in _parent and _parent.max_stats != null:
		hp_ratio = float(_parent.current_stats.health) / float(max(1, _parent.max_stats.health))
	var low_hp := hp_ratio < 0.70
	var critical_hp := hp_ratio < 0.45

	var my_pos: Vector2 = _parent.global_position
	var sc = tree.current_scene
	var has_bounds := ("_min_pos" in _parent and "_max_pos" in _parent)
	var mn: Vector2 = _parent._min_pos if has_bounds else Vector2(40, 50)
	var mx: Vector2 = _parent._max_pos if has_bounds else Vector2(2300, 1700)
	var arena_center: Vector2 = (mn + mx) * 0.5
	var from_center: Vector2 = my_pos - arena_center
	var to_center: Vector2 = (-from_center).normalized() if from_center.length_squared() > 400.0 else Vector2.ZERO
	var tangent: Vector2 = Vector2(-from_center.y, from_center.x).normalized() * _orbit_sign if from_center.length_squared() > 400.0 else Vector2(_orbit_sign, 0.0)

	# Gather nearby enemies (clean, proven Wave-18 steering)
	var near_enemies := []
	var min_enemy_dist := 99999.0
	var nearest_enemy_pos := Vector2.ZERO
	var front_block := 0
	if sc != null and "_entity_spawner" in sc and sc._entity_spawner != null and "enemies" in sc._entity_spawner:
		for enemy in sc._entity_spawner.enemies:
			if not is_instance_valid(enemy) or ("dead" in enemy and enemy.dead):
				continue
			var ep: Vector2 = enemy.global_position
			var d_sq: float = my_pos.distance_squared_to(ep)
			if d_sq < min_enemy_dist * min_enemy_dist:
				min_enemy_dist = sqrt(d_sq)
				nearest_enemy_pos = ep
			if d_sq < 380.0 * 380.0:
				near_enemies.push_back(ep)
				if "_current_movement" in enemy and enemy._current_movement is Vector2 and enemy._current_movement.length_squared() > 2500.0:
					near_enemies.push_back(ep + enemy._current_movement * 0.16)
				if d_sq < 185.0 * 185.0 and (ep - my_pos).normalized().dot(tangent) > 0.55:
					front_block += 1

	# Gather nearby enemy projectiles as future ray segments [start, end]
	var near_proj_segs := []
	var min_proj_dist_sq := 99999999.0
	if sc != null and "_enemy_projectiles" in sc and sc._enemy_projectiles != null:
		for proj in sc._enemy_projectiles.get_children():
			if not is_instance_valid(proj) or not ("global_position" in proj):
				continue
			var pp: Vector2 = proj.global_position
			var pd_sq: float = my_pos.distance_squared_to(pp)
			if pd_sq > 380.0 * 380.0:
				continue
			if pd_sq < min_proj_dist_sq:
				min_proj_dist_sq = pd_sq
			var pv := Vector2.ZERO
			if "_velocity" in proj:
				pv = proj._velocity
			elif "velocity" in proj:
				pv = proj.velocity
			near_proj_segs.push_back([pp, pp + pv * 0.50])

	# Only throttle when completely safe (no nearby enemies AND no nearby projectiles)
	if not low_hp and min_enemy_dist > 260.0 and min_proj_dist_sq > 260.0 * 260.0 and _bot_dir != Vector2.ZERO and ((_think_tick + p_idx) % 2 != 0):
		return _bot_dir

	if front_block >= 7 and _flip_cd <= 0.0:
		_orbit_sign = -_orbit_sign
		tangent = -tangent
		_flip_cd = 1.6

	# Gather nearby red-X spawn indicators
	var near_births := []
	if sc != null and "_births_container" in sc and sc._births_container != null:
		for b in sc._births_container.get_children():
			if is_instance_valid(b) and "global_position" in b:
				var bp: Vector2 = b.global_position
				if my_pos.distance_squared_to(bp) < 200.0 * 200.0:
					near_births.push_back(bp)

	# Soft player-to-player spread so bots don't clump and die simultaneously
	var spread_vec := Vector2.ZERO
	if sc != null and "_players" in sc and sc._players != null:
		for other in sc._players:
			if not is_instance_valid(other) or other == _parent or ("dead" in other and other.dead):
				continue
			var diff: Vector2 = my_pos - other.global_position
			var od_sq: float = diff.length_squared()
			if od_sq > 1.0 and od_sq < 130.0 * 130.0:
				var od: float = sqrt(od_sq)
				spread_vec += (diff / od) * ((130.0 - od) / 130.0)
	if spread_vec.length_squared() > 0.01:
		spread_vec = spread_vec.normalized()

	# Find best objective direction (healing fruit > crate > gold > engage)
	var obj_dir := Vector2.ZERO
	var obj_weight := 0.0
	if sc != null and "_consumables" in sc and sc._consumables != null:
		var best_c_score := 0.0
		for c_node in sc._consumables:
			if not is_instance_valid(c_node) or not ("global_position" in c_node):
				continue
			var to_c: Vector2 = c_node.global_position - my_pos
			var cd_sq: float = to_c.length_squared()
			if cd_sq < 16.0 or cd_sq > 740.0 * 740.0:
				continue
			var c_hash: int = -1
			if "consumable_data" in c_node and c_node.consumable_data != null and "my_id_hash" in c_node.consumable_data:
				c_hash = c_node.consumable_data.my_id_hash
			var is_crate: bool = (c_hash == Keys.consumable_item_box_hash or c_hash == Keys.consumable_legendary_item_box_hash)
			var is_fruit: bool = (c_hash == Keys.consumable_fruit_hash)
			if is_fruit and hp_ratio >= 0.90:
				continue
			if not is_crate and not is_fruit:
				continue
			var cd: float = sqrt(cd_sq)
			var prio: float = 195.0 if is_crate else ((1.0 - hp_ratio) * 440.0 + 90.0)
			var sc_val: float = prio * (1.0 - cd / 820.0)
			if sc_val > best_c_score:
				best_c_score = sc_val
				obj_dir = to_c / cd
				obj_weight = sc_val

	if not critical_hp and obj_weight < 40.0 and min_enemy_dist > 135.0 and near_enemies.size() < 12 and sc != null and "_active_golds" in sc:
		var best_g_sq := 520.0 * 520.0
		for g in sc._active_golds:
			if not is_instance_valid(g):
				continue
			var to_g: Vector2 = g.global_position - my_pos
			var gd_sq: float = to_g.length_squared()
			if gd_sq > 16.0 and gd_sq < best_g_sq:
				best_g_sq = gd_sq
				obj_dir = to_g.normalized()
				obj_weight = 115.0

	if not low_hp and obj_weight < 30.0 and min_enemy_dist > 250.0 and min_enemy_dist < 9000.0:
		obj_dir = (nearest_enemy_pos - my_pos).normalized()
		obj_weight = 75.0

	# Capped MAX-MIN CLEARANCE 16-Direction Context Steering
	var safe_e1: float = 172.0 if low_hp else 130.0
	var safe_e2: float = 198.0 if low_hp else 152.0
	var near_wall: bool = has_bounds and (min(my_pos.x - mn.x, mx.x - my_pos.x) < 200.0 or min(my_pos.y - mn.y, mx.y - my_pos.y) < 200.0)
	var best_dir := Vector2.ZERO
	var best_score := -9999999.0

	for dir in _dirs_16:
		var p0: Vector2 = my_pos + dir * 22.0
		var p1: Vector2 = my_pos + dir * 48.0
		var p2: Vector2 = my_pos + dir * 105.0

		# 1. Minimum clearance from ANY enemy at p1, p2 + direct head-on block at p0 (22px)
		var min_e1_sq := safe_e1 * safe_e1
		var min_e2_sq := safe_e2 * safe_e2
		var crowd_pen := 0.0
		var head_on_pen := 0.0
		for ep in near_enemies:
			if p0.distance_squared_to(ep) < 34.0 * 34.0:
				head_on_pen += 1200.0
			var d1_sq: float = p1.distance_squared_to(ep)
			if d1_sq < min_e1_sq:
				min_e1_sq = d1_sq
			if d1_sq < 140.0 * 140.0:
				crowd_pen += 1.0
			var d2_sq: float = p2.distance_squared_to(ep)
			if d2_sq < min_e2_sq:
				min_e2_sq = d2_sq

		var min_e1: float = sqrt(min_e1_sq)
		var min_e2: float = sqrt(min_e2_sq)

		var score: float = -head_on_pen
		if min_e1 < safe_e1:
			score -= (safe_e1 - min_e1) * 8.0
		if min_e1 < 72.0:
			score -= (72.0 - min_e1) * 60.0
		if min_e2 < safe_e2:
			score -= (safe_e2 - min_e2) * 3.2
		score -= min(crowd_pen, 8.0) * 18.0

		# 2. TRUE Projectile Ray-Line Avoidance (steps perpendicular to incoming bullets!)
		var min_p1_sq := 115.0 * 115.0
		var min_p2_sq := 90.0 * 90.0
		for seg in near_proj_segs:
			var dp1_sq: float = _dist_sq_point_to_seg(p1, seg[0], seg[1])
			if dp1_sq < min_p1_sq:
				min_p1_sq = dp1_sq
			var dp2_sq: float = _dist_sq_point_to_seg(p2, seg[0], seg[1])
			if dp2_sq < min_p2_sq:
				min_p2_sq = dp2_sq
		var min_p1: float = sqrt(min_p1_sq)
		var min_p2: float = sqrt(min_p2_sq)
		if min_p1 < 108.0:
			score -= (108.0 - min_p1) * 38.0
		if min_p1 < 58.0:
			score -= (58.0 - min_p1) * 110.0
		if min_p2 < 88.0:
			score -= (88.0 - min_p2) * 16.0

		# 3. Red-X spawn avoidance
		for bp in near_births:
			var db1_sq: float = p1.distance_squared_to(bp)
			if db1_sq < 115.0 * 115.0:
				score -= (115.0 - sqrt(db1_sq)) * 7.5

		# 4. Arena wall & corner avoidance + center-escape bias when pressured near a wall
		if has_bounds and mx.x > mn.x + 300.0 and mx.y > mn.y + 300.0:
			var dx_wall: float = min(p2.x - mn.x, mx.x - p2.x)
			var dy_wall: float = min(p2.y - mn.y, mx.y - p2.y)
			if dx_wall < 145.0:
				score -= (145.0 - dx_wall) * 9.5
			if dy_wall < 145.0:
				score -= (145.0 - dy_wall) * 9.5
			if dx_wall < 55.0:
				score -= (55.0 - dx_wall) * 50.0
			if dy_wall < 55.0:
				score -= (55.0 - dy_wall) * 50.0
			if near_wall and min_enemy_dist < 160.0:
				score += dir.dot(to_center) * 85.0

		# 5. Objective + tangent + player spread + continuity
		if obj_weight > 0.0:
			score += dir.dot(obj_dir) * obj_weight
		score += dir.dot(tangent) * 55.0
		if spread_vec != Vector2.ZERO:
			score += dir.dot(spread_vec) * 42.0
		if _bot_dir != Vector2.ZERO:
			score += dir.dot(_bot_dir) * 38.0

		if score > best_score:
			best_score = score
			best_dir = dir

	_bot_dir = best_dir if _bot_dir == Vector2.ZERO else _bot_dir.linear_interpolate(best_dir, 0.65).normalized()
	return _bot_dir

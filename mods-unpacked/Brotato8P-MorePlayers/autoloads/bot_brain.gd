extends Reference

# Smart Brotato Bot Decision Engine for UpgradesUI (Level-Up & Chests) and CoopShop.
# Evaluates character archetype, weapon set synergy, combining potential, and survivability deficits.


static func get_player_archetype(player_index: int) -> String:
	var ch = RunData.get_player_character(player_index)
	var cid: String = str(ch.my_id) if (ch != null and "my_id" in ch) else ""
	if cid in ["character_engineer", "character_builder", "character_old", "character_explorer", "character_streamer"]:
		return "engineering"
	if cid in ["character_mage", "character_technomage", "character_elemental"]:
		return "elemental"
	if cid in ["character_ranger", "character_hunter", "character_soldier", "character_cyborg", "character_renegade"]:
		return "ranged"
	if cid in ["character_brawler", "character_wildling", "character_gladiator", "character_knight", "character_masochist", "character_crazy", "character_loud", "character_mutant"]:
		return "melee"

	var weapons: Array = RunData.get_player_weapons(player_index)
	var melee_c := 0
	var ranged_c := 0
	var elem_c := 0
	var eng_c := 0
	for w in weapons:
		if w == null:
			continue
		if "type" in w:
			if int(w.type) == WeaponType.MELEE:
				melee_c += 1
			else:
				ranged_c += 1
		if "stats" in w and w.stats != null and "scaling_stats" in w.stats:
			for sc_pair in w.stats.scaling_stats:
				if sc_pair is Array and sc_pair.size() > 0:
					var sk = str(sc_pair[0])
					if "elemental" in sk:
						elem_c += 1
					elif "engineering" in sk:
						eng_c += 1
	if eng_c >= 2:
		return "engineering"
	if elem_c >= 2:
		return "elemental"
	if melee_c > ranged_c + 1:
		return "melee"
	return "ranged"


static func _get_stat_safe(stat_hash: int, player_index: int) -> float:
	if Utils.has_method("get_stat"):
		return float(Utils.get_stat(stat_hash, player_index))
	return 0.0


static func build_profile(player_index: int) -> Dictionary:
	var wave: int = max(1, RunData.current_wave)
	var ch = RunData.get_player_character(player_index)
	var cid: String = str(ch.my_id) if (ch != null and "my_id" in ch) else ""
	var arch: String = get_player_archetype(player_index)
	var weapons: Array = RunData.get_player_weapons(player_index)
	var max_weps: int = 24 if cid == "character_baby" else (12 if cid == "character_multitasker" else 6)
	var wep_ids := {}
	var wep_id_tiers := {}
	var wep_sets := {}
	var min_tier := 4
	for w in weapons:
		if w == null:
			continue
		var wid: String = str(w.my_id) if "my_id" in w else ""
		var wt: int = int(w.tier) if "tier" in w else 0
		if wt < min_tier:
			min_tier = wt
		if wid != "":
			wep_ids[wid] = int(wep_ids.get(wid, 0)) + 1
			var tk := "%s_%d" % [wid, wt]
			wep_id_tiers[tk] = int(wep_id_tiers.get(tk, 0)) + 1
		if "sets" in w and w.sets != null:
			for s in w.sets:
				if s != null and "my_id" in s:
					wep_sets[str(s.my_id)] = int(wep_sets.get(str(s.my_id), 0)) + 1
	if weapons.empty():
		min_tier = 0
	return {
		"wave": wave,
		"cid": cid,
		"arch": arch,
		"wep_count": weapons.size(),
		"max_weps": max_weps,
		"wep_ids": wep_ids,
		"wep_id_tiers": wep_id_tiers,
		"wep_sets": wep_sets,
		"min_tier": min_tier,
		"max_hp": _get_stat_safe(Keys.stat_max_hp_hash, player_index),
		"armor": _get_stat_safe(Keys.stat_armor_hash, player_index),
		"dodge": _get_stat_safe(Keys.stat_dodge_hash, player_index),
		"hp_regen": _get_stat_safe(Keys.stat_hp_regeneration_hash, player_index),
		"lifesteal": _get_stat_safe(Keys.stat_lifesteal_hash, player_index),
		"speed": _get_stat_safe(Keys.stat_speed_hash, player_index),
		"attack_speed": _get_stat_safe(Keys.stat_attack_speed_hash, player_index),
		"percent_damage": _get_stat_safe(Keys.stat_percent_damage_hash, player_index),
		"harvesting": _get_stat_safe(Keys.stat_harvesting_hash, player_index),
	}


static func _hash_of(prop_name: String) -> int:
	if prop_name in Keys:
		return int(Keys.get(prop_name))
	return -999999


static func score_effect(eff, prof: Dictionary) -> float:
	if eff == null:
		return 0.0
	var kh: int = int(eff.key_hash) if "key_hash" in eff else -1
	var k: String = str(eff.key) if "key" in eff else ""
	var v: float = float(eff.value) if ("value" in eff and (typeof(eff.value) == TYPE_INT or typeof(eff.value) == TYPE_REAL)) else 0.0
	var wave: int = prof["wave"]
	var arch: String = prof["arch"]
	var cid: String = prof["cid"]

	if kh == Keys.stat_max_hp_hash or k == "stat_max_hp":
		if v < 0.0:
			return v * 15.0
		var target_hp: float = 40.0 + float(wave) * 5.0
		var mult: float = 15.5 if (prof["max_hp"] < target_hp or cid == "character_masochist" or cid == "character_ghost") else 4.5
		return v * mult
	elif kh == Keys.stat_armor_hash or k == "stat_armor":
		if cid == "character_ghost":
			return 0.0
		if v < 0.0:
			return v * 26.0
		var target_arm: float = min(22.0, 3.0 + float(wave) * 1.1)
		var mult_a: float = 32.0 if (prof["armor"] < target_arm or cid == "character_masochist") else 10.0
		return v * mult_a
	elif kh == Keys.stat_dodge_hash or k == "stat_dodge":
		if v < 0.0:
			return v * 10.0
		var dodge_cap: float = 90.0 if cid == "character_ghost" else 60.0
		if prof["dodge"] >= dodge_cap:
			return v * 0.1
		var target_dodge: float = min(dodge_cap, 18.0 + float(wave) * 3.0)
		return v * (9.5 if prof["dodge"] < target_dodge else 3.0)
	elif kh == Keys.stat_hp_regeneration_hash or k == "stat_hp_regeneration" or k == "stat_hp_regen":
		if v < 0.0:
			return v * 14.0
		var target_reg: float = 5.0 + float(wave) * 1.3
		return v * (15.5 if prof["hp_regen"] < target_reg else 5.0)
	elif kh == Keys.stat_lifesteal_hash or k == "stat_lifesteal":
		if v < 0.0:
			return v * 10.0
		var target_ls: float = 7.0 + float(wave) * 0.9
		return v * (13.0 if prof["lifesteal"] < target_ls else 3.5)
	elif kh == Keys.stat_speed_hash or k == "stat_speed":
		if v < 0.0:
			return v * (40.0 if prof["speed"] < 14.0 else 18.0)
		if prof["speed"] < 20.0:
			return v * 12.5
		elif prof["speed"] < 34.0:
			return v * 4.5
		return v * 0.8
	elif kh == Keys.stat_attack_speed_hash or k == "stat_attack_speed":
		if v < 0.0:
			return v * 6.0
		var target_as: float = 35.0 + float(wave) * 3.0
		return v * (5.8 if prof["attack_speed"] < target_as else 3.5)
	elif kh == Keys.stat_percent_damage_hash or k == "stat_percent_damage":
		if v < 0.0:
			return v * 6.5
		return v * 5.6
	elif kh == _hash_of("stat_crit_chance_hash") or k == "stat_crit_chance":
		return v * (3.2 if v > 0.0 else 2.5)
	elif kh == _hash_of("stat_melee_damage_hash") or k == "stat_melee_damage":
		if arch == "melee":
			return v * (15.0 if v > 0.0 else 18.0)
		return v * (0.5 if v > 0.0 else 0.0)
	elif kh == _hash_of("stat_ranged_damage_hash") or k == "stat_ranged_damage":
		if arch == "ranged":
			return v * (28.0 if v > 0.0 else 32.0)
		return v * (0.5 if v > 0.0 else 0.0)
	elif kh == _hash_of("stat_elemental_damage_hash") or k == "stat_elemental_damage":
		if arch == "elemental":
			return v * (28.0 if v > 0.0 else 32.0)
		return v * (0.5 if v > 0.0 else 0.0)
	elif kh == _hash_of("stat_engineering_hash") or k == "stat_engineering":
		if arch == "engineering":
			return v * (30.0 if v > 0.0 else 34.0)
		return v * (1.0 if v > 0.0 else 0.0)
	elif kh == Keys.stat_harvesting_hash or k == "stat_harvesting":
		if wave <= 6:
			return v * (4.5 if v > 0.0 else 3.5)
		elif wave <= 12:
			return v * (1.8 if v > 0.0 else 1.0)
		return v * 0.2
	elif kh == _hash_of("stat_luck_hash") or k == "stat_luck":
		return v * (1.6 if v > 0.0 else 1.0)
	elif kh == _hash_of("stat_range_hash") or k == "stat_range":
		return v * (0.25 if v > 0.0 else 0.35)
	elif "consumable_heal" in k or "heal" in k or "tree" in k or "turret" in k or "bounce" in k or "piercing" in k or "explosion" in k or "burn" in k:
		return 16.0 if v >= 0.0 else -12.0
	elif "enemy" in k and v > 0.0:
		return -18.0
	return 0.0


const BLACKLIST_ITEMS = [
	"item_weird_ghost",
	"item_bait",
	"item_blood_donation",
	"item_bloody_hand",
	"item_torture",
	"item_white_flag",
	"item_corrupted_shard",
	"item_fish_hook",
	"item_black_flag",
	"item_cursed_pearl",
	"item_glass_cannon",
	"item_peacock",
	"item_celery_tea",
]

const STRONG_WEAPONS = [
	"weapon_smg",
	"weapon_slingshot",
	"weapon_stick",
	"weapon_spear",
	"weapon_wrench",
	"weapon_screwdriver",
	"weapon_double_barrel_shotgun",
	"weapon_shredder",
	"weapon_chopper",
	"weapon_lightning_shiv",
	"weapon_medical_gun",
	"weapon_revolver",
	"weapon_pistol",
	"weapon_laser_gun",
	"weapon_crossbow",
	"weapon_sniper_gun",
	"weapon_minigun",
	"weapon_rocket_launcher",
	"weapon_nuclear_launcher",
	"weapon_gatling_laser",
	"weapon_chain_gun",
	"weapon_flamethrower",
	"weapon_plasma_sledgehammer",
	"weapon_power_fist",
	"weapon_obliterator",
	"weapon_cacti_club",
	"weapon_cactus_mace",
]

const WEAK_WEAPONS = [
	"weapon_hand",
	"weapon_flute",
	"weapon_pan_flute",
	"weapon_lute",
	"weapon_plank",
	"weapon_rock",
	"weapon_brick",
	"weapon_torch",
	"weapon_wand",
	"weapon_spiky_shield",
]


const SURVIVAL_GOD_ITEMS = [
	"item_tardigrade",
	"item_medkit",
	"item_fairy",
	"item_anvil",
	"item_padding",
]

const GOD_TIER_ITEMS = [
	"item_cute_monkey",
	"item_ugly_tooth",
	"item_snail",
	"item_bandana",
	"item_ricochet",
	"item_baby_with_a_beard",
	"item_rip_and_tear",
	"item_spicy_sauce",
	"item_garden",
	"item_turret_healing",
	"item_pocket_factory",
	"item_silver_bullet",
	"item_giant_belt",
	"item_retromations_hoodie",
	"item_sifds_relic",
	"item_lumberjack_shirt",
	"item_tentacle",
	"item_vigilante_ring",
]

const EARLY_ECON_ITEMS = [
	"item_coupon",
	"item_bag",
	"item_tree",
	"item_fertilizer",
	"item_tractor",
	"item_crown",
	"item_piggy_bank",
	"item_hunting_trophy",
	"item_recycling_machine",
	"item_metal_detector",
	"item_starfish",
]


static func score_item_or_upgrade(item_data, player_index: int, prof: Dictionary) -> float:
	if item_data == null:
		return -999.0
	var iid: String = str(item_data.my_id) if "my_id" in item_data else ""
	if iid != "" and BLACKLIST_ITEMS.has(iid):
		return -500.0
	var score := 0.0
	if iid != "":
		if SURVIVAL_GOD_ITEMS.has(iid):
			score += 58.0
		elif GOD_TIER_ITEMS.has(iid):
			score += 36.0
		elif EARLY_ECON_ITEMS.has(iid) and prof["wave"] <= 9:
			score += (18.0 if prof["wep_count"] < 6 else 26.0)
	var tier: int = int(item_data.tier) if "tier" in item_data else 0
	score += float(tier) * 14.0

	if item_data is WeaponData:
		var wid: String = iid
		for ww in WEAK_WEAPONS:
			if wid.begins_with(ww):
				return -200.0
		var arch: String = prof["arch"]
		var is_melee: bool = ("type" in item_data and int(item_data.type) == WeaponType.MELEE)
		var is_eng_wep: bool = ("wrench" in wid or "screwdriver" in wid)
		var matches_arch: bool = false
		if arch == "engineering":
			matches_arch = is_eng_wep or not is_melee
		elif arch == "melee":
			matches_arch = is_melee
		else:
			matches_arch = not is_melee

		var set_matches := 0
		var surv_set_bonus := 0.0
		if "sets" in item_data and item_data.sets != null:
			for s in item_data.sets:
				if s != null and "my_id" in s:
					var sid := str(s.my_id)
					if prof["wep_sets"].has(sid):
						set_matches += int(prof["wep_sets"][sid])
					if "primitive" in sid or "medical" in sid or "blunt" in sid or "ethereal" in sid:
						surv_set_bonus += 18.0

		var is_strong := false
		for sw in STRONG_WEAPONS:
			if wid.begins_with(sw):
				is_strong = true
				break

		if matches_arch:
			score += 45.0
		elif prof["wep_count"] < prof["max_weps"]:
			score -= 18.0
		else:
			score -= 40.0
		if is_eng_wep and arch == "engineering":
			score += 55.0
		if set_matches > 0:
			score += min(70.0, float(set_matches) * 24.0)
		score += surv_set_bonus
		if is_strong:
			score += 34.0

		var tk := "%s_%d" % [wid, tier]
		if prof["wep_count"] < prof["max_weps"]:
			if prof["wep_ids"].has(wid):
				score += 210.0
			elif matches_arch and set_matches > 0:
				score += 160.0
			elif matches_arch:
				score += 105.0
			else:
				score += 25.0
		elif tier < 3 and prof["wep_id_tiers"].has(tk):
			score += 155.0
		else:
			# Weapon slots are full and this weapon cannot auto-combine with an existing weapon
			return -500.0
		return score

	if "effects" in item_data and item_data.effects != null:
		var curse_h: int = _hash_of("stat_curse_hash")
		for eff in item_data.effects:
			if eff != null:
				if ("key_hash" in eff and int(eff.key_hash) == curse_h) or ("key" in eff and "curse" in str(eff.key)):
					return -200.0
			score += score_effect(eff, prof)
	return score


static func _find_button_by_name(root: Node, target_name: String) -> BaseButton:
	if root == null:
		return null
	if root is BaseButton and root.name == target_name and root.is_visible_in_tree() and not root.disabled:
		return root as BaseButton
	for ch in root.get_children():
		var found: BaseButton = _find_button_by_name(ch, target_name)
		if found != null:
			return found
	return null


static func _find_button_by_substr(root: Node, substrs: Array) -> BaseButton:
	if root == null:
		return null
	if root is BaseButton and root.is_visible_in_tree() and not root.disabled:
		var nm: String = root.name.to_lower()
		for sub in substrs:
			if sub in nm:
				return root as BaseButton
	for ch in root.get_children():
		var found: BaseButton = _find_button_by_substr(ch, substrs)
		if found != null:
			return found
	return null


static func _find_item_data_in_node(root: Node):
	if root == null:
		return null
	for prop in ["_item_data", "item_data", "_item", "item", "_current_item", "current_item", "_current_item_data", "current_item_data", "_data", "data"]:
		if prop in root:
			var val = root.get(prop)
			if val != null and (val is ItemParentData or (typeof(val) == TYPE_OBJECT and "my_id" in val)):
				return val
	if root.get_script() != null:
		for p in root.get_property_list():
			var pname: String = str(p["name"])
			if "item" in pname.to_lower():
				var v2 = root.get(pname)
				if v2 != null and (v2 is ItemParentData or (typeof(v2) == TYPE_OBJECT and "my_id" in v2)):
					return v2
	for ch in root.get_children():
		var found = _find_item_data_in_node(ch)
		if found != null:
			return found
	return null


static func _collect_upgrade_cards(root: Node, out_cards: Array) -> void:
	if root == null:
		return
	var udata = null
	if "upgrade_data" in root and root.upgrade_data != null:
		udata = root.upgrade_data
	elif "_upgrade_data" in root and root._upgrade_data != null:
		udata = root._upgrade_data
	if udata != null:
		var btn: BaseButton = null
		if "button" in root and root.button is BaseButton and not root.button.disabled:
			btn = root.button as BaseButton
		elif "_button" in root and root._button is BaseButton and not root._button.disabled:
			btn = root._button as BaseButton
		else:
			btn = _find_button_by_name_any_vis(root, "ChooseButton")
		if btn != null:
			out_cards.push_back({"data": udata, "btn": btn})
			return
	for ch in root.get_children():
		_collect_upgrade_cards(ch, out_cards)


static func _find_button_by_name_any_vis(root: Node, target_name: String) -> BaseButton:
	if root == null:
		return null
	if root is BaseButton and root.name == target_name and not root.disabled:
		return root as BaseButton
	for ch in root.get_children():
		var found: BaseButton = _find_button_by_name_any_vis(ch, target_name)
		if found != null:
			return found
	return null


static func pick_best_upgrade_button(player_container: Node, player_index: int) -> BaseButton:
	if player_container == null:
		return null
	var prof: Dictionary = build_profile(player_index)
	# Check chest / item box first (either direct properties or nested ItemBoxUI)
	var take_btn: BaseButton = null
	var disc_btn: BaseButton = null
	if "_take_button" in player_container and player_container._take_button != null and player_container._take_button.is_visible_in_tree() and not player_container._take_button.disabled:
		take_btn = player_container._take_button as BaseButton
	else:
		take_btn = _find_button_by_name(player_container, "TakeButton")
	if take_btn != null:
		if "_discard_button" in player_container and player_container._discard_button != null and player_container._discard_button.is_visible_in_tree() and not player_container._discard_button.disabled:
			disc_btn = player_container._discard_button as BaseButton
		elif "_recycle_button" in player_container and player_container._recycle_button != null and player_container._recycle_button.is_visible_in_tree() and not player_container._recycle_button.disabled:
			disc_btn = player_container._recycle_button as BaseButton
		else:
			disc_btn = _find_button_by_substr(player_container, ["discard", "recycle"])
		var idata = _find_item_data_in_node(player_container)
		if idata != null:
			var sc: float = score_item_or_upgrade(idata, player_index, prof)
			if sc < -8.0 and disc_btn != null:
				return disc_btn
		return take_btn

	# Evaluate ALL level-up upgrade cards (works for both _get_upgrade_uis and Coop carousel!)
	var cards := []
	if player_container.has_method("_get_upgrade_uis"):
		var uis: Array = player_container._get_upgrade_uis()
		for ui in uis:
			if ui == null:
				continue
			var btn = ui.button if "button" in ui else null
			var udata = ui.upgrade_data if "upgrade_data" in ui else null
			if btn is BaseButton and not btn.disabled and udata != null:
				cards.push_back({"data": udata, "btn": btn as BaseButton})
	if cards.empty():
		_collect_upgrade_cards(player_container, cards)

	var best_btn: BaseButton = null
	var best_score := -99999.0
	for card in cards:
		var sc: float = score_item_or_upgrade(card["data"], player_index, prof)
		if sc > best_score:
			best_score = sc
			best_btn = card["btn"] as BaseButton
	# Only reroll level-up if all 4 cards are truly terrible (< 6.0) and we have plenty of spare gold (>= 90)
	if best_score < 6.0 and RunData.get_player_gold(player_index) >= 90:
		var rr_btn: BaseButton = _find_button_by_substr(player_container, ["reroll"])
		if rr_btn != null:
			return rr_btn
	return best_btn


static func try_combine_weapons(shop_node: Node, player_index: int) -> bool:
	if shop_node == null or not shop_node.has_method("_get_combine_partner") or not shop_node.has_method("_on_item_combine_button_pressed"):
		return false
	var weapons: Array = RunData.get_player_weapons(player_index)
	var ch = RunData.get_player_character(player_index)
	var cid: String = str(ch.my_id) if (ch != null and "my_id" in ch) else ""
	var min_before_combine: int = 8 if (cid == "character_baby" or cid == "character_multitasker") else 6
	# Never combine below 6 weapons (2x Tier-1 weapons >> 1x Tier-2 weapon + empty slot),
	# and only combine at 6/6 if we have enough gold to buy a replacement weapon.
	if weapons.size() < min_before_combine:
		return false
	var replacement_btn: BaseButton = null
	if weapons.size() == min_before_combine:
		# Only combine at 6/6 if the shop currently has an affordable non-weak weapon to refill the slot!
		if shop_node.has_method("_get_coop_player_container"):
			var c_sc = shop_node._get_coop_player_container(player_index)
			if c_sc != null and "shop_items_container" in c_sc and c_sc.shop_items_container != null and "_shop_items" in c_sc.shop_items_container:
				var gold_now: int = RunData.get_player_gold(player_index)
				var wave_now: int = max(1, RunData.current_wave)
				for si in c_sc.shop_items_container._shop_items:
					if si != null and is_instance_valid(si) and si.visible and "item_data" in si and si.item_data is WeaponData:
						var wid_r: String = str(si.item_data.my_id) if "my_id" in si.item_data else ""
						var is_w_weak := false
						for ww in WEAK_WEAPONS:
							if wid_r.begins_with(ww):
								is_w_weak = true
								break
						if not is_w_weak and "_button" in si and si._button is BaseButton and si._button.is_visible_in_tree():
							var p_r: int = _get_shop_item_price(si, si.item_data, wave_now, player_index)
							if p_r <= gold_now:
								replacement_btn = si._button as BaseButton
								break
		if replacement_btn == null:
			return false
	for w in weapons:
		if w == null:
			continue
		if "upgrades_into" in w and w.upgrades_into == null:
			continue
		var partner = shop_node._get_combine_partner(w, player_index)
		if partner != null:
			shop_node._on_item_combine_button_pressed(w, player_index)
			if replacement_btn != null:
				replacement_btn.disabled = false
				replacement_btn.emit_signal("pressed")
			return true
	return false


static func _get_shop_item_price(si: Node, idata, wave: int, player_index: int) -> int:
	var is_cursed: bool = ("is_cursed" in idata and bool(idata.is_cursed))
	var calc_p: int = ItemService.get_value(wave, idata.value, idata is WeaponData, is_cursed, player_index) if ItemService.has_method("get_value") else int(idata.value)
	var ui_p := 0
	if si != null:
		if "value" in si and (typeof(si.value) == TYPE_INT or typeof(si.value) == TYPE_REAL):
			ui_p = int(si.value)
		elif "_value" in si and (typeof(si._value) == TYPE_INT or typeof(si._value) == TYPE_REAL):
			ui_p = int(si._value)
	return int(max(calc_p, ui_p))


static func pick_best_shop_buy_button(shop_container: Node, player_index: int) -> BaseButton:
	if shop_container == null or not ("shop_items_container" in shop_container) or shop_container.shop_items_container == null:
		return null
	var sic = shop_container.shop_items_container
	if not ("_shop_items" in sic):
		return null
	var prof: Dictionary = build_profile(player_index)
	var gold: int = RunData.get_player_gold(player_index)
	var saver_reserve: int = int(min(140, prof["wave"] * 15)) if (prof["cid"] == "character_saver" and prof["wep_count"] >= 6 and prof["max_hp"] >= 48.0) else 0
	var best_btn: BaseButton = null
	var best_si: Node = null
	var best_tried_key := ""
	var best_score := 0.5 # Minimum threshold so bots skip bad/negative items
	for si in sic._shop_items:
		if si == null or not is_instance_valid(si) or not si.visible:
			continue
		var btn = si._button if "_button" in si else null
		if btn == null or not (btn is BaseButton) or not btn.is_visible_in_tree() or btn.disabled:
			continue
		var idata = si.item_data if "item_data" in si else null
		if idata == null:
			continue
		var iid: String = str(idata.my_id) if "my_id" in idata else ""
		var tried_key := "%d_%d_%s" % [prof["wave"], gold, iid]
		if si.has_meta("b8p_tried_key") and str(si.get_meta("b8p_tried_key")) == tried_key:
			continue
		var price: int = _get_shop_item_price(si, idata, prof["wave"], player_index)
		if price > gold:
			continue
		if saver_reserve > 0 and not (idata is WeaponData) and (gold - price) < saver_reserve:
			continue
		var sc: float = score_item_or_upgrade(idata, player_index, prof)
		if not (idata is WeaponData and prof["wep_count"] < prof["max_weps"]):
			sc -= float(price) * 0.015
		if sc > best_score:
			best_score = sc
			best_btn = btn as BaseButton
			best_si = si
			best_tried_key = tried_key
	if best_si != null:
		best_si.set_meta("b8p_tried_key", best_tried_key)
	return best_btn


static func try_lock_best_shop_item(shop_container: Node, player_index: int) -> void:
	if shop_container == null or not ("shop_items_container" in shop_container) or shop_container.shop_items_container == null:
		return
	var sic = shop_container.shop_items_container
	if not ("_shop_items" in sic):
		return
	var prof: Dictionary = build_profile(player_index)
	var gold: int = RunData.get_player_gold(player_index)
	for si in sic._shop_items:
		if si == null or not is_instance_valid(si) or not si.visible:
			continue
		if "is_locked" in si and bool(si.is_locked):
			continue
		var idata = si.item_data if "item_data" in si else null
		if idata == null:
			continue
		var price: int = _get_shop_item_price(si, idata, prof["wave"], player_index)
		if price <= gold:
			continue
		var sc: float = score_item_or_upgrade(idata, player_index, prof)
		if sc >= 85.0:
			var lock_btn: BaseButton = _find_button_by_substr(si, ["lock"])
			if lock_btn != null:
				lock_btn.emit_signal("pressed")
				return

class_name AuthoritativeCombat
extends RefCounted

const TICK_RATE := 20
const TICK_SECONDS := 1.0 / TICK_RATE
const JourneyProgression = preload("res://online/journey_progression.gd")
const GroundDrops = preload("res://online/ground_drops.gd")

var authority_active := true
var authority_generation := 0
var instance_id := ""
var movement_speed := 240.0
var character_maximum_health := 100
var character_maximum_mana := 100
var monster_health := 140
var monster_damage := 10
var use_monster_stat_overrides := false
var monster_attack_range := 48.0
var monster_attack_cooldown_ticks := 20
var interest_radius := 400.0
var barrier_cap_ratio := 0.35
var blocked_terrain_segments: Array = []
var tick := 0
var class_definitions := {}
var skill_definitions := {}
var trait_definitions := {}
var monster_definitions := {}
var equipment_definitions := {}
var economy_definitions := {}
var characters := {}
var peer_character_ids := {}
var monsters := {}
var events: Array[Dictionary] = []
var journey := JourneyProgression.new()
var ground_drops := GroundDrops.new()
var spawn_region_rotation := 0

func configure(rules: Dictionary) -> void:
	authority_generation = rules.authority_generation
	instance_id = str(rules.get("instance_id", instance_id))
	movement_speed = rules.get("movement_speed", movement_speed)
	character_maximum_health = rules.get("character_maximum_health", character_maximum_health)
	character_maximum_mana = rules.get("character_maximum_mana", character_maximum_mana)
	monster_health = rules.get("monster_health", monster_health)
	monster_damage = rules.get("monster_damage", monster_damage)
	use_monster_stat_overrides = rules.get("use_monster_stat_overrides", false)
	monster_attack_range = rules.get("monster_attack_range", monster_attack_range)
	monster_attack_cooldown_ticks = rules.get("monster_attack_cooldown_ticks", monster_attack_cooldown_ticks)
	interest_radius = rules.get("interest_radius", interest_radius)
	barrier_cap_ratio = rules.get("barrier_cap_ratio", barrier_cap_ratio)
	blocked_terrain_segments = rules.get("blocked_terrain_segments", blocked_terrain_segments)
	if rules.get("journey_definitions", {}) is Dictionary and not rules.get("journey_definitions", {}).is_empty():
		journey.configure(rules.journey_definitions)
	class_definitions = _definitions_by_id(rules.get("class_definitions", []))
	skill_definitions = _definitions_by_id(rules.get("skill_definitions", []))
	trait_definitions = _definitions_by_id(rules.get("trait_definitions", []))
	monster_definitions = _definitions_by_id(rules.get("monster_definitions", []))
	equipment_definitions = _definitions_by_id(rules.get("equipment_definitions", []))
	economy_definitions = rules.get("economy_definitions", journey.definitions.get("economy", {})) if rules.get("economy_definitions", journey.definitions.get("economy", {})) is Dictionary else {}
	if class_definitions.is_empty():
		_configure_legacy_basic_attack(rules)
	_spawn_pack(rules.get("pack_size", 10))

func configure_class_kits(overrides: Dictionary = {}) -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	if not admission.accepted:
		push_error("Class-kit Content Package rejected: %s" % admission.reason)
		return
	var package: Dictionary = admission.authoritative.package
	configure({
		"authority_generation": overrides.get("authority_generation", 1),
		"movement_speed": 240.0,
		"character_maximum_health": 100,
		"character_maximum_mana": 100,
		"monster_health": overrides.get("monster_health", package.definitions.monsters[0].maximum_health),
		"monster_damage": overrides.get("monster_damage", 10),
		"use_monster_stat_overrides": overrides.has("monster_health") or overrides.has("monster_damage"),
		"monster_attack_range": 48.0,
		"monster_attack_cooldown_ticks": TICK_RATE,
		"pack_size": overrides.get("pack_size", 10),
		"interest_radius": 400.0,
		"barrier_cap_ratio": package.definitions.maps[0].barrier_cap_ratio,
		"blocked_terrain_segments": overrides.get("blocked_terrain_segments", package.definitions.maps[0].blocked_terrain_segments),
		"class_definitions": package.definitions.classes,
		"skill_definitions": package.definitions.skills,
		"trait_definitions": package.definitions.traits,
		"monster_definitions": package.definitions.monsters,
		"equipment_definitions": package.definitions.equipment,
		"journey_definitions": package.definitions.get("journey", {})
	})

func class_kit(class_id: String) -> Dictionary:
	return class_definitions.get(class_id, {})

func admit(admission: Dictionary, peer_id: int, spawn_position := Vector2(300.0, 390.0)) -> Dictionary:
	if not authority_active or admission.get("authority_generation") != authority_generation:
		return _rejected("authority_stale")
	var character_id: String = admission.get("character_id", "")
	if character_id.is_empty() or peer_character_ids.has(peer_id) or characters.has(character_id):
		return _rejected("admission_invalid")
	var class_id := _class_id_for(admission.get("character_class", "Mage"))
	if not class_definitions.has(class_id):
		return _rejected("class_unavailable")
	var kit: Dictionary = class_definitions[class_id]
	var build_path := _build_path(kit, str(admission.get("build_path", "")))
	if build_path.is_empty():
		return _rejected("build_unavailable")
	var energy := int(kit.base_energy) + int(build_path.allocated_energy)
	var agility := int(kit.base_agility) + int(build_path.allocated_agility)
	var maximum_mana := 50 + energy * 2
	var available_skill_ids: Array = admission.get("available_skill_ids", kit.active_skill_ids)
	if not (available_skill_ids is Array) or (available_skill_ids.is_empty() and not kit.active_skill_ids.is_empty()):
		return _rejected("skill_access_unavailable")
	var learned_skill_ids: Array = admission.get("learned_skill_ids", available_skill_ids)
	if not (learned_skill_ids is Array):
		return _rejected("skill_access_invalid")
	for skill_id in available_skill_ids:
		if not kit.active_skill_ids.has(skill_id):
			return _rejected("skill_access_invalid")
	var equipment_inventory: Array = admission.get("equipment_inventory", [])
	var equipped_item_ids: Dictionary = admission.get("equipped_item_ids", {})
	var equipment_refinement_levels: Dictionary = admission.get("equipment_refinement_levels", {})
	var equipment := _equipment_state(class_id, equipment_inventory, equipped_item_ids)
	if equipment.is_empty():
		return _rejected("equipment_unavailable")
	equipment["refinement_levels"] = equipment_refinement_levels.duplicate(true)
	var journey_state := journey.create_character(character_id, character_maximum_health, maximum_mana, admission.get("journey_state", {}))
	characters[character_id] = {
		"character_id": character_id, "class_id": class_id, "position": spawn_position,
		"build_path": build_path.id,
		"health": int(journey_state.health), "maximum_health": int(journey_state.maximum_health),
		"mana": int(journey_state.mana), "maximum_mana": int(journey_state.maximum_mana),
		"energy": energy, "agility": agility, "melee_reach_bonus": float(build_path.get("melee_reach_bonus", 0)), "incoming_damage_reduction": float(build_path.get("incoming_damage_reduction", 0)),
		"damage_bonus": float(build_path.get("damage_bonus", 0)), "basic_attack_cooldown_multiplier": float(build_path.get("basic_attack_cooldown_multiplier", 1)),
		"available_skill_ids": available_skill_ids.duplicate(), "learned_skill_ids": learned_skill_ids.duplicate(),
		"skill_book_records": admission.get("skill_book_records", []).duplicate(true),
		"reset_count": int(admission.get("reset_count", 0)), "permanent_starting_attribute_points": int(admission.get("permanent_starting_attribute_points", 0)),
		"equipment_inventory": equipment.inventory, "equipped_item_ids": equipment.equipped_item_ids, "equipment_refinement_levels": equipment_refinement_levels.duplicate(true), "equipment_damage_bonus": equipment.damage_bonus,
		"input": Vector2.ZERO, "last_sequence": -1, "next_action_request_tick": 0,
		"cooldowns": {}, "basic_attack_target_id": "", "dead_until_tick": 0,
		"journey_state": journey_state,
		"barrier_contributions": {}, "effects": {}, "channels": [], "pending_active": {}
	}
	peer_character_ids[peer_id] = character_id
	return {"accepted": true, "character_id": character_id, "class_id": class_id, "active_skill_ids": kit.active_skill_ids, "available_skill_ids": available_skill_ids, "learned_skill_ids": learned_skill_ids, "skill_book_records": characters[character_id].skill_book_records, "equipment": equipment, "journey_state": journey_state, "tick": tick}

func update_skill_access(character_id: String, available_skill_ids: Array, learned_skill_ids: Array = []) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var character: Dictionary = characters[character_id]
	var kit: Dictionary = class_definitions.get(character.class_id, {})
	for skill_id in available_skill_ids:
		if not kit.get("active_skill_ids", []).has(skill_id):
			return _rejected("skill_access_invalid")
	for skill_id in learned_skill_ids:
		if not kit.get("active_skill_ids", []).has(skill_id):
			return _rejected("skill_access_invalid")
	character.available_skill_ids = available_skill_ids.duplicate()
	if not learned_skill_ids.is_empty():
		character.learned_skill_ids = learned_skill_ids.duplicate()
	return {"accepted": true, "available_skill_ids": character.available_skill_ids}

func update_skill_book_records(character_id: String, records: Array) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	characters[character_id].skill_book_records = records.duplicate(true)
	return {"accepted": true, "skill_book_records": characters[character_id].skill_book_records}

func reset_eligibility(character_id: String) -> Dictionary:
	return journey.reset_eligibility(character_id)

func apply_durable_reset(character_id: String, durable_state: Dictionary, reset_count: int, permanent_starting_attribute_points: int) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var character: Dictionary = characters[character_id]
	var baseline_resources := _level_one_resources(character)
	var restored := journey.apply_durable_reset(character_id, durable_state, baseline_resources.maximum_health, baseline_resources.maximum_mana)
	if restored.get("accepted") == false:
		return restored
	_sync_journey_state(character, restored)
	character.input = Vector2.ZERO
	character.last_sequence = -1
	character.next_action_request_tick = 0
	character.cooldowns = {}
	character.basic_attack_target_id = ""
	character.dead_until_tick = 0
	character.barrier_contributions = {}
	character.effects = {}
	character.channels = []
	character.pending_active = {}
	character.reset_count = reset_count
	character.permanent_starting_attribute_points = permanent_starting_attribute_points
	return {"accepted": true, "journey_state": character.journey_state.duplicate(true), "reset_count": reset_count, "permanent_starting_attribute_points": permanent_starting_attribute_points}

func _level_one_resources(character: Dictionary) -> Dictionary:
	return {"maximum_health": character_maximum_health, "maximum_mana": 50 + int(character.energy) * 2}

func update_equipment_state(character_id: String, inventory: Array, equipped_item_ids: Dictionary) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var character: Dictionary = characters[character_id]
	var equipment := _equipment_state(str(character.class_id), inventory, equipped_item_ids)
	if equipment.is_empty():
		return _rejected("equipment_unavailable")
	character.equipment_inventory = equipment.inventory
	character.equipped_item_ids = equipment.equipped_item_ids
	character.equipment_damage_bonus = equipment.damage_bonus
	return {"accepted": true, "equipment": equipment}

func apply_durable_service(character_id: String, result: Dictionary) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var equipment := update_equipment_state(character_id, result.get("equipment_inventory", []), result.get("equipped_item_ids", {}))
	if equipment.get("accepted") != true:
		return equipment
	var character: Dictionary = characters[character_id]
	character.equipment_refinement_levels = result.get("equipment_refinement_levels", character.get("equipment_refinement_levels", {})).duplicate(true)
	var restored_journey_state := journey.create_character(character_id, int(character.maximum_health), int(character.maximum_mana), result.get("journey_state", journey.durable_state(character_id)))
	_sync_journey_state(character, restored_journey_state)
	return {"accepted": true, "service_id": result.get("service_id", ""), "journey_state": character.journey_state.duplicate(true), "equipment": inspect_equipment(character_id).equipment}

func apply_durable_pickup(character_id: String, drop_id: String, journey_state: Dictionary, inventory: Array, equipped_item_ids: Dictionary, refinement_levels: Dictionary = {}) -> Dictionary:
	var collected := confirm_ground_drop_collected(character_id, drop_id)
	if collected.get("accepted") != true:
		return collected
	var equipment := update_equipment_state(character_id, inventory, equipped_item_ids)
	if equipment.get("accepted") != true:
		return equipment
	var character: Dictionary = characters[character_id]
	if not refinement_levels.is_empty():
		character.equipment_refinement_levels = refinement_levels.duplicate(true)
	var restored_journey_state := journey.create_character(character_id, int(character.maximum_health), int(character.maximum_mana), journey_state)
	_sync_journey_state(character, restored_journey_state)
	return {"accepted": true, "drop": collected.drop, "equipment": inspect_equipment(character_id).equipment, "journey_state": character.journey_state.duplicate(true)}

func refinement_quote(character_id: String, item_id: String) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var character: Dictionary = characters[character_id]
	if not character.get("equipment_inventory", []).has(item_id) or not equipment_definitions.has(item_id):
		return _rejected("equipment_unavailable")
	var current_level := int(character.get("equipment_refinement_levels", {}).get(item_id, 0))
	var refinement: Dictionary = economy_definitions.get("refinement", {})
	if not str(refinement.get("map_id", "")).is_empty() and str(character.journey_state.get("current_map_id", "")) != str(refinement.get("map_id", "")):
		return _rejected("refinement_npc_required")
	if not str(refinement.get("hub_id", "")).is_empty() and str(character.journey_state.get("current_hub", "")) != str(refinement.get("hub_id", "")):
		return _rejected("refinement_npc_required")
	if not str(character.journey_state.get("current_hotspot_id", "")).is_empty():
		return _rejected("refinement_npc_required")
	var max_level := int(refinement.get("max_level", 15))
	if current_level >= max_level:
		return _rejected("refinement_maximum")
	var attempt: Dictionary = {"from_level": current_level, "to_level": current_level + 1, "gold_cost": 0, "success_chance": 1.0, "destroys_on_failure": false}
	for candidate in refinement.get("attempts", []):
		if int(candidate.get("from_level", -1)) == current_level:
			attempt = candidate.duplicate(true)
			break
	return {"accepted": true, "npc_id": refinement.get("npc_id", ""), "item_id": item_id, "from_level": current_level, "to_level": int(attempt.to_level), "gold_cost": int(attempt.gold_cost), "success_chance": float(attempt.success_chance), "destroys_on_failure": bool(attempt.destroys_on_failure), "requires_consent": true, "protection_consumable_available": bool(refinement.get("protection_consumable_available", false))}

func inspect_equipment(character_id: String) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var character: Dictionary = characters[character_id]
	return {"accepted": true, "equipment": {"inventory": character.equipment_inventory.duplicate(), "equipped_item_ids": character.equipped_item_ids.duplicate(true), "refinement_levels": character.get("equipment_refinement_levels", {}).duplicate(true), "damage_bonus": float(character.equipment_damage_bonus)}}

func spawn_ground_drop(definition: Dictionary) -> Dictionary:
	return ground_drops.spawn(definition)

func reserve_nearest_ground_drop(character_id: String) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	return ground_drops.reserve_nearest(character_id, characters[character_id].position, tick)

func confirm_ground_drop_collected(character_id: String, drop_id: String) -> Dictionary:
	return ground_drops.confirm_collected(character_id, drop_id)

func release_ground_drop_reservation(character_id: String, drop_id: String) -> void:
	ground_drops.release(character_id, drop_id)

func renew_ground_drop_reservation(character_id: String, drop_id: String) -> bool:
	return ground_drops.renew_reservation(character_id, drop_id, tick)

func remove_peer(peer_id: int) -> void:
	if peer_character_ids.has(peer_id):
		characters.erase(peer_character_ids[peer_id])
		peer_character_ids.erase(peer_id)

func receive_input(peer_id: int, input: Dictionary) -> Dictionary:
	if not authority_active:
		return _rejected("authority_stale")
	if not peer_character_ids.has(peer_id):
		return _rejected("not_admitted")
	if input.get("authority_generation") != authority_generation:
		return _rejected("authority_stale")
	var character: Dictionary = characters[peer_character_ids[peer_id]]
	var raw_sequence = input.get("sequence")
	if not (raw_sequence is int or raw_sequence is float) or int(raw_sequence) != raw_sequence:
		return _rejected("input_out_of_order")
	if int(raw_sequence) <= character.last_sequence:
		return _rejected("input_out_of_order")
	var move = _input_vector(input.get("move", [0.0, 0.0]))
	if move == null:
		return _rejected("impossible_movement")
	character.last_sequence = int(raw_sequence)
	character.input = move
	if input.has("basic_attack_target_id"):
		return _begin_basic_attack(character, str(input.basic_attack_target_id))
	if input.has("action_id"):
		return _cast_active_skill(character, str(input.action_id), input)
	return {"accepted": true, "server_tick": tick}

func step() -> void:
	if not authority_active:
		return
	tick += 1
	ground_drops.expire_reservations(tick)
	for character_id in characters:
		var character: Dictionary = characters[character_id]
		_expire_character_state(character)
		if character.health <= 0:
			if tick >= character.dead_until_tick:
				character.health = character.maximum_health
				character.mana = character.maximum_mana
				character.position = Vector2(300.0, 390.0)
				events.append({"type": "character_respawned", "character_id": character_id, "tick": tick})
			continue
		var speed_multiplier := 0.5 if not character.channels.is_empty() else 1.0
		character.position += character.input * movement_speed * speed_multiplier * TICK_SECONDS
		_sync_character_to_journey(character)
		var recovered := journey.recover(character_id, TICK_SECONDS, _is_in_combat(character), tick)
		_sync_journey_state(character, recovered)
		_process_pending_active(character)
		_process_basic_attack(character)
		_process_channels(character)
	_process_monster_attacks()

func character_state(character_id: String) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return {}
	var copy := state.duplicate(true)
	copy.barrier = _barrier_value(state)
	return copy

func monster_state(monster_id: String) -> Dictionary:
	return monsters.get(monster_id, {})

func skill_book_reward(character_id: String, monster_id: String, defeat_tick := -1, source_hotspot_id := "") -> Dictionary:
	if not characters.has(character_id):
		return {}
	var character: Dictionary = characters[character_id]
	var kit: Dictionary = class_definitions.get(character.class_id, {})
	var hotspot_id := source_hotspot_id
	if hotspot_id.is_empty():
		hotspot_id = str(monsters.get(monster_id, {}).get("hotspot_id", ""))
	for source in kit.get("skill_book_sources", []):
		var skill_id := str(source.get("skill_id", ""))
		if character.get("learned_skill_ids", []).has(skill_id) or _has_skill_book(character, skill_id):
			continue
		if source.get("boss_guarantee_hotspot_ids", []).has(hotspot_id):
			return {"skill_id": skill_id, "skill_book_id": "skill-book:%s:%s:%s:%s" % [character_id, monster_id, skill_id, defeat_tick], "acquisition_source": "boss_guarantee", "source_hotspot_id": hotspot_id}
		if hotspot_id.is_empty() or source.get("normal_drop_hotspot_ids", []).has(hotspot_id):
			return {"skill_id": skill_id, "skill_book_id": "skill-book:%s:%s:%s:%s" % [character_id, monster_id, skill_id, defeat_tick], "acquisition_source": "normal_drop", "source_hotspot_id": hotspot_id, "normal_drop_every_attempts": int(source.get("normal_drop_every_attempts", 1)), "mentor_offer_after_normal_attempts": int(source.get("mentor_offer_after_normal_attempts", 1))}
	return {}

func _has_skill_book(character: Dictionary, skill_id: String) -> bool:
	for record in character.get("skill_book_records", []):
		if str(record.get("skill_id", "")) == skill_id:
			return true
	return false

func select_legendary_reward(character_id: String, source_kind: String, source_id: String, selection_seed := 0) -> Dictionary:
	if not characters.has(character_id):
		return {}
	var character: Dictionary = characters[character_id]
	var candidates: Array = []
	for item in equipment_definitions.values():
		if item.get("rarity", "") != "Legendary" or item.get("source_kind", "") != source_kind:
			continue
		candidates.append(item)
	if candidates.is_empty():
		return {}
	var weighted_candidates: Array = []
	var total_weight := 0
	var build_path := str(character.get("build_path", ""))
	var class_id := str(character.get("class_id", ""))
	for item in candidates:
		var class_weight := 9 if str(item.get("class_id", "")) == class_id else 1
		var relevance_weight := int(round(float(item.get("relevance_weights", {}).get(build_path, 1.0)) * 100.0))
		var slot_weight := 150 if not character.get("equipped_item_ids", {}).has(str(item.get("slot", ""))) else 75
		var source_match_weight := 2 if ((source_kind == "Elite" and str(item.get("world_band_id", "")) == source_id) or (source_kind == "Boss" and str(item.get("boss_hotspot_id", "")) == source_id)) else 1
		var weight := maxi(1, int(item.get("weight", 1)) * source_match_weight * class_weight * maxi(1, relevance_weight) * slot_weight)
		weighted_candidates.append({"item": item, "weight": weight})
		total_weight += weight
	var roll := selection_seed
	if roll < 0:
		roll = abs(("%s:%s:%s:%s" % [character_id, source_kind, source_id, tick]).hash())
	else:
		roll = abs(selection_seed * 1103515245 + 12345)
	var target := posmod(roll, maxi(1, total_weight))
	for weighted in weighted_candidates:
		target -= int(weighted.weight)
		if target < 0:
			var reward: Dictionary = weighted.item.duplicate(true)
			reward["selection_source"] = source_kind
			reward["recipient_character_id"] = character_id
			return reward
	return weighted_candidates.back().item.duplicate(true)

func living_monster_count() -> int:
	var count := 0
	for monster in monsters.values():
		if monster.health > 0:
			count += 1
	return count

func enter_hotspot(character_id: String, hotspot_id: String) -> Dictionary:
	var result := journey.enter_hotspot(character_id, hotspot_id)
	if result.get("accepted") != true:
		return result
	var monster_definition: Dictionary = {} if use_monster_stat_overrides else monster_definitions.get(result.pack.get("monster_id", ""), {})
	var owner_character_id := "" if result.pack.get("kind", "") == "Boss Encounter" else character_id
	if owner_character_id != "" or not _has_living_public_pack(hotspot_id):
		_spawn_pack(int(result.pack.pack_size), result.pack.get("spawn_regions", []), hotspot_id, owner_character_id, monster_definition, str(result.pack.get("world_band_id", "")), str(result.pack.get("reward_source", "")))
	_sync_journey_state(characters[character_id], result.journey_state)
	return {"accepted": true, "journey_state": characters[character_id].journey_state.duplicate(true), "pack": result.pack}

func travel_route(character_id: String, route_id: String) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	var result := journey.travel(character_id, route_id, int(characters[character_id].get("reset_count", 0)))
	if result.get("accepted") != true:
		return result
	_sync_journey_state(characters[character_id], result.journey_state)
	return result

func return_to_hub(character_id: String) -> Dictionary:
	var result := journey.return_to_hub(character_id)
	if result.get("accepted") != true:
		return result
	_spawn_pack(0, [], "", character_id)
	_sync_journey_state(characters[character_id], result.journey_state)
	return result

func use_potion(character_id: String, potion_id: String) -> Dictionary:
	var result := journey.use_potion(character_id, potion_id, tick)
	if result.get("accepted") != true:
		return result
	_sync_journey_state(characters[character_id], result.journey_state)
	return {"accepted": true, "potion_id": potion_id, "journey_state": characters[character_id].journey_state.duplicate(true)}

func buy_potion(character_id: String, potion_id: String) -> Dictionary:
	var result := journey.buy_potion(character_id, potion_id)
	if result.get("accepted") != true:
		return result
	_sync_journey_state(characters[character_id], result.journey_state)
	return {"accepted": true, "potion_id": potion_id, "journey_state": characters[character_id].journey_state.duplicate(true)}

func apply_damage(character_id: String, amount: int, source := "") -> void:
	if characters.has(character_id):
		_apply_damage_to_character(characters[character_id], amount, source)

func snapshot_for_peer(peer_id: int) -> Dictionary:
	if not peer_character_ids.has(peer_id):
		return {"tick": tick, "characters": [], "monsters": []}
	var observer: Dictionary = characters[peer_character_ids[peer_id]]
	var character_snapshots: Array[Dictionary] = []
	var monster_snapshots: Array[Dictionary] = []
	for character in characters.values():
		if character.character_id == observer.character_id or observer.position.distance_to(character.position) <= interest_radius:
			character_snapshots.append(_character_snapshot(character))
	for monster in monsters.values():
		if observer.position.distance_to(monster.position) <= interest_radius:
			monster_snapshots.append(_monster_snapshot(monster))
	return {"tick": tick, "characters": character_snapshots, "monsters": monster_snapshots, "ground_drops": ground_drops.visible_to(observer.character_id, [], tick)}

func _begin_basic_attack(character: Dictionary, target_id: String) -> Dictionary:
	if not monsters.has(target_id) or monsters[target_id].health <= 0:
		return _rejected("target_unavailable")
	if tick < int(character.next_action_request_tick):
		return _rejected("impossible_action_rate")
	character.next_action_request_tick = tick + 1
	character.channels.clear()
	character.pending_active = {}
	character.basic_attack_target_id = target_id
	return {"accepted": true, "server_tick": tick}

func _cast_active_skill(character: Dictionary, action_id: String, input: Dictionary, server_cast_complete := false) -> Dictionary:
	var kit: Dictionary = class_definitions[character.class_id]
	if not kit.active_skill_ids.has(action_id) or not character.get("available_skill_ids", kit.active_skill_ids).has(action_id):
		return _rejected("action_unavailable")
	var skill: Dictionary = skill_definitions[action_id]
	var cast_complete: bool = server_cast_complete
	if not cast_complete and character.energy < skill.energy_required:
		return _rejected("energy_required")
	if not cast_complete and character.mana < skill.mana_cost:
		return _rejected("mana_required")
	if not cast_complete and tick < int(character.cooldowns.get(action_id, 0)):
		return _rejected("cooldown_active")
	if skill.targeting == "selected_enemy" and _selected_target_needs_approach(character, input):
		character.basic_attack_target_id = ""
		character.channels.clear()
		character.pending_active = {"action_id": action_id, "input": input.duplicate(true)}
		return {"accepted": true, "server_tick": tick, "auto_approaching": true}
	if not cast_complete and tick < int(character.next_action_request_tick):
		return _rejected("impossible_action_rate")
	var target = _action_target(character, skill, input)
	if target == null:
		return _rejected("target_unavailable")
	if not cast_complete:
		character.next_action_request_tick = tick + 1
		character.mana -= int(skill.mana_cost)
	character.basic_attack_target_id = ""
	character.channels.clear()
	character.pending_active = {}
	if not cast_complete:
		character.cooldowns[action_id] = tick + ceili(float(skill.cooldown_seconds) * TICK_RATE)
	if skill.has("cast_seconds") and not cast_complete:
		character.pending_active = {"action_id": action_id, "input": input.duplicate(true), "cast_complete_tick": tick + ceili(float(skill.cast_seconds) * TICK_RATE)}
		events.append({"type": "active_skill_started", "character_id": character.character_id, "action_id": action_id, "mana_cost": skill.mana_cost, "tick": tick})
		return {"accepted": true, "server_tick": tick}
	var hit_count := _apply_skill_effect(character, skill, target)
	_apply_passive(character, skill, hit_count)
	events.append({"type": "active_skill_cast", "character_id": character.character_id, "action_id": action_id, "mana_cost": skill.mana_cost, "tick": tick})
	return {"accepted": true, "server_tick": tick}

func _action_target(character: Dictionary, skill: Dictionary, input: Dictionary):
	match skill.targeting:
		"selected_enemy":
			var target_id := str(input.get("target_id", ""))
			if not monsters.has(target_id) or monsters[target_id].health <= 0 or character.position.distance_to(monsters[target_id].position) > _skill_range(character, skill):
				return null
			return monsters[target_id]
		"ground":
			var ground = _input_point(input.get("ground", []))
			if ground == null or character.position.distance_to(ground) > _skill_range(character, skill):
				return null
			return {"position": ground}
		"self":
			return character
		"friendly":
			var target_character_id := str(input.get("target_character_id", character.character_id))
			if not characters.has(target_character_id) or character.position.distance_to(characters[target_character_id].position) > _skill_range(character, skill):
				return null
			return characters[target_character_id]
	return null

func _apply_skill_effect(character: Dictionary, skill: Dictionary, target: Dictionary) -> int:
	match skill.effect:
		"charge":
			var target_position: Vector2 = target.position
			var destination: Vector2 = target_position - character.position.direction_to(target_position) * minf(52.0, character.position.distance_to(target_position))
			if _charge_crosses_blocked_terrain(character.position, destination):
				return 0
			character.position = destination
			return _damage_monster(target, _scaled_damage(character, skill), character.character_id)
		"damage_target":
			return _damage_monster(target, _scaled_damage(character, skill), character.character_id)
		"damage_line":
			return _damage_monsters_along_line(character.position, target.position, float(skill.get("radius", 1)), _scaled_damage(character, skill), character.character_id)
		"damage_area":
			var origin: Vector2 = target.position
			return _damage_monsters_in_radius(origin, float(skill.get("radius", 1)), _scaled_damage(character, skill), character.character_id)
		"damage_chain":
			return _damage_chain(target, float(skill.radius), int(skill.chain_count), _scaled_damage(character, skill), character.character_id)
		"channel_damage_area":
			character.channels.append({"skill": skill, "until_tick": tick + ceili(float(skill.duration_seconds) * TICK_RATE), "next_tick": tick, "origin": character.position})
			return 0
		"damage_reduction":
			character.effects[skill.id] = {"until_tick": tick + ceili(float(skill.duration_seconds) * TICK_RATE), "damage_reduction": skill.damage_reduction}
			return 0
		"barrier":
			_add_barrier(target, "%s:%s" % [character.character_id, skill.id], _barrier_amount(character, skill), float(skill.duration_seconds))
			return 0
		"heal":
			return _heal_character(target, _heal_amount(character, skill), character, skill)
		"damage_buff":
			var bonus := float(skill.damage_bonus) + float(skill.get("energy_damage_bonus_scale", 0.0)) * float(character.energy)
			for candidate in characters.values():
				if candidate.health > 0 and candidate.position.distance_to(character.position) <= float(skill.range):
					candidate.effects["%s:%s" % [character.character_id, skill.id]] = {"until_tick": tick + ceili(float(skill.duration_seconds) * TICK_RATE), "damage_bonus": bonus}
			return 0
		"sanctuary":
			character.channels.append({"skill": skill, "until_tick": tick + ceili(float(skill.duration_seconds) * TICK_RATE), "next_tick": tick, "origin": target.position})
			return 0
	return 0

func _process_basic_attack(character: Dictionary) -> void:
	var target_id: String = character.basic_attack_target_id
	if target_id.is_empty() or not monsters.has(target_id) or monsters[target_id].health <= 0:
		character.basic_attack_target_id = ""
		return
	var skill: Dictionary = skill_definitions[class_definitions[character.class_id].basic_attack_id]
	var monster: Dictionary = monsters[target_id]
	if character.position.distance_to(monster.position) > _skill_range(character, skill):
		if character.input == Vector2.ZERO:
			character.position += character.position.direction_to(monster.position) * movement_speed * TICK_SECONDS
		return
	if tick < int(character.cooldowns.get(skill.id, 0)):
		return
	character.cooldowns[skill.id] = tick + ceili(float(skill.cooldown_seconds) * TICK_RATE * float(character.basic_attack_cooldown_multiplier))
	_damage_monster(monster, _scaled_damage(character, skill), character.character_id)

func _process_pending_active(character: Dictionary) -> void:
	var pending: Dictionary = character.pending_active
	if pending.is_empty():
		return
	var action_id: String = pending.action_id
	if not skill_definitions.has(action_id):
		character.pending_active = {}
		return
	if pending.has("cast_complete_tick"):
		if tick < int(pending.cast_complete_tick):
			return
		var completed_input: Dictionary = pending.input.duplicate(true)
		character.pending_active = {}
		_cast_active_skill(character, action_id, completed_input, true)
		return
	var target_id := str(pending.input.get("target_id", ""))
	if not monsters.has(target_id) or monsters[target_id].health <= 0:
		character.pending_active = {}
		return
	var target: Dictionary = monsters[target_id]
	if character.position.distance_to(target.position) > _skill_range(character, skill_definitions[action_id]):
		if character.input == Vector2.ZERO:
			character.position += character.position.direction_to(target.position) * movement_speed * TICK_SECONDS
		return
	_cast_active_skill(character, action_id, pending.input)

func _process_channels(character: Dictionary) -> void:
	for channel in character.channels.duplicate():
		if tick >= int(channel.until_tick):
			character.channels.erase(channel)
			continue
		if tick >= int(channel.next_tick):
			var origin: Vector2 = character.position if channel.skill.effect == "channel_damage_area" else channel.origin
			_damage_monsters_in_radius(origin, float(channel.skill.radius), _scaled_damage(character, channel.skill), character.character_id)
			if channel.skill.effect == "sanctuary":
				for candidate in characters.values():
					if candidate.position.distance_to(origin) <= float(channel.skill.radius):
						_heal_character(candidate, _heal_amount(character, channel.skill), character, channel.skill)
			channel.next_tick = tick + ceili(float(channel.skill.tick_seconds) * TICK_RATE)

func _process_monster_attacks() -> void:
	for monster in monsters.values():
		if monster.health <= 0 or tick < int(monster.next_attack_tick):
			continue
		var target := _nearest_living_character(monster.position)
		if target.is_empty() or monster.position.distance_to(target.position) > monster_attack_range:
			continue
		monster.next_attack_tick = tick + monster_attack_cooldown_ticks
		_apply_damage_to_character(target, int(monster.get("damage", monster_damage)), monster.monster_id)

func _damage_monster(monster: Dictionary, damage: int, character_id: String) -> int:
	if monster.health <= 0:
		return 0
	monster.health = max(0, int(monster.health) - damage)
	events.append({"type": "skill_hit", "character_id": character_id, "monster_id": monster.monster_id, "damage": damage, "tick": tick})
	if monster.health == 0:
		events.append({"type": "monster_defeated", "character_id": character_id, "monster_id": monster.monster_id, "tick": tick})
		var progression := journey.record_monster_defeat(character_id, str(monster.get("hotspot_id", "")), tick)
		if progression.get("accepted") == true:
			_sync_journey_state(characters[character_id], progression.journey_state)
			events.append({"type": "experience_awarded", "character_id": character_id, "amount": progression.experience, "levels_gained": progression.levels_gained, "journey_state": characters[character_id].journey_state.duplicate(true), "tick": tick})
			_spawn_monster_rewards(monster, character_id)
	return 1

func _damage_monsters_in_radius(origin: Vector2, radius: float, damage: int, character_id: String) -> int:
	var hits := 0
	for monster in monsters.values():
		if monster.health > 0 and monster.position.distance_to(origin) <= radius:
			hits += _damage_monster(monster, damage, character_id)
	return hits

func _damage_monsters_along_line(start: Vector2, end: Vector2, half_width: float, damage: int, character_id: String) -> int:
	var hits := 0
	for monster in monsters.values():
		if monster.health > 0 and Geometry2D.get_closest_point_to_segment(monster.position, start, end).distance_to(monster.position) <= half_width:
			hits += _damage_monster(monster, damage, character_id)
	return hits

func _damage_chain(first: Dictionary, radius: float, count: int, damage: int, character_id: String) -> int:
	var hit_ids := [first.monster_id]
	var hits := _damage_monster(first, damage, character_id)
	while hit_ids.size() < count:
		var origin: Vector2 = monsters[hit_ids.back()].position
		var chained_monster := {}
		for monster in monsters.values():
			if monster.health > 0 and not hit_ids.has(monster.monster_id) and origin.distance_to(monster.position) <= radius:
				chained_monster = monster
				break
		if chained_monster.is_empty():
			break
		hit_ids.append(chained_monster.monster_id)
		hits += _damage_monster(chained_monster, damage, character_id)
	return hits

func _apply_passive(character: Dictionary, skill: Dictionary, hit_count: int) -> void:
	if hit_count < 3:
		return
	var passive_trait: Dictionary = trait_definitions.get(class_definitions[character.class_id].passive_trait_id, {})
	if passive_trait.is_empty():
		return
	if passive_trait.effect == "three_hit_mana_refund":
		character.mana = mini(character.maximum_mana, character.mana + int(passive_trait.mana_refund))
	elif passive_trait.effect == "three_hit_vigor":
		if tick < int(character.cooldowns.get(passive_trait.id, 0)):
			return
		character.cooldowns[passive_trait.id] = tick + ceili(float(passive_trait.internal_cooldown_seconds) * TICK_RATE)
		character.maximum_health = character_maximum_health + int(passive_trait.health_bonus)
		character.health = mini(character.maximum_health, character.health + int(passive_trait.heal))
		character.effects[passive_trait.id] = {"until_tick": tick + ceili(float(passive_trait.duration_seconds) * TICK_RATE), "health_bonus": passive_trait.health_bonus}

func _heal_character(target: Dictionary, amount: int, caster: Dictionary, skill: Dictionary) -> int:
	var missing := int(target.maximum_health) - int(target.health)
	var restored := mini(missing, amount)
	target.health += restored
	var overheal := amount - restored
	var passive_trait: Dictionary = trait_definitions.get(class_definitions[caster.class_id].passive_trait_id, {})
	if overheal > 0 and passive_trait.get("effect") == "overheal_barrier":
		_add_barrier(target, "%s:%s" % [caster.character_id, passive_trait.id], overheal, float(passive_trait.duration_seconds))
	events.append({"type": "healed", "character_id": target.character_id, "amount": restored, "tick": tick})
	return 0

func _add_barrier(target: Dictionary, contribution_id: String, amount: int, duration_seconds: float) -> void:
	var current := _barrier_value(target)
	var existing: Dictionary = target.barrier_contributions.get(contribution_id, {})
	current -= int(existing.get("amount", 0))
	var capped := mini(amount, maxi(0, int(floor(float(target.maximum_health) * barrier_cap_ratio)) - current))
	target.barrier_contributions[contribution_id] = {"amount": capped, "until_tick": tick + ceili(duration_seconds * TICK_RATE)}

func _apply_damage_to_character(character: Dictionary, amount: int, source: String) -> void:
	var reduced := float(amount) * (1.0 - float(character.get("incoming_damage_reduction", 0.0)))
	for effect in character.effects.values():
		if effect.has("damage_reduction"):
			reduced *= 1.0 - float(effect.damage_reduction)
	var remaining := maxi(0, ceili(reduced))
	for contribution_id in character.barrier_contributions.keys():
		if remaining <= 0:
			break
		var contribution: Dictionary = character.barrier_contributions[contribution_id]
		var absorbed := mini(remaining, int(contribution.amount))
		contribution.amount -= absorbed
		remaining -= absorbed
		if contribution.amount <= 0:
			character.barrier_contributions.erase(contribution_id)
	character.health = maxi(0, int(character.health) - remaining)
	_sync_character_to_journey(character)
	events.append({"type": "monster_hit", "monster_id": source, "character_id": character.character_id, "damage": amount, "tick": tick})
	if character.health == 0:
		character.dead_until_tick = tick + TICK_RATE
		character.basic_attack_target_id = ""

func _expire_character_state(character: Dictionary) -> void:
	for contribution_id in character.barrier_contributions.keys():
		if tick >= int(character.barrier_contributions[contribution_id].until_tick):
			character.barrier_contributions.erase(contribution_id)
	for effect_id in character.effects.keys():
		if tick >= int(character.effects[effect_id].until_tick):
			var effect: Dictionary = character.effects[effect_id]
			if effect.has("health_bonus"):
				character.maximum_health = character_maximum_health
				character.health = mini(character.health, character.maximum_health)
			character.effects.erase(effect_id)

func _barrier_value(character: Dictionary) -> int:
	var total := 0
	for contribution in character.barrier_contributions.values():
		total += int(contribution.amount)
	return total

func _sync_journey_state(character: Dictionary, state: Dictionary) -> void:
	character.journey_state = state.duplicate(true)
	character.health = int(state.get("health", character.health))
	character.maximum_health = int(state.get("maximum_health", character.maximum_health))
	character.mana = int(state.get("mana", character.mana))
	character.maximum_mana = int(state.get("maximum_mana", character.maximum_mana))

func _sync_character_to_journey(character: Dictionary) -> void:
	var state: Dictionary = journey.characters.get(character.character_id, {})
	if state.is_empty():
		return
	state.health = character.health
	state.maximum_health = character.maximum_health
	state.mana = character.mana
	state.maximum_mana = character.maximum_mana

func _is_in_combat(character: Dictionary) -> bool:
	if not str(character.get("basic_attack_target_id", "")).is_empty() or not character.get("channels", []).is_empty():
		return true
	for monster in monsters.values():
		var owner_character_id := str(monster.get("owner_character_id", ""))
		if monster.health > 0 and (owner_character_id.is_empty() or owner_character_id == str(character.character_id)) and character.position.distance_to(monster.position) <= interest_radius:
			return true
	return false

func _scaled_damage(character: Dictionary, skill: Dictionary) -> int:
	var damage := (float(skill.damage) + float(skill.get("energy_scale", 0.0)) * float(character.energy) + float(skill.get("agility_scale", 0.0)) * float(character.agility)) * (1.0 + float(character.get("damage_bonus", 0.0)) + float(character.get("equipment_damage_bonus", 0.0)))
	for effect in character.effects.values():
		damage *= 1.0 + float(effect.get("damage_bonus", 0.0))
	return ceili(damage)

func _heal_amount(character: Dictionary, skill: Dictionary) -> int:
	return ceili(float(skill.get("heal", 0)) + float(skill.get("energy_scale", 0.0)) * float(character.energy))

func _barrier_amount(character: Dictionary, skill: Dictionary) -> int:
	return ceili(float(skill.get("barrier_base", 0)) + float(skill.get("barrier_energy_scale", 0.0)) * float(character.energy) + float(skill.get("barrier_agility_scale", 0.0)) * float(character.agility))

func _nearest_living_character(origin: Vector2) -> Dictionary:
	var nearest := {}
	var nearest_distance := INF
	for character in characters.values():
		if character.health > 0 and origin.distance_to(character.position) < nearest_distance:
			nearest = character
			nearest_distance = origin.distance_to(character.position)
	return nearest

func _spawn_pack(pack_size: int, spawn_regions: Array = [], hotspot_id := "", owner_character_id := "", monster_definition: Dictionary = {}, world_band_id := "", reward_source := "") -> void:
	var pack_health := int(monster_definition.get("maximum_health", monster_health))
	var pack_damage := int(monster_definition.get("damage", monster_damage))
	var public_pack := owner_character_id.is_empty() and not hotspot_id.is_empty()
	var removable_ids: Array = []
	for monster_id in monsters:
		var existing_owner := str(monsters[monster_id].get("owner_character_id", ""))
		var is_legacy_seed := existing_owner.is_empty() and str(monsters[monster_id].get("hotspot_id", "")).is_empty()
		if is_legacy_seed or (not public_pack and existing_owner == owner_character_id):
			removable_ids.append(monster_id)
	for monster_id in removable_ids:
		monsters.erase(monster_id)
	var legacy_ids := not public_pack and (owner_character_id.is_empty() or characters.size() == 1)
	if spawn_regions.is_empty():
		for index in pack_size:
			var legacy_monster_id := _pack_monster_id(index, legacy_ids, public_pack, hotspot_id, owner_character_id)
			monsters[legacy_monster_id] = {"monster_id": legacy_monster_id, "position": Vector2(360.0 + (index % 5) * 42.0, 350.0 + (index / 5) * 44.0), "health": pack_health, "maximum_health": pack_health, "damage": pack_damage, "next_attack_tick": 0, "hotspot_id": hotspot_id, "world_band_id": world_band_id, "reward_source": reward_source, "spawn_region_id": "", "owner_character_id": owner_character_id}
		return
	var region: Dictionary = {}
	if not spawn_regions.is_empty():
		region = spawn_regions[spawn_region_rotation % spawn_regions.size()]
		spawn_region_rotation += 1
	var origin := Vector2(float(region.get("origin", [360, 350])[0]), float(region.get("origin", [360, 350])[1]))
	var radius := float(region.get("radius", 76.0))
	for index in pack_size:
		var angle := float(index) / float(maxi(1, pack_size)) * TAU
		var position := origin + Vector2(cos(angle), sin(angle)) * minf(radius * 0.55, 42.0 + float(index % 3) * 8.0)
		var monster_id := _pack_monster_id(index, legacy_ids, public_pack, hotspot_id, owner_character_id)
		monsters[monster_id] = {"monster_id": monster_id, "position": position, "health": pack_health, "maximum_health": pack_health, "damage": pack_damage, "next_attack_tick": 0, "hotspot_id": hotspot_id, "world_band_id": world_band_id, "reward_source": reward_source, "spawn_region_id": region.get("id", ""), "owner_character_id": owner_character_id}

func _pack_monster_id(index: int, legacy_ids: bool, public_pack: bool, hotspot_id: String, owner_character_id: String) -> String:
	if legacy_ids:
		return "monster.%d" % (index + 1)
	if public_pack:
		return "monster:public:%s:%d" % [hotspot_id, index + 1]
	return "monster:%s:%d" % [owner_character_id, index + 1]

func _has_living_public_pack(hotspot_id: String) -> bool:
	for monster in monsters.values():
		if str(monster.get("hotspot_id", "")) == hotspot_id and str(monster.get("owner_character_id", "")) == "" and int(monster.get("health", 0)) > 0:
			return true
	return false

func _spawn_monster_rewards(monster: Dictionary, character_id: String) -> void:
	var gold := journey.gold_reward(character_id, str(monster.get("hotspot_id", "")))
	var drop_base_id := "ground-drop:%s:%s:%s" % [instance_id, monster.monster_id, tick]
	if gold > 0:
		ground_drops.spawn({"drop_id": "%s:gold" % drop_base_id, "position": monster.position, "kind": "gold", "gold": gold, "eligible_character_ids": [character_id]})
	var character: Dictionary = characters.get(character_id, {})
	for item in equipment_definitions.values():
		if item.get("rarity", "") == "Legendary":
			continue
		if str(item.class_id) == str(character.get("class_id", "")) and not character.get("equipment_inventory", []).has(item.id) and not ground_drops.has_uncollected_item(character_id, item.id):
			ground_drops.spawn({"drop_id": "%s:%s" % [drop_base_id, item.id], "position": monster.position, "kind": "equipment", "item_id": item.id, "eligible_character_ids": [character_id]})
			break
	var reward_source := str(monster.get("reward_source", ""))
	if not ["Elite", "Boss"].has(reward_source):
		return
	var source_id := str(monster.get("world_band_id", "")) if reward_source == "Elite" else str(monster.get("hotspot_id", ""))
	var legendary := select_legendary_reward(character_id, reward_source, source_id, tick + str(monster.monster_id).hash())
	if legendary.is_empty() or character.get("equipment_inventory", []).has(legendary.id) or ground_drops.has_uncollected_item(character_id, legendary.id):
		return
	ground_drops.spawn({
		"drop_id": "%s:%s" % [drop_base_id, legendary.id],
		"position": monster.position,
		"kind": "equipment",
		"item_id": legendary.id,
		"rarity": "Legendary",
		"display_name": legendary.display_name,
		"affixes": legendary.affixes,
		"visual_id": legendary.visual_id,
		"source_kind": legendary.source_kind,
		"eligible_character_ids": [character_id]
	})

func _definitions_by_id(definitions: Array) -> Dictionary:
	var by_id := {}
	for definition in definitions:
		by_id[definition.id] = definition
	return by_id

func _equipment_state(class_id: String, inventory: Array, equipped_item_ids: Dictionary) -> Dictionary:
	if not (inventory is Array) or not (equipped_item_ids is Dictionary):
		return {}
	var normalized_inventory: Array = []
	for item_id in inventory:
		if not (item_id is String) or not equipment_definitions.has(item_id) or normalized_inventory.has(item_id):
			return {}
		normalized_inventory.append(item_id)
	var normalized_equipped := {}
	var damage_bonus := 0.0
	for slot in equipped_item_ids:
		var equipped_item_id: Variant = equipped_item_ids[slot]
		if not (slot is String) or not (equipped_item_id is String) or not normalized_inventory.has(equipped_item_id):
			return {}
		var item: Dictionary = equipment_definitions.get(equipped_item_id, {})
		if item.is_empty() or str(item.slot) != slot or str(item.class_id) != class_id:
			return {}
		normalized_equipped[slot] = equipped_item_id
		damage_bonus += float(item.damage_bonus)
	return {"inventory": normalized_inventory, "equipped_item_ids": normalized_equipped, "damage_bonus": damage_bonus}

func _class_id_for(value: String) -> String:
	return value if value.begins_with("class.") else "class.%s" % value.to_lower()

func _build_path(kit: Dictionary, build_path_id: String) -> Dictionary:
	for build_path in kit.get("build_paths", []):
		if build_path.id == build_path_id:
			return build_path
	return kit.get("build_paths", [])[0] if build_path_id.is_empty() and not kit.get("build_paths", []).is_empty() else {}

func _skill_range(character: Dictionary, skill: Dictionary) -> float:
	return float(skill.range) + float(character.get("melee_reach_bonus", 0)) if float(skill.range) <= 100 else float(skill.range)

func _configure_legacy_basic_attack(rules: Dictionary) -> void:
	var skill := {"id": "skill.arcane_bolt", "kind": "Basic Attack", "targeting": "selected_enemy", "effect": "damage_target", "damage": rules.get("basic_damage", 54), "range": rules.get("basic_range", 64.0), "cooldown_seconds": float(rules.get("basic_cooldown_ticks", 7)) / TICK_RATE}
	skill_definitions[skill.id] = skill
	class_definitions["class.mage"] = {"id": "class.mage", "basic_attack_id": skill.id, "active_skill_ids": [], "passive_trait_id": "", "base_energy": 20, "base_agility": 20, "build_paths": [{"id": "build.mage.legacy", "allocated_energy": 0, "allocated_agility": 0}]}

func _input_vector(value) -> Variant:
	if not (value is Array) or value.size() != 2 or not (value[0] is float or value[0] is int) or not (value[1] is float or value[1] is int):
		return null
	var move := Vector2(float(value[0]), float(value[1]))
	return move if move.length() <= 1.001 else null

func _input_point(value) -> Variant:
	if not (value is Array) or value.size() != 2 or not (value[0] is float or value[0] is int) or not (value[1] is float or value[1] is int):
		return null
	return Vector2(float(value[0]), float(value[1]))

func _selected_target_needs_approach(character: Dictionary, input: Dictionary) -> bool:
	var target_id := str(input.get("target_id", ""))
	if not monsters.has(target_id) or monsters[target_id].health <= 0:
		return false
	return character.position.distance_to(monsters[target_id].position) > _skill_range(character, skill_definitions[str(input.action_id)])

func _charge_crosses_blocked_terrain(start: Vector2, destination: Vector2) -> bool:
	for segment in blocked_terrain_segments:
		if segment is Array and segment.size() == 2 and segment[0] is Array and segment[1] is Array and segment[0].size() == 2 and segment[1].size() == 2:
			if Geometry2D.segment_intersects_segment(start, destination, _input_point(segment[0]), _input_point(segment[1])) != null:
				return true
	return false

func _character_snapshot(character: Dictionary) -> Dictionary:
	return {"character_id": character.character_id, "position": [character.position.x, character.position.y], "health": character.health, "maximum_health": character.maximum_health, "mana": character.mana, "maximum_mana": character.maximum_mana, "barrier": _barrier_value(character), "journey_state": character.get("journey_state", {}).duplicate(true)}

func _monster_snapshot(monster: Dictionary) -> Dictionary:
	return {"monster_id": monster.monster_id, "position": [monster.position.x, monster.position.y], "health": monster.health, "maximum_health": monster.maximum_health}

func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}

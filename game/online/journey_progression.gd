class_name JourneyProgression
extends RefCounted

const RECOVERY_IN_COMBAT_PER_SECOND := 0.02
const RECOVERY_OUT_OF_COMBAT_PER_SECOND := 0.10

var definitions: Dictionary = {}
var characters: Dictionary = {}

func configure(journey_definitions: Dictionary) -> void:
	definitions = journey_definitions.duplicate(true)

func create_character(character_id: String, maximum_health: int, maximum_mana: int, existing_state: Dictionary = {}) -> Dictionary:
	var state := existing_state.duplicate(true) if not existing_state.is_empty() else {
		"character_id": character_id,
		"level": 1,
		"experience": 0,
		"gold": int(definitions.get("starting_gold", 0)),
		"health": maximum_health,
		"maximum_health": maximum_health,
		"mana": maximum_mana,
		"maximum_mana": maximum_mana,
		"current_map_id": _first_map_id(),
		"current_hub": "",
		"current_world_band_id": "",
		"current_hotspot_id": "",
		"unlocked_map_ids": [_first_map_id()],
		"unlocked_route_ids": [],
		"potion_inventory": {"potion.small": 3, "potion.medium": 1, "potion.large": 0},
		"potion_cooldown_until_tick": 0,
		"progression_epoch": 0,
		"progression_sequence": 0,
		"health_recovery_remainder": 0.0,
		"mana_recovery_remainder": 0.0,
		"last_progression_tick": 0
	}
	state.character_id = character_id
	# Durable progression never resumes a live combat position after a Map
	# Admission. Reconstruct the live resources and safe hub from progression.
	state.maximum_health = maximum_health if not state.has("maximum_health") else int(state.maximum_health)
	state.maximum_mana = maximum_mana if not state.has("maximum_mana") else int(state.maximum_mana)
	state.health = state.maximum_health
	state.mana = state.maximum_mana
	state.current_hotspot_id = ""
	state.current_world_band_id = ""
	state.potion_cooldown_until_tick = 0
	state.progression_epoch = int(state.get("progression_epoch", 0))
	if str(state.get("current_hub", "")).is_empty():
		state.current_hub = _map_by_id(str(state.current_map_id)).get("primary_hub", "")
	if not state.has("unlocked_map_ids") or not (state.unlocked_map_ids is Array):
		state.unlocked_map_ids = [_first_map_id()]
	if not state.has("unlocked_route_ids") or not (state.unlocked_route_ids is Array):
		state.unlocked_route_ids = []
	if not state.has("potion_inventory") or not (state.potion_inventory is Dictionary):
		state.potion_inventory = {"potion.small": 3, "potion.medium": 1, "potion.large": 0}
	characters[character_id] = state
	return _public_state(state)

func state(character_id: String) -> Dictionary:
	return _public_state(characters.get(character_id, {}))

func enter_hotspot(character_id: String, hotspot_id: String) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	var hotspot: Dictionary = _hotspot_by_id(str(state.get("current_map_id", "")), hotspot_id)
	if state.is_empty() or hotspot.is_empty():
		return _rejected("hotspot_unavailable")
	if int(state.level) < int(hotspot.minimum_level):
		return _rejected("hotspot_level_required")
	state.current_world_band_id = _world_band_for_hotspot(str(state.current_map_id), hotspot_id).get("id", "")
	state.current_hotspot_id = hotspot_id
	_touch(state)
	var pack := hotspot.duplicate(true)
	pack["world_band_id"] = state.current_world_band_id
	pack["reward_source"] = "Boss" if str(hotspot.get("kind", "")) == "Boss Encounter" else "Elite"
	return {"accepted": true, "journey_state": _public_state(state), "pack": pack}

func travel(character_id: String, route_id: String, reset_count := 0) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return _rejected("character_unavailable")
	var route: Dictionary = _route_by_id(str(state.current_map_id), route_id)
	if route.is_empty():
		return _rejected("route_unavailable")
	if int(state.level) < int(route.required_level):
		return _rejected("route_level_required")
	if int(reset_count) < int(route.get("required_reset_count", 0)):
		return _rejected("route_reset_required")
	if not str(state.get("current_hotspot_id", "")).is_empty():
		return _rejected("route_requires_primary_hub")
	if not state.unlocked_route_ids.has(route.id):
		state.unlocked_route_ids.append(route.id)
	state.current_map_id = route.destination_map_id
	state.current_hub = route.destination_hub
	state.current_world_band_id = ""
	state.current_hotspot_id = ""
	if not state.unlocked_map_ids.has(route.destination_map_id):
		state.unlocked_map_ids.append(route.destination_map_id)
	_touch(state)
	return {"accepted": true, "journey_state": _public_state(state), "route_id": route.id, "route_unlocked": true, "destination_map_id": route.destination_map_id}

func return_to_hub(character_id: String) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return _rejected("character_unavailable")
	state.current_hub = _map_by_id(str(state.current_map_id)).get("primary_hub", "")
	state.current_world_band_id = ""
	state.current_hotspot_id = ""
	_touch(state)
	return {"accepted": true, "journey_state": _public_state(state)}

func record_monster_defeat(character_id: String, hotspot_id := "", progression_tick := 0) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return {}
	var active_hotspot_id := hotspot_id if not hotspot_id.is_empty() else str(state.get("current_hotspot_id", ""))
	var hotspot: Dictionary = _hotspot_by_id(str(state.current_map_id), active_hotspot_id)
	if hotspot.is_empty():
		return {}
	var experience := _relevant_experience(state, hotspot)
	state.experience += experience
	state.last_progression_tick = progression_tick
	_touch(state, progression_tick)
	var levels_gained := 0
	var maximum_level := int(definitions.get("experience_curve", {}).get("maximum_level", 400))
	while int(state.level) < maximum_level and int(state.experience) >= experience_to_next_level(int(state.level)):
		state.experience -= experience_to_next_level(int(state.level))
		state.level += 1
		levels_gained += 1
	if levels_gained > 0:
		state.maximum_health += levels_gained * 5
		state.maximum_mana += levels_gained * 4
		state.health = state.maximum_health
		state.mana = state.maximum_mana
	return {"accepted": true, "experience": experience, "levels_gained": levels_gained, "journey_state": _public_state(state)}

func gold_reward(character_id: String, hotspot_id := "") -> int:
	var state: Dictionary = characters.get(character_id, {})
	var active_hotspot_id := hotspot_id if not hotspot_id.is_empty() else str(state.get("current_hotspot_id", ""))
	return int(_hotspot_by_id(str(state.get("current_map_id", "")), active_hotspot_id).get("gold", 0))

func experience_to_next_level(level: int) -> int:
	var curve: Dictionary = definitions.get("experience_curve", {})
	return int(curve.get("base", 80)) + maxi(0, level - 1) * int(curve.get("per_level", 40))

func recover(character_id: String, seconds: float, in_combat: bool, progression_tick := 0) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty() or seconds <= 0:
		return state.duplicate(true)
	var rate := RECOVERY_IN_COMBAT_PER_SECOND if in_combat else RECOVERY_OUT_OF_COMBAT_PER_SECOND
	var health_recovery := float(state.maximum_health) * rate * seconds + float(state.get("health_recovery_remainder", 0.0))
	var mana_recovery := float(state.maximum_mana) * rate * seconds + float(state.get("mana_recovery_remainder", 0.0))
	var health_restored := floori(health_recovery)
	var mana_restored := floori(mana_recovery)
	state.health = mini(int(state.maximum_health), int(state.health) + health_restored)
	state.mana = mini(int(state.maximum_mana), int(state.mana) + mana_restored)
	state.health_recovery_remainder = health_recovery - health_restored
	state.mana_recovery_remainder = mana_recovery - mana_restored
	state.last_progression_tick = progression_tick
	return _public_state(state)

func use_potion(character_id: String, potion_id: String, current_tick: int) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return _rejected("character_unavailable")
	var potion: Dictionary = _potion_by_id(potion_id)
	if potion.is_empty():
		return _rejected("potion_unavailable")
	if int(state.potion_inventory.get(potion_id, 0)) <= 0:
		return _rejected("potion_not_owned")
	if current_tick < int(state.get("potion_cooldown_until_tick", 0)):
		return _rejected("potion_cooldown")
	state.potion_inventory[potion_id] -= 1
	state.health = mini(int(state.maximum_health), int(state.health) + int(potion.health_restore))
	state.mana = mini(int(state.maximum_mana), int(state.mana) + int(potion.mana_restore))
	state.potion_cooldown_until_tick = current_tick + ceili(float(potion.cooldown_seconds) * 20.0)
	_touch(state)
	return {"accepted": true, "potion_id": potion_id, "journey_state": _public_state(state)}

func buy_potion(character_id: String, potion_id: String) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return _rejected("character_unavailable")
	var potion: Dictionary = _potion_by_id(potion_id)
	if potion.is_empty():
		return _rejected("potion_unavailable")
	if not str(state.get("current_hotspot_id", "")).is_empty():
		return _rejected("shop_requires_primary_hub")
	if int(state.gold) < int(potion.gold_cost):
		return _rejected("gold_required")
	state.gold -= int(potion.gold_cost)
	state.potion_inventory[potion_id] = int(state.potion_inventory.get(potion_id, 0)) + 1
	_touch(state)
	return {"accepted": true, "potion_id": potion_id, "journey_state": _public_state(state)}

func available_hotspots(character_id: String) -> Array:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return []
	var result: Array = []
	var map_definition: Dictionary = _map_by_id(str(state.current_map_id))
	for band in map_definition.get("world_bands", []):
		for hotspot in band.get("hotspots", []):
			if int(state.level) >= int(hotspot.minimum_level):
				result.append(hotspot.duplicate(true))
	return result

func available_routes(character_id: String) -> Array:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return []
	var result: Array = []
	for route in _map_by_id(str(state.current_map_id)).get("routes", []):
		result.append(route.duplicate(true))
	return result

func durable_state(character_id: String) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	if state.is_empty():
		return {}
	return {
		"character_id": character_id,
		"level": int(state.level),
		"experience": int(state.experience),
		"gold": int(state.gold),
		"current_map_id": str(state.current_map_id),
		"unlocked_map_ids": state.unlocked_map_ids.duplicate(),
		"unlocked_route_ids": state.unlocked_route_ids.duplicate(),
		"potion_inventory": state.potion_inventory.duplicate(true),
		"progression_epoch": int(state.get("progression_epoch", 0)),
		"progression_sequence": int(state.get("progression_sequence", 0))
	}

func reset_eligibility(character_id: String) -> Dictionary:
	var state: Dictionary = characters.get(character_id, {})
	var reset: Dictionary = definitions.get("reset", {})
	if state.is_empty() or int(state.get("level", 0)) < int(reset.get("required_level", 0)) or str(state.get("current_map_id", "")) != str(reset.get("interaction_map_id", "")) or str(state.get("current_hub", "")) != str(reset.get("interaction_hub", "")) or not str(state.get("current_hotspot_id", "")).is_empty():
		return _rejected("reset_ineligible")
	return {"accepted": true}

func apply_durable_reset(character_id: String, durable_state: Dictionary, maximum_health: int, maximum_mana: int) -> Dictionary:
	if not characters.has(character_id):
		return _rejected("character_unavailable")
	return create_character(character_id, maximum_health, maximum_mana, durable_state)

func _relevant_experience(state: Dictionary, hotspot: Dictionary) -> int:
	var minimum_level := int(hotspot.minimum_level)
	var level := int(state.level)
	var multiplier := 1.0 if abs(level - minimum_level) <= 4 else (0.5 if level > minimum_level + 4 else 0.75)
	return maxi(1, ceili(float(hotspot.experience) * multiplier))

func _first_map_id() -> String:
	var maps: Array = definitions.get("maps", [])
	return str(maps[0].id) if not maps.is_empty() else ""

func _map_by_id(map_id: String) -> Dictionary:
	for map_definition in definitions.get("maps", []):
		if map_definition.id == map_id:
			return map_definition
	return {}

func _world_band_for_hotspot(map_id: String, hotspot_id: String) -> Dictionary:
	for band in _map_by_id(map_id).get("world_bands", []):
		for hotspot in band.get("hotspots", []):
			if hotspot.id == hotspot_id:
				return band
	return {}

func _hotspot_by_id(map_id: String, hotspot_id: String) -> Dictionary:
	for band in _map_by_id(map_id).get("world_bands", []):
		for hotspot in band.get("hotspots", []):
			if hotspot.id == hotspot_id:
				return hotspot
	return {}

func _route_by_id(map_id: String, route_id: String) -> Dictionary:
	for route in _map_by_id(map_id).get("routes", []):
		if route.id == route_id:
			return route
	return {}

func _potion_by_id(potion_id: String) -> Dictionary:
	for potion in definitions.get("potions", []):
		if potion.id == potion_id:
			return potion
	return {}

func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}

func _touch(state: Dictionary, progression_tick := -1) -> void:
	state.progression_sequence = int(state.get("progression_sequence", 0)) + 1
	if progression_tick >= 0:
		state.last_progression_tick = progression_tick

func _public_state(state: Dictionary) -> Dictionary:
	if state.is_empty():
		return {}
	var copy := state.duplicate(true)
	copy.experience_to_next_level = experience_to_next_level(int(copy.get("level", 1)))
	return copy

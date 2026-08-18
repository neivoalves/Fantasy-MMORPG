class_name ContentPackage
extends RefCounted

const SCHEMA_VERSION := "content.schema.v2"
const DEFINITION_GROUPS := ["classes", "skills", "traits", "monsters", "maps", "equipment"]
const REQUIRED_COMPATIBILITY := {
	"protocol": "gameplay.protocol.v1",
	"interface": "combat.interface.v1",
	"schema": "content.schema.v2",
	"server_content": "server_content.v1",
	"display": "phase_0.display.v1"
}
const SKILL_EFFECT_CONTRACTS := {
	"damage_target": {"targeting": ["selected_enemy"], "fields": []}, "charge": {"targeting": ["selected_enemy"], "fields": []},
	"damage_line": {"targeting": ["selected_enemy"], "fields": ["radius"]}, "damage_area": {"targeting": ["selected_enemy", "ground", "self"], "fields": ["radius"]},
	"damage_chain": {"targeting": ["selected_enemy"], "fields": ["radius", "chain_count"]}, "channel_damage_area": {"targeting": ["self"], "fields": ["radius", "duration_seconds", "tick_seconds"]},
	"damage_reduction": {"targeting": ["self"], "fields": ["duration_seconds", "damage_reduction"]}, "barrier": {"targeting": ["friendly"], "fields": ["barrier_base", "duration_seconds"]},
	"heal": {"targeting": ["friendly"], "fields": ["heal"]}, "damage_buff": {"targeting": ["self"], "fields": ["duration_seconds", "damage_bonus"]},
	"sanctuary": {"targeting": ["ground"], "fields": ["radius", "cast_seconds", "heal"]}
}
const TRAIT_EFFECT_CONTRACTS := {"three_hit_vigor": ["duration_seconds", "internal_cooldown_seconds", "health_bonus", "heal"], "three_hit_mana_refund": ["mana_refund"], "overheal_barrier": ["duration_seconds"]}

static func admit_from_file(path: String, runtime_simulation: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _rejected("Content Package is missing: %s" % path)
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return _rejected("Content Package JSON is invalid: %s" % json.get_error_message())
	if not (json.data is Dictionary):
		return _rejected("Content Package root must be an object.")
	return admit_document(json.data, runtime_simulation)

static func admit_document(document: Dictionary, runtime_simulation: String) -> Dictionary:
	var validation_error := _validate(document, runtime_simulation)
	if not validation_error.is_empty():
		return _rejected(validation_error)
	var authoritative: Dictionary = _deep_freeze({
		"package_id": document.package_id,
		"schema_version": document.schema_version,
		"compatibility_manifest": document.compatibility_manifest,
		"definitions": {
			"classes": document.classes,
			"skills": document.skills,
			"traits": document.traits,
			"monsters": document.monsters,
			"maps": document.maps,
			"equipment": document.equipment,
			"journey": document.get("journey", {})
		}
	})
	var digest := _digest(authoritative)
	var display: Dictionary = _deep_freeze({
		"package_id": document.package_id,
		"schema_version": document.schema_version,
		"digest": digest,
		"definitions": {
			"classes": _display_definitions(document.classes),
			"skills": _display_definitions(document.skills),
			"traits": _display_definitions(document.traits),
			"monsters": _display_definitions(document.monsters),
			"maps": _display_definitions(document.maps),
			"equipment": _display_equipment_definitions(document.equipment),
			"journey": _display_journey(document.get("journey", {}))
		}
	})
	var identified_authoritative: Dictionary = _deep_freeze({"digest": digest, "package": authoritative})
	return {"accepted": true, "authoritative": identified_authoritative, "display": display}

static func _validate(document: Dictionary, runtime_simulation: String) -> String:
	for field in ["package_id", "schema_version", "compatibility_manifest"] + DEFINITION_GROUPS:
		if not document.has(field):
			return "Content Package is missing required field: %s." % field
	if not _is_definition_id(document.package_id):
		return "Content Package package_id is not a stable Content Definition identity."
	if document.schema_version != SCHEMA_VERSION:
		return "Content Package schema is unsupported: %s." % document.schema_version
	if not (document.compatibility_manifest is Dictionary):
		return "Content Package is missing its Compatibility Manifest."
	for compatibility_name in REQUIRED_COMPATIBILITY:
		if document.compatibility_manifest.get(compatibility_name) != REQUIRED_COMPATIBILITY[compatibility_name]:
			return "Content Package %s compatibility does not match this runtime." % compatibility_name
	if document.compatibility_manifest.simulation != runtime_simulation:
		return "Content Package simulation compatibility does not match this runtime."
	if document.compatibility_manifest.schema != document.schema_version:
		return "Content Package schema Compatibility Manifest entry does not match schema_version."
	var identities := {}
	var identities_by_group := {}
	for group in DEFINITION_GROUPS:
		var definitions = document[group]
		if not (definitions is Array) or definitions.is_empty():
			return "Content Package requires a non-empty %s definition group." % group
		var group_identities := {}
		identities_by_group[group] = group_identities
		for definition in definitions:
			if not (definition is Dictionary) or not definition.has("id") or not definition.has("display_name"):
				return "Every %s definition requires id and display_name." % group
			if not _is_definition_id(definition.id):
				return "Content Definition identity is invalid: %s." % definition.id
			if identities.has(definition.id):
				return "Content Definition identity is duplicated: %s." % definition.id
			identities[definition.id] = true
			group_identities[definition.id] = true
	var journey_hotspot_kinds := _journey_hotspot_kinds(document.get("journey", {}))
	for class_definition in document.classes:
		if not _has_fields(class_definition, ["basic_attack_id", "active_skill_ids", "shop_active_skill_id", "dropped_active_skill_ids", "skill_book_sources", "passive_trait_id", "base_energy", "base_agility", "build_paths"]):
			return "Every class requires Basic Attack, five Active Skills, Skill access, a Passive Trait, Energy, and Agility."
		if not identities_by_group["skills"].has(class_definition.basic_attack_id):
			return "Class references a missing Basic Attack: %s." % class_definition.basic_attack_id
		var basic_attack_definition: Dictionary = _definition_by_id(document.skills, class_definition.basic_attack_id)
		if basic_attack_definition.kind != "Basic Attack" or basic_attack_definition.targeting != "selected_enemy":
			return "Class Basic Attack must reference a selected-enemy Basic Attack Skill."
		if not (class_definition.active_skill_ids is Array) or class_definition.active_skill_ids.size() != 5:
			return "Every class requires exactly five Active Skill references."
		for skill_id in class_definition.active_skill_ids:
			if not identities_by_group["skills"].has(skill_id):
				return "Class references a missing Active Skill: %s." % skill_id
			var active_skill_definition: Dictionary = _definition_by_id(document.skills, skill_id)
			if active_skill_definition.kind != "Active Skill":
				return "Class Active Skill reference must name an Active Skill."
		var dropped_references_valid := true
		for dropped_skill_id in class_definition.dropped_active_skill_ids:
			if not class_definition.active_skill_ids.has(dropped_skill_id):
				dropped_references_valid = false
		if not class_definition.active_skill_ids.has(class_definition.shop_active_skill_id) or not dropped_references_valid or class_definition.dropped_active_skill_ids.size() != 4 or class_definition.dropped_active_skill_ids.has(class_definition.shop_active_skill_id):
			return "Every class must identify one shop Active Skill and four dropped Active Skills."
		if not (class_definition.skill_book_sources is Array) or class_definition.skill_book_sources.size() != class_definition.dropped_active_skill_ids.size():
			return "Every dropped Active Skill requires ordinary, Boss, and Mentor access."
		var sourced_skill_ids := {}
		for source in class_definition.skill_book_sources:
			if not (source is Dictionary) or not _has_fields(source, ["skill_id", "normal_drop_hotspot_ids", "boss_guarantee_hotspot_ids", "normal_drop_every_attempts", "mentor_offer_after_normal_attempts"]) or not class_definition.dropped_active_skill_ids.has(source.get("skill_id", "")) or sourced_skill_ids.has(source.get("skill_id", "")) or not (source.normal_drop_hotspot_ids is Array) or source.normal_drop_hotspot_ids.is_empty() or source.normal_drop_hotspot_ids.any(func(hotspot_id): return not journey_hotspot_kinds.has(hotspot_id) or journey_hotspot_kinds.get(hotspot_id) == "Boss Encounter") or not (source.boss_guarantee_hotspot_ids is Array) or source.boss_guarantee_hotspot_ids.is_empty() or source.boss_guarantee_hotspot_ids.any(func(hotspot_id): return journey_hotspot_kinds.get(hotspot_id) != "Boss Encounter") or not _is_positive_number(source.normal_drop_every_attempts) or not _is_positive_number(source.mentor_offer_after_normal_attempts) or int(source.mentor_offer_after_normal_attempts) >= int(source.normal_drop_every_attempts):
				return "Every dropped Active Skill requires ordinary coverage, an additive Boss guarantee, and an earlier Mentor Offer."
			sourced_skill_ids[source.skill_id] = true
		if not identities_by_group["traits"].has(class_definition.passive_trait_id):
			return "Class references a missing Passive Trait: %s." % class_definition.passive_trait_id
		if not _is_positive_number(class_definition.base_energy) or not _is_positive_number(class_definition.base_agility):
			return "Class Energy and Agility must be positive."
		if not (class_definition.build_paths is Array) or class_definition.build_paths.size() < 2:
			return "Every class requires its approved build paths."
		for build_path in class_definition.build_paths:
			if not (build_path is Dictionary) or not _has_fields(build_path, ["id", "display_name", "allocated_energy", "allocated_agility"]) or not _is_definition_id(build_path.id) or not _is_number(build_path.allocated_energy) or not _is_number(build_path.allocated_agility):
				return "Every build path requires an identity, display name, and allocated attributes."
	for map_definition in document.maps:
		if not _has_fields(map_definition, ["monster_ids", "barrier_cap_ratio", "blocked_terrain_segments"]) or not (map_definition.monster_ids is Array) or map_definition.monster_ids.is_empty() or not (map_definition.blocked_terrain_segments is Array) or not _is_positive_number(map_definition.barrier_cap_ratio) or map_definition.barrier_cap_ratio > 1:
			return "Every Map requires monster references, blocked terrain, and a valid Barrier cap ratio."
		for monster_id in map_definition.monster_ids:
			if not identities_by_group["monsters"].has(monster_id):
				return "Map references a missing monster: %s." % monster_id
	if document.has("journey"):
		var journey_error := _validate_journey(document.journey, identities_by_group["monsters"])
		if not journey_error.is_empty():
			return journey_error
		var economy_error := _validate_economy(document.journey.get("economy", {}))
		if not economy_error.is_empty():
			return economy_error
	for skill_definition in document.skills:
		if not _has_fields(skill_definition, ["kind", "targeting", "effect", "damage", "range", "cooldown_seconds", "mana_cost", "energy_required"]):
			return "Every Skill requires its kind, targeting, effect, combat values, Mana, and Energy."
		if skill_definition.kind not in ["Basic Attack", "Active Skill"] or skill_definition.targeting not in ["selected_enemy", "ground", "self", "friendly"]:
			return "Skill has an unsupported kind or targeting contract: %s." % skill_definition.id
		if not _is_nonnegative_number(skill_definition.damage) or not _is_positive_number(skill_definition.range) or not _is_positive_number(skill_definition.cooldown_seconds) or not _is_nonnegative_number(skill_definition.mana_cost) or not _is_nonnegative_number(skill_definition.energy_required):
			return "Skill values must be valid: %s." % skill_definition.id
		if skill_definition.kind == "Basic Attack" and (skill_definition.mana_cost != 0 or skill_definition.energy_required != 0):
			return "Basic Attacks must be Mana-free and cannot require Energy: %s." % skill_definition.id
		if skill_definition.kind == "Active Skill" and (skill_definition.mana_cost <= 0 or skill_definition.energy_required <= 0):
			return "Active Skills require fixed Mana and Qualifying Energy: %s." % skill_definition.id
		if not SKILL_EFFECT_CONTRACTS.has(skill_definition.effect):
			return "Skill has an unsupported effect contract: %s." % skill_definition.id
		var effect_contract: Dictionary = SKILL_EFFECT_CONTRACTS[skill_definition.effect]
		if not effect_contract.targeting.has(skill_definition.targeting) or not _has_fields(skill_definition, effect_contract.fields):
			return "Skill effect contract is incomplete or has invalid targeting: %s." % skill_definition.id
		for field in effect_contract.fields:
			if not _is_positive_number(skill_definition[field]):
				return "Skill effect values must be positive: %s." % skill_definition.id
		if skill_definition.targeting == "ground" and (not _has_fields(skill_definition, ["cast_seconds", "radius"]) or not _is_positive_number(skill_definition.cast_seconds) or not _is_positive_number(skill_definition.radius)):
			return "Ground-targeted Skill requires positive cast_seconds and radius: %s." % skill_definition.id
	for monster_definition in document.monsters:
		if not _has_fields(monster_definition, ["maximum_health", "damage"]) or not _is_positive_number(monster_definition.maximum_health) or not _is_positive_number(monster_definition.damage):
			return "Every monster requires positive Health and damage."
	var journey_world_band_ids := _journey_world_band_ids(document.get("journey", {}))
	var elite_legendary_count := 0
	var boss_legendary_count := 0
	for equipment_definition in document.equipment:
		if not _has_fields(equipment_definition, ["class_id", "slot", "damage_bonus"]) or not identities_by_group["classes"].has(equipment_definition.class_id) or equipment_definition.slot not in ["weapon", "armor", "helm", "ring", "amulet"] or not _is_positive_number(equipment_definition.damage_bonus):
			return "Every equipment definition requires a class-scoped slot benefit."
		if equipment_definition.get("rarity", "") != "Legendary":
			continue
		if not _has_fields(equipment_definition, ["source_kind", "weight", "affixes", "visual_id"]) or equipment_definition.source_kind not in ["Elite", "Boss"] or not _is_positive_number(equipment_definition.weight) or not (equipment_definition.affixes is Array) or equipment_definition.affixes.size() != 4 or equipment_definition.affixes.any(func(affix): return not (affix is String) or affix.is_empty()) or equipment_definition.affixes.size() != equipment_definition.affixes.duplicate().size() or not _is_definition_id(equipment_definition.visual_id):
			return "Every Legendary requires a fixed four-Affix package, weight, source, and reusable visual treatment."
		if equipment_definition.source_kind == "Elite":
			if not _has_fields(equipment_definition, ["world_band_id"]) or not journey_world_band_ids.has(equipment_definition.world_band_id):
				return "Every Elite Legendary must name a Journey World Band."
			elite_legendary_count += 1
		else:
			if not _has_fields(equipment_definition, ["boss_hotspot_id"]) or journey_hotspot_kinds.get(equipment_definition.boss_hotspot_id, "") != "Boss Encounter":
				return "Every Boss Legendary must name a Boss Encounter source."
			boss_legendary_count += 1
	if elite_legendary_count != 18 or boss_legendary_count != 6:
		return "The Weighted Arsenal requires 18 Elite and six Boss Legendary identities."
	for trait_definition in document.traits:
		if not _has_fields(trait_definition, ["kind", "effect"]) or trait_definition.kind != "Passive Trait" or not TRAIT_EFFECT_CONTRACTS.has(trait_definition.effect):
			return "Every trait must be a Passive Trait."
		for field in TRAIT_EFFECT_CONTRACTS[trait_definition.effect]:
			if not trait_definition.has(field) or not _is_positive_number(trait_definition[field]):
				return "Passive Trait effect values must be positive: %s." % trait_definition.id
	return ""

static func _validate_journey(journey: Variant, monster_ids: Dictionary) -> String:
	if not (journey is Dictionary) or not journey.has_all(["experience_curve", "maps", "potions", "reset"]):
		return "Journey content requires an experience curve, Maps, potion tiers, and Reset rules."
	var curve: Dictionary = journey.experience_curve
	if not curve.has_all(["base", "per_level", "maximum_level"]) or not _is_positive_number(curve.base) or not _is_positive_number(curve.per_level) or int(curve.maximum_level) < 1:
		return "Journey experience curve is invalid."
	if not (journey.maps is Array) or journey.maps.is_empty():
		return "Journey requires at least one Map."
	var journey_map_ids := {}
	for map_definition in journey.maps:
		if not (map_definition is Dictionary) or not map_definition.has("id") or not _is_definition_id(map_definition.id) or journey_map_ids.has(map_definition.id):
			return "Journey Map identities must be stable and unique."
		journey_map_ids[map_definition.id] = true
	for map_definition in journey.maps:
		if not (map_definition is Dictionary) or not map_definition.has_all(["id", "display_name", "primary_hub", "world_bands", "routes"]):
			return "Journey Map definitions require a hub, World Bands, and routes."
		if not _is_definition_id(map_definition.id) or not (map_definition.primary_hub is String) or map_definition.primary_hub.is_empty() or not (map_definition.world_bands is Array) or map_definition.world_bands.is_empty() or not (map_definition.routes is Array):
			return "Journey Map definition is invalid: %s." % map_definition.get("id", "unknown")
		var monster_family_ids := {}
		var monster_families: Array = map_definition.get("monster_families", [])
		if not monster_families.is_empty():
			if monster_families.size() != 2:
				return "A Journey Map with Monster Families requires exactly two core families."
			for family in monster_families:
				if not (family is Dictionary) or not family.has_all(["id", "display_name"]) or not _is_definition_id(family.id) or monster_family_ids.has(family.id):
					return "Journey Monster Families require stable unique identities."
				monster_family_ids[family.id] = true
		for band in map_definition.world_bands:
			if not (band is Dictionary) or not band.has_all(["id", "display_name", "minimum_level", "hotspots"]) or not _is_positive_number(band.minimum_level) or not (band.hotspots is Array) or band.hotspots.size() < 2:
				return "Every World Band requires at least two Hotspots."
			for hotspot in band.hotspots:
				if not (hotspot is Dictionary) or not hotspot.has_all(["id", "display_name", "kind", "minimum_level", "pack_size", "monster_id", "experience", "gold", "spawn_regions"]):
					return "Every Hotspot requires its route and dense-pack fields."
				if not _is_definition_id(hotspot.id) or hotspot.kind not in ["Open Hotspot", "Confined Hotspot", "Boss Encounter"] or not _is_positive_number(hotspot.minimum_level) or not _is_positive_number(hotspot.pack_size) or not monster_ids.has(hotspot.monster_id) or not _is_positive_number(hotspot.experience) or not _is_positive_number(hotspot.gold) or not (hotspot.spawn_regions is Array) or hotspot.spawn_regions.size() < 2:
					return "Hotspot definition is invalid: %s." % hotspot.get("id", "unknown")
				if not monster_family_ids.is_empty() and (not hotspot.has("monster_family_id") or not monster_family_ids.has(hotspot.monster_family_id)):
					return "Journey Hotspots must use one of their Map's Monster Families."
				var region_ids := {}
				for region in hotspot.spawn_regions:
					if not (region is Dictionary) or not region.has_all(["id", "origin", "radius"]) or not _is_definition_id(region.id) or region_ids.has(region.id) or not (region.origin is Array) or region.origin.size() != 2 or not _is_number(region.origin[0]) or not _is_number(region.origin[1]) or not _is_positive_number(region.radius):
						return "Every Hotspot requires two bounded Spawn Regions with unique identities."
					region_ids[region.id] = true
		for route in map_definition.routes:
			if not (route is Dictionary) or not route.has_all(["id", "display_name", "destination_map_id", "destination_hub", "required_level", "required_reset_count"]) or not _is_definition_id(route.id) or not _is_positive_number(route.required_level) or not _is_nonnegative_number(route.required_reset_count):
				return "Journey routes require a destination, level gate, and Reset requirement."
			if not journey_map_ids.has(route.destination_map_id):
				return "Journey route references a missing destination Map: %s." % route.destination_map_id
			var destination_map: Dictionary = {}
			for candidate_map in journey.maps:
				if candidate_map.id == route.destination_map_id:
					destination_map = candidate_map
					break
			if destination_map.get("primary_hub", "") != route.destination_hub:
				return "Journey route destination hub does not match its destination Map: %s." % route.id
	var reset: Dictionary = journey.reset
	if not reset.has_all(["required_level", "interaction_map_id", "interaction_hub", "restart_map_id", "first_reset_unlock_map_id", "permanent_starting_attribute_points"]) or int(reset.required_level) != int(curve.maximum_level) or not _is_positive_number(reset.permanent_starting_attribute_points) or not journey_map_ids.has(reset.interaction_map_id) or not journey_map_ids.has(reset.restart_map_id) or not journey_map_ids.has(reset.first_reset_unlock_map_id):
		return "Journey Reset requires the maximum Level, restart Map, first-Reset Map Unlock, and permanent starting attribute points."
	var first_reset_route_found := false
	for map_definition in journey.maps:
		for route in map_definition.get("routes", []):
			if route.get("destination_map_id", "") == reset.first_reset_unlock_map_id and int(route.get("required_reset_count", 0)) == 1:
				first_reset_route_found = true
	if not first_reset_route_found:
		return "Journey first-Reset Map Unlock requires a first-Reset route."
	var reset_hub_exists := false
	for map_definition in journey.maps:
		if map_definition.get("id", "") == reset.interaction_map_id and map_definition.get("primary_hub", "") == reset.interaction_hub:
			reset_hub_exists = true
			break
	if not reset_hub_exists:
		return "Journey Reset interaction hub must belong to a Journey Map."
	var potion_tiers := {}
	for potion in journey.potions:
		if not (potion is Dictionary) or not potion.has_all(["id", "display_name", "tier", "gold_cost", "health_restore", "mana_restore", "cooldown_seconds"]) or int(potion.tier) < 1 or int(potion.tier) > 3 or not _is_positive_number(potion.gold_cost) or not _is_positive_number(potion.health_restore) or not _is_positive_number(potion.mana_restore) or not _is_positive_number(potion.cooldown_seconds):
			return "Journey potion tiers must define bounded manual recovery."
		if potion_tiers.has(int(potion.tier)):
			return "Journey potion tiers must be unique."
		potion_tiers[int(potion.tier)] = true
	if potion_tiers.size() != 3 or not potion_tiers.has(1) or not potion_tiers.has(2) or not potion_tiers.has(3):
		return "Journey requires exactly three potion tiers."
	return ""

static func _validate_economy(economy: Variant) -> String:
	if not (economy is Dictionary) or not (economy.has("services") and economy.has("refinement")):
		return "Journey economy requires approved services and Refinement rules."
	if not (economy.services is Array) or economy.services.is_empty():
		return "Journey economy requires at least one approved service."
	var service_ids := {}
	for service in economy.services:
		if not (service is Dictionary) or not service.has_all(["id", "display_name", "kind", "npc_id", "gold_cost"]) or not _is_definition_id(service.id) or not _is_definition_id(service.npc_id) or service_ids.has(service.id) or service.kind not in ["starter_fallback", "potion"] or not _is_nonnegative_number(service.gold_cost):
			return "Approved Gold services require stable NPC, price, and kind identities."
		if service.kind == "potion" and (not service.has("potion_id") or not _is_definition_id(service.potion_id)):
			return "Potion services require a stable Potion identity."
		service_ids[service.id] = true
	if not economy.services.any(func(service): return service.kind == "starter_fallback"):
		return "Approved Gold services require a starter fallback."
	var refinement: Dictionary = economy.refinement
	if not refinement.has_all(["npc_id", "map_id", "hub_id", "max_level", "destruction_from_level", "protection_consumable_available", "attempts"]) or not _is_definition_id(refinement.npc_id) or not _is_definition_id(refinement.map_id) or not _is_definition_id(refinement.hub_id) or not _is_positive_number(refinement.max_level) or int(refinement.destruction_from_level) < 1 or refinement.protection_consumable_available != false or not (refinement.attempts is Array):
		return "Refinement rules require a dedicated NPC, cap, destruction boundary, and no protection consumable."
	for attempt in refinement.attempts:
		if not (attempt is Dictionary) or not attempt.has_all(["from_level", "to_level", "gold_cost", "success_chance", "destroys_on_failure"]) or int(attempt.to_level) != int(attempt.from_level) + 1 or not _is_nonnegative_number(attempt.gold_cost) or not _is_number(attempt.success_chance) or float(attempt.success_chance) <= 0 or float(attempt.success_chance) > 1:
			return "Refinement attempts require adjacent levels, fees, and bounded success chances."
	var destruction_attempts: Array = refinement.attempts.filter(func(attempt): return int(attempt.from_level) == int(refinement.destruction_from_level))
	if destruction_attempts.size() != 1 or destruction_attempts[0].destroys_on_failure != true or int(destruction_attempts[0].gold_cost) <= 0:
		return "The approved destruction boundary requires a paid destructive +10 to +11 attempt."
	return ""

static func _journey_hotspot_kinds(journey: Dictionary) -> Dictionary:
	var kinds := {}
	for map_definition in journey.get("maps", []):
		for band in map_definition.get("world_bands", []):
			for hotspot in band.get("hotspots", []):
				kinds[hotspot.get("id", "")] = hotspot.get("kind", "")
	return kinds

static func _journey_world_band_ids(journey: Dictionary) -> Dictionary:
	var ids := {}
	for map_definition in journey.get("maps", []):
		for band in map_definition.get("world_bands", []):
			ids[band.get("id", "")] = true
	return ids

static func _has_fields(definition: Dictionary, fields: Array) -> bool:
	for field in fields:
		if not definition.has(field):
			return false
	return true

static func _definition_by_id(definitions: Array, definition_id: String) -> Dictionary:
	for definition in definitions:
		if definition.id == definition_id:
			return definition
	return {}

static func _is_positive_number(value) -> bool:
	return (value is int or value is float) and value > 0

static func _is_nonnegative_number(value) -> bool:
	return (value is int or value is float) and value >= 0

static func _is_number(value) -> bool:
	return value is int or value is float

static func _display_definitions(definitions: Array) -> Array:
	var display_definitions: Array = []
	for definition in definitions:
		display_definitions.append({"id": definition.id, "display_name": definition.display_name})
	return display_definitions

static func _display_equipment_definitions(definitions: Array) -> Array:
	var display_definitions: Array = []
	for definition in definitions:
		display_definitions.append({
			"id": definition.id,
			"display_name": definition.display_name,
			"class_id": definition.class_id,
			"slot": definition.slot,
			"damage_bonus": definition.damage_bonus,
			"rarity": definition.get("rarity", "Common"),
			"affixes": definition.get("affixes", []),
			"visual_id": definition.get("visual_id", ""),
			"source_kind": definition.get("source_kind", "")
		})
	return display_definitions

static func _display_journey(journey: Dictionary) -> Dictionary:
	var result := {"maps": [], "potions": []}
	for map_definition in journey.get("maps", []):
		var map_display := {"id": map_definition.id, "display_name": map_definition.display_name, "primary_hub": map_definition.primary_hub, "world_bands": [], "routes": []}
		for band in map_definition.get("world_bands", []):
			var band_display := {"id": band.id, "display_name": band.display_name, "minimum_level": band.minimum_level, "hotspots": []}
			for hotspot in band.get("hotspots", []):
				band_display.hotspots.append({"id": hotspot.id, "display_name": hotspot.display_name, "kind": hotspot.kind, "minimum_level": hotspot.minimum_level, "pack_size": hotspot.pack_size})
			map_display.world_bands.append(band_display)
		for route in map_definition.get("routes", []):
			map_display.routes.append({"id": route.id, "display_name": route.display_name, "destination_map_id": route.destination_map_id, "required_level": route.required_level})
		result.maps.append(map_display)
	for potion in journey.get("potions", []):
		result.potions.append({"id": potion.id, "display_name": potion.display_name, "tier": potion.tier})
	return result

static func _is_definition_id(value) -> bool:
	if not (value is String):
		return false
	var identifier := RegEx.new()
	identifier.compile("^[a-z]+(?:[._][a-z0-9]+)+$")
	return identifier.search(value) != null

static func _digest(value) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(_canonical(value).to_utf8_buffer())
	return hashing.finish().hex_encode()

static func _deep_freeze(value):
	if value is Dictionary:
		var copy := {}
		for key in value:
			copy[key] = _deep_freeze(value[key])
		copy.make_read_only()
		return copy
	if value is Array:
		var copy: Array = []
		for item in value:
			copy.append(_deep_freeze(item))
		copy.make_read_only()
		return copy
	return value

static func _canonical(value) -> String:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort()
		var entries: Array[String] = []
		for key in keys:
			entries.append(JSON.stringify(str(key)) + ":" + _canonical(value[key]))
		return "{%s}" % ",".join(entries)
	if value is Array:
		var entries: Array[String] = []
		for item in value:
			entries.append(_canonical(item))
		return "[%s]" % ",".join(entries)
	return JSON.stringify(value)

static func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}

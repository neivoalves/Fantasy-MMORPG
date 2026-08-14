class_name ContentPackage
extends RefCounted

const SCHEMA_VERSION := "content.schema.v2"
const DEFINITION_GROUPS := ["classes", "skills", "traits", "monsters", "maps"]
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
			"maps": document.maps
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
			"maps": _display_definitions(document.maps)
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
	for class_definition in document.classes:
		if not _has_fields(class_definition, ["basic_attack_id", "active_skill_ids", "shop_active_skill_id", "dropped_active_skill_ids", "passive_trait_id", "base_energy", "base_agility", "build_paths"]):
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
		if not _has_fields(monster_definition, ["maximum_health"]) or not _is_positive_number(monster_definition.maximum_health):
			return "Every monster requires positive maximum_health."
	for trait_definition in document.traits:
		if not _has_fields(trait_definition, ["kind", "effect"]) or trait_definition.kind != "Passive Trait" or not TRAIT_EFFECT_CONTRACTS.has(trait_definition.effect):
			return "Every trait must be a Passive Trait."
		for field in TRAIT_EFFECT_CONTRACTS[trait_definition.effect]:
			if not trait_definition.has(field) or not _is_positive_number(trait_definition[field]):
				return "Passive Trait effect values must be positive: %s." % trait_definition.id
	return ""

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

class_name ContentPackage
extends RefCounted

const SCHEMA_VERSION := "content.schema.v1"
const DEFINITION_GROUPS := ["classes", "skills", "monsters", "maps"]
const REQUIRED_COMPATIBILITY := {
	"protocol": "gameplay.protocol.v1",
	"interface": "combat.interface.v1",
	"schema": "content.schema.v1",
	"server_content": "server_content.v1",
	"display": "phase_0.display.v1"
}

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
		if not _has_fields(class_definition, ["basic_attack_id", "active_skill_ids"]):
			return "Every class requires Basic Attack and Active Skill references."
		if not identities_by_group["skills"].has(class_definition.basic_attack_id):
			return "Class references a missing Basic Attack: %s." % class_definition.basic_attack_id
		var basic_attack_definition: Dictionary = _definition_by_id(document.skills, class_definition.basic_attack_id)
		if basic_attack_definition.kind != "Basic Attack" or basic_attack_definition.targeting != "selected_enemy":
			return "Class Basic Attack must reference a selected-enemy Basic Attack Skill."
		if not (class_definition.active_skill_ids is Array) or class_definition.active_skill_ids.is_empty():
			return "Every class requires at least one Active Skill reference."
		var has_targeted_active_skill := false
		var has_ground_active_skill := false
		for skill_id in class_definition.active_skill_ids:
			if not identities_by_group["skills"].has(skill_id):
				return "Class references a missing Active Skill: %s." % skill_id
			var active_skill_definition: Dictionary = _definition_by_id(document.skills, skill_id)
			if active_skill_definition.kind != "Active Skill":
				return "Class Active Skill reference must name an Active Skill."
			has_targeted_active_skill = has_targeted_active_skill or active_skill_definition.targeting == "selected_enemy"
			has_ground_active_skill = has_ground_active_skill or active_skill_definition.targeting == "ground"
		if not has_targeted_active_skill or not has_ground_active_skill:
			return "This runtime requires each class to define selected-enemy and ground Active Skills."
	for map_definition in document.maps:
		if not _has_fields(map_definition, ["monster_ids"]) or not (map_definition.monster_ids is Array) or map_definition.monster_ids.is_empty():
			return "Every Map requires at least one monster reference."
		for monster_id in map_definition.monster_ids:
			if not identities_by_group["monsters"].has(monster_id):
				return "Map references a missing monster: %s." % monster_id
	for skill_definition in document.skills:
		if not _has_fields(skill_definition, ["kind", "targeting", "damage", "range", "cooldown_seconds"]):
			return "Every Skill requires kind, targeting, damage, range, and cooldown_seconds."
		if skill_definition.kind not in ["Basic Attack", "Active Skill"] or skill_definition.targeting not in ["selected_enemy", "ground"]:
			return "Skill has an unsupported kind or targeting contract: %s." % skill_definition.id
		if not _is_positive_number(skill_definition.damage) or not _is_positive_number(skill_definition.range) or not _is_positive_number(skill_definition.cooldown_seconds):
			return "Skill values must be positive: %s." % skill_definition.id
		if skill_definition.targeting == "ground" and (not _has_fields(skill_definition, ["cast_seconds", "radius"]) or not _is_positive_number(skill_definition.cast_seconds) or not _is_positive_number(skill_definition.radius)):
			return "Ground-targeted Skill requires positive cast_seconds and radius: %s." % skill_definition.id
	for monster_definition in document.monsters:
		if not _has_fields(monster_definition, ["maximum_health"]) or not _is_positive_number(monster_definition.maximum_health):
			return "Every monster requires positive maximum_health."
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

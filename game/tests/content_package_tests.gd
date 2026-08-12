extends SceneTree

const ContentPackage = preload("res://scripts/content_package.gd")

var failures := 0

func _init() -> void:
	_test_admits_the_authored_package_file()
	_test_accepts_a_complete_compatible_package()
	_test_digest_is_deterministic()
	_test_projections_are_immutable()
	_test_rejects_duplicate_stable_definition_identities()
	_test_rejects_a_reference_to_the_wrong_definition_kind()
	_test_rejects_missing_referenced_definition()
	_test_rejects_an_incomplete_compatibility_manifest()
	_test_rejects_a_schema_manifest_mismatch()
	_test_rejects_an_incomplete_skill_definition()
	_test_rejects_an_invalid_class_skill_contract()
	_test_rejects_an_incompatible_runtime()
	quit(1 if failures > 0 else 0)

func _test_accepts_a_complete_compatible_package() -> void:
	var result = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v1")
	_expect(result.accepted, "a complete compatible package is admitted")
	_expect(result.authoritative.digest.length() == 64, "an admitted package has a SHA-256 digest")
	_expect(result.display.definitions.classes[0].id == "class.mage", "display projection preserves stable IDs")

func _test_digest_is_deterministic() -> void:
	var first = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v1")
	var second = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v1")
	_expect(first.authoritative.digest == second.authoritative.digest, "the same package always produces the same digest")

func _test_projections_are_immutable() -> void:
	var result = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v1")
	_expect(result.authoritative.is_read_only(), "authoritative projection is immutable after digesting")
	_expect(result.authoritative.package.definitions.skills.is_read_only(), "authoritative definitions are deeply immutable")
	_expect(result.display.is_read_only(), "display projection is immutable")

func _test_rejects_duplicate_stable_definition_identities() -> void:
	var package = _valid_document()
	package.skills.append({"id": "skill.arcane_bolt", "display_name": "Copied Arcane Bolt", "kind": "Active Skill", "targeting": "ground"})
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a duplicate Content Definition identity is rejected")

func _test_rejects_a_reference_to_the_wrong_definition_kind() -> void:
	var package = _valid_document()
	package.classes[0].basic_attack_id = "monster.emberling"
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a class can reference only a Skill as its Basic Attack")

func _test_rejects_missing_referenced_definition() -> void:
	var package = _valid_document()
	package.classes[0].active_skill_ids = ["skill.missing"]
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a package with an unresolved Content Definition reference is rejected")

func _test_rejects_an_incomplete_compatibility_manifest() -> void:
	var package = _valid_document()
	package.compatibility_manifest.erase("display")
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a package missing a declared compatibility surface is rejected")

func _test_rejects_a_schema_manifest_mismatch() -> void:
	var package = _valid_document()
	package.compatibility_manifest.schema = "content.schema.v2"
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a package with a schema manifest mismatch is rejected")

func _test_rejects_an_incomplete_skill_definition() -> void:
	var package = _valid_document()
	package.skills[0].erase("damage")
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a Skill missing its authoritative rule data is rejected")

func _test_rejects_an_invalid_class_skill_contract() -> void:
	var package = _valid_document()
	package.classes[0].basic_attack_id = "skill.arcane_lance"
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a class cannot bind an Active Skill as its Basic Attack")

func _test_rejects_an_incompatible_runtime() -> void:
	var result = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v2")
	_expect(not result.accepted, "a runtime cannot admit a package without an explicit compatibility match")

func _valid_document() -> Dictionary:
	return {
		"package_id": "package.phase_0.combat.v1",
		"schema_version": "content.schema.v1",
		"compatibility_manifest": {"protocol": "gameplay.protocol.v1", "interface": "combat.interface.v1", "schema": "content.schema.v1", "simulation": "phase_0.combat.v1", "server_content": "server_content.v1", "display": "phase_0.display.v1"},
		"classes": [{"id": "class.mage", "display_name": "Mage", "basic_attack_id": "skill.arcane_bolt", "active_skill_ids": ["skill.arcane_lance", "skill.falling_star"]}],
		"skills": [
			{"id": "skill.arcane_bolt", "display_name": "Arcane Bolt", "kind": "Basic Attack", "targeting": "selected_enemy", "damage": 54, "range": 58, "cooldown_seconds": 0.34},
			{"id": "skill.arcane_lance", "display_name": "Arcane Lance", "kind": "Active Skill", "targeting": "selected_enemy", "damage": 66, "range": 340, "cooldown_seconds": 0.52},
			{"id": "skill.falling_star", "display_name": "Falling Star", "kind": "Active Skill", "targeting": "ground", "damage": 86, "range": 290, "cooldown_seconds": 1.15, "cast_seconds": 0.55, "radius": 112}
		],
		"monsters": [{"id": "monster.emberling", "display_name": "Emberling", "maximum_health": 140}],
		"maps": [{"id": "map.phase_0_arena", "display_name": "Phase 0 Arena", "monster_ids": ["monster.emberling"]}]
	}

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Content Package test failed: %s" % message)

func _test_admits_the_authored_package_file() -> void:
	var result = ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(result.accepted, "the authored Content Package file is admitted")
	_expect(not result.display.definitions.skills[0].has("targeting"), "display projection omits authoritative targeting rules")

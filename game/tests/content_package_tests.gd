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
	_test_rejects_skill_access_without_ordinary_or_boss_coverage()
	_test_rejects_reset_without_the_level_400_tenebris_interaction()
	_test_rejects_cinerath_without_its_first_reset_route()
	_test_rejects_an_incompatible_runtime()
	quit(1 if failures > 0 else 0)

func _test_accepts_a_complete_compatible_package() -> void:
	var result = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v1")
	_expect(result.accepted, "a complete compatible package is admitted")
	_expect(result.authoritative.digest.length() == 64, "an admitted package has a SHA-256 digest")
	_expect(result.display.definitions.classes[0].id == "class.warrior", "display projection preserves stable IDs")
	_expect(result.authoritative.package.definitions.classes[0].shop_active_skill_id == "skill.iron_rush", "the package identifies the shop-learned Active Skill")
	_expect(result.authoritative.package.definitions.classes[0].dropped_active_skill_ids.size() == 4, "the package identifies four dropped Active Skills")
	_expect(result.authoritative.package.definitions.classes[0].skill_book_sources.size() == 4, "the package identifies ordinary, Boss, and Mentor access for each dropped Active Skill")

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
	package.compatibility_manifest.schema = "content.schema.v3"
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

func _test_rejects_skill_access_without_ordinary_or_boss_coverage() -> void:
	var package = _valid_document()
	package.classes[0].skill_book_sources[0].normal_drop_hotspot_ids = []
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "each dropped Active Skill retains an ordinary first-journey source alongside its Boss guarantee")
	package = _valid_document()
	package.classes[0].skill_book_sources[0].boss_guarantee_hotspot_ids = ["hotspot.windgrass_meadow"]
	result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a Boss guarantee cannot replace an ordinary first-journey source")
	package = _valid_document()
	package.classes[0].skill_book_sources[0].normal_drop_hotspot_ids = ["hotspot.missing"]
	result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "ordinary Skill Book coverage must name a reachable first-journey Hotspot")

func _test_rejects_reset_without_the_level_400_tenebris_interaction() -> void:
	var package = _valid_document()
	package.journey.reset.required_level = 399
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "a Reset interaction must use the content package's level-400 maximum")

func _test_rejects_cinerath_without_its_first_reset_route() -> void:
	var package = _valid_document()
	var cinerath: Dictionary = package.journey.maps.filter(func(map): return map.id == "map.cinerath")[0]
	cinerath.monster_families.pop_back()
	var result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "Cinerath requires both of its Monster Families")
	package = _valid_document()
	package.journey.maps[0].routes.filter(func(route): return route.id == "route.cinerath_ashway")[0].required_reset_count = 0
	result = ContentPackage.admit_document(package, "phase_0.combat.v1")
	_expect(not result.accepted, "Cinerath requires the first approved Reset route")

func _test_rejects_an_incompatible_runtime() -> void:
	var result = ContentPackage.admit_document(_valid_document(), "phase_0.combat.v2")
	_expect(not result.accepted, "a runtime cannot admit a package without an explicit compatibility match")

func _valid_document() -> Dictionary:
	var file := FileAccess.open("res://content/packages/phase_0_combat.json", FileAccess.READ)
	var json := JSON.new()
	json.parse(file.get_as_text())
	return json.data.duplicate(true)

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Content Package test failed: %s" % message)

func _test_admits_the_authored_package_file() -> void:
	var result = ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(result.accepted, "the authored Content Package file is admitted")
	_expect(not result.display.definitions.skills[0].has("targeting"), "display projection omits authoritative targeting rules")

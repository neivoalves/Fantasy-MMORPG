extends SceneTree

const ContentPackage = preload("res://scripts/content_package.gd")
const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")

var failures := 0

func _init() -> void:
	_test_weighted_arsenal_is_fixed_and_complete()
	_test_recipient_weighting_favors_usable_items_without_erasing_surprise()
	_test_boss_and_late_world_band_sources_have_eligible_pools()
	quit(1 if failures > 0 else 0)

func _test_weighted_arsenal_is_fixed_and_complete() -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(admission.accepted, "the Weighted Arsenal package is admitted")
	if not admission.accepted:
		return
	var arsenal: Array = admission.authoritative.package.definitions.equipment.filter(func(item): return item.get("rarity", "") == "Legendary")
	_expect(arsenal.size() == 24, "the Weighted Arsenal contains 24 Legendary identities")
	_expect(arsenal.filter(func(item): return item.get("source_kind", "") == "Elite").size() == 18, "18 Legendary identities belong to World-Band Elite pools")
	_expect(arsenal.filter(func(item): return item.get("source_kind", "") == "Boss").size() == 6, "six Legendary identities belong to Boss additions")
	_expect(arsenal.all(func(item): return item.get("affixes", []).size() == 4 and item.get("visual_id", "") != ""), "every Legendary identity has four fixed Affixes and a reusable visual treatment")

func _test_recipient_weighting_favors_usable_items_without_erasing_surprise() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "pack_size": 1})
	var admitted := combat.admit({"character_id": "weighted.mage", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 1)
	_expect(admitted.accepted, "a recipient can enter Weighted Arsenal selection")
	if not admitted.accepted:
		return
	var matching := 0
	var surprise := 0
	for seed in 100:
		var reward: Dictionary = combat.select_legendary_reward("weighted.mage", "Elite", "band.hearthward_fields", seed)
		if reward.get("class_id", "") == "class.mage":
			matching += 1
		else:
			surprise += 1
	_expect(matching > surprise, "recipient Class Weighting favors usable class equipment")
	_expect(surprise > 0, "individual relevance keeps a non-zero surprise outcome")

func _test_boss_and_late_world_band_sources_have_eligible_pools() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "pack_size": 1})
	var admitted := combat.admit({"character_id": "weighted.boss.mage", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 2)
	_expect(admitted.accepted, "a recipient can enter Boss and late-band selection")
	if not admitted.accepted:
		return
	var boss_matching := 0
	var boss_surprise := 0
	for seed in 100:
		var boss_reward: Dictionary = combat.select_legendary_reward("weighted.boss.mage", "Boss", "hotspot.ember_crown", seed)
		if boss_reward.get("class_id", "") == "class.mage":
			boss_matching += 1
		else:
			boss_surprise += 1
	_expect(boss_matching > boss_surprise and boss_surprise > 0, "Boss pools favor the recipient while retaining surprise")
	_expect(not combat.select_legendary_reward("weighted.boss.mage", "Elite", "band.infernal_furnace", 1).is_empty(), "late World Bands retain an Elite Legendary pool")
	_expect(not combat.select_legendary_reward("weighted.boss.mage", "Elite", "band.abyssal_core", 1).is_empty(), "the final World Band retains an Elite Legendary pool")

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Weighted Arsenal test failed: %s" % message)

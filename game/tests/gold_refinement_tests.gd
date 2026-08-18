extends SceneTree

const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")
const ContentPackage = preload("res://scripts/content_package.gd")

var failures := 0

func _init() -> void:
	_test_economy_content_is_explicit()
	_test_refinement_quote_exposes_consent_and_destruction()
	_test_durable_service_result_updates_character_bound_gold()
	quit(1 if failures > 0 else 0)

func _test_economy_content_is_explicit() -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(admission.accepted, "the economy package is admitted")
	if not admission.accepted:
		return
	var economy: Dictionary = admission.authoritative.package.definitions.journey.get("economy", {})
	_expect(economy.get("refinement", {}).get("npc_id", "") != "", "the package names a dedicated Refinement NPC")
	_expect(economy.get("refinement", {}).get("protection_consumable_available", true) == false, "public MVP refinement has no protection consumable")
	_expect(economy.get("services", []).any(func(service): return service.get("kind", "") == "starter_fallback"), "the package defines an affordable starter fallback")

func _test_refinement_quote_exposes_consent_and_destruction() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "pack_size": 1})
	var admitted := combat.admit({"character_id": "refinement.character", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7, "equipment_inventory": ["item.mage.ember_wand"], "equipped_item_ids": {"weapon": "item.mage.ember_wand"}}, 1)
	_expect(admitted.accepted, "a character with an equipment instance can inspect refinement")
	if not admitted.accepted:
		return
	combat.characters["refinement.character"].journey_state.current_map_id = "map.tenebris"
	combat.characters["refinement.character"].journey_state.current_hub = "tenebris.primary_hub"
	combat.characters["refinement.character"].equipment_refinement_levels["item.mage.ember_wand"] = 10
	var quote: Dictionary = combat.refinement_quote("refinement.character", "item.mage.ember_wand")
	_expect(quote.accepted and quote.from_level == 10 and quote.to_level == 11, "the quote identifies the approved +10 to +11 attempt")
	_expect(quote.requires_consent and quote.destroys_on_failure and quote.protection_consumable_available == false and quote.gold_cost > 0, "the quote exposes exact consent, fee, destruction, and protection risk")

func _test_durable_service_result_updates_character_bound_gold() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "pack_size": 1})
	var admitted := combat.admit({"character_id": "service.character", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 2)
	_expect(admitted.accepted, "a character can receive a durable service result")
	if not admitted.accepted:
		return
	var durable_state := combat.journey.durable_state("service.character")
	durable_state.gold -= 10
	var applied: Dictionary = combat.apply_durable_service("service.character", {"journey_state": durable_state, "equipment_inventory": ["item.mage.ember_wand"], "equipped_item_ids": {}, "equipment_refinement_levels": {}, "service_id": "service.starter_fallback"})
	_expect(applied.accepted and combat.character_state("service.character").journey_state.gold == 110, "a committed service result changes only the character's Gold Balance")

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Gold/refinement test failed: %s" % message)

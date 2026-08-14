extends SceneTree

const GroundDrops = preload("res://online/ground_drops.gd")
const ContentPackage = preload("res://scripts/content_package.gd")
const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")

var failures := 0

func _init() -> void:
	_test_basic_equipment_is_class_scoped_content()
	_test_nearest_eligible_drop_is_reserved_without_hiding_it()
	_test_expired_reservation_releases_the_drop()
	_test_equipped_class_scoped_item_benefits_combat()
	quit(1 if failures > 0 else 0)

func _test_nearest_eligible_drop_is_reserved_without_hiding_it() -> void:
	var drops = GroundDrops.new()
	drops.spawn({"drop_id": "drop.far", "position": Vector2(80, 0), "kind": "gold", "gold": 4, "eligible_character_ids": ["character.one"]})
	drops.spawn({"drop_id": "drop.near", "position": Vector2(24, 0), "kind": "equipment", "item_id": "item.mage.wand", "eligible_character_ids": ["character.one"]})

	var reserved := drops.reserve_nearest("character.one", Vector2.ZERO, 1)
	_expect(reserved.accepted and reserved.drop.drop_id == "drop.near", "the pickup action reserves the nearest eligible Ground Drop")
	var visible: Dictionary = drops.visible_to("character.one", [], 1).filter(func(drop): return drop.drop_id == "drop.near")[0]
	_expect(visible.reserved_by_character_id == "character.one" and visible.reservation_expires_at_tick > 1, "the reservation remains visible to players")
	_expect(drops.visible_to("character.one", ["gold"], 1).size() == 1, "common Ground Drop labels can be filtered")

func _test_expired_reservation_releases_the_drop() -> void:
	var drops = GroundDrops.new()
	drops.spawn({"drop_id": "drop.gold", "position": Vector2(12, 0), "kind": "gold", "gold": 8, "eligible_character_ids": ["character.one", "character.two"]})
	drops.reserve_nearest("character.one", Vector2.ZERO, 1)
	drops.expire_reservations(999)

	var released: Dictionary = drops.visible_to("character.two", [], 999)[0]
	_expect(str(released.reserved_by_character_id).is_empty(), "reservation expiry releases rather than removes the Ground Drop")
	_expect(drops.reserve_nearest("character.two", Vector2.ZERO, 999).accepted, "another eligible player can reserve the released Ground Drop")

func _test_equipped_class_scoped_item_benefits_combat() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "monster_health": 500, "pack_size": 1})
	var equipped := combat.admit({"character_id": "mage.equipped", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7, "equipment_inventory": ["item.mage.ember_wand"], "equipped_item_ids": {"weapon": "item.mage.ember_wand"}}, 1, Vector2(300, 390))
	var rejected := combat.admit({"character_id": "mage.invalid", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7, "equipment_inventory": ["item.warrior.iron_blade"], "equipped_item_ids": {"weapon": "item.warrior.iron_blade"}}, 2, Vector2(300, 390))
	_expect(equipped.accepted and equipped.equipment.damage_bonus > 0, "a valid class-scoped item can be inspected and equipped")
	_expect(not rejected.accepted and rejected.reason == "equipment_unavailable", "an ineligible class-scoped item is rejected")

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Ground Drop test failed: %s" % message)

func _test_basic_equipment_is_class_scoped_content() -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(admission.accepted and admission.authoritative.package.definitions.has("equipment"), "the immutable Content Package defines basic equipment")
	if not admission.accepted or not admission.authoritative.package.definitions.has("equipment"):
		return
	var equipment: Array = admission.authoritative.package.definitions.equipment
	_expect(equipment.size() >= 3 and equipment.all(func(item): return item.has("class_id") and item.has("slot") and item.has("damage_bonus")), "basic equipment has a class scope, slot, and combat benefit")

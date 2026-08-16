extends SceneTree

const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")
const ContentPackage = preload("res://scripts/content_package.gd")

var failures := 0

func _init() -> void:
	_test_package_contains_readable_aurevia_routes()
	_test_tenebris_has_a_level_relevant_reset_route()
	_test_new_character_can_hunt_progress_recover_and_reach_tenebris()
	_test_reset_rebuilds_level_one_live_resources()
	_test_cinerath_requires_a_reset_and_supports_the_reset_twenty_route()
	quit(1 if failures > 0 else 0)

func _test_package_contains_readable_aurevia_routes() -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(admission.accepted, "the journey package is admitted by the same compatibility boundary as combat")
	if not admission.accepted:
		return
	var journey: Dictionary = admission.authoritative.package.definitions.journey
	var aurevia: Dictionary = journey.maps[0]
	_expect(aurevia.id == "map.aurevia" and aurevia.primary_hub == "aurevia.primary_hub", "Aurevia exposes its Primary Hub")
	_expect(aurevia.world_bands.size() >= 2, "Aurevia has multiple readable World Bands")
	_expect(aurevia.world_bands[0].hotspots.size() >= 2, "Hearthward Fields has two independently usable Hotspots")
	_expect(aurevia.world_bands[0].hotspots[0].spawn_regions.size() >= 2 and aurevia.world_bands[0].hotspots[1].spawn_regions.size() >= 2 and aurevia.world_bands[0].hotspots[0].spawn_regions[0].id != aurevia.world_bands[0].hotspots[0].spawn_regions[1].id, "both early Hotspots have independent bounded Spawn Regions")
	_expect(aurevia.routes[0].destination_map_id == "map.tenebris", "Aurevia exposes the Tenebris route")

func _test_tenebris_has_a_level_relevant_reset_route() -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(admission.accepted, "the Tenebris route is admitted with the combat content")
	if not admission.accepted:
		return
	var journey: Dictionary = admission.authoritative.package.definitions.journey
	var tenebris: Dictionary = journey.maps.filter(func(map): return map.id == "map.tenebris")[0]
	_expect(tenebris.primary_hub == "tenebris.primary_hub" and tenebris.world_bands.size() >= 6, "Tenebris provides its Primary Hub and level-relevant hunting bands through level 400")
	_expect(int(tenebris.world_bands.back().minimum_level) >= 396, "the final Tenebris hunting band remains level-relevant at level 400")
	_expect(journey.get("reset", {}).get("required_level") == 400 and journey.get("reset", {}).get("interaction_hub") == "tenebris.primary_hub", "the Tenebris Primary Hub exposes the level-400 Reset interaction")

func _test_new_character_can_hunt_progress_recover_and_reach_tenebris() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "monster_health": 40, "pack_size": 1})
	var admitted := combat.admit({"character_id": "journey.one", "character_class": "class.mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 1)
	_expect(admitted.accepted, "a new character enters Aurevia with a Journey State")
	if not admitted.accepted:
		return
	_expect(admitted.journey_state.current_map_id == "map.aurevia" and admitted.journey_state.current_hub == "aurevia.primary_hub", "a new character starts at Aurevia's Primary Hub")
	var first_hotspot := combat.enter_hotspot("journey.one", "hotspot.windgrass_meadow")
	var second_hotspot := combat.enter_hotspot("journey.one", "hotspot.ruined_watchtower")
	_expect(first_hotspot.accepted and second_hotspot.accepted, "two early Aurevia Hotspots are independently usable")
	var before_second_clear: int = combat.character_state("journey.one").journey_state.experience
	combat.receive_input(1, {"sequence": combat.tick + 1, "basic_attack_target_id": "monster.1", "authority_generation": 7, "move": [0.0, 0.0]})
	for _tick in 20:
		combat.step()
	_expect(combat.living_monster_count() == 5 and combat.character_state("journey.one").journey_state.experience - before_second_clear == 48, "a selected Spawn Region creates an isolated dense pack with its own Experience value")
	combat.apply_damage("journey.one", 20, "journey.test")
	var damaged_in_pack: Dictionary = combat.character_state("journey.one")
	for _tick in 20:
		combat.step()
	var in_combat_recovered: Dictionary = combat.character_state("journey.one")
	_expect(in_combat_recovered.health > damaged_in_pack.health, "Health recovers while a character remains in a dense pack")
	for index in range(1, 6):
		combat.receive_input(1, {"sequence": combat.tick + 1, "basic_attack_target_id": "monster.%d" % (index + 1), "authority_generation": 7, "move": [0.0, 0.0]})
		for _tick in 20:
			combat.step()
	for _pack in 4:
		_clear_pack(combat, "journey.one", "hotspot.windgrass_meadow", 5)
	var before_damage: Dictionary = combat.character_state("journey.one")
	_expect(int(before_damage.journey_state.experience) > 0 and int(before_damage.journey_state.gold) == 120, "dense-pack clears award level-relevant Experience while Gold remains a Ground Drop")
	combat.apply_damage("journey.one", 70, "journey.test")
	var damaged: Dictionary = combat.character_state("journey.one")
	_expect(not combat.travel_route("journey.one", "route.tenebris_breach").accepted, "the Tenebris route cannot be started from a Hotspot")
	combat.use_potion("journey.one", "potion.medium")
	var after_potion: Dictionary = combat.character_state("journey.one")
	_expect(after_potion.health > damaged.health and after_potion.journey_state.potion_inventory["potion.medium"] == 0, "a manually selected shop Potion restores Health and consumes inventory")
	_expect(not combat.buy_potion("journey.one", "potion.large").accepted, "shop purchases require returning to the Primary Hub")
	combat.return_to_hub("journey.one")
	var gold_before_purchase: int = after_potion.journey_state.gold
	var purchase := combat.buy_potion("journey.one", "potion.large")
	_expect(purchase.accepted and purchase.journey_state.potion_inventory["potion.large"] == 1 and purchase.journey_state.gold < gold_before_purchase, "the three potion tiers are sold through the shop boundary")
	combat.apply_damage("journey.one", 80, "journey.test")
	var out_of_combat_damaged: Dictionary = combat.character_state("journey.one")
	for _tick in 100:
		combat.step()
	var recovered: Dictionary = combat.character_state("journey.one")
	_expect(recovered.health > out_of_combat_damaged.health and recovered.mana > 0 and recovered.health - out_of_combat_damaged.health > in_combat_recovered.health - damaged.health, "accelerated Primary Hub recovery restores Health and Mana faster than combat recovery")
	_expect(int(recovered.journey_state.level) >= 5, "same-tier grinding advances the character through relevant levels")
	var route := combat.travel_route("journey.one", "route.tenebris_breach")
	_expect(route.accepted and route.route_unlocked and route.journey_state.current_map_id == "map.tenebris" and route.journey_state.current_hub == "tenebris.primary_hub" and route.journey_state.unlocked_route_ids.has("route.tenebris_breach"), "the leveled character travels from Aurevia's Primary Hub to Tenebris")

func _test_reset_rebuilds_level_one_live_resources() -> void:
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 8})
	var admitted := combat.admit({"character_id": "reset.live", "character_class": "class.mage", "build_path": "build.mage.destruction", "authority_generation": 8}, 8)
	_expect(admitted.accepted, "a reset test character is admitted")
	if not admitted.accepted:
		return
	var character: Dictionary = combat.characters["reset.live"]
	character.maximum_health = 2_095
	character.health = 1_000
	character.maximum_mana = 1_756
	character.mana = 900
	character.cooldowns = {"skill.arcane_lance": 99}
	character.barrier_contributions = {"test": {"amount": 50, "until_tick": 99}}
	character.effects = {"test": {"until_tick": 99}}
	var reset := combat.apply_durable_reset("reset.live", {"character_id": "reset.live", "level": 1, "experience": 0, "gold": 0, "current_map_id": "map.aurevia", "unlocked_map_ids": ["map.aurevia"], "unlocked_route_ids": [], "potion_inventory": {"potion.small": 3, "potion.medium": 1, "potion.large": 0}, "progression_epoch": 1, "progression_sequence": 401}, 1, 5)
	var state: Dictionary = combat.character_state("reset.live")
	_expect(reset.accepted and state.maximum_health == 100 and state.health == 100 and state.maximum_mana == 160 and state.mana == 160, "a Reset immediately restores the class's level-one Health and Mana baselines")
	_expect(character.cooldowns.is_empty() and character.barrier_contributions.is_empty() and character.effects.is_empty(), "a Reset clears transient combat state")

func _test_cinerath_requires_a_reset_and_supports_the_reset_twenty_route() -> void:
	var admission := ContentPackage.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	_expect(admission.accepted, "the Cinerath route is admitted with the combat content")
	if not admission.accepted:
		return
	var journey: Dictionary = admission.authoritative.package.definitions.journey
	var cinerath_matches: Array = journey.maps.filter(func(map): return map.id == "map.cinerath")
	_expect(cinerath_matches.size() == 1, "Cinerath is an authored Journey Map")
	if cinerath_matches.is_empty():
		return
	var cinerath: Dictionary = cinerath_matches[0]
	_expect(cinerath.monster_families.map(func(family): return family.id) == ["family.ignari", "family.malefari"] and cinerath.world_bands.size() == 4, "Cinerath provides its two Monster Families across four Reset-range World Bands")
	_expect(cinerath.world_bands.all(func(band): return band.hotspots.filter(func(hotspot): return hotspot.kind != "Boss Encounter").size() >= 2) and cinerath.world_bands.all(func(band): return band.hotspots.any(func(hotspot): return hotspot.kind == "Boss Encounter")), "every Cinerath World Band has alternative dense Hotspots and an optional public Boss")
	var combat := AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 9})
	var admitted := combat.admit({"character_id": "cinerath.route", "character_class": "class.mage", "build_path": "build.mage.destruction", "authority_generation": 9}, 9)
	_expect(admitted.accepted, "a Cinerath route test character is admitted")
	if not admitted.accepted:
		return
	_expect(combat.travel_route("cinerath.route", "route.cinerath_ashway").get("reason", "") == "route_reset_required", "Cinerath cannot be entered before the first approved Reset")
	combat.characters["cinerath.route"].reset_count = 1
	var cinerath_route := combat.travel_route("cinerath.route", "route.cinerath_ashway")
	_expect(cinerath_route.accepted and cinerath_route.journey_state.current_map_id == "map.cinerath" and cinerath_route.journey_state.unlocked_map_ids.has("map.cinerath"), "the first approved Reset unlocks Cinerath at its Primary Hub")
	var first_band := combat.enter_hotspot("cinerath.route", "hotspot.blackglass_flats")
	_expect(first_band.accepted and first_band.pack.get("monster_family_id", "") == "family.ignari", "Cinerath begins with a family-derived dense Hotspot")
	_expect(combat.monster_state("monster.1").maximum_health == 220, "Cinerath's Outer Wastes starts with a stronger Monster Family")
	combat.return_to_hub("cinerath.route")
	var optional_boss := combat.enter_hotspot("cinerath.route", "hotspot.ravakar_ashmaw")
	var public_boss_id := "monster:public:hotspot.ravakar_ashmaw:1"
	var boss_state: Dictionary = combat.monster_state(public_boss_id)
	_expect(optional_boss.accepted and boss_state.get("maximum_health", 0) == 640 and str(boss_state.get("owner_character_id", "")) == "", "an optional public Boss carries its source Family's stronger shared signature: %s" % [combat.monsters.keys()])
	if boss_state.is_empty():
		return
	combat.monsters[public_boss_id].health = 100
	var second_admission := combat.admit({"character_id": "cinerath.ally", "character_class": "class.mage", "build_path": "build.mage.destruction", "authority_generation": 9}, 10)
	_expect(second_admission.accepted, "a second character can join a public Boss encounter")
	combat.characters["cinerath.ally"].reset_count = 1
	combat.travel_route("cinerath.ally", "route.cinerath_ashway")
	combat.enter_hotspot("cinerath.ally", "hotspot.ravakar_ashmaw")
	_expect(combat.monster_state(public_boss_id).health == 100, "joining a public Boss never resets its shared Health")
	combat.return_to_hub("cinerath.route")
	var abyssal_band := combat.enter_hotspot("cinerath.route", "hotspot.voidforge_ring")
	var abyssal_monsters: Array = combat.monsters.values().filter(func(monster): return monster.get("hotspot_id", "") == "hotspot.voidforge_ring")
	_expect(abyssal_band.accepted and not abyssal_monsters.is_empty() and abyssal_monsters[0].maximum_health == 1_100, "Cinerath's deepest World Band remains reachable without an internal gate but escalates naturally in strength")
	combat.return_to_hub("cinerath.route")
	var tenebris_return := combat.travel_route("cinerath.route", "route.tenebris_return")
	_expect(tenebris_return.accepted and tenebris_return.journey_state.current_map_id == "map.tenebris", "Cinerath has a readable return route to the Reset hub")

func _clear_pack(combat: RefCounted, character_id: String, hotspot_id: String, pack_size: int) -> void:
	combat.enter_hotspot(character_id, hotspot_id)
	for index in pack_size:
		combat.receive_input(1, {"sequence": combat.tick + 1, "basic_attack_target_id": "monster.%d" % (index + 1), "authority_generation": 7, "move": [0.0, 0.0]})
		for _tick in 20:
			combat.step()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Aurevia Journey test failed: %s" % message)

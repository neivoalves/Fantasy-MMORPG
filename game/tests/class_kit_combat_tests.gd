extends SceneTree

const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")

var failures := 0

func _init() -> void:
	_test_every_class_has_an_innate_action_five_active_skills_and_passive_trait()
	_test_every_class_build_choice_is_admissible_and_playable()
	_test_every_approved_active_skill_is_accepted_by_its_class()
	_test_every_active_skill_exposes_cost_cooldown_targeting_and_outcome()
	_test_each_class_basic_attack_has_a_damage_outcome()
	_test_mana_cost_cooldown_and_energy_gate_are_server_authoritative()
	_test_selected_enemy_active_skills_auto_approach_before_casting()
	_test_ground_active_skill_waits_for_its_hard_cast()
	_test_client_cannot_complete_a_hard_cast_or_bypass_its_cost()
	_test_radiant_sanctuary_pulses_after_its_hard_cast()
	_test_sword_and_shield_loadout_reduces_incoming_damage()
	_test_qualifying_energy_combines_class_base_and_allocation()
	_test_skill_book_sources_keep_ordinary_and_boss_access_separate()
	_test_iron_tempest_follows_the_caster_at_reduced_speed()
	_test_iron_rush_stops_before_blocked_terrain()
	_test_build_paths_affect_weapon_damage_and_attack_speed()
	_test_barrier_is_composed_capped_and_absorbs_damage()
	_test_friendly_active_skill_targets_a_selected_ally()
	_test_each_class_clears_a_basic_solo_pack()
	quit(1 if failures > 0 else 0)

func _test_every_class_has_an_innate_action_five_active_skills_and_passive_trait() -> void:
	var combat := _combat()
	for class_id in ["class.warrior", "class.mage", "class.cleric"]:
		var kit: Dictionary = combat.class_kit(class_id)
		_expect(not kit.basic_attack_id.is_empty(), "%s has its innate Basic Attack" % class_id)
		_expect(kit.active_skill_ids.size() == 5, "%s has five Active Skills" % class_id)
		_expect(not kit.passive_trait_id.is_empty(), "%s has one Passive Trait" % class_id)

func _test_every_class_build_choice_is_admissible_and_playable() -> void:
	for class_label in ["Warrior", "Mage", "Cleric"]:
		var class_id := "class.%s" % class_label.to_lower()
		var kit: Dictionary = _combat().class_kit(class_id)
		for build_path in kit.build_paths:
			var combat := _combat()
			var character_id := "%s.%s.choice" % [class_label.to_lower(), build_path.id]
			var admitted: Dictionary = combat.admit({"character_id": character_id, "character_class": class_label, "build_path": build_path.id, "authority_generation": 7}, 1)
			_expect(admitted.accepted, "%s build choice %s is admissible" % [class_label, build_path.id])
			var state: Dictionary = combat.character_state(character_id)
			_expect(state.energy == int(kit.base_energy) + int(build_path.allocated_energy) and state.agility == int(kit.base_agility) + int(build_path.allocated_agility), "%s build choice %s applies its Energy and Agility allocation" % [class_label, build_path.id])
			var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": kit.active_skill_ids[0], "target_id": "monster.1", "authority_generation": 7})
			_expect(cast.accepted, "%s build choice %s can use its first Active Skill" % [class_label, build_path.id])

func _test_mana_cost_cooldown_and_energy_gate_are_server_authoritative() -> void:
	var combat := _combat()
	combat.admit({"character_id": "mage.energy", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 1)
	var before_mana: int = combat.character_state("mage.energy").mana
	var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": "skill.arcane_lance", "target_id": "monster.1", "authority_generation": 7})
	_expect(cast.accepted, "Mage Arcane Lance accepts selected-enemy targeting")
	_expect(combat.character_state("mage.energy").mana == before_mana - 18, "Arcane Lance spends its fixed Mana cost")
	_expect(combat.receive_input(1, {"sequence": 2, "action_id": "skill.arcane_lance", "target_id": "monster.1", "authority_generation": 7}).reason == "cooldown_active", "per-skill cooldown rejects recast")
	combat.admit({"character_id": "mage.low_energy", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 2)
	combat.characters["mage.low_energy"].energy = 1
	_expect(combat.receive_input(2, {"sequence": 1, "action_id": "skill.arcane_lance", "target_id": "monster.1", "authority_generation": 7}).reason == "energy_required", "Active Skills require Qualifying Energy")

func _test_skill_book_sources_keep_ordinary_and_boss_access_separate() -> void:
	var combat := _combat()
	combat.admit({"character_id": "mage.skill-access", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7, "available_skill_ids": ["skill.arcane_lance"], "learned_skill_ids": ["skill.arcane_lance"]}, 1)
	var ordinary: Dictionary = combat.skill_book_reward("mage.skill-access", "monster.1", 1)
	_expect(ordinary.get("acquisition_source") == "normal_drop", "ordinary first-journey monster defeats can offer a missing Skill Book")
	_expect(ordinary.get("normal_drop_every_attempts") == 3 and ordinary.get("mentor_offer_after_normal_attempts") == 2, "ordinary bad luck produces an earlier Mentor Offer without removing the ordinary source")
	var boss: Dictionary = combat.skill_book_reward("mage.skill-access", "boss:ember-crown", 2, "hotspot.ember_crown")
	_expect(boss.get("acquisition_source") == "boss_guarantee" and boss.get("skill_id") == ordinary.get("skill_id"), "the Boss guarantee is an additive source for the same missing Skill Book")

func _test_every_approved_active_skill_is_accepted_by_its_class() -> void:
	for class_id in ["class.warrior", "class.mage", "class.cleric"]:
		var kit_combat := _combat()
		var class_label: String = class_id.trim_prefix("class.").capitalize()
		for action_id in kit_combat.class_kit(class_id).active_skill_ids:
			var combat := _combat()
			combat.admit({"character_id": "%s.%s" % [class_id, action_id], "character_class": class_label, "build_path": "build.%s.%s" % [class_label.to_lower(), "greatsword" if class_label == "Warrior" else "destruction" if class_label == "Mage" else "support"], "authority_generation": 7}, 1)
			var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": action_id, "target_id": "monster.1", "target_character_id": "%s.%s" % [class_id, action_id], "ground": [360.0, 350.0], "authority_generation": 7})
			_expect(cast.accepted, "%s is playable through its owning class" % action_id)

func _test_every_active_skill_exposes_cost_cooldown_targeting_and_outcome() -> void:
	for class_label in ["Warrior", "Mage", "Cleric"]:
		var class_id := "class.%s" % class_label.to_lower()
		var build_path := "build.%s.%s" % [class_label.to_lower(), "greatsword" if class_label == "Warrior" else "destruction" if class_label == "Mage" else "support"]
		for action_id in _combat().class_kit(class_id).active_skill_ids:
			var combat := _combat({"monster_health": 200, "pack_size": 3, "monster_damage": 0})
			var character_id := "%s.%s.contract" % [class_label.to_lower(), action_id]
			combat.admit({"character_id": character_id, "character_class": class_label, "build_path": build_path, "authority_generation": 7}, 1)
			var skill: Dictionary = combat.skill_definitions[action_id]
			if skill.targeting == "friendly":
				combat.apply_damage(character_id, 30, "test")
			var before_mana: int = combat.character_state(character_id).mana
			var input := {"sequence": 1, "action_id": action_id, "target_id": "monster.1", "target_character_id": character_id, "ground": [360.0, 350.0], "authority_generation": 7}
			var cast: Dictionary = combat.receive_input(1, input)
			_expect(cast.accepted, "%s %s accepts its authored target contract" % [class_label, action_id])
			var passive_refund := 0
			var passive: Dictionary = combat.trait_definitions.get(combat.class_kit(class_id).passive_trait_id, {})
			if passive.get("effect") == "three_hit_mana_refund":
				passive_refund = int(passive.get("mana_refund", 0))
			_expect(combat.character_state(character_id).mana <= before_mana - maxi(0, int(skill.mana_cost) - passive_refund), "%s %s spends its fixed Mana cost before any authored passive refund" % [class_label, action_id])
			_expect(int(combat.character_state(character_id).cooldowns.get(action_id, 0)) > combat.tick, "%s %s establishes its cooldown" % [class_label, action_id])
			_expect(combat.receive_input(1, {"sequence": 2, "action_id": action_id, "target_id": "monster.1", "target_character_id": character_id, "ground": [360.0, 350.0], "authority_generation": 7}).reason == "cooldown_active", "%s %s rejects a cooldown recast" % [class_label, action_id])
			for _step in 20:
				combat.step()
			_expect(_skill_outcome_visible(combat, character_id, action_id, skill), "%s %s produces its authored damage or support outcome" % [class_label, action_id])

func _skill_outcome_visible(combat: RefCounted, character_id: String, action_id: String, skill: Dictionary) -> bool:
	var state: Dictionary = combat.character_state(character_id)
	match skill.effect:
		"barrier":
			return state.barrier > 0
		"heal":
			return state.health > state.maximum_health - 30
		"damage_reduction":
			return not state.effects.is_empty()
		"damage_buff":
			return not state.effects.is_empty()
		"channel_damage_area", "sanctuary":
			return combat.monster_state("monster.1").health < combat.monster_state("monster.1").maximum_health
		_:
			return combat.monster_state("monster.1").health < combat.monster_state("monster.1").maximum_health

func _test_each_class_basic_attack_has_a_damage_outcome() -> void:
	for class_label in ["Warrior", "Mage", "Cleric"]:
		var combat := _combat({"monster_health": 100})
		var build_path := "build.%s.%s" % [class_label.to_lower(), "greatsword" if class_label == "Warrior" else "destruction" if class_label == "Mage" else "support"]
		combat.admit({"character_id": class_label.to_lower(), "character_class": class_label, "build_path": build_path, "authority_generation": 7}, 1)
		var result: Dictionary = combat.receive_input(1, {"sequence": 1, "basic_attack_target_id": "monster.1", "authority_generation": 7})
		combat.step()
		_expect(result.accepted and combat.monster_state("monster.1").health < 100, "%s Basic Attack targets and damages an enemy" % class_label)

func _test_barrier_is_composed_capped_and_absorbs_damage() -> void:
	var combat := _combat()
	combat.admit({"character_id": "cleric.support", "character_class": "Cleric", "build_path": "build.cleric.support", "authority_generation": 7}, 1)
	var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": "skill.sacred_aegis", "target_character_id": "cleric.support", "authority_generation": 7})
	_expect(cast.accepted, "Sacred Aegis defaults or targets a friendly character")
	var state: Dictionary = combat.character_state("cleric.support")
	_expect(state.barrier > 0 and state.barrier <= state.maximum_health * 0.35, "Barrier contributions obey the Health-relative cap")
	var health_before: int = state.health
	combat.apply_damage("cleric.support", state.barrier + 10, "test")
	_expect(combat.character_state("cleric.support").health == health_before - 10, "Barrier absorbs damage before Health")

func _test_selected_enemy_active_skills_auto_approach_before_casting() -> void:
	var combat := _combat()
	combat.admit({"character_id": "warrior.runner", "character_class": "Warrior", "build_path": "build.warrior.greatsword", "authority_generation": 7}, 1, Vector2.ZERO)
	var result: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": "skill.cleaving_arc", "target_id": "monster.1", "authority_generation": 7})
	_expect(result.get("auto_approaching") == true, "selected-enemy Active Skills begin auto-approach when outside their range")
	for _step in 40:
		combat.step()
	_expect(combat.character_state("warrior.runner").mana < 100, "the approached Active Skill casts when the Map Host reaches valid range")

func _test_friendly_active_skill_targets_a_selected_ally() -> void:
	var combat := _combat()
	combat.admit({"character_id": "mage.ward", "character_class": "Mage", "build_path": "build.mage.warding", "authority_generation": 7}, 1)
	combat.admit({"character_id": "ally", "character_class": "Cleric", "build_path": "build.cleric.support", "authority_generation": 7}, 2)
	var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": "skill.arcane_barrier", "target_character_id": "ally", "authority_generation": 7})
	_expect(cast.accepted and combat.character_state("ally").barrier > 0, "friendly Active Skills apply their support outcome to the selected ally")

func _test_ground_active_skill_waits_for_its_hard_cast() -> void:
	var combat := _combat({"monster_health": 100})
	combat.admit({"character_id": "mage.caster", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 1)
	var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": "skill.falling_star", "ground": [360.0, 350.0], "authority_generation": 7})
	_expect(cast.accepted and combat.monster_state("monster.1").health == 100, "ground Active Skills start a hard cast before applying their impact")
	for _step in 12:
		combat.step()
	_expect(combat.monster_state("monster.1").health < 100, "ground Active Skills apply their impact after the fixed hard-cast time")

func _test_client_cannot_complete_a_hard_cast_or_bypass_its_cost() -> void:
	var combat := _combat()
	combat.admit({"character_id": "mage.client", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 1)
	var mana_before: int = combat.character_state("mage.client").mana
	var cast: Dictionary = combat.receive_input(1, {"sequence": 1, "action_id": "skill.falling_star", "ground": [360.0, 350.0], "cast_complete": true, "authority_generation": 7})
	_expect(cast.accepted and combat.character_state("mage.client").mana == mana_before - 35 and combat.monster_state("monster.1").health == 140, "the Map Host ignores a client-supplied hard-cast completion")

func _test_radiant_sanctuary_pulses_after_its_hard_cast() -> void:
	var combat := _combat({"monster_health": 200})
	combat.admit({"character_id": "cleric.sanctuary", "character_class": "Cleric", "build_path": "build.cleric.support", "authority_generation": 7}, 1)
	combat.apply_damage("cleric.sanctuary", 50, "test")
	combat.receive_input(1, {"sequence": 1, "action_id": "skill.radiant_sanctuary", "ground": [360.0, 350.0], "authority_generation": 7})
	for _step in 50:
		combat.step()
	_expect(combat.monster_state("monster.1").health < 200 and combat.character_state("cleric.sanctuary").health > 50, "Radiant Sanctuary repeatedly damages enemies and heals allies after its hard cast")

func _test_sword_and_shield_loadout_reduces_incoming_damage() -> void:
	var combat := _combat()
	combat.admit({"character_id": "greatsword", "character_class": "Warrior", "build_path": "build.warrior.greatsword", "authority_generation": 7}, 1)
	combat.admit({"character_id": "shield", "character_class": "Warrior", "build_path": "build.warrior.sword_shield", "authority_generation": 7}, 2)
	combat.apply_damage("greatsword", 20, "test")
	combat.apply_damage("shield", 20, "test")
	_expect(combat.character_state("shield").health > combat.character_state("greatsword").health, "Sword-and-shield is the defensive Warrior loadout")

func _test_qualifying_energy_combines_class_base_and_allocation() -> void:
	var combat := _combat()
	combat.admit({"character_id": "mage.destruction", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}, 1)
	combat.admit({"character_id": "mage.warding", "character_class": "Mage", "build_path": "build.mage.warding", "authority_generation": 7}, 2)
	_expect(combat.character_state("mage.destruction").energy == 55 and combat.character_state("mage.warding").energy == 45, "Qualifying Energy is class base Energy plus the build's allocated Energy")

func _test_iron_tempest_follows_the_caster_at_reduced_speed() -> void:
	var combat := _combat({"pack_size": 2, "monster_health": 100})
	combat.admit({"character_id": "warrior.tempest", "character_class": "Warrior", "build_path": "build.warrior.greatsword", "authority_generation": 7}, 1, Vector2(300, 350))
	combat.receive_input(1, {"sequence": 1, "action_id": "skill.iron_tempest", "authority_generation": 7})
	combat.receive_input(1, {"sequence": 2, "move": [1.0, 0.0], "authority_generation": 7})
	combat.step()
	_expect(is_equal_approx(combat.character_state("warrior.tempest").position.x, 306.0), "Iron Tempest reduces movement speed while channeling")
	for _step in 12:
		combat.step()
	_expect(combat.monster_state("monster.2").health < 100, "Iron Tempest remains caster-centered as the Warrior moves")

func _test_iron_rush_stops_before_blocked_terrain() -> void:
	var combat := _combat({"blocked_terrain_segments": [[[304.0, 300.0], [304.0, 400.0]]]})
	combat.admit({"character_id": "warrior.rush", "character_class": "Warrior", "build_path": "build.warrior.greatsword", "authority_generation": 7}, 1, Vector2(300, 350))
	combat.receive_input(1, {"sequence": 1, "action_id": "skill.iron_rush", "target_id": "monster.1", "authority_generation": 7})
	_expect(combat.character_state("warrior.rush").position == Vector2(300, 350), "Iron Rush cannot cross blocked terrain")

func _test_build_paths_affect_weapon_damage_and_attack_speed() -> void:
	var combat := _combat({"pack_size": 2, "monster_health": 500})
	combat.admit({"character_id": "greatsword", "character_class": "Warrior", "build_path": "build.warrior.greatsword", "authority_generation": 7}, 1)
	combat.admit({"character_id": "warding", "character_class": "Mage", "build_path": "build.mage.warding", "authority_generation": 7}, 2)
	_expect(combat.character_state("greatsword").damage_bonus > 0, "Greatsword raises weapon damage contribution")
	var arcane_bolt: Dictionary = combat.skill_definitions["skill.arcane_bolt"]
	_expect(ceili(float(arcane_bolt.cooldown_seconds) * AuthoritativeCombat.TICK_RATE * combat.character_state("warding").basic_attack_cooldown_multiplier) < ceili(float(arcane_bolt.cooldown_seconds) * AuthoritativeCombat.TICK_RATE), "Warding Mage gains Agility-driven Basic Attack speed")

func _test_each_class_clears_a_basic_solo_pack() -> void:
	for class_label in ["Warrior", "Mage", "Cleric"]:
		var combat := _combat({"pack_size": 3, "monster_health": 40, "monster_damage": 0})
		var build_path := "build.%s.%s" % [class_label.to_lower(), "greatsword" if class_label == "Warrior" else "destruction" if class_label == "Mage" else "support"]
		combat.admit({"character_id": class_label.to_lower(), "character_class": class_label, "build_path": build_path, "authority_generation": 7}, 1)
		var action_index := 1 if class_label == "Warrior" else 0
		var action_id: String = combat.class_kit("class.%s" % class_label.to_lower()).active_skill_ids[action_index]
		combat.receive_input(1, {"sequence": 1, "action_id": action_id, "target_id": "monster.1", "ground": [360.0, 350.0], "authority_generation": 7})
		for _step in 80:
			combat.step()
		var sequence := 2
		for monster_id in ["monster.1", "monster.2", "monster.3"]:
			combat.receive_input(1, {"sequence": sequence, "basic_attack_target_id": monster_id, "authority_generation": 7})
			sequence += 1
			for _step in 80:
				combat.step()
		_expect(combat.living_monster_count() == 0, "%s can clear a solo three-monster pack" % class_label)

func _combat(overrides: Dictionary = {}) -> RefCounted:
	var combat = AuthoritativeCombat.new()
	combat.configure_class_kits({"authority_generation": 7, "monster_health": overrides.get("monster_health", 140), "monster_damage": overrides.get("monster_damage", 10), "pack_size": overrides.get("pack_size", 10), "blocked_terrain_segments": overrides.get("blocked_terrain_segments", [])})
	return combat

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Class kit combat test failed: %s" % message)

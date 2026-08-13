extends SceneTree

const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")

var failures := 0

func _init() -> void:
	_test_only_an_admitted_current_authority_can_control_live_state()
	_test_fixed_ticks_validate_movement_and_action_rate()
	_test_basic_attack_targets_and_clears_a_spawned_pack()
	_test_monster_hits_death_and_respawn_are_authoritative()
	_test_interest_snapshots_exclude_distant_remote_state()
	quit(1 if failures > 0 else 0)

func _test_only_an_admitted_current_authority_can_control_live_state() -> void:
	var combat := _combat()
	_expect(combat.receive_input(1, {"sequence": 1, "move": [1.0, 0.0], "authority_generation": 7}).reason == "not_admitted", "non-admitted input is rejected")
	combat.admit({"character_id": "character.one", "authority_generation": 7}, 1)
	_expect(combat.receive_input(1, {"sequence": 1, "move": [1.0, 0.0], "authority_generation": 6}).reason == "authority_stale", "a stale authority generation cannot control live state")
	combat.authority_active = false
	_expect(combat.receive_input(1, {"sequence": 2, "move": [1.0, 0.0], "authority_generation": 7}).reason == "authority_stale", "a fenced Map Authority cannot continue simulation")

func _test_fixed_ticks_validate_movement_and_action_rate() -> void:
	var combat := _combat()
	combat.admit({"character_id": "character.one", "authority_generation": 7}, 1)
	_expect(combat.receive_input(1, {"sequence": 1, "move": [4.0, 0.0], "authority_generation": 7}).reason == "impossible_movement", "movement input exceeding one normalized direction is rejected")
	_expect(combat.receive_input(1, {"sequence": 2, "move": [1.0, 0.0], "authority_generation": 7}).accepted, "a normalized movement input is accepted")
	combat.step()
	_expect(is_equal_approx(combat.character_state("character.one").position.x, 312.0), "the authoritative 20 Hz step advances at the configured maximum speed")
	_expect(combat.receive_input(1, {"sequence": 3, "basic_attack_target_id": "monster.1", "authority_generation": 7}).accepted, "a target action is accepted once")
	_expect(combat.receive_input(1, {"sequence": 4, "basic_attack_target_id": "monster.1", "authority_generation": 7}).reason == "impossible_action_rate", "repeated action requests before the cooldown are rejected")

func _test_basic_attack_targets_and_clears_a_spawned_pack() -> void:
	var combat := _combat({"monster_health": 50, "pack_size": 1, "basic_damage": 50})
	combat.admit({"character_id": "character.one", "authority_generation": 7}, 1)
	combat.receive_input(1, {"sequence": 1, "basic_attack_target_id": "monster.1", "authority_generation": 7})
	for _tick in 8:
		combat.step()
	_expect(combat.monster_state("monster.1").health == 0, "authoritative hits remove authoritative monster Health")
	_expect(combat.events.any(func(event): return event.type == "monster_defeated"), "a server-owned death event records the cleared pack")

func _test_monster_hits_death_and_respawn_are_authoritative() -> void:
	var combat := _combat({"monster_damage": 100, "monster_attack_range": 60.0})
	combat.admit({"character_id": "character.one", "authority_generation": 7}, 1, Vector2(360.0, 350.0))
	combat.step()
	_expect(combat.character_state("character.one").health == 0, "a server-owned monster hit validates character Health and death")
	for _tick in 21:
		combat.step()
	_expect(combat.character_state("character.one").health == 100, "the authoritative death timer respawns the character")

func _test_interest_snapshots_exclude_distant_remote_state() -> void:
	var combat := _combat()
	combat.admit({"character_id": "character.one", "authority_generation": 7}, 1)
	combat.admit({"character_id": "character.two", "authority_generation": 7}, 2, Vector2(1000.0, 100.0))
	var snapshot: Dictionary = combat.snapshot_for_peer(1)
	_expect(snapshot.characters.size() == 1 and snapshot.characters[0].character_id == "character.one", "interest filtering excludes distant remote characters")

func _combat(overrides: Dictionary = {}) -> RefCounted:
	var combat = AuthoritativeCombat.new()
	combat.configure({
		"authority_generation": 7,
		"movement_speed": overrides.get("movement_speed", 240.0),
		"basic_damage": overrides.get("basic_damage", 54),
		"basic_range": 64.0,
		"basic_cooldown_ticks": 7,
		"character_maximum_health": 100,
		"monster_health": overrides.get("monster_health", 140),
		"monster_damage": overrides.get("monster_damage", 10),
		"monster_attack_range": overrides.get("monster_attack_range", 48.0),
		"monster_attack_cooldown_ticks": 20,
		"pack_size": overrides.get("pack_size", 10),
		"interest_radius": 400.0
	})
	return combat

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Authoritative combat test failed: %s" % message)

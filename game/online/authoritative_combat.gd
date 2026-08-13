class_name AuthoritativeCombat
extends RefCounted

const TICK_RATE := 20
const TICK_SECONDS := 1.0 / TICK_RATE

var authority_active := true
var authority_generation := 0
var movement_speed := 240.0
var basic_damage := 54
var basic_range := 64.0
var basic_cooldown_ticks := 7
var character_maximum_health := 100
var monster_health := 140
var monster_damage := 10
var monster_attack_range := 48.0
var monster_attack_cooldown_ticks := 20
var interest_radius := 400.0
var tick := 0
var characters := {}
var peer_character_ids := {}
var monsters := {}
var events: Array[Dictionary] = []

func configure(rules: Dictionary) -> void:
	authority_generation = rules.authority_generation
	movement_speed = rules.movement_speed
	basic_damage = rules.basic_damage
	basic_range = rules.basic_range
	basic_cooldown_ticks = rules.basic_cooldown_ticks
	character_maximum_health = rules.character_maximum_health
	monster_health = rules.monster_health
	monster_damage = rules.get("monster_damage", monster_damage)
	monster_attack_range = rules.get("monster_attack_range", monster_attack_range)
	monster_attack_cooldown_ticks = rules.get("monster_attack_cooldown_ticks", monster_attack_cooldown_ticks)
	interest_radius = rules.interest_radius
	_spawn_pack(rules.pack_size)

func admit(admission: Dictionary, peer_id: int, spawn_position := Vector2(300.0, 390.0)) -> Dictionary:
	if not authority_active or admission.get("authority_generation") != authority_generation:
		return _rejected("authority_stale")
	var character_id: String = admission.get("character_id", "")
	if character_id.is_empty() or peer_character_ids.has(peer_id) or characters.has(character_id):
		return _rejected("admission_invalid")
	characters[character_id] = {
		"character_id": character_id,
		"position": spawn_position,
		"health": character_maximum_health,
		"maximum_health": character_maximum_health,
		"input": Vector2.ZERO,
		"last_sequence": -1,
		"next_action_request_tick": 0,
		"next_basic_attack_tick": 0,
		"basic_attack_target_id": "",
		"dead_until_tick": 0
	}
	peer_character_ids[peer_id] = character_id
	return {"accepted": true, "character_id": character_id, "tick": tick}

func remove_peer(peer_id: int) -> void:
	if not peer_character_ids.has(peer_id):
		return
	var character_id: String = peer_character_ids[peer_id]
	peer_character_ids.erase(peer_id)
	characters.erase(character_id)

func receive_input(peer_id: int, input: Dictionary) -> Dictionary:
	if not authority_active:
		return _rejected("authority_stale")
	if not peer_character_ids.has(peer_id):
		return _rejected("not_admitted")
	if input.get("authority_generation") != authority_generation:
		return _rejected("authority_stale")
	var character: Dictionary = characters[peer_character_ids[peer_id]]
	var raw_sequence: Variant = input.get("sequence")
	if not raw_sequence is int and not raw_sequence is float or int(raw_sequence) != raw_sequence:
		return _rejected("input_out_of_order")
	var sequence := int(raw_sequence)
	if sequence <= character.last_sequence:
		return _rejected("input_out_of_order")
	var move: Variant = _input_vector(input.get("move", [0.0, 0.0]))
	if move == null:
		return _rejected("impossible_movement")
	character.last_sequence = sequence
	character.input = move
	if input.has("basic_attack_target_id"):
		if tick < character.next_action_request_tick:
			return _rejected("impossible_action_rate")
		var target_id: String = input.basic_attack_target_id
		if not monsters.has(target_id) or monsters[target_id].health <= 0:
			return _rejected("target_unavailable")
		character.next_action_request_tick = tick + basic_cooldown_ticks
		character.basic_attack_target_id = target_id
	return {"accepted": true, "server_tick": tick}

func step() -> void:
	if not authority_active:
		return
	tick += 1
	for character_id in characters:
		var character: Dictionary = characters[character_id]
		if character.health <= 0:
			if tick >= character.dead_until_tick:
				character.health = character.maximum_health
				character.position = Vector2(300.0, 390.0)
				events.append({"type": "character_respawned", "character_id": character_id, "tick": tick})
			continue
		character.position += character.input * movement_speed * TICK_SECONDS
		_process_basic_attack(character)
	_process_monster_attacks()

func character_state(character_id: String) -> Dictionary:
	return characters.get(character_id, {})

func monster_state(monster_id: String) -> Dictionary:
	return monsters.get(monster_id, {})

func snapshot_for_peer(peer_id: int) -> Dictionary:
	if not peer_character_ids.has(peer_id):
		return {"tick": tick, "characters": [], "monsters": []}
	var observer: Dictionary = characters[peer_character_ids[peer_id]]
	var character_snapshots: Array[Dictionary] = []
	var monster_snapshots: Array[Dictionary] = []
	for character_id in characters:
		var character: Dictionary = characters[character_id]
		if character_id == observer.character_id or observer.position.distance_to(character.position) <= interest_radius:
			character_snapshots.append(_character_snapshot(character))
	for monster_id in monsters:
		var monster: Dictionary = monsters[monster_id]
		if observer.position.distance_to(monster.position) <= interest_radius:
			monster_snapshots.append(_monster_snapshot(monster))
	return {"tick": tick, "characters": character_snapshots, "monsters": monster_snapshots}

func _process_basic_attack(character: Dictionary) -> void:
	var target_id: String = character.basic_attack_target_id
	if target_id.is_empty() or not monsters.has(target_id):
		return
	var monster: Dictionary = monsters[target_id]
	if monster.health <= 0:
		character.basic_attack_target_id = ""
		return
	var distance: float = character.position.distance_to(monster.position)
	if distance > basic_range:
		if character.input == Vector2.ZERO:
			character.position += character.position.direction_to(monster.position) * movement_speed * TICK_SECONDS
		return
	if tick < character.next_basic_attack_tick:
		return
	character.next_basic_attack_tick = tick + basic_cooldown_ticks
	monster.health = max(0, monster.health - basic_damage)
	events.append({"type": "basic_attack_hit", "character_id": character.character_id, "monster_id": target_id, "damage": basic_damage, "tick": tick})
	if monster.health == 0:
		events.append({"type": "monster_defeated", "character_id": character.character_id, "monster_id": target_id, "tick": tick})
		character.basic_attack_target_id = ""

func _process_monster_attacks() -> void:
	for monster_id in monsters:
		var monster: Dictionary = monsters[monster_id]
		if monster.health <= 0 or tick < monster.next_attack_tick:
			continue
		var target := _nearest_living_character(monster.position)
		if target.is_empty() or monster.position.distance_to(target.position) > monster_attack_range:
			continue
		monster.next_attack_tick = tick + monster_attack_cooldown_ticks
		target.health = max(0, target.health - monster_damage)
		events.append({"type": "monster_hit", "monster_id": monster_id, "character_id": target.character_id, "damage": monster_damage, "tick": tick})
		if target.health == 0:
			target.dead_until_tick = tick + TICK_RATE
			target.basic_attack_target_id = ""
			events.append({"type": "character_defeated", "character_id": target.character_id, "tick": tick})

func _nearest_living_character(origin: Vector2) -> Dictionary:
	var nearest := {}
	var nearest_distance := INF
	for character_id in characters:
		var character: Dictionary = characters[character_id]
		if character.health > 0 and origin.distance_to(character.position) < nearest_distance:
			nearest = character
			nearest_distance = origin.distance_to(character.position)
	return nearest

func _spawn_pack(pack_size: int) -> void:
	for index in pack_size:
		var monster_id := "monster.%d" % (index + 1)
		monsters[monster_id] = {
			"monster_id": monster_id,
			"position": Vector2(360.0 + (index % 5) * 42.0, 350.0 + (index / 5) * 44.0),
			"health": monster_health,
			"maximum_health": monster_health,
			"next_attack_tick": 0
		}

func _input_vector(value) -> Variant:
	if not value is Array or value.size() != 2 or not value[0] is float and not value[0] is int or not value[1] is float and not value[1] is int:
		return null
	var move := Vector2(float(value[0]), float(value[1]))
	if move.length() > 1.001:
		return null
	return move

func _character_snapshot(character: Dictionary) -> Dictionary:
	return {
		"character_id": character.character_id,
		"position": [character.position.x, character.position.y],
		"health": character.health,
		"maximum_health": character.maximum_health
	}

func _monster_snapshot(monster: Dictionary) -> Dictionary:
	return {
		"monster_id": monster.monster_id,
		"position": [monster.position.x, monster.position.y],
		"health": monster.health,
		"maximum_health": monster.maximum_health
	}

func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}

class_name OnlineMapClient
extends Node2D

const TICK_SECONDS := 0.05
const PREDICTED_SPEED := 240.0
const INTERPOLATION_DELAY_TICKS := 2

signal admitted(character_id: String)
signal admission_rejected(reason: String)
signal input_rejected(reason: String)
signal skill_book_awarded(skill_id: String, skill_book_id: String)
signal skill_access_updated(learned_skill_ids: Array, available_skill_ids: Array, skill_book_records: Array)
signal mentor_offers_updated(mentor_offers: Array)
signal reset_confirmed(journey_state: Dictionary, reset_count: int, permanent_starting_attribute_points: int)
signal journey_updated(journey_state: Dictionary, pack: Dictionary)
signal journey_rejected(reason: String)
signal pickup_collected(drop: Dictionary)
signal equipment_updated(equipment: Dictionary)
signal legendary_pickup_announced(announcement: Dictionary)
signal service_purchased(service_id: String, journey_state: Dictionary, equipment: Dictionary)
signal service_rejected(reason: String)
signal refinement_quote_received(quote: Dictionary)
signal refinement_resolved(result: Dictionary)
signal refinement_rejected(reason: String)

var network_peer := ENetMultiplayerPeer.new()
var ticket := ""
var instance_id := ""
var content_package_id := ""
var content_package_digest := ""
var authority_generation := 0
var character_id := ""
var input_sequence := 0
var movement_input := Vector2.ZERO
var pending_basic_target_id := ""
var pending_action_id := ""
var pending_action_target_id := ""
var pending_action_target_character_id := ""
var pending_action_ground := Vector2.ZERO
var active_skill_ids: Array = []
var learned_skill_ids: Array = []
var skill_book_records: Array = []
var mentor_offers: Array = []
var character_state_version := ""
var journey_state: Dictionary = {}
var equipment: Dictionary = {}
var ground_drops: Array = []
var predicted_position := Vector2(300.0, 390.0)
var prediction_accumulator := 0.0
var snapshots := {}
var remote_snapshot_buffers := {}
var latest_server_tick := 0
var admission_sent := false
var durable_operation_sequence := 0
var durable_operation_nonce := ""
var pending_service_operations := {}
var pending_refinement_operations := {}

func connect_to_map(gameplay_endpoint: String, admission_ticket: String, expected_content_package_id := "", expected_content_package_digest := "", expected_instance_id := "") -> Error:
	var parts := gameplay_endpoint.rsplit(":", true, 1)
	if parts.size() != 2:
		return ERR_INVALID_PARAMETER
	ticket = admission_ticket
	instance_id = expected_instance_id
	content_package_id = expected_content_package_id
	content_package_digest = expected_content_package_digest
	if network_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		network_peer = ENetMultiplayerPeer.new()
	randomize()
	if durable_operation_nonce.is_empty():
		durable_operation_nonce = "%s-%s" % [str(Time.get_ticks_usec()), str(randi())]
	admission_sent = false
	return network_peer.create_client(parts[0], int(parts[1]))

func set_movement_input(direction: Vector2) -> void:
	movement_input = direction.limit_length(1.0)

func request_basic_attack(monster_id: String) -> void:
	pending_basic_target_id = monster_id

func request_active_skill(action_id: String, monster_id := "", ground := Vector2.ZERO, target_character_id := "") -> void:
	if not active_skill_ids.has(action_id):
		return
	pending_action_id = action_id
	pending_action_target_id = monster_id
	pending_action_target_character_id = target_character_id
	pending_action_ground = ground

func request_skill_access_refresh() -> void:
	if not character_id.is_empty():
		_send({"type": "refresh_skill_access"})

func claim_mentor_offer(offer_id: String) -> void:
	if not offer_id.is_empty():
		_send({"type": "claim_mentor_offer", "offer_id": offer_id, "operation_id": _next_operation_id("mentor-offer")})

func confirm_reset() -> void:
	_send({"type": "confirm_reset", "operation_id": _next_operation_id("reset")})

func enter_hotspot(hotspot_id: String) -> void:
	_send_journey_action("enter_hotspot", {"hotspot_id": hotspot_id})

func travel_route(route_id: String) -> void:
	_send_journey_action("travel_route", {"route_id": route_id})

func return_to_hub() -> void:
	_send_journey_action("return_to_hub", {})

func use_potion(potion_id: String) -> void:
	_send_journey_action("use_potion", {"potion_id": potion_id})

func buy_potion(potion_id: String) -> void:
	buy_service("service.potion.%s" % potion_id.trim_prefix("potion."))

func buy_service(service_id: String) -> void:
	if not service_id.is_empty():
		var operation_id: String = pending_service_operations.get(service_id, "")
		if operation_id.is_empty():
			operation_id = _next_operation_id("service")
			pending_service_operations[service_id] = operation_id
		_send({"type": "purchase_service", "service_id": service_id, "operation_id": operation_id})

func inspect_refinement(item_id: String) -> void:
	_send({"type": "inspect_refinement", "item_id": item_id})

func refine_equipment(item_id: String, consent := false) -> void:
	if item_id.is_empty():
		return
	var operation_id: String = pending_refinement_operations.get(item_id, "")
	if operation_id.is_empty():
		operation_id = _next_operation_id("refinement")
		pending_refinement_operations[item_id] = operation_id
	_send({"type": "refine_equipment", "item_id": item_id, "consent": consent, "operation_id": operation_id})

func pickup_nearest_ground_drop() -> void:
	_send({"type": "pickup_ground_drop", "operation_id": _next_operation_id("pickup")})

func inspect_equipment() -> void:
	_send({"type": "inspect_equipment"})

func equip_equipment(item_id: String) -> void:
	_send({"type": "equip_equipment", "item_id": item_id, "operation_id": _next_operation_id("equip")})

func filtered_ground_drops(included_labels: Array) -> Array:
	if included_labels.is_empty():
		return ground_drops.duplicate(true)
	return ground_drops.filter(func(drop): return included_labels.has(str(drop.get("kind", ""))))

func _send_journey_action(action: String, payload: Dictionary) -> void:
	var message := {"type": "journey_action", "action": action, "operation_id": _next_operation_id("journey")}
	message.merge(payload)
	_send(message)

func monster_at(point: Vector2) -> String:
	for entity_id in snapshots:
		var entity: Dictionary = snapshots[entity_id]
		if entity.has("monster_id") and _vector(entity.position).distance_to(point) <= 24.0:
			return entity.monster_id
	return ""

func character_at(point: Vector2) -> String:
	if not character_id.is_empty() and predicted_position.distance_to(point) <= 24.0:
		return character_id
	for entity_id in snapshots:
		var entity: Dictionary = snapshots[entity_id]
		if entity.has("character_id") and _vector(entity.position).distance_to(point) <= 24.0:
			return entity.character_id
	return ""

func _process(delta: float) -> void:
	if network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	network_peer.poll()
	if network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		if not admission_sent:
			_send({"type": "admit", "ticket": ticket, "content_package_id": content_package_id, "content_package_digest": content_package_digest})
			admission_sent = true
		while network_peer.get_available_packet_count() > 0:
			var message = JSON.parse_string(network_peer.get_packet().get_string_from_utf8())
			if message is Dictionary:
				_handle_server_message(message)
	if character_id.is_empty():
		return
	_interpolate_remote_entities()
	prediction_accumulator += delta
	while prediction_accumulator >= TICK_SECONDS:
		prediction_accumulator -= TICK_SECONDS
		predicted_position += movement_input * PREDICTED_SPEED * TICK_SECONDS
		_send_input()
	queue_redraw()

func _handle_server_message(message: Dictionary) -> void:
	match message.get("type"):
		"admitted":
			character_id = message.character_id
			authority_generation = message.authority_generation
			active_skill_ids = message.get("active_skill_ids", [])
			learned_skill_ids = message.get("learned_skill_ids", [])
			skill_book_records = message.get("skill_book_records", [])
			mentor_offers = message.get("mentor_offers", [])
			character_state_version = message.get("character_state_version", "")
			active_skill_ids = message.get("available_skill_ids", active_skill_ids)
			character_state_version = message.get("character_state_version", character_state_version)
			journey_state = message.get("journey_state", journey_state)
			equipment = message.get("equipment", equipment)
			admitted.emit(character_id)
		"admission_rejected":
			admission_rejected.emit(message.reason)
		"input_rejected":
			input_rejected.emit(message.reason)
		"skill_book_awarded":
			skill_book_records.append({"book_id": message.get("skill_book_id", ""), "skill_id": message.get("skill_id", "")})
			character_state_version = message.get("character_state_version", character_state_version)
			skill_book_awarded.emit(message.get("skill_id", ""), message.get("skill_book_id", ""))
		"skill_access_updated":
			learned_skill_ids = message.get("learned_skill_ids", learned_skill_ids)
			active_skill_ids = message.get("available_skill_ids", active_skill_ids)
			skill_book_records = message.get("skill_book_records", skill_book_records)
			mentor_offers = message.get("mentor_offers", mentor_offers)
			character_state_version = message.get("character_state_version", character_state_version)
			skill_access_updated.emit(learned_skill_ids, active_skill_ids, skill_book_records)
			mentor_offers_updated.emit(mentor_offers)
		"mentor_offer_claimed":
			skill_book_records = message.get("skill_book_records", skill_book_records)
			mentor_offers = message.get("mentor_offers", mentor_offers)
			character_state_version = message.get("character_state_version", character_state_version)
			skill_book_awarded.emit(message.get("skill_id", ""), message.get("skill_book_id", ""))
			mentor_offers_updated.emit(mentor_offers)
		"reset_confirmed":
			journey_state = message.get("journey_state", journey_state)
			character_state_version = message.get("character_state_version", character_state_version)
			reset_confirmed.emit(journey_state, int(message.get("reset_count", 0)), int(message.get("permanent_starting_attribute_points", 0)))
		"skill_access_rejected":
			input_rejected.emit(message.get("reason", "skill_access_unavailable"))
		"journey_updated":
			journey_state = message.get("journey_state", journey_state)
			journey_updated.emit(journey_state, message.get("pack", {}))
		"journey_rejected":
			journey_rejected.emit(message.get("reason", "journey_action_rejected"))
		"pickup_collected":
			journey_state = message.get("journey_state", journey_state)
			equipment = message.get("equipment", equipment)
			character_state_version = message.get("character_state_version", character_state_version)
			pickup_collected.emit(message.get("drop", {}))
		"legendary_pickup_announced":
			legendary_pickup_announced.emit(message)
		"equipment_inspected", "equipment_equipped":
			equipment = message.get("equipment", equipment)
			character_state_version = message.get("character_state_version", character_state_version)
			equipment_updated.emit(equipment)
		"service_purchased":
			pending_service_operations.erase(str(message.get("service_id", "")))
			journey_state = message.get("journey_state", journey_state)
			equipment = message.get("equipment", equipment)
			character_state_version = message.get("character_state_version", character_state_version)
			service_purchased.emit(str(message.get("service_id", "")), journey_state, equipment)
		"service_rejected":
			pending_service_operations.erase(str(message.get("service_id", "")))
			service_rejected.emit(str(message.get("reason", "service_unavailable")))
		"refinement_quote":
			refinement_quote_received.emit(message.get("quote", {}))
		"refinement_resolved":
			pending_refinement_operations.erase(str(message.get("item_id", "")))
			journey_state = message.get("journey_state", journey_state)
			equipment = message.get("equipment", equipment)
			character_state_version = message.get("character_state_version", character_state_version)
			refinement_resolved.emit(message)
		"refinement_rejected":
			pending_refinement_operations.erase(str(message.get("item_id", "")))
			refinement_rejected.emit(str(message.get("reason", "refinement_unavailable")))
		"pickup_rejected", "equipment_rejected", "mentor_offer_rejected", "reset_rejected":
			input_rejected.emit(message.get("reason", "pickup_unavailable"))
		"snapshot":
			_receive_snapshot(message.snapshot)

func _send_input() -> void:
	input_sequence += 1
	var input := {
		"type": "input",
		"sequence": input_sequence,
		"move": [movement_input.x, movement_input.y],
		"authority_generation": authority_generation
	}
	if not pending_basic_target_id.is_empty():
		input.basic_attack_target_id = pending_basic_target_id
		pending_basic_target_id = ""
	if not pending_action_id.is_empty():
		input.action_id = pending_action_id
		if not pending_action_target_id.is_empty():
			input.target_id = pending_action_target_id
		if not pending_action_target_character_id.is_empty():
			input.target_character_id = pending_action_target_character_id
		input.ground = [pending_action_ground.x, pending_action_ground.y]
		pending_action_id = ""
		pending_action_target_id = ""
		pending_action_target_character_id = ""
	_send(input, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)

func _receive_snapshot(snapshot: Dictionary) -> void:
	latest_server_tick = max(latest_server_tick, int(snapshot.tick))
	ground_drops = snapshot.get("ground_drops", ground_drops)
	for character in snapshot.characters:
		var id: String = character.character_id
		if id == character_id:
			predicted_position = predicted_position.lerp(_vector(character.position), 0.2)
			if character.has("journey_state"):
				journey_state = character.journey_state
		else:
			_buffer_remote_entity(id, character, latest_server_tick)
	for monster in snapshot.monsters:
		_buffer_remote_entity(monster.monster_id, monster, latest_server_tick)

func _buffer_remote_entity(entity_id: String, entity: Dictionary, server_tick: int) -> void:
	var buffered: Array = remote_snapshot_buffers.get(entity_id, [])
	var sample := entity.duplicate(true)
	sample.server_tick = server_tick
	buffered.append(sample)
	while buffered.size() > 4:
		buffered.pop_front()
	remote_snapshot_buffers[entity_id] = buffered

func _interpolate_remote_entities() -> void:
	var target_tick := latest_server_tick - INTERPOLATION_DELAY_TICKS
	for entity_id in remote_snapshot_buffers:
		var buffered: Array = remote_snapshot_buffers[entity_id]
		if buffered.is_empty():
			continue
		var before: Dictionary = buffered[0]
		var after: Dictionary = buffered[buffered.size() - 1]
		for sample in buffered:
			if sample.server_tick <= target_tick:
				before = sample
			if sample.server_tick >= target_tick:
				after = sample
				break
		var rendered := before.duplicate(true)
		if after.server_tick > before.server_tick:
			var weight := float(target_tick - before.server_tick) / float(after.server_tick - before.server_tick)
			rendered.position = _vector(before.position).lerp(_vector(after.position), clampf(weight, 0.0, 1.0))
			rendered.position = [rendered.position.x, rendered.position.y]
		snapshots[entity_id] = rendered

func _send(message: Dictionary, transfer_mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE) -> void:
	if network_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	network_peer.set_transfer_mode(transfer_mode)
	network_peer.put_packet(JSON.stringify(message).to_utf8_buffer())

func _next_operation_id(prefix: String) -> String:
	durable_operation_sequence += 1
	return "%s:%s:%s:%d" % [prefix, character_id, durable_operation_nonce, durable_operation_sequence]

func _draw() -> void:
	if not character_id.is_empty():
		draw_circle(predicted_position, 18.0, Color("7ccf91"))
	for entity_id in snapshots:
		var entity: Dictionary = snapshots[entity_id]
		var entity_position := _vector(entity.position)
		var color := Color("8e544b") if entity.has("monster_id") else Color("6c9fd1")
		draw_circle(entity_position, 15.0 if entity.has("monster_id") else 18.0, color)

func _vector(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))

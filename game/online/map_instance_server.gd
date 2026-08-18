class_name MapInstanceServer
extends Node

const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")
const ContentPackageLoader = preload("res://scripts/content_package.gd")

const SNAPSHOT_INTERVAL_TICKS := 2
const LEASE_RENEWAL_TICKS := 900
const AUTHORITY_POLL_TICKS := 15

signal started(result: Dictionary)
signal server_event(event: Dictionary)

var authority_gateway: NakamaMapAuthorityGateway
var combat := AuthoritativeCombat.new()
var network_peer := ENetMultiplayerPeer.new()
var tick_accumulator := 0.0
var gameplay_port := 7460
var max_clients := 20
var instance_id := ""
var authority_generation := 0
var content_package_id := ""
var content_package_digest := ""
var processed_combat_event_count := 0
var authority_poll_in_flight := false
var pending_skill_reward_ids := {}
var pending_journey_checkpoints := {}
var journey_checkpoint_in_flight := {}
var journey_state_versions := {}
var journey_action_receipts := {}
var pickup_action_receipts := {}
var pending_pickup_operations := {}
var equipment_action_receipts := {}

func start(instance: Dictionary, gateway: NakamaMapAuthorityGateway) -> void:
	authority_gateway = gateway
	instance_id = instance.instance_id
	authority_generation = instance.authority_generation
	gameplay_port = instance.gameplay_port
	max_clients = instance.hard_capacity
	authority_gateway.admission_redeemed.connect(_on_admission_redeemed)
	authority_gateway.authority_lost.connect(_on_authority_lost)
	var content_admission := _configure_combat()
	if not content_admission.accepted:
		started.emit(content_admission)
		return
	instance.compatibility = content_admission.compatibility
	instance.content_package_id = content_admission.package_id
	instance.content_package_digest = content_admission.digest
	instance.class_catalog = content_admission.class_catalog
	instance.equipment_catalog = content_admission.equipment_catalog
	instance.reset_config = content_admission.reset_config
	var registered: Dictionary = await authority_gateway.register_instance(instance)
	if registered.get("accepted") != true:
		started.emit(registered)
		return
	var error := network_peer.create_server(gameplay_port, max_clients)
	if error != OK:
		started.emit({"accepted": false, "reason": "gameplay_transport_unavailable"})
		return
	started.emit({"accepted": true, "gameplay_endpoint": "%s:%d" % [instance.gameplay_host, gameplay_port]})

func start_for_test(port: int, gateway: NakamaMapAuthorityGateway, rules: Dictionary) -> Dictionary:
	authority_gateway = gateway
	gameplay_port = port
	instance_id = rules.get("instance_id", "test-instance")
	authority_generation = rules.authority_generation
	authority_gateway.authority_generation = authority_generation
	content_package_id = rules.get("content_package_id", "")
	content_package_digest = rules.get("content_package_digest", "")
	combat.configure(rules)
	authority_gateway.admission_redeemed.connect(_on_admission_redeemed)
	authority_gateway.authority_lost.connect(_on_authority_lost)
	var error := network_peer.create_server(gameplay_port, max_clients)
	return {"accepted": error == OK, "reason": "gameplay_transport_unavailable" if error != OK else ""}

func _process(delta: float) -> void:
	if network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	network_peer.poll()
	while network_peer.get_available_packet_count() > 0:
		var peer_id := network_peer.get_packet_peer()
		var message = JSON.parse_string(network_peer.get_packet().get_string_from_utf8())
		if message is Dictionary:
			_handle_client_message(peer_id, message)
	tick_accumulator += delta
	while tick_accumulator >= AuthoritativeCombat.TICK_SECONDS:
		tick_accumulator -= AuthoritativeCombat.TICK_SECONDS
		combat.step()
		for event in combat.events.slice(processed_combat_event_count):
			if event.type == "experience_awarded":
				_queue_journey_checkpoint(event.character_id, combat.journey.durable_state(event.character_id))
			if event.type == "monster_defeated":
				var reward := combat.skill_book_reward(event.character_id, event.monster_id, event.tick)
				var pending_for_character: Array = pending_skill_reward_ids.get(event.character_id, [])
				if not reward.is_empty() and not pending_for_character.has(reward.skill_id):
					var operation_id := "skill-book-drop:%s:%s:%s:%s" % [instance_id, event.character_id, event.monster_id, event.tick]
					if reward.get("acquisition_source") == "normal_drop":
						pending_for_character.append(reward.skill_id)
						pending_skill_reward_ids[event.character_id] = pending_for_character
						_record_normal_skill_access_attempt(event, reward, operation_id)
					else:
						pending_for_character.append(reward.skill_id)
						pending_skill_reward_ids[event.character_id] = pending_for_character
						_record_skill_book_reward(event, reward, operation_id)
		processed_combat_event_count = combat.events.size()
		if combat.tick % SNAPSHOT_INTERVAL_TICKS == 0:
			_broadcast_interest_snapshots()
		if combat.tick > 0 and combat.tick % LEASE_RENEWAL_TICKS == 0:
			authority_gateway.renew_authority_lease()
		if combat.tick > 0 and combat.tick % AUTHORITY_POLL_TICKS == 0 and not authority_poll_in_flight:
			_poll_authority_state()

func _handle_client_message(peer_id: int, message: Dictionary) -> void:
	if message.get("type") == "admit":
		if message.get("content_package_id") != content_package_id or message.get("content_package_digest") != content_package_digest:
			_send(peer_id, {"type": "admission_rejected", "reason": "content_package_mismatch"})
			return
		authority_gateway.redeem_admission(peer_id, message.get("ticket", ""))
		return
	if message.get("type") == "input":
		var result := combat.receive_input(peer_id, message)
		if result.get("accepted") != true:
			_send(peer_id, {"type": "input_rejected", "reason": result.reason})
		return
	if message.get("type") == "refresh_skill_access":
		_refresh_skill_access(peer_id)
		return
	if message.get("type") == "claim_mentor_offer":
		_claim_mentor_offer(peer_id, str(message.get("offer_id", "")), str(message.get("operation_id", "")))
		return
	if message.get("type") == "confirm_reset":
		_confirm_reset(peer_id, str(message.get("operation_id", "")))
		return
	if message.get("type") == "pickup_ground_drop":
		_pickup_ground_drop(peer_id, str(message.get("operation_id", "")))
		return
	if message.get("type") == "inspect_equipment":
		_inspect_equipment(peer_id)
		return
	if message.get("type") == "equip_equipment":
		_equip_equipment(peer_id, str(message.get("item_id", "")), str(message.get("operation_id", "")))
		return
	if message.get("type") == "purchase_service":
		_purchase_service(peer_id, str(message.get("service_id", "")), str(message.get("operation_id", "")))
		return
	if message.get("type") == "inspect_refinement":
		_inspect_refinement(peer_id, str(message.get("item_id", "")))
		return
	if message.get("type") == "refine_equipment":
		_refine_equipment(peer_id, str(message.get("item_id", "")), str(message.get("operation_id", "")), message.get("consent", false) == true)
		return
	if message.get("type") == "journey_action":
		if not combat.peer_character_ids.has(peer_id):
			_send(peer_id, {"type": "journey_rejected", "reason": "not_admitted"})
			return
		var character_id: String = combat.peer_character_ids[peer_id]
		var operation_id := str(message.get("operation_id", ""))
		if operation_id.is_empty():
			_send(peer_id, {"type": "journey_rejected", "reason": "operation_id_required"})
			return
		var action_name := str(message.get("action", ""))
		var receipt_key := "%s:%s:%s" % [character_id, action_name, operation_id]
		if journey_action_receipts.has(receipt_key):
			var prior: Dictionary = journey_action_receipts[receipt_key]
			_send(peer_id, prior)
			return
		var result: Dictionary
		match str(message.get("action", "")):
			"enter_hotspot":
				result = combat.enter_hotspot(character_id, str(message.get("hotspot_id", "")))
			"travel_route":
				result = combat.travel_route(character_id, str(message.get("route_id", "")))
			"return_to_hub":
				result = combat.return_to_hub(character_id)
			"use_potion":
				result = combat.use_potion(character_id, str(message.get("potion_id", "")))
			"buy_potion":
				result = combat.buy_potion(character_id, str(message.get("potion_id", "")))
			_:
				result = {"accepted": false, "reason": "journey_action_unavailable"}
		if result.get("accepted") == true:
			_queue_journey_checkpoint(character_id, combat.journey.durable_state(character_id))
			var update := {"type": "journey_updated", "journey_state": result.journey_state, "pack": result.get("pack", {})}
			journey_action_receipts[receipt_key] = update
			_send(peer_id, update)
		else:
			var rejection := {"type": "journey_rejected", "reason": result.get("reason", "journey_action_rejected")}
			journey_action_receipts[receipt_key] = rejection
			_send(peer_id, rejection)
		return

func _on_admission_redeemed(peer_id: int, result: Dictionary) -> void:
	if result.get("accepted") != true:
		_send(peer_id, {"type": "admission_rejected", "reason": result.get("reason", "ticket_invalid")})
		return
	var admitted := combat.admit(result, peer_id)
	if admitted.get("accepted") != true:
		_send(peer_id, {"type": "admission_rejected", "reason": admitted.reason})
		return
	journey_state_versions[result.character_id] = result.get("character_state_version", "")
	_send(peer_id, {"type": "admitted", "character_id": result.character_id, "authority_generation": authority_generation, "active_skill_ids": admitted.active_skill_ids, "learned_skill_ids": admitted.get("learned_skill_ids", []), "available_skill_ids": admitted.get("available_skill_ids", admitted.active_skill_ids), "skill_book_records": admitted.get("skill_book_records", []), "mentor_offers": result.get("mentor_offers", []), "equipment": admitted.get("equipment", {}), "journey_state": admitted.get("journey_state", {}), "character_state_version": result.get("character_state_version", ""), "server_tick": combat.tick})

func _on_authority_lost(reason: String) -> void:
	if not combat.authority_active:
		return
	combat.authority_active = false
	server_event.emit({"type": "authority_lost", "reason": reason})
	network_peer.close()

func _poll_authority_state() -> void:
	if instance_id.is_empty():
		return
	authority_poll_in_flight = true
	var result: Dictionary = await authority_gateway.poll_authority_state()
	authority_poll_in_flight = false
	if result.get("accepted") != true:
		_on_authority_lost(result.get("reason", "authority_stale"))
		return
	if result.get("lifecycle") != "Available" or result.get("content_package_id") != content_package_id or result.get("content_package_digest") != content_package_digest or int(result.get("authority_generation", -1)) != authority_generation:
		_on_authority_lost("content_cutover" if result.get("lifecycle") == "Draining" else "authority_stale")

func _record_skill_book_reward(event: Dictionary, reward: Dictionary, operation_id: String) -> void:
	var before: Dictionary = await authority_gateway.refresh_skill_access(event.character_id)
	if before.get("accepted") != true:
		if combat.authority_active and ["nakama_unavailable", "durable_receipt_unavailable"].has(str(before.get("reason", ""))):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				_record_skill_book_reward(event, reward, operation_id)
		return
	var result: Dictionary = await authority_gateway.record_skill_book(event.character_id, reward.skill_id, reward.skill_book_id, operation_id, before.get("character_state_version", ""))
	if result.get("accepted") != true:
		var reason := str(result.get("reason", ""))
		if combat.authority_active and ["character_state_changed", "nakama_unavailable", "durable_receipt_unavailable", "skill_book_conflict"].has(reason):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				_record_skill_book_reward(event, reward, operation_id)
		return
	var after: Dictionary = await authority_gateway.refresh_skill_access(event.character_id)
	if after.get("accepted") != true:
		if combat.authority_active and ["nakama_unavailable", "durable_receipt_unavailable"].has(str(after.get("reason", ""))):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				_record_skill_book_reward(event, reward, operation_id)
		return
	combat.update_skill_book_records(event.character_id, after.get("skill_book_records", []))
	journey_state_versions[event.character_id] = after.get("character_state_version", journey_state_versions.get(event.character_id, ""))
	for peer_id in combat.peer_character_ids:
		if combat.peer_character_ids[peer_id] == event.character_id:
			_send(peer_id, {"type": "skill_book_awarded", "skill_id": reward.skill_id, "skill_book_id": reward.skill_book_id, "character_state_version": after.get("character_state_version", "")})
			return

func _record_normal_skill_access_attempt(event: Dictionary, reward: Dictionary, operation_id: String) -> void:
	var before: Dictionary = await authority_gateway.refresh_skill_access(event.character_id)
	if before.get("accepted") != true:
		if combat.authority_active and ["nakama_unavailable", "durable_receipt_unavailable"].has(str(before.get("reason", ""))):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				_record_normal_skill_access_attempt(event, reward, operation_id)
		return
	var result: Dictionary = await authority_gateway.record_skill_access_attempt(event.character_id, reward.skill_id, reward.source_hotspot_id, "%s:attempt" % operation_id, before.get("character_state_version", ""))
	if result.get("accepted") != true:
		if combat.authority_active and ["character_state_changed", "nakama_unavailable", "durable_receipt_unavailable"].has(str(result.get("reason", ""))):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				_record_normal_skill_access_attempt(event, reward, operation_id)
		return
	var after: Dictionary = await authority_gateway.refresh_skill_access(event.character_id)
	if after.get("accepted") != true:
		if combat.authority_active and ["nakama_unavailable", "durable_receipt_unavailable"].has(str(after.get("reason", ""))):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				_record_normal_skill_access_attempt(event, reward, operation_id)
		return
	journey_state_versions[event.character_id] = after.get("character_state_version", journey_state_versions.get(event.character_id, ""))
	combat.update_skill_access(event.character_id, after.get("available_skill_ids", []), after.get("learned_skill_ids", []))
	combat.update_skill_book_records(event.character_id, after.get("skill_book_records", []))
	for peer_id in combat.peer_character_ids:
		if combat.peer_character_ids[peer_id] == event.character_id:
			_send(peer_id, {"type": "skill_access_updated", "learned_skill_ids": after.get("learned_skill_ids", []), "available_skill_ids": after.get("available_skill_ids", []), "skill_book_records": after.get("skill_book_records", []), "mentor_offers": after.get("mentor_offers", []), "character_state_version": after.get("character_state_version", "")})
			break
	if result.get("normal_drop_due") == true:
		_record_skill_book_reward(event, reward, operation_id)
	else:
		var pending_for_character: Array = pending_skill_reward_ids.get(event.character_id, [])
		pending_for_character.erase(reward.skill_id)
		pending_skill_reward_ids[event.character_id] = pending_for_character

func _claim_mentor_offer(peer_id: int, offer_id: String, operation_id: String) -> void:
	if not combat.peer_character_ids.has(peer_id) or offer_id.is_empty() or operation_id.is_empty():
		_send(peer_id, {"type": "mentor_offer_rejected", "reason": "mentor_offer_unavailable"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var before: Dictionary = await authority_gateway.refresh_skill_access(character_id)
	if before.get("accepted") != true:
		_send(peer_id, {"type": "mentor_offer_rejected", "reason": before.get("reason", "mentor_offer_unavailable")})
		return
	var result: Dictionary = await authority_gateway.claim_mentor_offer(character_id, offer_id, operation_id, before.get("character_state_version", ""))
	if result.get("accepted") != true:
		_send(peer_id, {"type": "mentor_offer_rejected", "reason": result.get("reason", "mentor_offer_unavailable")})
		return
	var after: Dictionary = await authority_gateway.refresh_skill_access(character_id)
	if after.get("accepted") != true:
		return
	combat.update_skill_access(character_id, after.get("available_skill_ids", []), after.get("learned_skill_ids", []))
	combat.update_skill_book_records(character_id, after.get("skill_book_records", []))
	journey_state_versions[character_id] = after.get("character_state_version", journey_state_versions.get(character_id, ""))
	_send(peer_id, {"type": "mentor_offer_claimed", "skill_id": result.get("skill_id", ""), "skill_book_id": result.get("skill_book_id", ""), "mentor_offers": after.get("mentor_offers", []), "skill_book_records": after.get("skill_book_records", []), "character_state_version": after.get("character_state_version", "")})

func _confirm_reset(peer_id: int, operation_id: String) -> void:
	if not combat.peer_character_ids.has(peer_id) or operation_id.is_empty():
		_send(peer_id, {"type": "reset_rejected", "reason": "reset_confirmation_required"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var eligibility := combat.reset_eligibility(character_id)
	if eligibility.get("accepted") != true:
		_send(peer_id, {"type": "reset_rejected", "reason": eligibility.get("reason", "reset_ineligible")})
		return
	var expected_version: String = journey_state_versions.get(character_id, "")
	if expected_version.is_empty():
		expected_version = await _refresh_character_version(character_id)
	if expected_version.is_empty():
		_send(peer_id, {"type": "reset_rejected", "reason": "nakama_unavailable"})
		return
	var result: Dictionary = await authority_gateway.reset_character(character_id, operation_id, expected_version)
	if result.get("accepted") != true:
		if combat.authority_active and ["character_state_changed", "nakama_unavailable", "durable_receipt_unavailable"].has(str(result.get("reason", ""))):
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active:
				journey_state_versions[character_id] = await _refresh_character_version(character_id)
				_confirm_reset(peer_id, operation_id)
			return
		_send(peer_id, {"type": "reset_rejected", "reason": result.get("reason", "reset_ineligible")})
		return
	var refreshed_version := await _refresh_character_version(character_id)
	if refreshed_version.is_empty():
		return
	journey_state_versions[character_id] = refreshed_version
	pending_journey_checkpoints.erase(character_id)
	var applied := combat.apply_durable_reset(character_id, result.get("journey_state", {}), int(result.get("reset_count", 0)), int(result.get("permanent_starting_attribute_points", 0)))
	if applied.get("accepted") != true:
		_send(peer_id, {"type": "reset_rejected", "reason": applied.get("reason", "reset_ineligible")})
		return
	_send(peer_id, {"type": "reset_confirmed", "journey_state": applied.journey_state, "reset_count": applied.reset_count, "permanent_starting_attribute_points": applied.permanent_starting_attribute_points, "character_state_version": refreshed_version})

func _queue_journey_checkpoint(character_id: String, journey_state: Dictionary) -> void:
	if authority_gateway == null or not authority_gateway.has_method("record_journey_checkpoint") or journey_state.is_empty():
		return
	pending_journey_checkpoints[character_id] = journey_state.duplicate(true)
	if not journey_checkpoint_in_flight.get(character_id, false):
		journey_checkpoint_in_flight[character_id] = true
		call_deferred("_flush_journey_checkpoint", character_id)

func _flush_journey_checkpoint(character_id: String) -> void:
	while pending_journey_checkpoints.has(character_id) and combat.authority_active:
		var state: Dictionary = pending_journey_checkpoints[character_id]
		var operation_id := "journey-checkpoint:%s:%s:%s:%s" % [instance_id, character_id, int(state.get("progression_epoch", 0)), int(state.get("progression_sequence", 0))]
		var result: Dictionary = await authority_gateway.record_journey_checkpoint(character_id, state, operation_id, journey_state_versions.get(character_id, ""))
		if result.get("accepted") != true:
			journey_checkpoint_in_flight.erase(character_id)
			if combat.authority_active and pending_journey_checkpoints.has(character_id):
				await get_tree().create_timer(1.0).timeout
				if combat.authority_active and pending_journey_checkpoints.has(character_id) and not journey_checkpoint_in_flight.get(character_id, false):
					journey_checkpoint_in_flight[character_id] = true
					call_deferred("_flush_journey_checkpoint", character_id)
			return
		if result.has("character_state_version"):
			journey_state_versions[character_id] = result.character_state_version
		if pending_journey_checkpoints.get(character_id, {}) == state:
			pending_journey_checkpoints.erase(character_id)
	journey_checkpoint_in_flight.erase(character_id)

func _refresh_skill_access(peer_id: int) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "skill_access_rejected", "reason": "not_admitted"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var result: Dictionary = await authority_gateway.refresh_skill_access(character_id)
	if result.get("accepted") != true:
		_send(peer_id, {"type": "skill_access_rejected", "reason": result.get("reason", "skill_access_unavailable")})
		return
	var pending_for_character: Array = pending_skill_reward_ids.get(character_id, [])
	for learned_skill_id in result.get("learned_skill_ids", []):
		pending_for_character.erase(learned_skill_id)
	pending_skill_reward_ids[character_id] = pending_for_character
	combat.update_skill_access(character_id, result.get("available_skill_ids", []), result.get("learned_skill_ids", []))
	combat.update_skill_book_records(character_id, result.get("skill_book_records", []))
	_send(peer_id, {"type": "skill_access_updated", "learned_skill_ids": result.get("learned_skill_ids", []), "available_skill_ids": result.get("available_skill_ids", []), "skill_book_records": result.get("skill_book_records", []), "mentor_offers": result.get("mentor_offers", []), "character_state_version": result.get("character_state_version", "")})

func _pickup_ground_drop(peer_id: int, operation_id: String) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "pickup_rejected", "reason": "not_admitted"})
		return
	if operation_id.is_empty():
		_send(peer_id, {"type": "pickup_rejected", "reason": "operation_id_required"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var receipt_key := "equipment:%s:%s" % [character_id, operation_id]
	if pickup_action_receipts.has(receipt_key):
		_send(peer_id, pickup_action_receipts[receipt_key])
		return
	if pending_pickup_operations.has(receipt_key):
		return
	var reserved := combat.reserve_nearest_ground_drop(character_id)
	if reserved.get("accepted") != true:
		_send(peer_id, {"type": "pickup_rejected", "reason": reserved.get("reason", "ground_drop_unavailable")})
		return
	pending_pickup_operations[receipt_key] = true
	_keep_ground_drop_reserved(character_id, reserved.drop.drop_id, receipt_key)
	_record_reserved_ground_drop_pickup(peer_id, character_id, reserved.drop, operation_id, receipt_key)

func _keep_ground_drop_reserved(character_id: String, drop_id: String, receipt_key: String) -> void:
	while pending_pickup_operations.has(receipt_key) and combat.authority_active:
		await get_tree().create_timer(1.0).timeout
		if pending_pickup_operations.has(receipt_key) and combat.authority_active:
			combat.renew_ground_drop_reservation(character_id, drop_id)

func _record_reserved_ground_drop_pickup(peer_id: int, character_id: String, drop: Dictionary, operation_id: String, receipt_key: String) -> void:
	var result: Dictionary = await authority_gateway.record_ground_drop_pickup(character_id, drop, combat.journey.durable_state(character_id), operation_id, journey_state_versions.get(character_id, ""))
	if result.get("accepted") != true:
		if str(result.get("reason", "")) in ["nakama_unavailable", "durable_receipt_unavailable"] and combat.authority_active:
			await get_tree().create_timer(1.0).timeout
			if combat.authority_active and combat.renew_ground_drop_reservation(character_id, drop.drop_id):
				_record_reserved_ground_drop_pickup(peer_id, character_id, drop, operation_id, receipt_key)
				return
		pending_pickup_operations.erase(receipt_key)
		combat.release_ground_drop_reservation(character_id, drop.drop_id)
		var rejection := {"type": "pickup_rejected", "reason": result.get("reason", "pickup_unavailable")}
		pickup_action_receipts[receipt_key] = rejection
		_send(peer_id, rejection)
		return
	if result.get("drop_id") != drop.drop_id:
		pending_pickup_operations.erase(receipt_key)
		combat.release_ground_drop_reservation(character_id, drop.drop_id)
		var mismatch := {"type": "pickup_rejected", "reason": "durable_receipt_mismatch"}
		pickup_action_receipts[receipt_key] = mismatch
		_send(peer_id, mismatch)
		return
	var applied := combat.apply_durable_pickup(character_id, drop.drop_id, result.get("journey_state", combat.journey.durable_state(character_id)), result.get("equipment_inventory", []), result.get("equipped_item_ids", {}), result.get("equipment_refinement_levels", {}))
	if applied.get("accepted") != true:
		pending_pickup_operations.erase(receipt_key)
		_send(peer_id, {"type": "pickup_rejected", "reason": applied.get("reason", "pickup_unavailable")})
		return
	pending_pickup_operations.erase(receipt_key)
	result.character_state_version = await _refresh_character_version(character_id)
	journey_state_versions[character_id] = result.get("character_state_version", journey_state_versions.get(character_id, ""))
	var collected := {"type": "pickup_collected", "drop": applied.drop, "journey_state": applied.journey_state, "equipment": applied.equipment, "character_state_version": journey_state_versions[character_id]}
	pickup_action_receipts[receipt_key] = collected
	_send(peer_id, collected)
	if str(drop.get("rarity", "")) == "Legendary":
		_broadcast({
			"type": "legendary_pickup_announced",
			"drop_id": drop.drop_id,
			"item_id": drop.get("item_id", ""),
			"display_name": drop.get("display_name", drop.get("item_id", "")),
			"affixes": drop.get("affixes", []),
			"visual_id": drop.get("visual_id", ""),
			"source_kind": drop.get("source_kind", ""),
			"recipient_character_id": character_id
		})

func _inspect_equipment(peer_id: int) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "equipment_rejected", "reason": "not_admitted"})
		return
	var result := combat.inspect_equipment(combat.peer_character_ids[peer_id])
	_send(peer_id, {"type": "equipment_inspected", "equipment": result.get("equipment", {})})

func _equip_equipment(peer_id: int, item_id: String, operation_id: String) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "equipment_rejected", "reason": "not_admitted"})
		return
	if operation_id.is_empty() or item_id.is_empty():
		_send(peer_id, {"type": "equipment_rejected", "reason": "equipment_request_invalid"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var receipt_key := "equipment:%s:%s" % [character_id, operation_id]
	if equipment_action_receipts.has(receipt_key):
		_send(peer_id, equipment_action_receipts[receipt_key])
		return
	var result: Dictionary = await authority_gateway.equip_equipment(character_id, item_id, operation_id, journey_state_versions.get(character_id, ""))
	if result.get("accepted") != true:
		var rejection := {"type": "equipment_rejected", "reason": result.get("reason", "equipment_unavailable")}
		equipment_action_receipts[receipt_key] = rejection
		_send(peer_id, rejection)
		return
	result.character_state_version = await _refresh_character_version(character_id)
	var updated := combat.update_equipment_state(character_id, result.get("equipment_inventory", []), result.get("equipped_item_ids", {}))
	if updated.get("accepted") != true:
		_send(peer_id, {"type": "equipment_rejected", "reason": updated.get("reason", "equipment_unavailable")})
		return
	journey_state_versions[character_id] = result.get("character_state_version", journey_state_versions.get(character_id, ""))
	var equipped := {"type": "equipment_equipped", "equipment": updated.equipment, "character_state_version": journey_state_versions[character_id]}
	equipment_action_receipts[receipt_key] = equipped
	_send(peer_id, equipped)

func _purchase_service(peer_id: int, service_id: String, operation_id: String) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "service_rejected", "reason": "not_admitted"})
		return
	if service_id.is_empty() or operation_id.is_empty():
		_send(peer_id, {"type": "service_rejected", "service_id": service_id, "reason": "service_request_invalid"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var receipt_key := "service:%s:%s" % [character_id, operation_id]
	if equipment_action_receipts.has(receipt_key):
		_send(peer_id, equipment_action_receipts[receipt_key])
		return
	var result: Dictionary = await authority_gateway.purchase_service(character_id, service_id, operation_id, journey_state_versions.get(character_id, ""))
	if result.get("accepted") != true:
		if combat.authority_active and ["character_state_changed", "nakama_unavailable", "durable_receipt_unavailable"].has(str(result.get("reason", ""))):
			if str(result.get("reason", "")) == "character_state_changed":
				journey_state_versions[character_id] = await _refresh_character_version(character_id)
			else:
				await get_tree().create_timer(1.0).timeout
			_purchase_service(peer_id, service_id, operation_id)
			return
		var rejection := {"type": "service_rejected", "service_id": service_id, "reason": result.get("reason", "service_unavailable")}
		equipment_action_receipts[receipt_key] = rejection
		_send(peer_id, rejection)
		return
	var applied := combat.apply_durable_service(character_id, result)
	if applied.get("accepted") != true:
		_send(peer_id, {"type": "service_rejected", "service_id": service_id, "reason": applied.get("reason", "service_unavailable")})
		return
	journey_state_versions[character_id] = await _refresh_character_version(character_id)
	var purchased := {"type": "service_purchased", "service_id": service_id, "journey_state": applied.journey_state, "equipment": applied.equipment, "character_state_version": journey_state_versions[character_id]}
	equipment_action_receipts[receipt_key] = purchased
	_send(peer_id, purchased)

func _inspect_refinement(peer_id: int, item_id: String) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "refinement_rejected", "reason": "not_admitted"})
		return
	var quote := combat.refinement_quote(combat.peer_character_ids[peer_id], item_id)
	_send(peer_id, {"type": "refinement_quote", "quote": quote})

func _refine_equipment(peer_id: int, item_id: String, operation_id: String, consent: bool) -> void:
	if not combat.peer_character_ids.has(peer_id):
		_send(peer_id, {"type": "refinement_rejected", "reason": "not_admitted"})
		return
	if item_id.is_empty() or operation_id.is_empty() or not consent:
		_send(peer_id, {"type": "refinement_rejected", "item_id": item_id, "reason": "refinement_consent_required"})
		return
	var character_id: String = combat.peer_character_ids[peer_id]
	var receipt_key := "refinement:%s:%s" % [character_id, operation_id]
	if equipment_action_receipts.has(receipt_key):
		_send(peer_id, equipment_action_receipts[receipt_key])
		return
	var quote := combat.refinement_quote(character_id, item_id)
	if quote.get("accepted") != true:
		var quote_rejection := {"type": "refinement_rejected", "item_id": item_id, "reason": quote.get("reason", "refinement_unavailable")}
		equipment_action_receipts[receipt_key] = quote_rejection
		_send(peer_id, quote_rejection)
		return
	var result: Dictionary = await authority_gateway.refine_equipment(character_id, item_id, operation_id, journey_state_versions.get(character_id, ""), consent, str(quote.get("npc_id", "")))
	if result.get("accepted") != true:
		if combat.authority_active and ["character_state_changed", "nakama_unavailable", "durable_receipt_unavailable"].has(str(result.get("reason", ""))):
			if str(result.get("reason", "")) == "character_state_changed":
				journey_state_versions[character_id] = await _refresh_character_version(character_id)
			else:
				await get_tree().create_timer(1.0).timeout
			_refine_equipment(peer_id, item_id, operation_id, consent)
			return
		var rejection := {"type": "refinement_rejected", "item_id": item_id, "reason": result.get("reason", "refinement_unavailable")}
		equipment_action_receipts[receipt_key] = rejection
		_send(peer_id, rejection)
		return
	var applied := combat.apply_durable_service(character_id, result)
	if applied.get("accepted") != true:
		_send(peer_id, {"type": "refinement_rejected", "item_id": item_id, "reason": applied.get("reason", "refinement_unavailable")})
		return
	journey_state_versions[character_id] = await _refresh_character_version(character_id)
	var resolved := {"type": "refinement_resolved", "item_id": item_id, "from_level": result.get("from_level", 0), "to_level": result.get("to_level", 0), "succeeded": result.get("succeeded", false), "destroyed": result.get("destroyed", false), "gold_spent": result.get("gold_spent", 0), "journey_state": applied.journey_state, "equipment": applied.equipment, "character_state_version": journey_state_versions[character_id]}
	equipment_action_receipts[receipt_key] = resolved
	_send(peer_id, resolved)

func _refresh_character_version(character_id: String) -> String:
	while combat.authority_active:
		var refreshed: Dictionary = await authority_gateway.refresh_character_state(character_id)
		if refreshed.get("accepted") == true:
			return str(refreshed.get("character_state_version", ""))
		if not ["nakama_unavailable", "durable_receipt_unavailable"].has(str(refreshed.get("reason", ""))):
			return ""
		await get_tree().create_timer(1.0).timeout
	return ""

func _broadcast_interest_snapshots() -> void:
	for peer_id in combat.peer_character_ids:
		_send(peer_id, {"type": "snapshot", "snapshot": combat.snapshot_for_peer(peer_id)}, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)

func _broadcast(message: Dictionary) -> void:
	for peer_id in combat.peer_character_ids:
		_send(peer_id, message)

func _send(peer_id: int, message: Dictionary, transfer_mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE) -> void:
	if network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	network_peer.set_target_peer(peer_id)
	network_peer.set_transfer_mode(transfer_mode)
	network_peer.put_packet(JSON.stringify(message).to_utf8_buffer())
	network_peer.set_target_peer(0)

func _configure_combat() -> Dictionary:
	var admission := ContentPackageLoader.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	if not admission.accepted:
		push_error("Map Host Content Package rejected: %s" % admission.reason)
		return {"accepted": false, "reason": "content_package_invalid"}
	var package: Dictionary = admission.authoritative.package
	content_package_id = package.package_id
	content_package_digest = admission.authoritative.digest
	var monster: Dictionary = package.definitions.monsters[0]
	combat.configure({
		"authority_generation": authority_generation,
		"instance_id": instance_id,
		"movement_speed": 240.0,
		"character_maximum_health": 100,
		"character_maximum_mana": 100,
		"monster_health": monster.maximum_health,
		"monster_damage": 10,
		"monster_attack_range": 48.0,
		"monster_attack_cooldown_ticks": AuthoritativeCombat.TICK_RATE,
		"pack_size": 10,
		"interest_radius": 400.0,
		"barrier_cap_ratio": package.definitions.maps[0].barrier_cap_ratio,
		"blocked_terrain_segments": package.definitions.maps[0].blocked_terrain_segments,
		"class_definitions": package.definitions.classes,
		"skill_definitions": package.definitions.skills,
		"trait_definitions": package.definitions.traits,
		"monster_definitions": package.definitions.monsters,
		"equipment_definitions": package.definitions.equipment,
		"journey_definitions": package.definitions.get("journey", {}),
		"economy_definitions": package.definitions.get("journey", {}).get("economy", {})
	})
	return {
		"accepted": true,
		"compatibility": package.compatibility_manifest,
		"package_id": package.package_id,
		"digest": admission.authoritative.digest,
		"class_catalog": _class_catalog(package),
		"equipment_catalog": package.definitions.equipment,
		"reset_config": package.definitions.journey.reset,
		"economy_config": package.definitions.journey.get("economy", {})
	}

func _class_catalog(package: Dictionary) -> Array:
	var catalog: Array = []
	for class_definition in package.definitions.classes:
		var build_path_ids: Array = []
		var build_paths: Array = []
		for build_path in class_definition.build_paths:
			build_path_ids.append(build_path.id)
			build_paths.append({"id": build_path.id, "allocated_energy": build_path.allocated_energy})
		var skill_energy_requirements := {}
		for skill_id in class_definition.active_skill_ids:
			for skill_definition in package.definitions.skills:
				if skill_definition.id == skill_id:
					skill_energy_requirements[skill_id] = skill_definition.energy_required
					break
		catalog.append({
			"class_id": class_definition.id,
			"display_name": class_definition.display_name,
			"build_path_ids": build_path_ids,
			"build_paths": build_paths,
			"base_energy": class_definition.base_energy,
			"active_skill_ids": class_definition.active_skill_ids,
			"shop_active_skill_id": class_definition.shop_active_skill_id,
			"dropped_active_skill_ids": class_definition.dropped_active_skill_ids,
			"skill_book_sources": class_definition.skill_book_sources,
			"skill_energy_requirements": skill_energy_requirements
		})
	return catalog

class_name NakamaMapAuthorityGateway
extends Node

signal admission_redeemed(peer_id: int, result: Dictionary)
signal authority_lost(reason: String)

var nakama_url := "http://127.0.0.1:7350"
var runtime_http_key := ""
var map_authority_key := ""
var authority_lease := ""
var instance_id := ""
var authority_generation := 0

func register_instance(instance: Dictionary) -> Dictionary:
	instance_id = instance.instance_id
	authority_generation = instance.authority_generation
	var request := instance.duplicate(true)
	request.action = "register_instance"
	var result := await _authority_rpc(request)
	if result.get("accepted") == true:
		authority_lease = result.authority_lease
	return result

func redeem_admission(peer_id: int, ticket: String) -> void:
	var result := await _authority_rpc({
		"action": "redeem_admission",
		"ticket": ticket,
		"redemption_operation_id": "map-admission-redemption:%s" % ticket.sha256_text(),
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})
	admission_redeemed.emit(peer_id, result)

func renew_authority_lease() -> void:
	var result := await _authority_rpc({
		"action": "renew_authority_lease",
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})
	if result.get("accepted") != true:
		authority_lost.emit(result.get("reason", "authority_stale"))

func poll_authority_state() -> Dictionary:
	return await _authority_rpc({
		"action": "poll_authority_state",
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func refresh_skill_access(character_id: String) -> Dictionary:
	return await _authority_rpc({
		"action": "refresh_skill_access",
		"character_id": character_id,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func refresh_character_state(character_id: String) -> Dictionary:
	return await _authority_rpc({
		"action": "refresh_character_state",
		"character_id": character_id,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func record_skill_book(character_id: String, skill_id: String, book_id: String, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "record_skill_book",
		"character_id": character_id,
		"skill_id": skill_id,
		"skill_book_id": book_id,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func record_skill_access_attempt(character_id: String, skill_id: String, source_hotspot_id: String, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "record_skill_access_attempt",
		"character_id": character_id,
		"skill_id": skill_id,
		"source_hotspot_id": source_hotspot_id,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func claim_mentor_offer(character_id: String, offer_id: String, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "claim_mentor_offer",
		"character_id": character_id,
		"offer_id": offer_id,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func reset_character(character_id: String, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "reset_character",
		"character_id": character_id,
		"confirmed": true,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func record_journey_checkpoint(character_id: String, journey_state: Dictionary, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "record_journey_checkpoint",
		"character_id": character_id,
		"journey_state": journey_state,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func record_ground_drop_pickup(character_id: String, drop: Dictionary, journey_state: Dictionary, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "record_ground_drop_pickup",
		"character_id": character_id,
		"drop": drop,
		"journey_state": journey_state,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func equip_equipment(character_id: String, item_id: String, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "equip_equipment",
		"character_id": character_id,
		"item_id": item_id,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func purchase_service(character_id: String, service_id: String, operation_id: String, expected_character_version: String) -> Dictionary:
	return await _authority_rpc({
		"action": "purchase_service",
		"character_id": character_id,
		"service_id": service_id,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func refine_equipment(character_id: String, item_id: String, operation_id: String, expected_character_version: String, consent: bool, npc_id := "") -> Dictionary:
	return await _authority_rpc({
		"action": "refine_equipment",
		"character_id": character_id,
		"item_id": item_id,
		"operation_id": operation_id,
		"expected_character_version": expected_character_version,
		"consent": consent,
		"npc_id": npc_id,
		"instance_id": instance_id,
		"authority_generation": authority_generation
	})

func _authority_rpc(command: Dictionary) -> Dictionary:
	if runtime_http_key.is_empty() or map_authority_key.is_empty():
		return {"accepted": false, "reason": "map_authority_unconfigured"}
	var request := HTTPRequest.new()
	add_child(request)
	var body := command.duplicate(true)
	body.map_authority_key = map_authority_key
	body.authority_lease = authority_lease
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Basic %s" % Marshalls.utf8_to_base64("%s:" % runtime_http_key)
	])
	var error := request.request("%s/v2/rpc/map_authority?unwrap" % nakama_url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if error != OK:
		request.queue_free()
		return {"accepted": false, "reason": "nakama_unavailable"}
	var completed: Array = await request.request_completed
	request.queue_free()
	if completed[0] != HTTPRequest.RESULT_SUCCESS or completed[1] != 200:
		return {"accepted": false, "reason": "nakama_unavailable"}
	var result = JSON.parse_string(completed[3].get_string_from_utf8())
	return result if result is Dictionary else {"accepted": false, "reason": "nakama_response_invalid"}

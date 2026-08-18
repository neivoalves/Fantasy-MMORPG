class_name FakeMapAuthorityGateway
extends "res://online/nakama_map_authority_gateway.gd"

var tickets := {}
var lifecycle := "Available"
var content_package_id := ""
var content_package_digest := ""
var pickup_results := {}
var equipment_results := {}

func redeem_admission(peer_id: int, ticket: String) -> void:
	admission_redeemed.emit(peer_id, tickets.get(ticket, {"accepted": false, "reason": "ticket_invalid"}))

func renew_authority_lease() -> void:
	return

func poll_authority_state() -> Dictionary:
	return {"accepted": true, "lifecycle": lifecycle, "authority_generation": authority_generation, "content_package_id": content_package_id, "content_package_digest": content_package_digest}

func refresh_skill_access(_character_id: String) -> Dictionary:
	return {"accepted": false, "reason": "skill_access_unavailable"}

func record_skill_access_attempt(_character_id: String, _skill_id: String, _source_hotspot_id: String, _operation_id: String, _expected_character_version: String) -> Dictionary:
	return {"accepted": true, "normal_drop_due": false, "mentor_offers": []}

func claim_mentor_offer(_character_id: String, _offer_id: String, _operation_id: String, _expected_character_version: String) -> Dictionary:
	return {"accepted": false, "reason": "mentor_offer_unavailable"}

func reset_character(_character_id: String, _operation_id: String, _expected_character_version: String) -> Dictionary:
	return {"accepted": false, "reason": "reset_ineligible"}

func refresh_character_state(_character_id: String) -> Dictionary:
	return {"accepted": true, "character_state_version": "refreshed-version"}

func record_ground_drop_pickup(_character_id: String, drop: Dictionary, journey_state: Dictionary, operation_id: String, _expected_character_version: String) -> Dictionary:
	if pickup_results.has(operation_id):
		return pickup_results[operation_id]
	var durable_journey_state := journey_state.duplicate(true)
	if drop.get("kind") == "gold":
		durable_journey_state.gold = int(durable_journey_state.get("gold", 0)) + int(drop.get("gold", 0))
	var equipment_inventory: Array = []
	if drop.get("kind") == "equipment":
		equipment_inventory.append(drop.get("item_id", ""))
	var result := {"accepted": true, "drop_id": drop.get("drop_id", ""), "journey_state": durable_journey_state, "equipment_inventory": equipment_inventory, "equipped_item_ids": {}, "character_state_version": "pickup-version"}
	pickup_results[operation_id] = result
	return result

func equip_equipment(_character_id: String, item_id: String, operation_id: String, _expected_character_version: String) -> Dictionary:
	return equipment_results.get(operation_id, {"accepted": true, "item_id": item_id, "equipment_inventory": [item_id], "equipped_item_ids": {"weapon": item_id}, "character_state_version": "equipment-version"})

func purchase_service(_character_id: String, service_id: String, _operation_id: String, _expected_character_version: String) -> Dictionary:
	return {"accepted": true, "service_id": service_id, "journey_state": {"character_id": _character_id, "level": 1, "experience": 0, "gold": 95, "current_map_id": "map.aurevia", "unlocked_map_ids": ["map.aurevia"], "unlocked_route_ids": [], "potion_inventory": {"potion.small": 3, "potion.medium": 1, "potion.large": 0}, "progression_epoch": 0, "progression_sequence": 0}, "equipment_inventory": ["item.mage.ember_wand"], "equipped_item_ids": {}, "equipment_refinement_levels": {}, "character_state_version": "service-version"}

func refine_equipment(_character_id: String, item_id: String, _operation_id: String, _expected_character_version: String, _consent: bool, _npc_id := "") -> Dictionary:
	return {"accepted": true, "item_id": item_id, "journey_state": {}, "equipment_inventory": [item_id], "equipped_item_ids": {}, "equipment_refinement_levels": {item_id: 11}, "from_level": 10, "to_level": 11, "succeeded": true, "destroyed": false, "gold_spent": 100, "character_state_version": "refinement-version"}

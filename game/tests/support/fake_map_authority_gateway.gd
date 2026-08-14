class_name FakeMapAuthorityGateway
extends "res://online/nakama_map_authority_gateway.gd"

var tickets := {}
var lifecycle := "Available"
var content_package_id := ""
var content_package_digest := ""

func redeem_admission(peer_id: int, ticket: String) -> void:
	admission_redeemed.emit(peer_id, tickets.get(ticket, {"accepted": false, "reason": "ticket_invalid"}))

func renew_authority_lease() -> void:
	return

func poll_authority_state() -> Dictionary:
	return {"accepted": true, "lifecycle": lifecycle, "authority_generation": authority_generation, "content_package_id": content_package_id, "content_package_digest": content_package_digest}

func refresh_skill_access(_character_id: String) -> Dictionary:
	return {"accepted": false, "reason": "skill_access_unavailable"}

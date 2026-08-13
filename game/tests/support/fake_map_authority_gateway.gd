class_name FakeMapAuthorityGateway
extends "res://online/nakama_map_authority_gateway.gd"

var tickets := {}

func redeem_admission(peer_id: int, ticket: String) -> void:
	admission_redeemed.emit(peer_id, tickets.get(ticket, {"accepted": false, "reason": "ticket_invalid"}))

func renew_authority_lease() -> void:
	return

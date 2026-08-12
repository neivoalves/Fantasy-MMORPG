class_name OnboardingClient
extends RefCounted

var adapter

func _init(nakama_adapter) -> void:
	adapter = nakama_adapter

func complete_neutral_age_screen(birth_date: String) -> Dictionary:
	return adapter.complete_neutral_age_screen(birth_date)

func evaluate_account_territory(declared_territory: String, coarse_location_territory: String) -> Dictionary:
	return adapter.evaluate_account_territory(declared_territory, coarse_location_territory)

func begin_game_account_registration(age_evidence: Dictionary, territory_evidence: Dictionary, email: String, password: String) -> Dictionary:
	var result = adapter.begin_game_account_registration(age_evidence, territory_evidence, email, password)
	if result.accepted:
		result.erase("verification_token")
	return result

func verify_email(registration_id: String, verification_token: String) -> Dictionary:
	return adapter.verify_email(registration_id, verification_token)

func create_character(account_id: String, character_name: String, character_class: String) -> Dictionary:
	return adapter.create_character(account_id, character_name, character_class)

func select_character(account_id: String, character_id: String) -> Dictionary:
	return adapter.select_character(account_id, character_id)

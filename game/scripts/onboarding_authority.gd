class_name InMemoryNakamaOnboardingAdapter
extends RefCounted

const ADULT_AGE := 18
const INITIAL_TERRITORY_ALLOWLIST := ["DE"]
const PLAYABLE_CLASSES := ["Warrior", "Mage", "Cleric"]
const RESERVED_CHARACTER_NAMES := ["admin", "gm", "moderator", "support"]
const PROHIBITED_CHARACTER_NAME_TERMS := ["hateword"]

var assessed_on: String
var next_account_number := 1
var next_receipt_number := 1
var pending_registrations_by_id := {}
var pending_registration_ids_by_email := {}
var game_accounts_by_id := {}
var age_eligibility_receipts := {}
var account_territory_receipts := {}
var character_ids_by_normalized_name := {}
var characters_by_id := {}

func _init(assessment_date: String) -> void:
	assessed_on = assessment_date

func complete_neutral_age_screen(birth_date: String) -> Dictionary:
	var date = _parse_iso_date(birth_date)
	if date.is_empty():
		return _rejected("birth_date_invalid")
	var eligible := _age_on(date, _parse_iso_date(assessed_on)) >= ADULT_AGE
	var evidence := {"eligible": eligible, "assessed_on": assessed_on, "receipt_id": _new_receipt_id("age")}
	if not eligible:
		return _rejected("age_ineligible")
	age_eligibility_receipts[evidence.receipt_id] = evidence.duplicate(true)
	return {"accepted": true, "age_eligibility_evidence": evidence}

func evaluate_account_territory(declared_territory: String, coarse_location_territory: String) -> Dictionary:
	var normalized_declared := declared_territory.strip_edges().to_upper()
	var normalized_location := coarse_location_territory.strip_edges().to_upper()
	if normalized_declared not in INITIAL_TERRITORY_ALLOWLIST:
		return _rejected("territory_unavailable")
	if normalized_location != normalized_declared:
		return _rejected("territory_inconsistent")
	var evidence := {"receipt_id": _new_receipt_id("territory")}
	account_territory_receipts[evidence.receipt_id] = {"country": normalized_declared}
	return {"accepted": true, "account_territory_evidence": evidence}

func begin_game_account_registration(age_eligibility_evidence: Dictionary, account_territory_evidence: Dictionary, email: String, password: String) -> Dictionary:
	var stored_age_evidence = age_eligibility_receipts.get(age_eligibility_evidence.get("receipt_id"))
	var stored_territory = account_territory_receipts.get(account_territory_evidence.get("receipt_id"))
	if stored_age_evidence == null or stored_age_evidence.eligible != true:
		return _rejected("age_ineligible")
	if stored_territory == null or stored_territory.country not in INITIAL_TERRITORY_ALLOWLIST:
		return _rejected("territory_unavailable")
	var normalized_email := email.strip_edges().to_lower()
	if not _is_valid_email(normalized_email):
		return _rejected("email_invalid")
	if pending_registration_ids_by_email.has(normalized_email):
		return _rejected("email_unavailable")
	if password.length() < 12:
		return _rejected("password_invalid")
	var registration_id := "registration.%06d" % next_account_number
	next_account_number += 1
	var verification_token := _digest("verify:%s:%s" % [registration_id, normalized_email]).left(24)
	pending_registrations_by_id[registration_id] = {
		"email": normalized_email,
		"password_verifier": _digest("password:%s:%s" % [normalized_email, password]),
		"email_verified": false,
		"verification_token": verification_token,
		"age_eligibility_evidence": stored_age_evidence.duplicate(true),
		"account_territory": stored_territory.duplicate(true)
	}
	pending_registration_ids_by_email[normalized_email] = registration_id
	age_eligibility_receipts.erase(age_eligibility_evidence.receipt_id)
	account_territory_receipts.erase(account_territory_evidence.receipt_id)
	return {"accepted": true, "registration_id": registration_id, "verification_token": verification_token}

func deliver_verification_token_for_test(registration_id: String) -> String:
	var registration = pending_registrations_by_id.get(registration_id)
	return "" if registration == null else registration.verification_token

func verify_email(registration_id: String, verification_token: String) -> Dictionary:
	var registration = pending_registrations_by_id.get(registration_id)
	if registration == null or registration.verification_token != verification_token:
		return _rejected("verification_invalid")
	var account_id := "account.%06d" % (game_accounts_by_id.size() + 1)
	registration.erase("verification_token")
	registration["character_ids"] = []
	game_accounts_by_id[account_id] = registration
	pending_registrations_by_id.erase(registration_id)
	return {"accepted": true, "account_id": account_id}

func create_character(account_id: String, character_name: String, character_class: String) -> Dictionary:
	var account = game_accounts_by_id.get(account_id)
	if account == null:
		if pending_registrations_by_id.has(account_id):
			return _rejected("email_unverified")
		return _rejected("account_unavailable")
	if character_class not in PLAYABLE_CLASSES:
		return _rejected("class_unavailable")
	var normalized_name := _normalize_character_name(character_name)
	if normalized_name.is_empty():
		return _rejected("character_name_invalid")
	if normalized_name in RESERVED_CHARACTER_NAMES:
		return _rejected("character_name_reserved")
	for term in PROHIBITED_CHARACTER_NAME_TERMS:
		if normalized_name.contains(term):
			return _rejected("character_name_prohibited")
	if character_ids_by_normalized_name.has(normalized_name):
		return _rejected("character_name_unavailable")
	var character_id := "character.%06d" % (character_ids_by_normalized_name.size() + 1)
	character_ids_by_normalized_name[normalized_name] = character_id
	var character := {"character_id": character_id, "account_id": account_id, "character_name": character_name.strip_edges(), "character_class": character_class}
	characters_by_id[character_id] = character
	account.character_ids.append(character_id)
	return {"accepted": true, "character_id": character_id, "character_name": character.character_name, "character_class": character.character_class}

func select_character(account_id: String, character_id: String) -> Dictionary:
	var account = game_accounts_by_id.get(account_id)
	var character = characters_by_id.get(character_id)
	if account == null or character == null or not account.character_ids.has(character_id):
		return _rejected("character_unavailable")
	return {"accepted": true, "character": character.duplicate(true)}

func _new_receipt_id(kind: String) -> String:
	var receipt_id := _digest("%s:%d:%s" % [kind, next_receipt_number, assessed_on]).left(24)
	next_receipt_number += 1
	return receipt_id

func _parse_iso_date(value: String) -> Dictionary:
	var parts := value.split("-")
	if parts.size() != 3:
		return {}
	for part in parts:
		if not part.is_valid_int():
			return {}
	var date := {"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2])}
	if date.year < 1900 or date.month < 1 or date.month > 12 or date.day < 1 or date.day > 31:
		return {}
	return date

func _age_on(birth_date: Dictionary, reference_date: Dictionary) -> int:
	var age: int = reference_date.year - birth_date.year
	if reference_date.month < birth_date.month or (reference_date.month == birth_date.month and reference_date.day < birth_date.day):
		age -= 1
	return age

func _normalize_character_name(character_name: String) -> String:
	var whitespace := RegEx.new()
	whitespace.compile("\\s+")
	return whitespace.sub(character_name.strip_edges().to_lower(), " ", true)

func _is_valid_email(email: String) -> bool:
	var email_pattern := RegEx.new()
	email_pattern.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")
	return email_pattern.search(email) != null

func _digest(value: String) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(value.to_utf8_buffer())
	return hashing.finish().hex_encode()

func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}

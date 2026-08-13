extends SceneTree

const InMemoryNakamaOnboardingAdapter = preload("res://tests/support/in_memory_nakama_onboarding.gd")

var failures := 0

func _init() -> void:
	_test_eligible_german_resident_can_verify_and_create_a_character()
	_test_neutral_age_screen_retains_only_age_eligibility_evidence()
	_test_rejects_ineligible_age()
	_test_rejects_unavailable_account_territory()
	_test_rejects_unverified_account_character_creation()
	_test_rejects_duplicate_normalized_character_name()
	_test_rejects_reserved_and_prohibited_character_names()
	quit(1 if failures > 0 else 0)

func _test_eligible_german_resident_can_verify_and_create_a_character() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var age_screen = authority.complete_neutral_age_screen("1990-04-10")
	_expect(age_screen.accepted, "an eligible adult German resident passes the Neutral Age Screen")
	var territory = authority.evaluate_account_territory("DE", "DE")
	var registration = authority.begin_game_account_registration(age_screen.age_eligibility_evidence, territory.account_territory_evidence, "mage@example.de", "not-a-real-password")
	_expect(registration.accepted, "an eligible resident can begin first-party Game Account verification")
	var verification = authority.verify_email(registration.registration_id, registration.verification_token)
	_expect(verification.accepted, "the first-party email verification completes")
	var character = authority.create_character(verification.account_id, "Aurelia", "Mage")
	_expect(character.accepted, "a verified Game Account can create a Mage with a unique Character Name")
	var selection = authority.select_character(verification.account_id, character.character_id)
	_expect(selection.accepted and selection.character.character_class == "Mage", "the owning Game Account can select its character")

func _test_neutral_age_screen_retains_only_age_eligibility_evidence() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var result = authority.complete_neutral_age_screen("1990-04-10")
	_expect(result.age_eligibility_evidence.has("eligible"), "Age Eligibility evidence records the eligibility result")
	_expect(not result.age_eligibility_evidence.has("birth_date"), "Neutral Age Screen evidence does not retain the birth date")
	_expect(not result.age_eligibility_evidence.has("declared_territory"), "Age Eligibility evidence does not retain Account Territory data")

func _test_rejects_ineligible_age() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var result = authority.complete_neutral_age_screen("2010-08-13")
	_expect(not result.accepted and result.reason == "age_ineligible", "a person under 18 cannot continue from the Neutral Age Screen")

func _test_rejects_unavailable_account_territory() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var result = authority.evaluate_account_territory("FR", "FR")
	_expect(not result.accepted and result.reason == "territory_unavailable", "an unavailable Account Territory is rejected")

func _test_rejects_unverified_account_character_creation() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var age_screen = authority.complete_neutral_age_screen("1990-04-10")
	var territory = authority.evaluate_account_territory("DE", "DE")
	var registration = authority.begin_game_account_registration(age_screen.age_eligibility_evidence, territory.account_territory_evidence, "warrior@example.de", "not-a-real-password")
	var character = authority.create_character(registration.registration_id, "Valen", "Warrior")
	_expect(not character.accepted and character.reason == "email_unverified", "an unverified registration cannot create a character")

func _test_rejects_duplicate_normalized_character_name() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var first_account_id = _verified_account(authority, "first@example.de")
	var second_account_id = _verified_account(authority, "second@example.de")
	var first = authority.create_character(first_account_id, "Aurelia", "Mage")
	var second = authority.create_character(second_account_id, "  AURELIA  ", "Cleric")
	_expect(first.accepted, "the first normalized Character Name is accepted")
	_expect(not second.accepted and second.reason == "character_name_unavailable", "a duplicate normalized Character Name is rejected globally")

func _test_rejects_reserved_and_prohibited_character_names() -> void:
	var authority = InMemoryNakamaOnboardingAdapter.new("2026-08-12")
	var first_account_id = _verified_account(authority, "first@example.de")
	var second_account_id = _verified_account(authority, "second@example.de")
	var reserved = authority.create_character(first_account_id, "Admin", "Warrior")
	var prohibited = authority.create_character(second_account_id, "Hateword", "Cleric")
	_expect(not reserved.accepted and reserved.reason == "character_name_reserved", "reserved Character Names are rejected")
	_expect(not prohibited.accepted and prohibited.reason == "character_name_prohibited", "prohibited-language Character Names are rejected")

func _verified_account(authority, email: String) -> String:
	var age_screen = authority.complete_neutral_age_screen("1990-04-10")
	var territory = authority.evaluate_account_territory("DE", "DE")
	var registration = authority.begin_game_account_registration(age_screen.age_eligibility_evidence, territory.account_territory_evidence, email, "not-a-real-password")
	var verification = authority.verify_email(registration.registration_id, registration.verification_token)
	return verification.account_id

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Onboarding test failed: %s" % message)

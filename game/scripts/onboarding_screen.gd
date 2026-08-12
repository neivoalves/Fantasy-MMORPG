class_name OnboardingScreen
extends CanvasLayer

signal character_selected(account_id: String, character_id: String)

const OnboardingAdapterScript = preload("res://scripts/onboarding_authority.gd")
const OnboardingClientScript = preload("res://scripts/onboarding_client.gd")

var client
var age_evidence: Dictionary
var territory_evidence: Dictionary
var registration_id := ""
var account_id := ""
var status_label: Label
var birth_date_input: LineEdit
var territory_input: LineEdit
var email_input: LineEdit
var password_input: LineEdit
var verification_token_input: LineEdit
var character_name_input: LineEdit
var class_picker: OptionButton
var action_button: Button
var step := 0

func _ready() -> void:
	var nakama_adapter = OnboardingAdapterScript.new(Time.get_date_string_from_system())
	client = OnboardingClientScript.new(nakama_adapter)
	var panel := ColorRect.new()
	panel.color = Color("102017")
	panel.position = Vector2(220, 110)
	panel.size = Vector2(840, 500)
	add_child(panel)
	var title := Label.new()
	title.position = Vector2(42, 32)
	title.add_theme_font_size_override("font_size", 30)
	title.text = "Create your Game Account"
	panel.add_child(title)
	status_label = Label.new()
	status_label.position = Vector2(42, 82)
	status_label.size = Vector2(750, 54)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status_label)
	birth_date_input = _field(panel, "Birth date (YYYY-MM-DD)", "YYYY-MM-DD", 150)
	territory_input = _field(panel, "Account Territory", "DE", 205)
	email_input = _field(panel, "Email", "", 260)
	password_input = _field(panel, "Password (12 characters minimum)", "", 315)
	password_input.secret = true
	verification_token_input = _field(panel, "Verification token from email", "", 315)
	character_name_input = _field(panel, "Character Name", "", 370)
	class_picker = OptionButton.new()
	class_picker.position = Vector2(430, 370)
	class_picker.size = Vector2(310, 34)
	for character_class in ["Warrior", "Mage", "Cleric"]:
		class_picker.add_item(character_class)
	panel.add_child(class_picker)
	action_button = Button.new()
	action_button.position = Vector2(42, 435)
	action_button.size = Vector2(310, 42)
	action_button.pressed.connect(_advance)
	panel.add_child(action_button)
	_refresh()

func _field(parent: Control, label_text: String, placeholder: String, y: float) -> LineEdit:
	var label := Label.new()
	label.position = Vector2(42, y)
	label.text = label_text
	parent.add_child(label)
	var field := LineEdit.new()
	field.position = Vector2(230, y - 4)
	field.size = Vector2(510, 34)
	field.placeholder_text = placeholder
	parent.add_child(field)
	return field

func _advance() -> void:
	match step:
		0:
			var age_result = client.complete_neutral_age_screen(birth_date_input.text)
			var territory_result = client.evaluate_account_territory(territory_input.text, _coarse_location_territory())
			if not age_result.accepted:
				_show_rejection(age_result.reason)
				return
			if not territory_result.accepted:
				_show_rejection(territory_result.reason)
				return
			age_evidence = age_result.age_eligibility_evidence
			territory_evidence = territory_result.account_territory_evidence
			step = 1
		1:
			var registration = client.begin_game_account_registration(age_evidence, territory_evidence, email_input.text, password_input.text)
			if not registration.accepted:
				_show_rejection(registration.reason)
				return
			registration_id = registration.registration_id
			# The first-party email link provides verification_token outside this game client.
			step = 2
		2:
			var verification = client.verify_email(registration_id, verification_token_input.text)
			if not verification.accepted:
				_show_rejection(verification.reason)
				return
			account_id = verification.account_id
			birth_date_input.text = ""
			password_input.text = ""
			step = 3
		3:
			var character = client.create_character(account_id, character_name_input.text, class_picker.get_item_text(class_picker.selected))
			if not character.accepted:
				_show_rejection(character.reason)
				return
			var selection = client.select_character(account_id, character.character_id)
			if not selection.accepted:
				_show_rejection(selection.reason)
				return
			character_selected.emit(account_id, character.character_id)
			queue_free()
	_refresh()

func _refresh() -> void:
	birth_date_input.visible = step == 0
	territory_input.visible = step == 0
	email_input.visible = step == 1
	password_input.visible = step == 1
	verification_token_input.visible = step == 2
	character_name_input.visible = step == 3
	class_picker.visible = step == 3
	match step:
		0:
			status_label.text = "Declare your birth date neutrally. Only Age Eligibility evidence is retained. Germany is the initial Account Territory."
			action_button.text = "Continue"
		1:
			status_label.text = "Use a first-party email and password. We will send a verification link."
			action_button.text = "Send verification email"
		2:
			status_label.text = "Verification email sent. Open its first-party link, then paste the verification token."
			action_button.text = "Verify email"
		3:
			status_label.text = "Create and select your Warrior, Mage, or Cleric. Character Names are globally unique."
			action_button.text = "Create and start"

func _show_rejection(reason: String) -> void:
	status_label.text = "Cannot continue: %s" % reason.replace("_", " ")

func _coarse_location_territory() -> String:
	# Platform-provided coarse location signal belongs to the hosting boundary, not to player input.
	return OS.get_environment("FANTASY_COARSE_TERRITORY").to_upper()

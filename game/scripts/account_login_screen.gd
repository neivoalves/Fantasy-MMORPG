class_name AccountLoginScreen
extends CanvasLayer

signal character_selected(account_id: String, character_id: String, session_token: String)

const NakamaGameClientScript = preload("res://scripts/nakama_game_client.gd")
const DEFAULT_ACCOUNT_PORTAL_URL := "http://127.0.0.1:8787"

var client: NakamaGameClient
var class_definitions: Array = []
var character_ids := []
var status_label: Label
var email_input: LineEdit
var password_input: LineEdit
var character_name_input: LineEdit
var class_picker: OptionButton
var build_picker: OptionButton
var character_picker: OptionButton
var sign_in_button: Button
var portal_button: Button
var create_button: Button
var select_button: Button
var account_portal_url := ""

func _ready() -> void:
	account_portal_url = OS.get_environment("FANTASY_ACCOUNT_PORTAL_URL")
	if account_portal_url.is_empty():
		account_portal_url = DEFAULT_ACCOUNT_PORTAL_URL
	client = NakamaGameClientScript.new()
	client.authentication_received.connect(_on_authentication_received)
	client.character_response_received.connect(_on_character_response)
	add_child(client)
	var panel := ColorRect.new()
	panel.color = Color("102017")
	panel.position = Vector2(220, 110)
	panel.size = Vector2(840, 500)
	add_child(panel)
	var title := Label.new()
	title.position = Vector2(42, 32)
	title.add_theme_font_size_override("font_size", 30)
	title.text = "Sign in to your Game Account"
	panel.add_child(title)
	status_label = Label.new()
	status_label.position = Vector2(42, 82)
	status_label.size = Vector2(750, 54)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status_label)
	email_input = _field(panel, "Email", "", 150)
	password_input = _field(panel, "Password", "", 205)
	password_input.secret = true
	character_name_input = _field(panel, "New Character Name", "", 285)
	class_picker = OptionButton.new()
	class_picker.position = Vector2(430, 285)
	class_picker.size = Vector2(310, 34)
	class_picker.item_selected.connect(_refresh_build_paths)
	panel.add_child(class_picker)
	build_picker = OptionButton.new()
	build_picker.position = Vector2(430, 328)
	build_picker.size = Vector2(310, 34)
	panel.add_child(build_picker)
	_populate_class_picker()
	character_picker = OptionButton.new()
	character_picker.position = Vector2(230, 350)
	character_picker.size = Vector2(510, 34)
	panel.add_child(character_picker)
	portal_button = _button(panel, "Create account", Vector2(42, 385), _open_account_portal)
	sign_in_button = _button(panel, "Sign in", Vector2(42, 435), _sign_in)
	create_button = _button(panel, "Create character", Vector2(370, 435), _create_character)
	select_button = _button(panel, "Select character", Vector2(700, 435), _select_character)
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

func _button(parent: Control, text: String, position: Vector2, handler: Callable) -> Button:
	var button := Button.new()
	button.position = position
	button.size = Vector2(260, 42)
	button.text = text
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func _sign_in() -> void:
	_set_busy(true)
	client.authenticate_email(email_input.text, password_input.text)

func _open_account_portal() -> void:
	var error := OS.shell_open(account_portal_url)
	if error == OK:
		status_label.text = "Create and verify your Game Account in the Account Portal, then return here to sign in."
	else:
		status_label.text = "Open the Account Portal manually: %s" % account_portal_url

func _create_character() -> void:
	_set_busy(true)
	client.request_characters("create_character", {"character_name": character_name_input.text, "character_class": class_picker.get_item_text(class_picker.selected), "build_path": build_picker.get_item_metadata(build_picker.selected)})

func _refresh_build_paths(index: int) -> void:
	build_picker.clear()
	var class_definition: Dictionary = class_definitions[index]
	for build_path in class_definition.build_paths:
		build_picker.add_item(build_path.display_name)
		build_picker.set_item_metadata(build_picker.item_count - 1, build_path.id)

func _populate_class_picker() -> void:
	if class_definitions.is_empty():
		push_error("Account Login requires the active Content Package class catalog.")
		return
	for class_definition in class_definitions:
		class_picker.add_item(class_definition.display_name)
	_refresh_build_paths(0)

func _select_character() -> void:
	if character_picker.selected < 0 or character_picker.selected >= character_ids.size():
		_show_rejection("character_unavailable")
		return
	_set_busy(true)
	client.request_characters("select_character", {"character_id": character_ids[character_picker.selected]})

func _on_authentication_received(response: Dictionary) -> void:
	_set_busy(false)
	if response.get("accepted") != true:
		_show_rejection(response.get("reason", "authentication_invalid"))
		return
	password_input.text = ""
	status_label.text = "Signed in. Create a Warrior, Mage, or Cleric, or select an existing Character."
	client.request_characters("list_characters")

func _on_character_response(action: String, response: Dictionary) -> void:
	_set_busy(false)
	if response.get("accepted") != true:
		_show_rejection(response.get("reason", "character_unavailable"))
		return
	match action:
		"list_characters":
			_load_character_picker(response.characters)
		"create_character":
			character_name_input.text = ""
			_load_character_picker([response])
			_select_character()
		"select_character":
			character_selected.emit(response.character.account_id, response.character.character_id, client.session_token)
			queue_free()

func _load_character_picker(characters: Array) -> void:
	character_picker.clear()
	character_ids.clear()
	for character in characters:
		character_ids.append(character.character_id)
		character_picker.add_item("%s · %s" % [character.character_name, character.character_class])
	_refresh()

func _set_busy(is_busy: bool) -> void:
	sign_in_button.disabled = is_busy
	portal_button.disabled = is_busy
	create_button.disabled = is_busy
	select_button.disabled = is_busy

func _refresh() -> void:
	var signed_in := not client.session_token.is_empty()
	email_input.visible = not signed_in
	password_input.visible = not signed_in
	sign_in_button.visible = not signed_in
	portal_button.visible = not signed_in
	character_name_input.visible = signed_in
	class_picker.visible = signed_in
	build_picker.visible = signed_in
	character_picker.visible = signed_in
	create_button.visible = signed_in
	select_button.visible = signed_in and character_ids.size() > 0
	if not signed_in:
		status_label.text = "Create and verify a Game Account, then sign in. Use the Create account button (%s)." % account_portal_url

func _show_rejection(reason: String) -> void:
	status_label.text = "Cannot continue: %s" % reason.replace("_", " ")

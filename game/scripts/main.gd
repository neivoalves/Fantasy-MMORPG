extends Node2D

const ContentPackageLoader := preload("res://scripts/content_package.gd")
const AccountLoginScreenScene := preload("res://scripts/account_login_screen.gd")
const NakamaGameClientScene := preload("res://scripts/nakama_game_client.gd")
const OnlineMapClientScene := preload("res://online/online_map_client.gd")
const CONTENT_PACKAGE_PATH := "res://content/packages/phase_0_combat.json"
const RUNTIME_SIMULATION_COMPATIBILITY := "phase_0.combat.v1"

@onready var hud = $Hud

var active_package: Dictionary
var active_content_digest := ""
var active_map: Dictionary
var map_admission_client: NakamaGameClient
var online_map_client: OnlineMapClient
var map_admitted := false
var admitted_character_id := ""
var selected_active_skill_index := -1

func _ready() -> void:
	var admission = ContentPackageLoader.admit_from_file(CONTENT_PACKAGE_PATH, RUNTIME_SIMULATION_COMPATIBILITY)
	if not admission.accepted:
		push_error("Map admission rejected: %s" % admission.reason)
		get_tree().quit(1)
		return
	active_package = admission.authoritative.package
	active_content_digest = admission.authoritative.digest
	active_map = active_package.definitions.maps[0]
	hud.show_status("Sign in to enter %s." % admission.display.package_id)
	var account_login_screen = AccountLoginScreenScene.new()
	account_login_screen.class_definitions = active_package.definitions.classes
	account_login_screen.character_selected.connect(_on_character_selected)
	add_child(account_login_screen)

func _on_character_selected(_account_id: String, character_id: String, session_token: String) -> void:
	admitted_character_id = character_id
	map_admission_client = NakamaGameClientScene.new()
	map_admission_client.session_token = session_token
	map_admission_client.map_admission_response_received.connect(_on_map_admission_response)
	add_child(map_admission_client)
	map_admission_client.request_map_admission("request_admission", _admission_request())
	hud.show_status("Requesting Map Admission for %s." % active_map.display_name)

func _on_map_admission_response(action: String, response: Dictionary) -> void:
	if response.get("accepted") != true:
		hud.show_status("Map Admission unavailable: %s." % response.get("reason", "unknown"))
		return
	if action == "request_admission":
		hud.show_status("Map Admission Ticket issued for %s. Connecting to the assigned Map Instance." % active_map.display_name)
		_connect_to_map_instance(response)
		return
	if action == "request_reattachment_or_recovery":
		hud.show_status("%s admission issued for %s." % [response.get("admission_kind", "Recovery").capitalize(), active_map.display_name])
		_connect_to_map_instance(response)

func _connect_to_map_instance(response: Dictionary) -> void:
	if not response.has("gameplay_endpoint"):
		hud.show_status("Map Admission unavailable: gameplay endpoint missing.")
		return
	if response.get("content_package_id") != active_package.package_id or response.get("content_package_digest") != active_content_digest:
		hud.show_status("Map Admission unavailable: active Content Package mismatch.")
		return
	if is_instance_valid(online_map_client):
		online_map_client.queue_free()
	online_map_client = OnlineMapClientScene.new()
	online_map_client.admitted.connect(_on_map_admitted)
	online_map_client.admission_rejected.connect(func(reason): hud.show_status("Map Admission rejected: %s." % reason))
	online_map_client.input_rejected.connect(func(reason): hud.show_status("Action rejected: %s." % reason))
	add_child(online_map_client)
	if online_map_client.connect_to_map(response.gameplay_endpoint, response.ticket, active_package.package_id, active_content_digest) != OK:
		hud.show_status("Map Admission unavailable: gameplay transport unreachable.")

func _on_map_admitted(_character_id: String) -> void:
	map_admitted = true
	hud.show_status("Character admitted to %s. Left click: Basic Attack. Keys 1–5 select Active Skills; right click casts the selected skill." % active_map.display_name)

func _process(_delta: float) -> void:
	if map_admitted and is_instance_valid(online_map_client):
		online_map_client.set_movement_input(Input.get_vector("move_left", "move_right", "move_up", "move_down"))

func _unhandled_input(event: InputEvent) -> void:
	if not map_admitted:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_R:
		map_admitted = false
		map_admission_client.request_map_admission("request_reattachment_or_recovery", _admission_request())
		hud.show_status("Requesting Reattachment or Recovery Admission.")
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode >= KEY_1 and event.keycode <= KEY_5:
		selected_active_skill_index = event.keycode - KEY_1
		if selected_active_skill_index < online_map_client.active_skill_ids.size():
			hud.show_status("Active Skill selected: %s. Right click to cast." % online_map_client.active_skill_ids[selected_active_skill_index])
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed():
		var target_id := online_map_client.monster_at(get_global_mouse_position())
		if target_id.is_empty():
			hud.show_status("Select a visible living target for Basic Attack.")
			return
		online_map_client.request_basic_attack(target_id)
		hud.show_status("Basic Attack selected; the Map Host continues it until another action is selected.")
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.is_pressed():
		if selected_active_skill_index < 0 or selected_active_skill_index >= online_map_client.active_skill_ids.size():
			hud.show_status("Select an Active Skill with keys 1–5 first.")
			return
		var target_id := online_map_client.monster_at(get_global_mouse_position())
		var target_character_id := online_map_client.character_at(get_global_mouse_position())
		online_map_client.request_active_skill(online_map_client.active_skill_ids[selected_active_skill_index], target_id, get_global_mouse_position(), target_character_id)
		hud.show_status("Active Skill sent to the Map Host for targeting and resource validation.")

func _admission_request() -> Dictionary:
	return {
		"character_id": admitted_character_id,
		"compatibility": active_package.compatibility_manifest,
		"content_package_id": active_package.package_id,
		"content_package_digest": active_content_digest
	}

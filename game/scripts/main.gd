extends Node2D

const ContentPackageLoader := preload("res://scripts/content_package.gd")
const AccountLoginScreenScene := preload("res://scripts/account_login_screen.gd")
const NakamaGameClientScene := preload("res://scripts/nakama_game_client.gd")
const CONTENT_PACKAGE_PATH := "res://content/packages/phase_0_combat.json"
const RUNTIME_SIMULATION_COMPATIBILITY := "phase_0.combat.v1"

@onready var hud = $Hud

var active_package: Dictionary
var active_map: Dictionary
var map_admission_client: NakamaGameClient
var map_admitted := false
var admitted_character_id := ""

func _ready() -> void:
	var admission = ContentPackageLoader.admit_from_file(CONTENT_PACKAGE_PATH, RUNTIME_SIMULATION_COMPATIBILITY)
	if not admission.accepted:
		push_error("Map admission rejected: %s" % admission.reason)
		get_tree().quit(1)
		return
	active_package = admission.authoritative.package
	active_map = active_package.definitions.maps[0]
	hud.show_status("Sign in to enter %s." % admission.display.package_id)
	var account_login_screen = AccountLoginScreenScene.new()
	account_login_screen.character_selected.connect(_on_character_selected)
	add_child(account_login_screen)

func _on_character_selected(_account_id: String, character_id: String, session_token: String) -> void:
	admitted_character_id = character_id
	map_admission_client = NakamaGameClientScene.new()
	map_admission_client.session_token = session_token
	map_admission_client.map_admission_response_received.connect(_on_map_admission_response)
	add_child(map_admission_client)
	map_admission_client.request_map_admission("request_admission", {"character_id": character_id, "compatibility": active_package.compatibility_manifest})
	hud.show_status("Requesting Map Admission for %s." % active_map.display_name)

func _on_map_admission_response(action: String, response: Dictionary) -> void:
	if response.get("accepted") != true:
		hud.show_status("Map Admission unavailable: %s." % response.get("reason", "unknown"))
		return
	if action == "request_admission":
		hud.show_status("Map Admission Ticket issued for %s. Connecting to the assigned Map Instance." % active_map.display_name)
		map_admission_client.redeem_with_map_host(response.host_endpoint, response.ticket)
		return
	if action == "redeem_admission":
		map_admitted = true
		hud.show_status("Character admitted to %s." % active_map.display_name)
		return
	if action == "request_reattachment_or_recovery":
		hud.show_status("%s admission issued for %s." % [response.get("admission_kind", "Recovery").capitalize(), active_map.display_name])
		map_admission_client.redeem_with_map_host(response.host_endpoint, response.ticket)

func _unhandled_input(event: InputEvent) -> void:
	if not map_admitted:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_R:
		map_admitted = false
		map_admission_client.request_map_admission("request_reattachment_or_recovery", {"character_id": admitted_character_id, "compatibility": active_package.compatibility_manifest})
		hud.show_status("Requesting Reattachment or Recovery Admission.")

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
var pending_skill_books: Array = []
var mentor_offers: Array = []
var learning_skill_book_id := ""
var reset_confirmation_pending := false
var refinement_item_id := ""
var refinement_consent_pending := false

func _ready() -> void:
	var admission = ContentPackageLoader.admit_from_file(CONTENT_PACKAGE_PATH, RUNTIME_SIMULATION_COMPATIBILITY)
	if not admission.accepted:
		push_error("Map admission rejected: %s" % admission.reason)
		get_tree().quit(1)
		return
	active_package = admission.authoritative.package
	active_content_digest = admission.authoritative.digest
	active_map = active_package.definitions.journey.maps[0] if not active_package.definitions.get("journey", {}).is_empty() else active_package.definitions.maps[0]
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
	map_admission_client.character_response_received.connect(_on_skill_learning_response)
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
	if not is_instance_valid(online_map_client):
		online_map_client = OnlineMapClientScene.new()
		online_map_client.admitted.connect(_on_map_admitted)
		online_map_client.skill_book_awarded.connect(_on_skill_book_awarded)
		online_map_client.skill_access_updated.connect(_on_skill_access_updated)
		online_map_client.mentor_offers_updated.connect(_on_mentor_offers_updated)
		online_map_client.reset_confirmed.connect(_on_reset_confirmed)
		online_map_client.journey_updated.connect(_on_journey_updated)
		online_map_client.journey_rejected.connect(func(reason): hud.show_status("Journey action rejected: %s." % reason))
		online_map_client.admission_rejected.connect(func(reason): hud.show_status("Map Admission rejected: %s." % reason))
		online_map_client.input_rejected.connect(func(reason): hud.show_status("Action rejected: %s." % reason))
		online_map_client.legendary_pickup_announced.connect(_on_legendary_pickup_announced)
		online_map_client.service_purchased.connect(_on_service_purchased)
		online_map_client.service_rejected.connect(func(reason): hud.show_status("Gold service rejected: %s" % reason))
		online_map_client.refinement_quote_received.connect(_on_refinement_quote_received)
		online_map_client.refinement_resolved.connect(_on_refinement_resolved)
		online_map_client.refinement_rejected.connect(func(reason): hud.show_status("Refinement rejected: %s" % reason))
		add_child(online_map_client)
	if online_map_client.connect_to_map(response.gameplay_endpoint, response.ticket, active_package.package_id, active_content_digest, response.get("instance_id", "")) != OK:
		hud.show_status("Map Admission unavailable: gameplay transport unreachable.")

func _on_map_admitted(_character_id: String) -> void:
	map_admitted = true
	pending_skill_books = online_map_client.skill_book_records.duplicate(true)
	mentor_offers = online_map_client.mentor_offers.duplicate(true)
	hud.show_status("Character admitted to %s. F1–F12: available Hotspots and optional Bosses. M: Mentor Offers. T: Tenebris route; G: Cinerath after Reset 1. 6–8: shop Potions. V: inspect refinement. Left click: Basic Attack; keys 1–5 select Active Skills." % active_map.display_name)
	_show_journey_status(online_map_client.journey_state)

func _on_skill_book_awarded(skill_id: String, skill_book_id: String) -> void:
	pending_skill_books.append({"skill_id": skill_id, "book_id": skill_book_id})
	hud.show_status("Skill Book dropped: %s. Press L to learn it." % skill_id)

func _on_legendary_pickup_announced(announcement: Dictionary) -> void:
	hud.show_status("Legendary pickup: %s claimed by %s." % [announcement.get("display_name", announcement.get("item_id", "Legendary")), announcement.get("recipient_character_id", "a nearby hunter")])

func _on_service_purchased(service_id: String, updated_journey: Dictionary, _updated_equipment: Dictionary) -> void:
	_show_journey_status(updated_journey)
	hud.show_status("Gold service committed: %s." % service_id)

func _on_refinement_quote_received(quote: Dictionary) -> void:
	if quote.get("accepted") != true:
		hud.show_status("Refinement unavailable: %s" % quote.get("reason", "unavailable"))
		return
	refinement_item_id = str(quote.get("item_id", ""))
	refinement_consent_pending = true
	hud.show_status("Refine %s +%d→+%d for %d Gold? Success %.0f%%; failure destroys item: %s. Press Y to consent." % [refinement_item_id, int(quote.get("from_level", 0)), int(quote.get("to_level", 0)), int(quote.get("gold_cost", 0)), float(quote.get("success_chance", 0.0)) * 100.0, str(quote.get("destroys_on_failure", false))])

func _on_refinement_resolved(result: Dictionary) -> void:
	refinement_consent_pending = false
	_show_journey_status(result.get("journey_state", {}))
	if result.get("destroyed", false):
		hud.show_status("Refinement failed: %s was destroyed after spending %d Gold." % [result.get("item_id", "item"), int(result.get("gold_spent", 0))])
	else:
		hud.show_status("Refinement %s: +%d→+%d; %d Gold spent." % ["succeeded" if result.get("succeeded", false) else "failed", int(result.get("from_level", 0)), int(result.get("to_level", 0)), int(result.get("gold_spent", 0))])

func _on_skill_access_updated(learned: Array, available: Array, books: Array) -> void:
	pending_skill_books = books.duplicate(true)
	hud.show_status("Skill learned. Available Active Skills: %s" % ", ".join(available))

func _on_mentor_offers_updated(offers: Array) -> void:
	mentor_offers = offers.duplicate(true)
	if not mentor_offers.is_empty():
		hud.show_status("Mentor Offer available for %s. Press M to claim its Skill Book." % mentor_offers[0].get("skill_id", "a Skill"))

func _on_reset_confirmed(journey_state: Dictionary, reset_count: int, permanent_starting_attribute_points: int) -> void:
	reset_confirmation_pending = false
	_show_journey_status(journey_state)
	hud.show_status("Reset %d acknowledged. Level 1 restored; %d permanent starting attribute points retained." % [reset_count, permanent_starting_attribute_points])

func _on_journey_updated(journey_state: Dictionary, pack: Dictionary) -> void:
	_show_journey_status(journey_state)
	if not pack.is_empty():
		hud.show_status("Entered %s. Dense pack: %d monsters; two spawn regions are available." % [pack.get("display_name", "Hotspot"), int(pack.get("pack_size", 0))])

func _show_journey_status(journey_state: Dictionary) -> void:
	if journey_state.is_empty():
		return
	hud.show_status("%s · Level %d · %d/%d Experience · %d Gold · Hub: %s" % [journey_state.get("current_map_id", "Aurevia"), int(journey_state.get("level", 1)), int(journey_state.get("experience", 0)), int(journey_state.get("experience_to_next_level", 0)), int(journey_state.get("gold", 0)), journey_state.get("current_hub", "")])

func _on_skill_learning_response(action: String, response: Dictionary) -> void:
	if action != "learn_skill":
		return
	if response.get("accepted") != true:
		hud.show_status("Skill Book could not be learned: %s" % response.get("reason", "unavailable"))
		return
	if not learning_skill_book_id.is_empty():
		pending_skill_books = pending_skill_books.filter(func(book): return book.get("book_id", "") != learning_skill_book_id)
	learning_skill_book_id = ""
	online_map_client.request_skill_access_refresh()
	hud.show_status("Skill Book learned; refreshing the Map Host skill access.")

func _process(_delta: float) -> void:
	if map_admitted and is_instance_valid(online_map_client):
		online_map_client.set_movement_input(Input.get_vector("move_left", "move_right", "move_up", "move_down"))

func _enter_available_hotspot(index: int) -> void:
	var current_map_id := str(online_map_client.journey_state.get("current_map_id", ""))
	var level := int(online_map_client.journey_state.get("level", 1))
	var available: Array = []
	for map_definition in active_package.definitions.journey.maps:
		if map_definition.id != current_map_id:
			continue
		for band in map_definition.world_bands:
			if level < int(band.minimum_level):
				continue
			for hotspot in band.hotspots:
				if level >= int(hotspot.minimum_level):
					available.append(hotspot)
		break
	if index >= available.size():
		hud.show_status("No Hotspot is available on this route yet.")
		return
	online_map_client.enter_hotspot(str(available[index].id))

func _travel_to_map(destination_map_id: String) -> void:
	var current_map_id := str(online_map_client.journey_state.get("current_map_id", ""))
	for map_definition in active_package.definitions.journey.maps:
		if map_definition.id != current_map_id:
			continue
		for route in map_definition.routes:
			if route.destination_map_id == destination_map_id:
				online_map_client.travel_route(str(route.id))
				return
		hud.show_status("No route to %s is available from this Map." % destination_map_id)
		return

func _unhandled_input(event: InputEvent) -> void:
	if not map_admitted:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_R:
		map_admitted = false
		map_admission_client.request_map_admission("request_reattachment_or_recovery", _admission_request())
		hud.show_status("Requesting Reattachment or Recovery Admission.")
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_L:
		if pending_skill_books.is_empty():
			hud.show_status("No Skill Book is ready to learn.")
			return
		var book: Dictionary = pending_skill_books[0]
		learning_skill_book_id = book.get("book_id", "")
		map_admission_client.request_characters("learn_skill", {"character_id": admitted_character_id, "skill_id": book.get("skill_id", ""), "skill_book_id": book.get("book_id", ""), "operation_id": "learn:%s" % book.get("book_id", ""), "instance_id": online_map_client.instance_id, "authority_generation": online_map_client.authority_generation, "expected_character_version": online_map_client.character_state_version})
		hud.show_status("Learning %s..." % book.get("skill_id", ""))
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_M:
		if mentor_offers.is_empty():
			hud.show_status("No Mentor Offer is available yet; ordinary drops remain active.")
			return
		online_map_client.claim_mentor_offer(str(mentor_offers[0].get("offer_id", "")))
		hud.show_status("Claiming Mentor Offer for %s..." % mentor_offers[0].get("skill_id", "a Skill"))
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_O:
		reset_confirmation_pending = true
		hud.show_status("Reset requires level 400 at the Tenebris Primary Hub. Press Y to confirm.")
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_Y and reset_confirmation_pending:
		online_map_client.confirm_reset()
		hud.show_status("Confirming Reset with the Map Host...")
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_Y and refinement_consent_pending:
		online_map_client.refine_equipment(refinement_item_id, true)
		hud.show_status("Submitting the consented refinement attempt...")
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode >= KEY_F1 and event.keycode <= KEY_F12:
		_enter_available_hotspot(event.keycode - KEY_F1)
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_T:
		_travel_to_map("map.tenebris")
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_G:
		_travel_to_map("map.cinerath")
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_H:
		online_map_client.return_to_hub()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_V:
		var equipped_item_id := str(online_map_client.equipment.get("equipped_item_ids", {}).get("weapon", ""))
		if equipped_item_id.is_empty() and not online_map_client.equipment.get("inventory", []).is_empty():
			equipped_item_id = str(online_map_client.equipment.inventory[0])
		if equipped_item_id.is_empty():
			hud.show_status("No equipment instance is ready for refinement.")
		else:
			online_map_client.inspect_refinement(equipped_item_id)
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode >= KEY_6 and event.keycode <= KEY_8:
		online_map_client.use_potion(["potion.small", "potion.medium", "potion.large"][event.keycode - KEY_6])
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode in [KEY_Z, KEY_X, KEY_C]:
		online_map_client.buy_potion({KEY_Z: "potion.small", KEY_X: "potion.medium", KEY_C: "potion.large"}[event.keycode])
		hud.show_status("Shop Potion purchase requested. Z/X/C buy small, medium, or large tiers.")
		return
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

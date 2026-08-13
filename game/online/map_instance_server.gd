class_name MapInstanceServer
extends Node

const AuthoritativeCombat = preload("res://online/authoritative_combat.gd")
const ContentPackageLoader = preload("res://scripts/content_package.gd")

const SNAPSHOT_INTERVAL_TICKS := 2
const LEASE_RENEWAL_TICKS := 900

signal started(result: Dictionary)
signal server_event(event: Dictionary)

var authority_gateway: NakamaMapAuthorityGateway
var combat := AuthoritativeCombat.new()
var network_peer := ENetMultiplayerPeer.new()
var tick_accumulator := 0.0
var gameplay_port := 7460
var max_clients := 20
var instance_id := ""
var authority_generation := 0
var content_package_id := ""
var content_package_digest := ""
var processed_combat_event_count := 0

func start(instance: Dictionary, gateway: NakamaMapAuthorityGateway) -> void:
	authority_gateway = gateway
	instance_id = instance.instance_id
	authority_generation = instance.authority_generation
	gameplay_port = instance.gameplay_port
	max_clients = instance.hard_capacity
	authority_gateway.admission_redeemed.connect(_on_admission_redeemed)
	authority_gateway.authority_lost.connect(_on_authority_lost)
	var content_admission := _configure_combat()
	if not content_admission.accepted:
		started.emit(content_admission)
		return
	instance.compatibility = content_admission.compatibility
	instance.content_package_id = content_admission.package_id
	instance.content_package_digest = content_admission.digest
	instance.class_catalog = content_admission.class_catalog
	var registered: Dictionary = await authority_gateway.register_instance(instance)
	if registered.get("accepted") != true:
		started.emit(registered)
		return
	var error := network_peer.create_server(gameplay_port, max_clients)
	if error != OK:
		started.emit({"accepted": false, "reason": "gameplay_transport_unavailable"})
		return
	started.emit({"accepted": true, "gameplay_endpoint": "%s:%d" % [instance.gameplay_host, gameplay_port]})

func start_for_test(port: int, gateway: NakamaMapAuthorityGateway, rules: Dictionary) -> Dictionary:
	authority_gateway = gateway
	gameplay_port = port
	authority_generation = rules.authority_generation
	combat.configure(rules)
	authority_gateway.admission_redeemed.connect(_on_admission_redeemed)
	authority_gateway.authority_lost.connect(_on_authority_lost)
	var error := network_peer.create_server(gameplay_port, max_clients)
	return {"accepted": error == OK, "reason": "gameplay_transport_unavailable" if error != OK else ""}

func _process(delta: float) -> void:
	if network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	network_peer.poll()
	while network_peer.get_available_packet_count() > 0:
		var peer_id := network_peer.get_packet_peer()
		var message = JSON.parse_string(network_peer.get_packet().get_string_from_utf8())
		if message is Dictionary:
			_handle_client_message(peer_id, message)
	tick_accumulator += delta
	while tick_accumulator >= AuthoritativeCombat.TICK_SECONDS:
		tick_accumulator -= AuthoritativeCombat.TICK_SECONDS
		combat.step()
		for event in combat.events.slice(processed_combat_event_count):
			if event.type == "monster_defeated":
				var reward := combat.skill_book_reward(event.character_id, event.monster_id)
				if not reward.is_empty():
					var operation_id := "skill-book-drop:%s:%s:%s" % [instance_id, event.character_id, event.monster_id]
					authority_gateway.record_skill_book(event.character_id, reward.skill_id, reward.skill_book_id, operation_id)
		processed_combat_event_count = combat.events.size()
		if combat.tick % SNAPSHOT_INTERVAL_TICKS == 0:
			_broadcast_interest_snapshots()
		if combat.tick > 0 and combat.tick % LEASE_RENEWAL_TICKS == 0:
			authority_gateway.renew_authority_lease()

func _handle_client_message(peer_id: int, message: Dictionary) -> void:
	if message.get("type") == "admit":
		if message.get("content_package_id") != content_package_id or message.get("content_package_digest") != content_package_digest:
			_send(peer_id, {"type": "admission_rejected", "reason": "content_package_mismatch"})
			return
		authority_gateway.redeem_admission(peer_id, message.get("ticket", ""))
		return
	if message.get("type") == "input":
		var result := combat.receive_input(peer_id, message)
		if result.get("accepted") != true:
			_send(peer_id, {"type": "input_rejected", "reason": result.reason})

func _on_admission_redeemed(peer_id: int, result: Dictionary) -> void:
	if result.get("accepted") != true:
		_send(peer_id, {"type": "admission_rejected", "reason": result.get("reason", "ticket_invalid")})
		return
	var admitted := combat.admit(result, peer_id)
	if admitted.get("accepted") != true:
		_send(peer_id, {"type": "admission_rejected", "reason": admitted.reason})
		return
	_send(peer_id, {"type": "admitted", "character_id": result.character_id, "authority_generation": authority_generation, "active_skill_ids": admitted.active_skill_ids, "server_tick": combat.tick})

func _on_authority_lost(reason: String) -> void:
	combat.authority_active = false
	server_event.emit({"type": "authority_lost", "reason": reason})

func _broadcast_interest_snapshots() -> void:
	for peer_id in combat.peer_character_ids:
		_send(peer_id, {"type": "snapshot", "snapshot": combat.snapshot_for_peer(peer_id)}, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)

func _send(peer_id: int, message: Dictionary, transfer_mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE) -> void:
	network_peer.set_target_peer(peer_id)
	network_peer.set_transfer_mode(transfer_mode)
	network_peer.put_packet(JSON.stringify(message).to_utf8_buffer())
	network_peer.set_target_peer(0)

func _configure_combat() -> Dictionary:
	var admission := ContentPackageLoader.admit_from_file("res://content/packages/phase_0_combat.json", "phase_0.combat.v1")
	if not admission.accepted:
		push_error("Map Host Content Package rejected: %s" % admission.reason)
		return {"accepted": false, "reason": "content_package_invalid"}
	var package: Dictionary = admission.authoritative.package
	content_package_id = package.package_id
	content_package_digest = admission.authoritative.digest
	var monster: Dictionary = package.definitions.monsters[0]
	combat.configure({
		"authority_generation": authority_generation,
		"movement_speed": 240.0,
		"character_maximum_health": 100,
		"character_maximum_mana": 100,
		"monster_health": monster.maximum_health,
		"monster_damage": 10,
		"monster_attack_range": 48.0,
		"monster_attack_cooldown_ticks": AuthoritativeCombat.TICK_RATE,
		"pack_size": 10,
		"interest_radius": 400.0,
		"barrier_cap_ratio": package.definitions.maps[0].barrier_cap_ratio,
		"blocked_terrain_segments": package.definitions.maps[0].blocked_terrain_segments,
		"class_definitions": package.definitions.classes,
		"skill_definitions": package.definitions.skills,
		"trait_definitions": package.definitions.traits
	})
	return {
		"accepted": true,
		"compatibility": package.compatibility_manifest,
		"package_id": package.package_id,
		"digest": admission.authoritative.digest,
		"class_catalog": _class_catalog(package)
	}

func _class_catalog(package: Dictionary) -> Array:
	var catalog: Array = []
	for class_definition in package.definitions.classes:
		var build_path_ids: Array = []
		var build_paths: Array = []
		for build_path in class_definition.build_paths:
			build_path_ids.append(build_path.id)
			build_paths.append({"id": build_path.id, "allocated_energy": build_path.allocated_energy})
		var skill_energy_requirements := {}
		for skill_id in class_definition.active_skill_ids:
			for skill_definition in package.definitions.skills:
				if skill_definition.id == skill_id:
					skill_energy_requirements[skill_id] = skill_definition.energy_required
					break
		catalog.append({
			"class_id": class_definition.id,
			"display_name": class_definition.display_name,
			"build_path_ids": build_path_ids,
			"build_paths": build_paths,
			"base_energy": class_definition.base_energy,
			"active_skill_ids": class_definition.active_skill_ids,
			"shop_active_skill_id": class_definition.shop_active_skill_id,
			"dropped_active_skill_ids": class_definition.dropped_active_skill_ids,
			"skill_energy_requirements": skill_energy_requirements
		})
	return catalog

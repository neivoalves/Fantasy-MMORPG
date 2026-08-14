extends SceneTree

const MapInstanceServer = preload("res://online/map_instance_server.gd")
const OnlineMapClient = preload("res://online/online_map_client.gd")
const FakeMapAuthorityGateway = preload("res://tests/support/fake_map_authority_gateway.gd")

const PORT := 19442

var failures := 0
var server
var first_client
var second_client
var rejections: Array[String] = []
var unadmitted_peer := ENetMultiplayerPeer.new()

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var gateway = FakeMapAuthorityGateway.new()
	gateway.content_package_id = "test-package"
	gateway.content_package_digest = "test-digest"
	gateway.tickets = {
		"ticket.one": {"accepted": true, "character_id": "character.one", "authority_generation": 7},
		"ticket.two": {"accepted": true, "character_id": "character.two", "authority_generation": 7}
	}
	get_root().add_child(gateway)
	server = MapInstanceServer.new()
	get_root().add_child(server)
	var started: Dictionary = server.start_for_test(PORT, gateway, _rules())
	_expect(started.accepted, "the Godot Map Host opens its ENet gameplay transport")
	first_client = OnlineMapClient.new()
	second_client = OnlineMapClient.new()
	first_client.input_rejected.connect(func(reason): rejections.append(reason))
	get_root().add_child(first_client)
	get_root().add_child(second_client)
	_expect(first_client.connect_to_map("127.0.0.1:%d" % PORT, "ticket.one", "test-package", "test-digest", "test-instance") == OK, "the first client connects over ENet")
	_expect(second_client.connect_to_map("127.0.0.1:%d" % PORT, "ticket.two", "test-package", "test-digest", "test-instance") == OK, "the second client connects over ENet")
	_expect(unadmitted_peer.create_client("127.0.0.1", PORT) == OK, "a non-admitted transport client can reach the Map Host")
	await _pump(30)
	_expect(not first_client.character_id.is_empty() and not second_client.character_id.is_empty(), "two admitted characters are redeemed by the Godot Map Host")
	_expect(first_client.snapshots.has("character.two"), "the remote client receives an interest-filtered snapshot")
	second_client.set_movement_input(Vector2.RIGHT)
	second_client._send_input()
	await _pump(8)
	second_client._send_input()
	await _pump(8)
	_expect(first_client.remote_snapshot_buffers.get("character.two", []).size() >= 2, "the remote client buffers ENet snapshots before interpolation")
	first_client.request_basic_attack("monster.1")
	first_client._send_input()
	await _pump(20)
	_expect(server.combat.monster_state("monster.1").health == 0, "the authoritative Map Host applies the basic hit and clears the monster")
	unadmitted_peer.put_packet(JSON.stringify({"type": "input", "sequence": 1, "move": [0.0, 0.0], "authority_generation": 7}).to_utf8_buffer())
	await _pump(5)
	_expect(_unadmitted_rejection() == "not_admitted", "the Map Host rejects non-admitted input over ENet")
	_send_direct_input({"sequence": 900, "move": [99.0, 0.0], "authority_generation": 7})
	_send_direct_input({"sequence": 901, "move": [0.0, 0.0], "authority_generation": 6})
	_send_direct_input({"sequence": 902, "move": [0.0, 0.0], "authority_generation": 7, "basic_attack_target_id": "monster.2"})
	_send_direct_input({"sequence": 903, "move": [0.0, 0.0], "authority_generation": 7, "basic_attack_target_id": "monster.2"})
	await _pump(10)
	_expect(rejections.has("impossible_movement"), "the Map Host rejects impossible movement over ENet")
	_expect(rejections.has("authority_stale"), "the Map Host rejects stale-authority input over ENet")
	_expect(rejections.has("impossible_action_rate"), "the Map Host rejects impossible action-rate input over ENet")
	gateway.lifecycle = "Draining"
	await _pump(20)
	_expect(not server.combat.authority_active, "the Map Host fences live simulation promptly when Nakama begins Content Cutover")
	_cleanup()
	quit(1 if failures > 0 else 0)

func _send_direct_input(input: Dictionary) -> void:
	input.type = "input"
	first_client.network_peer.put_packet(JSON.stringify(input).to_utf8_buffer())

func _pump(frames: int) -> void:
	for _frame in frames:
		server._process(0.05)
		if unadmitted_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			unadmitted_peer.poll()
		await process_frame

func _unadmitted_rejection() -> String:
	while unadmitted_peer.get_available_packet_count() > 0:
		var message = JSON.parse_string(unadmitted_peer.get_packet().get_string_from_utf8())
		if message is Dictionary and message.get("type") == "input_rejected":
			return message.reason
	return ""

func _rules() -> Dictionary:
	return {
		"authority_generation": 7,
		"instance_id": "test-instance",
		"content_package_id": "test-package",
		"content_package_digest": "test-digest",
		"movement_speed": 240.0,
		"basic_damage": 50,
		"basic_range": 64.0,
		"basic_cooldown_ticks": 7,
		"character_maximum_health": 100,
		"monster_health": 50,
		"pack_size": 2,
		"interest_radius": 400.0
	}

func _cleanup() -> void:
	server.set_process(false)
	first_client.set_process(false)
	second_client.set_process(false)
	server.network_peer.close()
	first_client.network_peer.close()
	second_client.network_peer.close()
	unadmitted_peer.close()
	server.queue_free()
	first_client.queue_free()
	second_client.queue_free()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Online combat end-to-end test failed: %s" % message)

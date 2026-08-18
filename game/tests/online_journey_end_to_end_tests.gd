extends SceneTree

const MapInstanceServer = preload("res://online/map_instance_server.gd")
const OnlineMapClient = preload("res://online/online_map_client.gd")
const FakeMapAuthorityGateway = preload("res://tests/support/fake_map_authority_gateway.gd")

const PORT := 19443
var failures := 0
var server
var client
var legendary_announcements: Array = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var gateway = FakeMapAuthorityGateway.new()
	gateway.content_package_id = "test-package"
	gateway.content_package_digest = "test-digest"
	gateway.tickets = {"ticket.journey": {"accepted": true, "character_id": "journey.online", "character_class": "Mage", "build_path": "build.mage.destruction", "authority_generation": 7}}
	get_root().add_child(gateway)
	server = MapInstanceServer.new()
	get_root().add_child(server)
	var started: Dictionary = server.start_for_test(PORT, gateway, {"authority_generation": 7, "instance_id": "journey-instance", "content_package_id": "test-package", "content_package_digest": "test-digest", "movement_speed": 240.0, "monster_health": 1, "pack_size": 1, "interest_radius": 400.0})
	_expect(started.accepted, "the journey Map Host opens its ENet transport")
	server.combat.configure_class_kits({"authority_generation": 7, "monster_health": 1, "pack_size": 1})
	client = OnlineMapClient.new()
	get_root().add_child(client)
	client.legendary_pickup_announced.connect(func(announcement): legendary_announcements.append(announcement))
	_expect(client.connect_to_map("127.0.0.1:%d" % PORT, "ticket.journey", "test-package", "test-digest", "journey-instance") == OK, "the journey client connects through the Map Admission")
	await _pump(30)
	_expect(client.character_id == "journey.online" and client.journey_state.current_map_id == "map.aurevia", "the admitted client receives the Aurevia Journey State")
	server.combat.spawn_ground_drop({"drop_id": "drop.online.gold", "position": Vector2(300, 390), "kind": "gold", "gold": 8, "eligible_character_ids": ["journey.online"]})
	client.pickup_nearest_ground_drop()
	await _pump(10)
	_expect(client.journey_state.gold == 128 and client.ground_drops.all(func(drop): return drop.drop_id != "drop.online.gold"), "a pickup crosses the typed authority seam and makes Gold durable exactly once")
	server.combat.spawn_ground_drop({"drop_id": "drop.online.wand", "position": Vector2(300, 390), "kind": "equipment", "item_id": "item.mage.ember_wand", "eligible_character_ids": ["journey.online"]})
	client.pickup_nearest_ground_drop()
	await _pump(10)
	client.equip_equipment("item.mage.ember_wand")
	await _pump(10)
	_expect(client.equipment.get("equipped_item_ids", {}).get("weapon", "") == "item.mage.ember_wand" and float(client.equipment.get("damage_bonus", 0.0)) > 0, "a valid class-scoped Ground Drop can be equipped over ENet")
	server.combat.spawn_ground_drop({"drop_id": "drop.online.legendary", "position": Vector2(300, 390), "kind": "equipment", "item_id": "item.legendary.hearthward.mage", "rarity": "Legendary", "display_name": "Hearthward Starfall", "affixes": ["affix.one", "affix.two", "affix.three", "affix.four"], "visual_id": "visual.legendary.hearthward", "eligible_character_ids": ["journey.online"]})
	await _pump(3)
	_expect(legendary_announcements.is_empty(), "a Legendary pickup is not announced while it is only a live Ground Drop")
	client.pickup_nearest_ground_drop()
	await _pump(10)
	_expect(legendary_announcements.size() == 1 and legendary_announcements[0].item_id == "item.legendary.hearthward.mage", "a Legendary pickup is announced after its durable commit")
	client.enter_hotspot("hotspot.windgrass_meadow")
	await _pump(10)
	_expect(client.journey_state.current_hotspot_id == "hotspot.windgrass_meadow" and server.combat.living_monster_count() == 5, "the client can select an isolated dense Aurevia Hotspot over ENet")
	_cleanup()
	quit(1 if failures > 0 else 0)

func _pump(frames: int) -> void:
	for _frame in frames:
		server._process(0.05)
		await process_frame

func _cleanup() -> void:
	server.set_process(false)
	client.set_process(false)
	server.network_peer.close()
	client.network_peer.close()
	server.queue_free()
	client.queue_free()

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("Online Aurevia Journey test failed: %s" % message)

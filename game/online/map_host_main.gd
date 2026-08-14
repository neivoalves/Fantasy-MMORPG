extends SceneTree

const MapInstanceServer = preload("res://online/map_instance_server.gd")
const NakamaMapAuthorityGateway = preload("res://online/nakama_map_authority_gateway.gd")

func _init() -> void:
	call_deferred("_launch")

func _launch() -> void:
	var gateway = NakamaMapAuthorityGateway.new()
	gateway.nakama_url = OS.get_environment("NAKAMA_URL") if not OS.get_environment("NAKAMA_URL").is_empty() else "http://127.0.0.1:7350"
	gateway.runtime_http_key = OS.get_environment("NAKAMA_RUNTIME_HTTP_KEY")
	gateway.map_authority_key = OS.get_environment("FANTASY_MAP_AUTHORITY_KEY")
	get_root().add_child(gateway)
	var gameplay_port := int(OS.get_environment("MAP_GAMEPLAY_PORT")) if not OS.get_environment("MAP_GAMEPLAY_PORT").is_empty() else 7460
	var gameplay_host := OS.get_environment("MAP_GAMEPLAY_HOST") if not OS.get_environment("MAP_GAMEPLAY_HOST").is_empty() else "127.0.0.1"
	var host = MapInstanceServer.new()
	get_root().add_child(host)
	host.started.connect(func(result):
		if result.get("accepted") == true:
			print("Godot Map Host listening on %s:%d" % [gameplay_host, gameplay_port])
		else:
			push_error("Godot Map Host failed to start: %s" % result.get("reason", "unknown"))
			quit(1)
	)
	await host.start({
		"instance_id": OS.get_environment("MAP_INSTANCE_ID") if not OS.get_environment("MAP_INSTANCE_ID").is_empty() else "aurevia-godot-local-1",
		"map_id": "aurevia",
		"primary_hub": "aurevia.primary_hub",
		"gameplay_endpoint": "%s:%d" % [gameplay_host, gameplay_port],
		"gameplay_host": gameplay_host,
		"gameplay_port": gameplay_port,
		"authority_generation": int(OS.get_environment("MAP_AUTHORITY_GENERATION")) if not OS.get_environment("MAP_AUTHORITY_GENERATION").is_empty() else 1,
		"hard_capacity": int(OS.get_environment("MAP_HARD_CAPACITY")) if not OS.get_environment("MAP_HARD_CAPACITY").is_empty() else 20
	}, gateway)

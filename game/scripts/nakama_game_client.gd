class_name NakamaGameClient
extends Node

signal authentication_received(response: Dictionary)
signal character_response_received(action: String, response: Dictionary)
signal map_admission_response_received(action: String, response: Dictionary)

const LOCAL_NAKAMA_URL := "http://127.0.0.1:7350"
const LOCAL_CLIENT_SERVER_KEY := "nakama-local-socket-server-key"

var nakama_url := LOCAL_NAKAMA_URL
var client_server_key := LOCAL_CLIENT_SERVER_KEY
var session_token := ""

func authenticate_email(email: String, password: String) -> void:
	var request := _new_request("authenticate_email")
	var headers := PackedStringArray(["Content-Type: application/json"])
	var endpoint := "%s/v2/account/authenticate/email?create=false" % nakama_url
	var error := request.request(endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify({"email": email, "password": password, "create": false}))
	if error != OK:
		request.queue_free()
		authentication_received.emit({"accepted": false, "reason": "nakama_unavailable"})

func request_characters(action: String, payload: Dictionary = {}) -> void:
	if session_token.is_empty():
		character_response_received.emit(action, {"accepted": false, "reason": "email_unverified"})
		return
	var request := _new_request(action)
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer %s" % session_token])
	var endpoint := "%s/v2/rpc/characters?unwrap" % nakama_url
	var body := payload.duplicate(true)
	body.action = action
	var error := request.request(endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if error != OK:
		request.queue_free()
		character_response_received.emit(action, {"accepted": false, "reason": "nakama_unavailable"})

func request_map_admission(action: String, payload: Dictionary = {}) -> void:
	if session_token.is_empty():
		map_admission_response_received.emit(action, {"accepted": false, "reason": "email_unverified"})
		return
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(_on_map_admission_request_completed.bind(action, request))
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer %s" % session_token])
	var body := payload.duplicate(true)
	body.action = action
	var error := request.request("%s/v2/rpc/map_admissions?unwrap" % nakama_url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if error != OK:
		request.queue_free()
		map_admission_response_received.emit(action, {"accepted": false, "reason": "nakama_unavailable"})

func redeem_with_map_host(host_endpoint: String, ticket: String) -> void:
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(_on_map_admission_request_completed.bind("redeem_admission", request))
	var error := request.request("%s/redeem" % host_endpoint, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify({"ticket": ticket}))
	if error != OK:
		request.queue_free()
		map_admission_response_received.emit("redeem_admission", {"accepted": false, "reason": "map_host_unavailable"})

func _new_request(action: String) -> HTTPRequest:
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(_on_request_completed.bind(action, request))
	return request

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, action: String, request: HTTPRequest) -> void:
	request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_emit_response(action, {"accepted": false, "reason": "authentication_unavailable" if action == "authenticate_email" else "nakama_unavailable"})
		return
	var response = JSON.parse_string(body.get_string_from_utf8())
	if not response is Dictionary:
		_emit_response(action, {"accepted": false, "reason": "nakama_response_invalid"})
		return
	if action == "authenticate_email":
		if response.get("token", "").is_empty():
			_emit_response(action, {"accepted": false, "reason": "authentication_invalid"})
			return
		session_token = response.token
		_emit_response(action, {"accepted": true})
		return
	_emit_response(action, response)

func _emit_response(action: String, response: Dictionary) -> void:
	if action == "authenticate_email":
		authentication_received.emit(response)
		return
	character_response_received.emit(action, response)

func _on_map_admission_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, action: String, request: HTTPRequest) -> void:
	request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		map_admission_response_received.emit(action, {"accepted": false, "reason": "nakama_unavailable"})
		return
	var response = JSON.parse_string(body.get_string_from_utf8())
	if not response is Dictionary:
		map_admission_response_received.emit(action, {"accepted": false, "reason": "nakama_response_invalid"})
		return
	map_admission_response_received.emit(action, response)

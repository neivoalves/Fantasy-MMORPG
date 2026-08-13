class_name NakamaOnboardingClient
extends Node

signal response_received(action: String, response: Dictionary)

const LOCAL_NAKAMA_URL := "http://127.0.0.1:7350"
const LOCAL_RUNTIME_HTTP_KEY := "fantasy-mmorpg-local-http-key"

var nakama_url := LOCAL_NAKAMA_URL
var runtime_http_key := LOCAL_RUNTIME_HTTP_KEY
var session_token := ""

func request_action(action: String, payload: Dictionary) -> void:
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(_on_request_completed.bind(action, request))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var endpoint := "%s/v2/rpc/onboarding?unwrap" % nakama_url
	if session_token.is_empty():
		endpoint += "&http_key=%s" % runtime_http_key.uri_encode()
	else:
		headers.append("Authorization: Bearer %s" % session_token)
	var body := payload.duplicate(true)
	body.action = action
	var error := request.request(endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if error != OK:
		request.queue_free()
		response_received.emit(action, {"accepted": false, "reason": "nakama_unavailable"})

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, action: String, request: HTTPRequest) -> void:
	request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		response_received.emit(action, {"accepted": false, "reason": "nakama_unavailable"})
		return
	var response = JSON.parse_string(body.get_string_from_utf8())
	if not response is Dictionary:
		response_received.emit(action, {"accepted": false, "reason": "nakama_response_invalid"})
		return
	if action == "verify_email" and response.get("accepted") == true:
		session_token = response.get("session_token", "")
		response.erase("session_token")
	response_received.emit(action, response)

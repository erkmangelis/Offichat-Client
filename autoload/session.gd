extends Node
## Signing in and out over HTTP. The token it gets is what Net opens the live connection with.

const _TIMEOUT_SECONDS := 10.0


func is_signed_in() -> bool:
	return Settings.token != ""


## Returns an empty string, or the translation key of what went wrong.
func sign_in(username: String, password: String) -> String:
	return await _request_token("/api/auth/login", {"username": username, "password": password})


## Returns an empty string, or the translation key of what went wrong.
func register(username: String, password: String, display_name: String) -> String:
	return await _request_token("/api/auth/register", {
		"username": username,
		"password": password,
		"displayName": display_name,
	})


func sign_out() -> void:
	var token := Settings.token
	Settings.token = ""
	if token != "":
		await _post("/api/auth/logout", {}, ["Authorization: Bearer " + token])


func _request_token(path: String, body: Dictionary) -> String:
	var response := await _post(path, body)
	if response.has("token"):
		Settings.token = response["token"]
		return ""
	return error_key(str(response.get("code", "unknown")))


## Turns an error code from the server into a translation key.
static func error_key(code: String) -> String:
	var key := "ERROR_" + code.to_upper()
	return key if TranslationServer.translate(key) != key else "ERROR_UNKNOWN"


## Returns the JSON object that the server answered with, or {"code": "no_server"}.
func _post(path: String, body: Dictionary, headers: PackedStringArray = []) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = _TIMEOUT_SECONDS
	add_child(request)
	headers.append("Content-Type: application/json")
	var error := request.request(
		Settings.server_url + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if error != OK:
		request.queue_free()
		return {"code": "no_server"}

	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return {"code": "no_server"}
	var response_body: PackedByteArray = result[3]
	if response_body.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(response_body.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}

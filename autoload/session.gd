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


## Signs in with the code that Google's page ended with.
func finish_google(code: String) -> String:
	return await _request_token("/api/auth/google/finish", {"code": code})


func sign_out() -> void:
	if Settings.token == "":
		return
	# The request has the token in it before it waits for the answer.
	request(HTTPClient.METHOD_POST, "/api/auth/logout")
	Settings.token = ""
	Settings.office = 0


func _request_token(path: String, body: Dictionary) -> String:
	# Whoever had an account open here before has nothing to do with this.
	Settings.token = ""
	var response := await request(HTTPClient.METHOD_POST, path, body)
	if response.has("token"):
		Settings.token = response["token"]
		return ""
	return error_key(str(response.get("code", "unknown")))


## Turns an error code from the server into a translation key.
static func error_key(code: String) -> String:
	if code == "signed_out":
		return "ENDED_SIGNED_OUT"
	var key := "ERROR_" + code.to_upper()
	return key if TranslationServer.translate(key) != key else "ERROR_UNKNOWN"


## Asks the server for something, as the person who is signed in. Returns the JSON object that it answered with. When
## it has a "code", that is what went wrong: "no_server" if nobody answered.
func request(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = _TIMEOUT_SECONDS
	add_child(http)
	var headers := PackedStringArray()
	if Settings.token != "":
		headers.append("Authorization: Bearer " + Settings.token)
	if body != null:
		headers.append("Content-Type: application/json")
	var error := http.request(Settings.server_url + path, headers, method, JSON.stringify(body) if body != null else "")
	if error != OK:
		http.queue_free()
		return {"code": "no_server"}

	var result: Array = await http.request_completed
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		return {"code": "no_server"}
	var status: int = result[1]
	var bytes: PackedByteArray = result[3]
	var parsed: Variant = null if bytes.is_empty() else JSON.parse_string(bytes.get_string_from_utf8())
	if status >= 400:
		var code := str(parsed.get("code", "")) if parsed is Dictionary else ""
		return {"code": code if code != "" else "signed_out" if status == 401 else "unknown"}
	# What is a list has no name of its own.
	return parsed if parsed is Dictionary else {"list": parsed} if parsed is Array else {}

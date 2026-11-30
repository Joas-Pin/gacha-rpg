extends Node
# Opt-in lab transport. Never reads or writes the offline Profile.
var endpoint: String = ""
var token: String = ""
var revision: int = -1
var snapshot: Dictionary = {}
var pending_key: String = ""
var pending_body: Dictionary = {}
var request: HTTPRequest

static func valid_endpoint(value: String) -> bool:
	var regex := RegEx.new()
	regex.compile("^(https://[A-Za-z0-9.-]+(:[0-9]+)?|http://(127[.]0[.]0[.]1|localhost)(:[0-9]+)?)$")
	return regex.search(value) != null

func _ready() -> void:
	request = HTTPRequest.new()
	request.timeout = 20.0
	request.max_redirects = 0
	request.body_size_limit = 1048576
	add_child(request)

func clear_session() -> void:
	token = ""
	revision = -1
	snapshot.clear()
	pending_key = ""
	pending_body.clear()

func send(path: String, method: int = HTTPClient.METHOD_GET, body: Dictionary = {}, key: String = "") -> Dictionary:
	if not valid_endpoint(endpoint) or request == null:
		return {"ok":false,"error":"invalid_endpoint"}
	var headers := PackedStringArray(["Accept: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	if method == HTTPClient.METHOD_POST:
		headers.append("Content-Type: application/json")
	if not key.is_empty():
		headers.append("Idempotency-Key: " + key)
	var error: int = request.request(endpoint + path,headers,method,JSON.stringify(body) if method == HTTPClient.METHOD_POST else "")
	if error != OK:
		return {"ok":false,"error":"request_busy_or_invalid","uncertain":true}
	var response: Array = await request.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok":false,"error":"network_error","uncertain":true}
	var parsed: Variant = JSON.parse_string(response[3].get_string_from_utf8())
	if not parsed is Dictionary:
		return {"ok":false,"error":"invalid_response","uncertain":true}
	var data: Dictionary = parsed
	if int(response[1]) >= 500 or int(response[1]) == 429:
		data["uncertain"] = true
	if data.get("ok",false) and data.has("profile") and data.has("revision"):
		if not data["profile"] is Dictionary:
			return {"ok":false,"error":"invalid_profile","uncertain":true}
		var incoming: int = int(data["revision"])
		if incoming >= revision:
			revision = incoming
			snapshot = data["profile"]
	return data

func create_session() -> Dictionary:
	clear_session()
	var data: Dictionary = await send("/v1/session",HTTPClient.METHOD_POST)
	if data.get("ok",false):
		token = str(data.get("token",""))
	return data

func refresh() -> Dictionary:
	return await send("/v1/profile")

func summon() -> Dictionary:
	if token.is_empty() or revision < 0:
		return {"ok":false,"error":"session_required"}
	if pending_key.is_empty():
		pending_key = Crypto.new().generate_random_bytes(24).hex_encode()
		pending_body = {"op":"summon","revision":revision}
	var data: Dictionary = await send("/v1/action",HTTPClient.METHOD_POST,pending_body,pending_key)
	if not data.get("uncertain",false):
		pending_key = ""
		pending_body.clear()
	return data

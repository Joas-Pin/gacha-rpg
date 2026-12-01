extends Node
# Opt-in lab transport. Never reads or writes the offline Profile.
var endpoint: String = ""
var token: String = ""
var refresh_token: String = ""
var username: String = ""
var player_id: String = ""
var expires_at: int = 0
var revision: int = -1
var snapshot: Dictionary = {}
var live_catalog: Dictionary = {}
var live_state: Dictionary = {}
var social: Dictionary = {}
var async_actions: bool = false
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
	request.body_size_limit = 4 * 1048576
	add_child(request)

func clear_session() -> void:
	token = ""
	refresh_token = ""
	username = ""
	player_id = ""
	expires_at = 0
	revision = -1
	snapshot.clear()
	live_catalog.clear()
	live_state.clear()
	social.clear()
	async_actions = false
	pending_key = ""
	pending_body.clear()

# JSON numbers arrive as floats in Godot 4.4. Normalize discrete ID lists
# before Array.has()/in checks; keep JSON dictionary keys as strings.
static func normalize_profile(raw: Dictionary) -> Dictionary:
	var normalized: Dictionary = raw.duplicate(true)
	var limits: Dictionary = {"team":13,"daily_claimed":2,"achievements":3,"boss_claims":3}
	for field in limits:
		if not raw.has(field):
			continue # Older server receipts lack the progression fields.
		var values: Variant = raw[field]
		if not values is Array:
			return {}
		var ids: Array[int] = []
		for value in values:
			if not (value is int or value is float):
				return {}
			var number: float = float(value)
			if not is_finite(number) or number < (1.0 if field=="boss_claims" else 0.0) or number > float(limits[field]) or number != floorf(number):
				return {}
			var id: int = int(number)
			if ids.has(id):
				return {}
			ids.append(id)
		normalized[field] = ids
	return normalized

func send(path: String, method: int = HTTPClient.METHOD_GET, body: Dictionary = {}, key: String = "") -> Dictionary:
	if not valid_endpoint(endpoint) or request == null:
		return {"ok":false,"error":"invalid_endpoint"}
	var headers := PackedStringArray(["Accept: application/json","X-Astral-Client-Version: 41"])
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
		var normalized: Dictionary = normalize_profile(data["profile"])
		if normalized.is_empty():
			return {"ok":false,"error":"invalid_profile","uncertain":true}
		data["profile"] = normalized
		async_actions = bool(data.get("async_actions",false))
		var incoming_player: String = str(data.get("player_id",""))
		if not incoming_player.is_empty() and incoming_player != player_id:
			revision = -1
			snapshot.clear()
			live_catalog.clear()
			live_state.clear()
			social.clear()
			pending_key = ""
			pending_body.clear()
			player_id = incoming_player
		var incoming: int = int(data["revision"])
		if incoming >= revision:
			# Old idempotency receipts may not include progression fields. Never erase a newer snapshot.
			if incoming > revision or snapshot.is_empty() or data["profile"].has("daily_day"):
				revision = incoming
				snapshot = data["profile"]
	if data.get("ok",false) and data.get("live") is Dictionary and str(data.get("player_id","")) == player_id and int(data.get("revision",-1)) >= revision:
		live_state = data["live"]
		if data.get("catalog") is Dictionary:
			live_catalog = data["catalog"]
	return data

func refresh_social(query: String = "") -> Dictionary:
	var data: Dictionary = await send("/v1/social?q="+query.uri_encode())
	if data.get("ok",false) and data.get("social") is Dictionary and str(data.get("player_id",""))==player_id and int(data.get("revision",-1))>=revision:
		social = data["social"]
	elif not data.get("ok",false):
		social.clear()
	return data

func refresh_live() -> Dictionary:
	return await send("/v1/live")

func create_session() -> Dictionary:
	clear_session()
	var data: Dictionary = await send("/v1/session",HTTPClient.METHOD_POST)
	if data.get("ok",false):
		_adopt_tokens(data)
	return data

func refresh() -> Dictionary:
	if not refresh_token.is_empty() and Time.get_unix_time_from_system()*1000.0 >= expires_at - 10000:
		var renewed: Dictionary = await renew()
		if not renewed.get("ok",false):
			return renewed
	return await send("/v1/profile")

func summon() -> Dictionary:
	return await action({"op":"summon"})

func retry_pending() -> Dictionary:
	if pending_key.is_empty():
		return {"ok":false,"error":"no_pending_action"}
	var inputs: Dictionary = pending_body.duplicate(true)
	inputs.erase("revision")
	return await action(inputs)

func action(inputs: Dictionary) -> Dictionary:
	if token.is_empty() or revision < 0:
		return {"ok":false,"error":"session_required"}
	if not refresh_token.is_empty() and Time.get_unix_time_from_system()*1000.0 >= expires_at - 10000:
		var renewed: Dictionary = await renew()
		if not renewed.get("ok",false):
			return renewed
	if pending_key.is_empty():
		pending_key = Crypto.new().generate_random_bytes(24).hex_encode()
		pending_body = inputs.duplicate(true)
		pending_body["revision"] = revision
	else:
		var previous: Dictionary = pending_body.duplicate(true)
		previous.erase("revision")
		if previous != inputs:
			return {"ok":false,"error":"pending_action_required","uncertain":true}
	var data: Dictionary = await send("/v1/jobs" if async_actions else "/v1/action",HTTPClient.METHOD_POST,pending_body,pending_key)
	# Re-submit the exact original key/body after an interrupted poll. A
	# renewed bearer can re-authorize a still-queued command, never rebase it.
	if async_actions:
		for i in range(8):
			if data.get("error","") != "job_pending":
				break
			var job: String = str(data.get("job_id",""))
			var valid := RegEx.new()
			valid.compile("^[0-9a-f-]{36}$")
			if valid.search(job)==null:
				return {"ok":false,"error":"invalid_job","uncertain":true}
			await get_tree().create_timer(0.75).timeout
			data = await send("/v1/jobs/"+job)
	if data.get("error","") in ["client_update_required","beta_access_denied"]:
		# The access gate may have hidden a committed receipt. Keep exact key/body.
		data["uncertain"] = true
	if not data.get("uncertain",false) and data.get("error","") != "unauthorized":
		pending_key = ""
		pending_body.clear()
		if data.get("error","") in ["revision_conflict","receipt_compacted"]:
			# Require a fresh snapshot and explicit new action, never auto-rebase a mutation.
			revision = -1
	return data

func _adopt_tokens(data: Dictionary) -> void:
	token = str(data.get("token",""))
	refresh_token = str(data.get("refresh_token",""))
	expires_at = int(data.get("expires_at",0))
	if data.has("username"):
		username = str(data["username"])
	if data.has("player_id"):
		player_id = str(data["player_id"])

func account(kind: String, name: String, password: String, code: String = "", invite: String = "", notice_version: int = 0) -> Dictionary:
	if kind not in ["register","link","login","recover","recovery-code"]:
		return {"ok":false,"error":"invalid_action"}
	var data: Dictionary = await send("/v1/account/" + kind,HTTPClient.METHOD_POST,{"username":name,"password":password,"recovery_code":code,"invite":invite,"notice_version":notice_version})
	if data.get("ok",false) and kind != "recovery-code":
		_adopt_tokens(data)
	return data

func renew() -> Dictionary:
	if refresh_token.is_empty():
		return {"ok":false,"error":"session_required"}
	var data: Dictionary = await send("/v1/session/refresh",HTTPClient.METHOD_POST,{"refresh_token":refresh_token})
	if data.get("ok",false):
		_adopt_tokens(data)
	elif data.get("uncertain",false) or data.get("error","") == "unauthorized":
		# A lost rotation response may already have consumed the refresh token.
		refresh_token = ""
		data["error"] = "login_required_after_refresh"
	return data

func sign_out() -> Dictionary:
	var data: Dictionary = await send("/v1/logout",HTTPClient.METHOD_POST)
	if data.get("ok",false):
		clear_session()
	return data

func beta_status() -> Dictionary:
	return await send("/v1/beta/status")

func beta_feedback(category: String, rating: int) -> Dictionary:
	return await send("/v1/beta/feedback",HTTPClient.METHOD_POST,{"category":category,"rating":rating})

func beta_privacy(kind: String) -> Dictionary:
	return await send("/v1/beta/privacy",HTTPClient.METHOD_POST,{"kind":kind})

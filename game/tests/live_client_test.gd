extends SceneTree
const Live = preload("res://live_client.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	var client := Live.new()
	root.add_child(client)
	await process_frame
	client.endpoint = "http://127.0.0.1:18788"
	var created: Dictionary = await client.create_session()
	check(created.get("ok",false) and client.token.length() == 64 and client.revision == 0,"Create remote profile")
	if not created.get("ok",false):
		quit(1)
		return
	check(int(client.snapshot.get("gems",0)) == 500,"Remote starter balance")
	var summoned: Dictionary = await client.summon()
	check(summoned.get("ok",false) and client.revision == 1 and int(client.snapshot.get("gems",0)) == 400,"Authoritative summon")
	var token: String = client.token
	client.clear_session()
	client.token = token
	var refreshed: Dictionary = await client.refresh()
	check(refreshed.get("ok",false) and client.revision == 1 and int(client.snapshot.get("gems",0)) == 400,"Resume remote snapshot")
	var stale: Dictionary = await client.send("/v1/action",HTTPClient.METHOD_POST,{"op":"summon","revision":0},"godot-stale-test-0001")
	check(stale.get("error","") == "revision_conflict" and client.revision == 1,"Conflict does not overwrite state")
	var logged_out: Dictionary = await client.send("/v1/logout",HTTPClient.METHOD_POST)
	check(logged_out.get("ok",false),"Session revocation")
	client.clear_session()
	client.queue_free()
	await process_frame
	print("Live client test failures: ",failures)
	quit(1 if failures else 0)

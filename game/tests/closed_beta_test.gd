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
	client.endpoint = "http://127.0.0.1:8794"
	var invite: String = OS.get_environment("ASTRAL_BETA_INVITE")
	var status: Dictionary = await client.beta_status()
	check(status.get("ok",false) and status.get("channel","")=="closed-beta","Beta status")
	var created: Dictionary = await client.account("register","godot_beta_test","synthetic-beta-password","",invite,1)
	check(created.get("ok",false) and client.revision==0 and client.async_actions,"Beta invite registration")
	if created.get("ok",false):
		var action: Dictionary = await client.summon()
		check(action.get("ok",false) and client.revision==1,"Beta authoritative action")
		var feedback: Dictionary = await client.beta_feedback("accessibility",4)
		check(feedback.get("ok",false),"Beta feedback")
		var privacy: Dictionary = await client.beta_privacy("correction")
		check(privacy.get("ok",false) and privacy.get("status","")=="pending","Beta privacy request")
		await client.sign_out()
	client.queue_free()
	await process_frame
	print("Closed beta test failures: ",failures)
	quit(1 if failures else 0)

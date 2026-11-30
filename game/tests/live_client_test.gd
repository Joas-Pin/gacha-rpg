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
	var endpoint_override: String = OS.get_environment("ASTRAL_TEST_ENDPOINT")
	client.endpoint = endpoint_override if not endpoint_override.is_empty() else "http://127.0.0.1:18788"
	var created: Dictionary = await client.create_session()
	check(created.get("ok",false) and client.token.length() == 64 and client.revision == 0,"Create remote profile")
	if not created.get("ok",false):
		quit(1)
		return
	check(client.async_actions == (not endpoint_override.is_empty()),"Async transport negotiation")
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
	var linked: Dictionary = await client.account("link","godot_test_27","godot-test-password")
	check(linked.get("ok",false) and not client.refresh_token.is_empty() and client.revision == 1,"Guest linking preserves revision")
	var recovery: String = str(linked.get("recovery_code",""))
	check(recovery.length() == 64,"Recovery code delivered")
	var renewed: Dictionary = await client.renew()
	check(renewed.get("ok",false),"Refresh rotation")
	client.clear_session()
	var logged_in: Dictionary = await client.account("login","godot_test_27","godot-test-password")
	check(logged_in.get("ok",false) and int(client.snapshot.get("gems",0)) == 400,"Cross-session account restore")
	var improved: Dictionary = await client.action({"op":"upgrade","id":0,"kind":"level"})
	check(improved.get("ok",false) and int(client.snapshot["heroes"]["0"]["level"]) == 3,"Remote upgrade")
	var formation: Dictionary = await client.action({"op":"formation","ids":[0,1,2,3]})
	check(formation.get("ok",false),"Remote formation")
	var before_gold: int = int(client.snapshot["gold"])
	var before_revision: int = client.revision
	var day: int = int(client.snapshot["daily_day"])
	var mission: Dictionary = await client.action({"op":"claim_daily","index":1,"day":day})
	check(mission.get("ok",false),"Remote mission HTTP result: " + str(mission.get("error","ok")))
	check(client.revision == before_revision + 1,"Remote mission advances revision once")
	check(int(client.snapshot["gold"]) == before_gold + 30,"Remote mission grants exactly 30 gold")
	var claims: Array = client.snapshot["daily_claimed"]
	check(1 in claims,"Remote mission membership: " + str(claims))
	if not claims.is_empty():
		check(typeof(claims[0]) == TYPE_INT,"Claim IDs normalized to int")
	var duplicate: Dictionary = await client.action({"op":"claim_daily","index":1,"day":day})
	check(not duplicate.get("ok",false) and duplicate.get("error","") == "invalid_daily_claim","Duplicate mission rejected")
	var confirmed: Dictionary = await client.refresh()
	check(confirmed.get("ok",false) and 1 in client.snapshot["daily_claimed"] and int(client.snapshot["gold"]) == before_gold + 30,"Claim persisted on refresh without duplicate reward")
	var battle: Dictionary = await client.action({"op":"battle","stage":1})
	check(battle.get("ok",false) and not client.snapshot["records"].is_empty(),"Remote battle record")
	var replay: Variant = battle.get("result",{}).get("waves")
	check(preload("res://combat_replay.gd").valid_bundle(replay),"Server replay protocol validated")
	var locked: Dictionary = await client.action({"op":"challenge","mode":"tower","index":1})
	check(locked.get("error","") == "locked_challenge","Cloud tower gated")
	var multi: Dictionary = await client.action({"op":"summon_multi"})
	check(multi.get("error","") == "insufficient_crystals","Multi-summon rejects insufficient funds")
	var live_content: Dictionary = await client.refresh_live()
	check(live_content.get("ok",false) and not client.live_catalog.is_empty(),"Live catalog sync")
	var login_before: int = int(client.snapshot["gems"])
	var login_args: Dictionary = {"op":"login_claim","day":int(client.live_catalog["day"]),"catalog_version":int(client.live_catalog["version"])}
	var login_reward: Dictionary = await client.action(login_args)
	check(login_reward.get("ok",false) and int(client.snapshot["gems"])==login_before+int(client.live_catalog["login_reward"]["gems"]),"Daily presence reward")
	var again: Dictionary = await client.action(login_args)
	check(again.get("error","")=="invalid_login_claim","Daily presence cannot duplicate")
	var social: Dictionary = await client.refresh_social()
	check(social.get("ok",false) and client.social.get("registered",false) and not client.social.get("enabled",true),"Social opt-in default")
	var joined: Dictionary = await client.action({"op":"social_join","nickname":"Godot Star"})
	check(joined.get("ok",false),"Social opt-in")
	await client.refresh_social()
	check(client.social.get("enabled",false),"Social profile loaded")
	var defense: Dictionary = await client.action({"op":"defense_set","ids":[1,0,2,3]})
	check(defense.get("ok",false),"Server defense snapshot")
	await client.refresh_social()
	check(client.social.get("arena",{}).get("defense",[]).size()==4,"Published defense")
	var logged_out: Dictionary = await client.sign_out()
	check(logged_out.get("ok",false),"Session revocation")
	client.clear_session()
	client.queue_free()
	await process_frame
	print("Live client test failures: ",failures)
	quit(1 if failures else 0)

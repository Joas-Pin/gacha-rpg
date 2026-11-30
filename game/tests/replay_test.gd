extends SceneTree
const Battle = preload("res://battle.gd")
const Replay = preload("res://combat_replay.gd")
var failures: int = 0
func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var sim = Battle.new()
	check(sim.reset([0,1,2,3],[8,8,8,8],1,[2,2,2,2],[0,0,0,0],123),"Fixture battle")
	var wave: Dictionary = Replay.record(sim,"campaign",1,1)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(wave))
	check(Replay.valid_bundle([parsed]),"Wire replay valid")
	var model = Battle.new()
	for i in range(parsed["frames"].size()):
		Replay.apply(model,parsed,i)
	check(model.outcome == sim.outcome and model.history == sim.history,"Replay matches outcome and log")
	for i in range(8):
		for field in Replay.FIELDS:
			check(model.units[i][field] == sim.units[i][field],"Final unit state: " + field)
	var invalid: Dictionary = parsed.duplicate(true)
	invalid["frames"][0]["state"][0][0] = -1
	check(not Replay.valid_wave(invalid),"Reject corrupt HP")
	invalid = parsed.duplicate(true)
	invalid["version"] = 99
	check(not Replay.valid_wave(invalid),"Reject unknown version")
	var pvp = Battle.new()
	var allies: Array = sim.units.slice(0,4)
	# Build fresh heroes (not final combat state).
	var fresh = Battle.new()
	fresh.reset([0,1,2,3],[8,8,8,8],1,[2,2,2,2],[0,0,0,0],42)
	allies = fresh.units.slice(0,4)
	check(pvp.reset_pvp(allies,allies,99),"Arena initializes both sides")
	check(pvp.units[0]["hp"]==pvp.units[4]["hp"] and pvp.units[0]["atk"]==pvp.units[4]["atk"],"Symmetric arena attributes")
	var arena_wave: Dictionary = Replay.record(pvp,"arena",1,1)
	check(Replay.valid_bundle([JSON.parse_string(JSON.stringify(arena_wave))]),"Arena wire replay")
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "user://replay-test.cfg"
	scene.muted = true
	root.add_child(scene)
	await process_frame
	var before: String = scene.profile.export_code()
	scene.live.snapshot = {"gold":999,"gems":500,"stage":1}
	scene.live.revision = 2
	scene._cloud_page("campaign")
	scene.cloud_result = {"waves":[parsed]}
	scene._start_cloud_replay()
	check(scene.replay_online and scene.page=="battle","Premium arena replay opens")
	scene.timer.stop()
	scene._pause()
	var pos: int = scene.replay_frame
	scene._tick()
	check(scene.replay_frame==pos,"Paused replay does not advance")
	scene._pause()
	scene.timer.stop()
	scene._speed()
	check(scene.speed==2,"Replay speed")
	scene.timer.stop()
	scene._set_motion(true)
	for i in range(parsed["frames"].size()):
		scene._tick()
	check(not scene.running and scene.battle.outcome==sim.outcome,"Replay ends with server outcome")
	check(scene.profile.export_code()==before and scene.live.revision==2 and int(scene.live.snapshot["gold"])==999,"Replay never grants rewards or changes profiles")
	scene._leave_battle()
	check(scene.page=="cloud" and not scene.replay_online,"Replay returns to cloud")
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://replay-test.cfg.settings"))
	print("Replay test failures: ",failures)
	quit(1 if failures else 0)

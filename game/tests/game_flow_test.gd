extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "user://game-flow-test.cfg"
	scene.muted = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path))
	root.add_child(scene)
	await process_frame
	check(scene.page == "campaign", "Campaign is initial screen")
	scene._collection()
	check(scene.page == "collection", "Collection screen")
	var old_level: int = scene.profile.heroes[0]["level"]
	scene._upgrade("level")
	check(scene.profile.heroes[0]["level"] == old_level + 1, "UI upgrades owned hero")
	scene._summon_page()
	var gems: int = scene.profile.gems
	scene._summon(1)
	check(scene.profile.gems == gems - 100, "UI summon charges crystals")
	scene._choose_stage(1)
	check(scene.page == "formation" and scene.picks.size() == 4, "Formation screen")
	for i in range(4):
		scene.profile.heroes[i]["level"] = 20
	scene._start()
	check(scene.page == "battle" and scene.labels.size() == 8, "Battle screen")
	scene.timer.stop()
	var steps: int = 0
	while scene.running and steps < 400:
		scene._tick()
		steps += 1
	check(scene.battle.outcome == "Vitória" and scene.profile.cleared >= 1, "Auto battle awards campaign clear")
	var after: int = scene.profile.gold
	scene._tick()
	check(scene.profile.gold == after, "No double reward")
	scene._campaign()
	check(scene.page == "campaign", "Return to campaign")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path))
	scene.queue_free()
	await process_frame
	print("Game flow test failures: ", failures)
	quit(1 if failures else 0)

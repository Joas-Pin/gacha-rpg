extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _capture(path: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(path) != OK:
		push_error("Screenshot failed: " + path)
		quit(1)

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var folder: String = args[0]
	root.size = Vector2i(960, 540)
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "user://capture-preview.cfg"
	scene.muted = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path))
	root.add_child(scene)
	await process_frame
	await _capture(folder + "/01-campanha.png")
	scene._collection()
	await _capture(folder + "/02-colecao.png")
	scene._summon_page()
	await _capture(folder + "/03-invocacao.png")
	scene.profile.heroes[4] = {"level":2,"gear":0,"rank":0,"shards":0}
	scene.profile.heroes[10] = {"level":2,"gear":0,"rank":0,"shards":0}
	scene.profile.set_team([10,0,4,2])
	scene._formation()
	await _capture(folder + "/04-formacao.png")
	scene._start()
	scene.timer.stop()
	await _capture(folder + "/05-batalha.png")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path))
	quit(0)

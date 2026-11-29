extends SceneTree
const Sound = preload("res://sound.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	for id in ["astra", "nyx", "helios"]:
		var tex := load("res://assets/sprites/%s.webp" % id) as Texture2D
		check(tex != null and tex.get_width() >= 80 and tex.get_height() >= 100, "Anime sprite " + id)
	var s = Sound.new()
	root.add_child(s)
	await process_frame
	for theme in ["menu","battle","boss","summon"]:
		var stream: AudioStreamWAV = s._load_audio("music_" + theme)
		check(stream != null and stream.get_length() > 5.0, "Music " + theme)
	for cue in ["click","hit","critical","upgrade","summon_r","summon_sr","summon_ssr","ultimate_solar","ultimate_lunar","victory","defeat"]:
		var stream: AudioStreamWAV = s._load_audio("sfx_" + cue)
		check(stream != null and stream.get_length() > 0.05, "Cue " + cue)
	s.select_music("battle")
	s.unlock()
	check(s.playing_theme == "battle", "Battle music selected")
	s.toggle_music()
	check(not s.music_enabled, "Independent music mute")
	s.toggle_effects()
	check(not s.effects_enabled, "Independent effects mute")
	s.queue_free()
	await process_frame
	print("Media test failures: ", failures)
	quit(1 if failures else 0)

extends Node

var music: AudioStreamPlayer
var effects: AudioStreamPlayer
var music_enabled: bool = true
var effects_enabled: bool = true
var unlocked: bool = false
var desired: String = "menu"
var playing_theme: String = ""
var cache: Dictionary = {}

func _ready() -> void:
	music = AudioStreamPlayer.new()
	effects = AudioStreamPlayer.new()
	music.volume_db = -15
	effects.volume_db = -10
	add_child(music)
	add_child(effects)

func unlock() -> void:
	unlocked = true
	_sync()

func select_music(key: String) -> void:
	desired = key
	_sync()

func _load_audio(key: String) -> AudioStreamWAV:
	if cache.has(key):
		return cache[key] as AudioStreamWAV
	var path: String = "res://assets/audio/%s.wav" % key
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStreamWAV
	if stream != null:
		cache[key] = stream
	return stream

func _sync() -> void:
	if music == null or not unlocked or not music_enabled:
		return
	if playing_theme == desired and music.playing:
		return
	var stream := _load_audio("music_" + desired)
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	music.stream = stream
	music.play()
	playing_theme = desired

func cue(key: String) -> void:
	if not unlocked or not effects_enabled or effects == null:
		return
	var stream := _load_audio("sfx_" + key)
	if stream == null:
		return
	effects.stream = stream
	effects.play()

func toggle_music() -> void:
	music_enabled = not music_enabled
	if not music_enabled:
		music.stop()
	else:
		_sync()

func toggle_effects() -> void:
	effects_enabled = not effects_enabled
	if not effects_enabled:
		effects.stop()

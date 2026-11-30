extends Node

var music: AudioStreamPlayer
var effects: AudioStreamPlayer
var music_enabled: bool = true
var effects_enabled: bool = true
var unlocked: bool = false
var desired: String = "menu"
var playing_theme: String = ""
const MUSIC_CACHE_LIMIT = 2
const EFFECT_CACHE_LIMIT = 16
var cache: Dictionary = {}
var music_level: float = 0.5
var effects_level: float = 0.7

func _ready() -> void:
	music = AudioStreamPlayer.new()
	effects = AudioStreamPlayer.new()
	music.volume_db = -15
	effects.volume_db = -10
	add_child(music)
	add_child(effects)
	effects.max_polyphony = 3
	set_levels(music_level,effects_level)

func unlock() -> void:
	unlocked = true
	_sync()

func select_music(key: String) -> void:
	desired = key
	_sync()

func _load_audio(key: String) -> AudioStreamWAV:
	if cache.has(key):
		var cached := cache[key] as AudioStreamWAV
		# Refresh insertion order so frequently used sounds stay resident.
		cache.erase(key)
		cache[key] = cached
		return cached
	var path: String = "res://assets/audio/%s.wav" % key
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStreamWAV
	if stream != null:
		cache[key] = stream
		_trim_cache(key.begins_with("music_"))
	return stream

func _trim_cache(is_music: bool) -> void:
	var limit: int = MUSIC_CACHE_LIMIT if is_music else EFFECT_CACHE_LIMIT
	var matching: Array[String] = []
	for key in cache.keys():
		if str(key).begins_with("music_") == is_music:
			matching.append(str(key))
	while matching.size() > limit:
		cache.erase(matching.pop_front())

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

func set_levels(m: float, e: float) -> void:
	music_level = clampf(m,0.0,1.0)
	effects_level = clampf(e,0.0,1.0)
	if music != null:
		music.volume_db = -9.0 + linear_to_db(maxf(0.001,music_level))
	if effects != null:
		effects.volume_db = -7.0 + linear_to_db(maxf(0.001,effects_level))

extends SceneTree
const Sound = preload("res://sound.gd")
const Art = preload("res://art.gd")
const Roster = preload("res://roster.gd")
const Battle = preload("res://battle.gd")
const Rig = preload("res://astra_rig.gd")
const Cutout = preload("res://hero_cutout_rig.gd")
const Joint = preload("res://joint_pilot.gd")
const Motion = preload("res://character_motion.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	var hd: bool = OS.get_environment("ASTRAL_HD_ART") == "1"
	var enemy_hd: bool = OS.get_environment("ASTRAL_ENEMY_ART") == "1"
	var splash_hd: bool = OS.get_environment("ASTRAL_SPLASH_ART") == "1"
	var expansion: bool = OS.get_environment("ASTRAL_HERO_EXPANSION") == "1"
	var visual: bool = OS.get_environment("ASTRAL_VISUAL_ART") == "1"
	for id in ["astra", "nyx", "helios"]:
		var tex := load("res://assets/sprites/%s.webp" % id) as Texture2D
		check(tex != null and tex.get_width() >= 80 and tex.get_height() >= 100, "Anime sprite " + id)
	for row in Roster.HEROES:
		var hero_texture: Texture2D = Art.texture(row[0])
		check(hero_texture != null and hero_texture.get_width() >= 72 and hero_texture.get_height() >= 72, "Hero texture " + str(row[0]))
		var new_hero: bool = row[0] in ["aurel","seraphine"]
		if (expansion if new_hero else splash_hd):
			var splash: Texture2D = Art.splash(row[0])
			check(Art.has_splash(row[0]) and splash != null and splash.get_width() >= 350 and splash.get_height() >= 350, "New splash " + str(row[0]))
		if (expansion if new_hero else hd):
			check(ResourceLoader.exists("res://assets/sprites/%s.webp" % row[0]), "Individual hero art " + str(row[0]))
			check(hero_texture != null and hero_texture.get_width() >= 330 and hero_texture.get_height() >= 390, "Higher-resolution hero " + str(row[0]))
	for id in ["sentinel","specter","watcher","herald","boss_solar","boss_lunar","boss_eclipse"]:
		var texture: Texture2D = Art.texture(id)
		check(texture != null, "Enemy texture " + id)
		if enemy_hd:
			check(ResourceLoader.exists("res://assets/enemies/%s.webp" % id), "Anime enemy " + id)
			check(texture != null and texture.get_width() >= 380 and texture.get_height() >= 410, "Anime enemy resolution " + id)
	var battle = Battle.new()
	var stages: Array[int] = [4,8,12]
	var ids: Array[String] = ["boss_solar","boss_lunar","boss_eclipse"]
	for i in range(stages.size()):
		check(battle.reset([0,1,2,3],[2,2,2,2],stages[i]), "Boss encounter")
		check(battle.units[4]["id"] == ids[i], "Distinct boss ID")
		check(Art.background(stages[i]) != null and Art.location(stages[i]) == i, "Stage background")
		if hd:
			var bg: Texture2D = Art.background(stages[i])
			check(ResourceLoader.exists("res://assets/scenes/%d.webp" % i), "Illustrated stage asset")
			check(bg != null and bg.get_width() >= 780 and bg.get_height() >= 440, "Illustrated stage resolution")
	if splash_hd:
		check(Rig.available(), "Astra rig layers available")
		for part in Rig.PARTS:
			var layer := load("res://assets/rig/astra_%s.webp" % part) as Texture2D
			check(layer != null and layer.get_size() == Vector2(512,623), "Aligned rig layer " + part)
	for i in range(6):
		var icon: Texture2D = Art.relic(i)
		check(icon != null and icon.get_size() == Vector2(96,96),"Relic illustration")
	for mode in ["tower","survival","boss"]:
		var stage_art: Texture2D = Art.challenge_background(mode,12)
		check(stage_art != null and stage_art.get_size() == Vector2(960,540),"Challenge backdrop")
	if visual:
		for mode in ["tower","survival","boss"]:
			check(ResourceLoader.exists("res://assets/scenes/%s.webp" % mode),"Anime challenge illustration")
		for id in ["aurel","seraphine"]:
			check(Cutout.available(id),"Expanded cutout available")
			for part in Cutout.PARTS:
				var layer := load("res://assets/rig/%s_%s.webp" % [id,part]) as Texture2D
				check(layer != null and layer.get_size() == Vector2(512,640),"Aligned cutout layer")
			var rig := Cutout.new()
			rig.hero_id = id
			root.add_child(rig)
			rig.pose(1.0,-1.0)
			check(rig.layers.size() == 3 and is_equal_approx(rig.layers["cloth"].rotation_degrees,1.0) and is_equal_approx(rig.layers["blade"].rotation_degrees,-1.0),"Independent cutout pose")
			rig.rest()
			check(is_zero_approx(rig.cloth_angle) and is_zero_approx(rig.blade_angle),"Cutout rest")
			rig.queue_free()
	check(Motion.PROFILES.size() == Roster.HEROES.size(),"Individual motion coverage")
	for hero in Roster.HEROES:
		check(Motion.PROFILES.has(hero[0]),"Individual motion ID")
	if OS.get_environment("ASTRAL_PREMIUM_ART") == "1":
		check(Art.splash("aurel").get_size() == Vector2(1024,1024),"Independent premium splash")
		for id in ["kael","rune"]:
			check(Joint.available(id),"Joint pilot available")
			var joint := Joint.new()
			joint.hero_id = id
			root.add_child(joint)
			joint.size = Vector2(200,200)
			joint.pose(1.0)
			check(is_instance_valid(joint.joint) and joint.angle > 0.0,"Independent joint rotation")
			joint.rest()
			check(is_zero_approx(joint.angle),"Joint reset")
			var data: Array = Joint.DATA[id]
			var rect: Rect2 = data[1]
			check(joint.joint.texture.get_size() == rect.size,"Cropped moving texture")
			joint.queue_free()
	Art.thumbnails.clear()
	for row in Roster.HEROES:
		var thumb: Texture2D = Art.thumbnail(str(row[0]))
		check(thumb != null,"Thumbnail " + str(row[0]))
		if thumb != null and DisplayServer.get_name() != "headless":
			check(maxi(thumb.get_width(),thumb.get_height()) <= Art.THUMB_SIZE,"Thumbnail dimensions")
	var first_id: String = str(Roster.HEROES[0][0])
	var first_thumb: Texture2D = Art.thumbnails[first_id]
	check(Art.thumbnail(first_id) == first_thumb and Art.thumbnails.keys().back() == first_id,"Thumbnail reuse and recency")
	check(Art.thumbnails.size() <= Art.THUMB_LIMIT,"Thumbnail cache bound")
	Art.thumbnails.clear()
	# Release visual-test locals before the separate audio lifecycle finishes.
	await _test_audio()
	call_deferred("_finish")

func _test_audio() -> void:
	var s = Sound.new()
	root.add_child(s)
	await process_frame
	for theme in ["menu","battle","boss","summon","campaign","chronicle","endgame"]:
		var stream: AudioStreamWAV = s._load_audio("music_" + theme)
		check(stream != null and stream.get_length() > 14.0 and stream.stereo, "Music " + theme)
	for cue in ["click","hit","critical","upgrade","summon_r","summon_sr","summon_ssr","ultimate_solar","ultimate_lunar","victory","defeat","heal","shield","burn","dash","cast","guard","support","boss_intro"]:
		var stream: AudioStreamWAV = s._load_audio("sfx_" + cue)
		check(stream != null and stream.get_length() > 0.05, "Cue " + cue)
	for hero in Roster.HEROES:
		var cue: AudioStreamWAV = s._load_audio("sfx_ultimate_" + str(hero[0]))
		check(cue != null and cue.get_length() > 0.2,"Individual ultimate cue " + str(hero[0]))
	var music_keys: Array[String] = []
	var effect_keys: Array[String] = []
	for key in s.cache.keys():
		if str(key).begins_with("music_"):
			music_keys.append(str(key))
		else:
			effect_keys.append(str(key))
	check(music_keys.size() == Sound.MUSIC_CACHE_LIMIT and not s.cache.has("music_menu"),"Music cache eviction")
	check(effect_keys.size() == Sound.EFFECT_CACHE_LIMIT and not s.cache.has("sfx_click"),"Effect cache eviction")
	var recent: AudioStreamWAV = s._load_audio("music_chronicle")
	check(s._load_audio("music_chronicle") == recent,"Music cache reuse")
	s._load_audio("music_menu")
	check(s.cache.has("music_chronicle") and not s.cache.has("music_endgame"),"Music LRU recency")
	s.select_music("battle")
	s.unlock()
	# AudioStreamPlayer starts playback on a later frame. Do not start and
	# cancel it in the same frame: the dummy audio driver still owns playback.
	await process_frame
	await create_timer(0.15).timeout
	check(s.playing_theme == "battle" and s.music.playing, "Battle music selected")
	s.toggle_music()
	check(not s.music_enabled, "Independent music mute")
	s.toggle_effects()
	check(not s.effects_enabled, "Independent effects mute")
	# Let the audio mixer consume stop requests before releasing the streams.
	s.music.stop()
	s.effects.stop()
	await process_frame
	await create_timer(0.25).timeout
	check(not s.music.playing and not s.effects.playing, "Audio players stopped")
	s.music.stream = null
	s.effects.stream = null
	s.cache.clear()
	recent = null
	s.queue_free()
	await process_frame
	check(not is_instance_valid(s), "Audio node released")

func _finish() -> void:
	# Run outside the resource-owning coroutine and allow deferred destruction
	# and mixer cleanup to finish before SceneTree shutdown.
	await process_frame
	await create_timer(0.5).timeout
	print("Media test failures: ", failures)
	quit(1 if failures else 0)

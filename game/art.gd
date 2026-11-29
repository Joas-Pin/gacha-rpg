extends RefCounted
const ATLAS = preload("res://assets/sprites/remaining.webp")
const IDS = ["kael","lyra","rune","sol","iris","orion","vesta","selene","umbra"]
const LOCATIONS = ["Templo Solar","Santuário Lunar","Abismo do Eclipse"]

static func texture(id: String) -> Texture2D:
	var path: String = "res://assets/sprites/%s.webp" % id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var idx: int = IDS.find(id)
	if idx >= 0:
		var atlas := AtlasTexture.new()
		atlas.atlas = ATLAS
		atlas.region = Rect2((idx % 3) * 72, floori(float(idx) / 3.0) * 72, 72, 72)
		atlas.filter_clip = true
		return atlas
	path = "res://assets/enemies/%s.webp" % id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	path = "res://assets/enemies/%s.svg" % id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return load("res://assets/portraits/%s.svg" % id) as Texture2D

static func location(stage: int) -> int:
	return clampi(floori(float(stage - 1) / 4.0), 0, 2)

static func background(stage: int) -> Texture2D:
	var path: String = "res://assets/scenes/%d.webp" % location(stage)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return load("res://assets/scenes/%d.svg" % location(stage)) as Texture2D

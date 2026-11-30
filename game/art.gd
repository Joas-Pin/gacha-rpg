extends RefCounted
const ATLAS = preload("res://assets/sprites/remaining.webp")
const IDS = ["kael","lyra","rune","sol","iris","orion","vesta","selene","umbra"]
const LOCATIONS = ["Templo Solar","Santuário Lunar","Abismo do Eclipse"]
const THUMB_LIMIT = 24
const THUMB_SIZE = 112
static var thumbnails: Dictionary = {}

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

static func has_splash(id: String) -> bool:
	return ResourceLoader.exists("res://assets/splash/%s.webp" % id)

static func splash(id: String) -> Texture2D:
	var premium: String = "res://assets/premium/%s.webp" % id
	if ResourceLoader.exists(premium):
		return load(premium) as Texture2D
	if has_splash(id):
		return load("res://assets/splash/%s.webp" % id) as Texture2D
	return texture(id)

static func relic(index: int) -> Texture2D:
	return load("res://assets/relics/%d.svg" % index) as Texture2D

static func challenge_background(mode: String, stage: int) -> Texture2D:
	if mode in ["tower","survival","boss"]:
		var path: String = "res://assets/scenes/%s.webp" % mode
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
		return load("res://assets/scenes/%s.svg" % mode) as Texture2D
	return background(stage)

static func thumbnail(id: String) -> Texture2D:
	if thumbnails.has(id):
		var cached := thumbnails[id] as Texture2D
		thumbnails.erase(id)
		thumbnails[id] = cached
		return cached
	var source: Texture2D = texture(id)
	var result: Texture2D = source
	# Dummy renderer cannot reliably read back texture pixels.
	if source != null and DisplayServer.get_name() != "headless":
		var image: Image = source.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			if not image.is_compressed():
				var factor: float = minf(1.0,float(THUMB_SIZE)/maxi(image.get_width(),image.get_height()))
				if factor < 1.0:
					image.resize(maxi(1,roundi(image.get_width()*factor)),maxi(1,roundi(image.get_height()*factor)),Image.INTERPOLATE_LANCZOS)
					result = ImageTexture.create_from_image(image)
	if result == null:
		return null
	if thumbnails.size() >= THUMB_LIMIT:
		thumbnails.erase(thumbnails.keys()[0])
	thumbnails[id] = result
	return result

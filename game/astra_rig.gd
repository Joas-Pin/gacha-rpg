extends Control
## Pilot cutout rig. The visible upper lance and outer hair/ribbons are separate
## textures; the torso and lower shaft remain part of the base illustration.
const PARTS = ["base","hair","lance"]
var layers: Dictionary = {}
var hair_angle: float = 0.0
var lance_angle: float = 0.0

static func available() -> bool:
	for part in PARTS:
		if not ResourceLoader.exists("res://assets/rig/astra_%s.webp" % part):
			return false
	return true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in PARTS:
		var p := TextureRect.new()
		p.texture = load("res://assets/rig/astra_%s.webp" % part) as Texture2D
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layers[part] = p
	resized.connect(_pivots)
	_pivots()

func _pivots() -> void:
	if layers.size() != 3:
		return
	var source := Vector2(512,623)
	var factor: float = minf(size.x/source.x,size.y/source.y)
	var margin: Vector2 = (size-source*factor)*0.5
	layers["hair"].pivot_offset = margin+Vector2(185,133)*factor
	layers["lance"].pivot_offset = margin+Vector2(376,235)*factor

func pose(hair: float, lance: float) -> void:
	hair_angle = clampf(hair,-2.0,2.0)
	lance_angle = clampf(lance,-2.5,2.5)
	if layers.size() == 3:
		layers["hair"].rotation_degrees = hair_angle
		layers["lance"].rotation_degrees = lance_angle

func rest() -> void:
	pose(0.0,0.0)

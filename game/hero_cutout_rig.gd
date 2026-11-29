extends Control
## Conservative cutout pilot: outer cloth/hair and blade tip, not a skeletal rig.
const PARTS = ["base","cloth","blade"]
const PIVOTS = {
	"aurel":[Vector2(131,259),Vector2(427,345)],
	"seraphine":[Vector2(163,206),Vector2(132,453)]
}
var hero_id: String = ""
var layers: Dictionary = {}
var cloth_angle: float = 0.0
var blade_angle: float = 0.0

static func available(id: String) -> bool:
	if not PIVOTS.has(id):
		return false
	for part in PARTS:
		if not ResourceLoader.exists("res://assets/rig/%s_%s.webp" % [id,part]):
			return false
	return true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not available(hero_id):
		return
	for part in PARTS:
		var layer := TextureRect.new()
		layer.texture = load("res://assets/rig/%s_%s.webp" % [hero_id,part]) as Texture2D
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layers[part] = layer
	resized.connect(_pivots)
	_pivots()

func _pivots() -> void:
	if layers.size() != 3:
		return
	var source := Vector2(512,640)
	var scale_factor: float = minf(size.x/source.x,size.y/source.y)
	var margin: Vector2 = (size-source*scale_factor)*0.5
	layers["cloth"].pivot_offset = margin+PIVOTS[hero_id][0]*scale_factor
	layers["blade"].pivot_offset = margin+PIVOTS[hero_id][1]*scale_factor

func pose(cloth: float,blade: float) -> void:
	cloth_angle = clampf(cloth,-1.3,1.3)
	blade_angle = clampf(blade,-1.4,1.4)
	if layers.size() == 3:
		layers["cloth"].rotation_degrees = cloth_angle
		layers["blade"].rotation_degrees = blade_angle

func rest() -> void:
	pose(0.0,0.0)

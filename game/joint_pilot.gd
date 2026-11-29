extends Control
# Real visible cutout only. No reconstruction of hidden anatomy.
const DATA = {
	"kael":[Vector2(379,396),Rect2(139,127,41,95),Vector2(156,142),2.0],
	"rune":[Vector2(378,398),Rect2(259,1,119,103),Vector2(315,52),5.0]
}
var hero_id: String = ""
var base: TextureRect
var joint: TextureRect
var angle: float = 0.0

static func available(id: String) -> bool:
	return DATA.has(id) and ResourceLoader.exists("res://assets/rig/%s_base_v022.webp" % id) and ResourceLoader.exists("res://assets/rig/%s_joint_v022.webp" % id)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not available(hero_id):
		return
	base = TextureRect.new()
	base.texture = load("res://assets/rig/%s_base_v022.webp" % hero_id) as Texture2D
	base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	base.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joint = TextureRect.new()
	joint.texture = load("res://assets/rig/%s_joint_v022.webp" % hero_id) as Texture2D
	joint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	joint.stretch_mode = TextureRect.STRETCH_SCALE
	joint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joint)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if not is_instance_valid(joint):
		return
	var data: Array = DATA[hero_id]
	var source: Vector2 = data[0]
	var rect: Rect2 = data[1]
	var pivot: Vector2 = data[2]
	var factor: float = minf(size.x/source.x,size.y/source.y)
	var margin: Vector2 = (size-source*factor)*0.5
	joint.position = margin+rect.position*factor
	joint.size = rect.size*factor
	joint.pivot_offset = (pivot-rect.position)*factor

func pose(value: float) -> void:
	angle = clampf(value,-1.0,1.0)*float(DATA[hero_id][3])
	if is_instance_valid(joint):
		joint.rotation_degrees = angle

func rest() -> void:
	pose(0.0)

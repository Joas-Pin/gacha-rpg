extends Control
## A shared, responsive stage rather than two card grids.
const SLOT_RECTS = [
	Rect2(0.265,0.045,0.215,0.445), Rect2(0.275,0.490,0.215,0.510),
	Rect2(0.035,0.045,0.215,0.445), Rect2(0.045,0.490,0.215,0.510),
	Rect2(0.520,0.045,0.215,0.445), Rect2(0.510,0.490,0.215,0.510),
	Rect2(0.750,0.045,0.215,0.445), Rect2(0.740,0.490,0.215,0.510)
]

static func slot_rect(id: int) -> Rect2:
	return SLOT_RECTS[id]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	for id in range(8):
		var rect: Rect2 = SLOT_RECTS[id]
		var center: Vector2 = (rect.position+Vector2(rect.size.x*0.5,rect.size.y))*size-Vector2(0,40)
		var radius: Vector2 = Vector2(size.x*0.066,8 if id%2==0 else 11)
		var points := PackedVector2Array()
		for i in range(40):
			var angle: float = TAU*float(i)/40.0
			points.append(center+Vector2(cos(angle),sin(angle))*radius)
		draw_colored_polygon(points,Color("#070D1A88"))
		var tint: Color = Color("#F4C66B66") if id<4 else Color("#B39AF366")
		points.append(points[0])
		draw_polyline(points,tint,1.0,true)

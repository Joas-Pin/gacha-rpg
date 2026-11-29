extends Control
## Independent magical accessory layers, not body/limb cutouts.
const STYLES = {
	"Atacante": "blade", "Assassino": "blade", "Guardião": "shield",
	"Mago": "orb", "Suporte": "orb"
}
var tint: Color = Color("#F4C66B")
var role: String = "Atacante"
var phase: float = 0.0
var emphasis: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func pose(time: float, attacking: bool) -> void:
	phase = time
	emphasis = 1.0 if attacking else 0.0
	queue_redraw()

func rest() -> void:
	phase = 0.0
	emphasis = 0.0
	queue_redraw()

func _draw() -> void:
	if size.y < 12:
		return
	var center := size * Vector2(0.5,0.55)
	var r: float = minf(size.x,size.y)*0.32
	var c := tint
	c.a = 0.24+emphasis*0.28
	var style: String = STYLES.get(role,"orb")
	for i in range(2):
		var angle: float = phase*1.4+float(i)*PI
		var p: Vector2 = center+Vector2(cos(angle)*r,sin(angle)*r*0.68)
		match style:
			"blade":
				var d := Vector2.from_angle(angle)
				draw_line(p-d*5,p+d*5,c,1.5,true)
			"shield":
				draw_arc(p,4,0,TAU,12,c,1.4,true)
			_:
				draw_circle(p,2.5,c)
				draw_arc(p,5,0,TAU,12,c,1.0,true)

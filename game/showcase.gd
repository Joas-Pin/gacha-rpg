extends Control
## Decorative stage shared by home, collection, and summoning.
var tint: Color = Color("#F4C66B")
var animated: bool = true
var phase: float = 0.0
var accumulator: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	set_process(animated)

func _process(delta: float) -> void:
	accumulator += delta
	if accumulator >= 0.033:
		phase += accumulator
		accumulator = 0.0
		queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * Vector2(0.5,0.47)
	var radius: float = minf(size.x,size.y)*0.44
	if radius < 1.0:
		return
	for i in range(9):
		var glow: Color = tint
		glow.a = 0.018
		draw_circle(center,radius*(0.45+float(i)*0.085),glow)
	var line: Color = tint
	line.a = 0.35
	for i in range(3):
		draw_arc(center,radius*(0.72+float(i)*0.13),0,TAU,72,line,1.0,true)
	for i in range(12):
		var angle: float = TAU*float(i)/12.0+phase*0.12
		var direction: Vector2 = Vector2.from_angle(angle)
		var p: Vector2 = center+direction*radius
		draw_line(p-direction*5,p+direction*5,line,2.0,true)
		draw_circle(center+direction*radius*0.82,2.0,line)
	for i in range(28):
		var p: Vector2 = Vector2(fposmod(float(i)*0.618,1.0),fposmod(float(i)*0.413,1.0))*size
		var star: Color = tint
		star.a = 0.12+0.16*(0.5+0.5*sin(phase*1.5+float(i)))
		draw_circle(p,1.0 if i%4 else 2.0,star)

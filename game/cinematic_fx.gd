extends Control
## Purely decorative; never drives the battle timer or economy.
var tint: Color = Color("#F4C66B")
var mode: String = "ultimate"
var elapsed: float = 0.0
var duration: float = 0.55

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	elapsed = minf(duration,elapsed+delta)
	queue_redraw()
	if elapsed >= duration:
		set_process(false)

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x,size.y)*0.36
	var t: float = clampf(elapsed/maxf(duration,0.01),0.0,1.0)
	var c: Color = tint
	c.a = 0.40 * (1.0-t*0.65)
	if mode != "portal":
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.025,0.035,0.08,0.34*(1.0-t)),true)
	for ring in range(3):
		draw_arc(center,radius*(0.70+ring*0.16+t*0.10),0.0,TAU,64,c,1.5,true)
	var count: int = 20 if mode == "portal" else 12
	for i in range(count):
		var angle: float = TAU*float(i)/count+t*0.55
		var dir: Vector2 = Vector2.from_angle(angle)
		var p: Vector2 = center+dir*radius*(0.76+0.42*t)
		draw_line(p-dir*7.0,p+dir*7.0,c,2.0,true)
		draw_circle(p,2.0,c)

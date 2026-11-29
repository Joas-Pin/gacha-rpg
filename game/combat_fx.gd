extends Control

var active: bool = false
var shield: bool = false
var alive: bool = true
var kind: String = ""
var tint: Color = Color.WHITE
var elapsed: float = 0.0
var duration: float = 0.3

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func state(is_active: bool, has_shield: bool, is_alive: bool) -> void:
	active = is_active
	shield = has_shield
	alive = is_alive
	queue_redraw()

func play(effect: String, color: Color, seconds: float = 0.3) -> void:
	kind = effect
	tint = color
	elapsed = 0.0
	duration = maxf(0.05, seconds)
	set_process(true)
	queue_redraw()

func clear() -> void:
	kind = ""
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		clear()
	else:
		queue_redraw()

func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x,size.y) * 0.38
	if active and alive:
		draw_arc(Vector2(center.x,size.y - 5.0),radius,0.0,PI,32,Color("#F4C66B99"),2.0,true)
	if shield and alive:
		draw_arc(center,radius,0.0,TAU,48,Color("#A6C8F5A0"),2.0,true)
	if kind.is_empty():
		return
	var t: float = clampf(elapsed / duration,0.0,1.0)
	var c: Color = tint
	c.a = (1.0-t)*0.85
	match kind:
		"heal", "shield", "ultimate":
			draw_arc(center,radius*(0.55+t*0.65),0.0,TAU,48,c,3.0,true)
			for i in range(8):
				var angle: float = TAU * float(i) / 8.0 + t * 0.45
				var p: Vector2 = center + Vector2.from_angle(angle) * radius * (0.7+t*0.6)
				draw_circle(p,2.0+(1.0-t)*2.0,c)
		"hit", "critical", "burn":
			var reach: float = radius*(0.65+t*0.45)
			draw_line(center+Vector2(-reach,reach),center+Vector2(reach,-reach),c,4.0 if kind == "critical" else 2.0,true)
			for i in range(6):
				var angle: float = TAU*float(i)/6.0
				var dir: Vector2 = Vector2.from_angle(angle)
				draw_line(center+dir*reach*0.35,center+dir*reach,c,2.0,true)

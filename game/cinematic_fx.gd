extends Control
## Purely decorative; never drives the battle timer or economy.
var tint: Color = Color("#F4C66B")
var mode: String = "ultimate"
var particle_count: int = 12
var spin: float = 0.8
var elapsed: float = 0.0
var duration: float = 0.55
var boss_intro: bool = false
var sigil_points: int = 6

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
	var envelope: float = sin(PI*clampf(t,0.0,1.0))
	c.a = 0.20 + 0.30*envelope
	if mode != "portal":
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.025,0.035,0.08,0.34*(1.0-t)),true)
	if mode != "portal":
		var streak: Color = tint
		streak.a = 0.18 * envelope
		for i in range(7):
			var y: float = size.y*(0.06+float(i)*0.14)
			var shift: float = size.x*t*0.14
			draw_line(Vector2(-40+shift,y+80),Vector2(size.x+40+shift,y-80),streak,1.5 if i%2 == 0 else 3.0,true)
	var halo: Color = tint
	halo.a = 0.018 * envelope
	for j in range(4):
		draw_circle(center,radius*(0.78+float(j)*0.12),halo)
	for ring in range(3):
		draw_arc(center,radius*(0.70+ring*0.16+t*0.10),0.0,TAU,64,c,1.5,true)
	if mode != "portal" and not boss_intro:
		var vertices := PackedVector2Array()
		for i in range(sigil_points+1):
			var angle: float = TAU*float(i)/sigil_points+t*spin
			vertices.append(center+Vector2.from_angle(angle)*radius*(0.82+0.25*t))
		draw_polyline(vertices,Color(tint,0.44*envelope),2.0,true)
	if boss_intro:
		var edge: Color = Color(tint,0.55*envelope)
		var bar_height: float = 16.0+12.0*envelope
		draw_rect(Rect2(0,0,size.x,bar_height),Color("#080C18D9"))
		draw_rect(Rect2(0,size.y-bar_height,size.x,bar_height),Color("#080C18D9"))
		draw_line(Vector2(0,bar_height),Vector2(size.x,bar_height),edge,2.0,true)
		draw_line(Vector2(0,size.y-bar_height),Vector2(size.x,size.y-bar_height),edge,2.0,true)
	var count: int = 20 if mode == "portal" else particle_count
	for i in range(count):
		var angle: float = TAU*float(i)/count+t*spin
		var dir: Vector2 = Vector2.from_angle(angle)
		var p: Vector2 = center+dir*radius*(0.76+0.42*t)
		draw_line(p-dir*7.0,p+dir*7.0,c,2.0,true)
		draw_circle(p,2.0,c)

	match mode:
		"lance":
			var origin := center-Vector2(radius*1.5,radius*0.25)
			var finish := center+Vector2(radius*(0.5+t),radius*0.25)
			draw_line(origin,finish,c,7.0,true)
			draw_line(origin,finish,Color(1.0,0.94,0.82,c.a),2.0,true)
			for i in range(4):
				var pos: Vector2 = origin.lerp(finish,float(i+1)/5.0)
				draw_arc(pos,14.0+t*12.0,0,TAU,24,c,1.5,true)
		"slash":
			for i in range(3):
				var offset := Vector2(0,float(i-1)*38)
				draw_line(center+offset+Vector2(-radius,-radius*0.4),center+offset+Vector2(radius,radius*0.4),c,3.0,true)
		"barrier":
			var hex := PackedVector2Array()
			for i in range(7):
				hex.append(center+Vector2.from_angle(TAU*float(i)/6.0)*radius*1.12)
			draw_polyline(hex,c,3.0,true)
		"bloom","corona":
			for i in range(8):
				var angle: float = TAU*float(i)/8.0+t*spin
				draw_arc(center+Vector2.from_angle(angle)*radius*0.68,radius*0.32,0,TAU,24,c,2.0,true)
		"eclipse":
			draw_circle(center,radius*0.70,Color(0.035,0.025,0.07,0.72))
			draw_arc(center,radius*0.74,0,TAU,64,c,5.0,true)
		"rain","flame":
			for i in range(count):
				var x: float = size.x*(0.12+0.76*float(i)/maxf(1.0,count-1))
				var y: float = size.y*(0.22+0.50*t) if mode=="rain" else size.y*(0.76-0.50*t)
				draw_line(Vector2(x,y-24),Vector2(x+12,y+24),c,2.0,true)
		"wave":
			for j in range(3):
				var wave := PackedVector2Array()
				for i in range(41):
					wave.append(Vector2(size.x*float(i)/40.0,center.y+float(j-1)*30+sin(float(i)*0.25+t*5.0)*24))
				draw_polyline(wave,c,2.0,true)

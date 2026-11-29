extends Control

var active: bool = false
var shield: bool = false
var alive: bool = true
var kind: String = ""
var tint: Color = Color.WHITE
var elapsed: float = 0.0
var duration: float = 0.3
var feedback: Label
var trail: String = ""
var facing: float = 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback = Label.new()
	feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_theme_constant_override("outline_size",5)
	feedback.add_theme_color_override("font_outline_color",Color("#0B1020"))
	feedback.z_index = 3
	add_child(feedback)
	feedback.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	feedback.hide()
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
	trail = ""
	if is_instance_valid(feedback):
		feedback.hide()
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		clear()
	else:
		if feedback.visible:
			var t: float = elapsed/duration
			feedback.offset_top = 8.0-22.0*t
			feedback.modulate.a = 1.0 if t < 0.55 else (1.0-t)/0.45
		queue_redraw()

func show_delta(hp: int, armor: int, critical: bool, seconds: float) -> void:
	if hp == 0 and armor == 0:
		return
	var parts := PackedStringArray()
	if hp != 0:
		parts.append(("%+d HP" % hp)+("!" if critical and hp < 0 else ""))
	if armor != 0:
		parts.append("%+d ESC" % armor)
	feedback.text = " / ".join(parts)
	feedback.add_theme_font_size_override("font_size",21 if critical else 16)
	feedback.add_theme_color_override("font_color",Color("#52D4A5") if hp > 0 else (Color("#FFE2A1") if hp < 0 and critical else (Color("#FF9A84") if hp < 0 else Color("#A6C8F5"))))
	feedback.offset_top = 8.0
	feedback.modulate.a = 1.0
	feedback.show()
	duration = maxf(0.05,seconds)
	elapsed = 0.0
	set_process(true)

func strike(style: String, direction: float, color: Color, seconds: float) -> void:
	trail = style
	facing = direction
	if kind.is_empty():
		tint = color
	duration = maxf(duration,seconds) if feedback.visible else maxf(0.05,seconds)
	elapsed = 0.0
	set_process(true)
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
	if kind.is_empty() and trail.is_empty():
		return
	var t: float = clampf(elapsed / duration,0.0,1.0)
	var c: Color = tint
	c.a = (1.0-t)*0.85
	if not trail.is_empty():
		var origin: Vector2 = center + Vector2(facing*radius*0.35,0)
		match trail:
			"slash","dash":
				for i in range(3):
					var shift := Vector2(-facing*float(i)*9.0,float(i-1)*8.0)
					var tail := Color(c,c.a*(1.0-float(i)*0.22))
					draw_line(origin+shift+Vector2(-facing*radius,-radius*0.35),origin+shift+Vector2(facing*radius*(0.5+t),radius*0.25),tail,3.0-float(i)*0.6,true)
			"guard":
				draw_arc(origin,radius*(0.8+t*0.3),-PI*0.65,PI*0.65,24,c,4.0,true)
			"cast","support":
				for i in range(6):
					var angle: float = TAU*float(i)/6.0+t*2.0
					var p: Vector2 = origin+Vector2.from_angle(angle)*radius*(0.5+t*0.55)
					draw_circle(p,3.0,c)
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

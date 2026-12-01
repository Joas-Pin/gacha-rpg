extends HBoxContainer
signal destination(key: String)
const Kit = preload("res://ui/themes/celestial_kit.gd")
const Art = preload("res://art.gd")
const Roster = preload("res://roster.gd")
const ORBIT = preload("res://assets/ui/celestial/orbit.svg")
var state: Dictionary = {}
var targets: Dictionary = {}
var hero: TextureRect
var halo: TextureRect
var elapsed: float = 0.0
var animated: bool = false

func configure(data: Dictionary) -> void:
	state = data.duplicate(true)

func _ready() -> void:
	var online: bool = bool(state.get("online",false))
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 174
	left.add_theme_constant_override("separation",7)
	add_child(left)
	var identity := _plate(left)
	_label(identity,str(state.get("name","Viajante")),18,Kit.GOLD)
	_label(identity,"JORNADA ONLINE" if online else "JORNADA OFFLINE",12,Kit.SILVER)
	_label(left,"CONSTELAÇÃO",12,Kit.GOLD)
	_action(left,"missions","Missões" + (" • !" if state.get("missions_ready",false) else ""))
	_action(left,"events" if online else "guide","Eventos" if online else "Guia do viajante")
	if online:
		_action(left,"social","Aliança")
	_action(left,"history","Histórico")
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	_action(left,"mode","Modo offline" if online else "Modo online")
	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.x = 220
	center.clip_contents = true
	add_child(center)
	halo = TextureRect.new()
	halo.texture = ORBIT
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(halo)
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.offset_bottom = -62
	var id: int = int(state.get("featured",0))
	var spec: Array = Roster.HEROES[id]
	hero = TextureRect.new()
	hero.texture = Art.texture(str(spec[0]))
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hero)
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.offset_top = 8
	hero.offset_bottom = -66
	var caption := PanelContainer.new()
	caption.add_theme_stylebox_override("panel",Kit.frame("panel"))
	center.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -60
	var row := HBoxContainer.new()
	caption.add_child(row)
	_action(row,"previous","‹",false).custom_minimum_size.x = 44
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var name := _label(title,str(spec[1]).to_upper(),18,Kit.GOLD)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rarity := _label(title,"EM DESTAQUE • " + str(Roster.RARITY[id]),12,Kit.SILVER)
	rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action(row,"next","›",false).custom_minimum_size.x = 44
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 224
	right.add_theme_constant_override("separation",7)
	add_child(right)
	var banner := _plate(right,"active")
	_label(banner,"PORTAL CELESTIAL",12,Kit.GOLD)
	var art := TextureRect.new()
	art.texture = Art.splash(str(spec[0]))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y = 70
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(art)
	_action(banner,"summon","Invocar heróis")
	var stretch := Control.new()
	stretch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(stretch)
	var journey := _plate(right,"panel")
	_label(journey,"CAPÍTULO I • CRÔNICAS",12,Kit.GOLD)
	_label(journey,"Fase %02d  |  %d/12" % [int(state["stage"]),int(state["cleared"])],18,Kit.SILVER)
	_label(journey,str(state["goal"]),13,Kit.SILVER).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_action(journey,"campaign","Continuar aventura",true)
	if online:
		var status := _label(right,str(state["status"]),12,Kit.SILVER)
		status.clip_text = true
		status.tooltip_text = str(state["status"])
		var controls := HBoxContainer.new()
		right.add_child(controls)
		_action(controls,"refresh","Sincronizar")
		if state.get("pending",false):
			_action(controls,"retry","Pendência").disabled = bool(state.get("busy",false)) or not bool(state.get("available",false))
	for key in targets:
		if online and state.get("busy",false):
			targets[key].disabled = true
		if online and not state.get("available",false) and key in ["campaign","summon","missions","events","social","history"]:
			targets[key].disabled = true
	set_animated(bool(state.get("animate",false)))

func _plate(parent: Container,kind: String = "panel") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Kit.frame(kind))
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",3)
	panel.add_child(content)
	return content

func _label(parent: Container,value: String,px: int,tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.clip_text = true
	parent.add_child(label)
	return label

func _action(parent: Container,key: String,value: String,active: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.decorate(button,key,active)
	if key in ["previous","next"]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.text = ""
		button.tooltip_text = "Herói anterior" if key == "previous" else "Próximo herói"
	button.pressed.connect(func(): destination.emit(key))
	parent.add_child(button)
	targets[key] = button
	return button

func set_animated(value: bool) -> void:
	animated = value
	set_process(value)
	if is_instance_valid(hero) and not value:
		hero.offset_top = 8
		hero.offset_bottom = -66
	if is_instance_valid(halo) and not value:
		halo.modulate.a = 1.0

func _process(delta: float) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(halo):
		return
	elapsed += delta
	var drift: float = sin(elapsed*1.3)*3.0
	hero.offset_top = 8+drift
	hero.offset_bottom = -66+drift
	halo.modulate.a = 0.84+0.16*cos(elapsed*0.8)

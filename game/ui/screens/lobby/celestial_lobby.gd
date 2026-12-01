extends HBoxContainer
signal destination(key: String)
const Kit = preload("res://ui/themes/celestial_kit.gd")
const Art = preload("res://art.gd")
const Roster = preload("res://roster.gd")
const ORBIT = preload("res://assets/ui/celestial/orbit.svg")
const PORTAL = preload("res://assets/ui/celestial/portal_banner.svg")
const FLOURISH = preload("res://assets/ui/celestial/name_flourish.svg")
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
	left.custom_minimum_size.x = 158
	left.add_theme_constant_override("separation",4)
	add_child(left)
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation",6)
	left.add_child(identity)
	var crest := TextureRect.new()
	crest.texture = Kit.icon("account")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size = Vector2(38,38)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(crest)
	var player := VBoxContainer.new()
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_child(player)
	_label(player,str(state.get("name","Viajante")),19,Kit.GOLD)
	_label(player,"ONLINE" if online else "OFFLINE",12,Kit.SILVER)
	_label(left,"CONSTELAÇÃO",11,Kit.GOLD)
	_flourish(left)
	_action(left,"missions","Missões" + ("  •" if state.get("missions_ready",false) else ""))
	if state.get("missions_ready",false):
		targets["missions"].add_theme_color_override("font_color",Kit.GOLD)
		targets["missions"].tooltip_text = "Há missão diária disponível para resgate."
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
	halo.offset_bottom = -48
	halo.modulate.a = 0.72
	var id: int = int(state.get("featured",0))
	var spec: Array = Roster.HEROES[id]
	hero = TextureRect.new()
	hero.texture = Art.texture(str(spec[0]))
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hero)
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.offset_top = -4
	hero.offset_bottom = -48
	var caption := VBoxContainer.new()
	caption.add_theme_constant_override("separation",0)
	center.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -53
	_flourish(caption)
	var row := HBoxContainer.new()
	caption.add_child(row)
	_action(row,"previous","‹",false).custom_minimum_size.x = 44
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var name := _label(title,str(spec[1]).to_upper(),24,Kit.GOLD)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rarity_color: Color = Kit.GOLD if Roster.RARITY[id] == "SSR" else (Kit.LUNAR if Roster.RARITY[id] == "SR" else Kit.SILVER)
	var rarity := _label(title,"EM DESTAQUE  •  " + str(Roster.RARITY[id]),11,rarity_color)
	rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action(row,"next","›",false).custom_minimum_size.x = 44
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 224
	right.add_theme_constant_override("separation",7)
	add_child(right)
	var banner := _plate(right,"panel")
	var art := TextureRect.new()
	art.texture = PORTAL
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y = 105
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(art)
	var portal_title := _label(banner,"PORTAL CELESTIAL",17,Kit.LUNAR)
	portal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action(banner,"summon","Invocar heróis",true)
	var stretch := Control.new()
	stretch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(stretch)
	var journey := _plate(right,"panel")
	_label(journey,"CAPÍTULO I • CRÔNICAS",12,Kit.GOLD)
	_label(journey,"Fase %02d" % int(state["stage"]),23,Kit.GOLD)
	var progress := ProgressBar.new()
	progress.max_value = 12
	progress.value = int(state["cleared"])
	progress.show_percentage = false
	progress.custom_minimum_size.y = 7
	journey.add_child(progress)
	_label(journey,"%d/12 concluídas" % int(state["cleared"]),11,Kit.SILVER)
	_action(journey,"campaign","Aventura",true).tooltip_text = str(state["goal"])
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

func _flourish(parent: Container) -> void:
	var image := TextureRect.new()
	image.texture = FLOURISH
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.custom_minimum_size.y = 9
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)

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
	if active:
		Kit.decorate(button,key,true)
		button.add_theme_constant_override("icon_max_width",28)
	else:
		Kit.sanctuary_action(button,key)
	if key in ["previous","next"]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.text = ""
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = "Herói anterior" if key == "previous" else "Próximo herói"
	button.pressed.connect(func(): destination.emit(key))
	parent.add_child(button)
	targets[key] = button
	return button

func set_animated(value: bool) -> void:
	animated = value
	set_process(value)
	if is_instance_valid(hero) and not value:
		hero.offset_top = -4
		hero.offset_bottom = -48
	if is_instance_valid(halo) and not value:
		halo.modulate.a = 0.72

func _process(delta: float) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(halo):
		return
	elapsed += delta
	var drift: float = sin(elapsed*1.3)*3.0
	hero.offset_top = -4+drift
	hero.offset_bottom = -48+drift
	halo.modulate.a = 0.66+0.12*cos(elapsed*0.8)

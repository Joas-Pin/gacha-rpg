extends HBoxContainer
signal destination(key: String)
const Kit = preload("res://ui/themes/celestial_kit.gd")
const Art = preload("res://art.gd")
const Roster = preload("res://roster.gd")
const AstraRig = preload("res://astra_rig.gd")
const Cutout = preload("res://hero_cutout_rig.gd")
const Joint = preload("res://joint_pilot.gd")
const Motion = preload("res://character_motion.gd")
const Breathe = preload("res://sprite_breathe.gdshader")
const ORBIT = preload("res://assets/ui/celestial/orbit.svg")
const PORTAL = preload("res://assets/ui/celestial/portal_banner.svg")
const FLOURISH = preload("res://assets/ui/celestial/name_flourish.svg")
var state: Dictionary = {}
var targets: Dictionary = {}
var hero: TextureRect
var halo: TextureRect
var elapsed: float = 0.0
var animated: bool = false
var show_splash: bool = false
var splash_available: bool = false
var hero_id: String = ""
var model_texture: Texture2D
var splash_texture: Texture2D
var rig
var caption: VBoxContainer
var name_label: Label
var rarity_label: Label
var art_area: Control
var shader_material: ShaderMaterial

func configure(data: Dictionary) -> void:
	state = data.duplicate(true)

func _ready() -> void:
	var online: bool = bool(state.get("online",false))
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 174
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
	_action(left,"events" if online else "guide","Eventos" if online else "Guia")
	if not online:
		targets["guide"].tooltip_text = "Guia do viajante"
	if online:
		_action(left,"social","Aliança")
	_action(left,"history","Histórico")
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	_action(left,"mode","Modo offline" if online else "Modo online")
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.custom_minimum_size.x = 220
	center.add_theme_constant_override("separation",2)
	add_child(center)
	art_area = Control.new()
	art_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_area.custom_minimum_size.y = 140
	art_area.clip_contents = true
	center.add_child(art_area)
	halo = TextureRect.new()
	halo.texture = ORBIT
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_area.add_child(halo)
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.modulate.a = 0.72
	var id: int = int(state.get("featured",0))
	var spec: Array = Roster.HEROES[id]
	hero_id = str(spec[0])
	model_texture = Art.texture(hero_id)
	splash_available = Art.has_splash(hero_id) or ResourceLoader.exists("res://assets/premium/%s.webp" % hero_id)
	if splash_available:
		splash_texture = Art.splash(hero_id)
	hero = TextureRect.new()
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_area.add_child(hero)
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.offset_left = 8
	hero.offset_right = -8
	hero.offset_top = 8
	hero.offset_bottom = -8
	var display := Button.new()
	display.text = "Splash art"
	Kit.sanctuary_action(display,"collection")
	display.custom_minimum_size = Vector2(156,44)
	display.add_theme_stylebox_override("normal",Kit.open_style(Color("#0B1020B0")))
	display.pressed.connect(func(): destination.emit("display"))
	art_area.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	display.offset_left = -156
	display.offset_bottom = 44
	targets["display"] = display
	# The caption occupies its own container row; art clipping never clips the text.
	caption = VBoxContainer.new()
	caption.add_theme_constant_override("separation",0)
	center.add_child(caption)
	_flourish(caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",2)
	caption.add_child(row)
	_action(row,"previous","‹",false).custom_minimum_size.x = 44
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("separation",0)
	row.add_child(title)
	name_label = _label(title,str(spec[1]).to_upper(),24,Kit.GOLD)
	name_label.clip_text = false
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rarity_color: Color = Kit.GOLD if Roster.RARITY[id] == "SSR" else (Kit.LUNAR if Roster.RARITY[id] == "SR" else Kit.SILVER)
	rarity_label = _label(title,"EM DESTAQUE  •  " + str(Roster.RARITY[id]),11,rarity_color)
	rarity_label.clip_text = false
	rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action(row,"next","›",false).custom_minimum_size.x = 44
	set_display(bool(state.get("splash",false)))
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

func set_display(splash: bool) -> void:
	show_splash = splash and splash_available
	if is_instance_valid(rig):
		hero.remove_child(rig)
		rig.queue_free()
	rig = null
	shader_material = null
	hero.material = null
	# Full-bleed artwork is owned by the root backdrop, not this art slot.
	hero.texture = null if show_splash else model_texture
	hero.visible = not show_splash
	halo.visible = not show_splash
	if not show_splash:
		if hero_id == "astra" and AstraRig.available():
			rig = AstraRig.new()
		elif Cutout.available(hero_id):
			rig = Cutout.new()
			rig.hero_id = hero_id
		elif Joint.available(hero_id):
			rig = Joint.new()
			rig.hero_id = hero_id
		if rig != null:
			hero.texture = null
			hero.add_child(rig)
			rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			shader_material = ShaderMaterial.new()
			shader_material.shader = Breathe
			hero.material = shader_material
	targets["display"].text = "Modelo 2D" if show_splash else "Splash art"
	targets["display"].disabled = not splash_available
	targets["display"].tooltip_text = ("Splash art indisponível para este herói" if not splash_available else ("Exibir modelo 2D animado" if show_splash else "Exibir ilustração splash art"))
	_reset_pose()
	set_process(animated and not show_splash)

func _reset_pose() -> void:
	elapsed = 0.0
	if not is_instance_valid(hero):
		return
	hero.scale = Vector2.ONE
	hero.rotation = 0.0
	hero.pivot_offset = hero.size * Vector2(0.5,0.88)
	if is_instance_valid(rig):
		rig.rest()
	if shader_material != null:
		shader_material.set_shader_parameter("motion",0.0)
		shader_material.set_shader_parameter("phase",0.0)
	if is_instance_valid(halo):
		halo.modulate.a = 0.72

func set_animated(value: bool) -> void:
	animated = value
	set_process(value and not show_splash)
	if not value:
		_reset_pose()

func _process(delta: float) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(halo):
		return
	elapsed += delta
	if show_splash:
		# Keep the full-bleed illustration static until a dedicated animated asset exists.
		return
	var idle: Vector3 = Motion.idle(hero_id,elapsed,0)
	hero.pivot_offset = hero.size * Vector2(0.5,0.88)
	hero.scale = Vector2(1.0+0.007*sin(elapsed*1.3),idle.y)
	hero.rotation = deg_to_rad(0.65*sin(elapsed*1.05))
	halo.modulate.a = 0.66+0.12*cos(elapsed*0.8)
	if shader_material != null:
		shader_material.set_shader_parameter("motion",0.019)
		shader_material.set_shader_parameter("phase",elapsed*2.1)
	if rig != null:
		if hero_id == "astra":
			rig.pose(1.8*sin(elapsed*2.2),1.4*sin(elapsed*1.3+0.6))
		elif Cutout.available(hero_id):
			rig.pose(1.2*sin(elapsed*2.0),1.1*sin(elapsed*1.2+0.4))
		else:
			rig.pose(0.6*sin(elapsed*1.8))

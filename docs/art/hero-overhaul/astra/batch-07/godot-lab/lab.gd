extends Node2D
## Animation review only: no gameplay, hitboxes, damage or authoritative motion.
@onready var rig = $Stage/AstraRig
var show_bones := false
var show_mesh := false
var clip_ids: Array = []
var active_id := ""
var picker: OptionButton
var slider: HSlider
var status: Label
var cue: Label
var play_button: Button
var finished := false

func _ready() -> void:
	_build_ui()
	var overlay = preload("res://bone_overlay.gd").new()
	overlay.name = "BoneOverlay"
	overlay.z_index = 1000
	overlay.lab = self
	add_child(overlay)
	rig.player.animation_finished.connect(_finished)
	_select(0)

func _label(box: VBoxContainer, title: String, size: int = 16) -> Label:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l

func _button(box: VBoxContainer, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(0, 38)
	b.pressed.connect(action)
	box.add_child(b)
	return b

func _build_ui() -> void:
	var header := Label.new()
	header.position = Vector2(30, 24)
	header.text = "ASTRAL  /  ASTRA V2  /  COMBAT LAB"
	header.add_theme_font_size_override("font_size", 25)
	header.modulate = Color("eacb85")
	$HUD.add_child(header)
	var panel := PanelContainer.new()
	panel.position = Vector2(915, 85)
	panel.size = Vector2(340, 770)
	$HUD.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 15)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	_label(box, "BATCH 07 | Combat", 22)
	_label(box, "11 clips nativos | 22 meshes\nVFX e fases de apresentação", 15)
	picker = OptionButton.new()
	for id in rig.combat["clips"]:
		clip_ids.append(id)
		picker.add_item(str(rig.combat["clips"][id]["label"]))
	picker.item_selected.connect(_select)
	box.add_child(picker)
	play_button = _button(box, "Espaço | Pausar", _toggle_play)
	_button(box, "R | Reiniciar clip", _restart)
	_button(box, "N | Próximo clip", func(): _select((picker.selected + 1) % clip_ids.size()))
	_label(box, "Timeline (arraste para inspecionar)")
	slider = HSlider.new()
	slider.min_value = 0.0
	slider.step = 0.001
	slider.custom_minimum_size.y = 32
	slider.value_changed.connect(_seek)
	box.add_child(slider)
	status = _label(box, "", 18)
	cue = _label(box, "", 16)
	_label(box, "Velocidade de reprodução")
	var speed := OptionButton.new()
	for title in ["0.25x", "0.5x", "1x", "1.5x"]:
		speed.add_item(title)
	speed.select(2)
	speed.item_selected.connect(func(index: int): rig.player.speed_scale = [0.25, 0.5, 1.0, 1.5][index])
	box.add_child(speed)
	_button(box, "B | Alternar ossos", func(): show_bones = not show_bones)
	_button(box, "M | Alternar malhas (CPU)", func(): show_mesh = not show_mesh)
	_label(box, "Protótipo visual. Costuras e anatomia oculta pendentes. Impactos são marcadores, não regras de combate.", 14)

func _select(index: int) -> void:
	if index < 0 or index >= clip_ids.size():
		return
	picker.select(index)
	active_id = str(clip_ids[index])
	slider.max_value = float(rig.combat["clips"][active_id]["duration"])
	_restart()

func _restart() -> void:
	if active_id.is_empty():
		return
	finished = false
	rig.play_combat(active_id)
	slider.set_value_no_signal(0.0)
	_refresh(0.0)

func _toggle_play() -> void:
	if active_id.is_empty():
		return
	if finished:
		_restart()
	elif rig.player.is_playing():
		rig.player.pause()
	else:
		rig.player.play(StringName("combat/" + active_id))
	_refresh(slider.value)

func _seek(value: float) -> void:
	if active_id.is_empty():
		return
	if finished:
		rig.play_combat(active_id)
	finished = false
	rig.player.pause()
	rig.player.seek(value, true, true)
	_refresh(value)

func _finished(name: StringName) -> void:
	if str(name) == "combat/" + active_id:
		finished = true
		slider.set_value_no_signal(slider.max_value)
		_refresh(slider.max_value)

func _refresh(t: float) -> void:
	var c: Dictionary = rig.combat["clips"][active_id]
	status.text = "%.3f / %.2f s" % [t, float(c["duration"])]
	var phase := ""
	for event in c["cues"]:
		if t + 0.0001 >= float(event["t"]):
			phase = str(event["name"])
	cue.text = "Fase: " + phase
	play_button.text = "Espaço | Pausar" if rig.player.is_playing() else "Espaço | Reproduzir"

func _process(_delta: float) -> void:
	if not active_id.is_empty() and rig.player.is_playing() and not finished:
		var t: float = rig.player.current_animation_position
		slider.set_value_no_signal(t)
		_refresh(t)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE: _toggle_play()
		KEY_R: _restart()
		KEY_N: _select((picker.selected + 1) % clip_ids.size())
		KEY_B: show_bones = not show_bones
		KEY_M: show_mesh = not show_mesh

func _draw() -> void:
	draw_rect(Rect2(24, 76, 875, 790), Color("171622"), true)
	for x in range(30, 900, 48):
		draw_line(Vector2(x, 85), Vector2(x, 850), Color(0.4, 0.35, 0.55, 0.12))
	for y in range(90, 850, 48):
		draw_line(Vector2(30, y), Vector2(898, y), Color(0.4, 0.35, 0.55, 0.12))

extends Node2D
## Manual diagnostic laboratory; deliberately isolated from Astral gameplay.
@onready var rig = $Stage/AstraRig
@onready var stage: Node2D = $Stage
var show_bones: bool = false
var show_mesh: bool = false
var stress_index: int = 0
var case_index: int = 8
var state: Label
var angle_label: Label
var angle: float = -115.0

func _ready() -> void:
	_build_ui()
	_apply_case(8)
	_ensure_overlay()

func _button(box: VBoxContainer, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(0, 35)
	button.pressed.connect(action)
	box.add_child(button)

func _label(box: VBoxContainer, title: String, font_size: int = 16) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label

func _build_ui() -> void:
	var header := Label.new()
	header.position = Vector2(30, 24)
	header.text = "ASTRAL  /  ASTRA V2  /  MESH LAB"
	header.add_theme_font_size_override("font_size", 25)
	header.modulate = Color("eacb85")
	$HUD.add_child(header)
	var panel := PanelContainer.new()
	panel.position = Vector2(925, 85)
	panel.size = Vector2(330, 780)
	$HUD.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 15)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	_label(box, "BATCH 06 | Mesh", 21)
	_label(box, "29 ossos / 41 camadas\n22 meshes com pesos. QA visual pendente.")
	state = _label(box, "", 17)
	_button(box, "1  Repouso desarmado", func(): _rest())
	_button(box, "2  Guarda combinada", func(): _apply_case(8))
	_button(box, "3  Idle de diagnostico", func(): _clip("idle_lab"))
	_button(box, "4  Ataque de diagnostico", func(): _clip("attack_lab"))
	_button(box, "5  Transicao para guarda", func(): _clip("guard_lab"))
	_button(box, "N  Proximo teste FK", func(): _apply_case((case_index + 1) % rig.spec["cases"].size()))
	_button(box, "W  Alternar espada / mao", func(): rig.set_armed(not rig.armed))
	_button(box, "B  Alternar ossos", func(): show_bones = not show_bones)
	angle_label = _label(box, "Angulo local da arma: -115 graus")
	_button(box, "Q  Diminuir angulo em 5 graus", func(): _adjust(-5.0))
	_button(box, "E  Aumentar angulo em 5 graus", func(): _adjust(5.0))
	_button(box, "R  Restaurar angulo V2", func(): _restore_angle())
	_button(box, "M  Alternar malhas (CPU)", func(): show_mesh = not show_mesh)
	_button(box, "S  Teste de deformacao", func(): _stress())
	_label(box, "A anatomia oculta e as costuras ainda exigem revisao. Os clips sao testes, nao animacoes finais.", 15)

func _stress() -> void:
	var names: Array = rig.spec["stress_cases"].keys()
	var name: String = str(names[stress_index % names.size()])
	stress_index += 1
	rig.apply_pose(rig.spec["stress_cases"][name])
	rig.set_armed(false)
	state.text = "Stress: " + name

func _rest() -> void:
	rig.reset_pose()
	rig.set_armed(false)
	state.text = "Repouso desarmado"

func _apply_case(index: int) -> void:
	case_index = index
	var test_case: Dictionary = rig.spec["cases"][index]
	rig.apply_pose(test_case["angles_deg"])
	rig.set_armed(true)
	state.text = "FK: " + str(test_case["name"])

func _clip(name: String) -> void:
	rig.set_armed(true)
	rig.play_clip(name)
	state.text = "Clip: " + name

func _adjust(delta: float) -> void:
	angle = clampf(angle + delta, -180.0, -20.0)
	rig.set_weapon_angle(angle)
	angle_label.text = "Angulo local da arma: %.0f graus" % angle

func _restore_angle() -> void:
	angle = float(rig.spec["weapon"]["rest_angle_deg"])
	rig.reset_weapon_angle()
	angle_label.text = "Angulo local da arma: %.0f graus" % angle

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1: _rest()
		KEY_2: _apply_case(8)
		KEY_3: _clip("idle_lab")
		KEY_4: _clip("attack_lab")
		KEY_5: _clip("guard_lab")
		KEY_N: _apply_case((case_index + 1) % rig.spec["cases"].size())
		KEY_W: rig.set_armed(not rig.armed)
		KEY_B: show_bones = not show_bones
		KEY_M: show_mesh = not show_mesh
		KEY_S: _stress()
		KEY_Q: _adjust(-5.0)
		KEY_E: _adjust(5.0)
		KEY_R: _restore_angle()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	# This root draws under Stage, so debug geometry is drawn by a separate overlay.
	draw_rect(Rect2(24, 76, 875, 790), Color("171622"), true)
	for x in range(30, 900, 48):
		draw_line(Vector2(x, 85), Vector2(x, 850), Color(0.4, 0.35, 0.55, 0.12))
	for y in range(90, 850, 48):
		draw_line(Vector2(30, y), Vector2(898, y), Color(0.4, 0.35, 0.55, 0.12))

func _ensure_overlay() -> void:
	if has_node("BoneOverlay"):
		return
	var overlay = preload("res://bone_overlay.gd").new()
	overlay.name = "BoneOverlay"
	overlay.z_index = 1000
	overlay.lab = self
	add_child(overlay)

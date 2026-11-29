extends Control

const Battle = preload("res://battle.gd")
var battle = Battle.new()
var cards: Array[Button] = []
var bars: Array[ProgressBar] = []
var heading: Label
var log_label: Label
var attack: Button
var skill: Button
var selected: int = -1

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#111827")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 26)
	stack.add_child(heading)
	var arena := HBoxContainer.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.add_theme_constant_override("separation", 24)
	stack.add_child(arena)
	for team in range(2):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		arena.add_child(col)
		var title := Label.new()
		title.text = "EQUIPE" if team == 0 else "INIMIGOS"
		title.modulate = Color("#70d8cd") if team == 0 else Color("#f9a8a8")
		col.add_child(title)
		for j in range(4):
			var idx: int = team * 4 + j
			var btn := Button.new()
			btn.custom_minimum_size.y = 44
			btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			btn.pressed.connect(_select.bind(idx))
			col.add_child(btn)
			cards.append(btn)
			var bar := ProgressBar.new()
			bar.custom_minimum_size.y = 8
			bar.show_percentage = false
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(bar)
			bars.append(bar)
	log_label = Label.new()
	log_label.clip_text = true
	stack.add_child(log_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	stack.add_child(actions)
	attack = _button(actions, "Atacar")
	skill = _button(actions, "Poder (2 energia)")
	var restart := _button(actions, "Reiniciar")
	attack.pressed.connect(_perform.bind(false))
	skill.pressed.connect(_perform.bind(true))
	restart.pressed.connect(_reset)
	_reset()

func _button(parent: HBoxContainer, label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size.y = 52
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(btn)
	return btn

func _reset() -> void:
	battle.reset()
	selected = -1
	_advance()

func _select(idx: int) -> void:
	if battle.targets().has(idx):
		selected = idx
	_refresh()

func _perform(use_skill: bool) -> void:
	if selected >= 0 and battle.act(selected, use_skill):
		_advance()

func _advance() -> void:
	while battle.actor() >= 0 and battle.units[battle.actor()]["team"] == 1:
		if not battle.enemy_act():
			break
	var candidates: Array[int] = battle.targets()
	if not candidates.has(selected):
		selected = candidates[0] if not candidates.is_empty() else -1
	_refresh()

func _refresh() -> void:
	var active: int = battle.actor()
	heading.text = battle.outcome if active < 0 else "Rodada %d | %s" % [battle.round_number, battle.units[active]["name"]]
	for i in range(cards.size()):
		var unit: Dictionary = battle.units[i]
		var mark: String = "▶ " if i == active else ("◆ " if i == selected else "")
		cards[i].text = "%s%s  •  HP %d/%d  •  EN %d" % [mark, unit["name"], unit["hp"], unit["max_hp"], unit["energy"]]
		cards[i].disabled = not battle.targets().has(i)
		bars[i].max_value = unit["max_hp"]
		bars[i].value = unit["hp"]
	attack.disabled = active < 0 or selected < 0
	skill.disabled = active < 0 or selected < 0 or (active >= 0 and battle.units[active]["energy"] < 2)
	log_label.text = "Selecione um inimigo e ataque." if battle.history.is_empty() else battle.history[-1]

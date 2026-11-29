extends Control

const Battle = preload("res://battle.gd")
const Roster = preload("res://roster.gd")
var battle = Battle.new()
var cards: Array[Label] = []
var bars: Array[ProgressBar] = []
var picks: Array[OptionButton] = []
var levels: Array[SpinBox] = []
var heading: Label
var log_label: Label
var synergy: Label
var message: Label
var prep: VBoxContainer
var arena: HBoxContainer
var controls: HBoxContainer
var pause_button: Button
var speed_button: Button
var timer: Timer
var speed: int = 1
var running: bool = false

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
	stack.add_theme_constant_override("separation", 8)
	margin.add_child(stack)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 24)
	stack.add_child(heading)
	prep = VBoxContainer.new()
	prep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prep.add_theme_constant_override("separation", 6)
	stack.add_child(prep)
	for i in range(4):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		prep.add_child(line)
		var position := Label.new()
		position.text = "Frente %d" % (i + 1) if i < 2 else "Retaguarda %d" % (i - 1)
		position.custom_minimum_size.x = 120
		line.add_child(position)
		var pick := OptionButton.new()
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.custom_minimum_size.y = 46
		for hero in Roster.HEROES:
			pick.add_item("%s | %s | %s" % [hero[1], hero[2], hero[3]])
		pick.select(i)
		pick.item_selected.connect(_changed)
		line.add_child(pick)
		picks.append(pick)
		var level := SpinBox.new()
		level.min_value = 1
		level.max_value = 5
		level.value = 1
		level.prefix = "Nv. "
		level.custom_minimum_size.x = 110
		level.value_changed.connect(_changed)
		line.add_child(level)
		levels.append(level)
	synergy = Label.new()
	prep.add_child(synergy)
	message = Label.new()
	message.text = "Níveis livres para testes. Inimigos no nível 1."
	prep.add_child(message)
	var start := _button(prep, "Iniciar batalha automática")
	start.pressed.connect(_start)
	arena = HBoxContainer.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.add_theme_constant_override("separation", 24)
	stack.add_child(arena)
	for team in range(2):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		arena.add_child(col)
		var title := Label.new()
		title.text = "EQUIPE" if team == 0 else "INIMIGOS"
		title.modulate = Color("#70d8cd") if team == 0 else Color("#f9a8a8")
		col.add_child(title)
		for j in range(4):
			var card := Label.new()
			card.custom_minimum_size.y = 42
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(card)
			cards.append(card)
			var bar := ProgressBar.new()
			bar.custom_minimum_size.y = 8
			bar.show_percentage = false
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(bar)
			bars.append(bar)
	log_label = Label.new()
	log_label.clip_text = true
	stack.add_child(log_label)
	controls = HBoxContainer.new()
	stack.add_child(controls)
	pause_button = _button(controls, "Pausar")
	speed_button = _button(controls, "1x")
	var back := _button(controls, "Formação")
	pause_button.pressed.connect(_pause)
	speed_button.pressed.connect(_speed)
	back.pressed.connect(_setup)
	timer = Timer.new()
	timer.wait_time = 0.7
	timer.timeout.connect(_tick)
	add_child(timer)
	_setup()

func _button(parent: Container, label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size.y = 48
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(btn)
	return btn

func _setup() -> void:
	timer.stop()
	running = false
	prep.show()
	arena.hide()
	controls.hide()
	log_label.hide()
	heading.text = "GACHA RPG | Formação 4v4"
	_changed(0)

func _changed(_value: float) -> void:
	var counts: Dictionary = {"Solar": 0, "Lunar": 0}
	for pick in picks:
		counts[Roster.HEROES[pick.selected][2]] += 1
	if synergy == null:
		return
	var ids: Array[int] = []
	for pick in picks:
		ids.append(pick.selected)
	var valid: bool = battle.valid_team(ids, [1, 1, 1, 1])
	var solar: int = 20 if counts["Solar"] == 4 else (10 if counts["Solar"] >= 2 else 0)
	var lunar: int = 20 if counts["Lunar"] == 4 else (10 if counts["Lunar"] >= 2 else 0)
	synergy.text = "Sinergia de facção | Solar +%d%% ATK • Lunar +%d%% DEF" % [solar, lunar] if valid else "Escolha quatro personagens diferentes."
	if message != null:
		message.text = "Níveis livres para testes. Inimigos no nível 1." if valid else "Personagens repetidos não são permitidos."

func _start() -> void:
	var ids: Array[int] = []
	var lv: Array[int] = []
	for i in range(4):
		ids.append(picks[i].selected)
		lv.append(int(levels[i].value))
	if not battle.reset(ids, lv):
		message.text = "Formação inválida. Selecione quatro heróis diferentes."
		return
	prep.hide()
	arena.show()
	controls.show()
	log_label.show()
	speed = 1
	speed_button.text = "1x"
	timer.wait_time = 0.7
	running = true
	pause_button.disabled = false
	pause_button.text = "Pausar"
	_refresh()
	timer.start()

func _tick() -> void:
	if running and battle.step():
		_refresh()
	if battle.actor() < 0:
		timer.stop()
		running = false
		pause_button.disabled = true

func _pause() -> void:
	running = not running
	pause_button.text = "Pausar" if running else "Continuar"
	if running:
		timer.start()
	else:
		timer.stop()

func _speed() -> void:
	speed = 1 if speed == 4 else speed * 2
	speed_button.text = "%dx" % speed
	timer.wait_time = 0.7 / float(speed)
	if running:
		timer.start()

func _refresh() -> void:
	var active: int = battle.actor()
	heading.text = "%s | %d ações" % [battle.outcome, battle.history.size()] if active < 0 else "AUTO | Rodada %d | Próximo: %s" % [battle.round_number, battle.units[active]["name"]]
	for i in range(cards.size()):
		var unit: Dictionary = battle.units[i]
		var mark: String = "▶ " if i == active else ""
		var position: String = "F" if unit["slot"] < 2 else "R"
		cards[i].text = "%s%s [%s] Nv.%d | %s\nHP %d/%d  •  ULT %d/2  •  Escudo %d" % [mark, unit["name"], position, unit["level"], unit["role"], unit["hp"], unit["max_hp"], unit["energy"], unit["shield"]]
		cards[i].modulate = Color("#778090") if unit["hp"] == 0 else (Color("#f5d98c") if i == battle.last_actor else Color.WHITE)
		bars[i].max_value = unit["max_hp"]
		bars[i].value = unit["hp"]
	log_label.text = "A batalha acontece automaticamente." if battle.history.is_empty() else battle.history[-1]

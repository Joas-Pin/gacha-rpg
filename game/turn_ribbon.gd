extends HBoxContainer
## Read-only view of remaining actors in the current round.
const Art = preload("res://art.gd")
var chips: Array[PanelContainer] = []
var icons: Array[TextureRect] = []
var names: Array[Label] = []
var visible_ids: Array[int] = []
var caption: Label
var styles: Dictionary = {}

func _ready() -> void:
	add_theme_constant_override("separation",4)
	caption = Label.new()
	caption.text = "TURNOS"
	caption.add_theme_font_size_override("font_size",12)
	caption.modulate = Color("#F4C66B")
	add_child(caption)
	for i in range(8):
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size.y = 31
		add_child(chip)
		chips.append(chip)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation",2)
		chip.add_child(line)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(26,26)
		line.add_child(icon)
		icons.append(icon)
		var label := Label.new()
		label.add_theme_font_size_override("font_size",11)
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		names.append(label)

func update_turns(units: Array[Dictionary],order: Array[int],cursor: int,active: int) -> void:
	visible_ids.clear()
	if active >= 0:
		for n in range(cursor,order.size()):
			var id: int = order[n]
			if units[id]["hp"] > 0:
				visible_ids.append(id)
	caption.text = "TURNOS" if active >= 0 else "BATALHA ENCERRADA"
	for i in range(chips.size()):
		var chip: PanelContainer = chips[i]
		chip.visible = i < visible_ids.size()
		if not chip.visible:
			continue
		var id: int = visible_ids[i]
		var u: Dictionary = units[id]
		var tint: Color = Color("#F4C66B") if u["team"] == 0 else Color("#B39AF3")
		var key: int = int(u["team"])*2+int(id == active)
		if not styles.has(key):
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#2B3044F4") if id == active else Color("#0B1020CC")
			style.border_color = tint if id == active else Color(tint,0.42)
			style.set_border_width_all(2 if id == active else 1)
			style.set_corner_radius_all(5)
			style.content_margin_left = 3
			style.content_margin_right = 3
			styles[key] = style
		chip.add_theme_stylebox_override("panel",styles[key])
		var texture: Texture2D = Art.texture(str(u["id"]))
		if icons[i].texture != texture:
			icons[i].texture = texture
		names[i].text = str(u["name"]).trim_prefix("Chefe: ")
		chip.tooltip_text = "%s • Vel. %d • %s" % [u["name"],u["speed"],"Aliança" if u["team"] == 0 else "Inimigo"]

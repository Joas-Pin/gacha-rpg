extends RefCounted
# Original Celestial UI assets: scalable nine-slice frames and semantic emblems.
const GOLD = Color("#F4C66B")
const SILVER = Color("#C8D8F2")
const LUNAR = Color("#B39AF3")
const ROOT = "res://assets/ui/celestial/"
const ICONS = ["home","campaign","collection","summon","formation","endgame","settings","missions","events","social","history","guide","mode","refresh","retry","account","previous","next"]
static var frames: Dictionary = {}

static func frame(kind: String) -> StyleBoxTexture:
	if frames.has(kind):
		return frames[kind]
	var style := StyleBoxTexture.new()
	style.texture = load(ROOT + "frame_" + kind + ".svg")
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_texture_margin(side,14.0)
		style.set_content_margin(side,5.0 if side in [SIDE_TOP,SIDE_BOTTOM] else 10.0)
	frames[kind] = style
	return style

static func icon(key: String) -> Texture2D:
	return load(ROOT + key + ".svg") as Texture2D

static func decorate(button: Button, key: String, active: bool = false, vertical: bool = false) -> void:
	button.icon = icon(key)
	button.custom_minimum_size.y = 48 if vertical else 44
	button.add_theme_font_size_override("font_size",13 if vertical else 15)
	button.add_theme_constant_override("icon_max_width",22 if vertical else 24)
	button.add_theme_constant_override("h_separation",7)
	button.add_theme_color_override("font_color",GOLD if active else SILVER)
	button.add_theme_color_override("font_hover_color",GOLD)
	button.add_theme_stylebox_override("normal",frame("active" if active else "idle"))
	button.add_theme_stylebox_override("hover",frame("hover"))
	button.add_theme_stylebox_override("pressed",frame("active"))
	button.add_theme_stylebox_override("disabled",frame("disabled"))
	button.add_theme_stylebox_override("focus",frame("focus"))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if vertical else HORIZONTAL_ALIGNMENT_LEFT
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if vertical else VERTICAL_ALIGNMENT_CENTER
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER if vertical else HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true

static func currency(parent: Container,key: String,tint: Color) -> Label:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",frame("panel"))
	parent.add_child(plate)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	plate.add_child(row)
	var image := TextureRect.new()
	image.texture = load("res://assets/ui/" + key + ".svg")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(22,22)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(image)
	var label := Label.new()
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",14)
	row.add_child(label)
	return label

# Open navigation over shared environmental shading, rather than repeated cards.
static func open_style(color: Color, active: bool = false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_content_margin(side,4.0)
	if active:
		box.border_color = GOLD
		box.border_width_bottom = 2
	return box

static func sanctuary_action(button: Button,key: String,active: bool = false,dock: bool = false) -> void:
	decorate(button,key,active,dock)
	button.custom_minimum_size.y = 58 if dock else 44
	button.add_theme_constant_override("icon_max_width",32 if dock else 30)
	button.add_theme_constant_override("h_separation",8)
	button.add_theme_font_size_override("font_size",14 if dock else 15)
	button.add_theme_stylebox_override("focus",open_style(Color("#776a4644"),true))
	button.add_theme_stylebox_override("normal",open_style(Color("#302c3860") if active else Color.TRANSPARENT,active))
	button.add_theme_stylebox_override("hover",open_style(Color("#4d466d66"),active))
	button.add_theme_stylebox_override("pressed",open_style(Color("#b58a4b55"),true))
	button.add_theme_stylebox_override("disabled",open_style(Color("#141a2b33")))
	button.add_theme_color_override("icon_normal_color",GOLD if active else Color("#f3ecd9"))
	button.add_theme_color_override("icon_hover_color",GOLD)
	button.add_theme_color_override("icon_pressed_color",GOLD)
	button.add_theme_color_override("font_color",GOLD if active else Color("#f3ecd9"))

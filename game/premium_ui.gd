extends RefCounted
# Shared visual tokens. Icons are original vector assets, labels remain visible.
const GOLD = Color("#F4C66B")
const LUNAR = Color("#B39AF3")
const ECLIPSE = Color("#E278AC")
const INK = Color("#0B1020")
const PANEL = Color("#121B30F2")
const TOUCH_HEIGHT = 44

static func icon(id: String) -> Texture2D:
	return load("res://assets/ui/%s.svg" % id) as Texture2D

static func rarity_style(tint: Color, selected: bool, owned: bool, state: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#18263D") if owned else Color("#101624")
	if state == "hover" or state == "pressed":
		style.bg_color = Color("#30435D")
	style.border_color = tint if selected else Color(tint,0.60 if owned else 0.35)
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

static func stage_state(id: int, cleared: int, available: int) -> String:
	return "complete" if id <= cleared else ("locked" if id > available else ("boss" if id%4 == 0 else "available"))

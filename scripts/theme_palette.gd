class_name ThemePalette
extends RefCounted

## Playful Toybox / Storybook Theme — shared palette and StyleBox helpers
## matching the Toddler Arcade suite (soft pastel storybook frames,
## warm birch wood trim, matching wooden stamp badges, tactile drop shadows).

const BIRCH_WOOD := Color("#E8D4B7")
const BIRCH_DARK := Color("#C9A97E")
const BIRCH_BORDER := Color("#9C7A54")
const WARM_CREAM := Color("#FAF6F0")
const PAPER_CREAM := Color("#FFFDF8")
const INK_DARK := Color("#3E2E22")
const INK_MUTED := Color("#6D5745")

# Soft pastel storybook frame accents
const PASTEL_SKY := Color("#D8EEF5")
const PASTEL_PEACH := Color("#FBE4D5")
const PASTEL_MINT := Color("#DAF0E3")
const PASTEL_BUTTER := Color("#FDF3CF")
const PASTEL_LAVENDER := Color("#E7E0F7")

# Primary matte Montessori accents
const ACCENT_CORAL := Color("#E05A47")
const ACCENT_TEAL := Color("#3B8EA5")
const ACCENT_AMBER := Color("#F4A261")
const ACCENT_SAGE := Color("#52B788")

# 12 toddler-friendly drawing colors for the bottom color tray
const DRAWING_COLORS: Array[Dictionary] = [
	{"name": "Red", "color": Color("#E05A47")},
	{"name": "Orange", "color": Color("#F48C3B")},
	{"name": "Yellow", "color": Color("#F6C945")},
	{"name": "Lime", "color": Color("#90C952")},
	{"name": "Green", "color": Color("#3CA36C")},
	{"name": "Teal", "color": Color("#3B8EA5")},
	{"name": "Sky Blue", "color": Color("#55A6E8")},
	{"name": "Royal Blue", "color": Color("#4663C7")},
	{"name": "Purple", "color": Color("#8D62C9")},
	{"name": "Pink", "color": Color("#EA72A4")},
	{"name": "Brown", "color": Color("#8D5B3E")},
	{"name": "Charcoal", "color": Color("#2E2A28")},
]

# 24 drawing colors (2 rows x 12 columns) for Advanced Mode
const ADVANCED_DRAWING_COLORS: Array[Dictionary] = [
	# Row 1: 12 core colors
	{"name": "Red", "color": Color("#E05A47")},
	{"name": "Orange", "color": Color("#F48C3B")},
	{"name": "Yellow", "color": Color("#F6C945")},
	{"name": "Lime", "color": Color("#90C952")},
	{"name": "Green", "color": Color("#3CA36C")},
	{"name": "Teal", "color": Color("#3B8EA5")},
	{"name": "Sky Blue", "color": Color("#55A6E8")},
	{"name": "Royal Blue", "color": Color("#4663C7")},
	{"name": "Purple", "color": Color("#8D62C9")},
	{"name": "Pink", "color": Color("#EA72A4")},
	{"name": "Brown", "color": Color("#8D5B3E")},
	{"name": "Charcoal", "color": Color("#2E2A28")},
	# Row 2: 12 complementary light & deep shades aligned by color family
	{"name": "Crimson", "color": Color("#B83232")},
	{"name": "Peach", "color": Color("#F7B28B")},
	{"name": "Lemon", "color": Color("#FCE588")},
	{"name": "Mint", "color": Color("#7CD9B4")},
	{"name": "Forest", "color": Color("#266D4B")},
	{"name": "Aqua", "color": Color("#5CC8D7")},
	{"name": "Periwinkle", "color": Color("#8DA9F0")},
	{"name": "Navy", "color": Color("#283A7A")},
	{"name": "Lavender", "color": Color("#C2A6E8")},
	{"name": "Magenta", "color": Color("#C93B87")},
	{"name": "Tan", "color": Color("#D4A373")},
	{"name": "Silver Gray", "color": Color("#9EA7B0")},
]


static func make_storybook_panel(
	bg_color: Color = WARM_CREAM,
	border_color: Color = BIRCH_BORDER,
	corner_radius: int = 28,
	border_w: int = 5,
	shadow_size: int = 4
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(0.24, 0.17, 0.11, 0.22)
	sb.shadow_size = mini(shadow_size, 4)
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_wooden_badge(
	bg_color: Color = BIRCH_WOOD,
	border_color: Color = BIRCH_BORDER,
	selected: bool = false,
	corner_radius: int = 26
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = ACCENT_CORAL if selected else border_color
	sb.set_border_width_all(7 if selected else 4)
	sb.set_corner_radius_all(corner_radius)
	sb.shadow_color = Color(0.24, 0.17, 0.11, 0.26 if selected else 0.18)
	sb.shadow_size = 4 if selected else 3
	sb.shadow_offset = Vector2(0, 3 if selected else 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func apply_wooden_button_style(btn: Button, bg: Color = BIRCH_WOOD, accent_text: Color = INK_DARK, selected: bool = false) -> void:
	var normal := make_wooden_badge(bg, BIRCH_BORDER, selected, 26)
	var hover := make_wooden_badge(bg.lightened(0.06), BIRCH_BORDER, selected, 26)
	var pressed := make_wooden_badge(bg.darkened(0.08), BIRCH_BORDER, true, 26)
	pressed.shadow_offset = Vector2(0, 1)
	var disabled := make_wooden_badge(bg.darkened(0.04), BIRCH_DARK, false, 26)
	disabled.bg_color.a = 0.55
	disabled.shadow_size = 2

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", accent_text)
	btn.add_theme_color_override("font_hover_color", accent_text)
	btn.add_theme_color_override("font_pressed_color", accent_text)
	btn.add_theme_color_override("font_disabled_color", Color(accent_text.r, accent_text.g, accent_text.b, 0.4))

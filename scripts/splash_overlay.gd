class_name SplashOverlay
extends CanvasLayer

## Unified Playful Toybox / Storybook Splash Screen
## Displays the wooden stamp badge inside a soft pastel storybook card
## and smoothly fades into the drawing canvas with zero tap barrier for 2-4yo.

var _root: Control = null
var _elapsed: float = 0.0
const HOLD_SEC: float = 1.25
const FADE_SEC: float = 0.55


class WoodenStampBadge extends Control:
	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		# Wooden stamp disc + dashed inner ring
		draw_circle(Vector2(cx + 5, cy + 8), r, Color(0.24, 0.17, 0.11, 0.22))
		draw_circle(Vector2(cx, cy), r, ThemePalette.BIRCH_WOOD)
		draw_arc(Vector2(cx, cy), r, 0, TAU, 48, ThemePalette.BIRCH_BORDER, 10.0, true)
		draw_circle(Vector2(cx, cy), r * 0.82, ThemePalette.PAPER_CREAM)
		draw_arc(Vector2(cx, cy), r * 0.82, 0, TAU, 48, ThemePalette.BIRCH_DARK, 4.0, true)
		# Rainbow arcs
		var rainbow_cols: Array[Color] = [
			ThemePalette.ACCENT_CORAL,
			ThemePalette.ACCENT_AMBER,
			ThemePalette.ACCENT_SAGE,
			ThemePalette.ACCENT_TEAL,
		]
		for i in range(rainbow_cols.size()):
			var ar: float = r * (0.58 - float(i) * 0.10)
			draw_arc(Vector2(cx, cy + 22), ar, PI, TAU, 36, rainbow_cols[i], 14.0, true)


func _ready() -> void:
	layer = 60
	_build_splash()


func _build_splash() -> void:
	_root = ColorRect.new()
	_root.color = ThemePalette.PASTEL_BUTTER
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(980, 620)
	card.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.WARM_CREAM, ThemePalette.BIRCH_BORDER, 44, 8, 18))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var badge := WoodenStampBadge.new()
	badge.custom_minimum_size = Vector2(320, 320)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(badge)

	var title := Label.new()
	title.text = "Storybook Coloring Studio"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", ThemePalette.INK_DARK)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Playful Toybox Edition"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", ThemePalette.INK_MUTED)
	vbox.add_child(sub)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= HOLD_SEC:
		var t: float = clampf((_elapsed - HOLD_SEC) / FADE_SEC, 0.0, 1.0)
		_root.modulate.a = 1.0 - t
		if t >= 1.0:
			queue_free()

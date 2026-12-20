class_name ToolDock
extends PanelContainer

## Left Playful Toybox Wooden Dock:
## - 5 big tactile instrument buttons (Crayon, Marker, Paintbrush, Paint Bucket, Eraser)
## - Size Selector that switches between 3 chunky visual dots (default)
##   and a continuous sliding scale (controlled from Parent Menu)

signal tool_selected(tool_id: int)
signal brush_radius_changed(radius: float)

const DISCRETE_RADII: Array[float] = [14.0, 26.0, 40.0]
const SLIDER_MIN_RADIUS: float = 10.0
const SLIDER_MAX_RADIUS: float = 44.0

var _selected_tool: int = ColoringCanvas.Tool.PAINTBRUSH
var _size_mode: String = "discrete"
var _discrete_index: int = 1
var _current_radius: float = 26.0
var _advanced_mode: bool = false

var _dock_vbox: VBoxContainer = null
var _tool_buttons: Dictionary = {}  # tool_id -> ToolIconButton
var _discrete_box: HBoxContainer = null
var _discrete_buttons: Array[Button] = []
var _slider_box: VBoxContainer = null
var _size_slider: HSlider = null
var _slider_preview: Control = null


class ToolIconButton extends Button:
	var tool_id: int = 0
	var is_active: bool = false
	var accent_color: Color = ThemePalette.ACCENT_CORAL

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.43
		var ink := ThemePalette.INK_DARK

		match tool_id:
			ColoringCanvas.Tool.CRAYON:
				# Tilted chunky crayon icon
				var pts := PackedVector2Array([
					Vector2(cx - 32, cy + 28),
					Vector2(cx + 8, cy - 24),
					Vector2(cx + 28, cy - 32),
					Vector2(cx + 26, cy - 10),
					Vector2(cx - 14, cy + 40),
				])
				draw_colored_polygon(pts, accent_color)
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[0]]), ink, 4.0, true)
				draw_line(Vector2(cx - 10, cy + 8), Vector2(cx + 6, cy + 20), ink, 4.0, true)

			ColoringCanvas.Tool.MARKER:
				# Bold felt-tip marker icon
				draw_rect(Rect2(cx - 16, cy - 12, 32, 48), ThemePalette.PAPER_CREAM)
				draw_rect(Rect2(cx - 16, cy - 4, 32, 26), accent_color)
				draw_rect(Rect2(cx - 16, cy - 12, 32, 48), ink, false, 4.0)
				draw_circle(Vector2(cx, cy - 24), 10.0, accent_color)
				draw_arc(Vector2(cx, cy - 24), 10.0, 0, TAU, 20, ink, 3.5, true)

			ColoringCanvas.Tool.PAINTBRUSH:
				# Wooden paintbrush icon
				draw_rect(Rect2(cx - 8, cy + 4, 16, 34), ThemePalette.BIRCH_DARK)
				draw_rect(Rect2(cx - 8, cy + 4, 16, 34), ink, false, 3.5)
				draw_rect(Rect2(cx - 12, cy - 10, 24, 16), Color("#D8DEE4"))
				draw_rect(Rect2(cx - 12, cy - 10, 24, 16), ink, false, 3.0)
				var bpts := PackedVector2Array([
					Vector2(cx - 12, cy - 10),
					Vector2(cx - 16, cy - 22),
					Vector2(cx, cy - 38),
					Vector2(cx + 16, cy - 22),
					Vector2(cx + 12, cy - 10),
				])
				draw_colored_polygon(bpts, accent_color)
				draw_polyline(bpts, ink, 3.5, true)

			ColoringCanvas.Tool.PENCIL:
				# Sharp wooden colored pencil icon
				var body_pts := PackedVector2Array([
					Vector2(cx - 28, cy + 30),
					Vector2(cx + 10, cy - 18),
					Vector2(cx + 22, cy - 8),
					Vector2(cx - 16, cy + 40),
				])
				draw_colored_polygon(body_pts, accent_color)
				draw_polyline(PackedVector2Array([body_pts[0], body_pts[1], body_pts[2], body_pts[3], body_pts[0]]), ink, 3.5, true)
				# Shaved tan wood cone
				var wood_pts := PackedVector2Array([
					Vector2(cx + 10, cy - 18),
					Vector2(cx + 30, cy - 32),
					Vector2(cx + 22, cy - 8),
				])
				draw_colored_polygon(wood_pts, ThemePalette.BIRCH_WOOD)
				draw_polyline(PackedVector2Array([wood_pts[0], wood_pts[1], wood_pts[2], wood_pts[0]]), ink, 3.5, true)
				# Colored graphite tip
				var tip_pts := PackedVector2Array([
					Vector2(cx + 22, cy - 26),
					Vector2(cx + 30, cy - 32),
					Vector2(cx + 26, cy - 20),
				])
				draw_colored_polygon(tip_pts, accent_color)

			ColoringCanvas.Tool.BUCKET:
				# Paint bucket with colorful splash
				draw_arc(Vector2(cx, cy - 14), 22.0, PI, TAU, 20, Color("#7A8490"), 4.0, true)
				var bpts := PackedVector2Array([
					Vector2(cx - 26, cy - 14),
					Vector2(cx + 26, cy - 14),
					Vector2(cx + 20, cy + 32),
					Vector2(cx - 20, cy + 32),
				])
				draw_colored_polygon(bpts, ThemePalette.PAPER_CREAM)
				draw_colored_polygon(PackedVector2Array([
					Vector2(cx - 25, cy - 14),
					Vector2(cx + 25, cy - 14),
					Vector2(cx + 22, cy + 8),
					Vector2(cx - 22, cy + 8),
				]), accent_color)
				draw_circle(Vector2(cx - 8, cy + 12), 7.0, accent_color)
				draw_polyline(PackedVector2Array([bpts[0], bpts[1], bpts[2], bpts[3], bpts[0]]), ink, 4.0, true)

			ColoringCanvas.Tool.ERASER:
				# Chunky pink & cream rubber eraser
				var e1 := PackedVector2Array([
					Vector2(cx - 30, cy + 14),
					Vector2(cx + 4, cy - 24),
					Vector2(cx + 30, cy),
					Vector2(cx - 4, cy + 38),
				])
				draw_colored_polygon(e1, Color("#F3A6B8"))
				var e2 := PackedVector2Array([
					Vector2(cx - 14, cy - 4),
					Vector2(cx + 4, cy - 24),
					Vector2(cx + 30, cy),
					Vector2(cx + 12, cy + 20),
				])
				draw_colored_polygon(e2, ThemePalette.PASTEL_SKY)
				draw_polyline(PackedVector2Array([e1[0], e1[1], e1[2], e1[3], e1[0]]), ink, 4.0, true)


class SizeDotPreview extends Control:
	var dot_radius: float = 16.0
	var dot_color: Color = ThemePalette.INK_DARK

	func _draw() -> void:
		draw_circle(size * 0.5, dot_radius, dot_color)
		draw_arc(size * 0.5, dot_radius, 0, TAU, 28, ThemePalette.WARM_CREAM, 3.0, true)


func _ready() -> void:
	custom_minimum_size = Vector2(236, 0)
	add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.PASTEL_BUTTER, ThemePalette.BIRCH_BORDER, 32, 6, 12))
	_build_ui()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	_dock_vbox = VBoxContainer.new()
	_dock_vbox.add_theme_constant_override("separation", 14)
	margin.add_child(_dock_vbox)

	var tools := [
		{"id": ColoringCanvas.Tool.PAINTBRUSH, "label": "Brush", "bg": ThemePalette.PASTEL_MINT, "advanced_only": false},
		{"id": ColoringCanvas.Tool.BUCKET, "label": "Fill", "bg": ThemePalette.PASTEL_LAVENDER, "advanced_only": false},
		{"id": ColoringCanvas.Tool.CRAYON, "label": "Crayon", "bg": ThemePalette.PASTEL_PEACH, "advanced_only": true},
		{"id": ColoringCanvas.Tool.MARKER, "label": "Marker", "bg": ThemePalette.PASTEL_SKY, "advanced_only": true},
		{"id": ColoringCanvas.Tool.PENCIL, "label": "Pencil", "bg": ThemePalette.PASTEL_BUTTER, "advanced_only": true},
		{"id": ColoringCanvas.Tool.ERASER, "label": "Eraser", "bg": ThemePalette.WARM_CREAM, "advanced_only": false},
	]

	for t in tools:
		var btn := ToolIconButton.new()
		btn.tool_id = t["id"]
		btn.text = "\n\n\n" + str(t["label"])
		btn.custom_minimum_size = Vector2(180, 142)  # >= 120x120px toddler target
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 24)
		btn.set_meta("base_bg", t["bg"])
		btn.set_meta("advanced_only", t["advanced_only"])
		btn.pressed.connect(_on_tool_pressed.bind(t["id"]))
		_dock_vbox.add_child(btn)
		_tool_buttons[t["id"]] = btn

	var sep := HSeparator.new()
	_dock_vbox.add_child(sep)

	# Size selector header
	var size_lbl := Label.new()
	size_lbl.text = "Size"
	size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	size_lbl.add_theme_font_size_override("font_size", 24)
	size_lbl.add_theme_color_override("font_color", ThemePalette.INK_DARK)
	_dock_vbox.add_child(size_lbl)

	# Mode A: 3 chunky visual dots (default for 2-4yo)
	_discrete_box = HBoxContainer.new()
	_discrete_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_discrete_box.add_theme_constant_override("separation", 10)
	_dock_vbox.add_child(_discrete_box)

	var dot_visual_radii: Array[float] = [10.0, 17.0, 24.0]
	for i in range(3):
		var dbtn := Button.new()
		dbtn.custom_minimum_size = Vector2(62, 120)
		dbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dbtn.pressed.connect(_on_discrete_size_pressed.bind(i))
		var dot := SizeDotPreview.new()
		dot.dot_radius = dot_visual_radii[i]
		dot.dot_color = ThemePalette.INK_DARK
		dot.set_anchors_preset(Control.PRESET_FULL_RECT)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dbtn.add_child(dot)
		_discrete_box.add_child(dbtn)
		_discrete_buttons.append(dbtn)

	# Mode B: Continuous sliding scale (Parent Option)
	_slider_box = VBoxContainer.new()
	_slider_box.visible = false
	_slider_box.add_theme_constant_override("separation", 8)
	_dock_vbox.add_child(_slider_box)

	_slider_preview = SizeDotPreview.new()
	_slider_preview.custom_minimum_size = Vector2(120, 68)
	(_slider_preview as SizeDotPreview).dot_radius = 18.0
	_slider_box.add_child(_slider_preview)

	_size_slider = HSlider.new()
	_size_slider.min_value = SLIDER_MIN_RADIUS
	_size_slider.max_value = SLIDER_MAX_RADIUS
	_size_slider.step = 1.0
	_size_slider.value = _current_radius
	_size_slider.custom_minimum_size = Vector2(180, 56)
	_size_slider.value_changed.connect(_on_slider_changed)
	_slider_box.add_child(_size_slider)

	set_advanced_mode(_advanced_mode)
	_refresh_tool_styles()
	_refresh_discrete_styles()


func set_advanced_mode(enabled: bool) -> void:
	_advanced_mode = enabled
	if _dock_vbox != null:
		_dock_vbox.add_theme_constant_override("separation", 10 if enabled else 14)
	var btn_h: float = 122.0 if enabled else 142.0  # Always >= 120px toddler target
	for tid in _tool_buttons.keys():
		var btn: ToolIconButton = _tool_buttons[tid]
		var adv_only: bool = bool(btn.get_meta("advanced_only", false))
		btn.visible = (not adv_only) or enabled
		btn.custom_minimum_size = Vector2(180, btn_h)
		btn.queue_redraw()


func set_active_color(c: Color) -> void:
	for tid in _tool_buttons.keys():
		var btn: ToolIconButton = _tool_buttons[tid]
		btn.accent_color = c
		btn.queue_redraw()
	if _slider_preview != null:
		(_slider_preview as SizeDotPreview).dot_color = c
		_slider_preview.queue_redraw()


func set_selected_tool(tool_id: int) -> void:
	_selected_tool = tool_id
	_refresh_tool_styles()


func set_size_selector_mode(mode: String) -> void:
	_size_mode = mode
	if _discrete_box != null and _slider_box != null:
		_discrete_box.visible = (_size_mode == "discrete")
		_slider_box.visible = (_size_mode == "slider")
		if _size_mode == "slider":
			_size_slider.value = _current_radius
			_update_slider_preview(_current_radius)


func _on_tool_pressed(tool_id: int) -> void:
	_selected_tool = tool_id
	_refresh_tool_styles()
	tool_selected.emit(tool_id)


func _on_discrete_size_pressed(idx: int) -> void:
	_discrete_index = idx
	_current_radius = DISCRETE_RADII[idx]
	_refresh_discrete_styles()
	brush_radius_changed.emit(_current_radius)


func _on_slider_changed(val: float) -> void:
	_current_radius = val
	_update_slider_preview(val)
	brush_radius_changed.emit(_current_radius)


func _update_slider_preview(radius: float) -> void:
	if _slider_preview != null:
		var preview_r: float = lerpf(8.0, 28.0, (radius - SLIDER_MIN_RADIUS) / (SLIDER_MAX_RADIUS - SLIDER_MIN_RADIUS))
		(_slider_preview as SizeDotPreview).dot_radius = preview_r
		_slider_preview.queue_redraw()


func _refresh_tool_styles() -> void:
	for tid in _tool_buttons.keys():
		var btn: ToolIconButton = _tool_buttons[tid]
		var is_sel: bool = (tid == _selected_tool)
		btn.is_active = is_sel
		var bg: Color = btn.get_meta("base_bg", ThemePalette.BIRCH_WOOD)
		ThemePalette.apply_wooden_button_style(btn, bg, ThemePalette.INK_DARK, is_sel)
		btn.queue_redraw()


func _refresh_discrete_styles() -> void:
	for i in range(_discrete_buttons.size()):
		var is_sel: bool = (i == _discrete_index)
		ThemePalette.apply_wooden_button_style(_discrete_buttons[i], ThemePalette.WARM_CREAM, ThemePalette.INK_DARK, is_sel)

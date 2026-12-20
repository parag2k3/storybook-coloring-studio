class_name InstrumentSwatch
extends Control

## Bottom Color Tray Swatch
## Dynamically renders as the active coloring instrument (Crayon, Marker,
## Paintbrush, or Paint Bucket) tinted with this swatch's color, popping up
## with a playful bounce when selected.

signal color_picked(color_index: int, color: Color)

var color_index: int = 0
var swatch_color: Color = Color.RED
var display_tool: int = ColoringCanvas.Tool.CRAYON
var is_selected: bool = false
var compact: bool = false

var _lift_offset: float = 0.0
var _target_lift: float = 0.0


func _ready() -> void:
	_apply_min_size()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_target_lift()


func _apply_min_size() -> void:
	custom_minimum_size = Vector2(124, 120) if compact else Vector2(148, 178)


func setup(idx: int, col: Color, tool_id: int, selected: bool, is_compact: bool = false) -> void:
	color_index = idx
	swatch_color = col
	compact = is_compact
	_apply_min_size()
	if tool_id != ColoringCanvas.Tool.ERASER:
		display_tool = tool_id
	is_selected = selected
	_update_target_lift()
	queue_redraw()


func set_display_tool(tool_id: int) -> void:
	if tool_id == ColoringCanvas.Tool.ERASER:
		return
	if display_tool != tool_id:
		display_tool = tool_id
		queue_redraw()


func set_selected(selected: bool) -> void:
	if is_selected != selected:
		is_selected = selected
		_update_target_lift()
		queue_redraw()


func _update_target_lift() -> void:
	_target_lift = (-18.0 if compact else -26.0) if is_selected else 0.0
	set_process(true)


func _process(delta: float) -> void:
	if absf(_lift_offset - _target_lift) > 0.25:
		_lift_offset = lerpf(_lift_offset, _target_lift, minf(1.0, delta * 16.0))
		queue_redraw()
	else:
		_lift_offset = _target_lift
		set_process(false)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		tapped = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			tapped = true
	if tapped:
		color_picked.emit(color_index, swatch_color)
		accept_event()


func _draw() -> void:
	var s: float = clampf(size.y / 178.0, 0.58, 1.0) if compact else 1.0
	var w: float = size.x / s
	var h: float = size.y / s
	var cx: float = w * 0.5
	var base_y: float = h + 18.0 + _lift_offset
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))

	# Soft warm selection glow behind active instrument
	if is_selected:
		draw_circle(Vector2(cx, h * 0.54 + _lift_offset), minf(w, h) * 0.42, Color(1.0, 0.96, 0.84, 0.85))
		draw_arc(Vector2(cx, h * 0.54 + _lift_offset), minf(w, h) * 0.42, 0.0, TAU, 36, ThemePalette.ACCENT_CORAL, 5.0, true)

	match display_tool:
		ColoringCanvas.Tool.CRAYON:
			_draw_crayon(cx, base_y)
		ColoringCanvas.Tool.MARKER:
			_draw_marker(cx, base_y)
		ColoringCanvas.Tool.PAINTBRUSH:
			_draw_paintbrush(cx, base_y)
		ColoringCanvas.Tool.PENCIL:
			_draw_pencil(cx, base_y)
		ColoringCanvas.Tool.BUCKET:
			_draw_bucket(cx, h * 0.58 + _lift_offset)
		_:
			_draw_paintbrush(cx, base_y)


func _draw_crayon(cx: float, base_y: float) -> void:
	var bw: float = 54.0
	var bh: float = 128.0
	var top_y: float = base_y - bh
	var tip_y: float = top_y - 38.0
	var ink := ThemePalette.INK_DARK
	var shadow := Color(0.2, 0.14, 0.1, 0.22)

	# Drop shadow
	var sh_pts := PackedVector2Array([
		Vector2(cx - bw * 0.5 + 5, base_y),
		Vector2(cx - bw * 0.5 + 5, top_y + 4),
		Vector2(cx - 10 + 5, tip_y + 4),
		Vector2(cx + 10 + 5, tip_y + 4),
		Vector2(cx + bw * 0.5 + 5, top_y + 4),
		Vector2(cx + bw * 0.5 + 5, base_y),
	])
	draw_colored_polygon(sh_pts, shadow)

	# Wax body & tip
	var tip_pts := PackedVector2Array([
		Vector2(cx - bw * 0.48, top_y + 2),
		Vector2(cx - 10, tip_y),
		Vector2(cx + 10, tip_y),
		Vector2(cx + bw * 0.48, top_y + 2),
	])
	draw_colored_polygon(tip_pts, swatch_color)
	draw_rect(Rect2(cx - bw * 0.5, top_y, bw, bh), swatch_color)

	# Paper wrapper
	var wrap_col: Color = swatch_color.lightened(0.42)
	draw_rect(Rect2(cx - bw * 0.5, top_y + 20, bw, bh - 24), wrap_col)
	# Classic double dark crayon stripes
	draw_rect(Rect2(cx - bw * 0.5, top_y + 30, bw, 9), ink)
	draw_rect(Rect2(cx - bw * 0.5, top_y + 92, bw, 9), ink)
	# Center oval badge on wrapper
	draw_circle(Vector2(cx, top_y + 65), 14.0, swatch_color)
	# Gloss highlight
	draw_rect(Rect2(cx - bw * 0.34, top_y + 4, 8, bh - 12), Color(1, 1, 1, 0.28))

	# Clean storybook outline
	var outline_pts := PackedVector2Array([
		Vector2(cx - bw * 0.5, base_y),
		Vector2(cx - bw * 0.5, top_y),
		Vector2(cx - 10, tip_y),
		Vector2(cx + 10, tip_y),
		Vector2(cx + bw * 0.5, top_y),
		Vector2(cx + bw * 0.5, base_y),
	])
	draw_polyline(outline_pts, ink, 4.0, true)


func _draw_marker(cx: float, base_y: float) -> void:
	var bw: float = 56.0
	var bh: float = 112.0
	var top_y: float = base_y - bh
	var collar_y: float = top_y - 22.0
	var tip_y: float = collar_y - 26.0
	var ink := ThemePalette.INK_DARK

	# Drop shadow
	draw_rect(Rect2(cx - bw * 0.5 + 5, top_y + 4, bw, bh), Color(0.2, 0.14, 0.1, 0.2))

	# Felt bullet tip
	draw_circle(Vector2(cx, tip_y + 10), 11.0, swatch_color)
	draw_rect(Rect2(cx - 11, tip_y + 10, 22, 18), swatch_color)

	# Tapered white collar
	var collar_pts := PackedVector2Array([
		Vector2(cx - bw * 0.44, top_y + 2),
		Vector2(cx - 15, collar_y),
		Vector2(cx + 15, collar_y),
		Vector2(cx + bw * 0.44, top_y + 2),
	])
	draw_colored_polygon(collar_pts, ThemePalette.WARM_CREAM)
	draw_polyline(collar_pts, ink, 3.5, true)

	# White barrel with chunky colored band
	draw_rect(Rect2(cx - bw * 0.5, top_y, bw, bh), ThemePalette.PAPER_CREAM)
	draw_rect(Rect2(cx - bw * 0.5, top_y + 16, bw, 58), swatch_color)
	draw_rect(Rect2(cx - bw * 0.34, top_y + 6, 9, bh - 12), Color(1, 1, 1, 0.35))
	draw_rect(Rect2(cx - bw * 0.5, top_y, bw, bh), ink, false, 4.0)


func _draw_paintbrush(cx: float, base_y: float) -> void:
	var handle_w: float = 34.0
	var handle_top: float = base_y - 88.0
	var ferrule_top: float = handle_top - 26.0
	var tip_y: float = ferrule_top - 52.0
	var ink := ThemePalette.INK_DARK

	# Wooden handle
	draw_rect(Rect2(cx - handle_w * 0.5 + 4, handle_top + 4, handle_w, 92), Color(0.2, 0.14, 0.1, 0.2))
	draw_rect(Rect2(cx - handle_w * 0.5, handle_top, handle_w, 92), ThemePalette.BIRCH_WOOD)
	draw_rect(Rect2(cx - handle_w * 0.5, handle_top, handle_w, 92), ink, false, 3.5)

	# Silver metal ferrule
	draw_rect(Rect2(cx - 20, ferrule_top, 40, 28), Color("#D8DEE4"))
	draw_rect(Rect2(cx - 20, ferrule_top, 40, 28), ink, false, 3.5)
	draw_line(Vector2(cx - 18, ferrule_top + 14), Vector2(cx + 18, ferrule_top + 14), Color("#8B95A1"), 2.5)

	# Soft teardrop bristles dipped in paint color
	var bristle_pts := PackedVector2Array([
		Vector2(cx - 20, ferrule_top + 2),
		Vector2(cx - 26, ferrule_top - 18),
		Vector2(cx - 14, tip_y + 14),
		Vector2(cx, tip_y),
		Vector2(cx + 14, tip_y + 14),
		Vector2(cx + 26, ferrule_top - 18),
		Vector2(cx + 20, ferrule_top + 2),
	])
	draw_colored_polygon(bristle_pts, swatch_color)
	draw_circle(Vector2(cx - 7, ferrule_top - 20), 6.0, Color(1, 1, 1, 0.35))
	draw_polyline(bristle_pts, ink, 3.5, true)


func _draw_pencil(cx: float, base_y: float) -> void:
	var bw: float = 40.0
	var bh: float = 112.0
	var top_y: float = base_y - bh
	var tip_y: float = top_y - 52.0
	var lead_y: float = top_y - 34.0
	var ink := ThemePalette.INK_DARK

	# Drop shadow
	draw_rect(Rect2(cx - bw * 0.5 + 5, top_y + 4, bw, bh), Color(0.2, 0.14, 0.1, 0.2))

	# Hexagonal colored wood barrel (3 shaded facets)
	draw_rect(Rect2(cx - bw * 0.5, top_y, bw, bh), swatch_color)
	draw_rect(Rect2(cx - bw * 0.5, top_y, bw * 0.30, bh), swatch_color.lightened(0.20))
	draw_rect(Rect2(cx + bw * 0.20, top_y, bw * 0.30, bh), swatch_color.darkened(0.18))
	draw_line(Vector2(cx - bw * 0.20, top_y), Vector2(cx - bw * 0.20, base_y), Color(1, 1, 1, 0.25), 2.0)
	draw_line(Vector2(cx + bw * 0.20, top_y), Vector2(cx + bw * 0.20, base_y), Color(0, 0, 0, 0.18), 2.0)

	# Shaved tan wood cone
	var wood_pts := PackedVector2Array([
		Vector2(cx - bw * 0.5, top_y + 2),
		Vector2(cx, tip_y),
		Vector2(cx + bw * 0.5, top_y + 2),
	])
	draw_colored_polygon(wood_pts, ThemePalette.BIRCH_WOOD)

	# Colored graphite lead tip
	var lead_w: float = bw * 0.18
	var lead_pts := PackedVector2Array([
		Vector2(cx - lead_w, lead_y),
		Vector2(cx, tip_y),
		Vector2(cx + lead_w, lead_y),
	])
	draw_colored_polygon(lead_pts, swatch_color)

	# Clean storybook outline
	var outline_pts := PackedVector2Array([
		Vector2(cx - bw * 0.5, base_y),
		Vector2(cx - bw * 0.5, top_y),
		Vector2(cx, tip_y),
		Vector2(cx + bw * 0.5, top_y),
		Vector2(cx + bw * 0.5, base_y),
	])
	draw_polyline(outline_pts, ink, 3.8, true)
	draw_line(Vector2(cx - bw * 0.5, top_y), Vector2(cx + bw * 0.5, top_y), ink, 3.0)


func _draw_bucket(cx: float, cy: float) -> void:
	var ink := ThemePalette.INK_DARK
	# Wire handle arc
	draw_arc(Vector2(cx, cy - 18), 36.0, PI, TAU, 24, Color("#7A8490"), 5.0, true)

	# Bucket trapezoid body
	var body_pts := PackedVector2Array([
		Vector2(cx - 42, cy - 20),
		Vector2(cx + 42, cy - 20),
		Vector2(cx + 32, cy + 44),
		Vector2(cx - 32, cy + 44),
	])
	var sh_pts := PackedVector2Array([
		Vector2(cx - 37, cy - 15),
		Vector2(cx + 47, cy - 15),
		Vector2(cx + 37, cy + 49),
		Vector2(cx - 27, cy + 49),
	])
	draw_colored_polygon(sh_pts, Color(0.2, 0.14, 0.1, 0.2))
	draw_colored_polygon(body_pts, ThemePalette.PAPER_CREAM)

	# Paint fill & drip spilling over rim
	var paint_band := PackedVector2Array([
		Vector2(cx - 41, cy - 20),
		Vector2(cx + 41, cy - 20),
		Vector2(cx + 36, cy + 16),
		Vector2(cx - 36, cy + 16),
	])
	draw_colored_polygon(paint_band, swatch_color)
	draw_circle(Vector2(cx - 14, cy + 18), 11.0, swatch_color)
	draw_circle(Vector2(cx + 16, cy + 24), 9.0, swatch_color)

	# Rim ellipse & outline
	draw_polyline(PackedVector2Array([
		body_pts[0], body_pts[1], body_pts[2], body_pts[3], body_pts[0]
	]), ink, 4.0, true)
	draw_rect(Rect2(cx - 46, cy - 28, 92, 14), ThemePalette.BIRCH_WOOD)
	draw_rect(Rect2(cx - 46, cy - 28, 92, 14), ink, false, 3.5)

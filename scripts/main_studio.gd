extends Control

## Main Studio Coordinator for Storybook Coloring Studio
## Assembles the Playful Toybox / Storybook layout:
## - Top Wooden Action Bar: Coloring Pages, Undo, Redo, Clear (undoable)
## - Left Tool Dock: Crayon, Marker, Paintbrush, Paint Bucket, Eraser + Size Selector
## - Center Storybook Framed Canvas (2-layer paint + locked always-visible outlines)
## - Bottom Color Tray: 12 colors shaped like the active coloring instrument
## - Unified Splash Overlay + Unified 3.0s Parental Gate

var _canvas: ColoringCanvas = null
var _canvas_aspect: AspectRatioContainer = null
var _tool_dock: ToolDock = null
var _page_picker: PagePickerModal = null
var _parental_gate: ParentalGate = null
var _swatches: Array[InstrumentSwatch] = []
var _tray_panel: PanelContainer = null
var _swatch_grid: GridContainer = null
var _undo_btn: Button = null
var _redo_btn: Button = null
var _reset_zoom_btn: Button = null

var _selected_color_idx: int = 0
var _last_drawing_tool: int = ColoringCanvas.Tool.PAINTBRUSH
var _is_blank_page: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_layout()
	_attach_overlays()
	_apply_initial_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _canvas != null:
			_canvas.save_autosave()


func _build_layout() -> void:
	# Soft pastel storybook background
	var bg := ColorRect.new()
	bg.color = ThemePalette.PASTEL_SKY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 24)
	root_margin.add_theme_constant_override("margin_right", 24)
	root_margin.add_theme_constant_override("margin_top", 18)
	root_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(root_margin)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 16)
	root_margin.add_child(main_v)

	# --- TOP ACTION BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 128)
	top_bar.add_theme_constant_override("separation", 18)
	main_v.add_child(top_bar)

	var pages_btn := Button.new()
	pages_btn.text = "📖  Coloring Pages"
	pages_btn.custom_minimum_size = Vector2(360, 120)
	pages_btn.add_theme_font_size_override("font_size", 32)
	ThemePalette.apply_wooden_button_style(pages_btn, ThemePalette.PASTEL_PEACH, ThemePalette.INK_DARK)
	pages_btn.pressed.connect(func():
		AudioSynth.play_tool_select(0)
		_page_picker.open_picker()
	)
	top_bar.add_child(pages_btn)

	_undo_btn = Button.new()
	_undo_btn.text = "↩  Undo"
	_undo_btn.custom_minimum_size = Vector2(210, 120)
	_undo_btn.add_theme_font_size_override("font_size", 32)
	ThemePalette.apply_wooden_button_style(_undo_btn, ThemePalette.BIRCH_WOOD, ThemePalette.INK_DARK)
	_undo_btn.pressed.connect(_on_undo_pressed)
	top_bar.add_child(_undo_btn)

	_redo_btn = Button.new()
	_redo_btn.text = "↪  Redo"
	_redo_btn.custom_minimum_size = Vector2(210, 120)
	_redo_btn.add_theme_font_size_override("font_size", 32)
	ThemePalette.apply_wooden_button_style(_redo_btn, ThemePalette.BIRCH_WOOD, ThemePalette.INK_DARK)
	_redo_btn.pressed.connect(_on_redo_pressed)
	top_bar.add_child(_redo_btn)

	var clear_btn := Button.new()
	clear_btn.text = "✨  Clear"
	clear_btn.custom_minimum_size = Vector2(210, 120)
	clear_btn.add_theme_font_size_override("font_size", 32)
	ThemePalette.apply_wooden_button_style(clear_btn, ThemePalette.PASTEL_MINT, ThemePalette.INK_DARK)
	clear_btn.pressed.connect(_on_clear_pressed)
	top_bar.add_child(clear_btn)

	_reset_zoom_btn = Button.new()
	_reset_zoom_btn.text = "🔍  1×"
	_reset_zoom_btn.custom_minimum_size = Vector2(180, 120)
	_reset_zoom_btn.add_theme_font_size_override("font_size", 32)
	ThemePalette.apply_wooden_button_style(_reset_zoom_btn, ThemePalette.PASTEL_SKY, ThemePalette.INK_DARK)
	_reset_zoom_btn.visible = false
	_reset_zoom_btn.pressed.connect(func():
		AudioSynth.play_whoosh()
		_canvas.reset_view()
	)
	top_bar.add_child(_reset_zoom_btn)

	# Spacer leaving clean room on top-right for the 3.0s Parent Lock badge
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)

	var lock_reserve := Control.new()
	lock_reserve.custom_minimum_size = Vector2(150, 120)
	top_bar.add_child(lock_reserve)

	# --- MIDDLE WORKSPACE (LEFT TOOL DOCK + STORYBOOK CANVAS) ---
	var mid_h := HBoxContainer.new()
	mid_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_h.add_theme_constant_override("separation", 20)
	main_v.add_child(mid_h)

	_tool_dock = ToolDock.new()
	_tool_dock.tool_selected.connect(_on_tool_selected)
	_tool_dock.brush_radius_changed.connect(_on_brush_radius_changed)
	mid_h.add_child(_tool_dock)

	# Aspect-ratio wrapper: locked to 16:10 for coloring pages, expands to fill all space on Blank Paper
	_canvas_aspect = AspectRatioContainer.new()
	_canvas_aspect.ratio = float(ColoringCanvas.CANVAS_W) / float(ColoringCanvas.CANVAS_H)
	_canvas_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_canvas_aspect.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	_canvas_aspect.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	_canvas_aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas_aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas_aspect.resized.connect(_update_canvas_aspect_ratio)
	mid_h.add_child(_canvas_aspect)

	# Storybook wooden frame around the drawing paper
	var canvas_frame := PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.BIRCH_WOOD, ThemePalette.BIRCH_BORDER, 36, 8, 14))
	_canvas_aspect.add_child(canvas_frame)

	var canvas_pad := MarginContainer.new()
	canvas_pad.add_theme_constant_override("margin_left", 16)
	canvas_pad.add_theme_constant_override("margin_right", 16)
	canvas_pad.add_theme_constant_override("margin_top", 16)
	canvas_pad.add_theme_constant_override("margin_bottom", 16)
	canvas_frame.add_child(canvas_pad)

	_canvas = ColoringCanvas.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.history_changed.connect(_on_history_changed)
	_canvas.bucket_filled.connect(func(): AudioSynth.play_bucket_plop())
	_canvas.view_transform_changed.connect(_on_view_transform_changed)
	canvas_pad.add_child(_canvas)

	# --- BOTTOM COLOR CHOOSER TRAY ---
	_tray_panel = PanelContainer.new()
	_tray_panel.custom_minimum_size = Vector2(0, 198)
	_tray_panel.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.WARM_CREAM, ThemePalette.BIRCH_BORDER, 32, 6, 12))
	main_v.add_child(_tray_panel)

	var tray_margin := MarginContainer.new()
	tray_margin.add_theme_constant_override("margin_left", 18)
	tray_margin.add_theme_constant_override("margin_right", 18)
	tray_margin.add_theme_constant_override("margin_top", 8)
	tray_margin.add_theme_constant_override("margin_bottom", 6)
	_tray_panel.add_child(tray_margin)

	_swatch_grid = GridContainer.new()
	_swatch_grid.columns = 12
	_swatch_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_swatch_grid.add_theme_constant_override("h_separation", 8)
	_swatch_grid.add_theme_constant_override("v_separation", 4)
	tray_margin.add_child(_swatch_grid)

	_rebuild_color_tray(false)


func _rebuild_color_tray(advanced: bool) -> void:
	if _swatch_grid == null or _tray_panel == null:
		return
	for child in _swatch_grid.get_children():
		child.queue_free()
	_swatches.clear()

	var palette: Array[Dictionary] = ThemePalette.ADVANCED_DRAWING_COLORS if advanced else ThemePalette.DRAWING_COLORS
	_tray_panel.custom_minimum_size = Vector2(0, 268) if advanced else Vector2(0, 198)
	if _selected_color_idx >= palette.size():
		_selected_color_idx = _selected_color_idx % palette.size()

	var active_display_tool: int = _last_drawing_tool
	for i in range(palette.size()):
		var col: Color = palette[i]["color"]
		var sw := InstrumentSwatch.new()
		sw.setup(i, col, active_display_tool, i == _selected_color_idx, advanced)
		sw.color_picked.connect(_on_color_picked)
		_swatch_grid.add_child(sw)
		_swatches.append(sw)

	var cur_col: Color = palette[_selected_color_idx]["color"]
	if _canvas != null:
		_canvas.set_color(cur_col)
	if _tool_dock != null:
		_tool_dock.set_active_color(cur_col)
	call_deferred("_update_canvas_aspect_ratio")


func _attach_overlays() -> void:
	_page_picker = PagePickerModal.new()
	_page_picker.page_selected.connect(_on_page_selected)
	add_child(_page_picker)

	_parental_gate = ParentalGate.new()
	_parental_gate.size_mode_changed.connect(func(mode: String):
		_tool_dock.set_size_selector_mode(mode)
	)
	_parental_gate.stay_in_lines_changed.connect(func(enabled: bool):
		_canvas.set_stay_in_lines(enabled)
	)
	_parental_gate.zoom_pan_changed.connect(func(enabled: bool):
		_apply_advanced_mode(enabled)
	)
	_parental_gate.save_gallery_requested.connect(_on_save_gallery_requested)
	_parental_gate.exit_app_requested.connect(func():
		_canvas.save_autosave()
		get_tree().quit()
	)
	add_child(_parental_gate)

	var splash := SplashOverlay.new()
	add_child(splash)


func _apply_initial_state() -> void:
	_tool_dock.set_size_selector_mode(AppSettings.size_selector_mode)
	_canvas.set_stay_in_lines(AppSettings.stay_in_lines)
	_apply_advanced_mode(AppSettings.zoom_pan_enabled)

	# Restore active coloring page + autosaved strokes
	var saved_page_id: String = AppSettings.active_page_id
	var page_path: String = _page_picker.get_page_path_by_id(saved_page_id)
	_is_blank_page = page_path.is_empty()
	_canvas.load_coloring_page(saved_page_id, page_path, true)
	_canvas.load_autosave()
	_update_canvas_aspect_ratio()
	call_deferred("_update_canvas_aspect_ratio")
	_on_history_changed(_canvas.can_undo(), _canvas.can_redo())


func _apply_advanced_mode(enabled: bool) -> void:
	_canvas.set_zoom_pan_enabled(enabled)
	_tool_dock.set_advanced_mode(enabled)
	if not enabled:
		var cur_tool: int = _canvas.active_tool
		if cur_tool == ColoringCanvas.Tool.CRAYON or cur_tool == ColoringCanvas.Tool.MARKER or cur_tool == ColoringCanvas.Tool.PENCIL:
			_last_drawing_tool = ColoringCanvas.Tool.PAINTBRUSH
			_canvas.set_tool(ColoringCanvas.Tool.PAINTBRUSH)
			_tool_dock.set_selected_tool(ColoringCanvas.Tool.PAINTBRUSH)
	_rebuild_color_tray(enabled)


func _on_view_transform_changed(z: float) -> void:
	if _reset_zoom_btn != null:
		_reset_zoom_btn.visible = z > 1.02


func _update_canvas_aspect_ratio() -> void:
	if _canvas_aspect == null:
		return
	if _is_blank_page:
		var sz := _canvas_aspect.size
		if sz.x > 1.0 and sz.y > 1.0:
			_canvas_aspect.ratio = sz.x / sz.y
	else:
		_canvas_aspect.ratio = float(ColoringCanvas.CANVAS_W) / float(ColoringCanvas.CANVAS_H)


func _on_color_picked(color_index: int, col: Color) -> void:
	_selected_color_idx = color_index
	AudioSynth.play_color_note(color_index)
	_canvas.set_color(col)
	_tool_dock.set_active_color(col)
	# If Eraser was active, tapping a color naturally returns to the last drawing tool!
	if _canvas.active_tool == ColoringCanvas.Tool.ERASER:
		_canvas.set_tool(_last_drawing_tool)
		_tool_dock.set_selected_tool(_last_drawing_tool)
	for i in range(_swatches.size()):
		_swatches[i].set_selected(i == color_index)


func _on_tool_selected(tool_id: int) -> void:
	AudioSynth.play_tool_select(tool_id)
	_canvas.set_tool(tool_id)
	if tool_id != ColoringCanvas.Tool.ERASER:
		_last_drawing_tool = tool_id
		for sw in _swatches:
			sw.set_display_tool(tool_id)


func _on_brush_radius_changed(radius: float) -> void:
	_canvas.set_brush_radius(radius)
	AudioSynth.play_tool_select(int(radius) % 5)


func _on_undo_pressed() -> void:
	if _canvas.undo():
		AudioSynth.play_whoosh()


func _on_redo_pressed() -> void:
	if _canvas.redo():
		AudioSynth.play_whoosh()


func _on_clear_pressed() -> void:
	_canvas.clear_canvas()
	AudioSynth.play_whoosh()


func _on_history_changed(can_undo: bool, can_redo: bool) -> void:
	if _undo_btn != null:
		_undo_btn.disabled = not can_undo
	if _redo_btn != null:
		_redo_btn.disabled = not can_redo


func _on_page_selected(page_id: String, res_path: String) -> void:
	AppSettings.set_active_page_id(page_id)
	_is_blank_page = res_path.is_empty()
	_update_canvas_aspect_ratio()
	_canvas.load_coloring_page(page_id, res_path, true)


func _on_save_gallery_requested() -> void:
	var saved_path: String = _canvas.export_to_gallery()
	if not saved_path.is_empty():
		AudioSynth.play_success_chime()
		_parental_gate.show_export_status("Saved! " + saved_path.get_file())
	else:
		_parental_gate.show_export_status("Could not save image.")

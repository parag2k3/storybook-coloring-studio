class_name ParentalGate
extends CanvasLayer

## Unified Toddler Arcade Parental Gate
## - 3.0-second continuous press-and-hold on corner wooden lock badge
##   (with radial progress ring) OR two-finger simultaneous downward drag.
## - Grown-Ups Menu:
##   * Size Selector Mode: 3 Chunky Sizes vs. Sliding Scale
##   * Stay-in-the-Lines Assist: ON / OFF
##   * Sound Effects: ON / OFF
##   * Save Drawing to Photos / Gallery
##   * Exit App

signal size_mode_changed(mode: String)
signal stay_in_lines_changed(enabled: bool)
signal sound_toggled(enabled: bool)
signal zoom_pan_changed(enabled: bool)
signal extra_tools_changed(enabled: bool)
signal extra_colors_changed(enabled: bool)
signal save_gallery_requested
signal exit_app_requested

const HOLD_DURATION_SEC: float = 3.0
const TWO_FINGER_DRAG_THRESHOLD: float = 220.0
const LOCK_RADIUS: float = 62.0  # 124x124px target (>= 120x120px)

var _is_holding_lock: bool = false
var _hold_touch_index: int = -1
var _hold_elapsed: float = 0.0
var _menu_open: bool = false

var _two_finger_starts: Dictionary = {}
var _two_finger_current: Dictionary = {}

var _lock_ring_node: Control = null
var _modal_backdrop: ColorRect = null
var _discrete_btn: Button = null
var _slider_btn: Button = null
var _stay_in_lines_btn: Button = null
var _sound_btn: Button = null
var _zoom_pan_btn: Button = null
var _extra_tools_btn: Button = null
var _extra_colors_btn: Button = null
var _export_status_label: Label = null


class LockBadgeControl extends Control:
	var gate_ref: ParentalGate = null

	func _draw() -> void:
		if gate_ref == null:
			return
		var center: Vector2 = gate_ref.get_lock_center()
		var r: float = LOCK_RADIUS
		# Wooden stamp lock badge
		draw_circle(center + Vector2(0, 4), r, Color(0.24, 0.17, 0.11, 0.22))
		draw_circle(center, r, ThemePalette.BIRCH_WOOD)
		draw_arc(center, r, 0, TAU, 36, ThemePalette.BIRCH_BORDER, 5.0, true)

		# Padlock shackle & body
		draw_arc(center + Vector2(0, -8), 16.0, PI, TAU, 20, ThemePalette.INK_DARK, 6.0, true)
		draw_rect(Rect2(center.x - 22, center.y - 6, 44, 34), ThemePalette.INK_DARK)
		draw_circle(center + Vector2(0, 9), 5.5, ThemePalette.WARM_CREAM)

		# Radial 3.0s hold progress ring
		var prog: float = clampf(gate_ref._hold_elapsed / HOLD_DURATION_SEC, 0.0, 1.0)
		if prog > 0.01:
			draw_arc(center, r + 9.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 48, ThemePalette.ACCENT_CORAL, 10.0, true)


func _ready() -> void:
	layer = 50
	_build_lock_overlay()
	_build_parent_modal()
	_sync_from_settings()


func get_lock_center() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 100.0:
		return Vector2(2460.0, 82.0)
	return Vector2(vp.x - 94.0, 82.0)


func is_point_on_lock_button(pos: Vector2) -> bool:
	return pos.distance_to(get_lock_center()) <= LOCK_RADIUS * 1.25  # 1.25x forgiving hitbox


func _process(delta: float) -> void:
	if _is_holding_lock and not _menu_open:
		_hold_elapsed += delta
		if _lock_ring_node != null:
			_lock_ring_node.queue_redraw()
		if _hold_elapsed >= HOLD_DURATION_SEC:
			_is_holding_lock = false
			_hold_touch_index = -1
			_hold_elapsed = 0.0
			open_parent_menu()
	elif _hold_elapsed > 0.0:
		_hold_elapsed = maxf(0.0, _hold_elapsed - delta * 3.5)
		if _lock_ring_node != null:
			_lock_ring_node.queue_redraw()


func _input(event: InputEvent) -> void:
	if _menu_open:
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var pos: Vector2 = st.position
		if st.pressed:
			if is_point_on_lock_button(pos) and not _is_holding_lock:
				_is_holding_lock = true
				_hold_touch_index = st.index
				_hold_elapsed = 0.0
				get_viewport().set_input_as_handled()
			else:
				_two_finger_starts[st.index] = pos
				_two_finger_current[st.index] = pos
		else:
			if st.index == _hold_touch_index:
				_is_holding_lock = false
				_hold_touch_index = -1
			_two_finger_starts.erase(st.index)
			_two_finger_current.erase(st.index)

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _hold_touch_index:
			if not is_point_on_lock_button(sd.position):
				_is_holding_lock = false
				_hold_touch_index = -1
			else:
				get_viewport().set_input_as_handled()
		elif _two_finger_starts.has(sd.index):
			_two_finger_current[sd.index] = sd.position
			_check_two_finger_drag_unlock()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if is_point_on_lock_button(mb.position):
					_is_holding_lock = true
					_hold_touch_index = -99
					_hold_elapsed = 0.0
					get_viewport().set_input_as_handled()
			elif _hold_touch_index == -99:
				_is_holding_lock = false
				_hold_touch_index = -1


func _check_two_finger_drag_unlock() -> void:
	if _two_finger_starts.size() != 2:
		return
	var keys: Array = _two_finger_starts.keys()
	var s0: Vector2 = _two_finger_starts[keys[0]]
	var s1: Vector2 = _two_finger_starts[keys[1]]
	var c0: Vector2 = _two_finger_current[keys[0]]
	var c1: Vector2 = _two_finger_current[keys[1]]
	var top_band: float = 160.0 if AppSettings.zoom_pan_enabled else 600.0
	if s0.y < top_band and s1.y < top_band:
		if (c0.y - s0.y) >= TWO_FINGER_DRAG_THRESHOLD and (c1.y - s1.y) >= TWO_FINGER_DRAG_THRESHOLD:
			_two_finger_starts.clear()
			_two_finger_current.clear()
			open_parent_menu()


func open_parent_menu() -> void:
	_menu_open = true
	_sync_from_settings()
	if _export_status_label != null:
		_export_status_label.text = ""
	if _modal_backdrop != null:
		_modal_backdrop.visible = true
	AudioSynth.play_success_chime()


func close_parent_menu() -> void:
	_menu_open = false
	if _modal_backdrop != null:
		_modal_backdrop.visible = false


func show_export_status(msg: String) -> void:
	if _export_status_label != null:
		_export_status_label.text = msg


func _apply_toggle_pill_style(btn: Button, is_on: bool) -> void:
	if btn == null:
		return
	btn.text = "ON" if is_on else "OFF"
	if is_on:
		ThemePalette.apply_wooden_button_style(btn, ThemePalette.ACCENT_SAGE, Color("#FFFFFF"), false)
	else:
		ThemePalette.apply_wooden_button_style(btn, ThemePalette.BIRCH_WOOD, ThemePalette.INK_DARK, false)


func _sync_from_settings() -> void:
	if _discrete_btn == null:
		return
	var mode: String = AppSettings.size_selector_mode
	ThemePalette.apply_wooden_button_style(_discrete_btn, ThemePalette.PASTEL_MINT, ThemePalette.INK_DARK, mode == "discrete")
	ThemePalette.apply_wooden_button_style(_slider_btn, ThemePalette.PASTEL_SKY, ThemePalette.INK_DARK, mode == "slider")
	_apply_toggle_pill_style(_stay_in_lines_btn, AppSettings.stay_in_lines)
	_apply_toggle_pill_style(_sound_btn, AppSettings.sound_enabled)
	_apply_toggle_pill_style(_zoom_pan_btn, AppSettings.zoom_pan_enabled)
	_apply_toggle_pill_style(_extra_tools_btn, AppSettings.extra_tools_enabled)
	_apply_toggle_pill_style(_extra_colors_btn, AppSettings.extra_colors_enabled)


func _make_toggle_card(title_text: String, desc_text: String, on_toggled: Callable) -> Dictionary:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.PAPER_CREAM, ThemePalette.BIRCH_DARK, 22, 3, 2))
	card.mouse_filter = Control.MOUSE_FILTER_PASS

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	pad.add_child(row)

	var text_v := VBoxContainer.new()
	text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_v.add_theme_constant_override("separation", 4)
	text_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_v)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", Color("#231F20"))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_v.add_child(lbl)

	var sub := Label.new()
	sub.text = desc_text
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", ThemePalette.INK_MUTED)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_v.add_child(sub)

	var pill := Button.new()
	pill.custom_minimum_size = Vector2(168, 76)
	pill.add_theme_font_size_override("font_size", 30)
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.pressed.connect(on_toggled)
	row.add_child(pill)

	return {"card": card, "button": pill}


func _build_lock_overlay() -> void:
	var badge := LockBadgeControl.new()
	badge.gate_ref = self
	badge.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	_lock_ring_node = badge


func _build_parent_modal() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.color = Color(0.14, 0.10, 0.07, 0.72)
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1340, 1280)
	panel.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.WARM_CREAM, ThemePalette.BIRCH_BORDER, 40, 8, 18))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	panel.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 18)
	margin.add_child(root_v)

	# Header
	var header := HBoxContainer.new()
	root_v.add_child(header)

	var title := Label.new()
	title.text = "Grown-Ups Menu"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#231F20"))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.custom_minimum_size = Vector2(190, 92)
	close_btn.add_theme_font_size_override("font_size", 32)
	ThemePalette.apply_wooden_button_style(close_btn, ThemePalette.PASTEL_PEACH, Color("#231F20"))
	close_btn.pressed.connect(close_parent_menu)
	header.add_child(close_btn)

	root_v.add_child(HSeparator.new())

	# Scrollable settings area so every card stays readable on any screen size
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	root_v.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	scroll.add_child(vbox)

	# 1. Brush Size Selector Style Card
	var size_card := PanelContainer.new()
	size_card.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.PAPER_CREAM, ThemePalette.BIRCH_DARK, 22, 3, 2))
	vbox.add_child(size_card)

	var size_pad := MarginContainer.new()
	size_pad.add_theme_constant_override("margin_left", 24)
	size_pad.add_theme_constant_override("margin_right", 24)
	size_pad.add_theme_constant_override("margin_top", 16)
	size_pad.add_theme_constant_override("margin_bottom", 16)
	size_card.add_child(size_pad)

	var size_row := VBoxContainer.new()
	size_row.add_theme_constant_override("separation", 12)
	size_pad.add_child(size_row)

	var size_lbl := Label.new()
	size_lbl.text = "Brush Size Selector Style"
	size_lbl.add_theme_font_size_override("font_size", 32)
	size_lbl.add_theme_color_override("font_color", Color("#231F20"))
	size_row.add_child(size_lbl)

	var size_btns := HBoxContainer.new()
	size_btns.add_theme_constant_override("separation", 20)
	size_row.add_child(size_btns)

	_discrete_btn = Button.new()
	_discrete_btn.text = "3 Chunky Sizes (Default)"
	_discrete_btn.custom_minimum_size = Vector2(0, 84)
	_discrete_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_discrete_btn.add_theme_font_size_override("font_size", 28)
	_discrete_btn.pressed.connect(func():
		AppSettings.set_size_selector_mode("discrete")
		_sync_from_settings()
		size_mode_changed.emit("discrete")
	)
	size_btns.add_child(_discrete_btn)

	_slider_btn = Button.new()
	_slider_btn.text = "Sliding Scale"
	_slider_btn.custom_minimum_size = Vector2(0, 84)
	_slider_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider_btn.add_theme_font_size_override("font_size", 28)
	_slider_btn.pressed.connect(func():
		AppSettings.set_size_selector_mode("slider")
		_sync_from_settings()
		size_mode_changed.emit("slider")
	)
	size_btns.add_child(_slider_btn)

	# 2. Individual Feature Toggles
	var t_lines := _make_toggle_card(
		"Stay-in-the-Lines Assist",
		"Keeps brush strokes inside coloring page outlines",
		func():
			var next: bool = not AppSettings.stay_in_lines
			AppSettings.set_stay_in_lines(next)
			_sync_from_settings()
			stay_in_lines_changed.emit(next)
	)
	_stay_in_lines_btn = t_lines["button"]
	vbox.add_child(t_lines["card"])

	var t_sound := _make_toggle_card(
		"Playful Sound Effects",
		"Soft pentatonic chimes and paint sounds",
		func():
			var next: bool = not AppSettings.sound_enabled
			AppSettings.set_sound_enabled(next)
			_sync_from_settings()
			sound_toggled.emit(next)
	)
	_sound_btn = t_sound["button"]
	vbox.add_child(t_sound["card"])

	var t_zoom := _make_toggle_card(
		"2-Finger Pinch Zoom & Pan",
		"Pinch to zoom up to 4× and pan around details",
		func():
			var next: bool = not AppSettings.zoom_pan_enabled
			AppSettings.set_zoom_pan_enabled(next)
			_sync_from_settings()
			zoom_pan_changed.emit(next)
	)
	_zoom_pan_btn = t_zoom["button"]
	vbox.add_child(t_zoom["card"])

	var t_tools := _make_toggle_card(
		"Extra Drawing Tools",
		"Adds Crayon, Marker, and Colored Pencil to the dock",
		func():
			var next: bool = not AppSettings.extra_tools_enabled
			AppSettings.set_extra_tools_enabled(next)
			_sync_from_settings()
			extra_tools_changed.emit(next)
	)
	_extra_tools_btn = t_tools["button"]
	vbox.add_child(t_tools["card"])

	var t_colors := _make_toggle_card(
		"24 Colors (Extra Shades)",
		"Doubles the color tray in a single scrollable row",
		func():
			var next: bool = not AppSettings.extra_colors_enabled
			AppSettings.set_extra_colors_enabled(next)
			_sync_from_settings()
			extra_colors_changed.emit(next)
	)
	_extra_colors_btn = t_colors["button"]
	vbox.add_child(t_colors["card"])

	root_v.add_child(HSeparator.new())

	# Footer actions: Save + Exit side-by-side
	var actions_h := HBoxContainer.new()
	actions_h.add_theme_constant_override("separation", 20)
	root_v.add_child(actions_h)

	var save_btn := Button.new()
	save_btn.text = "Save Drawing to Photos / Gallery"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size = Vector2(0, 96)
	save_btn.add_theme_font_size_override("font_size", 30)
	ThemePalette.apply_wooden_button_style(save_btn, ThemePalette.PASTEL_MINT, Color("#231F20"))
	save_btn.pressed.connect(func():
		save_gallery_requested.emit()
	)
	actions_h.add_child(save_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit App"
	exit_btn.custom_minimum_size = Vector2(260, 96)
	exit_btn.add_theme_font_size_override("font_size", 30)
	ThemePalette.apply_wooden_button_style(exit_btn, ThemePalette.BIRCH_WOOD, ThemePalette.ACCENT_CORAL)
	exit_btn.pressed.connect(func():
		exit_app_requested.emit()
	)
	actions_h.add_child(exit_btn)

	_export_status_label = Label.new()
	_export_status_label.text = ""
	_export_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_export_status_label.add_theme_font_size_override("font_size", 24)
	_export_status_label.add_theme_color_override("font_color", ThemePalette.ACCENT_TEAL)
	root_v.add_child(_export_status_label)

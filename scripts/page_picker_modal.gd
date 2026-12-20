class_name PagePickerModal
extends CanvasLayer

## Playful Toybox / Storybook Coloring Page Picker
## Visual-only thumbnail grid with matching wooden stamp category badges
## so 2-4 year olds can pick Animals, Vehicles, Outside, Home & School,
## Underwater, Space, or Blank Paper without reading.

signal page_selected(page_id: String, res_path: String)

var _manifest: Dictionary = {}
var _active_category: String = "animals"
var _backdrop: ColorRect = null
var _cat_bar: HBoxContainer = null
var _scroll: ScrollContainer = null
var _grid: GridContainer = null
var _cat_buttons: Dictionary = {}
var _thumb_cache: Dictionary = {}

var _drag_touch_id: int = -1
var _drag_start_y: float = 0.0
var _drag_start_scroll: int = 0
var _drag_moved: bool = false
var _suppress_card_until_msec: int = 0
const SCROLL_DRAG_THRESHOLD: float = 18.0


func _ready() -> void:
	layer = 35
	_load_manifest()
	_build_modal()
	visible = false


func _input(event: InputEvent) -> void:
	if not visible or _scroll == null:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _drag_touch_id == -1 and _scroll.get_global_rect().has_point(st.position):
				_drag_touch_id = st.index
				_drag_start_y = st.position.y
				_drag_start_scroll = _scroll.scroll_vertical
				_drag_moved = false
		elif st.index == _drag_touch_id:
			if _drag_moved:
				_suppress_card_until_msec = Time.get_ticks_msec() + 180
			_drag_touch_id = -1
			_drag_moved = false
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _drag_touch_id:
			var dy: float = sd.position.y - _drag_start_y
			if absf(dy) >= SCROLL_DRAG_THRESHOLD:
				_drag_moved = true
			if _drag_moved:
				_scroll.scroll_vertical = maxi(0, _drag_start_scroll - int(roundf(dy)))
				get_viewport().set_input_as_handled()


func _load_manifest() -> void:
	var path := "res://assets/pages/manifest.json"
	if not FileAccess.file_exists(path):
		push_warning("PagePickerModal: manifest.json not found")
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_manifest = parsed


func get_page_path_by_id(page_id: String) -> String:
	var pages: Array = _manifest.get("pages", [])
	for p in pages:
		if p is Dictionary and str(p.get("id", "")) == page_id:
			return str(p.get("path", ""))
	return ""


func get_all_pages() -> Array:
	return _manifest.get("pages", [])


func open_picker() -> void:
	visible = true
	_drag_touch_id = -1
	_drag_moved = false
	_select_category(_active_category)


func close_picker() -> void:
	visible = false
	_drag_touch_id = -1
	_drag_moved = false


func _build_modal() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.18, 0.13, 0.09, 0.62)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(2160, 1340)
	frame.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.WARM_CREAM, ThemePalette.BIRCH_BORDER, 40, 8, 18))
	center.add_child(frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 32)
	frame.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 24)
	margin.add_child(root_v)

	# Header bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	root_v.add_child(header)

	var title := Label.new()
	title.text = "Pick a Coloring Page"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", ThemePalette.INK_DARK)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(124, 124)
	close_btn.add_theme_font_size_override("font_size", 44)
	ThemePalette.apply_wooden_button_style(close_btn, ThemePalette.PASTEL_PEACH, ThemePalette.INK_DARK)
	close_btn.pressed.connect(func():
		AudioSynth.play_whoosh()
		close_picker()
	)
	header.add_child(close_btn)

	# Wooden stamp category badge bar
	_cat_bar = HBoxContainer.new()
	_cat_bar.add_theme_constant_override("separation", 14)
	_cat_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root_v.add_child(_cat_bar)

	var cats: Array = _manifest.get("categories", [])
	for c in cats:
		if not (c is Dictionary):
			continue
		var cid: String = str(c.get("id", ""))
		var clabel: String = str(c.get("label", cid))
		var caccent := Color(str(c.get("accent", "#E8D4B7")))
		var btn := Button.new()
		btn.text = clabel
		btn.custom_minimum_size = Vector2(240, 112)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 28)
		btn.set_meta("accent_bg", caccent.lightened(0.55))
		btn.pressed.connect(func():
			AudioSynth.play_tool_select(cats.find(c))
			_select_category(cid)
		)
		_cat_bar.add_child(btn)
		_cat_buttons[cid] = btn

	# Scrollable visual thumbnail grid
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = false
	_scroll.scroll_deadzone = int(SCROLL_DRAG_THRESHOLD)
	root_v.add_child(_scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 28)
	_grid.add_theme_constant_override("v_separation", 28)
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_grid)


func _select_category(cat_id: String) -> void:
	_active_category = cat_id
	if _scroll != null:
		_scroll.scroll_vertical = 0
	for cid in _cat_buttons.keys():
		var btn: Button = _cat_buttons[cid]
		var bg: Color = btn.get_meta("accent_bg", ThemePalette.BIRCH_WOOD)
		ThemePalette.apply_wooden_button_style(btn, bg, ThemePalette.INK_DARK, cid == cat_id)

	for child in _grid.get_children():
		child.queue_free()

	var pages: Array = _manifest.get("pages", [])
	for p in pages:
		if not (p is Dictionary):
			continue
		if str(p.get("category", "")) != cat_id:
			continue
		_add_page_card(p)


func _add_page_card(page_data: Dictionary) -> void:
	var pid: String = str(page_data.get("id", ""))
	var ptitle: String = str(page_data.get("title", ""))
	var ppath: String = str(page_data.get("path", ""))

	var card := Button.new()
	card.custom_minimum_size = Vector2(640, 440)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemePalette.apply_wooden_button_style(card, ThemePalette.PAPER_CREAM, ThemePalette.INK_DARK, false)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 6)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(pad)

	var preview_bg := PanelContainer.new()
	preview_bg.add_theme_stylebox_override("panel", ThemePalette.make_storybook_panel(ThemePalette.PAPER_CREAM, ThemePalette.BIRCH_WOOD, 20, 3, 2))
	preview_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(preview_bg)

	if ppath.is_empty():
		var blank_lbl := Label.new()
		blank_lbl.text = "✨ Free Draw Paper ✨"
		blank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		blank_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		blank_lbl.add_theme_font_size_override("font_size", 36)
		blank_lbl.add_theme_color_override("font_color", ThemePalette.INK_MUTED)
		blank_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_bg.add_child(blank_lbl)
	else:
		var tex_rect := TextureRect.new()
		tex_rect.texture = _get_thumbnail_texture(ppath)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_bg.add_child(tex_rect)

	var lbl := Label.new()
	lbl.text = ptitle
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", ThemePalette.INK_DARK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(lbl)

	card.pressed.connect(func():
		if _drag_moved or Time.get_ticks_msec() < _suppress_card_until_msec:
			return
		AudioSynth.play_success_chime()
		close_picker()
		page_selected.emit(pid, ppath)
	)
	_grid.add_child(card)


func _get_thumbnail_texture(res_path: String) -> Texture2D:
	if _thumb_cache.has(res_path):
		return _thumb_cache[res_path]
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var img := Image.new()
		if img.load(res_path) == OK or img.load(ProjectSettings.globalize_path(res_path)) == OK:
			img.resize(480, 300, Image.INTERPOLATE_BILINEAR)
			tex = ImageTexture.create_from_image(img)
	_thumb_cache[res_path] = tex
	return tex

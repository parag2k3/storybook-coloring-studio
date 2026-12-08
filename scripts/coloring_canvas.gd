class_name ColoringCanvas
extends Control

## Core 2-layer Toddler Drawing & Coloring Engine
## - Layer 1: Paper + Paint Image (1280x800 RGBA8)
## - Layer 2: Locked Coloring Page Outlines (always visible above paint, never erased)
## - Supports Crayon, Marker, Paintbrush, Paint Bucket (scanline flood fill), Eraser
## - Precomputed Region ID Map for Stay-in-the-Lines assist
## - Multi-touch (up to 5 fingers) with 48px edge palm rejection
## - 20-step Undo/Redo (including undoable Clear Canvas) + Auto-save + PNG Export

signal history_changed(can_undo: bool, can_redo: bool)
signal stroke_committed
signal bucket_filled

enum Tool {
	CRAYON,
	MARKER,
	PAINTBRUSH,
	BUCKET,
	ERASER,
}

const CANVAS_W: int = 1280
const CANVAS_H: int = 800
const MAX_TOUCHES: int = 5
const EDGE_PALM_MARGIN: float = 48.0
const MAX_UNDO_STEPS: int = 20
const AUTOSAVE_PATH: String = "user://autosave.png"

var active_tool: int = Tool.CRAYON
var active_color: Color = ThemePalette.DRAWING_COLORS[0]["color"]
var brush_radius: float = 24.0
var stay_in_lines: bool = false
var current_page_id: String = "blank"
var has_outline: bool = false

var _paper_bg: ColorRect = null
var _paint_rect: TextureRect = null
var _outline_rect: TextureRect = null

var _paint_image: Image = null
var _paint_tex: ImageTexture = null
var _outline_image: Image = null
var _outline_mask: PackedByteArray = PackedByteArray()  # 1 = outline barrier, 0 = fillable
var _region_map: PackedInt32Array = PackedInt32Array()  # -1 = outline, >=0 = region id

var _undo_stack: Array[PackedByteArray] = []
var _redo_stack: Array[PackedByteArray] = []
var _active_strokes: Dictionary = {}  # touch_index -> {"last_pos": Vector2, "region_id": int}
var _dirty_texture: bool = false
var _stroke_snapshot_taken: bool = false
var _autosave_timer: float = 0.0
var _autosave_pending: bool = false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_init_layers()
	_push_initial_history()


func _process(delta: float) -> void:
	if _dirty_texture:
		_paint_tex.update(_paint_image)
		_dirty_texture = false
	if _autosave_pending:
		_autosave_timer -= delta
		if _autosave_timer <= 0.0:
			_autosave_pending = false
			save_autosave()


func _init_layers() -> void:
	_paper_bg = ColorRect.new()
	_paper_bg.color = ThemePalette.PAPER_CREAM
	_paper_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paper_bg)

	_paint_image = Image.create(CANVAS_W, CANVAS_H, false, Image.FORMAT_RGBA8)
	_paint_image.fill(Color(0, 0, 0, 0))
	_paint_tex = ImageTexture.create_from_image(_paint_image)

	_paint_rect = TextureRect.new()
	_paint_rect.texture = _paint_tex
	_paint_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paint_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_paint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paint_rect)

	_outline_rect = TextureRect.new()
	_outline_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_outline_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_outline_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_outline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_outline_rect)

	_outline_mask.resize(CANVAS_W * CANVAS_H)
	_outline_mask.fill(0)
	_region_map.resize(CANVAS_W * CANVAS_H)
	_region_map.fill(0)


func set_tool(tool_id: int) -> void:
	active_tool = tool_id


func set_color(c: Color) -> void:
	active_color = c


func set_brush_radius(radius: float) -> void:
	brush_radius = clampf(radius, 8.0, 48.0)


func set_stay_in_lines(enabled: bool) -> void:
	stay_in_lines = enabled


func load_coloring_page(page_id: String, res_path: String, clear_paint: bool = true) -> void:
	current_page_id = page_id
	_active_strokes.clear()

	if res_path.is_empty():
		has_outline = false
		_outline_image = null
		_outline_rect.texture = null
		_outline_mask.fill(0)
		_region_map.fill(0)
	else:
		var img := _load_image_from_res(res_path)
		if img != null:
			if img.get_width() != CANVAS_W or img.get_height() != CANVAS_H:
				img.resize(CANVAS_W, CANVAS_H, Image.INTERPOLATE_BILINEAR)
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			_outline_image = img
			_outline_rect.texture = ImageTexture.create_from_image(_outline_image)
			has_outline = true
			_build_region_map()
		else:
			push_warning("ColoringCanvas: Failed to load page at %s" % res_path)
			has_outline = false
			_outline_image = null
			_outline_rect.texture = null
			_outline_mask.fill(0)
			_region_map.fill(0)

	if clear_paint:
		_paint_image.fill(Color(0, 0, 0, 0))
		_paint_tex.update(_paint_image)
		_undo_stack.clear()
		_redo_stack.clear()
		_push_initial_history()
		_schedule_autosave()


func _load_image_from_res(res_path: String) -> Image:
	# Try direct resource load first (works in exported builds), fallback to Image.load_from_file
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			return (res as Texture2D).get_image()
		if res is Image:
			return (res as Image).duplicate()
	var img := Image.new()
	var err := img.load(res_path)
	if err == OK:
		return img
	var global_path := ProjectSettings.globalize_path(res_path)
	err = img.load(global_path)
	if err == OK:
		return img
	return null


func _build_region_map() -> void:
	_outline_mask.fill(0)
	_region_map.fill(-1)
	if _outline_image == null:
		_region_map.fill(0)
		return

	var raw: PackedByteArray = _outline_image.get_data()
	var total: int = CANVAS_W * CANVAS_H
	for i in range(total):
		var a: int = raw[i * 4 + 3]
		if a >= 115:
			_outline_mask[i] = 1

	# Fast iterative scanline flood-fill to assign unique region IDs
	var next_region: int = 0
	var stack := PackedInt32Array()
	for start_y in range(CANVAS_H):
		var row_off: int = start_y * CANVAS_W
		for start_x in range(CANVAS_W):
			var idx: int = row_off + start_x
			if _outline_mask[idx] == 1 or _region_map[idx] != -1:
				continue
			stack.clear()
			stack.append(idx)
			while stack.size() > 0:
				var cur: int = stack[stack.size() - 1]
				stack.resize(stack.size() - 1)
				var cy: int = cur / CANVAS_W
				var cx: int = cur - cy * CANVAS_W
				var r_off: int = cy * CANVAS_W

				# Scan left to start of span
				var lx: int = cx
				while lx > 0 and _outline_mask[r_off + lx - 1] == 0 and _region_map[r_off + lx - 1] == -1:
					lx -= 1

				# Scan right filling span and queuing above/below spans
				var rx: int = lx
				var span_above: bool = false
				var span_below: bool = false
				while rx < CANVAS_W and _outline_mask[r_off + rx] == 0 and _region_map[r_off + rx] == -1:
					_region_map[r_off + rx] = next_region
					if cy > 0:
						var up_idx: int = (cy - 1) * CANVAS_W + rx
						var up_open: bool = (_outline_mask[up_idx] == 0 and _region_map[up_idx] == -1)
						if not span_above and up_open:
							stack.append(up_idx)
							span_above = true
						elif span_above and not up_open:
							span_above = false
					if cy < CANVAS_H - 1:
						var dn_idx: int = (cy + 1) * CANVAS_W + rx
						var dn_open: bool = (_outline_mask[dn_idx] == 0 and _region_map[dn_idx] == -1)
						if not span_below and dn_open:
							stack.append(dn_idx)
							span_below = true
						elif span_below and not dn_open:
							span_below = false
					rx += 1
			next_region += 1


# ---------------------------------------------------------------------------
# INPUT HANDLING (MULTI-TOUCH + PALM REJECTION + MOUSE)
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _is_palm_edge_touch(st.position):
				return
			if _active_strokes.size() >= MAX_TOUCHES:
				return
			_begin_pointer(st.index, st.position)
			accept_event()
		else:
			if _active_strokes.has(st.index):
				_end_pointer(st.index)
				accept_event()

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _active_strokes.has(sd.index):
			_drag_pointer(sd.index, sd.position)
			accept_event()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pointer(-99, mb.position)
				accept_event()
			else:
				if _active_strokes.has(-99):
					_end_pointer(-99)
					accept_event()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _active_strokes.has(-99):
			_drag_pointer(-99, mm.position)
			accept_event()


func _is_palm_edge_touch(local_pos: Vector2) -> bool:
	var vp_size := get_viewport_rect().size
	var global_pos := global_position + local_pos
	return (
		global_pos.x < EDGE_PALM_MARGIN
		or global_pos.x > vp_size.x - EDGE_PALM_MARGIN
		or global_pos.y < EDGE_PALM_MARGIN
		or global_pos.y > vp_size.y - EDGE_PALM_MARGIN
	)


func is_edge_palm_point(global_pos: Vector2, viewport_size: Vector2) -> bool:
	return (
		global_pos.x < EDGE_PALM_MARGIN
		or global_pos.x > viewport_size.x - EDGE_PALM_MARGIN
		or global_pos.y < EDGE_PALM_MARGIN
		or global_pos.y > viewport_size.y - EDGE_PALM_MARGIN
	)


func _local_to_canvas(local_pos: Vector2) -> Vector2:
	var sz := size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return Vector2.ZERO
	return Vector2(
		clampf(local_pos.x / sz.x * float(CANVAS_W), 0.0, float(CANVAS_W - 1)),
		clampf(local_pos.y / sz.y * float(CANVAS_H), 0.0, float(CANVAS_H - 1))
	)


func _begin_pointer(pointer_id: int, local_pos: Vector2) -> void:
	var cpos := _local_to_canvas(local_pos)
	if active_tool == Tool.BUCKET:
		_push_undo_snapshot()
		if flood_fill_at(int(cpos.x), int(cpos.y), active_color):
			_dirty_texture = true
			bucket_filled.emit()
			stroke_committed.emit()
			_schedule_autosave()
		return

	if _active_strokes.is_empty():
		_push_undo_snapshot()
		_stroke_snapshot_taken = true

	var region_id: int = -2  # -2 means unrestricted
	if stay_in_lines and has_outline and active_tool != Tool.ERASER:
		region_id = _find_nearest_region(int(cpos.x), int(cpos.y))

	_active_strokes[pointer_id] = {
		"last_pos": cpos,
		"region_id": region_id,
	}
	stamp_brush(cpos, region_id)
	_dirty_texture = true


func _drag_pointer(pointer_id: int, local_pos: Vector2) -> void:
	if not _active_strokes.has(pointer_id):
		return
	var st: Dictionary = _active_strokes[pointer_id]
	var prev_pos: Vector2 = st["last_pos"]
	var cur_pos: Vector2 = _local_to_canvas(local_pos)
	var region_id: int = st["region_id"]

	draw_stroke_segment(prev_pos, cur_pos, region_id)
	st["last_pos"] = cur_pos
	_dirty_texture = true


func _end_pointer(pointer_id: int) -> void:
	_active_strokes.erase(pointer_id)
	if _active_strokes.is_empty() and _stroke_snapshot_taken:
		_stroke_snapshot_taken = false
		stroke_committed.emit()
		_schedule_autosave()


func _find_nearest_region(px: int, py: int) -> int:
	px = clampi(px, 0, CANVAS_W - 1)
	py = clampi(py, 0, CANVAS_H - 1)
	var rid: int = _region_map[py * CANVAS_W + px]
	if rid >= 0:
		return rid
	# If toddler tapped directly on a black outline, pick nearest interior region within 10px
	for rad in range(1, 11):
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if absi(dx) != rad and absi(dy) != rad:
					continue
				var nx: int = px + dx
				var ny: int = py + dy
				if nx >= 0 and nx < CANVAS_W and ny >= 0 and ny < CANVAS_H:
					var candidate: int = _region_map[ny * CANVAS_W + nx]
					if candidate >= 0:
						return candidate
	return -1


# ---------------------------------------------------------------------------
# BRUSH ENGINE (CRAYON, MARKER, PAINTBRUSH, ERASER)
# ---------------------------------------------------------------------------

func draw_stroke_segment(from_pos: Vector2, to_pos: Vector2, region_id: int = -2) -> void:
	var dist: float = from_pos.distance_to(to_pos)
	var step: float = maxf(2.0, brush_radius * 0.28)
	var steps: int = maxi(1, int(ceilf(dist / step)))
	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		stamp_brush(from_pos.lerp(to_pos, t), region_id)


func stamp_brush(center: Vector2, region_id: int = -2) -> void:
	var cx: int = int(center.x)
	var cy: int = int(center.y)
	var r: float = brush_radius
	if active_tool == Tool.ERASER:
		r *= 1.25  # Extra forgiving toddler eraser!
	var r_int: int = int(ceilf(r))
	var min_x: int = maxi(0, cx - r_int)
	var max_x: int = mini(CANVAS_W - 1, cx + r_int)
	var min_y: int = maxi(0, cy - r_int)
	var max_y: int = mini(CANVAS_H - 1, cy + r_int)
	var r_sq: float = r * r
	var col: Color = active_color
	var restrict_region: bool = (region_id >= 0 and stay_in_lines and has_outline and active_tool != Tool.ERASER)

	for y in range(min_y, max_y + 1):
		var dy: float = float(y - cy)
		var dy_sq: float = dy * dy
		var row_off: int = y * CANVAS_W
		for x in range(min_x, max_x + 1):
			var dx: float = float(x - cx)
			var d_sq: float = dx * dx + dy_sq
			if d_sq > r_sq:
				continue
			if restrict_region and _region_map[row_off + x] != region_id:
				continue

			var norm_d: float = sqrt(d_sq) / maxf(1.0, r)
			match active_tool:
				Tool.ERASER:
					if norm_d < 0.88:
						_paint_image.set_pixel(x, y, Color(0, 0, 0, 0))
					else:
						var cur := _paint_image.get_pixel(x, y)
						cur.a *= clampf((norm_d - 0.88) / 0.12, 0.0, 1.0)
						_paint_image.set_pixel(x, y, cur)

				Tool.CRAYON:
					# Waxy paper-grain hash texture
					var h: int = ((x * 374761393) ^ (y * 668265263)) & 255
					var grain: float = float(h) / 255.0
					var edge_falloff: float = 1.0 - smoothstep(0.65, 1.0, norm_d)
					if grain > 0.22 + (1.0 - edge_falloff) * 0.65:
						var alpha: float = clampf(0.42 * edge_falloff * (0.65 + grain * 0.55), 0.0, 0.92)
						_blend_pixel(x, y, col, alpha)

				Tool.MARKER:
					# Bold, crisp, smooth marker
					var edge: float = 1.0 - smoothstep(0.84, 1.0, norm_d)
					_blend_pixel(x, y, col, edge * 0.92)

				Tool.PAINTBRUSH:
					# Soft feathered painterly brush with subtle bristle variation
					var soft: float = pow(1.0 - norm_d, 1.45)
					var bristle: float = 0.78 + 0.22 * sin(float(x + y) * 0.55)
					var alpha: float = clampf(soft * bristle * 0.62, 0.0, 0.85)
					_blend_pixel(x, y, col, alpha)


func _blend_pixel(x: int, y: int, src: Color, alpha: float) -> void:
	if alpha <= 0.005:
		return
	var dst := _paint_image.get_pixel(x, y)
	if alpha >= 0.99 or dst.a <= 0.01:
		_paint_image.set_pixel(x, y, Color(src.r, src.g, src.b, clampf(maxf(dst.a, alpha), 0.0, 1.0)))
		return
	var out_a: float = alpha + dst.a * (1.0 - alpha)
	if out_a <= 0.001:
		return
	var out_r: float = (src.r * alpha + dst.r * dst.a * (1.0 - alpha)) / out_a
	var out_g: float = (src.g * alpha + dst.g * dst.a * (1.0 - alpha)) / out_a
	var out_b: float = (src.b * alpha + dst.b * dst.a * (1.0 - alpha)) / out_a
	_paint_image.set_pixel(x, y, Color(out_r, out_g, out_b, out_a))


# ---------------------------------------------------------------------------
# PAINT BUCKET (SCANLINE FLOOD FILL + ANTI-HALO BLEED)
# ---------------------------------------------------------------------------

func flood_fill_at(start_x: int, start_y: int, fill_color: Color) -> bool:
	start_x = clampi(start_x, 0, CANVAS_W - 1)
	start_y = clampi(start_y, 0, CANVAS_H - 1)
	var start_idx: int = start_y * CANVAS_W + start_x

	# If tapped directly on a black outline, nudge to nearest fillable pixel within 8px
	if has_outline and _outline_mask[start_idx] == 1:
		var found := false
		for rad in range(1, 9):
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					var nx: int = start_x + dx
					var ny: int = start_y + dy
					if nx >= 0 and nx < CANVAS_W and ny >= 0 and ny < CANVAS_H:
						if _outline_mask[ny * CANVAS_W + nx] == 0:
							start_x = nx
							start_y = ny
							start_idx = ny * CANVAS_W + nx
							found = true
							break
				if found:
					break
			if found:
				break
		if not found:
			return false

	var target: Color = _paint_image.get_pixel(start_x, start_y)
	var fill_rgba := Color(fill_color.r, fill_color.g, fill_color.b, 1.0)
	if _colors_close(target, fill_rgba, 0.04):
		return false

	var data: PackedByteArray = _paint_image.get_data()
	var tr: int = int(target.r * 255.0)
	var tg: int = int(target.g * 255.0)
	var tb: int = int(target.b * 255.0)
	var ta: int = int(target.a * 255.0)

	var fr: int = int(fill_rgba.r * 255.0)
	var fg: int = int(fill_rgba.g * 255.0)
	var fb: int = int(fill_rgba.b * 255.0)
	var fa: int = 255

	var visited := PackedByteArray()
	visited.resize(CANVAS_W * CANVAS_H)
	visited.fill(0)

	var stack := PackedInt32Array()
	stack.append(start_idx)
	var filled_count: int = 0

	while stack.size() > 0:
		var cur: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		if visited[cur] == 1:
			continue
		var cy: int = cur / CANVAS_W
		var cx: int = cur - cy * CANVAS_W
		var r_off: int = cy * CANVAS_W

		var lx: int = cx
		while lx > 0 and _can_fill_pixel(r_off + lx - 1, visited, data, tr, tg, tb, ta):
			lx -= 1

		var rx: int = lx
		var span_up: bool = false
		var span_dn: bool = false
		while rx < CANVAS_W and _can_fill_pixel(r_off + rx, visited, data, tr, tg, tb, ta):
			var pidx: int = r_off + rx
			visited[pidx] = 1
			var boff: int = pidx * 4
			data[boff] = fr
			data[boff + 1] = fg
			data[boff + 2] = fb
			data[boff + 3] = fa
			filled_count += 1

			if cy > 0:
				var up_idx: int = (cy - 1) * CANVAS_W + rx
				var up_ok: bool = _can_fill_pixel(up_idx, visited, data, tr, tg, tb, ta)
				if not span_up and up_ok:
					stack.append(up_idx)
					span_up = true
				elif span_up and not up_ok:
					span_up = false
			if cy < CANVAS_H - 1:
				var dn_idx: int = (cy + 1) * CANVAS_W + rx
				var dn_ok: bool = _can_fill_pixel(dn_idx, visited, data, tr, tg, tb, ta)
				if not span_dn and dn_ok:
					stack.append(dn_idx)
					span_dn = true
				elif span_dn and not dn_ok:
					span_dn = false
			rx += 1

	# 1px under-outline bleed so anti-aliased black lines never show a white halo
	if has_outline and filled_count > 0:
		for y in range(1, CANVAS_H - 1):
			var r_off: int = y * CANVAS_W
			for x in range(1, CANVAS_W - 1):
				var pidx: int = r_off + x
				if _outline_mask[pidx] == 1:
					if (
						visited[pidx - 1] == 1
						or visited[pidx + 1] == 1
						or visited[pidx - CANVAS_W] == 1
						or visited[pidx + CANVAS_W] == 1
					):
						var boff: int = pidx * 4
						data[boff] = fr
						data[boff + 1] = fg
						data[boff + 2] = fb
						data[boff + 3] = fa

	_paint_image = Image.create_from_data(CANVAS_W, CANVAS_H, false, Image.FORMAT_RGBA8, data)
	return filled_count > 0


func _can_fill_pixel(
	idx: int,
	visited: PackedByteArray,
	data: PackedByteArray,
	tr: int,
	tg: int,
	tb: int,
	ta: int
) -> bool:
	if visited[idx] == 1:
		return false
	if has_outline and _outline_mask[idx] == 1:
		return false
	var boff: int = idx * 4
	var da: int = absi(data[boff + 3] - ta)
	if da > 36:
		return false
	if ta < 20 and data[boff + 3] < 20:
		return true
	return (
		absi(data[boff] - tr) <= 28
		and absi(data[boff + 1] - tg) <= 28
		and absi(data[boff + 2] - tb) <= 28
	)


func _colors_close(a: Color, b: Color, tol: float) -> bool:
	return (
		absf(a.r - b.r) <= tol
		and absf(a.g - b.g) <= tol
		and absf(a.b - b.b) <= tol
		and absf(a.a - b.a) <= tol
	)


# ---------------------------------------------------------------------------
# UNDO / REDO / CLEAR
# ---------------------------------------------------------------------------

func _push_initial_history() -> void:
	_undo_stack.clear()
	_redo_stack.clear()
	history_changed.emit(false, false)


func _push_undo_snapshot() -> void:
	var png_buf: PackedByteArray = _paint_image.save_png_to_buffer()
	_undo_stack.append(png_buf)
	if _undo_stack.size() > MAX_UNDO_STEPS:
		_undo_stack.pop_front()
	_redo_stack.clear()
	history_changed.emit(can_undo(), can_redo())


func can_undo() -> bool:
	return not _undo_stack.is_empty()


func can_redo() -> bool:
	return not _redo_stack.is_empty()


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_redo_stack.append(_paint_image.save_png_to_buffer())
	var prev_buf: PackedByteArray = _undo_stack.pop_back()
	_restore_from_buffer(prev_buf)
	history_changed.emit(can_undo(), can_redo())
	_schedule_autosave()
	return true


func redo() -> bool:
	if _redo_stack.is_empty():
		return false
	_undo_stack.append(_paint_image.save_png_to_buffer())
	var next_buf: PackedByteArray = _redo_stack.pop_back()
	_restore_from_buffer(next_buf)
	history_changed.emit(can_undo(), can_redo())
	_schedule_autosave()
	return true


func clear_canvas() -> void:
	# Undoable clear! Accidental toddler taps are 100% recoverable.
	_push_undo_snapshot()
	_paint_image.fill(Color(0, 0, 0, 0))
	_paint_tex.update(_paint_image)
	stroke_committed.emit()
	_schedule_autosave()


func _restore_from_buffer(buf: PackedByteArray) -> void:
	var restored := Image.new()
	if restored.load_png_from_buffer(buf) == OK:
		if restored.get_format() != Image.FORMAT_RGBA8:
			restored.convert(Image.FORMAT_RGBA8)
		_paint_image = restored
		_paint_tex.update(_paint_image)


# ---------------------------------------------------------------------------
# AUTO-SAVE & PARENT GALLERY EXPORT
# ---------------------------------------------------------------------------

func _schedule_autosave() -> void:
	_autosave_pending = true
	_autosave_timer = 0.8


func save_autosave() -> void:
	if _paint_image != null:
		_paint_image.save_png(AUTOSAVE_PATH)


func load_autosave() -> bool:
	if not FileAccess.file_exists(AUTOSAVE_PATH):
		return false
	var img := Image.new()
	if img.load(AUTOSAVE_PATH) == OK:
		if img.get_width() != CANVAS_W or img.get_height() != CANVAS_H:
			img.resize(CANVAS_W, CANVAS_H, Image.INTERPOLATE_BILINEAR)
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		_paint_image = img
		_paint_tex.update(_paint_image)
		return true
	return false


func build_composite_image() -> Image:
	var out := Image.create(CANVAS_W, CANVAS_H, false, Image.FORMAT_RGBA8)
	out.fill(ThemePalette.PAPER_CREAM)
	out.blend_rect(_paint_image, Rect2i(0, 0, CANVAS_W, CANVAS_H), Vector2i.ZERO)
	if has_outline and _outline_image != null:
		out.blend_rect(_outline_image, Rect2i(0, 0, CANVAS_W, CANVAS_H), Vector2i.ZERO)
	return out


func export_to_gallery() -> String:
	var composite := build_composite_image()
	var dt := Time.get_datetime_dict_from_system()
	var filename := "storybook_%04d%02d%02d_%02d%02d%02d.png" % [
		dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"], dt["second"]
	]
	var export_dir: String = ""
	if OS.get_name() == "Android":
		var pic_dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if not pic_dir.is_empty():
			export_dir = pic_dir.path_join("StorybookColoring")
	if export_dir.is_empty():
		export_dir = ProjectSettings.globalize_path("user://exports")

	DirAccess.make_dir_recursive_absolute(export_dir)
	var full_path := export_dir.path_join(filename)
	var err := composite.save_png(full_path)
	if err == OK:
		return full_path
	# Fallback to user:// if external pictures directory is unavailable
	var fallback_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(fallback_dir)
	var fallback_path := fallback_dir.path_join(filename)
	if composite.save_png(fallback_path) == OK:
		return fallback_path
	return ""


# Helpers for automated verification tests
func get_paint_pixel(x: int, y: int) -> Color:
	return _paint_image.get_pixel(x, y)


func get_outline_pixel(x: int, y: int) -> Color:
	if _outline_image == null:
		return Color(0, 0, 0, 0)
	return _outline_image.get_pixel(x, y)


func get_region_id_at(x: int, y: int) -> int:
	return _region_map[clampi(y, 0, CANVAS_H - 1) * CANVAS_W + clampi(x, 0, CANVAS_W - 1)]

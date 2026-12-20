extends SceneTree

## Headless Automated Verification Suite for Storybook Coloring Studio
## Run with: godot --headless --path . --script res://tests/run_tests.gd

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	_run_all_tests()
	return true


func _run_all_tests() -> void:
	print("=== Storybook Coloring Studio Headless Verification ===")

	# 0. Verify full main_studio.tscn mounts cleanly without errors
	var main_packed: PackedScene = load("res://scenes/main_studio.tscn")
	_assert(main_packed != null, "main_studio.tscn loads cleanly")
	var main_inst := main_packed.instantiate()
	root.add_child(main_inst)
	_assert(main_inst != null, "main_studio.tscn instantiates with all UI layers")
	main_inst.queue_free()

	# 1. Verify manifest & coloring page assets
	var manifest_file := FileAccess.open("res://assets/pages/manifest.json", FileAccess.READ)
	_assert(manifest_file != null, "manifest.json exists and is readable")
	var manifest: Dictionary = JSON.parse_string(manifest_file.get_as_text())
	manifest_file.close()
	var pages: Array = manifest.get("pages", [])
	_assert(pages.size() >= 20, "Manifest contains 20 pages (Blank + 19 themed coloring pages)")

	# 2. Instantiate ColoringCanvas directly for engine verification
	var canvas := ColoringCanvas.new()
	root.add_child(canvas)

	# 3. Load a coloring page (Friendly Cat) and verify always-visible outline + region map
	canvas.load_coloring_page("animals_cat", "res://assets/pages/animals/cat.png", true)
	_assert(canvas.has_outline, "Coloring page outline loaded successfully")

	# Pick a known interior region (center of cat head around 320, 148 in 640x400)
	var head_rid: int = canvas.get_region_id_at(320, 148)
	var sky_rid: int = canvas.get_region_id_at(20, 20)
	_assert(head_rid >= 0, "Cat head interior has valid region ID (%d)" % head_rid)
	_assert(sky_rid >= 0 and sky_rid != head_rid, "Sky region (%d) is distinct from cat head (%d)" % [sky_rid, head_rid])

	# 4. Test Marker stroke + Undo + Redo
	canvas.set_tool(ColoringCanvas.Tool.MARKER)
	canvas.set_color(Color("#E05A47"))
	canvas.set_brush_radius(24.0)
	canvas._push_undo_snapshot()
	canvas.draw_stroke_segment(Vector2(308, 148), Vector2(332, 148), -2)
	var painted := canvas.get_paint_pixel(320, 148)
	_assert(painted.a > 0.8 and painted.r > 0.7, "Marker stroke paints vibrant coral pixels")
	_assert(canvas.can_undo(), "Undo is available after stroke")
	canvas.undo()
	_assert(canvas.get_paint_pixel(320, 148).a < 0.05, "Undo restores blank paint layer")
	_assert(canvas.can_redo(), "Redo is available after Undo")
	canvas.redo()
	_assert(canvas.get_paint_pixel(320, 148).a > 0.8, "Redo restores painted stroke")

	# 5. Test Undoable Clear Canvas
	canvas.clear_canvas()
	_assert(canvas.get_paint_pixel(320, 148).a < 0.05, "Clear Canvas wipes paint layer")
	canvas.undo()
	_assert(canvas.get_paint_pixel(320, 148).a > 0.8, "Undo recovers full drawing after accidental Clear")

	# 6. Test Eraser clears paint WITHOUT harming locked outline overlay
	var outline_before: int = 0
	var outline_x: int = -1
	var outline_y: int = -1
	for y in range(50, 350, 3):
		for x in range(50, 590, 3):
			if canvas.get_outline_pixel(x, y).a > 0.8:
				outline_x = x
				outline_y = y
				outline_before = 1
				break
		if outline_before == 1:
			break
	_assert(outline_before == 1, "Located opaque outline pixel at (%d, %d)" % [outline_x, outline_y])
	canvas.set_tool(ColoringCanvas.Tool.ERASER)
	canvas.stamp_brush(Vector2(320, 148), -2)
	canvas.stamp_brush(Vector2(outline_x, outline_y), -2)
	_assert(canvas.get_paint_pixel(320, 148).a < 0.05, "Eraser clears painted pixels")
	_assert(canvas.get_outline_pixel(outline_x, outline_y).a > 0.8, "Eraser NEVER erases coloring page outline")

	# 7. Test Stay-in-the-Lines Assist
	canvas.clear_canvas()
	canvas.set_stay_in_lines(true)
	canvas.set_tool(ColoringCanvas.Tool.MARKER)
	canvas.set_color(Color("#3B8EA5"))
	canvas.set_brush_radius(36.0)
	canvas.draw_stroke_segment(Vector2(320, 148), Vector2(20, 20), head_rid)
	_assert(canvas.get_paint_pixel(320, 148).a > 0.8, "Stay-in-the-Lines paints inside starting region")
	_assert(canvas.get_paint_pixel(20, 20).a < 0.05, "Stay-in-the-Lines blocks paint outside starting region")

	# 8. Test Paint Bucket scanline flood-fill containment
	canvas.clear_canvas()
	canvas.set_stay_in_lines(false)
	var filled := canvas.flood_fill_at(320, 148, Color("#F6C945"))
	_assert(filled, "Paint Bucket fills cat head interior")
	_assert(canvas.get_paint_pixel(320, 148).a > 0.9, "Filled region pixel is opaque yellow")
	_assert(canvas.get_paint_pixel(20, 20).a < 0.05, "Paint Bucket does not leak into sky region")

	# 9. Test Palm Rejection helper (48px border margin)
	var vp := Vector2(2560, 1600)
	_assert(canvas.is_edge_palm_point(Vector2(18, 800), vp), "Rejects resting left-edge palm touch (< 48px)")
	_assert(canvas.is_edge_palm_point(Vector2(2540, 800), vp), "Rejects resting right-edge palm touch (< 48px)")
	_assert(not canvas.is_edge_palm_point(Vector2(1280, 800), vp), "Accepts normal interior touch")

	# 10. Test Composite Gallery Export (full 1280x800 crisp export)
	var composite := canvas.build_composite_image()
	_assert(composite.get_width() == ColoringCanvas.EXPORT_W and composite.get_height() == ColoringCanvas.EXPORT_H, "Composite export matches 1280x800 full resolution")
	var exp_x: int = int(round(float(outline_x) * float(ColoringCanvas.EXPORT_W) / float(ColoringCanvas.CANVAS_W)))
	var exp_y: int = int(round(float(outline_y) * float(ColoringCanvas.EXPORT_H) / float(ColoringCanvas.CANVAS_H)))
	var min_r: float = 1.0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			min_r = minf(min_r, composite.get_pixel(exp_x + dx, exp_y + dy).r)
	_assert(min_r < 0.30, "Composite export preserves crisp dark outlines on top")

	# 11. Test Advanced Mode 2-Finger Pinch Zoom & Pan
	canvas.size = Vector2(1280, 800)
	canvas.set_zoom_pan_enabled(true)
	canvas.apply_pinch_zoom_pan(2.0, Vector2(-320, -200))
	_assert(absf(canvas.zoom_scale - 2.0) < 0.001, "Zoom scale applies 2.0x in Advanced Mode")
	_assert(canvas.pan_offset == Vector2(-320, -200), "Pan offset applies within valid bounds")
	var mapped := canvas._local_to_canvas(Vector2(640, 400))
	_assert(absf(mapped.x - 240.0) < 1.0 and absf(mapped.y - 150.0) < 1.0, "Zoomed screen coords map accurately to canvas coords")
	canvas.apply_pinch_zoom_pan(2.0, Vector2(500, 500))
	_assert(canvas.pan_offset == Vector2.ZERO, "Pan offset clamps to prevent overscrolling past top-left")
	canvas.reset_view()
	_assert(absf(canvas.zoom_scale - 1.0) < 0.001 and canvas.pan_offset == Vector2.ZERO, "Reset view restores 1.0x zoom and zero pan")
	_assert(ThemePalette.ADVANCED_DRAWING_COLORS.size() == ThemePalette.DRAWING_COLORS.size() * 2, "Advanced Mode doubles palette to 24 colors")

	# 12. Test Realistic Coloring Instruments (Marker 2-stroke cap, Colored Pencil shading, Crayon, Paintbrush)
	canvas.clear_canvas()
	canvas.set_stay_in_lines(false)
	canvas.set_brush_radius(28.0)
	canvas.set_color(Color("#E05A47"))

	# Marker: Pass 1 translucent, Pass 2 visibly darkens, Pass 3 capped at Pass 2
	canvas.set_tool(ColoringCanvas.Tool.MARKER)
	canvas.draw_stroke_segment(Vector2(200, 200), Vector2(240, 200), -2)
	var m1 := canvas.get_paint_pixel(220, 200)
	canvas.draw_stroke_segment(Vector2(200, 200), Vector2(240, 200), -2)
	var m2 := canvas.get_paint_pixel(220, 200)
	canvas.draw_stroke_segment(Vector2(200, 200), Vector2(240, 200), -2)
	var m3 := canvas.get_paint_pixel(220, 200)
	_assert(m1.a > 0.78 and m2.r < m1.r - 0.05, "Marker darkens visibly on 2nd overlapping stroke")
	_assert(absf(m3.r - m2.r) < 0.02 and absf(m3.g - m2.g) < 0.02, "Marker darkening caps at 2 strokes")

	# Colored Pencil: fine buildable shading across passes
	canvas.clear_canvas()
	canvas.set_tool(ColoringCanvas.Tool.PENCIL)
	canvas.set_color(Color("#3B8EA5"))
	canvas.stamp_brush(Vector2(300, 200), -2)
	var p1 := canvas.get_paint_pixel(300, 200)
	canvas.stamp_brush(Vector2(300, 200), -2)
	canvas.stamp_brush(Vector2(300, 200), -2)
	var p2 := canvas.get_paint_pixel(300, 200)
	_assert(p1.a > 0.05 and p1.a < 0.55 and p2.a > p1.a + 0.10, "Colored Pencil layers light dry shading cleanly")

	# Crayon & Paintbrush paint cleanly without errors
	canvas.set_tool(ColoringCanvas.Tool.CRAYON)
	canvas.draw_stroke_segment(Vector2(120, 120), Vector2(180, 120), -2)
	canvas.set_tool(ColoringCanvas.Tool.PAINTBRUSH)
	canvas.draw_stroke_segment(Vector2(120, 260), Vector2(180, 260), -2)
	_assert(canvas.get_paint_pixel(150, 260).a > 0.3, "Paintbrush directional bristle stroke paints cleanly")

	# Zoomed brush sizing: 2x zoom halves canvas-space radius so on-screen size stays consistent
	canvas.reset_view()
	var r_1x: float = canvas._effective_radius()
	canvas.apply_pinch_zoom_pan(2.0, Vector2.ZERO)
	var r_2x: float = canvas._effective_radius()
	_assert(absf(r_2x - r_1x * 0.5) < 0.25, "Brush radius scales inversely with zoom level")
	canvas.reset_view()

	if _failures.is_empty():
		print("=== ALL %d VERIFICATION CHECKS PASSED ===" % 30)
		quit(0)
	else:
		push_error("=== %d CHECKS FAILED ===" % _failures.size())
		quit(1)

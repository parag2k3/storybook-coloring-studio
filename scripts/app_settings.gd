extends Node

## Persisted App Settings & State (Autoload: AppSettings)
## Stores parent-configurable preferences and active coloring page ID.

signal settings_changed

const SETTINGS_PATH := "user://settings.json"

var size_selector_mode: String = "discrete"  # "discrete" (3 sizes) or "slider"
var stay_in_lines: bool = false
var sound_enabled: bool = true
var zoom_pan_enabled: bool = false
var extra_tools_enabled: bool = false
var extra_colors_enabled: bool = false
var active_page_id: String = "blank"


func _ready() -> void:
	load_settings()


func is_sound_enabled() -> bool:
	return sound_enabled


func set_size_selector_mode(mode: String) -> void:
	if mode != "discrete" and mode != "slider":
		return
	if size_selector_mode != mode:
		size_selector_mode = mode
		save_settings()
		settings_changed.emit()


func set_stay_in_lines(enabled: bool) -> void:
	if stay_in_lines != enabled:
		stay_in_lines = enabled
		save_settings()
		settings_changed.emit()


func set_sound_enabled(enabled: bool) -> void:
	if sound_enabled != enabled:
		sound_enabled = enabled
		save_settings()
		settings_changed.emit()


func set_zoom_pan_enabled(enabled: bool) -> void:
	if zoom_pan_enabled != enabled:
		zoom_pan_enabled = enabled
		save_settings()
		settings_changed.emit()


func set_extra_tools_enabled(enabled: bool) -> void:
	if extra_tools_enabled != enabled:
		extra_tools_enabled = enabled
		save_settings()
		settings_changed.emit()


func set_extra_colors_enabled(enabled: bool) -> void:
	if extra_colors_enabled != enabled:
		extra_colors_enabled = enabled
		save_settings()
		settings_changed.emit()


func set_active_page_id(page_id: String) -> void:
	if active_page_id != page_id:
		active_page_id = page_id
		save_settings()


func save_settings() -> void:
	var payload := {
		"size_selector_mode": size_selector_mode,
		"stay_in_lines": stay_in_lines,
		"sound_enabled": sound_enabled,
		"zoom_pan_enabled": zoom_pan_enabled,
		"extra_tools_enabled": extra_tools_enabled,
		"extra_colors_enabled": extra_colors_enabled,
		"active_page_id": active_page_id,
	}
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d: Dictionary = parsed
		var mode_val: String = str(d.get("size_selector_mode", "discrete"))
		if mode_val == "discrete" or mode_val == "slider":
			size_selector_mode = mode_val
		stay_in_lines = bool(d.get("stay_in_lines", false))
		sound_enabled = bool(d.get("sound_enabled", true))
		zoom_pan_enabled = bool(d.get("zoom_pan_enabled", false))
		extra_tools_enabled = bool(d.get("extra_tools_enabled", false))
		extra_colors_enabled = bool(d.get("extra_colors_enabled", false))
		active_page_id = str(d.get("active_page_id", "blank"))

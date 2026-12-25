extends SceneTree


const BUNDLED_NAMES: Array[String] = ["駒影", "Yuji Syuku", "新ペタショック定跡", "godot-cpp", "Emscripten", "musl", "LLVM libc++", "LLVM libc++abi", "LLVM compiler-rt"]
const UPSTREAM_SHA256 = {
	"res://assets/fonts/OFL.txt": "1320a4a57635dec4d75965ae85657d06eb0d1531123e8e7df9fe4c1812e0fd86",
	"res://assets/licenses/godot-cpp.txt": "26a5b210d90760156ce886267ce9df235787dcc6cebfd7ecd95ef5b6fdcc95bf",
	"res://assets/licenses/emscripten.txt": "620a78084fc7ca97c0b5dea9abf891f3ffcadfdbf305276f099c9c4e12fc1d86",
	"res://assets/licenses/musl.txt": "f9bc4423732350eb0b3f7ed7e91d530298476f8fec0c6c427a1c04ade22655af",
	"res://assets/licenses/libcxx.txt": "539dd7aed86e8a4f12cbdd0e6c50c189c7d74847e4fecc64ce2c6ee3a01da38b",
	"res://assets/licenses/libcxxabi.txt": "e2b35be49f7284a45b7baca8fc7b3ab7440e7902392b2528a457816b5bb2a15c",
	"res://assets/licenses/compiler-rt.txt": "1a8f1058753f1ba890de984e48f0242a3a5c29a6a8f2ed9fd813f36985387e8d",
}
const LONGEST_NAME = "Bullet Continuous Collision Detection and Physics Library"


var _failures := 0


func _initialize() -> void:
	_check_catalog()
	_check_component_notices()
	_check_bundled_notices()
	await _check_panel()
	await _check_panel_long_notice()
	await _check_panel_fit()
	await _check_panel_resize()
	await _check_panel_keys()
	await _check_panel_touch()
	await _check_panel_motion()

	print("== license_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for section in LicenseCatalog.sections():
		for entry: Dictionary in section.entries:
			entries.append_array(entry.get("entries", [entry]))
	return entries


func _components() -> Array:
	return LicenseCatalog.sections().back().entries[0].entries


func _entry(entry_name: String) -> Dictionary:
	return _entries().filter(func(e: Dictionary) -> bool: return e.name == entry_name)[0]


func _check_catalog() -> void:
	var sections := LicenseCatalog.sections()
	_expect("license catalog: groups entries into the app, materials, software and others", sections.map(func(s: Dictionary) -> String: return s.title) == ["本アプリ", "フォント・定跡", "使用ソフトウェア", "その他"])
	_expect("license catalog: starts the software section with Godot Engine", sections[2].entries[0].name == "Godot Engine")
	_expect("license catalog: keeps the engine components behind one entry", sections[3].entries.size() == 1 and sections[3].entries[0].name == "Godot Engineのサードパーティーライセンス" and _components().size() == Engine.get_copyright_info().size() - 1)

	var entries := _entries()
	var names := entries.map(func(e: Dictionary) -> String: return e.name)
	var expected: Array = BUNDLED_NAMES.duplicate()
	for info: Dictionary in Engine.get_copyright_info():
		expected.append(info.name)
	names.sort()
	expected.sort()
	_expect("license catalog: lists every engine component and bundled notice exactly once", names == expected)
	_expect("license catalog: gives every entry a license name and a text", entries.all(func(e: Dictionary) -> bool: return not e.license.is_empty() and LicenseCatalog.text_of(e).length() > 200))


func _check_component_notices() -> void:
	var texts := Engine.get_license_info()
	var unresolved: Array[String] = []
	var unpaired: Array[String] = []
	for info: Dictionary in Engine.get_copyright_info():
		var text := LicenseCatalog.text_of(_entry(info.name))
		for part: Dictionary in info.parts:
			for id in LicenseCatalog.license_ids(part.license):
				if not texts.has(id):
					unresolved.append(id)
			var lines := Array(part.copyright).map(func(line: String) -> String: return "Copyright (c) " + line)
			lines.append("License: " + part.license.replace("Expat", "MIT"))
			if not text.contains("\n".join(lines)):
				unpaired.append(info.name)
	_expect("license catalog: resolves every license ID the engine reports", unresolved.is_empty())
	_expect("license catalog: pairs each part's copyright with its license", unpaired.is_empty())

	_expect("license catalog: keeps alternatives and combinations as written", _entry("SPIRV-Cross").license == "Apache-2.0 or MIT" and _entry("Bullet Continuous Collision Detection and Physics Library").license == "MIT and Zlib")
	_expect("license catalog: shows license texts without mojibake", _entries().all(func(e: Dictionary) -> bool: return not LicenseCatalog.text_of(e).contains("Â")) and LicenseCatalog.text_of(_entry("The FreeType Project")).contains("copyright © <year> The FreeType"))
	_expect("license catalog: credits the projects whose licenses require it", LicenseCatalog.text_of(_entry("The FreeType Project")).begins_with("This software is based in part on the work of the FreeType Team.\n\nCopyright (c) ") and LicenseCatalog.text_of(_entry("libjpeg-turbo")).begins_with("This software is based in part on the work of the Independent JPEG Group.\n\nCopyright (c) "))
	var glad := LicenseCatalog.text_of(_entry("glad"))
	_expect("license catalog: includes each referenced license text once", glad.count(texts["CC0-1.0"]) == 1 and glad.count(texts["Apache-2.0"]) == 1)
	var bullet := LicenseCatalog.text_of(_entry("Bullet Continuous Collision Detection and Physics Library"))
	_expect("license catalog: does not repeat a license text shared by several parts", bullet.count(texts["Expat"]) == 1 and bullet.count(texts["Zlib"]) == 1)


func _check_bundled_notices() -> void:
	var config := ConfigFile.new()
	config.load("res://export_presets.cfg")
	var patterns: PackedStringArray = config.get_value("preset.0", "include_filter", "").split(",")
	var bundled := LicenseCatalog.bundled()
	_expect("license catalog: bundles nine notices", bundled.map(func(e: Dictionary) -> String: return e.name) == Array(BUNDLED_NAMES))
	_expect("license catalog: names licenses in the engine's style", bundled.map(func(e: Dictionary) -> String: return e.license) == ["GPL-3.0", "OFL-1.1", "MIT", "MIT", "MIT or NCSA", "MIT", "Apache-2.0 with LLVM-exception", "Apache-2.0 with LLVM-exception", "Apache-2.0 with LLVM-exception"])
	_expect("license catalog: shows the whole bundled file", bundled.all(func(e: Dictionary) -> bool: return LicenseCatalog.text_of(e) == FileAccess.get_file_as_string(e.path)))
	_expect("license catalog: exports every bundled notice", bundled.all(func(e: Dictionary) -> bool: return Array(patterns).any(func(pattern: String) -> bool: return e.path.trim_prefix("res://").match(pattern))))

	var app := LicenseCatalog.text_of(_entry("駒影"))
	_expect("license catalog: shows the app's copyright, source and the repository's license", app.contains("\nCopyright (c) 2026 oruponu\nhttps://github.com/oruponu/komakage\n") and app.ends_with(FileAccess.get_file_as_string("res://LICENSE")))

	var paths := bundled.map(func(e: Dictionary) -> String: return e.path)
	_expect("license catalog: keeps the upstream notices unmodified", UPSTREAM_SHA256.keys().all(func(path: String) -> bool: return path in paths and FileAccess.get_sha256(path) == UPSTREAM_SHA256[path]))


func _add_panel(visible_size: Vector2) -> LicensePanel:
	var panel := LicensePanel.new()
	root.add_child(panel)
	panel.overlay.theme = WaTheme.create()
	panel.fit(visible_size)
	return panel


func _open(panel: LicensePanel) -> void:
	panel.open()
	panel._tween.custom_step(1.0)
	await _wait_frames(2)


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _is_shown(scroll: ScrollContainer, control: Control) -> bool:
	return scroll.get_global_rect().grow(0.5).encloses(control.get_global_rect())


func _shown_rows(panel: LicensePanel) -> Array[Button]:
	var is_component := panel.component_scroll.visible
	var scroll := panel.component_scroll if is_component else panel.list_scroll
	return (panel.component_rows if is_component else panel.rows).filter(func(row: Button) -> bool: return _is_shown(scroll, row))


func _shown_text(panel: LicensePanel) -> String:
	return "\n".join(panel.text_labels.map(func(label: Label) -> String: return label.text))


func _open_components(panel: LicensePanel) -> void:
	panel.rows.back().pressed.emit()
	await _wait_frames(2)


func _press_escape() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	root.push_input(event)


func _check_panel() -> void:
	var components := _components()
	var panel := _add_panel(Vector2(720, 1280))
	_expect("license panel: builds no rows before it is first opened", panel.rows.is_empty() and not panel.visible)
	await _open(panel)
	var names: Array[String] = []
	for section in LicenseCatalog.sections():
		for entry: Dictionary in section.entries:
			names.append(entry.name)
	_expect("license panel: lists the main entries first", panel.rows.map(func(row: Button) -> String: return row.text) == names and panel.component_rows.is_empty() and panel.title_label.text == "ライセンス" and panel.footer_button.text == "閉じる")
	panel.rows[1].pressed.emit()
	await _wait_frames(2)
	_expect("license panel: shows the notice of a main entry", panel.text_scroll.visible and not panel.list_scroll.visible and panel.title_label.text == names[1] and _shown_text(panel) == LicenseCatalog.text_of(_entry(names[1])) and panel.footer_button.text == "戻る")
	panel.footer_button.pressed.emit()
	_expect("license panel: returns from a main entry to the main list", panel.is_open and panel.list_scroll.visible and not panel.text_scroll.visible and panel.title_label.text == "ライセンス" and panel.footer_button.text == "閉じる")

	await _open_components(panel)
	_expect("license panel: opens the engine components as a second list", panel.component_scroll.visible and not panel.list_scroll.visible and panel.component_rows.map(func(row: Button) -> String: return row.text) == components.map(func(e: Dictionary) -> String: return e.name) and panel.title_label.text == "サードパーティーライセンス" and panel.footer_button.text == "戻る")
	panel.component_scroll.scroll_vertical = 900
	await _wait_frames(2)
	panel.component_rows[20].pressed.emit()
	await _wait_frames(2)
	_expect("license panel: shows the notice of a component", panel.text_scroll.visible and not panel.component_scroll.visible and panel.title_label.text == components[20].name and _shown_text(panel) == LicenseCatalog.text_of(components[20]) and panel.footer_button.text == "戻る")
	panel.text_scroll.scroll_vertical = 100000
	await _wait_frames(2)
	_expect("license panel: scrolls a long notice", panel.text_scroll.scroll_vertical > 0)
	panel.footer_button.pressed.emit()
	await _wait_frames(2)
	_expect("license panel: returns to the same place in the components", panel.component_scroll.visible and not panel.text_scroll.visible and panel.component_scroll.scroll_vertical == 900 and panel.title_label.text == "サードパーティーライセンス" and panel.footer_button.text == "戻る")
	panel.component_rows[21].pressed.emit()
	await _wait_frames(2)
	_expect("license panel: opens a notice at the top", panel.text_scroll.scroll_vertical == 0)

	_press_escape()
	_expect("license panel: Escape returns from a notice to the components", panel.is_open and panel.component_scroll.visible)
	_press_escape()
	_expect("license panel: Escape returns from the components to the main list", panel.is_open and panel.list_scroll.visible and not panel.component_scroll.visible and panel.footer_button.text == "閉じる")
	await _open_components(panel)
	_expect("license panel: reopens the components at the top", panel.component_scroll.scroll_vertical == 0 and panel.component_rows.size() == components.size())
	_press_escape()
	_press_escape()
	_expect("license panel: Escape closes the main list", not panel.is_open)
	panel._tween.custom_step(1.0)

	await _open(panel)
	await _open_components(panel)
	panel.component_rows[3].pressed.emit()
	panel.close()
	panel._tween.custom_step(1.0)
	await _open(panel)
	_expect("license panel: reopens on the main list after closing from a notice", panel.list_scroll.visible and panel.list_scroll.scroll_vertical == 0 and not panel.component_scroll.visible and not panel.text_scroll.visible and panel.rows.size() == names.size() and panel.title_label.text == "ライセンス" and panel.footer_button.text == "閉じる")
	_press_escape()
	_expect("license panel: forgets the way back when closed", not panel.is_open)
	panel.queue_free()
	await process_frame


func _check_panel_long_notice() -> void:
	var panel := _add_panel(Vector2(720, 1280))
	await _open(panel)
	panel.rows[0].pressed.emit()
	await _wait_frames(3)
	var text := LicenseCatalog.text_of(_entry("駒影"))
	# Every label that touches the screen is drawn whole each frame.
	var view := panel.text_scroll.get_global_rect()
	var drawn := 0
	for label in panel.text_labels:
		if view.intersects(label.get_global_rect()):
			drawn += label.text.length()
	_expect("license panel: draws only the part of a long notice near the screen", _shown_text(panel) == text and drawn > 0 and drawn < 5000)

	var whole := Label.new()
	whole.text = text
	whole.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	whole.add_theme_font_size_override("font_size", 18)
	whole.size.x = panel.text_labels[0].size.x - panel.text_labels[0].get_theme_stylebox("normal").get_minimum_size().x
	panel.overlay.add_child(whole)
	await _wait_frames(2)
	_expect("license panel: lays out a split notice like a single text", absf(whole.get_minimum_size().y - (panel.text_labels.back().get_global_rect().end.y - panel.text_labels[0].global_position.y)) < 1.0)

	panel.go_back()
	panel.rows[1].pressed.emit()
	await _wait_frames(2)
	_expect("license panel: replaces the previous notice", _shown_text(panel) == LicenseCatalog.text_of(_entry("Yuji Syuku")))
	panel.queue_free()
	await process_frame


func _check_panel_fit() -> void:
	var panel := _add_panel(Vector2(1600, 900))
	await _open(panel)
	var longest := _components().find(_entry(LONGEST_NAME))
	for size in [Vector2(1600, 900), Vector2(2100, 900), Vector2(720, 1280), Vector2(720, 1558), Vector2(756, 1280)]:
		panel.fit(size)
		await _wait_frames(3)
		_expect("%s: the license list fits on screen" % size, _is_laid_out(panel, panel.list_scroll, size) and _hold_labels(panel.rows))
		_expect("%s: the engine components' row fits on one line" % size, panel.rows.back().size.y == 64.0)
		await _open_components(panel)
		await _wait_frames(3)
		_expect("%s: the engine components fit on screen" % size, _is_laid_out(panel, panel.component_scroll, size) and _hold_labels(panel.component_rows) and panel.title_label.get_line_count() == 1)
		panel.component_rows[longest].pressed.emit()
		await _wait_frames(3)
		_expect("%s: the notice with the longest name fits on screen" % size, _is_laid_out(panel, panel.text_scroll, size) and panel.text_labels.all(func(label: Label) -> bool: return label.size.x <= panel.text_scroll.size.x))
		panel.go_back()
		panel.go_back()

	panel.fit(Vector2(720, 1558))
	panel.rows[2].pressed.emit()
	await _wait_frames(3)
	var text_end := 0.0
	for label in panel.text_labels:
		for i in label.text.length():
			text_end = maxf(text_end, label.global_position.x + label.get_character_bounds(i).end.x)
	var gap := panel.text_scroll.get_v_scroll_bar().global_position.x - text_end
	_expect("license panel: keeps the notice clear of the scroll bar", text_end > 0.0 and gap >= 8.0)
	_expect("license panel: row rules cover a pixel at half scale", [panel.rows[0], panel.rows.back()].all(func(row: Button) -> bool: return [&"normal", &"hover", &"pressed"].all(func(state: StringName) -> bool: return (row.get_theme_stylebox(state) as StyleBoxFlat).border_width_bottom * 0.5 >= 1.0)))
	panel.queue_free()
	await process_frame


func _hold_labels(rows: Array[Button]) -> bool:
	return rows.all(func(row: Button) -> bool: return row.size.y >= 64.0 and row.get_global_rect().encloses((row.get_child(0) as Control).get_global_rect()))


func _is_laid_out(license_panel: LicensePanel, scroll: ScrollContainer, size: Vector2) -> bool:
	var frame := license_panel.panel.get_global_rect()
	var title := license_panel.title_label.get_global_rect()
	var body := scroll.get_global_rect()
	var footer := license_panel.footer_button.get_global_rect()
	return Rect2(Vector2.ZERO, size).encloses(frame) \
			and frame.encloses(title) and frame.encloses(body) and frame.encloses(footer) \
			and title.end.y <= body.position.y and body.end.y <= footer.position.y and body.size.y >= 400.0


func _check_panel_resize() -> void:
	var components := _components()
	var panel := _add_panel(Vector2(720, 1280))
	panel.open()
	panel.rows.back().pressed.emit()
	panel.component_rows[components.find(_entry(LONGEST_NAME))].pressed.emit()
	panel.fit(Vector2(1600, 900))
	await _wait_frames(3)
	_expect("license panel: is not stretched by a title set before the first layout", panel.panel.size == Vector2(860, 820))
	panel.go_back()
	panel.go_back()
	panel.fit(Vector2(720, 1280))
	await _wait_frames(3)
	await _open_components(panel)
	panel.component_scroll.scroll_vertical = 900
	await _wait_frames(2)
	panel.component_rows[20].pressed.emit()
	panel.fit(Vector2(720, 1558))
	await _wait_frames(3)
	_expect("license panel: keeps the open notice when the screen changes size", panel.text_scroll.visible and panel.title_label.text == components[20].name)
	panel.go_back()
	await _wait_frames(3)
	_expect("license panel: keeps the list position when the panel keeps its size", panel.component_scroll.scroll_vertical == 900)

	panel.fit(Vector2(1600, 1200))
	panel.component_scroll.scroll_vertical = 0
	await _wait_frames(3)
	var bottom_row: Button = _shown_rows(panel).back()
	await _check_return(panel, bottom_row, Vector2(1600, 900), "a shorter window")
	# Narrower rows wrap onto more lines, so a row moves up in landscape and down in portrait.
	panel.fit(Vector2(720, 1280))
	await _wait_frames(3)
	panel.component_scroll.scroll_vertical = int(panel.component_rows[80].position.y)
	await _wait_frames(2)
	await _check_return(panel, panel.component_rows[80], Vector2(1600, 900), "landscape")
	panel.component_scroll.scroll_vertical = 0
	await _wait_frames(2)
	panel.component_scroll.ensure_control_visible(panel.component_rows[80])
	await _wait_frames(2)
	await _check_return(panel, panel.component_rows[80], Vector2(720, 1280), "portrait")
	panel.go_back()

	panel.fit(Vector2(1600, 1200))
	await _wait_frames(3)
	await _open_components(panel)
	panel.component_rows[0].pressed.emit()
	panel.fit(Vector2(1600, 900))
	await _wait_frames(3)
	panel.go_back()
	await _wait_frames(3)
	panel.go_back()
	await _wait_frames(3)
	_expect("license panel: shows the components' row again after a size change two levels down", panel.list_scroll.visible and _is_shown(panel.list_scroll, panel.rows.back()))
	panel.queue_free()
	await process_frame


func _check_return(panel: LicensePanel, row: Button, size: Vector2, change: String) -> void:
	row.pressed.emit()
	await _wait_frames(2)
	panel.fit(size)
	await _wait_frames(2)
	panel.go_back()
	await _wait_frames(3)
	_expect("license panel: shows the opened row again after changing to %s" % change, _is_shown(panel.component_scroll, row))


func _check_panel_keys() -> void:
	var panel := _add_panel(Vector2(1600, 900))
	await _open(panel)
	await _open_components(panel)
	panel.component_rows[0].grab_focus()
	for i in 20:
		var event := InputEventAction.new()
		event.action = &"ui_focus_next"
		event.pressed = true
		root.push_input(event)
		await process_frame
	var focused := root.gui_get_focus_owner() as Button
	_expect("license panel: Tab scrolls the focused row into view", focused == panel.component_rows[20] and _is_shown(panel.component_scroll, focused))

	var row := panel.component_rows[40]
	panel.component_scroll.scroll_vertical = int(row.position.y + row.size.y - panel.component_scroll.size.y) - 40
	await _wait_frames(2)
	var scrolled := panel.component_scroll.scroll_vertical
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = row.global_position + Vector2(100, 10)
	press.pressed = true
	root.push_input(press, true)
	await _wait_frames(2)
	_expect("license panel: pressing a partly shown row does not move the list", row.has_focus() and not _is_shown(panel.component_scroll, row) and panel.component_scroll.scroll_vertical == scrolled)
	panel.queue_free()
	await process_frame


func _check_panel_touch() -> void:
	var emulated := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	var panel := _add_panel(Vector2(720, 1280))
	await _open(panel)
	await _open_components(panel)
	var start: Vector2 = _shown_rows(panel).back().get_global_rect().get_center()
	await _drag(start, Vector2(0, -280), 8)
	_expect("license panel: a swipe scrolls the list without opening a row", panel.component_scroll.scroll_vertical > 200 and panel.component_scroll.visible)

	var gliding_from := panel.component_scroll.scroll_vertical
	await create_timer(0.1).timeout
	var is_gliding := panel.component_scroll.scroll_vertical > gliding_from
	await _tap(_shown_rows(panel)[2].get_global_rect().get_center())
	var stopped_at := panel.component_scroll.scroll_vertical
	await create_timer(0.1).timeout
	_expect("license panel: a tap on the gliding list only stops it", is_gliding and panel.component_scroll.visible and panel.component_scroll.scroll_vertical == stopped_at)

	await _tap(_shown_rows(panel)[2].get_global_rect().get_center())
	_expect("license panel: a tap after stopping the list opens the row", panel.text_scroll.visible)
	panel.go_back()
	await _wait_frames(2)

	for args: Array in [["closing", panel.close], ["going back", panel.go_back]]:
		await _drag(start, Vector2(0, -280), 8)
		args[1].call()
		if not panel.is_open:
			await _open(panel)
		await _tap(_shown_rows(panel)[2].get_global_rect().get_center())
		_expect("license panel: %s while the list glides does not block the next tap" % args[0], panel.text_scroll.visible)
		panel.go_back()
		await _open_components(panel)

	await _wait_until_still(panel.component_scroll)
	var row: Button = _shown_rows(panel)[2]
	await _drag(row.get_global_rect().get_center(), Vector2(2, 4), 2)
	_expect("license panel: a tap that drifts 4px opens the row", panel.text_scroll.visible and panel.title_label.text == _components()[panel.component_rows.find(row)].name)

	await _wait_frames(2)
	await _drag(panel.text_scroll.get_global_rect().get_center(), Vector2(0, -280), 8)
	_expect("license panel: a swipe scrolls the notice", panel.text_scroll.scroll_vertical > 200)
	Input.emulate_touch_from_mouse = emulated
	panel.queue_free()
	await process_frame


func _drag(from: Vector2, offset: Vector2, steps: int) -> void:
	var to_window := root.get_final_transform()
	var touch := InputEventScreenTouch.new()
	touch.position = to_window * from
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	for i in steps:
		var motion := InputEventScreenDrag.new()
		motion.position = to_window * (from + offset * (i + 1) / steps)
		motion.relative = to_window.basis_xform(offset / steps)
		Input.parse_input_event(motion)
		await process_frame
	var release := InputEventScreenTouch.new()
	release.position = to_window * (from + offset)
	Input.parse_input_event(release)
	await _wait_frames(2)


func _tap(at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_final_transform() * at
	touch.pressed = true
	Input.parse_input_event(touch)
	await create_timer(0.1).timeout
	touch = touch.duplicate()
	touch.pressed = false
	Input.parse_input_event(touch)
	await _wait_frames(2)


func _wait_until_still(scroll: ScrollContainer) -> void:
	var last := -1
	while scroll.scroll_vertical != last:
		last = scroll.scroll_vertical
		await create_timer(0.2).timeout


func _check_panel_motion() -> void:
	var panel := _add_panel(Vector2(1600, 900))
	panel.open()
	_expect("license panel: opens transparent and slightly small", panel.is_open and panel.visible and panel.overlay.modulate.a == 0.0 and panel.panel.scale == Vector2.ONE * CommonDialog.OPEN_SCALE and panel.panel.pivot_offset == panel.panel.size / 2.0)
	panel._tween.custom_step(CommonDialog.OPEN_SEC)
	_expect("license panel: becomes opaque and full size", panel.overlay.modulate.a == 1.0 and panel.panel.scale == Vector2.ONE)
	panel.close()
	_expect("license panel: stays visible and ignores input while closing", panel.visible and not panel.is_open and panel.overlay.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED)
	panel._tween.custom_step(CommonDialog.CLOSE_SEC)
	_expect("license panel: hides when it has faded out", not panel.visible)

	panel.open()
	panel.close()
	panel.open()
	panel._tween.custom_step(1.0)
	_expect("license panel: stays open when reopened while closing", panel.visible and panel.is_open and panel.overlay.modulate.a == 1.0 and panel.overlay.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED)
	panel.queue_free()
	await process_frame

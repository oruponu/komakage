class_name LicensePanel

extends CanvasLayer


const TITLE = "ライセンス"
const MAX_SIZE = Vector2(860, 1160)
const SCREEN_MARGIN = Vector2(40, 80)
const ROW_HEIGHT = 64
const SCROLL_DEADZONE = 12
const LINES_PER_LABEL = 20
const CHEVRON: Texture2D = preload("res://assets/images/yubae/next.svg")


var overlay := ColorRect.new()
var panel := PanelContainer.new()
var title_label := Label.new()
var list_scroll := ScrollContainer.new()
var component_scroll := ScrollContainer.new()
var text_scroll := ScrollContainer.new()
var text_labels: Array[Label] = []
var footer_button := Button.new()
var rows: Array[Button] = []
var component_rows: Array[Button] = []
var is_open: bool = false

var _list := VBoxContainer.new()
var _component_list := VBoxContainer.new()
var _text := VBoxContainer.new()
var _text_margin := StyleBoxEmpty.new()
var _view: ScrollContainer = list_scroll
var _steps: Array[Dictionary] = []
var _is_list_moving := false
var _press_stops_list := false
var _tween: Tween


func _init() -> void:
	overlay.color = Color(0.035, 0.016, 0.008, 0.62)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	panel.theme_type_variation = &"DialogPanel"
	panel.draw.connect(WaTheme.draw_panel_details.bind(panel))
	overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 30)
	box.add_child(title_label)

	for args: Array in [[list_scroll, _list], [component_scroll, _component_list]]:
		_add_scroll(box, args[0], args[1])
		args[1].add_theme_constant_override("separation", 0)
		args[0].scroll_started.connect(func() -> void: _is_list_moving = true)
		args[0].scroll_ended.connect(func() -> void: _is_list_moving = false)
	component_scroll.hide()
	_add_scroll(box, text_scroll, _text)
	text_scroll.hide()
	_text.add_theme_constant_override("separation", title_label.get_theme_constant("line_spacing"))
	_text_margin.content_margin_right = WaTheme.LICENSE_ROW_PADDING

	footer_button.theme_type_variation = &"DialogButton"
	footer_button.custom_minimum_size.x = 269
	footer_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer_button.pressed.connect(go_back)
	box.add_child(footer_button)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()


func fit(visible_size: Vector2) -> void:
	footer_button.custom_minimum_size.y = 88.0 if visible_size.y > visible_size.x else 78.0
	var extent := (visible_size - SCREEN_MARGIN).min(MAX_SIZE)
	# Without a minimum width, the title wraps at every letter before the first layout and stretches the panel.
	title_label.custom_minimum_size.x = extent.x - panel.get_theme_stylebox(&"panel").get_minimum_size().x
	panel.size = extent
	panel.position = ((visible_size - panel.size) / 2.0).round()
	panel.pivot_offset = panel.size / 2.0


func open() -> void:
	if rows.is_empty():
		_add_rows()
	_steps.clear()
	_show_view(list_scroll, TITLE)
	list_scroll.scroll_vertical = 0

	if _tween != null:
		_tween.kill()
	is_open = true
	overlay.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	overlay.modulate.a = 0.0
	panel.scale = Vector2.ONE * CommonDialog.OPEN_SCALE
	show()
	_tween = create_tween().set_parallel()
	_tween.tween_property(overlay, "modulate:a", 1.0, CommonDialog.OPEN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(panel, "scale", Vector2.ONE, CommonDialog.OPEN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not is_open:
		return
	is_open = false
	overlay.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	get_viewport().gui_release_focus()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(overlay, "modulate:a", 0.0, CommonDialog.CLOSE_SEC)
	_tween.finished.connect(hide)


func go_back() -> void:
	if _steps.is_empty():
		close()
		return
	var step: Dictionary = _steps.pop_back()
	_show_view(step.view, step.title)
	if panel.size != step.panel_size:
		# The rows are laid out again once the list is visible.
		await get_tree().process_frame
		step.view.ensure_control_visible(step.row)


func _add_scroll(box: VBoxContainer, scroll: ScrollContainer, content: Control) -> void:
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = SCROLL_DEADZONE
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	box.add_child(scroll)


func _add_rows() -> void:
	for section in LicenseCatalog.sections():
		var heading := Label.new()
		heading.theme_type_variation = &"LicenseHeading"
		heading.text = section.title
		_list.add_child(heading)
		for entry: Dictionary in section.entries:
			rows.append(_add_row(entry, _list))


func _add_row(entry: Dictionary, list: VBoxContainer) -> Button:
	var row := Button.new()
	row.text = entry.name
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.custom_minimum_size.y = ROW_HEIGHT
	# Lets the scroll container receive drags that start on a row.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.button_down.connect(func() -> void: _press_stops_list = _is_list_moving)
	row.pressed.connect(_on_row_pressed.bind(row, entry))
	row.focus_entered.connect(_on_row_focus_entered.bind(row))
	list.add_child(row)
	if entry.has("entries"):
		row.theme_type_variation = &"LicenseGroupRow"
		_add_chevron(row)
	else:
		row.theme_type_variation = &"LicenseRow"
		_add_license_name(row, entry.license)
	return row


func _add_chevron(row: Button) -> void:
	var chevron := TextureRect.new()
	chevron.texture = CHEVRON
	chevron.modulate = WaTheme.GOLD
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	chevron.offset_left = -WaTheme.LICENSE_CHEVRON_SIZE - WaTheme.LICENSE_ROW_PADDING
	chevron.offset_right = -WaTheme.LICENSE_ROW_PADDING
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chevron)


func _add_license_name(row: Button, license_name: String) -> void:
	var license := Label.new()
	license.theme_type_variation = &"SubLabel"
	license.text = license_name
	license.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	license.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	license.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	license.add_theme_font_size_override("font_size", 18)
	license.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	license.offset_left = -WaTheme.LICENSE_COLUMN_WIDTH
	license.offset_right = -WaTheme.LICENSE_ROW_PADDING
	row.add_child(license)


func _on_row_pressed(row: Button, entry: Dictionary) -> void:
	if _press_stops_list:
		return
	_steps.append({"row": row, "view": _view, "title": title_label.text, "panel_size": panel.size})
	if entry.has("entries"):
		if component_rows.is_empty():
			for component: Dictionary in entry.entries:
				component_rows.append(_add_row(component, _component_list))
		_show_view(component_scroll, entry.title)
	else:
		_set_text(LicenseCatalog.text_of(entry), row.size.x)
		_show_view(text_scroll, entry.name)
	_view.scroll_vertical = 0


func _on_row_focus_entered(row: Button) -> void:
	# Focus from a press is hidden; following it would move the list under the finger.
	if row.has_focus(true):
		_view.ensure_control_visible(row)


func _set_text(text: String, width: float) -> void:
	for label in text_labels:
		label.free()
	text_labels.clear()
	# A label draws all of its text every frame, even the parts off screen.
	var lines := text.split("\n")
	for start in range(0, lines.size(), LINES_PER_LABEL):
		var label := Label.new()
		# Without a width, the label first wraps at every letter, which takes far longer.
		label.size.x = width
		label.text = "\n".join(lines.slice(start, start + LINES_PER_LABEL))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_stylebox_override("normal", _text_margin)
		_text.add_child(label)
		text_labels.append(label)


func _show_view(view: ScrollContainer, title: String) -> void:
	# Setting the position stops a list that is still gliding.
	_view.scroll_vertical = _view.scroll_vertical
	_view.hide()
	_view = view
	_view.show()
	title_label.text = title
	footer_button.text = "閉じる" if _steps.is_empty() else "戻る"

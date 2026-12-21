class_name CommonDialog

extends CanvasLayer


signal decided(result: bool)
signal choice_selected(row: int, index: int)


const CHOICE_SEPARATION = 16
const CHOICE_GAP = 8
const ROW_LABEL_WIDTH = 56
const ROW_LABEL_GAP = 44
const OPEN_SEC = 0.15
const CLOSE_SEC = 0.1
const OPEN_SCALE = 0.96
const HEADER_GAP = 12


@onready var overlay: ColorRect = $Overlay
@onready var panel: PanelContainer = $Overlay/PanelContainer
@onready var crest: Control = $Overlay/PanelContainer/VBoxContainer/Crest
@onready var warning_label: Label = $Overlay/PanelContainer/VBoxContainer/Warning
@onready var message_label: Label = $Overlay/PanelContainer/VBoxContainer/MessageLabel
@onready var yes_button: Button = $Overlay/PanelContainer/VBoxContainer/HBoxContainer/YesButton
@onready var no_button: Button = $Overlay/PanelContainer/VBoxContainer/HBoxContainer/NoButton

var yes_header_slot: CenterContainer
var no_header_slot: CenterContainer
var _header_row: HBoxContainer
var _choice_box: VBoxContainer
var _choice_rows: Array[MarginContainer] = []
var _choice_labels: Array[Label] = []
var _choice_lists: Array[HBoxContainer] = []
var _choice_notes: Array[Label] = []
var _choice_buttons: Array[Array] = []
var _choice_groups: Array[ButtonGroup] = []
var _is_setting_choices: bool = false
var is_open: bool = false
var _tween: Tween


func _ready() -> void:
	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)
	panel.resized.connect(_on_panel_resized)
	panel.draw.connect(WaTheme.draw_panel_details.bind(panel))
	crest.draw.connect(_draw_crest)
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_on_panel_resized()

	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", CHOICE_SEPARATION)
	_choice_box.hide()
	var box := message_label.get_parent()
	box.add_child(_choice_box)
	box.move_child(_choice_box, warning_label.get_index() + 1)
	_add_header_row()
	hide()


func _draw_crest() -> void:
	var center := crest.size / 2
	crest.draw_set_transform(center, deg_to_rad(-4.0))
	crest.draw_texture_rect(WaTheme.CREST, Rect2(-24, -24, 48, 48), false)
	crest.draw_set_transform(Vector2.ZERO, 0.0)
	for side in [-1, 1]:
		crest.draw_line(center + Vector2(39 * side, 0), center + Vector2(153 * side, 0), WaTheme.RULE)


func _add_header_row() -> void:
	var button_row := yes_button.get_parent() as HBoxContainer
	var box := button_row.get_parent()
	var area := VBoxContainer.new()
	area.add_theme_constant_override("separation", HEADER_GAP)
	box.add_child(area)
	box.move_child(area, button_row.get_index())
	_header_row = HBoxContainer.new()
	_header_row.add_theme_constant_override("separation", button_row.get_theme_constant("separation"))
	_header_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_header_row.hide()
	area.add_child(_header_row)
	no_header_slot = CenterContainer.new()
	yes_header_slot = CenterContainer.new()
	_header_row.add_child(no_header_slot)
	_header_row.add_child(yes_header_slot)
	button_row.reparent(area, false)


func ask_user(message: String, yes_text: String = "はい", no_text: String = "いいえ", is_destructive: bool = false) -> bool:
	_choice_box.hide()
	_clear_button_headers()
	_open(message, yes_text, no_text, is_destructive)
	return await decided


func ask_user_with_button_headers(message: String, yes_text: String, no_text: String, yes_header: Control, no_header: Control) -> bool:
	_choice_box.hide()
	_clear_button_headers()
	yes_header_slot.add_child(yes_header)
	no_header_slot.add_child(no_header)
	_header_row.show()
	_open(message, yes_text, no_text, false)
	yes_header_slot.custom_minimum_size.x = yes_button.get_combined_minimum_size().x
	no_header_slot.custom_minimum_size.x = no_button.get_combined_minimum_size().x
	return await decided


func ask_user_with_choices(message: String, row_labels: Array[String], rows: Array, selected: Array[int], yes_text: String, no_text: String, is_destructive: bool = false, warning: String = "") -> Array[int]:
	_choice_box.show()
	_clear_button_headers()
	_set_choices(row_labels, rows, selected)
	_open(message, yes_text, no_text, is_destructive, warning)
	var result: bool = await decided
	var chosen: Array[int] = []
	if not result:
		return chosen
	for row in rows.size():
		chosen.append(_choice_buttons[row].find(_choice_groups[row].get_pressed_button()))
	return chosen


func choice_button(row: int, index: int) -> Button:
	return _choice_buttons[row][index]


func choice_row_label(row: int) -> Label:
	return _choice_labels[row]


func choice_row_note(row: int) -> Label:
	return _choice_notes[row]


func set_choice_row_visible(row: int, visible: bool) -> void:
	_choice_labels[row].modulate.a = 1.0 if visible else 0.0
	_choice_lists[row].modulate.a = 1.0 if visible else 0.0
	for button: Button in _choice_buttons[row]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if visible else Control.MOUSE_FILTER_IGNORE
	_update_choice_note(row)


func set_choice_row_note(row: int, text: String) -> void:
	_choice_notes[row].text = text
	_update_choice_note(row)


func _update_choice_note(row: int) -> void:
	var note := _choice_notes[row]
	note.visible = _choice_lists[row].modulate.a == 0.0 and not note.text.is_empty()


func set_min_button_height(height: float) -> void:
	yes_button.custom_minimum_size.y = height
	no_button.custom_minimum_size.y = height


func _clear_button_headers() -> void:
	_header_row.hide()
	for slot: CenterContainer in [yes_header_slot, no_header_slot]:
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()


func _open(message: String, yes_text: String, no_text: String, is_destructive: bool, warning: String = "") -> void:
	warning_label.text = warning
	warning_label.visible = not warning.is_empty()
	message_label.add_theme_font_size_override("font_size", 27 if message.contains("\n") else 34)
	message_label.text = message
	yes_button.text = yes_text
	yes_button.theme_type_variation = &"DangerButton" if is_destructive else &"DialogButton"
	no_button.text = no_text
	no_button.theme_type_variation = &"DialogButton"

	if no_text == "":
		no_button.hide()
	else:
		no_button.show()

	if _tween != null:
		_tween.kill()
	is_open = true
	overlay.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	overlay.modulate.a = 0.0
	panel.scale = Vector2.ONE * OPEN_SCALE
	show()
	_tween = create_tween().set_parallel()
	_tween.tween_property(overlay, "modulate:a", 1.0, OPEN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(panel, "scale", Vector2.ONE, OPEN_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _close(result: bool) -> void:
	if not is_open:
		return
	is_open = false
	overlay.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	get_viewport().gui_release_focus()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(overlay, "modulate:a", 0.0, CLOSE_SEC)
	_tween.finished.connect(hide)
	decided.emit(result)


func _on_panel_resized() -> void:
	panel.pivot_offset = panel.size / 2.0


func _set_choices(row_labels: Array[String], rows: Array, selected: Array[int]) -> void:
	_is_setting_choices = true
	for row in rows.size():
		var choices: Array = rows[row]
		_ensure_choice_row(row, choices.size())
		_choice_rows[row].show()
		_choice_labels[row].text = row_labels[row]
		_choice_notes[row].text = ""
		set_choice_row_visible(row, true)
		var buttons: Array = _choice_buttons[row]
		for i in buttons.size():
			buttons[i].visible = i < choices.size()
			if i < choices.size():
				buttons[i].text = choices[i]
		buttons[clampi(selected[row], 0, choices.size() - 1)].button_pressed = true
		for button: ChoiceButton in buttons:
			button.snap_underline()
	for row in range(rows.size(), _choice_rows.size()):
		_choice_rows[row].hide()
	_is_setting_choices = false
	for row in rows.size():
		choice_selected.emit(row, _choice_buttons[row].find(_choice_groups[row].get_pressed_button()))


func _ensure_choice_row(row: int, count: int) -> void:
	while _choice_rows.size() <= row:
		# The note spans both the heading and the choices.
		var stack := MarginContainer.new()
		_choice_box.add_child(stack)
		_choice_rows.append(stack)
		var row_box := HBoxContainer.new()
		row_box.add_theme_constant_override("separation", ROW_LABEL_GAP)
		stack.add_child(row_box)
		var label := Label.new()
		label.theme_type_variation = &"ChoiceRowLabel"
		label.custom_minimum_size.x = ROW_LABEL_WIDTH
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_box.add_child(label)
		_choice_labels.append(label)
		var list := HBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", CHOICE_GAP)
		row_box.add_child(list)
		_choice_lists.append(list)
		var note := Label.new()
		note.theme_type_variation = &"ChoiceRowLabel"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.hide()
		stack.add_child(note)
		_choice_notes.append(note)
		_choice_buttons.append([])
		_choice_groups.append(ButtonGroup.new())
	var buttons: Array = _choice_buttons[row]
	while buttons.size() < count:
		var button := ChoiceButton.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.button_group = _choice_groups[row]
		button.toggled.connect(_on_choice_toggled.bind(row, buttons.size()))
		_choice_lists[row].add_child(button)
		buttons.append(button)


func _on_choice_toggled(pressed: bool, row: int, index: int) -> void:
	if pressed and not _is_setting_choices:
		choice_selected.emit(row, index)


func _on_yes_pressed() -> void:
	_close(true)


func _on_no_pressed() -> void:
	_close(false)

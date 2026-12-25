class_name MainLayout

extends RefCounted


signal layout_changed(is_portrait: bool)


enum Overlay { NONE, HISTORY, MENU }

const LANDSCAPE_SIZE = Vector2(1600, 900)
const PORTRAIT_SIZE = Vector2(720, 1280)
const PORTRAIT_BUTTON_HEIGHT = 100.0
const OVERLAY_Z_INDEX = 20
const LANDSCAPE_SEAL_GAP = 64.0
const LANDSCAPE_LICENSE_RECT = Rect2(81, 813, 282, 48)


var is_portrait_layout := false
var is_flipped := false

var _screen: Node2D
var _overlay := Overlay.NONE
var _last_window_size := Vector2i.ZERO
var _last_visible_size := Vector2.ZERO
var _landscape: Dictionary = {}
var _seal_card: TurnCard
var _last_move_card: TurnCard


func _init(screen: Node2D) -> void:
	_screen = screen
	_last_move_card = screen.gote_turn_card
	_landscape = {
		"board": screen.board.surface_rect().position,
		"cell_width": screen.board.scale.x * GameConfig.GRID_SIZE,
		"near_stand": screen.sente_piece_stand.position,
		"far_stand": screen.gote_piece_stand.position,
		"near_card": screen.sente_turn_card.get_rect(),
		"far_card": screen.gote_turn_card.get_rect(),
		"history": screen.move_history_panel.get_rect(),
		"win_rate_bar": screen.win_rate_bar.get_rect(),
		"tools": screen.button_container.get_rect(),
		"tools_separation": screen.button_container.get_theme_constant("separation"),
		"actions": screen.actions.get_rect(),
		"actions_separation": screen.actions.get_theme_constant("separation"),
	}
	_screen.button_container.draw.connect(_draw_toolbar)
	_screen.actions.draw.connect(_draw_actions)
	_screen.move_history_panel.entries_changed.connect(_fit_open_history)
	_screen.common_dialog.visibility_changed.connect(_update_focus)
	_screen.license_panel.visibility_changed.connect(_update_focus)


static func is_portrait(window_size: Vector2) -> bool:
	return window_size.y > window_size.x


static func visible_size_for(window_size: Vector2) -> Vector2:
	var base := PORTRAIT_SIZE if is_portrait(window_size) else LANDSCAPE_SIZE
	if window_size.x * base.y < window_size.y * base.x:
		return Vector2(base.x, window_size.y * base.x / window_size.x)
	return Vector2(window_size.x * base.y / window_size.y, base.y)


func update() -> void:
	var window := _screen.get_tree().root
	var window_size := window.size
	if window_size.x <= 0 or window_size.y <= 0 or window_size == _last_window_size:
		return
	_last_window_size = window_size

	var portrait := is_portrait(Vector2(window_size))
	window.content_scale_size = Vector2i(PORTRAIT_SIZE if portrait else LANDSCAPE_SIZE)
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	apply(portrait, visible_size_for(Vector2(window_size)))


func apply(portrait: bool, visible_size: Vector2) -> void:
	var changed := portrait != is_portrait_layout
	is_portrait_layout = portrait
	_last_visible_size = visible_size
	if changed:
		_overlay = Overlay.NONE

	for stand: PieceStand in [_screen.sente_piece_stand, _screen.gote_piece_stand]:
		stand.set_horizontal(portrait)
	for card: TurnCard in [_screen.sente_turn_card, _screen.gote_turn_card]:
		card.set_portrait(portrait)
	_screen.last_move_panel.visible = portrait
	_screen.common_dialog.set_min_button_height(88.0 if portrait else 78.0)
	_configure_buttons(portrait)
	if portrait:
		_apply_portrait(visible_size)
	else:
		_apply_landscape()

	_place_check_seal()
	_update_overlay()
	if changed:
		_scroll_history_to_latest()
	_screen.background.fit(visible_size)
	_screen.piece_world.fit(visible_size)
	_screen.license_panel.fit(visible_size)
	if changed:
		layout_changed.emit(portrait)


func set_flipped(flipped: bool) -> void:
	is_flipped = flipped
	if _last_visible_size != Vector2.ZERO:
		apply(is_portrait_layout, _last_visible_size)


func set_history_open(open: bool) -> void:
	_set_overlay(Overlay.HISTORY if open else Overlay.NONE)


func is_history_open() -> bool:
	return _overlay == Overlay.HISTORY


func set_menu_open(open: bool) -> void:
	if is_portrait_layout:
		_set_overlay(Overlay.MENU if open else Overlay.NONE)


func is_menu_open() -> bool:
	return _overlay == Overlay.MENU


func close_overlay() -> void:
	_set_overlay(Overlay.NONE)


func _set_overlay(overlay: Overlay) -> void:
	if overlay == _overlay:
		return
	_overlay = overlay
	_update_overlay()
	_scroll_history_to_latest()


func _scroll_history_to_latest() -> void:
	if _screen.move_history_panel.visible:
		_screen.move_history_panel.scroll_to_latest()


func _fit_open_history() -> void:
	if not is_history_open():
		return
	var history: MoveHistoryPanel = _screen.move_history_panel
	# A margin of 40 fits exactly 15 full rows on a 900-unit landscape screen.
	var margin := 50.0 if is_portrait_layout else 40.0
	history.size = Vector2(460, history.sheet_height(_last_visible_size.y - 2.0 * margin))
	history.position = ((_last_visible_size - history.size) / 2.0).round()


func _update_focus() -> void:
	var dialog_open: bool = _screen.common_dialog.visible or _screen.license_panel.visible
	var blocked := Control.FOCUS_BEHAVIOR_DISABLED
	var normal := Control.FOCUS_BEHAVIOR_INHERITED
	_screen.button_container.focus_behavior_recursive = blocked if dialog_open or _overlay != Overlay.NONE else normal
	_screen.actions.focus_behavior_recursive = blocked if dialog_open or is_history_open() else normal
	_screen.license_button.focus_behavior_recursive = blocked if dialog_open or is_history_open() else normal
	_screen.move_history_panel.focus_behavior_recursive = blocked if dialog_open or is_menu_open() else normal


func _update_overlay() -> void:
	var backdrop: ColorRect = _screen.history_backdrop
	var history: MoveHistoryPanel = _screen.move_history_panel
	var actions: BoxContainer = _screen.actions
	_update_focus()
	backdrop.visible = _overlay != Overlay.NONE
	backdrop.size = _last_visible_size
	backdrop.z_index = OVERLAY_Z_INDEX
	actions.visible = not is_portrait_layout or is_menu_open()
	actions.z_index = OVERLAY_Z_INDEX + 1 if is_menu_open() else 0
	history.visible = not is_portrait_layout or is_history_open()
	history.z_index = OVERLAY_Z_INDEX + 1 if is_history_open() else 0
	history.set_expanded(is_history_open())
	if is_history_open():
		_fit_open_history()
	elif not is_portrait_layout:
		_place_landscape(history, _landscape.history)
	if backdrop.visible:
		# GUI input order follows the tree, independently of z_index.
		_screen.move_child(backdrop, -1)
		_screen.move_child(history if is_history_open() else actions, -1)


func _configure_buttons(portrait: bool) -> void:
	_screen.history_button.visible = portrait
	_screen.menu_button.visible = portrait
	var tools: BoxContainer = _screen.button_container
	tools.vertical = not portrait
	tools.add_theme_constant_override("separation", 0 if portrait else _landscape.tools_separation)
	for button: Button in tools.get_children():
		button.custom_minimum_size.y = PORTRAIT_BUTTON_HEIGHT if portrait else 0.0
		button.theme_type_variation = &"NavigationButton" if portrait else &"Button"
		button.expand_icon = portrait
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if portrait else VERTICAL_ALIGNMENT_CENTER
	tools.queue_redraw()

	var actions: BoxContainer = _screen.actions
	_configure_license_button(actions if portrait else _screen)
	actions.vertical = portrait
	actions.add_theme_constant_override("separation", 12 if portrait else _landscape.actions_separation)
	for button: Button in actions.get_children():
		button.custom_minimum_size.y = 92.0 if portrait else 0.0
		button.theme_type_variation = &"Button" if portrait else &"QuietButton"
	actions.queue_redraw()


func _configure_license_button(parent: Node) -> void:
	var button: Button = _screen.license_button
	if button.get_parent() != parent:
		button.reparent(parent, false)
	if parent == _screen:
		button.custom_minimum_size.y = 0.0
		button.theme_type_variation = &"QuietButton"
		button.add_theme_font_size_override("font_size", 19)
	else:
		button.remove_theme_font_size_override("font_size")


func _draw_toolbar() -> void:
	if not is_portrait_layout:
		return
	var tools: BoxContainer = _screen.button_container
	tools.draw_rect(Rect2(Vector2.ZERO, tools.size), Color("190c05eb"))
	tools.draw_line(Vector2.ZERO, Vector2(tools.size.x, 0), WaTheme.RULE, 2.0)
	for i in range(1, 4):
		var x := tools.size.x * i / 4.0
		tools.draw_line(Vector2(x, 20), Vector2(x, tools.size.y - 20), WaTheme.RULE)


func _draw_actions() -> void:
	if not is_portrait_layout:
		var actions: BoxContainer = _screen.actions
		var center := actions.size / 2.0
		actions.draw_line(center - Vector2(0, 12), center + Vector2(0, 12), WaTheme.RULE)


func _apply_portrait(visible_size: Vector2) -> void:
	var left := roundf((visible_size.x - PORTRAIT_SIZE.x) / 2.0)
	var extra := visible_size.y - PORTRAIT_SIZE.y
	var board_top := 208.0 + roundf(extra * 0.48)
	_screen.board.fit(Vector2(left + 18, board_top), 70)
	_far_stand().position = Vector2(left + 24, board_top - 114)
	_near_stand().position = Vector2(left + 24, board_top + 716)

	var spacing := minf(roundf(extra * 0.06), 24.0)
	var far_y := _far_stand().position.y - 48 - spacing
	var near_y := _near_stand().position.y + PieceStand.WIDE_SIZE.y + 49 + spacing
	_place(_far_card(), Vector2(left + 31, far_y - 32), Vector2(658, 64))
	_place(_near_card(), Vector2(left + 31, near_y - 32), Vector2(658, 64))
	_place(_screen.win_rate_bar, Vector2(left + 37, near_y + 39 + roundf(extra * 0.13)), Vector2(646, 48))
	_place_last_move_panel()

	var height := PORTRAIT_BUTTON_HEIGHT + minf(roundf(extra * 0.06), 16.0)
	var tools_y := visible_size.y - height - 19 - roundf(extra * 0.125)
	_place(_screen.button_container, Vector2(left + 14, tools_y), Vector2(692, height))
	_place(_screen.actions, Vector2(left + 284, tools_y - 320), Vector2(422, 300))


func set_last_move_side(is_gote: bool) -> void:
	_last_move_card = _screen.gote_turn_card if is_gote else _screen.sente_turn_card
	if is_portrait_layout:
		_place_last_move_panel()


func _place_last_move_panel() -> void:
	for card: TurnCard in [_screen.sente_turn_card, _screen.gote_turn_card]:
		card.size.x = 330 if card == _last_move_card else 658
	_place(_screen.last_move_panel, _last_move_card.position + Vector2(340, 0), Vector2(318, 64))


func set_checked_side(is_gote: bool) -> void:
	# Keep the seal on the checked player's side while it fades after the turn changes.
	_seal_card = _screen.gote_turn_card if is_gote else _screen.sente_turn_card
	_place_check_seal()


func _place_check_seal() -> void:
	if _seal_card == null:
		return
	if is_portrait_layout:
		_screen.board.set_seal_center(_seal_card.position + Vector2(391, 32), true)
		return

	var far := _seal_card == _far_card()
	var stand := _far_stand() if far else _near_stand()
	var y := PieceStand.DESK_SIZE.y + LANDSCAPE_SEAL_GAP if far else -LANDSCAPE_SEAL_GAP
	_screen.board.set_seal_center(stand.position + Vector2(PieceStand.DESK_SIZE.x / 2.0, y))


func _apply_landscape() -> void:
	var offset := _landscape_offset()
	_screen.board.fit(_landscape.board + offset, _landscape.cell_width)
	_far_stand().position = _landscape.far_stand + offset
	_near_stand().position = _landscape.near_stand + offset
	_place_landscape(_far_card(), _landscape.far_card)
	_place_landscape(_near_card(), _landscape.near_card)
	_place_landscape(_screen.win_rate_bar, _landscape.win_rate_bar)
	_place_landscape(_screen.button_container, _landscape.tools)
	_place_landscape(_screen.actions, _landscape.actions)
	_place_landscape(_screen.license_button, LANDSCAPE_LICENSE_RECT)


func _landscape_offset() -> Vector2:
	return ((_last_visible_size - LANDSCAPE_SIZE) / 2.0).round()


func _place_landscape(control: Control, rect: Rect2) -> void:
	_place(control, rect.position + _landscape_offset(), rect.size)


func _place(control: Control, pos: Vector2, extent: Vector2) -> void:
	control.position = pos
	control.size = extent


func _near_stand() -> PieceStand:
	return _screen.gote_piece_stand if is_flipped else _screen.sente_piece_stand


func _far_stand() -> PieceStand:
	return _screen.sente_piece_stand if is_flipped else _screen.gote_piece_stand


func _near_card() -> TurnCard:
	return _screen.gote_turn_card if is_flipped else _screen.sente_turn_card


func _far_card() -> TurnCard:
	return _screen.sente_turn_card if is_flipped else _screen.gote_turn_card

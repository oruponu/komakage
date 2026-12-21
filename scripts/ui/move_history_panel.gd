class_name MoveHistoryPanel

extends Panel


signal entries_changed
signal toggle_requested


const FONT_SIZE = 26
const MOVE_COUNT_WIDTH = 52
const ROW_SEPARATION = 22
const ROW_HEIGHT = 46
const VISIBLE_ROWS = 6
const SHEET_MAX_ROWS = 20
const SHEET_BOTTOM_PADDING = 24.0
const CHEVRON: Texture2D = preload("res://assets/images/yubae/next.svg")
const FADE_SEC = 0.2
const SCROLL_SEC = 0.2


@onready var header: Button = $Header
@onready var history_scroll: ScrollContainer = $HistoryScroll
@onready var history_list: VBoxContainer = $HistoryScroll/HistoryList

var _expanded := false
var _scroll_pending := false
var _animate_scroll := false
var _row_tween: Tween
var _scroll_tween: Tween


func _ready() -> void:
	header.icon = preload("res://assets/images/yubae/list.svg")
	header.pressed.connect(toggle_requested.emit)
	header.draw.connect(_draw_heading)
	entries_changed.connect(header.queue_redraw)
	entries_changed.connect(queue_redraw)
	set_expanded(false)


func rows_height(limit: int) -> int:
	var count := mini(history_list.get_child_count(), limit)
	return count * ROW_HEIGHT + maxi(0, count - 1) * history_list.get_theme_constant("separation")


func sheet_height(available_height: float) -> float:
	# Show only complete rows when the sheet opens at the latest move.
	var padding := history_scroll.offset_top + SHEET_BOTTOM_PADDING
	var gap := history_list.get_theme_constant("separation")
	var capacity := floori((available_height - padding + gap) / (ROW_HEIGHT + gap))
	var rows := rows_height(clampi(capacity, 0, SHEET_MAX_ROWS))
	return minf(maxf(padding + rows, 184.0), available_height)


func _draw() -> void:
	if _expanded:
		WaTheme.draw_panel_details(self)
	else:
		var rect := Rect2(0, 0, size.x, history_scroll.offset_top + rows_height(VISIBLE_ROWS) + 12)
		draw_style_box(get_theme_stylebox(&"panel", &"HistoryPreview"), rect)


func set_expanded(expanded: bool) -> void:
	_expanded = expanded
	theme_type_variation = &"HistorySheet" if expanded else &""
	queue_redraw()
	history_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if expanded else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	history_scroll.offset_bottom = -SHEET_BOTTOM_PADDING if expanded else -4.0
	header.tooltip_text = "棋譜を閉じる" if expanded else "棋譜を開く"
	header.queue_redraw()


func _draw_heading() -> void:
	var width := header.size.x
	var height := header.size.y
	var font := header.get_theme_font("font")
	var number := heading_move_count()
	var title := "%d 手目" % number if number > 0 else ""
	if _expanded:
		title += "　閉じる"
	var baseline := (height + font.get_ascent(21) - font.get_descent(21)) / 2.0
	header.draw_string(font, Vector2(0, baseline), title, HORIZONTAL_ALIGNMENT_RIGHT, width - 30, 21, WaTheme.WASHI)
	if not _expanded:
		header.draw_texture_rect(CHEVRON, Rect2(width - 20, height / 2.0 - 9, 18, 18), false, WaTheme.GOLD)
	header.draw_line(Vector2(0, height), Vector2(width, height), WaTheme.RULE, 1.0)
	WaTheme.diamond(header, Vector2(width / 2.0, height), 3.5, WaTheme.GOLD)


func heading_move_count() -> int:
	if history_list.get_child_count() == 0:
		return 0
	var last_row := history_list.get_child(-1)
	var number: int = last_row.get_meta("number")
	return number - 1 if last_row.get_meta("is_ending") else number


func add_game_start(move_count: int) -> void:
	_append_entry_row(move_count, "開始局面", "開始局面")


func add_ending(move_count: int, ending: GameEnding.Type, is_sente_win: bool, animated: bool = false) -> void:
	var winner_marker := "▲" if is_sente_win else "△"
	var loser_marker := "△" if is_sente_win else "▲"
	var ending_text: String
	match ending:
		GameEnding.Type.RESIGNATION:
			ending_text = "%s投了" % loser_marker
		GameEnding.Type.SENNICHITE:
			ending_text = "千日手"
		GameEnding.Type.PERPETUAL_CHECK:
			ending_text = "%s反則勝ち" % winner_marker
		GameEnding.Type.CHECKMATE:
			ending_text = "詰み"
	_append_entry_row(move_count, ending_text, ending_text, animated, true)


func add_move(move_count: int, record: MoveRecord, prev_record: MoveRecord, animated: bool = false) -> void:
	var move_text := format_move_notation(record, prev_record)
	_append_entry_row(move_count, move_text, "%d手目　%s" % [move_count, move_text], animated)


func remove_last_move() -> void:
	var count := history_list.get_child_count()
	if count > 0:
		var last_row := history_list.get_child(count - 1)
		history_list.remove_child(last_row)
		last_row.queue_free()
		_mark_current()
		entries_changed.emit()


func clear() -> void:
	for child in history_list.get_children():
		history_list.remove_child(child)
		child.queue_free()
	entries_changed.emit()


func last_entry_text() -> String:
	var count := history_list.get_child_count()
	if count == 0:
		return ""
	return history_list.get_child(count - 1).get_meta("summary")


func scroll_to_latest(animated: bool = false) -> void:
	# Restoring a saved game can append hundreds of rows in one frame.
	_animate_scroll = animated
	if _scroll_pending:
		return
	_scroll_pending = true
	await get_tree().process_frame
	_scroll_pending = false
	if _scroll_tween != null:
		_scroll_tween.kill()
	var bar := history_scroll.get_v_scroll_bar()
	var target := maxf(bar.max_value - bar.page, 0.0)
	if _animate_scroll:
		_scroll_tween = create_tween()
		_scroll_tween.tween_property(history_scroll, "scroll_vertical", int(target), SCROLL_SEC)
	else:
		history_scroll.scroll_vertical = int(target)


func _append_entry_row(move_count: int, move_text: String, summary: String, animated: bool = false, is_ending: bool = false) -> void:
	animated = animated and is_visible_in_tree()
	var move_count_label := Label.new()
	move_count_label.theme_type_variation = &"SubLabel"
	move_count_label.text = str(move_count)
	move_count_label.add_theme_font_size_override("font_size", 22)
	move_count_label.visible = move_count > 0
	move_count_label.custom_minimum_size = Vector2(MOVE_COUNT_WIDTH, 0)
	move_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var move_text_label := Label.new()
	move_text_label.text = move_text
	move_text_label.add_theme_font_size_override("font_size", FONT_SIZE)

	var row_container := HBoxContainer.new()
	if move_count == 0:
		row_container.alignment = BoxContainer.ALIGNMENT_CENTER
		move_text_label.theme_type_variation = &"SubLabel"
		move_text_label.add_theme_font_size_override("font_size", 22)
	row_container.add_theme_constant_override("separation", ROW_SEPARATION)
	row_container.add_child(move_count_label)
	row_container.add_child(move_text_label)

	var row := PanelContainer.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("number", move_count)
	row.set_meta("is_ending", is_ending)
	row.set_meta("number_label", move_count_label)
	row.add_child(row_container)
	row.set_meta("summary", summary)

	history_list.add_child(row)
	if animated:
		row.modulate.a = 0.0
		_row_tween = row.create_tween()
		_row_tween.tween_property(row, "modulate:a", 1.0, FADE_SEC)
		row.set_meta("fade_tween", _row_tween)
	_mark_current()
	entries_changed.emit()
	scroll_to_latest(animated)


func _mark_current() -> void:
	var count := history_list.get_child_count()
	for index in range(maxi(0, count - 2), count):
		var row := history_list.get_child(index) as PanelContainer
		var current: bool = index == count - 1 and row.get_meta("number") != 0
		row.theme_type_variation = &"HistoryRowCurrent" if current else &"HistoryRow"
		var number: Label = row.get_meta("number_label")
		number.add_theme_color_override("font_color", WaTheme.GOLD if current else WaTheme.SUB_TEXT)


static func format_move_notation(record: MoveRecord, prev_record: MoveRecord) -> String:
	var marker := "△" if record.state.is_gote else "▲"

	var to_col_text := GameConfig.COL_LABELS[record.to_col]
	var to_row_text := GameConfig.ROW_LABELS[record.to_row]
	var coord_text := to_col_text + to_row_text

	if prev_record != null:
		if prev_record.to_col == record.to_col and prev_record.to_row == record.to_row:
			coord_text = "同　"

	var piece_name := _get_piece_name(record.state, record.is_promotion)

	var action_text := ""
	if record.is_promotion:
		action_text = "成"
	elif record.is_drop():
		action_text = "打"

	return "%s%s%s%s" % [marker, coord_text, piece_name, action_text]


static func _get_piece_name(state: PieceState, is_promotion: bool) -> String:
	var use_promoted_name := state.is_promoted and not is_promotion
	match state.piece_type:
		PieceState.Type.PAWN: return "と" if use_promoted_name else "歩"
		PieceState.Type.LANCE: return "成香" if use_promoted_name else "香"
		PieceState.Type.KNIGHT: return "成桂" if use_promoted_name else "桂"
		PieceState.Type.SILVER: return "成銀" if use_promoted_name else "銀"
		PieceState.Type.GOLD: return "金"
		PieceState.Type.BISHOP: return "馬" if use_promoted_name else "角"
		PieceState.Type.ROOK: return "龍" if use_promoted_name else "飛"
		PieceState.Type.KING: return "玉"
	return "？"

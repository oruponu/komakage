extends SceneTree


var _failures := 0


func _initialize() -> void:
	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	_check_last_entry(main)
	await _check_rows(main)
	await _check_scroll(main)

	main.queue_free()
	await process_frame

	print("== history_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _make_record(main: Node2D) -> MoveRecord:
	var state: PieceState = main.game_state.get_piece(2, 6)
	return MoveRecord.new(state, 2, 6, 2, 5)


func _check_last_entry(main: Node2D) -> void:
	var panel: MoveHistoryPanel = main.move_history_panel
	var label: Label = main.last_move_label

	_expect("last_entry_text: returns the starting position row", panel.last_entry_text() == "開始局面")
	_expect("last_move_label: shows the starting position", label.text == "開始局面")

	panel.add_move(1, _make_record(main), null)
	_expect("last_entry_text: prefixes a move row with its move count", panel.last_entry_text() == "1 ▲７六歩")
	_expect("last_move_label: shows the move", label.text == "1 ▲７六歩")

	panel.add_ending(2, GameEnding.Type.RESIGNATION, true)
	_expect("last_entry_text: omits the move count for a game-end row", panel.last_entry_text() == "△投了")

	panel.remove_last_move()
	panel.add_ending(2, GameEnding.Type.CHECKMATE, true)
	_expect("last_entry_text: shows the checkmate text for a checkmate row", panel.last_entry_text() == "詰み")

	var first := _make_record(main)
	var gote_pawn: PieceState = main.game_state.get_piece(2, 2)
	var recapture := MoveRecord.new(gote_pawn, 2, 2, 2, 5)
	_expect("format_move_notation: uses the same-square notation for a move to the previous destination", MoveHistoryPanel.format_move_notation(recapture, first) == "△同　歩")

	panel.remove_last_move()
	_expect("last_move_label: reverts to the previous row when the last row is removed", label.text == "1 ▲７六歩")

	panel.clear()
	_expect("last_entry_text: returns an empty string right after clear", panel.last_entry_text() == "")
	_expect("last_move_label: is empty right after clear", label.text == "")

	panel.add_game_start(0)


func _check_rows(main: Node2D) -> void:
	var panel: MoveHistoryPanel = main.move_history_panel
	panel.add_move(1, _make_record(main), null)
	panel.add_move(2, _make_record(main), null)
	var rows := panel.history_list.get_children()
	_expect("move history: marks the last row as the current move", rows[-1].theme_type_variation == &"HistoryRowCurrent")
	_expect("move history: does not mark rows before the last row as the current move", rows[0].theme_type_variation == &"HistoryRow" and rows[-2].theme_type_variation == &"HistoryRow")
	_expect("move history: makes rows ignore input and pass it to the scroll container", rows[-1].mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_expect("move history: draws the move count in the SubLabel style", rows[-1].find_children("*", "Label", true, false)[0].theme_type_variation == &"SubLabel")
	await process_frame
	_expect("move history: stretches rows to the full width of the scroll container", is_equal_approx(rows[-1].size.x, panel.history_scroll.size.x))
	panel.remove_last_move()
	_expect("move history: marks the previous row as the current move when the last row is removed", panel.history_list.get_children()[-1].theme_type_variation == &"HistoryRowCurrent")
	_expect("move history: assigns a theme", panel.theme != null)
	panel.remove_last_move()

	panel.add_move(123, _make_record(main), null)
	var longest: Control = panel.history_list.get_children()[-1]
	longest.get_child(0).get_child(1).text = "▲同　成銀"
	var scroll_bar_width := panel.history_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	_expect("move history: fits the longest row within the width minus the vertical scroll bar", longest.get_combined_minimum_size().x <= panel.history_scroll.size.x - scroll_bar_width)
	panel.remove_last_move()


func _check_scroll(main: Node2D) -> void:
	var panel: MoveHistoryPanel = main.move_history_panel
	var bar: VScrollBar = panel.history_scroll.get_v_scroll_bar()
	var record := _make_record(main)

	panel.visible = false
	for i in range(60):
		panel.add_move(i + 1, record, null)
	panel.visible = true
	panel.scroll_to_latest()
	await process_frame
	await process_frame
	_expect("scroll_to_latest: scrolls to the bottom when shown after rows were added while hidden", bar.max_value > bar.page and bar.value >= bar.max_value - bar.page - 1.0)

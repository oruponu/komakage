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
	await _check_row_motion(main)
	await _check_expanded_rows(main)

	main.queue_free()
	await process_frame

	print("== history_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _check_expanded_rows(main: Node2D) -> void:
	var panel: MoveHistoryPanel = main.move_history_panel
	var pitch := MoveHistoryPanel.ROW_HEIGHT + panel.history_list.get_theme_constant("separation")
	for view in [Vector2(1600, 900), Vector2(1600, 955), Vector2(720, 1280), Vector2(720, 1558)]:
		main.layout.apply(view.y > view.x, view)
		panel.clear()
		panel.add_game_start(0)
		for index in range(1, 19):
			panel.add_move(index, _make_record(main), null)
		main.layout.set_history_open(true)
		for frame in 3:
			await process_frame
		var bar := panel.history_scroll.get_v_scroll_bar()
		_expect("%s: first and last rows complete at 18 moves" % view, _whole_latest_rows(bar, pitch))
		if view == Vector2(1600, 900):
			_expect("desktop: entries 4 through 18 fit completely", int(bar.value) == 4 * pitch and int(bar.page) == panel.rows_height(15))
		for index in range(19, 65):
			panel.add_move(index, _make_record(main), null)
		for frame in 3:
			await process_frame
		_expect("%s: first and last rows complete at 64 moves" % view, _whole_latest_rows(bar, pitch))
		main.layout.close_overlay()
		await process_frame


func _whole_latest_rows(bar: VScrollBar, pitch: int) -> bool:
	return is_zero_approx(fmod(bar.value, pitch)) and is_equal_approx(bar.value + bar.page, bar.max_value)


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
	_expect("last_entry_text: prefixes a move row with its move count", panel.last_entry_text() == "1手目　▲７六歩")
	_expect("last_move_label: shows the move", label.text == "1手目　▲７六歩")

	var notified: Array[int] = []
	var on_changed := func() -> void: notified.append(panel.heading_move_count())
	panel.entries_changed.connect(on_changed)
	panel.add_ending(2, GameEnding.Type.RESIGNATION, true)
	panel.entries_changed.disconnect(on_changed)
	_expect("move history: the heading count is already correct when the ending is announced", notified == [1])
	_expect("last_entry_text: omits the move count for a game-end row", panel.last_entry_text() == "△投了")

	_expect("move history: the heading counts only moves after the game ends", panel.heading_move_count() == 1)

	panel.remove_last_move()
	_expect("move history: the heading counts the last move", panel.heading_move_count() == 1)
	panel.add_ending(2, GameEnding.Type.CHECKMATE, true)
	_expect("last_entry_text: shows the checkmate text for a checkmate row", panel.last_entry_text() == "詰み")

	var first := _make_record(main)
	var gote_pawn: PieceState = main.game_state.get_piece(2, 2)
	var recapture := MoveRecord.new(gote_pawn, 2, 2, 2, 5)
	_expect("format_move_notation: uses the same-square notation for a move to the previous destination", MoveHistoryPanel.format_move_notation(recapture, first) == "△同　歩")

	panel.remove_last_move()
	_expect("last_move_label: reverts to the previous row when the last row is removed", label.text == "1手目　▲７六歩")

	panel.clear()
	_expect("last_entry_text: returns an empty string right after clear", panel.last_entry_text() == "")
	_expect("move history: the heading count is 0 right after clear", panel.heading_move_count() == 0)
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


func _check_row_motion(main: Node2D) -> void:
	var panel: MoveHistoryPanel = main.move_history_panel
	var bar: VScrollBar = panel.history_scroll.get_v_scroll_bar()
	var record := _make_record(main)

	panel.add_move(61, record, null)
	_expect("move history: shows a row at once without animation", is_equal_approx(_last_row(panel).modulate.a, 1.0))
	await process_frame
	await process_frame

	panel.add_move(62, record, null, true)
	var row := _last_row(panel)
	_expect("move history: adds an animated row fully transparent", is_zero_approx(row.modulate.a) and panel._row_tween.is_valid())
	panel._row_tween.custom_step(MoveHistoryPanel.FADE_SEC - 0.02)
	_expect("move history: is still fading the row in just before 0.2 s", row.modulate.a > 0.0 and row.modulate.a < 1.0)
	panel._row_tween.custom_step(0.02)
	_expect("move history: fades the row in over 0.2 s", is_equal_approx(row.modulate.a, 1.0))
	await process_frame
	var bottom := bar.max_value - bar.page
	_expect("scroll_to_latest: starts scrolling toward the new row", _is_running(panel._scroll_tween) and bar.value < bottom - 1.0)
	if _is_running(panel._scroll_tween):
		panel._scroll_tween.custom_step(MoveHistoryPanel.SCROLL_SEC)
	_expect("scroll_to_latest: reaches the new row in 0.2 s", bar.value >= bottom - 1.0)

	panel.add_move(63, record, null, true)
	panel._row_tween.custom_step(MoveHistoryPanel.FADE_SEC)
	await process_frame
	panel.scroll_to_latest()
	await process_frame
	_expect("scroll_to_latest: stops a running scroll and jumps to the bottom when called without animation", not _is_running(panel._scroll_tween) and bar.value >= bar.max_value - bar.page - 1.0)

	var previous := _last_row(panel)
	panel.add_move(64, record, null, true)
	panel.remove_last_move()
	_expect("move history: keeps the previous row shown when a fading row is removed", _last_row(panel) == previous and is_equal_approx(previous.modulate.a, 1.0))
	await process_frame

	panel.add_ending(64, GameEnding.Type.RESIGNATION, true, true)
	_expect("move history: fades the ending row in when animated", is_zero_approx(_last_row(panel).modulate.a))
	panel.remove_last_move()
	await process_frame

	panel.add_move(64, record, null, true)
	var fading := _last_row(panel)
	panel._row_tween.custom_step(0.1)
	panel.add_ending(65, GameEnding.Type.RESIGNATION, true, true)
	var fading_tween: Tween = fading.get_meta("fade_tween")
	_expect("move history: keeps fading the previous row when another row is added", fading.modulate.a > 0.0 and fading.modulate.a < 1.0 and fading_tween.is_valid())
	panel.remove_last_move()
	_expect("move history: keeps fading the remaining row when the newest row is removed mid-fade", _last_row(panel) == fading and fading.modulate.a > 0.0 and fading.modulate.a < 1.0 and fading_tween.is_valid())
	fading_tween.custom_step(MoveHistoryPanel.FADE_SEC)
	_expect("move history: finishes the remaining row's fade", is_equal_approx(fading.modulate.a, 1.0))
	panel.remove_last_move()
	await process_frame

	panel.visible = false
	panel.add_move(64, record, null, true)
	_expect("move history: shows a row at once when the panel is hidden", is_equal_approx(_last_row(panel).modulate.a, 1.0))
	panel.visible = true
	panel.remove_last_move()
	await process_frame


func _last_row(panel: MoveHistoryPanel) -> Control:
	return panel.history_list.get_children()[-1]


func _is_running(tween: Tween) -> bool:
	return tween != null and tween.is_valid()

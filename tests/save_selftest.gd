extends SceneTree


const SAVE_PATH = "user://save_selftest.json"
const SENTE_MATED_MOVES = '[{"from_col":4,"from_row":8,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":3,"to_row":7},{"from_col":6,"from_row":2,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":6,"to_row":3},{"from_col":3,"from_row":6,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":3,"to_row":5},{"from_col":2,"from_row":0,"is_drop":false,"is_promotion":false,"piece_type":4,"to_col":2,"to_row":1},{"from_col":7,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":1,"to_col":8,"to_row":7},{"from_col":1,"from_row":2,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":1,"to_row":3},{"from_col":1,"from_row":6,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":1,"to_row":5},{"from_col":1,"from_row":3,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":1,"to_row":4},{"from_col":3,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":2,"to_row":7},{"from_col":1,"from_row":4,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":1,"to_row":5},{"from_col":6,"from_row":8,"is_drop":false,"is_promotion":false,"piece_type":4,"to_col":7,"to_row":7},{"from_col":1,"from_row":5,"is_drop":false,"is_promotion":true,"piece_type":7,"to_col":1,"to_row":6},{"from_col":2,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":3,"to_row":7},{"from_col":1,"from_row":6,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":1,"to_row":7},{"from_col":3,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":4,"to_row":7},{"from_col":1,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":7,"to_col":0,"to_row":8},{"from_col":4,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":3,"to_row":6},{"from_col":-1,"from_row":-1,"is_drop":true,"is_promotion":false,"piece_type":2,"to_col":0,"to_row":3},{"from_col":3,"from_row":6,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":2,"to_row":7},{"from_col":1,"from_row":1,"is_drop":false,"is_promotion":true,"piece_type":1,"to_col":1,"to_row":8},{"from_col":2,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":3,"to_row":7},{"from_col":-1,"from_row":-1,"is_drop":true,"is_promotion":false,"piece_type":6,"to_col":3,"to_row":6},{"from_col":3,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":4,"to_row":7},{"from_col":3,"from_row":6,"is_drop":false,"is_promotion":true,"piece_type":6,"to_col":3,"to_row":8},{"from_col":4,"from_row":7,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":3,"to_row":8},{"from_col":-1,"from_row":-1,"is_drop":true,"is_promotion":false,"piece_type":3,"to_col":2,"to_row":7},{"from_col":3,"from_row":8,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":4,"to_row":8},{"from_col":1,"from_row":8,"is_drop":false,"is_promotion":false,"piece_type":1,"to_col":2,"to_row":8},{"from_col":4,"from_row":8,"is_drop":false,"is_promotion":false,"piece_type":0,"to_col":5,"to_row":7},{"from_col":2,"from_row":8,"is_drop":false,"is_promotion":false,"piece_type":1,"to_col":5,"to_row":8}]'
const START_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1"


var _failures := 0


func _initialize() -> void:
	root.get_node("GameConfig").save_path = SAVE_PATH

	_check_settings_from_saved()
	await _check_save_settings()
	await _check_save_and_restore()
	await _check_restore_with_hand()
	await _check_restore_after_drop()
	await _check_restore_then_move()
	await _check_restore_ended_game()
	await _check_restore_after_undoing_resignation()
	await _check_restore_while_mated()
	await _check_check_marks()
	await _check_countercheck()
	await _check_mate_by_move()
	await _check_ai_mated()
	await _check_invalid_save()
	await _check_new_game_clears_save()
	await _check_restore_level()
	await _check_restore_save_without_level()
	await _check_restore_ended_game_keeps_level()
	await _check_new_game_saves_level()
	await _check_cancel_new_game_keeps_level()
	await _check_restore_ai_first()
	await _check_undo_ai_first()
	await _check_human_game()
	await _check_human_mated()
	await _check_resign_winners()
	await _check_sennichite_each_mode()
	await _check_ending_text_side()
	await _check_restore_unflips()
	await _check_new_game_unflips()
	await _check_new_game_ai_second()
	await _check_cancel_new_game_keeps_settings()
	await _check_promotion_highlight()
	await _check_new_game_emphasis()
	await _check_turn_card_handoff()

	DirAccess.remove_absolute(SAVE_PATH)
	print("== save_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _start_main() -> Node2D:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame
	return main


func _finish_main(main: Node2D) -> void:
	main.engine_worker.stop()
	var deadline := Time.get_ticks_msec() + 10000
	while main.engine_worker._thread != null and Time.get_ticks_msec() < deadline:
		await process_frame
	main.queue_free()
	for i in 10:
		await process_frame


func _write_save(data: Variant) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(data if data is String else JSON.stringify(data))
	file.close()


func _read_save() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return data if data is Dictionary else {}


func _write_game(moves: Array, settings: Dictionary) -> void:
	var data := {"version": 1, "moves": moves, "ending": {}}
	data.merge(settings)
	_write_save(data)


func _rook_shuffle(first_is_sente: bool, count: int) -> Array:
	var sente_out := _move(7, 7, 6, 7, PieceState.Type.ROOK)
	var gote_out := _move(1, 1, 2, 1, PieceState.Type.ROOK)
	var sente_back := _move(6, 7, 7, 7, PieceState.Type.ROOK)
	var gote_back := _move(2, 1, 1, 1, PieceState.Type.ROOK)
	var cycle := [sente_out, gote_out, sente_back, gote_back] if first_is_sente else [gote_out, sente_out, gote_back, sente_back]
	var moves := []
	for i in count:
		moves.append(cycle[i % 4])
	return moves


func _sente_pawn() -> Dictionary:
	return _move(2, 6, 2, 5, PieceState.Type.PAWN)


func _gote_pawn() -> Dictionary:
	return _move(6, 2, 6, 3, PieceState.Type.PAWN)


func _wait_for_dialog(main: Node2D) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while not main.common_dialog.visible and Time.get_ticks_msec() < deadline:
		await process_frame


func _move(from_col: int, from_row: int, to_col: int, to_row: int, piece_type: PieceState.Type, is_promotion: bool = false) -> Dictionary:
	return {
		"from_col": from_col,
		"from_row": from_row,
		"to_col": to_col,
		"to_row": to_row,
		"is_drop": from_col == -1,
		"piece_type": piece_type,
		"is_promotion": is_promotion,
	}


func _check_save_and_restore() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	var main := await _start_main()
	_expect("resume: starts from the starting position when there is no save file", main.sfen_serializer.to_sfen() == START_SFEN)

	var state: PieceState = main.game_state.get_piece(2, 6)
	main._on_move_submitted(state, 2, 5, PromotionMode.Type.FORCE_STAY)
	var deadline := Time.get_ticks_msec() + 10000
	while (main.game_state.move_count < 2 or main.is_ai_thinking) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("save: AI has replied (precondition)", main.game_state.move_count == 2)

	var saved := _read_save()
	_expect("save: saves the moves played", saved.get("moves", []).size() == 2)
	_expect("save: does not save a game ending while the game is in progress", saved.get("ending", {"x": 1}).is_empty())

	var sfen: String = main.sfen_serializer.to_sfen()
	var panel_text: String = main.move_history_panel.last_entry_text()
	await _finish_main(main)

	var restored := await _start_main()
	_expect("resume: starts from the saved position", restored.sfen_serializer.to_sfen() == sfen)
	_expect("resume: restores the played moves", restored.game_state.move_history.size() == 2)
	_expect("resume: restores the MoveHistoryPanel entries", restored.move_history_panel.last_entry_text() == panel_text)
	_expect("resume: shows the last-move highlight", restored.board._last_move_rect != null)
	_expect("resume: shows the origin of the last move once", restored.board._origin_rect != null and restored.board._origin_rect.position == restored.board._cell_top_left(restored.game_state.move_history.back().from_col, restored.game_state.move_history.back().from_row))
	_expect("resume: AI does not think on the human player's turn", not restored.is_ai_thinking)
	_expect("resume: highlights only the sente turn card on the human player's turn", restored.sente_turn_card.is_active and not restored.gote_turn_card.is_active)
	_expect("resume: enables the undo button", not restored.undo_button.disabled)

	restored._undo_to_player_turn()
	_expect("resume: clears the move origin at once on undo", restored.board._origin_rect == null)
	_expect("resume: undo returns to the starting position", restored.sfen_serializer.to_sfen() == START_SFEN)
	_expect("save: removes the undone moves from the save file after undo", _read_save().get("moves", [1]).is_empty())
	await _finish_main(restored)


func _check_restore_with_hand() -> void:
	_write_save({
		"version": 1,
		"moves": [
			_move(2, 6, 2, 5, PieceState.Type.PAWN),
			_move(6, 2, 6, 3, PieceState.Type.PAWN),
			_move(1, 7, 7, 1, PieceState.Type.BISHOP, true),
		],
		"ending": {},
	})
	var main := await _start_main()
	var bishop: PieceState = main.game_state.get_piece(7, 1)
	_expect("resume: restores a promoted piece", bishop != null and bishop.is_promoted and not bishop.is_gote)
	var hand_bishop: PieceState = main.game_state.find_hand_piece(false, PieceState.Type.BISHOP)
	_expect("resume: returns a captured piece to the hand", hand_bishop != null)
	if hand_bishop != null:
		var hand_piece: Piece = main.board_view._node_for(hand_bishop)
		_expect("resume: shows the pieces in hand on the piece stand", hand_piece.get_parent() == main.sente_piece_stand and hand_piece.visible)
	_expect("resume: restores the promoted piece's character", main.board_view._node_for(bishop).shows_back())
	_expect("resume: AI starts thinking on the AI's turn", main.is_ai_thinking)
	_expect("resume: shows the thinking status on only the gote turn card on the AI's turn", main.gote_turn_card.is_active and main.gote_turn_card.status_label.text == "考え中…" and not main.sente_turn_card.is_active)
	main._end_game(GameEnding.Type.RESIGNATION, true)
	_expect("game end: clears the turn-card highlights and status line before the result on the AI's turn", main.common_dialog.visible and not main.sente_turn_card.is_active and not main.gote_turn_card.is_active and not main.gote_turn_card.status_label.visible)
	await _finish_main(main)


func _check_restore_ended_game() -> void:
	_write_save({
		"version": 1,
		"moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN)],
		"ending": {"type": GameEnding.Type.RESIGNATION, "is_sente_win": false},
	})
	var main := await _start_main()
	_expect("resume: ignores a save file with a game ending and starts from the starting position", main.sfen_serializer.to_sfen() == START_SFEN and main.game_state.move_history.is_empty() and main.is_game_active)
	_expect("save: overwrites a save file with a game ending with an empty game", _read_save().get("moves", [1]).is_empty() and _read_save().get("ending", {"x": 1}).is_empty())
	_expect("resume: does not show the ending in the move history for a save file with a game ending", not main.move_history_panel.last_entry_text().contains("投了"))
	await _finish_main(main)


func _check_restore_after_undoing_resignation() -> void:
	_write_save({
		"version": 1,
		"moves": [
			_move(2, 6, 2, 5, PieceState.Type.PAWN),
			_move(6, 2, 6, 3, PieceState.Type.PAWN),
			_move(6, 6, 6, 5, PieceState.Type.PAWN),
			_move(2, 2, 2, 3, PieceState.Type.PAWN),
		],
		"ending": {},
	})
	var main := await _start_main()
	main._end_game(GameEnding.Type.RESIGNATION, false)
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("save: saves the resignation result (precondition)", not _read_save().get("ending", {}).is_empty())
	main._undo_to_player_turn()
	_expect("undo: restores the sente turn card highlight after resigning", main.sente_turn_card.is_active)
	_expect("save: removes the game ending from the save file on undo after resigning", _read_save().get("ending", {"x": 1}).is_empty() and _read_save().get("moves", []).size() == 2)
	await _finish_main(main)

	var restored := await _start_main()
	_expect("resume: continues a game that was undone after resigning", restored.game_state.move_count == 2 and restored.is_game_active)
	await _finish_main(restored)


func _check_invalid_save() -> void:
	_write_save({
		"version": 1,
		"moves": [_move(2, 6, 2, 3, PieceState.Type.PAWN)],
		"ending": {},
	})
	var main := await _start_main()
	_expect("resume: ignores a save file with an illegal move and starts from the starting position", main.sfen_serializer.to_sfen() == START_SFEN and main.game_state.move_history.is_empty())
	await _finish_main(main)

	_write_save("{broken")
	main = await _start_main()
	_expect("resume: ignores an unreadable save file and starts from the starting position", main.sfen_serializer.to_sfen() == START_SFEN)
	await _finish_main(main)


func _check_new_game_clears_save() -> void:
	_write_save({
		"version": 1,
		"moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN), _move(6, 2, 6, 3, PieceState.Type.PAWN)],
		"ending": {},
	})
	var main := await _start_main()
	main._reset_game(MatchSettings.new())
	await process_frame
	_expect("save: clears the saved moves on new game", _read_save().get("moves", [1]).is_empty())
	await _finish_main(main)


func _check_restore_while_mated() -> void:
	var moves: Array = JSON.parse_string(SENTE_MATED_MOVES)
	_write_save({"version": 1, "moves": moves, "ending": {}})
	var main := await _start_main()
	_expect("resume: shows the checkmate prompt when the side to move is mated", main.common_dialog.visible and main.common_dialog.message_label.text.contains("詰まされました"))
	_expect("resume: styles the Yes button of the checkmate prompt as DangerButton", main.common_dialog.yes_button.theme_type_variation == &"DangerButton")
	_expect("resume: assigns a theme to the dialog", main.common_dialog.overlay.theme != null)
	_expect("resume: keeps the sente turn card highlight during the checkmate prompt", main.sente_turn_card.is_active)
	_expect("resume: highlights the checked square of the side to move even when mated", main.board._check_fill != null and main.board._check_fill.position == Vector2(350, 490))
	_expect("resume: skips both seals when resuming a mated position", main.board._check_seal == null or not main.board._check_seal.visible)

	main.common_dialog._on_no_pressed()
	await process_frame
	_expect("resume: choosing undo in the checkmate prompt goes back to the human player's turn", main.game_state.move_count == moves.size() - 2 and main.is_game_active)
	await _finish_main(main)

	_write_save({"version": 1, "moves": moves, "ending": {}})
	main = await _start_main()
	main.common_dialog._on_yes_pressed()
	await process_frame
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("resume: choosing resign in the checkmate prompt ends the game", not main.is_game_active)
	_expect("resume: choosing resign in the checkmate prompt clears both turn cards' highlights and status lines", not main.sente_turn_card.is_active and not main.gote_turn_card.is_active and not main.sente_turn_card.status_label.visible and not main.gote_turn_card.status_label.visible)
	_expect("save: saves the result of choosing resign in the checkmate prompt", _read_save().get("ending", {}).get("is_sente_win", true) == false)
	_expect("save: records a checkmate when resign is chosen in the checkmate prompt", _read_save().get("ending", {}).get("type") == GameEnding.Type.CHECKMATE)
	await _finish_main(main)


func _check_check_marks() -> void:
	var check_moves: Array = [
		_move(2, 6, 2, 5, PieceState.Type.PAWN),
		_move(6, 2, 6, 3, PieceState.Type.PAWN),
		_move(1, 7, 6, 2, PieceState.Type.BISHOP, true),
	]
	_write_save({"version": 1, "moves": check_moves, "ending": {}})
	var main := await _start_main()
	main.engine_worker.stop()
	_expect("resume: highlights the checked square of the side to move in check", main.board._check_fill != null and main.board._check_fill.position == Vector2(280, 0))
	var seal: CheckSeal = main.board._check_seal
	_expect("resume: restores the resting check mark without replaying the press", seal != null and seal.visible and not seal.is_playing() and seal.scale.is_equal_approx(Vector2.ONE * 0.8))
	_expect("resume: places the mark below the checked gote's far stand", seal != null and seal.global_position.is_equal_approx(main.gote_piece_stand.position + Vector2(159, 242)))
	await _finish_main(main)

	_write_game(check_moves, {"player_is_gote": true})
	main = await _start_main()
	seal = main.board._check_seal
	_expect("flipped: places the mark above the checked gote's near stand", seal != null and seal.global_position.is_equal_approx(main.gote_piece_stand.position + Vector2(159, -64)))
	main.layout.apply(true, Vector2(720, 1558))
	_expect("portrait: moves the resting mark to the checked player's row", seal != null and seal.global_position.is_equal_approx(main.gote_turn_card.position + Vector2(391, 32)) and seal.scale.is_equal_approx(Vector2.ONE * 0.92))
	main.layout.apply(false, Vector2(1920, 900))
	_expect("wide: keeps the resting mark with the shifted stand without replaying it", seal != null and seal.visible and not seal.is_playing() and seal.global_position.is_equal_approx(main.gote_piece_stand.position + Vector2(159, -64)) and seal.scale.is_equal_approx(Vector2.ONE * 0.8))
	main._reset_game(MatchSettings.new())
	_expect("new game: clears a resting check mark", seal != null and not seal.visible)
	await _finish_main(main)

	_write_save({"version": 1, "moves": check_moves + [_move(7, 0, 6, 2, PieceState.Type.KNIGHT)], "ending": {}})
	main = await _start_main()
	_expect("resume: does not highlight the checked square once the check is escaped", main.board._check_fill == null)
	main._undo_last_move()
	_expect("undo: highlights the checked square when going back to a position in check", main.board._check_fill != null and main.board._check_fill.position == Vector2(280, 0))
	seal = main.board._check_seal
	_expect("undo: restores the check mark without replaying it", seal != null and seal.visible and not seal.is_playing())
	main._undo_last_move()
	_expect("undo: removes the resting mark when undoing the checking move", seal != null and not seal.visible)
	await _finish_main(main)

	_write_save({"version": 1, "moves": check_moves.slice(0, 2), "ending": {}})
	main = await _start_main()
	await main._on_move_submitted(main.game_state.get_piece(1, 7), 6, 2, PromotionMode.Type.FORCE_PROMOTE)
	main.engine_worker.stop()
	_expect("move submission: shows the check mark when giving check", main.board.is_check_seal_playing())
	main._undo_last_move()
	_expect("undo: clears the check mark", not main.board.is_check_seal_playing() and not main.board._check_seal.visible)
	await _finish_main(main)

	_write_game(check_moves.slice(0, 2), {"opponent": 1})
	main = await _start_main()
	await main._on_move_submitted(main.game_state.get_piece(1, 7), 6, 2, PromotionMode.Type.FORCE_PROMOTE)
	_expect("move submission: shows the check mark when giving check in a two-player game", main.board.is_check_seal_playing())
	seal = main.board._check_seal
	_expect("two-player: puts the mark below the checked player's stand", seal.global_position.is_equal_approx(main.gote_piece_stand.position + Vector2(159, 242)))
	main.input_controller.handle_tap(Vector2i(7, 0), main.game_state.get_piece(7, 0), true)
	await create_timer(0.15).timeout
	_expect("piece selection: keeps the check mark visible", seal.visible)
	_expect("piece selection: keeps the checked square highlighted", main.board._check_fill != null and main.board._check_fill.position == Vector2(280, 0))
	main.layout.apply(true, Vector2(720, 1280))
	await create_timer(0.90).timeout
	var checked_at: Vector2 = main.gote_turn_card.position + Vector2(391, 32)
	_expect("portrait: keeps the mark on the far row after canceling selection and settling", seal.visible and seal.global_position.is_equal_approx(checked_at) and seal.scale.is_equal_approx(Vector2.ONE * 0.92))
	await main._on_move_submitted(main.game_state.get_piece(7, 0), 6, 2, PromotionMode.Type.FORCE_STAY)
	_expect("escape: fades on the previous player's row, not the next player's", seal.visible and seal.global_position.is_equal_approx(checked_at) and main.board._check_fill == null)
	_expect("escape: keeps the notation off the fading mark", not main.last_move_label.visible)
	await create_timer(0.15).timeout
	_expect("escape: clears the mark once the knight has taken the checking piece", not seal.visible)
	_expect("escape: shows the new notation as soon as the mark disappears", main.last_move_label.visible and main.last_move_label.text.contains("4手目"))
	main._undo_last_move()
	await main._on_move_submitted(main.game_state.get_piece(7, 0), 6, 2, PromotionMode.Type.FORCE_STAY)
	main._undo_last_move()
	_expect("escape: interrupting the fade with undo restores both rows", seal.visible and main.last_move_label.visible and main.last_move_label.text.contains("3手目"))
	await _finish_main(main)

	_write_save({"version": 1, "moves": check_moves.slice(0, 2), "ending": {}})
	main = await _start_main()
	await main._on_move_submitted(main.game_state.get_piece(1, 7), 6, 2, PromotionMode.Type.FORCE_PROMOTE)
	main.engine_worker.stop()
	main._on_search_completed(_move(7, 0, 6, 2, PieceState.Type.KNIGHT))
	_expect("AI move: hides the thinking status when the piece starts moving", main.gote_turn_card.is_active and not main.gote_turn_card.status_label.visible)
	await create_timer(0.15).timeout
	_expect("AI move: keeps the mark until the reply lands", main.board._check_seal.visible)
	var deadline := Time.get_ticks_msec() + 10000
	while main.is_ai_thinking and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("AI move: shows the your-turn status on the sente turn card after the move", main.sente_turn_card.status_label.visible and main.sente_turn_card.status_label.text == "手番" and not main.gote_turn_card.is_active)
	await create_timer(0.15).timeout
	_expect("AI move: clears the mark after escaping check", not main.board._check_seal.visible)
	await _finish_main(main)


func _check_countercheck() -> void:
	# Gote's rook takes the checking dragon and checks Sente in turn.
	_write_game([
		_move(4, 6, 4, 5, PieceState.Type.PAWN),
		_move(4, 2, 4, 3, PieceState.Type.PAWN),
		_move(7, 7, 4, 7, PieceState.Type.ROOK),
		_move(1, 1, 5, 1, PieceState.Type.ROOK),
		_move(4, 5, 4, 4, PieceState.Type.PAWN),
		_move(4, 3, 4, 4, PieceState.Type.PAWN),
		_move(4, 7, 4, 4, PieceState.Type.ROOK),
		_move(5, 0, 4, 1, PieceState.Type.GOLD),
		_move(4, 4, 4, 1, PieceState.Type.ROOK, true),
	], {"opponent": MatchSettings.Opponent.HUMAN})
	var main := await _start_main()
	var seal: CheckSeal = main.board._check_seal
	var far: Vector2 = main.gote_piece_stand.position + Vector2(159, 242)
	var near: Vector2 = main.sente_piece_stand.position + Vector2(159, -64)
	_expect("countercheck: gote starts in check", seal.visible and seal.global_position.is_equal_approx(far))
	await main._on_move_submitted(main.game_state.get_piece(5, 1), 4, 1, PromotionMode.Type.FORCE_STAY)
	_expect("countercheck: presses the same mark on sente's side", seal.visible and seal.is_playing() and seal.global_position.is_equal_approx(near))
	main._undo_last_move()
	_expect("countercheck: undo restores the resting mark on gote's side", seal.visible and not seal.is_playing() and seal.global_position.is_equal_approx(far))
	await _finish_main(main)


func _check_mate_by_move() -> void:
	var moves: Array = JSON.parse_string(SENTE_MATED_MOVES)
	var last: Dictionary = moves.pop_back()
	_write_save({"version": 1, "moves": moves, "ending": {}})
	var main := await _start_main()
	main.engine_worker.stop()
	var state: PieceState = main.game_state.find_hand_piece(true, int(last.piece_type)) if last.is_drop else main.game_state.get_piece(int(last.from_col), int(last.from_row))
	var mode := PromotionMode.Type.FORCE_PROMOTE if last.is_promotion else PromotionMode.Type.FORCE_STAY
	await main._on_move_submitted(state, int(last.to_col), int(last.to_row), mode)
	_expect("move submission: highlights the opponent's checked square when delivering checkmate", main.board._check_fill != null and main.board._check_fill.position == Vector2(350, 490))
	_expect("move submission: shows the checkmate mark before the result when delivering checkmate", main.board.is_check_seal_playing() and main.board._check_seal._characters == CheckSeal.CHECKMATE_CHARACTERS and not main.common_dialog.visible)
	_expect("checkmate: appears above the mated sente's near stand", main.board._check_seal.global_position.is_equal_approx(main.sente_piece_stand.position + Vector2(159, -64)))
	main.layout.apply(true, Vector2(540, 960))
	_expect("checkmate: follows the mated player's row on rotation", main.board._check_seal.global_position.is_equal_approx(main.sente_turn_card.position + Vector2(391, 32)))
	await _wait_for_dialog(main)
	_expect("move submission: shows the checkmate prompt after the mark fades even if the layout changes", main.common_dialog.visible and main.common_dialog.message_label.text.contains("詰まされました") and not main.board.is_check_seal_playing())
	main.layout.apply(false, Vector2(1600, 900))
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("game end: records a checkmate when the mated human resigns against the AI", main._ending.get("type") == GameEnding.Type.CHECKMATE)
	main.layout.apply(true, Vector2(720, 1280))
	_expect("game end: shows the checkmate text beside the mated human after rotating to portrait", _is_last_move_beside(main, main.sente_turn_card))
	main.common_dialog._on_yes_pressed()
	await process_frame
	await _finish_main(main)


func _check_ai_mated() -> void:
	var moves: Array = JSON.parse_string(SENTE_MATED_MOVES)
	var last: Dictionary = moves.pop_back()
	_write_game(moves, {"opponent": 0, "player_is_gote": true})
	var main := await _start_main()
	main.engine_worker.stop()
	var state: PieceState = main.game_state.get_piece(int(last.from_col), int(last.from_row))
	await main._on_move_submitted(state, int(last.to_col), int(last.to_row), PromotionMode.Type.FORCE_STAY)
	var saved_during_mark := _read_save()
	_expect("save: saves the mating move without a game ending while the checkmate mark is shown", saved_during_mark.get("moves", []).size() == 30 and saved_during_mark.get("ending", {"x": 1}).is_empty())
	_expect("move submission: disables every button while the checkmate mark is shown", main.is_presenting_ending and main.undo_button.disabled and main.hint_button.disabled and main.resign_button.disabled and main.new_game_button.disabled)
	_expect("checkmate: appears below the mated AI's far stand when flipped", main.board._check_seal.global_position.is_equal_approx(main.sente_piece_stand.position + Vector2(159, 242)))
	main._unhandled_input(_click_on(main, Vector2i(5, 7)))
	_expect("move submission: ignores board taps while the checkmate mark is shown", main.input_controller.holding_state() == null and main.board.is_check_seal_playing())
	_expect("move submission: hides the thinking status of the mated AI while the checkmate mark is shown", main.sente_turn_card.is_active and not main.sente_turn_card.status_label.visible)
	main.layout.apply(true, Vector2(720, 1280))
	_expect("checkmate: keeps the last move beside the mating side while the mark is shown", main.last_move_label.text.contains("30手目") and _is_last_move_beside(main, main.gote_turn_card))
	await _wait_for_dialog(main)
	_expect("game end: shows the checkmate result without a prompt when the AI is mated", main.common_dialog.message_label.text == "30手目 △４九龍で詰み\nあなたの勝ち")
	_expect("game end: records a checkmate as a gote win when the AI is mated", main._ending.get("type") == GameEnding.Type.CHECKMATE and main._ending.get("is_sente_win") == false)
	_expect("game end: shows the checkmate row in the move history when the AI is mated", main.move_history_panel.last_entry_text() == "詰み")
	_expect("game end: shows the checkmate text beside the mated AI when flipped", _is_last_move_beside(main, main.sente_turn_card))
	main.common_dialog._on_yes_pressed()
	await process_frame
	main._on_undo_button_pressed()
	_expect("undo: removes the checkmate from the move history and the save file", main.move_history_panel.last_entry_text() != "詰み" and _read_save().get("ending", {"x": 1}).is_empty() and main.is_game_active)
	await _finish_main(main)

	_write_save(saved_during_mark)
	main = await _start_main()
	await _wait_for_dialog(main)
	_expect("resume: ends the game as checkmate without the mark when the AI is mated", main._ending.get("type") == GameEnding.Type.CHECKMATE and not main.board.is_check_seal_playing())
	main.common_dialog._on_yes_pressed()
	await process_frame
	await _finish_main(main)


func _click_on(main: Node2D, coord: Vector2i) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = main.board.get_global_transform_with_canvas() * main.board.cell_to_position(coord.x, coord.y)
	return event


func _check_restore_level() -> void:
	_write_save({"version": 1, "moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN)], "ending": {}, "level": 2})
	var main := await _start_main()
	_expect("resume: starts with the saved strength", main.settings.ai_level == AiLevel.Level.WEAK and main.engine_worker.ai_level == AiLevel.Level.WEAK)
	_expect("resume: shows the saved weak level on the gote turn card", main.gote_turn_card.level_label.text == "よわい")
	await _finish_main(main)


func _check_restore_save_without_level() -> void:
	_write_save({"version": 1, "moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN)], "ending": {}})
	var main := await _start_main()
	_expect("resume: starts at the strong level for a save file without a strength", main.settings.ai_level == AiLevel.Level.STRONG and main.gote_turn_card.level_label.text == "つよい")
	_expect("resume: restores the played moves from a save file without a strength", main.game_state.move_history.size() == 1)
	await _finish_main(main)


func _check_restore_ended_game_keeps_level() -> void:
	_write_save({
		"version": 1,
		"moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN)],
		"ending": {"type": GameEnding.Type.RESIGNATION, "is_sente_win": false},
		"level": 1,
	})
	var main := await _start_main()
	_expect("resume: keeps the strength from a save file with a game ending", main.settings.ai_level == AiLevel.Level.NORMAL)
	_expect("save: keeps the strength when overwriting a save file with a game ending", _read_save().get("level") == 1)
	await _finish_main(main)


func _check_new_game_saves_level() -> void:
	_write_save({"version": 1, "moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN)], "ending": {}, "level": 0})
	var main := await _start_main()
	main._on_new_game_button_pressed()
	main.common_dialog.choice_button(2, 2).button_pressed = true
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("save: saves the strength chosen for a new game", _read_save().get("level") == 2 and _read_save().get("moves", [1]).is_empty())
	_expect("new game: AI searches at the chosen strength and shows it on the gote turn card", main.settings.ai_level == AiLevel.Level.WEAK and main.engine_worker.ai_level == AiLevel.Level.WEAK and main.gote_turn_card.level_label.text == "よわい")
	await _finish_main(main)


func _check_cancel_new_game_keeps_level() -> void:
	_write_save({"version": 1, "moves": [_move(2, 6, 2, 5, PieceState.Type.PAWN)], "ending": {}, "level": 1})
	var main := await _start_main()
	main._on_new_game_button_pressed()
	_expect("new game: opens the dialog with the current strength button pressed", main.common_dialog.choice_button(2, 1).button_pressed)
	main.common_dialog.choice_button(2, 2).button_pressed = true
	main.common_dialog._on_no_pressed()
	await process_frame
	_expect("new game: No button keeps the strength", main.settings.ai_level == AiLevel.Level.NORMAL and _read_save().get("level") == 1)
	_expect("new game: No button keeps the moves played", main.game_state.move_history.size() == 1)
	main._on_new_game_button_pressed()
	main.common_dialog._on_no_pressed()
	main._on_new_game_button_pressed()
	_expect("new game: new game button opens the dialog while the dialog is closing after No", main.common_dialog.is_open)
	main.common_dialog._on_no_pressed()
	await _finish_main(main)


func _check_settings_from_saved() -> void:
	var defaults := MatchSettings.from_saved({})
	_expect("from_saved: reads missing fields as vs-AI mode, sente and the strong level", defaults.opponent == MatchSettings.Opponent.AI and not defaults.player_is_gote and defaults.ai_level == AiLevel.Level.STRONG)
	var saved := MatchSettings.from_saved({"opponent": 1.0, "player_is_gote": true, "level": 2})
	_expect("from_saved: reads the saved opponent, player side and strength as is", saved.opponent == MatchSettings.Opponent.HUMAN and saved.player_is_gote and saved.ai_level == AiLevel.Level.WEAK)
	var broken_opponent := MatchSettings.from_saved({"opponent": "x", "player_is_gote": true, "level": 1})
	_expect("from_saved: falls back to vs-AI mode for an invalid opponent and keeps the other fields", broken_opponent.opponent == MatchSettings.Opponent.AI and broken_opponent.player_is_gote and broken_opponent.ai_level == AiLevel.Level.NORMAL)
	var broken_side := MatchSettings.from_saved({"opponent": 1, "player_is_gote": "yes"})
	_expect("from_saved: falls back to sente for an invalid player side and keeps the other fields", broken_side.opponent == MatchSettings.Opponent.HUMAN and not broken_side.player_is_gote)
	_expect("from_saved: reads an out-of-range or fractional opponent as vs-AI mode", MatchSettings.from_saved({"opponent": 2}).opponent == MatchSettings.Opponent.AI and MatchSettings.from_saved({"opponent": 0.5}).opponent == MatchSettings.Opponent.AI)
	_expect("to_saved: round-trips through from_saved to the same settings", MatchSettings.from_saved(saved.to_saved()).to_saved() == saved.to_saved())
	_expect("is_ai_side: returns true only for gote when the human player is sente", defaults.is_ai_side(true) and not defaults.is_ai_side(false))
	_expect("is_board_flipped: returns false when the human player is sente", not defaults.is_board_flipped())
	var ai_first := MatchSettings.from_saved({"player_is_gote": true})
	_expect("is_ai_side: returns true only for sente when the human player is gote", ai_first.is_ai_side(false) and not ai_first.is_ai_side(true))
	_expect("is_board_flipped: returns true when the human player is gote", ai_first.is_board_flipped())
	_expect("is_ai_side: returns false for both sides in two-player mode", not saved.is_ai_side(false) and not saved.is_ai_side(true))
	_expect("is_board_flipped: returns false in two-player mode", not saved.is_board_flipped())


func _check_save_settings() -> void:
	_write_save({"version": 1, "moves": [], "ending": {}, "opponent": 1, "player_is_gote": true, "level": 2})
	var main := await _start_main()
	main._save_game()
	var data := _read_save()
	_expect("save: saves the opponent, player side and strength", data.get("opponent") == 1 and data.get("player_is_gote") == true and data.get("level") == 2)
	await _finish_main(main)


func _check_restore_ai_first() -> void:
	_write_game([], {"opponent": 0, "player_is_gote": true})
	var main := await _start_main()
	var deadline := Time.get_ticks_msec() + 10000
	while (main.game_state.move_history.size() < 1 or main.is_ai_thinking) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("resume: AI plays the first move as sente when the human player is gote", main.game_state.move_history.size() == 1)
	_expect("resume: flips the board when the human player is gote", main.board.is_flipped)
	_expect("resume: names the sente turn card AI when the human player is gote", main.sente_turn_card.name_label.text == "AI")
	_expect("resume: shows the strength on the sente turn card when the human player is gote", main.sente_turn_card.level_label.visible)
	_expect("resume: gives the gote turn card the human player's name when the human player is gote", main.gote_turn_card.name_label.text == "あなた")
	_expect("resume: hides the strength on the gote turn card when the human player is gote", not main.gote_turn_card.level_label.visible)
	_expect("resume: places the sente piece stand on the far side when the human player is gote", main.sente_piece_stand.is_far_side())
	await _finish_main(main)


func _check_undo_ai_first() -> void:
	_write_game([_sente_pawn()], {"opponent": 0, "player_is_gote": true})
	var main := await _start_main()
	_expect("undo: disables the undo button after only the AI's first move when the human player is gote", main.undo_button.disabled)
	await _finish_main(main)

	_write_game([_sente_pawn(), _gote_pawn(), _move(8, 6, 8, 5, PieceState.Type.PAWN)], {"opponent": 0, "player_is_gote": true})
	main = await _start_main()
	main._on_undo_button_pressed()
	_expect("undo: takes back 2 moves (AI and human player) when the human player is gote", main.game_state.move_history.size() == 1)
	await _finish_main(main)


func _check_human_game() -> void:
	_write_game([_sente_pawn(), _gote_pawn()], {"opponent": 1})
	var main := await _start_main()
	_expect("resume: does not flip the board in two-player mode", not main.board.is_flipped)
	_expect("resume: names the turn cards sente and gote in two-player mode", main.sente_turn_card.name_label.text == "先手" and main.gote_turn_card.name_label.text == "後手")
	_expect("resume: hides the strength on both turn cards in two-player mode", not main.sente_turn_card.level_label.visible and not main.gote_turn_card.level_label.visible)
	_expect("resume: AI does not think in two-player mode", not main.is_ai_thinking)
	main._on_undo_button_pressed()
	_expect("undo: takes back one move in two-player mode", main.game_state.move_history.size() == 1)
	main._on_undo_button_pressed()
	_expect("undo: takes back the first move too in two-player mode", main.game_state.move_history.is_empty())
	await _finish_main(main)


func _check_human_mated() -> void:
	var moves: Array = JSON.parse_string(SENTE_MATED_MOVES)
	_write_game(moves, {"opponent": 1})
	var main := await _start_main()
	await _wait_for_dialog(main)
	_expect("resume: checkmate prompt says sente's king is mated in two-player mode", main.common_dialog.visible and main.common_dialog.message_label.text.contains("先手の玉が詰まされました"))
	main.common_dialog._on_no_pressed()
	await process_frame
	_expect("resume: choosing undo in the checkmate prompt takes back one move in two-player mode", main.game_state.move_history.size() == moves.size() - 1)
	await _finish_main(main)

	var last: Dictionary = moves.pop_back()
	_write_game(moves, {"opponent": 1})
	main = await _start_main()
	await main._on_move_submitted(main.game_state.get_piece(int(last.from_col), int(last.from_row)), int(last.to_col), int(last.to_row), PromotionMode.Type.FORCE_STAY)
	await _wait_for_dialog(main)
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("game end: records a checkmate as a gote win when the mated side resigns in two-player mode", main._ending.get("type") == GameEnding.Type.CHECKMATE and main._ending.get("is_sente_win") == false)
	_expect("game end: names the winner in the two-player checkmate result", main.common_dialog.message_label.text.ends_with("後手の勝ち"))
	main.common_dialog._on_yes_pressed()
	await process_frame
	await _finish_main(main)


func _check_resign_winners() -> void:
	var cases := [
		["game end: AI resignation ends the game as a sente win when the human player is sente", [_sente_pawn()], {"opponent": 0, "player_is_gote": false}, true],
		["game end: human resignation ends the game as a gote win when the human player is sente", [_sente_pawn(), _gote_pawn()], {"opponent": 0, "player_is_gote": false}, false],
		["game end: AI resignation ends the game as a gote win when the human player is gote", [], {"opponent": 0, "player_is_gote": true}, false],
		["game end: human resignation ends the game as a sente win when the human player is gote", [_sente_pawn()], {"opponent": 0, "player_is_gote": true}, true],
		["game end: gote resignation ends the game as a sente win in two-player mode", [_sente_pawn()], {"opponent": 1}, true],
	]
	var ai_paused := true
	var human_immediate := true
	for c: Array in cases:
		_write_game(c[1], c[2])
		var main := await _start_main()
		if main._is_ai_turn():
			main.engine_worker.stop()
			main._on_search_completed({})
			ai_paused = ai_paused and not main.common_dialog.visible
			await process_frame
		else:
			main._on_resign_button_pressed()
			main.common_dialog._on_yes_pressed()
			await process_frame
			human_immediate = human_immediate and main.common_dialog.visible
		await _wait_for_dialog(main)
		_expect(c[0], main._ending.get("is_sente_win") == c[3])
		main.common_dialog._on_yes_pressed()
		await process_frame
		await _finish_main(main)
	_expect("game end: pauses before showing the AI resignation result", ai_paused)
	_expect("game end: shows the human resignation result without a pause", human_immediate)


func _check_sennichite_each_mode() -> void:
	var sente_repeats: Array = [_sente_pawn()] + _rook_shuffle(false, 11)
	var start_repeats := _rook_shuffle(true, 11)
	var cases := [
		["game end: a fourfold repetition ends the game as sennichite when the human player is sente", sente_repeats, {"opponent": 0, "player_is_gote": false}, Vector2i(6, 7), Vector2i(7, 7)],
		["game end: a fourfold repetition ends the game as sennichite when the human player is gote", start_repeats, {"opponent": 0, "player_is_gote": true}, Vector2i(2, 1), Vector2i(1, 1)],
		["game end: a fourfold repetition ends the game as sennichite in two-player mode", start_repeats, {"opponent": 1}, Vector2i(2, 1), Vector2i(1, 1)],
	]
	var paused := true
	var saved_before_result := true
	var beside_last_mover := true
	for c: Array in cases:
		_write_game(c[1], c[2])
		var main := await _start_main()
		var from: Vector2i = c[3]
		var to: Vector2i = c[4]
		main.layout.apply(true, Vector2(720, 1280))
		await main._on_move_submitted(main.game_state.get_piece(from.x, from.y), to.x, to.y, PromotionMode.Type.FORCE_STAY)
		paused = paused and not main.common_dialog.visible and main.is_presenting_ending and not main._turn_card_of(main.game_state.is_gote_turn()).status_label.visible
		saved_before_result = saved_before_result and _read_save().get("ending", {}).get("type") == GameEnding.Type.SENNICHITE
		await _wait_for_dialog(main)
		_expect(c[0], main._ending.get("type") == GameEnding.Type.SENNICHITE)
		var last_mover: TurnCard = main._turn_card_of(not main.game_state.is_gote_turn())
		beside_last_mover = beside_last_mover and _is_last_move_beside(main, last_mover)
		main.layout.apply(true, Vector2(720, 1400))
		beside_last_mover = beside_last_mover and _is_last_move_beside(main, last_mover)
		main.common_dialog._on_yes_pressed()
		await process_frame
		await _finish_main(main)
	_expect("game end: pauses before showing the sennichite result with the status line hidden", paused)
	_expect("save: saves the sennichite ending before the pause", saved_before_result)
	_expect("game end: keeps the sennichite text beside the player who completed the repetition", beside_last_mover)


func _check_ending_text_side() -> void:
	var cases := [
		["checkmate text beside the mated gote", GameEnding.Type.CHECKMATE, true, true],
		["checkmate text beside the mated sente", GameEnding.Type.CHECKMATE, false, false],
		["resignation text beside gote when gote resigns", GameEnding.Type.RESIGNATION, true, true],
		["resignation text beside sente when sente resigns", GameEnding.Type.RESIGNATION, false, false],
		["perpetual check text beside the winning sente", GameEnding.Type.PERPETUAL_CHECK, true, false],
		["perpetual check text beside the winning gote", GameEnding.Type.PERPETUAL_CHECK, false, true],
		["sennichite text beside the last mover", GameEnding.Type.SENNICHITE, false, false],
	]
	for c: Array in cases:
		_write_game([_sente_pawn()], {"opponent": 1})
		var main := await _start_main()
		main.layout.apply(true, Vector2(720, 1280))
		main._end_game(c[1], c[2])
		var card: TurnCard = main._turn_card_of(c[3])
		_expect("game end: shows the %s" % c[0], _is_last_move_beside(main, card))
		main.layout.apply(true, Vector2(720, 1400))
		_expect("game end: keeps the %s after resizing" % c[0], _is_last_move_beside(main, card))
		main.common_dialog._on_yes_pressed()
		await process_frame
		main._on_undo_button_pressed()
		_expect("undo: returns the last-move panel to the inactive side from the %s" % c[0], _is_last_move_beside(main, main.gote_turn_card))
		await _finish_main(main)


func _is_last_move_beside(main: Node2D, card: TurnCard) -> bool:
	return main.last_move_panel.position.is_equal_approx(card.position + Vector2(340, 0)) and not main.last_move_panel.get_rect().intersects(card.get_rect())


func _check_restore_unflips() -> void:
	_write_game([], {"opponent": 0, "player_is_gote": true})
	var main := await _start_main()
	main._reset_game(MatchSettings.from_saved({"opponent": 1}))
	var sente_pawn: PieceState = main.game_state.get_piece(2, 6)
	_expect("new game: unflips the board when two-player mode follows a flipped game", not main.board.is_flipped)
	_expect("new game: resets sente piece rotation to 0 degrees when two-player mode follows a flipped game", main.board_view._node_for(sente_pawn).rotation_degrees == 0.0)
	_expect("new game: moves the sente piece stand to the near side when two-player mode follows a flipped game", not main.sente_piece_stand.is_far_side())
	_expect("new game: names the turn cards sente and gote when two-player mode follows a flipped game", main.sente_turn_card.name_label.text == "先手" and main.gote_turn_card.name_label.text == "後手")
	await _finish_main(main)


func _check_new_game_unflips() -> void:
	_write_game([], {"opponent": 0, "player_is_gote": true})
	var main := await _start_main()
	main.layout.apply(false, Vector2(1600, 900))
	main._on_new_game_button_pressed()
	main.common_dialog.choice_button(0, 1).button_pressed = true
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("new game: unflips the board when the dialog switches a flipped game to two-player mode", not main.board.is_flipped)
	_expect("new game: names the turn cards sente and gote when the dialog switches a flipped game to two-player mode", main.sente_turn_card.name_label.text == "先手" and main.gote_turn_card.name_label.text == "後手")
	_expect("new game: restores both piece stand positions when the dialog switches a flipped game to two-player mode", main.sente_piece_stand.position == Vector2(1219, 550) and main.gote_piece_stand.position == Vector2(63, 124))
	_expect("new game: restores both turn card positions when the dialog switches a flipped game to two-player mode", main.sente_turn_card.position == Vector2(1221, 755) and main.gote_turn_card.position == Vector2(65, 50))
	_expect("save: saves the opponent as two-player mode when it is chosen for a new game", _read_save().get("opponent") == 1)
	_expect("save: keeps the previous player side when two-player mode is chosen for a new game", _read_save().get("player_is_gote") == true)
	await _finish_main(main)


func _check_new_game_ai_second() -> void:
	_write_game([], {"opponent": 1})
	var main := await _start_main()
	main._on_new_game_button_pressed()
	main.common_dialog.choice_button(0, 0).button_pressed = true
	main.common_dialog.choice_button(1, 1).button_pressed = true
	main.common_dialog.choice_button(2, 2).button_pressed = true
	main.common_dialog._on_yes_pressed()
	await process_frame
	_expect("new game: flips the board when vs-AI mode and gote are chosen in the dialog", main.board.is_flipped)
	var deadline := Time.get_ticks_msec() + 10000
	while (main.game_state.move_history.size() < 1 or main.is_ai_thinking) and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("new game: AI plays the first move as sente when vs-AI mode and gote are chosen in the dialog", main.game_state.move_history.size() == 1)
	_expect("new game: AI searches at the weak level chosen in the dialog", main.engine_worker.ai_level == AiLevel.Level.WEAK)
	var data := _read_save()
	_expect("save: saves the opponent, player side and strength chosen for a new game", data.get("opponent") == 0 and data.get("player_is_gote") == true and data.get("level") == 2)
	await _finish_main(main)


func _check_cancel_new_game_keeps_settings() -> void:
	_write_game([_sente_pawn()], {"opponent": 0, "player_is_gote": true})
	var main := await _start_main()
	main._on_new_game_button_pressed()
	main.common_dialog.choice_button(0, 1).button_pressed = true
	main._on_new_game_button_pressed()
	_expect("new game: pressing the new game button again while the dialog is open keeps the chosen buttons", main.common_dialog.choice_button(0, 1).button_pressed)
	main.common_dialog._on_no_pressed()
	await process_frame
	_expect("new game: No button keeps the opponent in a flipped game", main.settings.opponent == MatchSettings.Opponent.AI)
	_expect("new game: No button keeps the board flipped", main.board.is_flipped)
	_expect("new game: No button keeps the moves played in a flipped game", main.game_state.move_history.size() == 1)
	await _finish_main(main)


func _check_promotion_highlight() -> void:
	var opening: Array = [
		_move(2, 6, 2, 5, PieceState.Type.PAWN),
		_move(6, 2, 6, 3, PieceState.Type.PAWN),
	]

	_write_game(opening, {"opponent": 1})
	var main := await _start_main()
	await create_timer(0.3).timeout
	main._on_move_submitted(main.game_state.get_piece(1, 7), 6, 2, PromotionMode.Type.ASK_USER)
	await _wait_for_dialog(main)
	_expect("promotion prompt: moves the highlight to the landing square before asking", main.board._last_move_rect.position == main.board._cell_top_left(6, 2))
	await create_timer(0.3).timeout
	main.common_dialog._on_no_pressed()
	await _wait_for_move(main)
	_expect("promotion prompt: keeps the highlight opaque after declining to promote", main.board._last_move_rect.modulate.a == 1.0)
	await _finish_main(main)

	_write_game(opening, {"opponent": 1})
	main = await _start_main()
	main.board.update_last_move_highlight(6, 2)
	await create_timer(0.3).timeout
	main._on_move_submitted(main.game_state.get_piece(1, 7), 6, 2, PromotionMode.Type.ASK_USER)
	await _wait_for_dialog(main)
	_expect("promotion prompt: restarts the fade-in even on the previous move's square", main.board._last_move_rect.modulate.a < 1.0)
	await create_timer(0.3).timeout
	main.common_dialog._on_yes_pressed()
	await _wait_for_move(main)
	_expect("promotion prompt: keeps the highlight opaque after promoting", main.board._last_move_rect.modulate.a == 1.0)
	await main._on_move_submitted(main.game_state.get_piece(7, 0), 6, 2, PromotionMode.Type.FORCE_STAY)
	_expect("last-move highlight: fades in again for the next move without a promotion prompt", main.board._last_move_rect.modulate.a < 1.0)
	await _finish_main(main)


func _wait_for_move(main: Node2D) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while main.is_piece_moving and Time.get_ticks_msec() < deadline:
		await process_frame


func _check_new_game_emphasis() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	var main := await _start_main()
	_expect("new game: shows no move origin", main.board._origin_rect == null)
	_expect("new game: emphasizes the sente turn card when starting without a save", main.sente_turn_card._emphasis_tween != null and main.sente_turn_card._emphasis_tween.is_valid())
	var old_tween: Tween = main.sente_turn_card._emphasis_tween
	old_tween.custom_step(0.1)
	_expect("new game: is mid-emphasis before starting another new game (precondition)", main.sente_turn_card.emphasis > 0.0)
	main._reset_game(MatchSettings.new())
	_expect("new game: stops the earlier emphasis when a new game starts mid-emphasis", not old_tween.is_valid())
	_expect("new game: restarts the sente emphasis from zero when a new game starts mid-emphasis", is_zero_approx(main.sente_turn_card.emphasis) and main.sente_turn_card._emphasis_tween != old_tween and main.sente_turn_card._emphasis_tween.is_valid())
	var state: PieceState = main.game_state.get_piece(2, 6)
	main._on_move_submitted(state, 2, 5, PromotionMode.Type.FORCE_STAY)
	var deadline := Time.get_ticks_msec() + 10000
	while (main.game_state.move_count < 2 or main.is_ai_thinking) and Time.get_ticks_msec() < deadline:
		await process_frame
	await _finish_main(main)

	var restored := await _start_main()
	_expect("resume: does not emphasize either turn card", is_zero_approx(restored.sente_turn_card.emphasis) and is_zero_approx(restored.gote_turn_card.emphasis) and (restored.sente_turn_card._emphasis_tween == null or not restored.sente_turn_card._emphasis_tween.is_valid()))
	await _finish_main(restored)


func _check_restore_after_drop() -> void:
	_write_save({
		"version": 1,
		"moves": [
			_move(2, 6, 2, 5, PieceState.Type.PAWN),
			_move(6, 2, 6, 3, PieceState.Type.PAWN),
			_move(1, 7, 7, 1, PieceState.Type.BISHOP, true),
			_move(0, 2, 0, 3, PieceState.Type.PAWN),
			_move(-1, -1, 4, 4, PieceState.Type.BISHOP),
		],
		"ending": {},
	})
	var main := await _start_main()
	_expect("resume: restores a game ending with a drop (precondition)", main.game_state.move_history.size() == 5)
	_expect("resume: shows no origin when the last move was a drop", main.board._origin_rect == null)
	await _finish_main(main)


func _check_restore_then_move() -> void:
	_write_save({
		"version": 1,
		"moves": [
			_move(2, 6, 2, 5, PieceState.Type.PAWN),
			_move(6, 2, 6, 3, PieceState.Type.PAWN),
		],
		"ending": {},
	})
	var main := await _start_main()
	var started := Time.get_ticks_msec()
	_expect("resume: shows the origin of the last move (precondition)", main.board._origin_rect != null)
	main._on_move_submitted(main.game_state.get_piece(6, 6), 6, 5, PromotionMode.Type.FORCE_STAY)
	while (main.game_state.move_history.size() < 3 or main.is_piece_moving) and Time.get_ticks_msec() - started < 900:
		await process_frame
	_expect("resume: clears the move origin as soon as the next move lands, before it would fade out", main.game_state.move_history.size() == 3 and not main.is_piece_moving and Time.get_ticks_msec() - started < 900 and main.board._origin_rect == null)
	await _finish_main(main)


func _check_turn_card_handoff() -> void:
	_write_game([_sente_pawn(), _gote_pawn()], {"opponent": 1})
	var main := await _start_main()
	var sente: TurnCard = main.sente_turn_card
	var gote: TurnCard = main.gote_turn_card
	var history: MoveHistoryPanel = main.move_history_panel
	var restored_rows := history.history_list.get_children()
	_expect("resume: shows every replayed move history row at once", restored_rows.size() == 3 and restored_rows.all(func(row: Control) -> bool: return is_equal_approx(row.modulate.a, 1.0)))
	await main._on_move_submitted(main.game_state.get_piece(6, 6), 6, 5, PromotionMode.Type.FORCE_STAY)
	_expect("move submission: fades the new move history row in", is_zero_approx(history.history_list.get_children()[-1].modulate.a))
	_expect("move submission: switches the turn and status line at once", gote.is_active and gote.status_label.visible and not sente.is_active and not sente.status_label.visible)
	var is_handing_over := _is_running(sente._highlight_tween) and _is_running(gote._highlight_tween)
	_expect("move submission: starts handing the highlight from the sente card to the gote card", is_handing_over and is_equal_approx(sente.highlight, 1.0) and is_zero_approx(gote.highlight))
	if is_handing_over:
		sente._highlight_tween.custom_step(0.05)
		gote._highlight_tween.custom_step(0.05)
	_expect("move submission: is still handing the highlight over after 0.05 s", _is_running(sente._highlight_tween) and _is_running(gote._highlight_tween) and sente.highlight > 0.0 and sente.highlight < 1.0 and gote.highlight > 0.0 and gote.highlight < 1.0)
	main._undo_to_player_turn()
	_expect("undo: switches both turn-card highlights at once during the handoff", is_equal_approx(sente.highlight, 1.0) and is_zero_approx(gote.highlight) and not _is_running(sente._highlight_tween) and not _is_running(gote._highlight_tween))
	await main._on_move_submitted(main.game_state.get_piece(6, 6), 6, 5, PromotionMode.Type.FORCE_STAY)
	if _is_running(sente._highlight_tween) and _is_running(gote._highlight_tween):
		sente._highlight_tween.custom_step(TurnCard.HANDOFF_SEC - 0.02)
		gote._highlight_tween.custom_step(TurnCard.HANDOFF_SEC - 0.02)
	_expect("move submission: is still handing the highlight over just before 0.15 s", sente.highlight > 0.0 and sente.highlight < 1.0 and gote.highlight > 0.0 and gote.highlight < 1.0)
	if _is_running(sente._highlight_tween) and _is_running(gote._highlight_tween):
		sente._highlight_tween.custom_step(0.02)
		gote._highlight_tween.custom_step(0.02)
	_expect("move submission: finishes handing the highlight over in 0.15 s", is_zero_approx(sente.highlight) and is_equal_approx(gote.highlight, 1.0))
	main._end_game(GameEnding.Type.RESIGNATION, false)
	_expect("game end: fades the ending row in", is_zero_approx(history.history_list.get_children()[-1].modulate.a))
	main.common_dialog._on_yes_pressed()
	await process_frame
	await _finish_main(main)


func _is_running(tween: Tween) -> bool:
	return tween != null and tween.is_valid()

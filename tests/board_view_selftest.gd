extends SceneTree


var _failures := 0
var _main: Node2D


func _initialize() -> void:
	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	_main = main
	await process_frame

	_check_input_controller(main)
	_check_hover_frame(main)
	_check_tap_routing(main)
	_check_touch_input(main)
	_check_board_hold_release(main)
	_check_place_ends_holding(main)
	_check_hand_hold_release(main)
	_check_hold_in_place(main)
	_check_stand_routing(main)
	_check_touch_hand(main)
	_check_horizontal_stand(main)
	await _check_flip_during_tween(main)
	await _check_rebuild(main)
	_check_flipped_board(main)
	await _check_move_animation(main)
	await _check_landing(main)
	_check_landing_interrupted(main)
	_check_carried_piece_lands_at_once(main)
	await _check_drop_animation(main)
	await _check_capture_after_landing(main)
	await _check_promotion_flip(main)
	await _check_drop_strength(main)
	await _check_input_blocked_while_moving(main)
	await _check_capture_flight(main)
	await _check_count_on_arrival(main)
	await _check_full_trays(main)

	main.queue_free()
	for i in 10:
		await process_frame

	print("== board_view_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _check_full_trays(main: Node2D) -> void:
	main._reset_game(MatchSettings.new())
	main.engine_worker.stop()
	var game: GameState = main.game_state
	for row in 9:
		for col in 9:
			var piece := game.get_piece(col, row)
			if piece == null or piece.piece_type == PieceState.Type.KING:
				continue
			if piece.piece_type == PieceState.Type.PAWN and not piece.is_gote and col < 3:
				game.return_to_hand(piece)
			else:
				game.capture(piece)

	for flipped in [false, true]:
		main.board_view.set_flipped(flipped)
		main.layout.set_flipped(flipped)
		main.board_view.rebuild()
		for portrait in [false, true]:
			main.layout.apply(portrait, Vector2(720, 1280) if portrait else Vector2(1600, 900))
			await process_frame
			for stand: PieceStand in [main.sente_piece_stand, main.gote_piece_stand]:
				var tray := Rect2(Vector2.ZERO, stand.get_stand_size())
				var kinds: Array[PieceState.Type] = []
				var correct := true
				for child in stand.get_children():
					if child is Piece and child.visible:
						kinds.append(child.state.piece_type)
						var event := InputEventMouseButton.new()
						event.position = child.global_position
						correct = correct and main._tap_state(event, InputController.OUTSIDE) == child.state
						correct = correct and child.scale.is_equal_approx(Vector2(0.5, 0.5))
						correct = correct and (child.rotation_degrees == 180.0) == stand.is_far_side()
				_expect("full tray: shows all seven types with matching tap targets and orientation", kinds.size() == 7 and correct)
				_expect("full tray: hides the inlay under pieces", not stand._empty)
				var pawn_label: Label = stand._labels[PieceState.Type.PAWN]
				_expect("full tray: counts all pawns including a two-digit total", pawn_label.visible and pawn_label.text == ("6" if stand.is_gote else "12"))
				for kind in stand._labels:
					var badge: Label = stand._labels[kind]
					if not badge.visible:
						continue
					var rect := badge.get_rect()
					_expect("full tray: the badge is inside the tray and its edge selects the same stack", tray.encloses(rect) and stand.piece_at(rect.position + Vector2(1, 16)).piece_type == kind and stand.piece_at(rect.end - Vector2(1, 16)).piece_type == kind)


func _cell_position(col: int, row: int) -> Vector2:
	return _main.board.cell_to_position(col, row)


func _settle(piece: Piece) -> void:
	for tween: Tween in [piece._lift_tween, piece._flip_tween]:
		if tween != null and tween.is_valid():
			tween.custom_step(1.0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _check_input_controller(main: Node2D) -> void:
	var input = main.input_controller
	var board_view = main.board_view
	var board: Board = main.board

	var gote_state: PieceState = main.game_state.get_piece(2, 2)
	input.handle_tap(Vector2i(2, 2), gote_state, false)
	_expect("mouse input: does not lift a piece of the side not to move", not board_view._node_for(gote_state).is_held)
	_expect("mouse input: shows no move guide when a piece of the side not to move is clicked", board._active_guides.is_empty())

	input.handle_tap(Vector2i(4, 4), null, false)
	_expect("mouse input: holds no piece when an empty square is clicked", input._holding_state == null)

	var state: PieceState = main.game_state.get_piece(2, 6)
	var piece: Piece = board_view._node_for(state)
	input.handle_tap(Vector2i(2, 6), state, false)
	_expect("mouse input: lifts a piece of the side to move", piece.is_held and piece.z_index == 10)
	_expect("mouse input: makes the held piece follow the mouse", piece.follows_mouse)
	_expect("mouse input: shows no selection frame for a mouse-held piece", board._selection_rect == null or not board._selection_rect.visible)
	_expect("mouse input: shows the move guide on one square when the 7g pawn is lifted", board._active_guides.size() == 1)

	input.cancel_holding()
	_expect("mouse input: ends the hold on cancel_holding", not piece.is_held and piece.z_index == 0)
	_expect("mouse input: clears the move guides on cancel_holding", board._active_guides.is_empty())
	_expect("mouse input: returns the piece to its origin square on cancel_holding", piece.position == _cell_position(2, 6))

	var other_state: PieceState = main.game_state.get_piece(6, 6)
	input.handle_tap(Vector2i(2, 6), state, false)
	input.handle_tap(Vector2i(6, 6), other_state, false)
	_expect("mouse input: cancels when another own piece is clicked", not piece.is_held and not board_view._node_for(other_state).is_held)
	_expect("mouse input: clears the move guides on a click cancel", board._active_guides.is_empty())

	input.handle_tap(Vector2i(2, 6), state, false)
	input.handle_tap(Vector2i(-1, -1), null, false)
	_expect("mouse input: cancels when outside the board is clicked", not piece.is_held)
	_expect("mouse input: returns the piece to its origin square on a click cancel", piece.position == _cell_position(2, 6))


func _check_hover_frame(main: Node2D) -> void:
	var controller: InputController = main.input_controller
	var board: Board = main.board
	var pawn: PieceState = main.game_state.get_piece(2, 6)
	controller.handle_tap(Vector2i(2, 6), pawn, false)
	controller.handle_hover(Vector2i(2, 5))
	_expect("hover frame: outlines a legal destination under the cursor while a piece follows the mouse", board.hover_coord == Vector2i(2, 5))
	controller.handle_hover(Vector2i(4, 4))
	_expect("hover frame: clears when the cursor moves off the legal destinations", board.hover_coord == Vector2i(-1, -1))
	controller.handle_hover(Vector2i(2, 5))
	controller.cancel_holding()
	_expect("hover frame: clears when the piece is put back", board.hover_coord == Vector2i(-1, -1))

	controller.handle_tap(Vector2i(2, 6), pawn, false)
	controller.handle_hover(Vector2i(2, 5))
	main._on_layout_changed(true)
	_expect("hover frame: clears when the layout changes", board.hover_coord == Vector2i(-1, -1))

	var detached := InputController.new(main.game_state, board, main.board_view, main._shogi_engine, main.sfen_serializer)
	detached.handle_tap(Vector2i(2, 6), pawn, false)
	detached.handle_hover(Vector2i(2, 5))
	detached.handle_tap(Vector2i(2, 5), null, false)
	_expect("hover frame: clears when a move is submitted", board.hover_coord == Vector2i(-1, -1))
	main.board_view.release(pawn, true)

	controller.handle_tap(Vector2i(2, 6), pawn, true)
	controller.handle_hover(Vector2i(2, 5))
	_expect("hover frame: does not outline a destination for a piece picked up by touch", board.hover_coord == Vector2i(-1, -1))
	controller.cancel_holding()

	controller.handle_tap(Vector2i(2, 6), pawn, false)
	var motion := InputEventMouseMotion.new()
	motion.position = board.to_global(_cell_position(2, 5))
	main._input(motion)
	_expect("hover frame: follows mouse motion events over the board", board.hover_coord == Vector2i(2, 5))
	motion.position = board.to_global(Vector2(-30, 100))
	main._input(motion)
	_expect("hover frame: clears when the cursor leaves the board", board.hover_coord == Vector2i(-1, -1))
	controller.cancel_holding()
	motion.position = board.to_global(_cell_position(2, 5))
	main._input(motion)
	_expect("hover frame: ignores mouse motion while nothing is held", board.hover_coord == Vector2i(-1, -1))


func _check_board_hold_release(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(0, 6)
	var piece: Piece = board_view._node_for(state)

	board_view.hold(state)
	_expect("hold: lifts a board piece", piece.is_held and piece.z_index == 10)

	piece.position = Vector2(-100, -100)
	board_view.release(state)
	_expect("release: ends the hold on a board piece", not piece.is_held and piece.z_index == 0)
	_expect("release: returns a board piece to its origin square", piece.position == _cell_position(0, 6))
	_expect("position_of: returns the square center for a board piece", board_view.position_of(state) == _cell_position(0, 6))


func _check_place_ends_holding(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(1, 6)
	var piece: Piece = board_view._node_for(state)

	board_view.hold(state)
	main.game_state.move_piece(state, 1, 5)
	board_view.place_piece(state)
	_expect("place_piece: ends the hold on the placed piece", not piece.is_held and piece.z_index == 0)
	_expect("place_piece: puts the piece on the destination square", piece.position == _cell_position(1, 5))


func _check_hand_hold_release(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(0, 2)
	main.game_state.capture(state)
	board_view.capture_piece(state)
	var piece: Piece = board_view._node_for(state)

	board_view.hold(state)
	_expect("hold: lifts a piece in hand", piece.is_held and piece.z_index == 10)

	board_view.release(state, true)
	_expect("release: ends the hold on a piece in hand", not piece.is_held and piece.z_index == 0)
	_expect("release: keeps a piece in hand on the piece stand", piece.get_parent() == main.sente_piece_stand)
	_expect("position_of: returns the node position in board coordinates for a piece in hand", board_view.position_of(state) == main.board.to_local(piece.global_position))


func _check_rebuild(main: Node2D) -> void:
	var board_view = main.board_view
	var stand: PieceStand = main.sente_piece_stand

	for col in [5, 6]:
		var state: PieceState = main.game_state.get_piece(col, 2)
		main.game_state.capture(state)
		board_view.capture_piece(state)
	stand.update_layout(true)
	main.board.update_last_move_highlight(0, 0)
	_expect("before rebuild: piece stand shows the pawn count", stand._labels[PieceState.Type.PAWN].visible)

	var old_pieces: Array = board_view._nodes.values()
	main._reset_game(MatchSettings.new())
	await process_frame

	_expect("rebuild: frees all old piece nodes", old_pieces.all(func(piece): return not is_instance_valid(piece)))
	_expect("rebuild: creates 40 piece nodes", board_view._nodes.size() == 40)
	_expect("rebuild: hides the pawn count on the piece stand", not stand._labels[PieceState.Type.PAWN].visible)
	_expect("rebuild: clears the last-move highlight", main.board._last_move_rect == null)


func _check_hold_in_place(main: Node2D) -> void:
	var board_view = main.board_view
	var board: Board = main.board

	var state: PieceState = main.game_state.get_piece(8, 6)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale

	board_view.hold(state, false)
	_expect("hold in place: lifts the piece", piece.is_held and piece.z_index == 10)
	_expect("hold in place: does not follow the mouse", not piece.follows_mouse)
	_expect("hold in place: is not yet scaled up to 1.15x right after holding", piece.scale.x < base_scale.x * Piece.SELECTED_SCALE and piece.lift < 1.0)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	_expect("hold in place: scales up to 1.15x in 0.08 s", piece.scale.is_equal_approx(base_scale * Piece.SELECTED_SCALE) and piece.lift == 1.0)
	board_view.release(state, true)
	_expect("hold in place: is not yet back to original size right after release", piece.lift > 0.0)
	_expect("hold in place: keeps the piece above other pieces while shrinking back", piece.z_index > 0)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	_expect("hold in place: returns to original size after release", piece.scale.is_equal_approx(base_scale))
	_expect("hold in place: stays on the origin square after release", piece.position == _cell_position(8, 6))

	board_view.hold(state, false)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	board_view.release(state, true)
	piece._lift_tween.custom_step(Piece.LIFT_SEC / 2.0)
	board_view.hold(state, false)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	_expect("hold in place: keeps a piece reselected while shrinking back above other pieces", piece.is_held and piece.z_index > 0)
	board_view.release(state, true)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	_expect("hold in place: restores the draw order after shrinking back", piece.z_index == 0)

	board_view.hold(state, false)
	piece._lift_tween.custom_step(Piece.LIFT_SEC / 2.0)
	var half_lift := piece.lift
	board_view.release(state, true)
	_expect("hold in place: after a mid scale-up release, shrinks from the current size", piece.lift == half_lift and piece._lift_tween.is_running())
	piece._lift_tween.custom_step(Piece.LIFT_SEC * half_lift * 0.9)
	_expect("hold in place: after a mid scale-up release, is still larger just before the proportional time", piece.lift > 0.0)
	piece._lift_tween.custom_step(Piece.LIFT_SEC * half_lift * 0.1)
	_expect("hold in place: after a mid scale-up release, returns to original size in proportional time", piece.lift == 0.0 and piece.scale.is_equal_approx(base_scale))

	board_view.hold(state)
	_expect("follow-mouse hold: follows the mouse", piece.follows_mouse)
	_expect("follow-mouse hold: keeps the original size", piece.scale.is_equal_approx(base_scale))
	board_view.release(state, true)
	_expect("follow-mouse hold: stops following the mouse on release", not piece.follows_mouse)

	var hand_state: PieceState = main.game_state.find_hand_piece(false, PieceState.Type.PAWN)
	var hand_piece: Piece = board_view._node_for(hand_state)
	var hand_position := hand_piece.position
	board_view.hold(hand_state, false)
	_expect("hold in place: keeps a piece in hand at the same spot on the piece stand", hand_piece.get_parent() == main.sente_piece_stand and hand_piece.position == hand_position and hand_piece.visible)
	board_view.release(hand_state, true)
	_settle(hand_piece)
	_expect("hold in place: returns a piece in hand to original size on release", hand_piece.scale.is_equal_approx(base_scale))

	board.show_selection(Vector2i(3, 4))
	_expect("selection frame: appears on show_selection", board._selection_rect != null and board._selection_rect.visible)
	_expect("selection frame: sits at the square position", board._selection_rect.position == Vector2(3 * 70, 4 * 70))
	board.clear_selection()
	_expect("selection frame: disappears on clear_selection", not board._selection_rect.visible)
	board.show_selection(Vector2i(0, 0))
	board.clear_overlays()
	_expect("selection frame: disappears on clear_overlays", not board._selection_rect.visible)


func _check_tap_routing(main: Node2D) -> void:
	var board: Board = main.board
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true

	event.position = board.to_global(_cell_position(2, 6))
	_expect("tap routing: finds the tapped board square", main._tap_coord(event) == Vector2i(2, 6))
	_expect("tap routing: finds the piece on the tapped board square", main._tap_state(event, Vector2i(2, 6)) == main.game_state.get_piece(2, 6))

	event.position = board.to_global(Vector2(-30, 100))
	_expect("tap routing: returns OUTSIDE for a point off the board", main._tap_coord(event) == Vector2i(-1, -1))

	event.position = board.to_global(_cell_position(2, 6))
	main.is_ai_thinking = true
	main._unhandled_input(event)
	_expect("tap routing: ignores clicks while the AI is thinking", main.input_controller._holding_state == null)
	main.is_ai_thinking = false

	main.is_game_active = false
	main._unhandled_input(event)
	_expect("tap routing: ignores clicks after game end", main.input_controller._holding_state == null)
	main.is_game_active = true


func _check_stand_routing(main: Node2D) -> void:
	var board_view = main.board_view
	var stand: PieceStand = main.sente_piece_stand

	var second: PieceState = main.game_state.get_piece(1, 2)
	main.game_state.capture(second)
	board_view.capture_piece(second)
	stand.update_layout(true)

	var visible_pieces: Array[Piece] = []
	for child in stand.get_children():
		if child is Piece and child.visible:
			visible_pieces.append(child)
	_expect("piece stand: shows a single piece for two pawns in hand", visible_pieces.size() == 1)

	var visible_piece: Piece = visible_pieces[0]
	var visible_position := visible_piece.position
	_expect("piece stand: piece_at returns the shown representative piece", stand.piece_at(visible_position) == visible_piece.state)
	_expect("piece stand: piece_at returns null where there is no piece", stand.piece_at(visible_position + Vector2(0, -70 * 3)) == null)

	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = stand.to_global(visible_position)
	_expect("tap routing: finds the piece on the piece stand", main._tap_state(event, main._tap_coord(event)) == visible_piece.state)


func _check_touch_input(main: Node2D) -> void:
	var input = main.input_controller
	var board_view = main.board_view
	var board: Board = main.board

	var gote_state: PieceState = main.game_state.get_piece(2, 2)
	input.handle_tap(Vector2i(2, 2), gote_state, true)
	_expect("touch input: does not select a piece of the side not to move", input._holding_state == null)

	var state: PieceState = main.game_state.get_piece(2, 6)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale
	input.handle_tap(Vector2i(2, 6), state, true)
	_expect("touch input: selects a piece without following", piece.is_held and not piece.follows_mouse)
	_settle(piece)
	_expect("touch input: scales up the selected piece", piece.scale.is_equal_approx(base_scale * Piece.SELECTED_SCALE))
	_expect("touch input: shows the selection frame on the selected piece's square", board._selection_rect.visible and board._selection_rect.position == Vector2(2 * 70, 6 * 70))
	_expect("touch input: shows the move guide", board._active_guides.size() == 1)

	var other_state: PieceState = main.game_state.get_piece(6, 6)
	var other_piece: Piece = board_view._node_for(other_state)
	input.handle_tap(Vector2i(6, 6), other_state, true)
	_expect("touch input: switches the selection when another own piece is tapped", other_piece.is_held and not piece.is_held)
	_settle(piece)
	_expect("touch input: returns the previously selected piece to original size", piece.scale.is_equal_approx(base_scale))
	_expect("touch input: moves the selection frame to the newly selected piece's square", board._selection_rect.position == Vector2(6 * 70, 6 * 70))

	input.handle_tap(Vector2i(6, 6), other_state, true)
	_settle(other_piece)
	_expect("touch input: deselects when the selected piece is tapped again", not other_piece.is_held and other_piece.scale.is_equal_approx(base_scale))
	_expect("touch input: hides the selection frame on deselect", not board._selection_rect.visible)
	_expect("touch input: clears the move guides on deselect", board._active_guides.is_empty())

	input.handle_tap(Vector2i(2, 6), state, true)
	input.handle_tap(Vector2i(4, 4), null, true)
	_expect("touch input: deselects when a non-destination square is tapped", not piece.is_held)

	input.handle_tap(Vector2i(2, 6), state, true)
	input.handle_tap(Vector2i(-1, -1), null, true)
	_expect("touch input: deselects when outside the board is tapped", not piece.is_held)

	input.handle_tap(Vector2i(2, 6), state, true)
	input.cancel_holding()
	_settle(piece)
	_expect("touch input: deselects on cancel_holding from a button or elsewhere", not piece.is_held and piece.scale.is_equal_approx(base_scale))
	_expect("touch input: hides the selection frame on cancel_holding from a button or elsewhere", not board._selection_rect.visible)

	var submitted: Array = []
	var on_submitted := func(s: PieceState, col: int, row: int, _mode: PromotionMode.Type) -> void:
		submitted.append([s, col, row])
	var main_handler := Callable(main, "_on_move_submitted")
	input.move_submitted.disconnect(main_handler)
	input.move_submitted.connect(on_submitted)

	input.handle_tap(Vector2i(2, 6), state, true)
	input.handle_tap(Vector2i(2, 5), null, true)
	_expect("touch input: submits the move when a destination is tapped", submitted.size() == 1 and submitted[0] == [state, 2, 5])
	_expect("touch input: ends the selection after submitting the move", input._holding_state == null and not board._selection_rect.visible)
	_expect("touch input: clears the move guides after submitting the move", board._active_guides.is_empty())

	input.move_submitted.disconnect(on_submitted)
	input.move_submitted.connect(main_handler)
	board_view.release(state, true)


func _check_touch_hand(main: Node2D) -> void:
	var input = main.input_controller
	var stand: PieceStand = main.sente_piece_stand

	var visible_piece: Piece = null
	for child in stand.get_children():
		if child is Piece and child.visible:
			visible_piece = child
	var visible_position := visible_piece.position

	input.handle_tap(Vector2i(-1, -1), visible_piece.state, true)
	_expect("touch input: selects a piece on the piece stand", visible_piece.is_held and not visible_piece.follows_mouse)
	_expect("touch input: keeps showing the selected piece in hand at the same spot on the stand", visible_piece.visible and visible_piece.position == visible_position)
	_expect("touch input: shows no selection frame for a piece in hand", not main.board._selection_rect.visible)

	input.handle_tap(Vector2i(-1, -1), null, true)
	_expect("touch input: deselects a piece in hand when outside the board is tapped", not visible_piece.is_held)
	_expect("touch input: keeps showing the representative piece after deselect", visible_piece.visible and visible_piece.position == visible_position)


func _check_horizontal_stand(main: Node2D) -> void:
	var sente_stand: PieceStand = main.sente_piece_stand
	var gote_stand: PieceStand = main.gote_piece_stand

	_expect("piece stand: get_stand_size returns 318x178 in landscape", sente_stand.get_stand_size() == Vector2(318, 178))

	var gote_hand: PieceState = main.game_state.get_piece(6, 6)
	main.game_state.capture(gote_hand)
	main.board_view.capture_piece(gote_hand)

	sente_stand.set_horizontal(true)
	gote_stand.set_horizontal(true)
	_expect("piece stand: get_stand_size returns 672x94 in portrait", sente_stand.get_stand_size() == Vector2(672, 94))

	var sente_pawn: Piece = main.board_view._node_for(main.game_state.find_hand_piece(false, PieceState.Type.PAWN))
	var sente_label: Label = sente_stand._labels[PieceState.Type.PAWN]
	_expect("horizontal stand: places the sente pawn in the rightmost slot", sente_pawn.position == Vector2(612, 47))
	_expect("horizontal stand: places the sente count label right of the piece", sente_label.visible and sente_label.get_rect().get_center() == sente_pawn.position + Vector2(28, 21) and sente_label.z_index > PieceWorld.RESTING_Z_INDEX)
	_expect("horizontal stand: piece_at returns a piece at the sente pawn position", sente_stand.piece_at(sente_pawn.position) != null)

	var gote_pawn: Piece = main.board_view._node_for(gote_hand)
	_expect("horizontal stand: places the gote pawn in the leftmost slot", gote_pawn.position == Vector2(60, 47))

	sente_stand.set_horizontal(false)
	gote_stand.set_horizontal(false)
	_expect("stand back to vertical: places the sente pawn at the bottom", sente_pawn.position == Vector2(268.5, 127))
	_expect("stand back to vertical: places the gote pawn at the top", gote_pawn.position == Vector2(49.5, 51))


func _check_flip_during_tween(main: Node2D) -> void:
	var stand: PieceStand = main.sente_piece_stand
	var visible_piece: Piece = null
	for child in stand.get_children():
		if child is Piece and child.visible:
			visible_piece = child

	var vertical_position := visible_piece.position
	visible_piece.position = vertical_position - Vector2(0, 30)
	stand.update_layout()
	stand.set_horizontal(true)
	var horizontal_position := visible_piece.position
	await create_timer(0.3).timeout
	_expect("horizontal stand: keeps the horizontal position when switched mid relayout", visible_piece.position == horizontal_position and horizontal_position != vertical_position)

	stand.set_horizontal(false)
	_expect("stand back to vertical: returns a piece switched mid relayout to its vertical position", visible_piece.position == vertical_position)


func _wait_for_animation() -> void:
	await create_timer(0.5).timeout


func _check_move_animation(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(2, 6)
	var piece: Piece = board_view._node_for(state)

	board_view.hold(state)
	main.game_state.move_piece(state, 2, 5)
	board_view.move_piece(state)
	_expect("move animation: ends the hold", not piece.is_held and not piece.follows_mouse)
	_expect("move animation: does not reach the destination immediately", piece.position != _cell_position(2, 5))
	_expect("move animation: draws the moving piece above other pieces", piece.z_index > 0)
	var start := _cell_position(2, 6)
	var target := _cell_position(2, 5)
	piece._slide_tween.custom_step(Piece.LIFT_SEC)
	_expect("move animation: covers less than 20% of the way when the lift reaches full height", start.distance_to(piece.position) < start.distance_to(target) * 0.2)
	piece._slide_tween.custom_step(GameConfig.PIECE_MOVE_TIME_SEC - Piece.LIFT_SEC * 2.0)
	_expect("move animation: still has over 10% of the way left 0.08 s before arrival", piece.position.distance_to(target) > start.distance_to(target) * 0.1)

	await _wait_for_animation()
	_expect("move animation: reaches the destination square", piece.position == _cell_position(2, 5))
	_expect("move animation: keeps the piece above other pieces until it lands", piece.z_index > 0)
	await board_view.land_piece(state)
	_expect("move animation: restores the draw order after landing", piece.z_index == 0)


func _check_landing(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(3, 6)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale

	main.game_state.move_piece(state, 3, 5)
	board_view.move_piece(state)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	_expect("move animation: scales up to 1.15x before reaching the destination", piece.scale.is_equal_approx(base_scale * Piece.SELECTED_SCALE) and piece.position != _cell_position(3, 5))
	await _wait_for_animation()
	_expect("move animation: keeps the 1.15x size on reaching the destination", piece.position == _cell_position(3, 5) and piece.scale.is_equal_approx(base_scale * Piece.SELECTED_SCALE))
	board_view.land_piece(state)
	piece._lift_tween.custom_step(Piece.LANDING_SEC / 2.0)
	_expect("move animation: shrinks to 0.96x in 0.06 s on landing", piece.scale.is_equal_approx(base_scale * Piece.LANDING_SCALE))
	_expect("move animation: resets the lift in 0.06 s on landing", piece.lift == 0.0)
	piece._lift_tween.custom_step(Piece.LANDING_SEC / 2.0)
	_expect("move animation: returns to original size 0.06 s after shrinking to 0.96x", piece.scale.is_equal_approx(base_scale))

	var tapped: PieceState = main.game_state.get_piece(4, 6)
	var tapped_piece: Piece = board_view._node_for(tapped)
	board_view.hold(tapped, false)
	tapped_piece._lift_tween.custom_step(Piece.LIFT_SEC / 2.0)
	var half_scale := tapped_piece.scale
	main.game_state.move_piece(tapped, 4, 5)
	board_view.move_piece(tapped)
	_expect("move animation: keeps scaling up from the current size for a piece moved mid in-place scale-up", tapped_piece.scale == half_scale and tapped_piece._lift_tween.is_running())
	tapped_piece._lift_tween.custom_step(Piece.LIFT_SEC / 2.0)
	_expect("move animation: scales up to 1.15x for a piece moved mid in-place scale-up", tapped_piece.scale.is_equal_approx(base_scale * Piece.SELECTED_SCALE))
	await _wait_for_animation()

	var mover: PieceState = main.game_state.get_piece(5, 6)
	var mover_piece: Piece = board_view._node_for(mover)
	var record: MoveRecord = await main.move_executor.execute(mover, 5, 5, PromotionMode.Type.FORCE_STAY)
	_expect("move animation: finishes the move after the piece returns to original size", record != null and mover_piece.scale.is_equal_approx(base_scale) and not mover_piece._lift_tween.is_running())

	var raised: PieceState = main.game_state.get_piece(8, 6)
	var raised_piece: Piece = board_view._node_for(raised)
	var raised_base_scale := raised_piece.scale
	main.game_state.move_piece(raised, 8, 5)
	board_view.move_piece(raised)
	raised_piece._lift_tween.custom_step(Piece.LIFT_SEC)
	raised_piece._slide_tween.custom_step(GameConfig.PIECE_MOVE_TIME_SEC)
	_expect("move animation: stays lifted and above other pieces after the slide before landing", raised_piece.lift == 1.0 and raised_piece.z_index > 0)
	main.game_state.move_piece(raised, 8, 6)
	board_view.place_piece(raised)
	_expect("place_piece: lowers a piece still raised after its slide", raised_piece.z_index == 0)
	_expect("place_piece: returns a piece still raised after its slide to original size", raised_piece.scale.is_equal_approx(raised_base_scale))

	var lifted: PieceState = main.game_state.get_piece(7, 6)
	var lifted_piece: Piece = board_view._node_for(lifted)
	board_view.hold(lifted, false)
	lifted_piece._lift_tween.custom_step(Piece.LIFT_SEC)
	main.game_state.move_piece(lifted, 7, 5)
	board_view.place_piece(lifted)
	_expect("place_piece: returns a scaled-up piece to original size", lifted_piece.scale.is_equal_approx(base_scale) and not lifted_piece._lift_tween.is_running())
	_expect("place_piece: resets the lift of a scaled-up piece", lifted_piece.lift == 0.0)


func _check_landing_interrupted(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(6, 6)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale

	var stopped := [false]
	var scale_on_return := [Vector2.ZERO]
	var land_and_stop := func() -> void:
		await piece.play_landing()
		stopped[0] = true
		scale_on_return[0] = piece.scale
	land_and_stop.call()
	piece._lift_tween.custom_step(Piece.LANDING_SEC / 4.0)
	piece.stop_motion()
	_expect("play_landing: returns when stop_motion stops the landing", stopped[0])
	_expect("play_landing: returns after stop_motion restores the original size", scale_on_return[0].is_equal_approx(base_scale))

	var replaced := [false]
	var lift_running_on_return := [false]
	var land_and_lift := func() -> void:
		await piece.play_landing()
		replaced[0] = true
		lift_running_on_return[0] = piece._lift_tween != null and piece._lift_tween.is_running()
	land_and_lift.call()
	piece.lift_to(1.0)
	_expect("play_landing: returns when lift_to replaces the landing", replaced[0])
	_expect("play_landing: returns after lift_to starts the new lift", lift_running_on_return[0])
	_settle(piece)

	var first_returned := [false]
	var second_returned := [false]
	var first_landing := func() -> void:
		await piece.play_landing()
		first_returned[0] = true
	var second_landing := func() -> void:
		await piece.play_landing()
		second_returned[0] = true
	first_landing.call()
	second_landing.call()
	_expect("play_landing: returns the earlier call when a new landing replaces it", first_returned[0])
	_expect("play_landing: keeps the new call waiting until its own landing ends", not second_returned[0])
	_settle(piece)
	_expect("play_landing: returns the new call when its own landing ends", second_returned[0])

	var replaced_returned := [false]
	var land_then_land_again := func() -> void:
		await piece.play_landing()
		piece.play_landing()
	var replaced_landing := func() -> void:
		await piece.play_landing()
		replaced_returned[0] = true
	land_then_land_again.call()
	replaced_landing.call()
	_expect("play_landing: returns a call whose landing a resumed caller replaces at once", replaced_returned[0])
	_settle(piece)


func _check_drop_animation(main: Node2D) -> void:
	var board_view = main.board_view
	var stand: PieceStand = main.sente_piece_stand
	var state: PieceState = main.game_state.get_piece(4, 2)
	main.game_state.capture(state)
	board_view.capture_piece(state)
	stand.update_layout(true)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale
	var stand_position: Vector2 = board_view.position_of(state)

	main.game_state.drop_piece(state, 4, 4)
	board_view.drop_piece(state)
	_expect("drop animation: moves the piece node onto the board", piece.get_parent() == main.board)
	_expect("drop animation: starts from the piece stand position", piece.position.distance_to(stand_position) < 1.0)
	piece._lift_tween.custom_step(Piece.LIFT_SEC * Piece.DROP_LIFT)
	_expect("drop animation: scales up to 1.25x before reaching the drop square", piece.scale.is_equal_approx(base_scale * Piece.DROP_SCALE) and piece.position != _cell_position(4, 4))
	_expect("drop animation: lifts higher than a board move", piece.lift > 1.0)

	await _wait_for_animation()
	_expect("drop animation: reaches the drop square", piece.position == _cell_position(4, 4))
	board_view.land_piece(state, true)
	piece._lift_tween.custom_step(Piece.LANDING_SEC / 2.0)
	_expect("drop animation: shrinks to 0.93x in 0.06 s on landing", piece.scale.is_equal_approx(base_scale * Piece.DROP_LANDING_SCALE))
	_settle(piece)
	_expect("drop animation: restores the draw order after landing", piece.z_index == 0)


func _check_drop_strength(main: Node2D) -> void:
	var board_view = main.board_view
	main._reset_game(MatchSettings.new())
	await process_frame
	var stand: PieceStand = main.sente_piece_stand
	var tapped: PieceState = main.game_state.get_piece(3, 0)
	var carried: PieceState = main.game_state.get_piece(2, 0)
	var dropped: PieceState = main.game_state.get_piece(1, 0)
	for captured: PieceState in [tapped, carried, dropped]:
		main.game_state.capture(captured)
		board_view.capture_piece(captured)
	stand.update_layout(true)
	var tapped_piece: Piece = board_view._node_for(tapped)
	var carried_piece: Piece = board_view._node_for(carried)
	var dropped_piece: Piece = board_view._node_for(dropped)
	var base_scale := tapped_piece.scale

	board_view.hold(tapped, false)
	_settle(tapped_piece)
	main.game_state.drop_piece(tapped, 3, 4)
	board_view.drop_piece(tapped)
	_expect("drop animation: keeps rising from 1.15x for a tapped piece in hand", tapped_piece.lift == 1.0 and tapped_piece._lift_tween.is_running())
	tapped_piece._lift_tween.custom_step(Piece.LIFT_SEC * (Piece.DROP_LIFT - 1.0))
	_expect("drop animation: scales a tapped piece in hand up to 1.25x", tapped_piece.scale.is_equal_approx(base_scale * Piece.DROP_SCALE))
	await _wait_for_animation()
	board_view.land_piece(tapped, true)
	_settle(tapped_piece)

	board_view.hold(carried)
	carried_piece.global_position = main.board.to_global(_cell_position(5, 4) + Vector2(20, -20))
	main.move_executor.execute(carried, 5, 4, PromotionMode.Type.FORCE_STAY)
	_expect("drop animation: centers a piece in hand carried over the drop square at once", carried_piece.position == _cell_position(5, 4))
	_expect("drop animation: does not slide a piece in hand carried over the drop square", carried_piece._slide_tween == null or not carried_piece._slide_tween.is_running())
	carried_piece._lift_tween.custom_step(Piece.LANDING_SEC / 2.0)
	_expect("drop animation: shrinks a piece in hand carried over the drop square to 0.93x", carried_piece.scale.is_equal_approx(base_scale * Piece.DROP_LANDING_SCALE))
	await _wait_for_animation()

	main.move_executor.execute(dropped, 6, 4, PromotionMode.Type.FORCE_STAY)
	dropped_piece._slide_tween.custom_step(GameConfig.PIECE_MOVE_TIME_SEC)
	dropped_piece._lift_tween.custom_step(Piece.LANDING_SEC / 2.0)
	_expect("move_executor: lands a dropped piece with the 0.93x squash", dropped_piece.scale.is_equal_approx(base_scale * Piece.DROP_LANDING_SCALE))
	await _wait_for_animation()


func _check_capture_after_landing(main: Node2D) -> void:
	var state: PieceState = main.game_state.get_piece(2, 5)
	var captured_state: PieceState = main.game_state.get_piece(2, 2)
	var captured_piece: Piece = main.board_view._node_for(captured_state)

	main.move_executor.execute(state, 2, 2, PromotionMode.Type.FORCE_STAY)
	_expect("capture animation: keeps the captured piece on the board until the moving piece arrives", captured_piece.get_parent() == main.board)

	await _wait_for_animation()
	_expect("capture animation: sends the captured piece to the piece stand on arrival", captured_piece.get_parent() == main.sente_piece_stand)
	_expect("capture animation: brings the moving piece to the destination", main.board_view._node_for(state).position == _cell_position(2, 2))


func _check_input_blocked_while_moving(main: Node2D) -> void:
	main._reset_game(MatchSettings.new())
	await process_frame

	var state: PieceState = main.game_state.get_piece(6, 6)
	main._on_move_submitted(state, 6, 5, PromotionMode.Type.FORCE_STAY)
	_expect("move submission: disables the new game button while the piece moves", main.new_game_button.disabled)
	_expect("move submission: disables the resign button while the piece moves", main.resign_button.disabled)

	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = main.board.to_global(_cell_position(2, 6))
	main._unhandled_input(event)
	_expect("move submission: ignores clicks while the piece moves", main.input_controller._holding_state == null)

	var deadline := Time.get_ticks_msec() + 10000
	while main.game_state.move_count < 2 and Time.get_ticks_msec() < deadline:
		await process_frame
	await _wait_for_animation()
	_expect("move submission: lets the AI play after the piece arrives", main.game_state.move_count == 2)
	_expect("move submission: enables the new game button after the AI piece finishes moving", not main.new_game_button.disabled)


func _check_capture_flight(main: Node2D) -> void:
	var board_view = main.board_view
	main._reset_game(MatchSettings.new())
	await process_frame
	var stand: PieceStand = main.sente_piece_stand
	var captured: PieceState = main.game_state.get_piece(1, 2)
	var piece: Piece = board_view._node_for(captured)
	var base_scale := piece.scale
	var start_position := stand.to_local(piece.global_position)
	main.game_state.capture(captured)
	board_view.capture_piece(captured)
	_expect("capture animation: starts a captured gote piece toward the stand still rotated 180 degrees", is_equal_approx(fposmod(piece.rotation_degrees, 360.0), 180.0) and piece.position.distance_to(start_position) < 1.0)
	_expect("piece stand: piece_at skips a piece in flight to the stand", stand.piece_at(piece.position) == null)
	var target := stand._slot_center(0)
	stand._layout_tweens[0].custom_step(GameConfig.PIECE_MOVE_TIME_SEC / 2.0)
	_expect("capture animation: decelerates toward the stand, covering 80% of the way by half time", piece.position.distance_to(target) < start_position.distance_to(target) * 0.2)
	piece._lift_tween.custom_step(Piece.LIFT_SEC)
	_expect("capture animation: scales up to 1.15x in flight to the stand", piece.scale.is_equal_approx(base_scale * Piece.SELECTED_SCALE))
	piece._turn_tween.custom_step(GameConfig.PIECE_MOVE_TIME_SEC / 2.0)
	_expect("capture animation: rotates clockwise from 180 degrees in flight to the stand", fposmod(piece.rotation_degrees, 360.0) > 180.0 and fposmod(piece.rotation_degrees, 360.0) < 360.0)
	stand._layout_tweens[0].custom_step(GameConfig.PIECE_MOVE_TIME_SEC)
	_expect("piece stand: piece_at skips a piece in its slot still shrinking back to original size", piece.position == target and stand.piece_at(piece.position) == null)
	await _wait_for_animation()
	_expect("capture animation: sets a piece captured by sente to 0 degrees on reaching the stand", piece.rotation_degrees == 0.0)
	_expect("capture animation: returns to original size without a 0.96x squash on reaching the stand", piece.squash == 1.0 and piece.scale.is_equal_approx(base_scale))
	_expect("capture animation: restores the draw order on reaching the stand", piece.z_index == 0)
	_expect("piece stand: piece_at returns a piece back to original size in its slot", stand.piece_at(piece.position) == captured)

	var first: PieceState = main.game_state.get_piece(3, 2)
	var second: PieceState = main.game_state.get_piece(5, 2)
	var first_piece: Piece = board_view._node_for(first)
	main.game_state.capture(first)
	board_view.capture_piece(first)
	_expect("capture animation: draws a piece in flight above the other pieces on the stand", first_piece.z_index > piece.z_index and piece.visible)
	first_piece._lift_tween.custom_step(Piece.LIFT_SEC)
	main.game_state.capture(second)
	board_view.capture_piece(second)
	_expect("capture animation: stops the earlier piece in flight when the same piece type is captured", not first_piece.is_in_flight and first_piece.scale.is_equal_approx(base_scale) and first_piece.rotation_degrees == 0.0)
	_expect("capture animation: hides the earlier piece in flight when the same piece type is captured", not first_piece.visible)

	var rook: PieceState = main.game_state.get_piece(1, 1)
	var bishop: PieceState = main.game_state.get_piece(7, 1)
	var rook_piece: Piece = board_view._node_for(rook)
	main.game_state.capture(rook)
	board_view.capture_piece(rook)
	main.game_state.capture(bishop)
	board_view.capture_piece(bishop)
	await _wait_for_animation()
	_expect("capture animation: lands in the relaid-out slot when another piece is captured in flight", rook_piece.position == stand._slot_center(2))
	_expect("capture animation: ends at 0 degrees and original size when another piece is captured in flight", rook_piece.rotation_degrees == 0.0 and rook_piece.scale.is_equal_approx(base_scale) and not rook_piece.is_in_flight)

	var reviving: PieceState = main.game_state.get_piece(3, 0)
	var reviving_piece: Piece = board_view._node_for(reviving)
	main.game_state.capture(reviving)
	board_view.capture_piece(reviving)
	main.game_state.uncapture(reviving, 3, 0, false)
	board_view.revive_piece(reviving)
	_expect("revive_piece: stops a piece in flight to the stand and returns it to its origin square", not reviving_piece.is_in_flight and reviving_piece.scale.is_equal_approx(base_scale) and is_equal_approx(reviving_piece.rotation_degrees, 180.0) and reviving_piece.position == _cell_position(3, 0))

	var landing: PieceState = main.game_state.get_piece(2, 2)
	var landing_piece: Piece = board_view._node_for(landing)
	main.game_state.capture(landing)
	board_view.capture_piece(landing)
	landing_piece._lift_tween.custom_step(Piece.LIFT_SEC)
	for tween: Tween in stand._layout_tweens.duplicate():
		tween.custom_step(GameConfig.PIECE_MOVE_TIME_SEC)
	_expect("capture animation: is not yet back to original size right after reaching its slot", landing_piece.is_in_flight and landing_piece.lift > 0.0)
	stand.update_layout(true)
	_expect("update_layout: immediate relayout stops a piece in its slot still shrinking back", not landing_piece.is_in_flight and landing_piece.scale.is_equal_approx(base_scale))

	var turning: PieceState = main.game_state.get_piece(6, 2)
	var turning_piece: Piece = board_view._node_for(turning)
	main.game_state.capture(turning)
	board_view.capture_piece(turning)
	stand.update_layout(true)
	_expect("update_layout: immediate relayout stops a piece in flight to the stand", not turning_piece.is_in_flight and turning_piece.scale.is_equal_approx(base_scale) and turning_piece.rotation_degrees == 0.0)


func _check_count_on_arrival(main: Node2D) -> void:
	var board_view = main.board_view
	main._reset_game(MatchSettings.new())
	await process_frame
	var stand: PieceStand = main.sente_piece_stand
	var first: PieceState = main.game_state.get_piece(0, 2)
	main.game_state.capture(first)
	board_view.capture_piece(first)
	_expect("piece stand: shows no count while the first piece of a type is in flight", not stand._labels.has(PieceState.Type.PAWN) or not stand._labels[PieceState.Type.PAWN].visible)
	await _wait_for_animation()

	var second: PieceState = main.game_state.get_piece(1, 2)
	main.game_state.capture(second)
	board_view.capture_piece(second)
	_expect("piece stand: keeps the count hidden while a second piece of the type is in flight", not stand._labels.has(PieceState.Type.PAWN) or not stand._labels[PieceState.Type.PAWN].visible)
	stand._layout_tweens[0].custom_step(1.0)
	_expect("piece stand: shows a count of 2 when the second piece reaches the stand", stand._labels[PieceState.Type.PAWN].visible and stand._labels[PieceState.Type.PAWN].text == "2")

	var third: PieceState = main.game_state.get_piece(2, 2)
	main.game_state.capture(third)
	board_view.capture_piece(third)
	_expect("piece stand: keeps showing 2 while a third piece of the type is in flight", stand._labels[PieceState.Type.PAWN].text == "2")
	var fourth: PieceState = main.game_state.get_piece(3, 2)
	main.game_state.capture(fourth)
	board_view.capture_piece(fourth)
	_expect("piece stand: counts the earlier piece stopped mid-flight but not the one still in flight", stand._labels[PieceState.Type.PAWN].text == "3")
	await _wait_for_animation()
	_expect("piece stand: shows a count of 4 once every captured piece has arrived", stand._labels[PieceState.Type.PAWN].text == "4")

	var fifth: PieceState = main.game_state.get_piece(4, 2)
	main.game_state.capture(fifth)
	board_view.capture_piece(fifth)
	stand.update_layout(true)
	_expect("piece stand: shows the full count at once on an immediate relayout mid-flight", stand._labels[PieceState.Type.PAWN].text == "5")

	main._reset_game(MatchSettings.new())
	await process_frame
	for coord: Vector2i in [Vector2i(0, 2), Vector2i(2, 0), Vector2i(6, 0)]:
		var captured: PieceState = main.game_state.get_piece(coord.x, coord.y)
		main.game_state.capture(captured)
		board_view.capture_piece(captured)
	await _wait_for_animation()
	stand.set_horizontal(true)
	var leaving: Piece = board_view._node_for(main.game_state.find_hand_piece(false, PieceState.Type.PAWN))
	leaving.reparent(main.board)
	stand.update_layout()
	_expect("piece stand: keeps the count of another type sliding to its new slot on a horizontal stand", stand._labels[PieceState.Type.SILVER].visible and stand._labels[PieceState.Type.SILVER].text == "2")
	stand.set_horizontal(false)


func _check_carried_piece_lands_at_once(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(0, 6)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale

	board_view.hold(state)
	piece.position = _cell_position(0, 5) + Vector2(30, -30)
	main.game_state.move_piece(state, 0, 5)
	board_view.move_piece(state)
	_expect("move animation: centers a piece carried over the destination with the mouse at once", piece.position == _cell_position(0, 5) and piece.z_index == 0)
	_expect("move animation: does not scale up a piece carried over the destination with the mouse", piece.scale.is_equal_approx(base_scale))
	board_view.land_piece(state)
	piece._lift_tween.custom_step(Piece.LANDING_SEC / 2.0)
	_expect("move animation: shrinks a piece carried over the destination with the mouse to 0.96x", piece.scale.is_equal_approx(base_scale * Piece.LANDING_SCALE))
	_settle(piece)


func _check_promotion_flip(main: Node2D) -> void:
	var board_view = main.board_view
	var state: PieceState = main.game_state.get_piece(2, 2)
	var piece: Piece = board_view._node_for(state)
	var base_scale := piece.scale

	main.game_state.set_promoted(state, true)
	board_view.flip_piece(state)
	_expect("promotion flip: keeps the front up early in the flip", not piece.shows_back())
	piece._flip_tween.custom_step(Piece.FLIP_TIME_SEC / 4.0)
	_expect("promotion flip: turns partway mid flip", piece.flip_angle > 0.0 and piece.flip_angle < PI)

	await _wait_for_animation()
	_expect("promotion flip: shows the back after the flip", piece.shows_back() and is_equal_approx(piece.flip_angle, PI))
	_expect("promotion flip: returns to original size after the flip", piece.scale.is_equal_approx(base_scale))

	var lance_state: PieceState = main.game_state.get_piece(0, 8)
	var lance_piece: Piece = board_view._node_for(lance_state)
	main.game_state.move_piece(lance_state, 0, 3)
	board_view.place_piece(lance_state)
	main.move_executor.execute(lance_state, 0, 1, PromotionMode.Type.FORCE_PROMOTE)
	await create_timer(0.1).timeout
	_expect("promotion flip: flips while moving for a move known to promote", lance_piece.flip_angle > 0.0 and lance_piece.flip_angle < PI and lance_piece.position != _cell_position(0, 1))
	await _wait_for_animation()
	_expect("promotion flip: shows the promoted character at the destination after flipping in motion", lance_piece.position == _cell_position(0, 1) and lance_piece.shows_back() and lance_piece.scale.is_equal_approx(base_scale))

	var carried_state: PieceState = main.game_state.get_piece(6, 6)
	var carried_piece: Piece = board_view._node_for(carried_state)
	var target_state: PieceState = main.game_state.get_piece(8, 0)
	var target_piece: Piece = board_view._node_for(target_state)
	main.game_state.move_piece(carried_state, 8, 1)
	board_view.place_piece(carried_state)
	board_view.hold(carried_state)
	carried_piece.position = _cell_position(8, 0) + Vector2(10, 10)
	main.move_executor.execute(carried_state, 8, 0, PromotionMode.Type.FORCE_PROMOTE)
	_expect("promotion flip: sends the captured piece to the stand without waiting for the flip", target_piece.get_parent() == main.sente_piece_stand)
	await _wait_for_animation()
	_expect("promotion flip: also flips a piece carried over the destination with the mouse", carried_piece.shows_back() and carried_piece.scale.is_equal_approx(base_scale))

	var pawn_state: PieceState = main.game_state.get_piece(8, 6)
	var pawn_piece: Piece = board_view._node_for(pawn_state)
	var record: MoveRecord = await main.move_executor.execute(pawn_state, 8, 5, PromotionMode.Type.FORCE_PROMOTE)
	_expect("promotion flip: finishes a promoting move after the flip ends", pawn_piece.shows_back() and pawn_piece.scale.is_equal_approx(base_scale) and record.is_promotion)
	_expect("promotion flip: restores the draw order after a promoting move", pawn_piece.z_index == 0)
	var stopped_state: PieceState = main.game_state.get_piece(1, 6)
	var stopped: Piece = board_view._node_for(stopped_state)
	main.game_state.set_promoted(stopped_state, true)
	board_view.flip_piece(stopped_state)
	stopped._flip_tween.custom_step(Piece.FLIP_TIME_SEC / 2.0)
	stopped.stop_motion()
	_expect("promotion flip: snaps to the back when stopped mid flip", is_equal_approx(stopped.flip_angle, PI))
	main.game_state.set_promoted(stopped_state, false)
	stopped.refresh_display()
	_expect("promotion flip: turns face up at once when the piece is no longer promoted", is_zero_approx(stopped.flip_angle))
	main.game_state.set_promoted(stopped_state, true)
	stopped.refresh_display()
	main.game_state.set_promoted(stopped_state, false)
	board_view.capture_piece(stopped_state)
	_expect("promotion flip: puts a captured promoted piece on the stand face up without turning", not stopped.shows_back() and (stopped._flip_tween == null or not stopped._flip_tween.is_running()))
	board_view.revive_piece(stopped_state)


func _check_flipped_board(main: Node2D) -> void:
	main.board_view.set_flipped(true)
	main.board_view.rebuild()
	var sente_pawn: PieceState = main.game_state.get_piece(2, 6)
	var gote_pawn: PieceState = main.game_state.get_piece(2, 2)
	_expect("piece orientation: rotates sente pieces 180 degrees when flipped", is_equal_approx(main.board_view._node_for(sente_pawn).rotation_degrees, 180.0))
	_expect("piece orientation: does not rotate gote pieces when flipped", main.board_view._node_for(gote_pawn).rotation_degrees == 0.0)
	_expect("position_of: returns the point-symmetric square center for a board piece when flipped", main.board_view.position_of(sente_pawn) == main.board.cell_to_position(2, 6) and main.board.cell_to_position(2, 6) == Vector2(455, 175))
	_expect("piece stand: puts the sente stand on the far side and gote on the near side when flipped", main.sente_piece_stand.is_far_side() and not main.gote_piece_stand.is_far_side())
	main.input_controller.handle_tap(Vector2i(2, 6), sente_pawn, true)
	_expect("selection frame: sits at the point-symmetric position of the selected square when flipped", main.board._selection_rect.position == Vector2(420, 140))
	main.input_controller.cancel_holding()
	main._hint_moves.assign([{"is_drop": false, "from_col": 2, "from_row": 6, "to_col": 2, "to_row": 5, "piece_type": PieceState.Type.PAWN, "is_promotion": false, "win_rate": 0.5}])
	main._show_hint_arrows()
	_expect("hint arrow: points to the point-symmetric destination square center when flipped", main.board._hint_arrows[0]._to == main.board.cell_to_position(2, 5))
	main.board.clear_hint_arrows()
	main.board_view.set_flipped(false)
	main.board_view.rebuild()
	_expect("piece orientation: resets sente piece rotation to 0 degrees when unflipped", main.board_view._node_for(sente_pawn).rotation_degrees == 0.0)
	_expect("piece stand: moves the sente stand back to the near side when unflipped", not main.sente_piece_stand.is_far_side())

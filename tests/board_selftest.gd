extends SceneTree


var _failures := 0


func _initialize() -> void:
	_check_texture_files()
	_check_surfaces()
	_check_frame_rects()

	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	await _check_promoted_text(main)
	await _check_last_move(main)
	await _check_move_origin_flash(main)
	_check_guides(main)
	_check_check_highlight(main)
	_check_flipped_coordinates(main)
	await _check_check_highlight_in_one_frame()
	await _check_check_seal()
	await _check_checkmate_seal()

	main.queue_free()
	for i in 10:
		await process_frame

	print("== board_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _check_texture_files() -> void:
	for file_name: String in ["inlay.svg", "kaya.webp", "maple.png", "table.webp", "phone-table.webp"]:
		var path := "res://assets/images/yubae/" + file_name
		var import := ConfigFile.new()
		_expect("image files: %s loads as a texture" % file_name, ResourceLoader.exists(path) and load(path) is Texture2D)
		_expect("image files: %s generates mipmaps on import" % file_name, import.load(path + ".import") == OK and import.get_value("params", "mipmaps/generate", false) == true)


func _check_surfaces() -> void:
	var stand: PieceStand = load("res://scenes/piece_stand/piece_stand.tscn").instantiate()
	root.add_child(stand)
	_expect("board: uses the board wood grain image on its top face", Board.SURFACE_TEXTURE.resource_path.ends_with("/yubae/kaya.webp") and Board.SURFACE_TEXTURE.get_width() >= 756)
	_expect("board: places 4 star points where the 3rd and 6th lines cross", Board.STAR_POINTS == [Vector2(210, 210), Vector2(420, 210), Vector2(210, 420), Vector2(420, 420)])
	var table := Rect2(Vector2.ZERO, Background.TABLE.get_size())
	_expect("piece stand: the edge fits on the wood texture", table.encloses(PieceStand.EDGE_REGION))
	_expect("piece stand: starts with the inlay on an empty stand", stand._empty and PieceStand.INLAY.get_width() > 0)
	for horizontal in [false, true]:
		stand.set_horizontal(horizontal)
		stand.is_board_flipped = false
		var near := stand._wood_region()
		stand.is_board_flipped = true
		var far := stand._wood_region()
		_expect("piece stand: both faces fit on the wood texture", table.encloses(near) and table.encloses(far))
		_expect("piece stand: the two faces have different grain", near != far)
		_expect("piece stand: uses a wide sample in portrait", (near.size.aspect() > 4.0) == horizontal)
	stand.queue_free()


func _check_promoted_text(main: Node2D) -> void:
	var gote: Piece = main.board_view._node_for(main.game_state.get_piece(2, 2))
	_expect("piece label: shows the front of an unpromoted piece", not gote.shows_back())
	main.game_state.set_promoted(gote.state, true)
	await gote.play_flip()
	_expect("piece label: shows the back of a promoted piece after the flip", gote.shows_back())


func _check_frame_rects() -> void:
	var cell := Rect2(0, 0, 70, 70)
	var rects := Board.frame_rects(cell, 4.0)
	var area := 0.0
	for r in rects:
		area += r.get_area()
	_expect("selection frame: splits the band into 4 rects inside the square", rects.size() == 4 and rects.all(func(r: Rect2) -> bool: return cell.encloses(r)))
	_expect("selection frame: 4 rects fill the 4px band without overlapping", is_equal_approx(area, 70.0 * 70.0 - 62.0 * 62.0))


func _check_last_move(main: Node2D) -> void:
	var board: Board = main.board
	board.update_last_move_highlight(2, 5)
	_expect("last-move highlight: uses a translucent vermilion color", board._last_move_rect.color == Color("b2231166"))
	_expect("last-move highlight: draws below the pieces", board._last_move_rect.get_index() == 0)
	_expect("last-move highlight: starts fully transparent", board._last_move_rect.modulate.a == 0.0)
	await create_timer(0.3).timeout
	_expect("last-move highlight: fades in over 0.2 s", board._last_move_rect.modulate.a == 1.0)
	await create_timer(0.6).timeout
	_expect("last-move highlight: does not blink after fading in", board._last_move_rect.modulate.a == 1.0)
	board.update_last_move_highlight(3, 5)
	await create_timer(0.1).timeout
	board.update_last_move_highlight(4, 5)
	_expect("last-move highlight: restarts the fade-in on the new square when a move is made mid-fade", board._last_move_rect.position == Vector2(4 * 70, 5 * 70) and board._last_move_rect.modulate.a == 0.0)
	await create_timer(0.3).timeout
	_expect("last-move highlight: stays opaque after the restarted fade-in", board._last_move_rect.modulate.a == 1.0)
	main.board_view.rebuild()
	board.update_last_move_highlight(2, 5)
	_expect("last-move highlight: still draws below the pieces after the board is rebuilt", board._last_move_rect.get_index() == 0)
	board.show_selection(Vector2i(2, 6))
	_expect("selection frame: draws in front of the move guide", board._selection_rect.z_index == 12)
	board.clear_overlays()


func _check_check_highlight(main: Node2D) -> void:
	var board: Board = main.board
	_expect("checked square: uses a translucent vermilion fill", Board.CHECK_FILL_COLOR == Color("bf1f15b5"))

	board.update_last_move_highlight(4, 7)
	board.show_check_highlight(4, 8)
	_expect("checked square: places the fill on the king's square", board._check_fill.position == Vector2(280, 560))
	_expect("checked square: draws the fill above the last-move highlight and below the pieces", _is_check_fill_between(board))

	board.clear_check_highlight()
	_expect("checked square: removes the fill when cleared", board._check_fill == null)

	board.clear_last_move_highlight()
	board.show_check_highlight(4, 8)
	board.update_last_move_highlight(4, 7)
	_expect("checked square: keeps the fill above a later last-move highlight and below the pieces", _is_check_fill_between(board))

	main.board_view.rebuild()
	_expect("checked square: removes the fill when the board is rebuilt", board._check_fill == null)
	board.clear_overlays()


func _check_flipped_coordinates(main: Node2D) -> void:
	var board: Board = main.board
	_expect("coordinate labels: start files at 9 and ranks at 1 from the top left when not flipped", board.col_label(0) == "９" and board.row_label(0) == "一")
	_expect("square position: puts the center of square (0, 0) at the top left when not flipped", board.cell_to_position(0, 0) == Vector2(35, 35))
	board.set_flipped(true)
	_expect("coordinate labels: draw files 1..9 from the left when flipped", board.col_label(0) == "１" and board.col_label(8) == "９")
	_expect("coordinate labels: draw ranks 9..1 from the top when flipped", board.row_label(0) == "九" and board.row_label(8) == "一")
	_expect("square position: places square centers point-symmetrically about the center when flipped", board.cell_to_position(2, 6) == Vector2(455, 175))
	_expect("square position: converts positions to squares point-symmetrically when flipped", board.position_to_cell(Vector2(455, 175)) == Vector2i(2, 6))
	var outside := board.position_to_cell(Vector2(-10, -10))
	_expect("square position: returns an off-board square for an off-board position when flipped", outside.x < 0 or outside.x >= 9 or outside.y < 0 or outside.y >= 9)
	board.update_last_move_highlight(2, 5)
	_expect("last-move highlight: is placed on the point-symmetric square when flipped", board._last_move_rect.position == Vector2(420, 210))
	board.show_check_highlight(4, 8)
	_expect("checked square: places the fill on the point-symmetric square when flipped", board._check_fill.position == Vector2(280, 0))
	board.show_selection(Vector2i(2, 6))
	_expect("selection frame: is placed on the point-symmetric square when flipped", board._selection_rect.position == Vector2(420, 140))
	board.clear_overlays()
	board.set_flipped(false)
	_expect("square position: restores the original square centers when unflipped", board.cell_to_position(2, 6) == Vector2(175, 455))


func _is_check_fill_between(board: Board) -> bool:
	var piece_indices := board.get_children().filter(func(child: Node) -> bool: return child is Piece and not child.is_queued_for_deletion()).map(func(child: Node) -> int: return child.get_index())
	return board._last_move_rect.get_index() < board._check_fill.get_index() and board._check_fill.get_index() < piece_indices.min()


func _check_check_highlight_in_one_frame() -> void:
	var board := Board.new()
	root.add_child(board)
	await process_frame
	board.show_check_highlight(4, 0)
	board.clear_check_highlight()
	await process_frame
	await process_frame
	_expect("checked square: removes the fill when cleared in the same frame it was shown", board._check_fill == null and board.get_child_count() == 0)

	board.show_check_highlight(4, 0)
	board.clear_check_highlight()
	board.show_check_highlight(4, 8)
	await process_frame
	await process_frame
	_expect("checked square: places the fill on the new square when cleared and reshown in one frame", board._check_fill != null and board._check_fill.position == Vector2(280, 560))
	board.queue_free()


func _check_check_seal() -> void:
	var board := Board.new()
	root.add_child(board)
	_expect("check mark: uses a translucent vermilion color", CheckSeal.COLOR == Color("b8322aeb"))
	board.play_check_seal()
	var seal: CheckSeal = board._check_seal
	_expect("check mark: measures 104x54 and tilts by -6 degrees", CheckSeal.SIZE == Vector2(104, 54) and is_equal_approx(seal.rotation, deg_to_rad(-6.0)))
	_expect("check mark: stays off the playing surface", not board.surface_rect().has_point(seal.global_position))
	board.fit(Vector2(422, 41), 78)
	board.set_seal_center(Vector2(1378, 467))
	_expect("check mark: stays anchored when the grid is scaled", seal.global_position.is_equal_approx(Vector2(1378, 467)))
	_expect("check mark: draws in front of the selection frame", seal.z_index > 12 and seal.z_index < 20)
	_expect("check mark: appears from 1.25x scale", seal.visible and seal.scale == Vector2.ONE * CheckSeal.START_SCALE)
	await create_timer(0.3).timeout
	_expect("check mark: holds at full size after the initial press", seal.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(seal.modulate.a, 1.0))
	board.play_check_seal()
	_expect("check mark: returns to 1.25x scale when replayed while shown", seal.visible and seal.scale == Vector2.ONE * 1.25)
	await create_timer(1.0).timeout
	_expect("check mark: stays visible at rest without a running tween", seal.visible and not board.is_check_seal_playing() and is_equal_approx(seal.modulate.a, 1.0))
	_expect("check mark: settles at 80% size and a gentler tilt", seal.scale.is_equal_approx(Vector2.ONE * 0.8) and is_equal_approx(seal.rotation_degrees, -4.0))
	board.dismiss_check_seal()
	await create_timer(0.15).timeout
	_expect("check mark: can fade away from the resting state", not seal.visible)
	board.play_check_seal()
	_expect("check mark: restores the initial tilt on the next check", is_equal_approx(seal.rotation_degrees, -6.0))
	board.cancel_check_seal()
	_expect("check mark: disappears immediately when canceled", not board.is_check_seal_playing() and not seal.visible)
	board.play_check_seal()
	board.dismiss_check_seal()
	_expect("check mark: starts fading out without waiting when dismissed", seal.visible and CheckSeal.DISMISS_SEC == 0.08)
	await create_timer(0.15).timeout
	_expect("check mark: disappears about 0.08 s after being dismissed", not board.is_check_seal_playing() and not seal.visible)
	board.dismiss_check_seal()
	_expect("check mark: stays hidden when dismissed while hidden", not board.is_check_seal_playing() and not seal.visible)
	board.play_check_seal()
	board.dismiss_check_seal()
	board.play_check_seal()
	await create_timer(0.20).timeout
	_expect("check mark: an interrupted fade cannot hide the next check", seal.visible and is_equal_approx(seal.modulate.a, 1.0))
	board.queue_free()


func _check_checkmate_seal() -> void:
	var board := Board.new()
	root.add_child(board)
	var started := Time.get_ticks_msec()
	await board.play_checkmate_seal()
	var seal: CheckSeal = board._check_seal
	_expect("checkmate mark: shows the checkmate characters and returns after fading out in about 0.85 s", seal._characters == CheckSeal.CHECKMATE_CHARACTERS and Time.get_ticks_msec() - started >= 800 and not seal.visible)
	board.play_check_seal()
	_expect("check mark: shows the check characters again after a checkmate mark", seal._characters == CheckSeal.CHECK_CHARACTERS)
	board.cancel_check_seal()
	var done := [false]
	var play := func() -> void:
		await board.play_checkmate_seal()
		done[0] = true
	play.call()
	board.dismiss_check_seal()
	await create_timer(0.15).timeout
	_expect("checkmate mark: returns when dismissed", done[0])
	board.queue_free()


func _check_guides(main: Node2D) -> void:
	var input_controller_script: GDScript = load("res://scripts/game/input_controller.gd")
	var destinations: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 4)]
	_expect("move guide: returns only destinations occupied by a piece as capture squares", input_controller_script.captures_among(destinations, main.game_state) == [Vector2i(2, 2)])

	var board: Board = main.board
	var captures: Array[Vector2i] = [Vector2i(2, 2)]
	board.show_guides(destinations, captures)
	_expect("move guide: shows the destinations and capture squares", board._active_guides == destinations and board._capture_guides == captures)
	_expect("move guide: draws between the hint arrows and the selection frame", board._guide_layer.z_index == 7)
	_expect("move guide: outlines the dots with a thin washi-colored rim", Board.GUIDE_DOT_RIM_COLOR == Color(WaTheme.WASHI, 0.7) and Board.GUIDE_DOT_RIM_WIDTH == 1.5)
	board.clear_guides()
	_expect("move guide: empties the destinations and capture squares when cleared", board._active_guides.is_empty() and board._capture_guides.is_empty())

	var gote_pawn: PieceState = main.game_state.get_piece(2, 2)
	main.game_state.move_piece(gote_pawn, 2, 5)
	main.board_view.place_piece(gote_pawn)
	main.input_controller.handle_tap(Vector2i(2, 6), main.game_state.get_piece(2, 6), true)
	_expect("move guide: marks destinations with an opponent piece as captures when a piece is selected", board._capture_guides == [Vector2i(2, 5)])
	main.input_controller.cancel_holding()


func _check_move_origin_flash(main: Node2D) -> void:
	var board: Board = main.board
	board.update_last_move_highlight(2, 5)
	board.flash_move_origin(2, 6)
	_expect("move origin: uses the last-move color", board._origin_rect.color == Board.LAST_MOVE_COLOR)
	_expect("move origin: draws below the pieces", board._origin_rect.get_index() == 0)
	_expect("move origin: starts fully transparent on the origin square", board._origin_rect.modulate.a == 0.0 and board._origin_rect.position == Vector2(2 * 70, 6 * 70))
	await create_timer(0.4).timeout
	_expect("move origin: is fully shown after fading in", board._origin_rect.modulate.a == 1.0)
	await create_timer(0.8).timeout
	_expect("move origin: is gone after about 1 s", board._origin_rect == null)
	_expect("move origin: leaves the last-move highlight in place", board._last_move_rect != null)

	board.flash_move_origin(2, 6)
	board.update_last_move_highlight(3, 5)
	_expect("move origin: clears at once when the next move is highlighted", board._origin_rect == null)
	board.flash_move_origin(2, 6)
	board.clear_last_move_highlight()
	_expect("move origin: clears at once when the last-move highlight is cleared", board._origin_rect == null)
	board.flash_move_origin(2, 6)
	await create_timer(0.6).timeout
	board.flash_move_origin(3, 6)
	await create_timer(0.5).timeout
	_expect("move origin: is not cleared by the earlier flash finishing", board._origin_rect != null and board._origin_rect.position == Vector2(3 * 70, 6 * 70))
	board.clear_overlays()

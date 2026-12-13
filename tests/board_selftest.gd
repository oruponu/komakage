extends SceneTree


var _failures := 0


func _initialize() -> void:
	_check_wood_texture()
	_check_shadow_texture()
	_check_tatami_texture()
	_check_texture_files()
	_check_surfaces()
	_check_frame_rects()

	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	await _check_piece_shadow(main)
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


func _near(a: Color, b: Color) -> bool:
	var tolerance := 1.5 / 255.0
	return absf(a.r - b.r) <= tolerance and absf(a.g - b.g) <= tolerance and absf(a.b - b.b) <= tolerance and absf(a.a - b.a) <= tolerance


func _grain_spread(image: Image, vertical_grain: bool) -> float:
	var worst := 0.0
	var lines := image.get_height() if vertical_grain else image.get_width()
	var length := image.get_width() if vertical_grain else image.get_height()
	for b in range(0, lines, 5):
		var lo := 1.0
		var hi := 0.0
		for a in length:
			var c := image.get_pixel(a, b) if vertical_grain else image.get_pixel(b, a)
			lo = minf(lo, c.get_luminance())
			hi = maxf(hi, c.get_luminance())
		worst = maxf(worst, (hi - lo) / hi)
	return worst


func _check_wood_texture() -> void:
	var board := WoodTexture.create_image(Vector2i(675, 675), true)
	_expect("wood grain: board image measures 675x675", board.get_size() == Vector2i(675, 675))
	_expect("wood grain: draws the board image with a top-to-bottom gradient", _near(board.get_pixel(0, 0), Color("#ECD9B5")) and _near(board.get_pixel(0, 674), Color("#E5CFA8")))
	_expect("wood grain: board image varies by at most 5% in brightness across the grain", _grain_spread(board, true) <= 0.05)
	var stand := WoodTexture.create_image(Vector2i(90, 490), false)
	_expect("wood grain: draws the vertical piece stand image with a left-to-right gradient", _near(stand.get_pixel(0, 0), Color("#ECD9B5")) and _near(stand.get_pixel(89, 10), Color("#E5CFA8")))
	_expect("wood grain: vertical stand image also varies by at most 5% in brightness across the grain", _grain_spread(stand, false) <= 0.05)


func _check_shadow_texture() -> void:
	var source := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	source.fill(Color.WHITE)
	var shadow := ShadowTexture.create_image(source, 8, 1, 1)
	var total := 0.0
	for y in shadow.get_height():
		for x in shadow.get_width():
			total += shadow.get_pixel(x, y).a
	_expect("piece shadow: image is the source image plus padding on every side", shadow.get_size() == Vector2i(20, 20))
	_expect("piece shadow: blurring keeps the total alpha of the source", absf(total - 16.0) < 0.5)
	_expect("piece shadow: blurs past the edge of the source shape", shadow.get_pixel(7, 10).a > 0.0 and shadow.get_pixel(0, 0).a == 0.0)
	_expect("piece shadow: draws in white", _near(Color(shadow.get_pixel(10, 10), 1.0), Color.WHITE))


func _check_tatami_texture() -> void:
	var image := TatamiTexture.create_image(Vector2i(256, 256))
	var base := Color("b3b58a")
	var dark := Color("2b262214")
	_expect("tatami: image measures 256x256", image.get_size() == Vector2i(256, 256))
	_expect("tatami: rows without weave lines use the base color", _near(image.get_pixel(0, 0), base) and _near(image.get_pixel(0, 5), base))
	_expect("tatami: dark weave line spans 3 rows with the darkest row in the middle", _near(image.get_pixel(0, 3), base.blend(dark)) and _near(image.get_pixel(0, 2), base.blend(Color(dark, dark.a / 2.0))) and _near(image.get_pixel(0, 4), image.get_pixel(0, 2)))
	_expect("tatami: light weave line spans 1 row", _near(image.get_pixel(0, 6), base.blend(Color("ffffff0f"))) and _near(image.get_pixel(0, 7), base))
	var uniform := true
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y) != image.get_pixel(0, y % 8):
				uniform = false
	_expect("tatami: horizontal weave lines repeat every 8px with no variation along a row", uniform)
	_expect("tatami: tiling vertically keeps the 8px line spacing", _near(image.get_pixel(0, 255), image.get_pixel(0, 7)))


func _check_texture_files() -> void:
	_expect_texture_size("image files: board wood grain measures 675x675", "res://assets/images/wood_board.png", Vector2(675, 675))
	_expect_texture_size("image files: vertical piece stand wood grain measures 90x490", "res://assets/images/wood_stand.png", Vector2(90, 490))
	_expect_texture_size("image files: horizontal piece stand wood grain measures 630x70", "res://assets/images/wood_stand_wide.png", Vector2(630, 70))
	_expect_texture_size("image files: piece shadow measures 304x304", "res://assets/images/piece_shadow.png", Vector2(304, 304))
	_expect_texture_size("image files: tatami measures 256x256", "res://assets/images/tatami.png", Vector2(256, 256))
	var tatami_import := ConfigFile.new()
	_expect("image files: tatami generates mipmaps on import", tatami_import.load("res://assets/images/tatami.png.import") == OK and tatami_import.get_value("params", "mipmaps/generate", false) == true)
	var piece_import := ConfigFile.new()
	_expect("image files: piece generates mipmaps on import", piece_import.load("res://assets/images/piece.png.import") == OK and piece_import.get_value("params", "mipmaps/generate", false) == true)


func _expect_texture_size(label: String, path: String, size: Vector2) -> void:
	if not ResourceLoader.exists(path):
		_expect(label, false)
		return
	var texture: Texture2D = load(path)
	_expect(label, texture.get_size() == size)


func _check_surfaces() -> void:
	var stand: PieceStand = load("res://scenes/piece_stand/piece_stand.tscn").instantiate()
	root.add_child(stand)
	_expect("board: uses the board wood grain image on its top face", Board.SURFACE_TEXTURE.get_size() == Vector2(675, 675))
	_expect("board: places 4 star points where the 3rd and 6th lines cross", Board.STAR_POINTS == [Vector2(210, 210), Vector2(420, 210), Vector2(210, 420), Vector2(420, 420)])
	_expect("piece stand: uses the vertical wood grain on its top face when vertical", stand.surface_texture() == PieceStand.SURFACE_TEXTURE)
	stand.set_horizontal(true)
	_expect("piece stand: switches to the horizontal wood grain when set horizontal", stand.surface_texture() == PieceStand.WIDE_SURFACE_TEXTURE)
	stand.set_horizontal(false)
	_expect("piece stand: switches back to the vertical wood grain when set vertical again", stand.surface_texture() == PieceStand.SURFACE_TEXTURE)
	stand.queue_free()


func _shadow_offset(piece: Piece) -> Vector2:
	return piece.to_global(piece._shadow.position) - piece.global_position


func _check_piece_shadow(main: Node2D) -> void:
	var sente: Piece = main.board_view._node_for(main.game_state.get_piece(2, 6))
	var gote: Piece = main.board_view._node_for(main.game_state.get_piece(4, 2))
	_expect("piece shadow: draws below the piece image", sente._shadow.get_index() == 0)
	var sprite: Sprite2D = sente.get_node("Sprite2D")
	_expect("piece: samples the piece image with linear filtering and mipmaps", sprite.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_expect("piece: keeps the default filter for the character and the shadow", sente.label.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE and sente._shadow.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE)
	_expect("piece shadow: offsets a sente piece's shadow by (2, 4) toward the lower right", _shadow_offset(sente).is_equal_approx(Vector2(2, 4)))
	_expect("piece shadow: offsets a gote piece's shadow by (2, 4) toward the lower right too", _shadow_offset(gote).is_equal_approx(Vector2(2, 4)))
	_expect("piece shadow: tints the white image with translucent dark brown", sente._shadow.modulate == Color("2a180866"))
	sente.set_held(true, false)
	sente._lift_tween.custom_step(Piece.LIFT_SEC / 2.0)
	_expect("piece shadow: mid-lift in place, offset is between (2, 4) and (3, 7) and opacity in between", _shadow_offset(sente).x > 2.0 and _shadow_offset(sente).x < 3.0 and _shadow_offset(sente).y > 4.0 and _shadow_offset(sente).y < 7.0 and sente._shadow.modulate.a > Color("2a180866").a and sente._shadow.modulate.a < Color("2a180880").a)
	_settle(sente)
	_expect("piece shadow: offsets by (3, 7) and darkens for a piece held in place", _shadow_offset(sente).is_equal_approx(Vector2(3, 7)) and sente._shadow.modulate == Color("2a180880"))
	sente.set_held(false, false)
	_settle(sente)
	_expect("piece shadow: restores the offset and opacity on release", _shadow_offset(sente).is_equal_approx(Vector2(2, 4)) and sente._shadow.modulate == Color("2a180866"))
	main.game_state.set_promoted(gote.state, true)
	await gote.play_flip()
	_expect("piece shadow: keeps the (2, 4) lower-right offset after the promotion flip", _shadow_offset(gote).is_equal_approx(Vector2(2, 4)))


func _check_promoted_text(main: Node2D) -> void:
	var gote: Piece = main.board_view._node_for(main.game_state.get_piece(2, 2))
	_expect("piece label: draws an unpromoted piece's text in black", gote.label.modulate == Color.BLACK)
	main.game_state.set_promoted(gote.state, true)
	await gote.play_flip()
	_expect("piece label: draws a promoted piece's text in crimson", gote.label.modulate == Color("8f1d21"))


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
	_expect("last-move highlight: uses a translucent vermilion color", board._last_move_rect.color == Color("b8322a4d"))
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
	_expect("checked square: uses a translucent vermilion fill", Board.CHECK_FILL_COLOR == Color("b8322a40"))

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
	_expect("check mark: measures 170px and tilts by -6 degrees", CheckSeal.SIZE == 170.0 and is_equal_approx(seal.rotation, deg_to_rad(-6.0)))
	_expect("check mark: is placed at the board center", seal.position == Vector2(315, 315))
	_expect("check mark: draws in front of the selection frame", seal.z_index == 20)
	_expect("check mark: appears from 1.25x scale", seal.visible and seal.scale == Vector2.ONE * CheckSeal.START_SCALE)
	_expect("check mark: appears in 0.15 s, holds for 0.5 s and fades out in 0.2 s", CheckSeal.PRESS_SEC == 0.15 and CheckSeal.HOLD_SEC == 0.5 and CheckSeal.FADE_SEC == 0.2)
	await create_timer(0.4).timeout
	board.play_check_seal()
	_expect("check mark: returns to 1.25x scale when replayed while shown", seal.visible and seal.scale == Vector2.ONE * 1.25)
	await create_timer(0.6).timeout
	_expect("check mark: restarts from the beginning when replayed while shown", board.is_check_seal_playing() and seal.visible)
	await create_timer(0.5).timeout
	_expect("check mark: disappears after about 0.85 s", not board.is_check_seal_playing() and not seal.visible)
	board.play_check_seal()
	board.cancel_check_seal()
	_expect("check mark: disappears immediately when canceled", not board.is_check_seal_playing() and not seal.visible)
	board.play_check_seal()
	board.dismiss_check_seal()
	_expect("check mark: starts fading out without waiting when dismissed", seal.visible and CheckSeal.DISMISS_SEC == 0.08)
	await create_timer(0.15).timeout
	_expect("check mark: disappears about 0.08 s after being dismissed", not board.is_check_seal_playing() and not seal.visible)
	board.dismiss_check_seal()
	_expect("check mark: stays hidden when dismissed while hidden", not board.is_check_seal_playing() and not seal.visible)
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

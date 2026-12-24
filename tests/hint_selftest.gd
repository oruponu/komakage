extends SceneTree


const START_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1"
const NON_BOOK_SENTE_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b P 1"
const NON_BOOK_GOTE_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL w p 1"
const MATE_IN_ONE_SFEN = "4k4/9/4G4/9/9/9/9/9/4K4 b G 1"
const MATED_SFEN = "4k4/9/9/9/4l4/9/9/4g4/4K4 b - 1"
const MIDGAME_GOTE_SFEN = "l6nl/5+P1gk/2np1S3/p1p4Pp/3P2Sp1/1PPb2P1P/P5GS1/R8/LN4bKL w RGgsn5p 1"
const MIDGAME_SENTE_SFEN = "lkB4nl/8r/1sg5p/p1p2Bpp1/1Ps2p3/Pp4P1P/3s1PN2/KG1+p5/LN6L b rgGSN5P 1"
const MOVER_SOURCE = "extends Node2D\n\nfunc _process(_delta: float) -> void:\n\tposition.x += 1.0\n"
const WATCHER_SOURCE = "extends Node\n\nvar arrows: Array = []\nvar mover: Node2D\nvar frames := 0\nvar mismatches := 0\n\nfunc _process(_delta: float) -> void:\n\tframes += 1\n\tfor arrow in arrows:\n\t\tif arrow._from != mover.position:\n\t\t\tmismatches += 1\n"


var _failures := 0


func _initialize() -> void:
	root.get_node("GameConfig").save_path = ""
	_check_book()
	_check_ordering("non-book position (sente to move)", NON_BOOK_SENTE_SFEN)
	_check_ordering("non-book position (gote to move)", NON_BOOK_GOTE_SFEN)
	_check_ordering("middlegame position (gote to move)", MIDGAME_GOTE_SFEN)
	_check_ordering("middlegame position (sente to move)", MIDGAME_SENTE_SFEN)
	_check_mate()
	_check_mated()
	_check_invalid_count()
	_check_arrow_lifecycle()
	_check_arrow_style()
	await _check_arrow_source()
	await _check_arrow_reuse()
	await _check_filter()
	await _check_promotion_decision()
	await _check_move_submission_stops_analysis()
	await _check_last_hand_piece_drop()
	await _check_end_game_stops_analysis()
	await _check_search_failed()
	await _check_arrows_follow_analysis()
	await _check_search_progress_bar()
	await _check_undo_requests_analysis_once()

	print("== hint_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _search(sfen: String, count: int) -> Array:
	var engine := ShogiEngine.new()
	engine.update_state_from_sfen(sfen)
	return engine.search_top_moves(count)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _check_book() -> void:
	var moves := _search(START_SFEN, 3)
	print("starting position candidates: ", moves)
	_expect("starting position: returns 1 to 3 candidates", moves.size() >= 1 and moves.size() <= 3)


func _check_ordering(label: String, sfen: String) -> void:
	var moves := _search(sfen, 3)
	print("%s candidates: %s" % [label, moves])
	_expect("%s: returns 1 to 3 candidates" % label, moves.size() >= 1 and moves.size() <= 3)
	for move in moves:
		_expect("%s: each candidate has a score key" % label, move.has("score"))
		_expect("%s: win_rate is between 0 and 1" % label, move.win_rate >= 0.0 and move.win_rate <= 1.0)
	for i in range(1, moves.size()):
		_expect("%s: candidate %d has win_rate >= candidate %d" % [label, i, i + 1], moves[i - 1].win_rate >= moves[i].win_rate)


func _check_mate() -> void:
	var moves := _search(MATE_IN_ONE_SFEN, 3)
	print("mate-in-one position candidates: ", moves)
	_expect("mate-in-one position: returns only 1 candidate", moves.size() == 1)
	_expect("mate-in-one position: win_rate is 1.0", moves.size() == 1 and moves[0].win_rate >= 0.99)


func _check_mated() -> void:
	var moves := _search(MATED_SFEN, 3)
	_expect("mated position: returns an empty array", moves.is_empty())


func _check_invalid_count() -> void:
	var moves := _search(NON_BOOK_SENTE_SFEN, 0)
	_expect("count=0: returns an empty array", moves.is_empty())


func _move(win_rate: float) -> Dictionary:
	return {
		"from_col": 2, "from_row": 6, "to_col": 2, "to_row": 5,
		"piece_type": 7, "is_promotion": false, "is_drop": false,
		"score": 0, "win_rate": win_rate,
	}


func _check_arrow_reuse() -> void:
	var board := Board.new()
	root.add_child(board)
	var a := {"from": Vector2(35, 35), "to": Vector2(35, 315), "rank": 1, "key": ["a"]}
	var b := {"from": Vector2(105, 35), "to": Vector2(105, 315), "rank": 2, "key": ["b"]}
	board.show_hint_arrows(_entries([a, b]))
	var arrow_a: HintArrow = board._hint_arrows.filter(func(x: HintArrow) -> bool: return x.key == ["a"])[0]
	var arrow_b: HintArrow = board._hint_arrows.filter(func(x: HintArrow) -> bool: return x.key == ["b"])[0]
	await create_timer(0.3).timeout
	var pulse := arrow_a._pulse
	_expect("hint pulse: only the first choice brightens", arrow_a.self_modulate.r > 1.0 and arrow_b.self_modulate == Color.WHITE)
	var draws := [0]
	arrow_a.draw.connect(func() -> void: draws[0] += 1)

	board.show_hint_arrows(_entries([a, b]))
	await _frames(2)
	_expect("hint arrow: reuses the arrow of the same key", board._hint_arrows.has(arrow_a) and board._hint_arrows.has(arrow_b) and board._hint_arrows.size() == 2)
	_expect("hint pulse: keeps the same loop when refreshing the first choice", arrow_a._pulse == pulse)
	_expect("hint arrow: does not redraw a reused arrow whose values stay the same", draws[0] == 0)

	var a2 := a.duplicate()
	a2.rank = 2
	var b2 := b.duplicate()
	b2.rank = 1
	board.show_hint_arrows(_entries([a2, b2]))
	await _frames(2)
	_expect("hint arrow: switches the rank of a reused arrow", arrow_a.rank == 2 and arrow_b.rank == 1 and draws[0] > 0)
	_expect("hint arrow: reorders reused arrows to draw rank 1 on top", arrow_b.get_index() > arrow_a.get_index())
	_expect("hint pulse: restores the previous tint and follows the new first choice",
			not pulse.is_valid() and arrow_a.self_modulate == Color.WHITE and arrow_b._pulse != null)

	var a3 := a2.duplicate()
	a3.to = Vector2(35, 245)
	var before: int = draws[0]
	board.show_hint_arrows(_entries([a3]))
	await _frames(2)
	_expect("hint arrow: moves the destination of a reused arrow", arrow_a._to == Vector2(35, 245) and draws[0] > before)
	_expect("hint arrow: removes the arrow of a key no longer shown", board._hint_arrows.size() == 1 and board._hint_arrows[0] == arrow_a and not is_instance_valid(arrow_b))

	var marker := Node2D.new()
	marker.position = Vector2(35, 35)
	board.add_child(marker)
	var a4 := a3.duplicate()
	a4.source = func() -> Vector2: return marker.position
	board.show_hint_arrows(_entries([a4]))
	marker.position = Vector2(105, 105)
	await _frames(2)
	_expect("hint arrow: starts following a new source of a reused arrow", arrow_a.is_processing() and arrow_a._from == Vector2(105, 105))
	marker.position = Vector2(35, 35)
	await _frames(2)
	board.show_hint_arrows(_entries([a3]))
	_expect("hint arrow: stops following when a reused arrow loses its source", not arrow_a.is_processing())

	board.show_hint_arrows(_entries([a3, a3]))
	_expect("hint arrow: gives each duplicated key its own arrow", board._hint_arrows.size() == 2 and board._hint_arrows.has(arrow_a))

	var plain := {"from": Vector2(35, 35), "to": Vector2(35, 245), "rank": 1}
	board.show_hint_arrows(_entries([plain]))
	var first: HintArrow = board._hint_arrows[0]
	board.show_hint_arrows(_entries([plain]))
	_expect("hint arrow: does not reuse arrows without a key", board._hint_arrows[0] != first)

	board.clear_hint_arrows()
	board.show_hint_arrows(_entries([a, b]))
	var growing: HintArrow = board._hint_arrows.filter(func(x: HintArrow) -> bool: return x.key == ["a"])[0]
	_expect("hint arrow grow: starts a new arrow from 0", board._hint_arrows.all(func(x: HintArrow) -> bool: return x.progress == 0.0))
	await create_timer(HintArrow.GROW_SEC / 2.0).timeout
	var partway := growing.progress
	board.show_hint_arrows(_entries([a, b]))
	_expect("hint arrow grow: keeps the progress of a reused arrow", board._hint_arrows.has(growing) and growing.progress == partway and partway > 0.0 and partway < 1.0)
	await create_timer(HintArrow.GROW_SEC + 0.1).timeout
	_expect("hint arrow grow: reaches 1 in GROW_SEC", board._hint_arrows.all(func(x: HintArrow) -> bool: return x.progress == 1.0))
	var c := {"from": Vector2(175, 35), "to": Vector2(175, 315), "rank": 3, "key": ["c"]}
	board.show_hint_arrows(_entries([a, b, c]))
	var added: HintArrow = board._hint_arrows.filter(func(x: HintArrow) -> bool: return x.key == ["c"])[0]
	_expect("hint arrow grow: grows only the arrow of a new key", added.progress == 0.0 and growing.progress == 1.0)
	_expect("hint pulse: leaves the third choice still", added._pulse == null and added.self_modulate == Color.WHITE)
	board.show_hint_arrows(_entries([]))
	await _frames(2)
	_expect("hint arrow grow: removes an arrow while it grows", board._hint_arrows.is_empty() and not is_instance_valid(added))
	_expect("hint arrow grow: takes 0.18 seconds", HintArrow.GROW_SEC == 0.18)

	board.queue_free()
	await process_frame


func _entries(list: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.assign(list)
	return result


func _check_filter() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	worker.stop()
	_expect("analysis_updated: is connected to main",
			worker.analysis_updated.is_connected(main._on_analysis_updated))

	var margin: float = GameConfig.HINT_WIN_RATE_MARGIN

	worker.analysis_updated.emit([_move(0.60), _move(0.60 - margin * 0.9), _move(0.60 - margin * 1.1)])
	_expect("hint filter: keeps only moves within the win-rate margin", main._hint_moves.size() == 2)

	worker.analysis_updated.emit([_move(0.60), _move(0.60 - margin * 0.5), _move(0.60 - margin * 0.9)])
	_expect("hint filter: keeps all 3 moves when all are within the margin", main._hint_moves.size() == 3)

	worker.analysis_updated.emit([_move(0.60), _move(0.10), _move(0.05)])
	_expect("hint filter: drops low win-rate moves and keeps 1", main._hint_moves.size() == 1)
	_expect("hint filter: enables the hint button with a single move", not main.hint_button.disabled)

	var win_rates := func() -> Array: return main._hint_moves.map(func(move: Dictionary) -> float: return move.win_rate)
	worker.analysis_updated.emit([_move(0.60), _move(0.60 - margin * 1.1), _move(0.60 - margin * 0.5)])
	_expect("hint filter: drops only the move outside the margin when moves are not sorted", win_rates.call() == [0.60, 0.60 - margin * 0.5])

	worker.analysis_updated.emit([_move(0.60), _move(0.65), _move(0.10)])
	_expect("hint filter: keeps a move with a higher win rate than the first", win_rates.call() == [0.60, 0.65])

	worker.analysis_updated.emit([])
	_expect("hint filter: clears candidates when the result is empty", main._hint_moves.is_empty())
	_expect("hint filter: disables the hint button when the result is empty", main.hint_button.disabled)

	main.queue_free()


func _check_arrow_lifecycle() -> void:
	var board := Board.new()
	root.add_child(board)

	var entries: Array[Dictionary] = [
		{"from": Vector2(0, 0), "to": Vector2(70, 70), "rank": 1},
		{"from": Vector2(70, 0), "to": Vector2(0, 70), "rank": 2},
		{"from": Vector2(140, 0), "to": Vector2(140, 70), "rank": 3},
	]

	board.show_hint_arrows(entries)
	_expect("hint arrow: creates 3 arrows", board._hint_arrows.size() == 3)
	var first: HintArrow = board._hint_arrows.filter(func(a: HintArrow) -> bool: return a.rank == 1)[0]
	_expect("hint arrow: draws rank 1 on top", board._hint_arrows.all(func(a: HintArrow) -> bool: return a.get_index() <= first.get_index()))

	board.show_hint_arrows(entries.slice(0, 1))
	_expect("hint arrow: replaces previous arrows when shown again (1 arrow)", board._hint_arrows.size() == 1)

	board.clear_hint_arrows()
	_expect("hint arrow: clears all arrows at once", board._hint_arrows.is_empty())

	board.show_hint_arrows([])
	_expect("hint arrow: creates no arrows for empty entries", board._hint_arrows.is_empty())

	board.queue_free()

	var arrow := HintArrow.new()
	arrow.setup(Vector2(35, 35), Vector2(35, 315), 4)
	_expect("hint arrow: draws rank 4 and below with the width and opacity of rank 3", arrow.rank == 3)
	arrow.free()

	var points := HintArrow.body_points(Vector2(35, 35), Vector2(35, 315), 12.0)
	var ys := Array(points).map(func(p: Vector2) -> float: return p.y)
	var xs := Array(points).map(func(p: Vector2) -> float: return p.x)
	_expect("hint arrow shape: is a 7-point polygon", points.size() == 7)
	_expect("hint arrow shape: starts 20px past the origin center and ends 12px short of the destination", is_equal_approx(ys.min(), 55.0) and is_equal_approx(ys.max(), 303.0))
	_expect("hint arrow shape: head is 3.2 times as wide as the body", is_equal_approx(xs.max() - xs.min(), 38.4))
	_expect("hint arrow shape: draws to an adjacent square", HintArrow.has_room(Vector2(35, 35), Vector2(35, 105), 12.0))
	_expect("hint arrow shape: does not draw when too close to fit both end margins and the head", not HintArrow.has_room(Vector2(35, 35), Vector2(35, 70), 12.0))

	var from := Vector2(35, 35)
	var to := Vector2(35, 315)
	var body := HintArrow.body_points(from, to, 12.0)
	var rim: PackedVector2Array = Geometry2D.offset_polygon(body, HintArrow.RIM_OFFSET, Geometry2D.JOIN_ROUND)[0]
	rim.append(rim[0])
	var hidden := HintArrow.reveal_mask(from, to, 0.0)
	_expect("hint arrow reveal: shows neither the body nor the rim at 0",
			Geometry2D.intersect_polygons(body, hidden).is_empty() and Geometry2D.intersect_polyline_with_polygon(rim, hidden).is_empty())
	var shaft: Array = Geometry2D.intersect_polygons(body, HintArrow.reveal_mask(from, to, 0.4))
	var shaft_xs: Array = Array(shaft[0]).map(func(p: Vector2) -> float: return p.x)
	var shaft_ys: Array = Array(shaft[0]).map(func(p: Vector2) -> float: return p.y)
	_expect("hint arrow reveal: shows only the shaft before the cut reaches the neck",
			shaft.size() == 1 and shaft_xs.max() - shaft_xs.min() <= 12.0 + 0.01 and absf(shaft_ys.max() - 153.8) < 0.01)
	var head: Array = Geometry2D.intersect_polygons(body, HintArrow.reveal_mask(from, to, 0.95))
	var head_xs: Array = Array(head[0]).map(func(p: Vector2) -> float: return p.x)
	var head_ys: Array = Array(head[0]).map(func(p: Vector2) -> float: return p.y)
	_expect("hint arrow reveal: shows only the base side of the head between the neck and the tip",
			head.size() == 1 and head_xs.max() - head_xs.min() > 12.0 and head_ys.max() < 303.0)
	var whole: Array = Geometry2D.intersect_polygons(body, HintArrow.reveal_mask(from, to, 1.0))
	_expect("hint arrow reveal: shows the whole body at 1", whole.size() == 1 and absf(Array(whole[0]).map(func(p: Vector2) -> float: return p.y).max() - 303.0) < 0.01)
	var fresh := HintArrow.new()
	_expect("hint arrow reveal: draws the whole arrow by default", fresh.progress == 1.0)
	fresh.free()


func _check_arrow_style() -> void:
	var arrow := HintArrow.new()
	var from := Vector2(35, 105)
	var to := Vector2(35, 35)
	var previous_alpha := INF
	for rank in range(1, 4):
		arrow.setup(from, to, rank)
		var width := HintArrow.WIDTHS[rank - 1]
		var body := HintArrow.body_points(from, to, width)
		var label := "hint arrow rank %d: " % rank
		var colors := arrow._body_colors(body, body[0].lerp(body[6], 0.5), body[3])
		var ink := WaTheme.SHU if rank == 1 else WaTheme.SUMI
		_expect(label + "uses vermilion for the first choice and ink for the others", Color(colors[3], 1.0).is_equal_approx(ink))
		_expect(label + "keeps lower ranks lighter", colors[3].a < previous_alpha)
		previous_alpha = colors[3].a
		_expect(label + "fades towards the piece", colors[0].a < colors[1].a and colors[1].a < colors[3].a)
		_expect(label + "tapers towards the piece", body[0].distance_to(body[6]) < body[1].distance_to(body[5]))
		_expect(label + "sweeps both wings back from the neck", body[2].y > body[1].y and body[4].y > body[5].y)

		var connected := true
		for step in range(1, 20):
			var mask := HintArrow.reveal_mask(from, to, step / 20.0)
			if Geometry2D.intersect_polygons(body, mask).size() > 1:
				connected = false
		_expect(label + "reveals the head as one connected shape", connected)
	arrow.free()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _node_with(source: String) -> Node:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	var node: Node = script.new()
	return node


func _check_arrow_source() -> void:
	var board := Board.new()
	root.add_child(board)
	var marker := Node2D.new()
	marker.position = Vector2(35, 35)
	board.add_child(marker)

	var entries: Array[Dictionary] = [
		{"from": Vector2(35, 35), "to": Vector2(35, 315), "rank": 1, "source": func() -> Vector2: return marker.position},
		{"from": Vector2(105, 35), "to": Vector2(105, 315), "rank": 2},
	]
	board.show_hint_arrows(entries)
	var following: HintArrow = board._hint_arrows.filter(func(a: HintArrow) -> bool: return a.rank == 1)[0]
	var plain: HintArrow = board._hint_arrows.filter(func(a: HintArrow) -> bool: return a.rank == 2)[0]
	var draws := [0]
	following.draw.connect(func() -> void: draws[0] += 1)

	await create_timer(HintArrow.GROW_SEC + 0.1).timeout
	_expect("hint arrow: does not process every frame without a source", not plain.is_processing())
	var before: int = draws[0]
	await _frames(2)
	_expect("hint arrow: does not redraw while the source stays still", draws[0] == before)

	marker.position = Vector2(105, 105)
	await _frames(2)
	_expect("hint arrow: follows the source when it moves", following._from == Vector2(105, 105) and draws[0] > before)

	marker.position = Vector2(35, 300)
	await _frames(2)
	_expect("hint arrow: does not draw when the source moves near the destination", not HintArrow.has_room(following._from, following._to, HintArrow.WIDTHS[0]))
	before = draws[0]
	marker.position = Vector2(35, 35)
	await _frames(2)
	_expect("hint arrow: draws again when the source moves away from the destination", following._from == Vector2(35, 35) and draws[0] > before)

	board.clear_hint_arrows()
	_expect("hint arrow: stops reading the source as soon as cleared", not following.is_processing())
	var mover: Node2D = _node_with(MOVER_SOURCE)
	var source := func() -> Vector2: return mover.position
	var pair: Array[Dictionary] = [
		{"from": Vector2.ZERO, "to": Vector2(35, 315), "rank": 1, "source": source},
		{"from": Vector2.ZERO, "to": Vector2(105, 315), "rank": 3, "source": source},
	]
	board.show_hint_arrows(pair)
	board.add_child(mover)
	var watcher: Node = _node_with(WATCHER_SOURCE)
	watcher.process_priority = 2
	watcher.arrows = board._hint_arrows.duplicate()
	watcher.mover = mover
	root.add_child(watcher)
	await _frames(6)
	_expect("hint arrow: follows the source in the same frame it moves (both arrows)", watcher.mismatches == 0 and watcher.frames >= 5)

	watcher.queue_free()
	board.queue_free()
	await process_frame


func _check_promotion_decision() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var answer := func() -> void: main.common_dialog._on_yes_pressed()
	answer.call_deferred()

	var should_promote: bool = await main._decide_promotion(main.game_state.get_piece(1, 7))
	_expect("promotion prompt: returns true when promotion is chosen", should_promote)

	main.queue_free()


func _check_move_submission_stops_analysis() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	worker.request_analysis()
	_expect("move submission: analysis is running (precondition)", worker._thread != null)

	var state: PieceState = main.game_state.get_piece(2, 6)
	var generation: int = worker._generation
	main._on_move_submitted(state, 2, 5, PromotionMode.Type.FORCE_STAY)
	_expect("move submission: discards the analysis as soon as the move is accepted", worker._generation > generation)

	var deadline := Time.get_ticks_msec() + 3000
	while not main.is_ai_thinking and Time.get_ticks_msec() < deadline:
		await process_frame
	main.queue_free()
	for i in 10:
		await process_frame


func _check_last_hand_piece_drop() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame
	main.engine_worker.stop()

	var bishop: PieceState = main.game_state.get_piece(7, 1)
	main.game_state.capture(bishop)
	main.board_view.capture_piece(bishop)
	var drop := _move(0.60)
	drop.is_drop = true
	drop.piece_type = PieceState.Type.BISHOP
	drop.to_col = 4
	drop.to_row = 4
	main._hint_moves.assign([drop])
	main._on_hint_button_pressed()
	var arrows: Array = main.board._hint_arrows.duplicate()
	_expect("move submission: hand holds only 1 bishop and a hint arrow is shown (precondition)", bishop.piece_type == PieceState.Type.BISHOP and main.game_state.sente_hand.size() == 1 and arrows.size() == 1)

	main._on_move_submitted(bishop, 4, 4, PromotionMode.Type.FORCE_STAY)
	_expect("hint arrow: is cleared before reading the source when the last piece in hand is dropped", main.board._hint_arrows.is_empty() and arrows.all(func(a: HintArrow) -> bool: return not a.is_processing()))

	var deadline := Time.get_ticks_msec() + 3000
	while not main.is_ai_thinking and Time.get_ticks_msec() < deadline:
		await process_frame
	main.queue_free()
	for i in 10:
		await process_frame


func _check_end_game_stops_analysis() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	worker.request_analysis()
	_expect("game end: analysis is running (precondition)", worker._thread != null)

	var close_dialog := func() -> void: main.common_dialog._on_yes_pressed()
	close_dialog.call_deferred()
	main._end_game(GameEnding.Type.RESIGNATION, false)
	_expect("game end: discards the analysis before showing the result", worker._is_discarded and not worker._has_next_request)

	var deadline := Time.get_ticks_msec() + 3000
	while main.is_game_active and Time.get_ticks_msec() < deadline:
		await process_frame
	main.queue_free()
	await process_frame


func _check_search_failed() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	worker.stop()
	main.is_ai_thinking = true
	worker.search_failed.emit()
	_expect("search_failed: clears the AI thinking state", not main.is_ai_thinking)

	main.queue_free()
	await process_frame


func _check_arrows_follow_analysis() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	worker.stop()

	worker.analysis_updated.emit([_move(0.60), _move(0.60), _move(0.60)])
	_expect("hint arrow refresh: draws nothing until the hint button is pressed", main.board._hint_arrows.is_empty())

	main._on_hint_button_pressed()
	_expect("hint arrow refresh: draws 3 arrows when the hint button is pressed", main.board._hint_arrows.size() == 3)

	worker.analysis_updated.emit([_move(0.60), _move(0.10)])
	_expect("hint arrow refresh: redraws with new candidates while shown (1 arrow)", main.board._hint_arrows.size() == 1)

	worker.analysis_updated.emit([])
	_expect("hint arrow refresh: clears arrows when the result is empty", main.board._hint_arrows.is_empty())
	_expect("hint arrow refresh: disables the hint button when the result is empty", main.hint_button.disabled)

	worker.analysis_updated.emit([_move(0.60)])
	main._on_hint_button_pressed()
	main._on_layout_changed(false)
	worker.analysis_updated.emit([_move(0.60), _move(0.60)])
	_expect("hint arrow refresh: does not redraw after a layout change cleared them", main.board._hint_arrows.is_empty())

	main._on_hint_button_pressed()
	main._clear_hint()
	worker.analysis_updated.emit([_move(0.60)])
	_expect("hint arrow refresh: does not redraw after the hint is cleared", main.board._hint_arrows.is_empty())

	var drop := _move(0.60)
	drop.is_drop = true
	drop.to_row = 4
	_expect("has_hand_piece: returns false for a piece not in hand", not main.game_state.has_hand_piece(false, PieceState.Type.PAWN))
	main._hint_moves.assign([drop, _move(0.60)])
	main._show_hint_arrows()
	_expect("hint arrow: keeps the candidate rank when skipping a drop of a piece not in hand", main.board._hint_arrows.size() == 1 and main.board._hint_arrows[0].rank == 2)

	var pawn: PieceState = main.game_state.get_piece(2, 6)
	main._hint_moves.assign([_move(0.60)])
	main._show_hint_arrows()
	var arrow: HintArrow = main.board._hint_arrows[0]
	_expect("hint arrow: starts a board move from the square center when no piece is held", arrow._from == main.board.cell_to_position(2, 6))
	main.board_view._node_for(pawn).position = Vector2(300, 300)
	_expect("hint arrow: uses the origin piece position as the source for a board move", arrow.source.call() == Vector2(300, 300))
	main.board_view.place_piece(pawn)

	var first_pawn: PieceState = main.game_state.get_piece(6, 2)
	main.game_state.capture(first_pawn)
	main.board_view.capture_piece(first_pawn)
	main._hint_moves.assign([drop])
	main._show_hint_arrows()
	var drop_arrow: HintArrow = main.board._hint_arrows[0]
	_expect("hint arrow: uses the hand piece position as the source for a drop move", drop_arrow.source.call() == main.board_view.position_of(first_pawn))

	var second_pawn: PieceState = main.game_state.get_piece(5, 2)
	main.game_state.capture(second_pawn)
	main.board_view.capture_piece(second_pawn)
	var other: PieceState = first_pawn if main.game_state.find_hand_piece(false, PieceState.Type.PAWN) == second_pawn else second_pawn
	main.input_controller._pick_up(other, true)
	main.board_view._node_for(other).global_position = main.board.to_global(Vector2(400, 400))
	_expect("hint arrow: uses the held piece position as the source with 2 hand pieces of the same type", drop_arrow.source.call().is_equal_approx(Vector2(400, 400)))

	main._hint_moves.assign([_move(0.60), drop])
	main._show_hint_arrows()
	_expect("hint arrow: starts from the current piece position when redrawn", main.board._hint_arrows.size() == 2 and main.board._hint_arrows.all(func(a: HintArrow) -> bool: return a._from == a.source.call()))
	main.input_controller.cancel_holding()

	var promote := _move(0.60)
	promote.is_promotion = true
	_expect("hint key: tells a promotion from a non-promotion on the same squares", main._hint_key(_move(0.60)) != main._hint_key(promote))
	main._hint_moves.assign([_move(0.60)])
	main._show_hint_arrows()
	var kept: HintArrow = main.board._hint_arrows[0]
	main._hint_moves.assign([_move(0.60)])
	main._show_hint_arrows()
	_expect("hint arrow refresh: keeps the arrow of the same move when redrawn", main.board._hint_arrows[0] == kept)

	main.queue_free()
	await process_frame


func _check_search_progress_bar() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	worker.stop()
	_expect("AI progress: search_progressed is connected to main",
			worker.search_progressed.is_connected(main._on_search_progressed))

	for progressed: Signal in [worker.search_progressed, worker.analysis_updated]:
		progressed.emit([_move(0.75)])
		main.win_rate_bar._tween.custom_step(1.0)
		_expect("win-rate bar: stays at 50 in the starting position on %s" % progressed.get_name(), main.win_rate_bar.sente_value_label.text == "50")

	main.game_state.move_count = 2
	var hints_before: Array[Dictionary] = main._hint_moves.duplicate()
	worker.search_progressed.emit([_move(0.75)])
	main.win_rate_bar._tween.custom_step(1.0)
	_expect("AI progress: moves the win-rate bar by the side-to-move win rate", main.win_rate_bar.sente_value_label.text == "75")
	_expect("AI progress: leaves the hint candidates unchanged", main._hint_moves == hints_before)

	worker.search_progressed.emit([])
	_expect("AI progress: leaves the win-rate bar unchanged when the result is empty", main.win_rate_bar.sente_value_label.text == "75")

	main.game_state.move_count = 1
	worker.search_progressed.emit([_move(0.75)])
	main.win_rate_bar._tween.custom_step(1.0)
	_expect("AI progress: shows the sente win rate when gote is to move", main.win_rate_bar.sente_value_label.text == "25")
	main.game_state.move_count = 0

	main.queue_free()
	await process_frame


func _check_undo_requests_analysis_once() -> void:
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	var worker: EngineWorker = main.engine_worker
	var state: PieceState = main.game_state.get_piece(2, 6)
	main._on_move_submitted(state, 2, 5, PromotionMode.Type.FORCE_STAY)

	var deadline := Time.get_ticks_msec() + 10000
	while main.game_state.move_count < 2 and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("undo: 2 moves have been played (precondition)", main.game_state.move_count == 2)

	worker.stop()
	while worker._thread != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("undo: worker is idle (precondition)", worker._thread == null)

	var edge_move := _move(0.60)
	edge_move.from_col = 0
	edge_move.to_col = 0
	main._hint_moves.assign([edge_move])
	main._on_hint_button_pressed()
	_expect("undo: a hint arrow is shown (precondition)", main.board._hint_arrows.size() == 1)

	main._undo_to_player_turn()
	_expect("hint arrow: is cleared on undo", main.board._hint_arrows.is_empty())
	_expect("undo: goes back 2 moves", main.game_state.move_count == 0)
	_expect("undo: requests analysis only once", worker._thread != null and not worker._has_next_request)

	main.queue_free()
	for i in 10:
		await process_frame

extends SceneTree


const START_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1"
const NON_BOOK_SENTE_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b P 1"
const NON_BOOK_GOTE_SFEN = "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL w p 1"


class FixedSfenSerializer extends SfenSerializer:
	var sfen: String

	func _init(value: String) -> void:
		super(GameState.new())
		sfen = value

	func to_sfen() -> String:
		return sfen


class Recorder:
	var analysis: Array = []
	var progress: Array = []
	var completed: Array = []
	var failed := 0

	func _init(worker: EngineWorker) -> void:
		worker.analysis_updated.connect(func(moves: Array) -> void: analysis.append(moves))
		worker.search_progressed.connect(func(moves: Array) -> void: progress.append(moves))
		worker.search_completed.connect(func(move: Dictionary) -> void: completed.append(move))
		worker.search_failed.connect(func() -> void: failed += 1)


var _failures := 0


func _initialize() -> void:
	await _check_engine_depth_signal()
	await _check_engine_stop()
	await _check_engine_use_book()
	_check_choose_move()
	_check_level_from_saved()
	await _check_weak_search()
	await _check_progress()
	_check_book_move_capacity()
	_check_book_win_rate()
	await _check_book_final()
	await _check_switch()
	await _check_search_during_analysis()
	await _check_stop()
	await _check_stop_during_search()
	await _check_stop_during_response_wait()
	await _check_exit()

	print("== engine_worker_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _check_engine_depth_signal() -> void:
	var engine := ShogiEngine.new()
	var depths := []
	var last_moves := [[]]
	engine.depth_completed.connect(func(moves: Array, depth: int) -> void:
		depths.append(depth)
		last_moves[0] = moves)
	engine.update_state_from_sfen(NON_BOOK_SENTE_SFEN)
	engine.set_time_limit_msec(300)

	var result: Array = engine.search_top_moves(3)
	await _wait_frames(2)

	_expect("depth_completed: is emitted at least once", not depths.is_empty())
	_expect("depth_completed: is emitted in order from depth 1", depths == range(1, depths.size() + 1))
	_expect("depth_completed: last emitted result matches the return value", last_moves[0] == result)

	depths.clear()
	engine.update_state_from_sfen(START_SFEN)
	result = engine.search_top_moves(3)
	await _wait_frames(2)
	_expect("depth_completed: is not emitted in a book position", depths.is_empty() and not result.is_empty())


func _check_engine_stop() -> void:
	var engine := ShogiEngine.new()
	var depths := []
	engine.depth_completed.connect(func(_moves: Array, depth: int) -> void: depths.append(depth))
	engine.update_state_from_sfen(NON_BOOK_SENTE_SFEN)
	engine.set_time_limit_msec(300)

	engine.stop()
	var result: Array = engine.search_top_moves(3)
	await _wait_frames(2)
	_expect("stop: still completes depth 1 only when stopped before the search", depths == [1])
	_expect("stop: returns the depth 1 result", not result.is_empty())

	depths.clear()
	engine.clear_stop()
	result = engine.search_top_moves(3)
	await _wait_frames(2)
	_expect("clear_stop: searches depth 2 and beyond", depths.size() >= 2)


func _check_engine_use_book() -> void:
	var engine := ShogiEngine.new()
	var depths := []
	engine.depth_completed.connect(func(_moves: Array, depth: int) -> void: depths.append(depth))
	engine.update_state_from_sfen(START_SFEN)
	engine.set_time_limit_msec(300)

	var result: Array = engine.search_top_moves(1)
	await _wait_frames(2)
	_expect("set_use_book: uses the book in the starting position by default", depths.is_empty() and result.size() == 1)

	engine.set_use_book(false)
	result = engine.search_top_moves(1)
	await _wait_frames(2)
	_expect("set_use_book: searches even in the starting position when false", not depths.is_empty() and result.size() == 1)


func _check_choose_move() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var moves := [{"id": 0, "win_rate": 0.60}, {"id": 1, "win_rate": 0.55}, {"id": 2, "win_rate": 0.40}]
	var picked := {}
	for i in 200:
		picked[AiLevel.choose_move(moves, 0.10, rng).id] = true
	_expect("choose_move: never picks a move whose win-rate gap from the best exceeds the margin", not picked.has(2))
	_expect("choose_move: picks every move within the margin", picked.has(0) and picked.has(1))
	_expect("choose_move: picks the best move when the margin is 0", AiLevel.choose_move(moves, 0.0, rng).id == 0)
	_expect("choose_move: returns empty when there are no moves", AiLevel.choose_move([], 0.30, rng).is_empty())
	_expect("choose_move: picks the only move when a found mate returns a single move", AiLevel.choose_move([moves[2]], 0.30, rng).id == 2)

	var book := [{"id": 0, "win_rate": 0.5}, {"id": 1, "win_rate": 0.5}, {"id": 2, "win_rate": 0.5}]
	picked = {}
	for i in 200:
		picked[AiLevel.choose_move(book, 0.10, rng).id] = true
	_expect("choose_move: treats all moves with the same win rate as candidates", picked.size() == 3)

	var unsorted := [{"id": 0, "win_rate": 0.60}, {"id": 1, "win_rate": 0.45}, {"id": 2, "win_rate": 0.55}]
	picked = {}
	for i in 200:
		picked[AiLevel.choose_move(unsorted, 0.10, rng).id] = true
	_expect("choose_move: skips only the move outside the margin when moves are not sorted", picked.size() == 2 and picked.has(0) and picked.has(2))

	var higher := [{"id": 0, "win_rate": 0.50}, {"id": 1, "win_rate": 0.65}, {"id": 2, "win_rate": 0.30}]
	picked = {}
	for i in 200:
		picked[AiLevel.choose_move(higher, 0.10, rng).id] = true
	_expect("choose_move: keeps a move with a higher win rate than the first", picked.size() == 2 and picked.has(0) and picked.has(1))


func _check_level_from_saved() -> void:
	_expect("from_saved: maps 2 to weak level", AiLevel.from_saved(2.0) == AiLevel.Level.WEAK)
	_expect("from_saved: maps 1 to normal level", AiLevel.from_saved(1) == AiLevel.Level.NORMAL)
	_expect("from_saved: maps null to strong level", AiLevel.from_saved(null) == AiLevel.Level.STRONG)
	_expect("from_saved: maps out-of-range, fractional and string values to strong level", [3, -1, 1.5, "2"].all(func(v: Variant) -> bool: return AiLevel.from_saved(v) == AiLevel.Level.STRONG))


func _check_weak_search() -> void:
	var worker := _make_worker(START_SFEN)
	worker.ai_level = AiLevel.Level.WEAK
	var recorder := Recorder.new(worker)
	worker.request_search()
	await _wait_until(func() -> bool: return not recorder.completed.is_empty(), 10000)
	_expect("strength: weak level searches without the book even in the starting position", not recorder.progress.is_empty())
	_expect("strength: weak level still delivers a move", recorder.completed.size() == 1 and not recorder.completed[0].is_empty())
	_expect("strength: weak level requests the top 6 moves", not recorder.progress.is_empty() and recorder.progress[0].size() == 6)

	worker.request_analysis()
	await _wait_until(func() -> bool: return worker._thread == null and not recorder.analysis.is_empty(), 5000)
	_expect("strength: weak level still uses the book for hint analysis", recorder.analysis.size() == 1 and not recorder.analysis[0].is_empty())
	worker.queue_free()

	var strong := _make_worker(START_SFEN)
	var strong_recorder := Recorder.new(strong)
	strong.request_search()
	await _wait_until(func() -> bool: return not strong_recorder.completed.is_empty(), 10000)
	_expect("strength: strong level uses the book in the starting position", strong_recorder.progress.is_empty() and strong_recorder.completed.size() == 1)
	strong.queue_free()


func _wait_until(condition: Callable, timeout_msec: int) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


func _make_worker(sfen: String) -> EngineWorker:
	var worker := EngineWorker.new()
	worker.setup(FixedSfenSerializer.new(sfen), RepetitionTracker.new())
	root.add_child(worker)
	return worker


func _same_move(a: Dictionary, b: Dictionary) -> bool:
	for key in ["from_col", "from_row", "to_col", "to_row", "piece_type", "is_promotion", "is_drop"]:
		if a[key] != b[key]:
			return false
	return true


func _all_legal(results: Array, sfen: String) -> bool:
	var legal: Array = ShogiEngine.new().get_legal_moves(sfen)
	for moves in results:
		for move in moves:
			if not legal.any(func(m: Dictionary) -> bool: return _same_move(m, move)):
				return false
	return true


func _check_progress() -> void:
	var worker := _make_worker(NON_BOOK_SENTE_SFEN)
	worker.analysis_time_msec = 1000
	var recorder := Recorder.new(worker)

	worker.request_analysis()
	var finished: bool = await _wait_until(func() -> bool: return worker._thread == null, 5000)

	_expect("analysis: stops at the time limit", finished)
	_expect("analysis: delivers results 2 or more times (progress and final)", recorder.analysis.size() >= 2)
	_expect("analysis: every result is a legal move in the position", _all_legal(recorder.analysis, NON_BOOK_SENTE_SFEN))
	_expect("analysis: final result equals the last progress result",
			recorder.analysis.size() >= 2 and recorder.analysis[-1] == recorder.analysis[-2])
	worker.queue_free()


func _check_book_move_capacity() -> void:
	var needed := GameConfig.HINT_CANDIDATE_COUNT
	for level in GameConfig.AI_LEVEL_USES_BOOK.size():
		if GameConfig.AI_LEVEL_USES_BOOK[level]:
			needed = maxi(needed, GameConfig.AI_LEVEL_CANDIDATE_COUNTS[level])

	var file := FileAccess.open("res://assets/data/book.bin", FileAccess.READ)
	var magic := file.get_buffer(4).get_string_from_ascii()
	file.seek(8)
	var capacity := file.get_32()
	_expect("book: holds enough moves for every caller that uses it", magic == "KMBK" and capacity >= needed)


func _check_book_win_rate() -> void:
	var engine := ShogiEngine.new()
	engine.update_state_from_sfen(START_SFEN)
	var moves: Array = engine.search_top_moves(3)
	_expect("book: win_rate follows from the score", not moves.is_empty() and moves.all(
			func(move: Dictionary) -> bool: return is_equal_approx(move.win_rate, 1.0 / (1.0 + exp(-move.score / 600.0)))))
	_expect("book: moves carry a score", moves.any(func(move: Dictionary) -> bool: return move.score != 0))


func _check_book_final() -> void:
	var worker := _make_worker(START_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_analysis()
	await _wait_until(func() -> bool: return worker._thread == null, 5000)

	_expect("book: delivers only the final result, once", recorder.analysis.size() == 1)
	_expect("book: result contains a book move", recorder.analysis.size() == 1 and not recorder.analysis[0].is_empty())
	worker.queue_free()


func _check_switch() -> void:
	var worker := _make_worker(NON_BOOK_SENTE_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_analysis()
	await _wait_until(func() -> bool: return not recorder.analysis.is_empty(), 5000)

	worker._sfen_serializer.sfen = NON_BOOK_GOTE_SFEN
	worker.analysis_time_msec = 1000
	var before := recorder.analysis.size()
	worker.request_analysis()
	var finished: bool = await _wait_until(func() -> bool: return worker._thread == null, 5000)
	var after := recorder.analysis.slice(before)

	_expect("position switch: finishes the new analysis without waiting for the previous time limit", finished)
	_expect("position switch: delivers results for the new position", not after.is_empty())
	_expect("position switch: delivers no results for the previous position", _all_legal(after, NON_BOOK_GOTE_SFEN))
	worker.queue_free()


func _check_search_during_analysis() -> void:
	var worker := _make_worker(NON_BOOK_SENTE_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_analysis()
	await _wait_until(func() -> bool: return not recorder.analysis.is_empty(), 5000)

	worker.request_search()
	var done: bool = await _wait_until(func() -> bool: return not recorder.completed.is_empty(), 5000)

	_expect("AI search: delivers a move without waiting for the analysis time limit", done)
	_expect("AI search: delivers a legal move in the position", done and _all_legal([[recorder.completed[0]]], NON_BOOK_SENTE_SFEN))
	_expect("AI search: delivers progress too", not recorder.progress.is_empty())
	_expect("AI search: starts without failing", recorder.failed == 0)
	worker.queue_free()


func _check_stop() -> void:
	var worker := _make_worker(NON_BOOK_SENTE_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_analysis()
	await _wait_until(func() -> bool: return not recorder.analysis.is_empty(), 5000)

	worker.stop()
	var before := recorder.analysis.size()
	var finished: bool = await _wait_until(func() -> bool: return worker._thread == null, 1000)
	await _wait_frames(5)

	_expect("stop: stops within 1 second", finished)
	_expect("stop: delivers nothing after stopping", recorder.analysis.size() == before)
	worker.queue_free()


func _check_stop_during_search() -> void:
	var worker := _make_worker(NON_BOOK_SENTE_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_search()
	worker.stop()
	await _wait_until(func() -> bool: return worker._thread == null, 3000)
	await create_timer(GameConfig.MIN_AI_RESPONSE_TIME_SEC + 0.2).timeout

	_expect("stop: delivers no AI search progress", recorder.progress.is_empty())
	_expect("stop: delivers no AI search move", recorder.completed.is_empty())
	worker.queue_free()


func _check_stop_during_response_wait() -> void:
	# 定跡の局面ならAIの探索はすぐ終わり、最低応答時間を待つ
	var worker := _make_worker(START_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_search()
	await _wait_until(func() -> bool: return worker._thread == null, 3000)
	_expect("stop while waiting: worker is waiting for the minimum response time (precondition)", recorder.completed.is_empty())

	worker.stop()
	await create_timer(GameConfig.MIN_AI_RESPONSE_TIME_SEC + 0.2).timeout
	_expect("stop while waiting: delivers no AI move", recorder.completed.is_empty())
	worker.queue_free()


func _check_exit() -> void:
	var worker := _make_worker(NON_BOOK_SENTE_SFEN)
	var recorder := Recorder.new(worker)

	worker.request_analysis()
	await _wait_until(func() -> bool: return not recorder.analysis.is_empty(), 5000)

	var started := Time.get_ticks_msec()
	root.remove_child(worker)
	var elapsed := Time.get_ticks_msec() - started
	worker.queue_free()
	await _wait_frames(2)

	_expect("exit: does not block during analysis", elapsed < 1000)

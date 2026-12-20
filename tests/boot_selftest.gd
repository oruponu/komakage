extends SceneTree


const SAVE_PATH := "user://boot_selftest.json"
const TIMEOUT_MSEC := 10000
const TOTAL_TIMEOUT_SEC := 60.0
const SENTE_MOVE := {"from_col": 2, "from_row": 6, "to_col": 2, "to_row": 5, "piece_type": PieceState.Type.PAWN, "is_drop": false, "is_promotion": false}
const GOTE_MOVE := {"from_col": 6, "from_row": 2, "to_col": 6, "to_row": 3, "piece_type": PieceState.Type.PAWN, "is_drop": false, "is_promotion": false}


var _failed := false


func _initialize() -> void:
	# A script error ends the running check without reaching quit().
	create_timer(TOTAL_TIMEOUT_SEC).timeout.connect(func() -> void:
		printerr("FAIL: startup: finishes every check in time")
		quit(1))

	var config := root.get_node("GameConfig")
	config.save_path = ""
	await _check_new_game()

	config.save_path = SAVE_PATH
	await _check_resume()
	await _check_undo_during_fade()
	await _check_ai_turn()
	DirAccess.remove_absolute(SAVE_PATH)

	if not _failed:
		print("== boot_selftest: ALL PASS ==")
	quit(1 if _failed else 0)


func _check_new_game() -> void:
	var emphasized_while_loading := [false]
	var blocks_input := {}
	await _start(func(main: Node) -> void:
		if main.sente_turn_card.emphasis > 0.0:
			emphasized_while_loading[0] = true
		var artwork: Splash = root.get_node("Loading/Artwork")
		blocks_input[artwork.modulate.a < 1.0] = artwork.mouse_filter != Control.MOUSE_FILTER_IGNORE)
	_expect("startup: blocks input while the loading screen is opaque", blocks_input.get(false) == true)
	_expect("startup: lets input through while the loading screen fades out", blocks_input.get(true) == false)
	_expect("startup: reaches an active game", current_scene.scene_file_path == "res://scenes/main/main.tscn" and current_scene.is_game_active)
	_expect("startup: does not emphasize the turn card behind the loading screen", not emphasized_while_loading[0])
	await _wait_frames(3)
	_expect("startup: emphasizes the turn card after the loading screen", current_scene.sente_turn_card.emphasis > 0.0)


func _check_resume() -> void:
	_write_save([SENTE_MOVE, GOTE_MOVE])
	var flashed_while_loading := [false]
	await _start(func(main: Node) -> void:
		if main.board._origin_rect != null:
			flashed_while_loading[0] = true)
	_expect("resume: restores the saved moves", current_scene.game_state.move_history.size() == 2)
	_expect("resume: does not show the move origin behind the loading screen", not flashed_while_loading[0])
	await _wait_frames(3)
	_expect("resume: shows the move origin after the loading screen", current_scene.board._origin_rect != null)


func _check_undo_during_fade() -> void:
	_write_save([SENTE_MOVE, GOTE_MOVE])
	await _start(func(main: Node) -> void:
		if not main.game_state.move_history.is_empty():
			main._undo_to_player_turn())
	await _wait_frames(3)
	_expect("undo during the fade: does not show the origin of the undone move", current_scene.game_state.move_history.is_empty() and current_scene.board._origin_rect == null)


func _check_ai_turn() -> void:
	_write_save([SENTE_MOVE])
	var moved_while_loading := [false]
	await _start(func(main: Node) -> void:
		# The search may finish long before a slow first frame is drawn.
		if main.is_ai_thinking and not main.has_meta("searched"):
			main.set_meta("searched", true)
			main.engine_worker.stop()
			main._on_search_completed({"is_drop": false, "from_col": 6, "from_row": 2, "to_col": 6, "to_row": 3, "piece_type": PieceState.Type.PAWN, "is_promotion": false})
		if main.game_state.get_piece(6, 3) != null:
			moved_while_loading[0] = true)
	_expect("AI turn: search finishes behind the loading screen (precondition)", current_scene.has_meta("searched"))
	_expect("AI turn: does not move behind the loading screen", not moved_while_loading[0])
	var deadline := Time.get_ticks_msec() + TIMEOUT_MSEC
	while current_scene.game_state.move_count < 2 and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect("AI turn: moves after the loading screen", current_scene.game_state.move_count == 2)
	while current_scene.is_ai_thinking and Time.get_ticks_msec() < deadline:
		await process_frame
	current_scene.queue_free()
	await create_timer(0.3).timeout


func _start(watch_main: Callable) -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var overlay := current_scene.get_node_or_null("Loading") as CanvasLayer
	_expect("startup: shows the loading screen", overlay != null and overlay.visible)

	var deadline := Time.get_ticks_msec() + TIMEOUT_MSEC
	while is_instance_valid(overlay) and Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main/main.tscn":
			watch_main.call(current_scene)
		await process_frame
	_expect("startup: frees the loading screen", not is_instance_valid(overlay))


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _write_save(moves: Array) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "moves": moves, "ending": {}, "opponent": 0, "player_is_gote": false, "level": 0}))


func _expect(test_name: String, condition: bool) -> void:
	if condition:
		print("PASS: " + test_name)
	else:
		_failed = true
		printerr("FAIL: " + test_name)

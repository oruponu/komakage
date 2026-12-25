extends Node2D


const CHECKMATE_VIEW_SEC = 0.3
const ENDING_PAUSE_SEC = 0.4


@onready var board: Board = $Board
@onready var sente_piece_stand: PieceStand = $SentePieceStand
@onready var gote_piece_stand: PieceStand = $GotePieceStand
@onready var move_history_panel: MoveHistoryPanel = $MoveHistoryPanel
@onready var new_game_button: Button = $Actions/NewGameButton
@onready var undo_button: Button = $ButtonContainer/UndoButton
@onready var hint_button: Button = $ButtonContainer/HintButton
@onready var resign_button: Button = $Actions/ResignButton
@onready var button_container: BoxContainer = $ButtonContainer
@onready var actions: BoxContainer = $Actions
@onready var menu_button: Button = $ButtonContainer/MenuButton
@onready var history_button: Button = $ButtonContainer/HistoryButton
@onready var history_backdrop: ColorRect = $HistoryBackdrop
@onready var sente_turn_card: TurnCard = $SenteTurnCard
@onready var gote_turn_card: TurnCard = $GoteTurnCard
@onready var last_move_panel: PanelContainer = $LastMovePanel
@onready var last_move_label: Label = $LastMovePanel/LastMoveLabel
@onready var win_rate_bar: WinRateBar = $WinRateBar
@onready var common_dialog: CommonDialog = $CommonDialog
@onready var audio_stream_player: GameAudioPlayer = $AudioStreamPlayer
@onready var engine_worker: EngineWorker = $EngineWorker


var game_state := GameState.new()
var sfen_serializer: SfenSerializer
var board_view: BoardView
var input_controller: InputController
var move_executor: MoveExecutor
var game_referee: GameReferee
var game_dialogs: GameDialogs
var layout: MainLayout
var background: Background
var license_button: Button
var license_panel: LicensePanel
var piece_world: PieceWorld
var is_game_active: bool = false
var is_ai_thinking: bool = false
var is_piece_moving: bool = false
var is_presenting_ending: bool = false
var settings := MatchSettings.new()
var _ending: Dictionary = {}
var _hint_moves: Array[Dictionary] = []
var _is_hint_shown: bool = false
var _is_last_move_preshown: bool = false
var _shogi_engine: ShogiEngine = ShogiEngine.new()


func _ready() -> void:
	piece_world = PieceWorld.new()
	add_child(piece_world)

	new_game_button.pressed.connect(_on_new_game_button_pressed)
	undo_button.pressed.connect(_on_undo_button_pressed)
	hint_button.pressed.connect(_on_hint_button_pressed)
	resign_button.pressed.connect(_on_resign_button_pressed)
	history_button.pressed.connect(_on_history_button_pressed)
	menu_button.pressed.connect(_on_menu_button_pressed)
	move_history_panel.toggle_requested.connect(_on_history_button_pressed)
	history_backdrop.gui_input.connect(_on_history_backdrop_gui_input)
	move_history_panel.entries_changed.connect(_on_history_entries_changed)

	sfen_serializer = SfenSerializer.new(game_state)
	board_view = BoardView.new(game_state, board, sente_piece_stand, gote_piece_stand, board.piece_scene)
	game_referee = GameReferee.new(game_state, sfen_serializer, _shogi_engine)

	engine_worker.setup(sfen_serializer, game_referee.repetition_tracker)
	engine_worker.search_progressed.connect(_on_search_progressed)
	engine_worker.search_completed.connect(_on_search_completed)
	engine_worker.search_failed.connect(_on_search_failed)
	engine_worker.analysis_updated.connect(_on_analysis_updated)

	input_controller = InputController.new(game_state, board, board_view, _shogi_engine, sfen_serializer)
	input_controller.move_submitted.connect(_on_move_submitted)

	game_dialogs = GameDialogs.new(common_dialog)
	move_executor = MoveExecutor.new(
		game_state,
		board_view,
		audio_stream_player,
		_decide_promotion
	)

	background = Background.new()
	add_child(background)
	_add_license_nodes()

	layout = MainLayout.new(self)
	layout.layout_changed.connect(_on_layout_changed)
	_apply_theme()
	get_tree().root.size_changed.connect(layout.update, CONNECT_DEFERRED)
	layout.update()

	_restore_game()


func _add_license_nodes() -> void:
	license_button = Button.new()
	license_button.name = "LicenseButton"
	license_button.text = LicensePanel.TITLE
	license_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	license_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	license_button.pressed.connect(_on_license_button_pressed)
	add_child(license_button)
	license_panel = LicensePanel.new()
	add_child(license_panel)


func _apply_theme() -> void:
	var theme := WaTheme.create()
	button_container.theme = theme
	actions.theme = theme
	common_dialog.overlay.theme = theme
	license_button.theme = theme
	license_panel.overlay.theme = theme
	move_history_panel.theme = theme
	win_rate_bar.theme = theme
	sente_turn_card.theme = theme
	gote_turn_card.theme = theme
	last_move_panel.theme = theme


func _on_history_entries_changed() -> void:
	last_move_label.text = move_history_panel.last_entry_text()


func _on_new_game_button_pressed() -> void:
	if common_dialog.is_open:
		return
	layout.close_overlay()
	input_controller.cancel_holding()

	var ongoing := is_game_active and not game_state.move_history.is_empty()
	var chosen: MatchSettings = await game_dialogs.request_new_game(settings, ongoing)
	if chosen == null:
		return

	_reset_game(chosen)


func _on_undo_button_pressed() -> void:
	input_controller.cancel_holding()

	_undo_to_player_turn()


func _on_resign_button_pressed() -> void:
	layout.close_overlay()
	input_controller.cancel_holding()

	var result: bool = await game_dialogs.request_resign()
	if not result:
		return

	var is_sente_win := game_state.is_gote_turn()
	await _end_game(GameEnding.Type.RESIGNATION, is_sente_win)


func _on_license_button_pressed() -> void:
	if common_dialog.is_open:
		return
	layout.close_overlay()
	input_controller.cancel_holding()
	license_panel.open()


func _on_history_button_pressed() -> void:
	input_controller.cancel_holding()
	layout.set_history_open(not layout.is_history_open())


func _on_menu_button_pressed() -> void:
	input_controller.cancel_holding()
	layout.set_menu_open(not layout.is_menu_open())


func _on_history_backdrop_gui_input(event: InputEvent) -> void:
	# The emulated click precedes the touch, which would then reach the buttons below.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch := event as InputEventScreenTouch
	var mouse_button := event as InputEventMouseButton
	var is_left_click := mouse_button != null and mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT
	if is_left_click or (touch != null and touch.pressed):
		history_backdrop.accept_event()
		layout.close_overlay()


func _on_layout_changed(_is_portrait: bool) -> void:
	input_controller.cancel_holding()
	_is_hint_shown = false
	board.clear_hint_arrows()


func _update_button_states() -> void:
	menu_button.disabled = is_game_active and (is_ai_thinking or is_piece_moving or is_presenting_ending)
	license_button.disabled = menu_button.disabled
	if not is_game_active:
		new_game_button.disabled = false
		undo_button.disabled = not _has_player_move()
		hint_button.disabled = true
		resign_button.disabled = true
		return

	if is_ai_thinking or is_piece_moving or is_presenting_ending:
		new_game_button.disabled = true
		undo_button.disabled = true
		hint_button.disabled = true
		resign_button.disabled = true
		return

	new_game_button.disabled = false
	undo_button.disabled = not _has_player_move()
	hint_button.disabled = _hint_moves.is_empty()
	resign_button.disabled = game_state.move_history.is_empty()


func _reset_game(new_settings: MatchSettings) -> void:
	_set_up_game([], new_settings)
	_save_game()
	await _wait_for_loading_screen()
	sente_turn_card.play_emphasis()


func _restore_game() -> void:
	var saved := GameSave.read(GameConfig.save_path)
	var restored := MatchSettings.from_saved(saved)
	if saved.is_empty() or not saved.ending.is_empty() or not _set_up_game(saved.moves, restored):
		_reset_game(restored)
		return

	if not game_state.move_history.is_empty():
		var last_record: MoveRecord = game_state.move_history.back()
		if not last_record.is_drop():
			await _wait_for_loading_screen()
			# The move can be undone while the loading screen fades out.
			if not game_state.move_history.is_empty() and game_state.move_history.back() == last_record:
				board.flash_move_origin(last_record.from_col, last_record.from_row)


func _wait_for_loading_screen() -> void:
	var loading_screen := get_tree().get_first_node_in_group("loading_screen")
	if loading_screen != null:
		await loading_screen.tree_exited


func _set_up_game(moves: Array, new_settings: MatchSettings) -> bool:
	game_state.reset()
	input_controller.reset()
	is_game_active = true
	is_ai_thinking = false
	_ending = {}
	_clear_hint()
	for card: TurnCard in [sente_turn_card, gote_turn_card]:
		card.stop_emphasis()

	engine_worker.stop()
	_apply_settings(new_settings)
	win_rate_bar.reset_bar(true)
	game_state.setup_starting_position()
	game_referee.start()
	move_history_panel.clear()
	move_history_panel.add_game_start(game_state.move_count)
	board.cancel_check_seal()

	for move: Variant in moves:
		if not _replay_move(move):
			return false

	board_view.rebuild()
	_update_last_move_highlight()
	var position_info := _inspect_position()
	_restore_check_display(position_info)
	_update_turn_display()

	if position_info["in_check"] and not position_info["has_legal_move"]:
		if _is_ai_turn():
			_end_game.call_deferred(GameEnding.Type.CHECKMATE, game_state.is_gote_turn())
		else:
			_ask_checkmate.call_deferred()
	elif _is_ai_turn():
		_play_ai_turn()
	else:
		engine_worker.request_analysis()
	_update_button_states()
	return true


func _apply_settings(new_settings: MatchSettings) -> void:
	settings = new_settings
	engine_worker.ai_level = settings.ai_level
	var flipped := settings.is_board_flipped()
	board_view.set_flipped(flipped)
	layout.set_flipped(flipped)
	var level_name: String = GameConfig.AI_LEVEL_NAMES[settings.ai_level]
	for card: TurnCard in [sente_turn_card, gote_turn_card]:
		var is_ai := settings.is_ai_side(card.is_gote)
		card.set_player(_player_name(card.is_gote, is_ai), is_ai)
		card.set_level_name(level_name)


func _player_name(is_gote: bool, is_ai: bool) -> String:
	if settings.opponent == MatchSettings.Opponent.HUMAN:
		return "後手" if is_gote else "先手"
	return "AI" if is_ai else "あなた"


func _replay_move(saved_move: Variant) -> bool:
	if not saved_move is Dictionary:
		return false

	var legal_moves: Array = _shogi_engine.get_legal_moves(sfen_serializer.to_sfen())
	var matches := legal_moves.filter(func(move: Dictionary) -> bool: return _is_same_move(move, saved_move))
	if matches.is_empty():
		return false

	var move: Dictionary = matches[0]
	var record := move_executor.apply_without_view(_find_moving_piece(move), move.to_col, move.to_row, move.is_promotion)
	game_referee.commit(record)
	var prev_record: MoveRecord = game_state.move_history[-2] if game_state.move_history.size() >= 2 else null
	move_history_panel.add_move(game_state.move_count, record, prev_record)
	return true


func _is_same_move(move: Dictionary, saved_move: Dictionary) -> bool:
	if move.is_drop != saved_move.get("is_drop") or move.is_promotion != saved_move.get("is_promotion"):
		return false
	if move.to_col != saved_move.get("to_col") or move.to_row != saved_move.get("to_row"):
		return false
	if move.is_drop:
		return move.piece_type == saved_move.get("piece_type")
	return move.from_col == saved_move.get("from_col") and move.from_row == saved_move.get("from_row")


func _find_moving_piece(move: Dictionary) -> PieceState:
	if move.is_drop:
		return game_state.find_hand_piece(game_state.is_gote_turn(), move.piece_type)
	return game_state.get_piece(move.from_col, move.from_row)


func _save_game() -> void:
	GameSave.write(GameConfig.save_path, game_state.move_history, _ending, settings)


func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and input_controller.holding_state() != null:
		input_controller.handle_hover(_tap_coord(motion))


func _unhandled_input(event: InputEvent) -> void:
	if common_dialog.is_open or license_panel.is_open:
		return
	if layout.is_history_open() or layout.is_menu_open():
		if event.is_action_pressed("ui_cancel"):
			layout.close_overlay()
			get_viewport().set_input_as_handled()
		return
	var mouse_button := event as InputEventMouseButton
	if mouse_button == null or not mouse_button.pressed or mouse_button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not is_game_active or is_ai_thinking or is_piece_moving or is_presenting_ending:
		return

	var is_touch := mouse_button.device == InputEvent.DEVICE_ID_EMULATION
	var coord := _tap_coord(mouse_button)
	input_controller.handle_tap(coord, _tap_state(mouse_button, coord), is_touch)
	get_viewport().set_input_as_handled()


func _tap_coord(event: InputEventMouse) -> Vector2i:
	var local_event := board.make_input_local(event) as InputEventMouse
	var coord := board.position_to_cell(local_event.position)
	if coord.x < 0 or coord.x >= GameConfig.BOARD_COLS or coord.y < 0 or coord.y >= GameConfig.BOARD_ROWS:
		return InputController.OUTSIDE
	return coord


func _tap_state(event: InputEventMouseButton, coord: Vector2i) -> PieceState:
	if coord != InputController.OUTSIDE:
		return game_state.get_piece(coord.x, coord.y)

	for stand: PieceStand in [sente_piece_stand, gote_piece_stand]:
		var local_event := stand.make_input_local(event) as InputEventMouseButton
		var state := stand.piece_at(local_event.position)
		if state != null:
			return state
	return null


func _on_move_submitted(state: PieceState, col: int, row: int, mode: PromotionMode.Type) -> void:
	engine_worker.stop()
	_clear_hint()

	is_piece_moving = true
	_update_button_states()
	var record: MoveRecord = await move_executor.execute(state, col, row, mode)
	is_piece_moving = false
	_finish_turn(record)


func _finish_turn(record: MoveRecord) -> void:
	var outcome := game_referee.commit(record)
	_save_game()
	_update_button_states()
	_update_last_move_highlight()
	_update_check_highlight(_inspect_position()["in_check"])
	_update_turn_display(true)

	var prev_record: MoveRecord = game_state.move_history[-2] if game_state.move_history.size() >= 2 else null
	move_history_panel.add_move(game_state.move_count, record, prev_record, true)

	var is_gote_turn := game_state.is_gote_turn()
	match outcome:
		GameReferee.Outcome.SENNICHITE:
			await _end_game(GameEnding.Type.SENNICHITE, false, true)
			return
		GameReferee.Outcome.SENTE_WINS_BY_PERPETUAL_CHECK:
			await _end_game(GameEnding.Type.PERPETUAL_CHECK, true, true)
			return
		GameReferee.Outcome.GOTE_WINS_BY_PERPETUAL_CHECK:
			await _end_game(GameEnding.Type.PERPETUAL_CHECK, false, true)
			return
		GameReferee.Outcome.CHECKMATE:
			await _present_checkmate()
			if _is_ai_turn():
				await _end_game(GameEnding.Type.CHECKMATE, is_gote_turn)
			else:
				await _ask_checkmate()
			return
		GameReferee.Outcome.CHECK:
			board.play_check_seal()
			audio_stream_player.play_check()
		GameReferee.Outcome.CONTINUE:
			_dismiss_check_seal()

	if is_game_active and _is_ai_turn():
		_play_ai_turn()
	else:
		engine_worker.request_analysis()


func _ask_checkmate() -> void:
	layout.close_overlay()
	var is_gote_turn := game_state.is_gote_turn()
	var chose_to_resign: bool = await game_dialogs.request_checkmate(is_gote_turn)
	if chose_to_resign:
		await _end_game(GameEnding.Type.CHECKMATE, is_gote_turn)
	else:
		_undo_to_player_turn()


func _decide_promotion(state: PieceState) -> bool:
	board.update_last_move_highlight(state.current_col, state.current_row)
	_is_last_move_preshown = true
	return await game_dialogs.request_promotion(state)


func _play_ai_turn() -> void:
	is_ai_thinking = true
	_update_button_states()
	engine_worker.request_search()


func _on_search_failed() -> void:
	is_ai_thinking = false
	_update_button_states()


func _on_search_progressed(moves: Array) -> void:
	if moves.is_empty():
		return
	_update_win_rate_bar(moves[0].win_rate)


func _on_analysis_updated(moves: Array) -> void:
	if moves.is_empty():
		_update_win_rate_bar(0.0)
		_hint_moves = []
		_refresh_hint_arrows()
		_update_button_states()
		return

	_update_win_rate_bar(moves[0].win_rate)

	var best_win_rate: float = moves[0].win_rate
	_hint_moves = []
	for move in moves:
		if best_win_rate - move.win_rate <= GameConfig.HINT_WIN_RATE_MARGIN:
			_hint_moves.append(move)

	_refresh_hint_arrows()
	_update_button_states()


func _update_win_rate_bar(win_rate: float) -> void:
	if game_state.move_count == 0:
		win_rate_bar.reset_bar(false)
		return
	win_rate_bar.update_bar(1.0 - win_rate if game_state.is_gote_turn() else win_rate)


func _on_search_completed(move: Dictionary) -> void:
	await _wait_for_loading_screen()

	# 投了かどうか
	if move.is_empty():
		await _end_game(GameEnding.Type.RESIGNATION, not settings.player_is_gote, true)
		is_ai_thinking = false
		return

	var state := _find_moving_piece(move)
	if state == null:
		push_error("AIの着手を実行できません（対象の駒が見つかりません）")
		is_ai_thinking = false
		_update_button_states()
		return

	_turn_card_of(game_state.is_gote_turn()).hide_status()
	var mode: PromotionMode.Type = PromotionMode.Type.FORCE_PROMOTE if move.is_promotion else PromotionMode.Type.FORCE_STAY
	var record: MoveRecord = await move_executor.execute(state, move.to_col, move.to_row, mode)

	is_ai_thinking = false
	_finish_turn(record)


func _end_game(ending: GameEnding.Type, is_sente_win: bool, pauses_before_result: bool = false) -> void:
	layout.close_overlay()
	engine_worker.stop()
	_clear_hint()
	move_history_panel.add_ending(game_state.move_count + 1, ending, is_sente_win, true)
	_ending = {"type": ending, "is_sente_win": is_sente_win}
	_save_game()
	board.cancel_check_seal()
	sente_turn_card.set_active(false)
	gote_turn_card.set_active(false)
	match ending:
		GameEnding.Type.CHECKMATE, GameEnding.Type.RESIGNATION:
			layout.set_last_move_side(is_sente_win)
		GameEnding.Type.PERPETUAL_CHECK:
			layout.set_last_move_side(not is_sente_win)
	if pauses_before_result:
		await _pause_before_result()
	var last_move_text := ""
	if ending == GameEnding.Type.CHECKMATE:
		var history := game_state.move_history
		last_move_text = MoveHistoryPanel.format_move_notation(history[-1], history[-2] if history.size() >= 2 else null)
	await game_dialogs.show_result(game_state.move_count, ending, is_sente_win, last_move_text, settings)
	is_game_active = false

	_update_button_states()


func _present_checkmate() -> void:
	layout.close_overlay()
	is_presenting_ending = true
	_update_button_states()
	_turn_card_of(game_state.is_gote_turn()).hide_status()
	await board.play_checkmate_seal()
	await get_tree().create_timer(CHECKMATE_VIEW_SEC).timeout
	is_presenting_ending = false
	_update_button_states()


func _pause_before_result() -> void:
	is_presenting_ending = true
	_update_button_states()
	await get_tree().create_timer(ENDING_PAUSE_SEC).timeout
	is_presenting_ending = false
	_update_button_states()


func _undo_to_player_turn() -> void:
	if game_state.move_history.is_empty():
		return

	_undo_last_move()
	if _is_ai_turn():
		_undo_last_move()

	_save_game()
	engine_worker.request_analysis()


func _undo_last_move() -> void:
	if game_state.move_history.is_empty():
		return

	_clear_hint()

	if not is_game_active:
		move_history_panel.remove_last_move()

	var last_move := game_referee.rollback()
	move_executor.undo(last_move)

	is_game_active = true
	_ending = {}
	_update_last_move_highlight()
	_restore_check_display(_inspect_position())
	_update_turn_display()
	_update_button_states()
	move_history_panel.remove_last_move()

	if game_state.move_count <= 0:
		engine_worker.stop()
		win_rate_bar.reset_bar(false)


func _update_last_move_highlight() -> void:
	if _is_last_move_preshown:
		_is_last_move_preshown = false
		return
	if game_state.move_history.is_empty():
		board.clear_last_move_highlight()
	else:
		var last_record: MoveRecord = game_state.move_history.back()
		board.update_last_move_highlight(last_record.to_col, last_record.to_row)


func _inspect_position() -> Dictionary:
	return _shogi_engine.inspect_position(sfen_serializer.to_sfen())


func _restore_check_display(position_info: Dictionary) -> void:
	_update_check_highlight(position_info["in_check"])
	if position_info["in_check"] and position_info["has_legal_move"]:
		board.show_resting_check_seal()
	else:
		board.cancel_check_seal()


func _dismiss_check_seal() -> void:
	if not board.is_check_seal_visible():
		return
	# In portrait, the move notation takes over the same row as the fading seal.
	last_move_label.hide()
	await board.dismiss_check_seal()
	last_move_label.show()


func _update_check_highlight(in_check: bool) -> void:
	var king := game_state.find_king(game_state.is_gote_turn()) if in_check else null
	if king == null:
		board.clear_check_highlight()
	else:
		layout.set_checked_side(king.is_gote)
		board.show_check_highlight(king.current_col, king.current_row)


func _clear_hint() -> void:
	_hint_moves = []
	_is_hint_shown = false
	board.clear_hint_arrows()
	_update_button_states()


func _on_hint_button_pressed() -> void:
	if _hint_moves.is_empty():
		return

	input_controller.cancel_holding()
	_is_hint_shown = true
	_show_hint_arrows()


func _refresh_hint_arrows() -> void:
	if _is_hint_shown:
		_show_hint_arrows()


func _show_hint_arrows() -> void:
	var entries: Array[Dictionary] = []
	for i in _hint_moves.size():
		var move := _hint_moves[i]
		var source := _hint_source(move)
		if not source.is_valid():
			continue

		entries.append({
			"from": source.call(),
			"to": board.cell_to_position(move.to_col, move.to_row),
			"rank": i + 1,
			"source": source,
			"key": _hint_key(move),
		})

	board.show_hint_arrows(entries)


func _hint_key(move: Dictionary) -> Array:
	return [move.is_drop, move.from_col, move.from_row, move.to_col, move.to_row, move.piece_type, move.is_promotion]


func _hint_source(move: Dictionary) -> Callable:
	if not move.is_drop:
		return board_view.position_of.bind(game_state.get_piece(move.from_col, move.from_row))

	var is_gote := game_state.is_gote_turn()
	if not game_state.has_hand_piece(is_gote, move.piece_type):
		return Callable()

	return _drop_source_position.bind(is_gote, move.piece_type)


func _drop_source_position(is_gote: bool, piece_type: PieceState.Type) -> Vector2:
	var held := input_controller.holding_state()
	if held != null and held.is_in_hand() and held.is_gote == is_gote and held.piece_type == piece_type:
		return board_view.position_of(held)

	return board_view.position_of(game_state.find_hand_piece(is_gote, piece_type))


func _update_turn_display(animated: bool = false) -> void:
	var is_gote_turn := game_state.is_gote_turn()
	sente_turn_card.set_active(is_game_active and not is_gote_turn, animated)
	gote_turn_card.set_active(is_game_active and is_gote_turn, animated)
	layout.set_last_move_side(not is_gote_turn)


func _turn_card_of(is_gote: bool) -> TurnCard:
	return gote_turn_card if is_gote else sente_turn_card


func _is_ai_turn() -> bool:
	return settings.is_ai_side(game_state.is_gote_turn())


func _has_player_move() -> bool:
	var player_move_count := 2 if settings.is_ai_side(false) else 1
	return game_state.move_history.size() >= player_move_count

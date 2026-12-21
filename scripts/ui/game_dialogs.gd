class_name GameDialogs

extends RefCounted


const OPPONENT_NAMES: Array[String] = ["AIと対局", "ふたりで対局"]
const SIDE_NAMES: Array[String] = ["先手", "後手"]
const ROW_LABELS: Array[String] = ["対局", "先後", "強さ"]
const TWO_PLAYER_NOTE = "同じ画面で交互に指します"


var _common_dialog: CommonDialog


func _init(common_dialog: CommonDialog) -> void:
	_common_dialog = common_dialog


func request_new_game(current: MatchSettings, ongoing: bool = false) -> MatchSettings:
	var rows := [OPPONENT_NAMES, SIDE_NAMES, GameConfig.AI_LEVEL_NAMES]
	var selected: Array[int] = [current.opponent, 1 if current.player_is_gote else 0, current.ai_level]
	_common_dialog.choice_selected.connect(_on_new_game_choice_selected)
	var warning := "今の対局を終了して、新しい対局を始めます。" if ongoing else ""
	var chosen: Array[int] = await _common_dialog.ask_user_with_choices("新 規 対 局", ROW_LABELS, rows, selected, "はじめる", "戻る", true, warning)
	_common_dialog.choice_selected.disconnect(_on_new_game_choice_selected)
	if chosen.is_empty():
		return null

	var settings := MatchSettings.new()
	settings.opponent = chosen[0] as MatchSettings.Opponent
	if settings.opponent == MatchSettings.Opponent.HUMAN:
		settings.player_is_gote = current.player_is_gote
		settings.ai_level = current.ai_level
	else:
		settings.player_is_gote = chosen[1] == 1
		settings.ai_level = chosen[2] as AiLevel.Level
	return settings


func _on_new_game_choice_selected(row: int, index: int) -> void:
	if row != 0:
		return
	var is_ai := index == MatchSettings.Opponent.AI
	_common_dialog.set_choice_row_visible(1, is_ai)
	_common_dialog.set_choice_row_visible(2, is_ai)
	_common_dialog.set_choice_row_note(1, "" if is_ai else TWO_PLAYER_NOTE)


func request_resign() -> bool:
	return await _common_dialog.ask_user("投了しますか？", "投了する", "投了しない", true)


func request_checkmate(is_gote_mated: bool) -> bool:
	var mated_text := "後手" if is_gote_mated else "先手"
	var message := "%sの玉が詰まされました。\n投了しますか？" % mated_text
	return await _common_dialog.ask_user(message, "投了する", "待った", true)


func request_promotion(state: PieceState) -> bool:
	var promoted := PiecePreview.new(state.piece_type, true)
	var unpromoted := PiecePreview.new(state.piece_type, false)
	return await _common_dialog.ask_user_with_button_headers("成りますか？", "成る", "成らない", promoted, unpromoted)


func show_result(move_count: int, ending: GameEnding.Type, is_sente_win: bool, last_move_text: String, settings: MatchSettings) -> void:
	await _common_dialog.ask_user(format_result(move_count, ending, is_sente_win, last_move_text, settings), "OK", "")


static func format_result(move_count: int, ending: GameEnding.Type, is_sente_win: bool, last_move_text: String, settings: MatchSettings) -> String:
	var winner_text := "先手" if is_sente_win else "後手"
	var loser_text := "後手" if is_sente_win else "先手"
	var reason: String
	match ending:
		GameEnding.Type.CHECKMATE:
			reason = "%d手目 %sで詰み" % [move_count, last_move_text.replace("　", "")]
		GameEnding.Type.RESIGNATION:
			reason = "%d手で%sの投了" % [move_count, loser_text]
		GameEnding.Type.SENNICHITE:
			return "%d手で千日手\n引き分け" % move_count
		GameEnding.Type.PERPETUAL_CHECK:
			reason = "%d手で連続王手の千日手（%sの反則）" % [move_count, loser_text]

	var result: String
	if settings.opponent == MatchSettings.Opponent.AI:
		result = "あなたの勝ち" if is_sente_win != settings.player_is_gote else "あなたの負け"
	else:
		result = "%sの勝ち" % winner_text
	return "%s\n%s" % [reason, result]

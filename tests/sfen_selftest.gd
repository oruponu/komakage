extends SceneTree


const START_SFEN := "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1"
const START_SFEN_W := "lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL w - 1"


var _failures: int = 0
var _input_controller: GDScript


func _initialize() -> void:
	var engine := ShogiEngine.new()
	_input_controller = load("res://scripts/game/input_controller.gd")

	_test_serializer()
	_test_piece_type_values()
	_test_initial_position(engine)
	_test_hash_turn_bit(engine)
	_test_legal_move_keys(engine)
	_test_pinned_gold(engine)
	_test_destinations_dedup(engine)
	_test_pawn_drops(engine)
	_test_knight_drops(engine)
	_test_uchifuzume(engine)
	_test_double_check(engine)
	_test_mate(engine)
	_test_not_mate(engine)
	_test_block_drop(engine)
	_test_block_escape(engine)
	_test_stalemate(engine)
	_test_multidigit_hand(engine)
	_test_invalid_input(engine)
	_test_search(engine)
	_test_promotion_mode(engine)
	_test_search_gote_promotion(engine)

	if _failures == 0:
		print("SFEN selftest: all passed")
	else:
		printerr("SFEN selftest: %d failed" % _failures)

	quit(1 if _failures > 0 else 0)


func _check(test_name: String, condition: bool) -> void:
	if condition:
		print("ok: " + test_name)
	else:
		_failures += 1
		printerr("FAILED: " + test_name)


func _test_serializer() -> void:
	var game_state := GameState.new()
	game_state.reset()
	game_state.move_count = 1

	game_state.register_piece(_piece_state(PieceState.Type.KING, true, false, 4, 0))
	game_state.register_piece(_piece_state(PieceState.Type.ROOK, true, true, 3, 2))
	game_state.register_piece(_piece_state(PieceState.Type.PAWN, false, false, 4, 6))
	game_state.register_piece(_piece_state(PieceState.Type.SILVER, false, true, 0, 8))
	game_state.register_piece(_piece_state(PieceState.Type.KING, false, false, 4, 8))

	game_state.sente_hand.append(PieceState.new(PieceState.Type.PAWN, false))
	game_state.sente_hand.append(PieceState.new(PieceState.Type.PAWN, false))
	game_state.gote_hand.append(PieceState.new(PieceState.Type.GOLD, true))

	var serializer := SfenSerializer.new(game_state)
	var expected := "4k4/9/3+r5/9/9/9/4P4/9/+S3K4 w 2Pg 2"
	_check("to_sfen: encodes board, promoted pieces, hand, gote to move and move count", serializer.to_sfen() == expected)


func _test_piece_type_values() -> void:
	var pairs := {
		PieceState.Type.KING: ShogiEngine.PIECE_KING,
		PieceState.Type.ROOK: ShogiEngine.PIECE_ROOK,
		PieceState.Type.BISHOP: ShogiEngine.PIECE_BISHOP,
		PieceState.Type.GOLD: ShogiEngine.PIECE_GOLD,
		PieceState.Type.SILVER: ShogiEngine.PIECE_SILVER,
		PieceState.Type.KNIGHT: ShogiEngine.PIECE_KNIGHT,
		PieceState.Type.LANCE: ShogiEngine.PIECE_LANCE,
		PieceState.Type.PAWN: ShogiEngine.PIECE_PAWN,
	}
	for piece_type in pairs:
		_check("piece type value: %s matches the engine constant" % PieceState.Type.keys()[piece_type], piece_type == pairs[piece_type])


func _piece_state(piece_type: PieceState.Type, is_gote: bool, is_promoted: bool, col: int, row: int) -> PieceState:
	var state := PieceState.new(piece_type, is_gote, col, row)
	state.is_promoted = is_promoted
	return state


func _destinations(engine: ShogiEngine, sfen: String, col: int, row: int) -> Array[Vector2i]:
	var state := PieceState.new(PieceState.Type.PAWN, false, col, row)
	return _input_controller.destinations_of(_input_controller.moves_for(engine.get_legal_moves(sfen), state))


func _drop_targets(engine: ShogiEngine, sfen: String, piece_type: PieceState.Type) -> Array[Vector2i]:
	var state := PieceState.new(piece_type, false)
	return _input_controller.destinations_of(_input_controller.moves_for(engine.get_legal_moves(sfen), state))


func _promotion_mode(engine: ShogiEngine, sfen: String, from: Vector2i, to: Vector2i) -> PromotionMode.Type:
	var state := PieceState.new(PieceState.Type.PAWN, false, from.x, from.y)
	var moves: Array[Dictionary] = _input_controller.moves_for(engine.get_legal_moves(sfen), state)
	return PromotionMode.from_moves(_input_controller.moves_to(moves, to))


func _test_initial_position(engine: ShogiEngine) -> void:
	var position: Dictionary = engine.inspect_position(START_SFEN)
	_check("starting position: sente is not in check", not position["in_check"])
	_check("starting position: gote is not in check", not engine.inspect_position(START_SFEN_W)["in_check"])
	_check("starting position: has legal moves", position["has_legal_move"])

	var pawn_moves := _destinations(engine, START_SFEN, 4, 6)
	_check("starting position: pawn on 5g moves only to 5f", pawn_moves.size() == 1 and pawn_moves[0] == Vector2i(4, 5))


func _test_hash_turn_bit(engine: ShogiEngine) -> void:
	var hash_b: int = engine.inspect_position(START_SFEN)["hash"]
	_check("hash: differs by side to move", hash_b != engine.inspect_position(START_SFEN_W)["hash"])
	_check("hash: matches for the same SFEN", hash_b == engine.inspect_position(START_SFEN)["hash"])


func _test_legal_move_keys(engine: ShogiEngine) -> void:
	var moves: Array = engine.get_legal_moves(START_SFEN)
	_check("get_legal_moves: returns 30 moves in the starting position", moves.size() == 30)
	var keys := ["from_col", "from_row", "to_col", "to_row", "piece_type", "is_drop", "is_promotion"]
	_check("get_legal_moves: each move has 7 keys", moves.size() > 0 and moves[0].keys().size() == 7 and moves[0].has_all(keys))

	var drops: Array = engine.get_legal_moves("8k/9/9/9/9/9/9/9/4K4 b G 1").filter(func(move): return move.is_drop)
	_check("get_legal_moves: drop moves have origin -1", drops.size() > 0 and drops.all(func(move): return move.from_col == -1 and move.from_row == -1))


func _test_pinned_gold(engine: ShogiEngine) -> void:
	var sfen := "4r3k/9/9/9/4G4/9/9/9/4K4 b - 1"
	var moves := _destinations(engine, sfen, 4, 4)
	var ok := moves.size() == 2 and Vector2i(4, 3) in moves and Vector2i(4, 5) in moves
	_check("self-check exclusion: gold pinned between rook and king moves only along the file", ok)


func _test_destinations_dedup(engine: ShogiEngine) -> void:
	var sfen := "4k4/9/9/4P4/9/9/9/9/4K4 b - 1"
	var state := PieceState.new(PieceState.Type.PAWN, false, 4, 3)
	var moves: Array[Dictionary] = _input_controller.moves_for(engine.get_legal_moves(sfen), state)
	_check("moves_for: pawn on 5d has 2 moves (promotion and non-promotion)", moves.size() == 2)
	var destinations: Array[Vector2i] = _input_controller.destinations_of(moves)
	_check("move guide: shows a destination with promotion and non-promotion as 1 square", destinations.size() == 1 and destinations[0] == Vector2i(4, 2))


func _test_pawn_drops(engine: ShogiEngine) -> void:
	var sfen := "8k/9/9/9/9/9/4P4/9/4K4 b P 1"
	var drops := _drop_targets(engine, sfen, PieceState.Type.PAWN)
	var ok := drops.size() == 64
	for drop in drops:
		if drop.y == 0 or drop.x == 4:
			ok = false
	_check("pawn drop: allows 64 squares, excluding the nifu file and the last rank", ok)


func _test_knight_drops(engine: ShogiEngine) -> void:
	var sfen := "8k/9/9/9/9/9/4P4/9/4K4 b NP 1"
	var drops := _drop_targets(engine, sfen, PieceState.Type.KNIGHT)
	var ok := drops.size() == 61
	for drop in drops:
		if drop.y <= 1:
			ok = false
	_check("knight drop: allows 61 squares, excluding the last two ranks", ok)


func _test_uchifuzume(engine: ShogiEngine) -> void:
	var sfen := "7lk/7p1/8S/9/9/9/9/9/4K4 b P 1"
	var drops := _drop_targets(engine, sfen, PieceState.Type.PAWN)
	_check("pawn-drop mate: excludes the pawn drop on 1b", not Vector2i(8, 1) in drops)
	_check("pawn-drop mate: allows pawn drops on other squares", drops.size() > 0)


func _test_double_check(engine: ShogiEngine) -> void:
	var sfen := "4r3k/9/9/9/b8/9/9/9/4K4 b R 1"
	var position: Dictionary = engine.inspect_position(sfen)
	_check("double check: is detected as check", position["in_check"])
	_check("double check: allows no interposition anywhere", _drop_targets(engine, sfen, PieceState.Type.ROOK).is_empty())
	_check("double check: king still has an escape", position["has_legal_move"])


func _test_mate(engine: ShogiEngine) -> void:
	var position: Dictionary = engine.inspect_position("4k4/4G4/4G4/9/9/9/9/9/4K4 w - 1")
	_check("head-gold mate: is check", position["in_check"])
	_check("head-gold mate: has no legal moves (checkmate)", not position["has_legal_move"])


func _test_not_mate(engine: ShogiEngine) -> void:
	var position: Dictionary = engine.inspect_position("4k4/4G4/9/9/9/9/9/9/4K4 w - 1")
	_check("not mate: king can capture an unsupported gold", position["has_legal_move"])


func _test_block_drop(engine: ShogiEngine) -> void:
	var sfen := "4k4/9/9/9/9/9/9/9/4R3K w p 1"
	var drops := _drop_targets(engine, sfen, PieceState.Type.PAWN)
	var ok := drops.size() == 7
	for drop in drops:
		if drop.x != 4:
			ok = false
	_check("interposition: allows only pawn drops blocking the rook file (7 squares)", ok)


func _test_block_escape(engine: ShogiEngine) -> void:
	var position: Dictionary = engine.inspect_position("8k/6G2/9/9/9/9/9/9/4K3R w p 1")
	_check("interposition escape: is detected as check", position["in_check"])
	_check("interposition escape: dropping a pawn escapes the check", position["has_legal_move"])
	_check("interposition escape: is checkmate without pieces in hand", not engine.inspect_position("8k/6G2/9/9/9/9/9/9/4K3R w - 1")["has_legal_move"])


func _test_stalemate(engine: ShogiEngine) -> void:
	var position: Dictionary = engine.inspect_position("8k/6G2/7G1/9/9/9/9/9/4K4 w - 1")
	_check("stalemate: is not check", not position["in_check"])
	_check("stalemate: has no legal moves", not position["has_legal_move"])


func _test_multidigit_hand(engine: ShogiEngine) -> void:
	var drops := _drop_targets(engine, "4k4/9/9/9/9/9/9/9/4K4 b 18P 1", PieceState.Type.PAWN)
	_check("two-digit hand count: 18 pawns in hand can be dropped on 71 squares", drops.size() == 71)


func _test_invalid_input(engine: ShogiEngine) -> void:
	_check("invalid SFEN: bad piece char gives an empty board (no legal moves)", not engine.inspect_position("xyz b - 1")["has_legal_move"])
	_check("invalid SFEN: too few ranks gives an empty board (no check)", not engine.inspect_position("lnsgkgsnl/9 b - 1")["in_check"])
	_check("invalid SFEN: zero hand count gives an empty board", not engine.inspect_position("4k4/9/9/9/9/9/9/9/4K4 b 0P 1")["has_legal_move"])
	_check("invalid SFEN: missing move count gives an empty board", not engine.inspect_position("4k4/9/9/9/9/9/9/9/4K4 b -")["has_legal_move"])
	_check("invalid SFEN: get_legal_moves returns empty", engine.get_legal_moves("xyz b - 1").is_empty())


func _test_search(engine: ShogiEngine) -> void:
	engine.update_state_from_sfen("4k4/9/4G4/9/9/9/9/9/4K4 b G 1")
	var move: Dictionary = engine.search_best_move()
	var found_mate: bool = (
		not move.is_empty()
		and move.is_drop
		and move.piece_type == PieceState.Type.GOLD
		and move.to_col == 4
		and move.to_row == 1
	)
	_check("search: finds the mate-in-one gold drop on 5b", found_mate)
	_check("search: drop move has origin -1", move.get("from_col") == -1 and move.get("from_row") == -1)

	engine.update_state_from_sfen("4k4/9/9/9/9/9/4g4/9/4K4 w g 1")
	var gote_moves: Array = engine.search_top_moves(1)
	var found_gote_mate: bool = (
		gote_moves.size() == 1
		and gote_moves[0].is_drop
		and gote_moves[0].piece_type == PieceState.Type.GOLD
		and gote_moves[0].to_col == 4
		and gote_moves[0].to_row == 7
	)
	_check("search: finds the mate-in-one gold drop on 5h for gote", found_gote_mate)
	_check("search: win_rate is from the side to move (1.0 for the mating move by gote)", found_gote_mate and gote_moves[0].win_rate == 1.0)

	engine.update_state_from_sfen("4k4/4G4/4G4/9/9/9/9/9/4K4 w - 1")
	_check("search: mated side resigns (empty Dictionary)", engine.search_best_move().is_empty())

	engine.update_state_from_sfen("xyz b - 1")
	_check("search: treats invalid SFEN as an empty board and resigns", engine.search_best_move().is_empty())


func _test_promotion_mode(engine: ShogiEngine) -> void:
	_check("promotion mode: returns ASK_USER for a pawn entering the promotion zone",
			_promotion_mode(engine, "4k4/9/9/4P4/9/9/9/9/4K4 b - 1", Vector2i(4, 3), Vector2i(4, 2)) == PromotionMode.Type.ASK_USER)
	_check("promotion mode: returns ASK_USER for a silver leaving the promotion zone",
			_promotion_mode(engine, "4k4/9/4S4/9/9/9/9/9/4K4 b - 1", Vector2i(4, 2), Vector2i(3, 3)) == PromotionMode.Type.ASK_USER)
	_check("promotion mode: returns FORCE_PROMOTE for a pawn entering the last rank",
			_promotion_mode(engine, "4k4/P8/9/9/9/9/9/9/4K4 b - 1", Vector2i(0, 1), Vector2i(0, 0)) == PromotionMode.Type.FORCE_PROMOTE)
	_check("promotion mode: returns FORCE_PROMOTE for a knight entering the second-to-last rank",
			_promotion_mode(engine, "4k4/9/9/N8/9/9/9/9/4K4 b - 1", Vector2i(0, 3), Vector2i(1, 1)) == PromotionMode.Type.FORCE_PROMOTE)
	_check("promotion mode: returns FORCE_STAY for a move outside the promotion zone",
			_promotion_mode(engine, START_SFEN, Vector2i(4, 6), Vector2i(4, 5)) == PromotionMode.Type.FORCE_STAY)
	_check("promotion mode: returns FORCE_STAY for a tokin inside the promotion zone",
			_promotion_mode(engine, "4k4/9/4+P4/9/9/9/9/9/4K4 b - 1", Vector2i(4, 2), Vector2i(4, 1)) == PromotionMode.Type.FORCE_STAY)
	_check("promotion mode: returns ASK_USER for a gote pawn entering rank g",
			_promotion_mode(engine, "4k4/9/9/9/9/4p4/9/9/4K4 w - 1", Vector2i(4, 5), Vector2i(4, 6)) == PromotionMode.Type.ASK_USER)


func _test_search_gote_promotion(engine: ShogiEngine) -> void:
	engine.update_state_from_sfen("4k4/9/9/9/9/9/4p4/4R4/K8 w - 1")
	var move: Dictionary = engine.search_best_move()
	var found: bool = (
		not move.is_empty()
		and not move.is_drop
		and move.piece_type == PieceState.Type.PAWN
		and move.to_col == 4
		and move.to_row == 7
		and move.is_promotion
	)
	_check("search: gote pawn captures the rook on 5h and promotes", found)

class_name Piece

extends Node2D


signal landing_ended


const SELECTED_SCALE = 1.15
const RAISED_Z_INDEX = 10
const LIFT_SEC = 0.08
const LANDING_SEC = 0.12
const LANDING_SCALE = 0.96
const DROP_SCALE = 1.25
const DROP_LANDING_SCALE = 0.93
const DROP_LIFT = (DROP_SCALE - 1.0) / (SELECTED_SCALE - 1.0)
const FLIP_TIME_SEC = 0.3
const FLIP_SHADE = Color(0.6, 0.6, 0.6)
const SHADOW_TEXTURE: Texture2D = preload("res://assets/images/piece_shadow.png")
const SHADOW_SCALE = Vector2(0.5, 0.5)
const SHADOW_OFFSET = Vector2(2, 4)
const HELD_SHADOW_OFFSET = Vector2(3, 7)
const SHADOW_COLOR = Color("2a180866")
const HELD_SHADOW_COLOR = Color("2a180880")
const PROMOTED_TEXT_COLOR = Color("8f1d21")
const PIECE_DATA = {
	PieceState.Type.KING: {
		"default": "玉",
		"gote": "王"
	},
	PieceState.Type.ROOK: {
		"default": "飛",
		"promoted": "龍"
	},
	PieceState.Type.BISHOP: {
		"default": "角",
		"promoted": "馬"
	},
	PieceState.Type.GOLD: {
		"default": "金"
	},
	PieceState.Type.SILVER: {
		"default": "銀",
		"promoted": "全"
	},
	PieceState.Type.KNIGHT: {
		"default": "桂",
		"promoted": "圭"
	},
	PieceState.Type.LANCE: {
		"default": "香",
		"promoted": "杏"
	},
	PieceState.Type.PAWN: {
		"default": "歩",
		"promoted": "と"
	}
}


@onready var label: Label = $Label


var state: PieceState = null
var is_held: bool = false
var follows_mouse: bool = false
var is_board_flipped: bool = false
var is_in_flight: bool = false:
	set(value):
		is_in_flight = value
		z_index = RAISED_Z_INDEX if value else 0
var lift: float = 0.0:
	set(value):
		lift = value
		_apply_motion()
var squash: float = 1.0:
	set(value):
		squash = value
		_apply_motion()
var flip_ratio: float = 1.0:
	set(value):
		flip_ratio = value
		_apply_motion()
var _base_scale := Vector2.ONE
var _shadow: Sprite2D = null
var _lift_tween: Tween
var _flip_tween: Tween
var _turn_tween: Tween
var _slide_tween: Tween
var _is_landing: bool = false
var _landing_serial: int = 0


func _ready() -> void:
	_base_scale = scale
	_shadow = Sprite2D.new()
	_shadow.texture = SHADOW_TEXTURE
	_shadow.scale = SHADOW_SCALE
	add_child(_shadow)
	move_child(_shadow, 0)
	_apply_motion()


func _process(_delta: float) -> void:
	if follows_mouse:
		global_position = get_global_mouse_position()


func set_held(held: bool, follows: bool) -> void:
	is_held = held
	follows_mouse = held and follows
	if held:
		z_index = RAISED_Z_INDEX
	lift_to(1.0 if held and not follows else 0.0)


func lift_to(target: float) -> void:
	var interrupted_landing := _kill_lift_tween()
	var duration := LIFT_SEC * absf(target - lift)
	if is_zero_approx(duration):
		lift = target
		if is_zero_approx(target):
			_lower_if_settled()
	else:
		_lift_tween = create_tween()
		_lift_tween.tween_property(self, "lift", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if is_zero_approx(target):
			_lift_tween.finished.connect(_lower_if_settled)
	if interrupted_landing:
		landing_ended.emit()


func slide_to(target: Vector2, height: float) -> void:
	lift_to(height)
	z_index = RAISED_Z_INDEX
	_slide_tween = create_tween()
	_slide_tween.tween_property(self, "position", target, GameConfig.PIECE_MOVE_TIME_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await _slide_tween.finished


func play_landing(squash_scale: float = LANDING_SCALE) -> void:
	var interrupted_landing := _kill_lift_tween()
	var half_time := LANDING_SEC / 2.0
	_landing_serial += 1
	var serial := _landing_serial
	_is_landing = true
	_lift_tween = create_tween()
	_lift_tween.tween_property(self, "lift", 0.0, half_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lift_tween.parallel().tween_property(self, "squash", squash_scale, half_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(self, "squash", 1.0, half_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lift_tween.finished.connect(_end_landing)
	if interrupted_landing:
		landing_ended.emit()
	if _is_landing and _landing_serial == serial:
		await landing_ended


func _end_landing() -> void:
	_is_landing = false
	_lower_if_settled()
	landing_ended.emit()


func _lower_if_settled() -> void:
	if is_held or is_in_flight:
		return
	if _slide_tween != null and _slide_tween.is_running():
		return
	z_index = 0


func _kill_lift_tween() -> bool:
	if _lift_tween != null:
		_lift_tween.kill()
	var was_landing := _is_landing
	_is_landing = false
	return was_landing


func stop_motion() -> void:
	var interrupted_landing := _kill_lift_tween()
	for tween: Tween in [_flip_tween, _turn_tween]:
		if tween != null:
			tween.kill()
	is_in_flight = false
	lift = 0.0
	squash = 1.0
	flip_ratio = 1.0
	modulate = Color.WHITE
	refresh_display()
	if interrupted_landing:
		landing_ended.emit()


func finish_flight() -> void:
	lift_to(0.0)
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.finished.connect(func() -> void: is_in_flight = false)
	else:
		is_in_flight = false


func facing_degrees() -> float:
	return 180.0 if state.is_gote != is_board_flipped else 0.0


func turn_to_facing() -> void:
	if _turn_tween != null:
		_turn_tween.kill()
	if is_equal_approx(fposmod(rotation_degrees, 360.0), facing_degrees()):
		return
	_turn_tween = create_tween()
	_turn_tween.tween_method(_set_turn, rotation, rotation + PI, GameConfig.PIECE_MOVE_TIME_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn_tween.tween_callback(func() -> void: _set_turn(deg_to_rad(facing_degrees())))


func _set_turn(radians: float) -> void:
	rotation = radians
	_apply_motion()


func play_flip() -> void:
	await start_flip().finished


func start_flip() -> Tween:
	var half_time := FLIP_TIME_SEC / 2.0
	var tween := create_tween()
	_flip_tween = tween
	tween.tween_property(self, "flip_ratio", 0.0, half_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "modulate", FLIP_SHADE, half_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(refresh_display)
	tween.tween_property(self, "flip_ratio", 1.0, half_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate", Color.WHITE, half_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return tween


func refresh_display(snaps_rotation: bool = true) -> void:
	if state == null or not PIECE_DATA.has(state.piece_type):
		label.text = "？"
		return

	var data: Dictionary = PIECE_DATA[state.piece_type]
	var display_text: String = data.get("default", "？")
	if state.is_promoted and data.has("promoted"):
		display_text = data["promoted"]
	elif state.is_gote and data.has("gote"):
		display_text = data["gote"]
	label.text = display_text

	if state.is_promoted:
		label.modulate = PROMOTED_TEXT_COLOR
	else:
		label.modulate = Color.BLACK

	if snaps_rotation:
		rotation_degrees = facing_degrees()
	_apply_motion()


static func face_text(state: PieceState, back: bool) -> String:
	var data: Dictionary = PIECE_DATA.get(state.piece_type, {})
	if back:
		return data.get("promoted", "")
	if state.is_gote and data.has("gote"):
		return data["gote"]
	return data.get("default", "？")


func _apply_motion() -> void:
	if _shadow == null:
		return

	var current_scale := _base_scale * lerpf(1.0, SELECTED_SCALE, lift) * squash
	scale = current_scale
	scale.x *= flip_ratio
	_shadow.position = SHADOW_OFFSET.lerp(HELD_SHADOW_OFFSET, lift).rotated(-rotation) / current_scale
	_shadow.modulate = SHADOW_COLOR.lerp(HELD_SHADOW_COLOR, lift)

class_name CheckSeal

extends Node2D


signal finished


const COLOR = Color("b8322aeb")
const SIZE = Vector2(104, 54)
const CORNER_RADIUS = 5
const TILT_DEGREES = -6.0
const RULE_INSET = 4.0
const RULE_WIDTH = 2.0
const FONT_SIZE = 33
const START_SCALE = 1.25
const PRESS_SEC = 0.15
const CHECK_HOLD_SEC = 0.3
const SETTLE_SEC = 0.18
const REST_SCALE = 0.8
const PORTRAIT_REST_SCALE = 0.92
const REST_TILT_DEGREES = -4.0
const MATE_HOLD_SEC = 0.5
const MATE_FADE_SEC = 0.2
const DISMISS_SEC = 0.08
const FONT: Font = preload("res://assets/fonts/YujiSyuku-Regular.ttf")
const CHECK_CHARACTERS: Array[String] = ["王", "手"]
const CHECKMATE_CHARACTERS: Array[String] = ["詰", "み"]


var _tween: Tween = null
var _characters: Array[String] = CHECK_CHARACTERS
var _rest_scale := REST_SCALE
var _settle_progress := 0.0


func _init() -> void:
	rotation = deg_to_rad(TILT_DEGREES)
	visible = false


func _draw() -> void:
	var rect := Rect2(-SIZE / 2.0, SIZE)
	var face := StyleBoxFlat.new()
	face.bg_color = COLOR
	face.set_corner_radius_all(int(CORNER_RADIUS))
	draw_style_box(face, rect)

	var rule := StyleBoxFlat.new()
	rule.draw_center = false
	rule.border_color = WaTheme.WASHI
	rule.set_border_width_all(int(RULE_WIDTH))
	rule.set_corner_radius_all(int(CORNER_RADIUS - RULE_INSET))
	draw_style_box(rule, rect.grow(-RULE_INSET))

	var baseline := (FONT.get_ascent(FONT_SIZE) - FONT.get_descent(FONT_SIZE)) * 0.5
	draw_string(FONT, Vector2(rect.position.x, baseline), "".join(_characters), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, FONT_SIZE, WaTheme.WASHI)


func set_portrait(portrait: bool) -> void:
	_rest_scale = PORTRAIT_REST_SCALE if portrait else REST_SCALE
	if _settle_progress > 0.0:
		_settle(_settle_progress)


func play() -> void:
	_press(CHECK_CHARACTERS)
	_tween.tween_interval(CHECK_HOLD_SEC)
	_tween.tween_method(_settle, 0.0, 1.0, SETTLE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_checkmate() -> void:
	_press(CHECKMATE_CHARACTERS)
	_tween.tween_interval(MATE_HOLD_SEC)
	_tween.tween_property(self, "modulate:a", 0.0, MATE_FADE_SEC)
	_tween.tween_callback(_finish)


func show_resting_check() -> void:
	_show_seal(CHECK_CHARACTERS)
	_settle(1.0)


func _show_seal(characters: Array[String]) -> void:
	cancel()
	_characters = characters
	queue_redraw()
	visible = true
	modulate.a = 1.0


func _press(characters: Array[String]) -> void:
	_show_seal(characters)
	_settle_progress = 0.0
	rotation_degrees = TILT_DEGREES
	scale = Vector2.ONE * START_SCALE
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, PRESS_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _settle(progress: float) -> void:
	_settle_progress = progress
	scale = Vector2.ONE * lerpf(1.0, _rest_scale, progress)
	rotation_degrees = lerpf(TILT_DEGREES, REST_TILT_DEGREES, progress)


func dismiss() -> void:
	if not visible:
		return

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, DISMISS_SEC)
	_tween.tween_callback(_finish)


func cancel() -> void:
	visible = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func is_playing() -> bool:
	return _tween != null and _tween.is_valid()


func _finish() -> void:
	hide()
	finished.emit()

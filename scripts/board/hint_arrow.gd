class_name HintArrow

extends Node2D


const COLOR = Color("1f4e79")
const WIDTHS: Array[float] = [12.0, 9.0, 7.0]
const ALPHAS: Array[float] = [0.9, 0.65, 0.45]
const RIM_ALPHA = 0.7
const RIM_WIDTH = 2.0
const START_GAP = 20.0
const TIP_GAP = 12.0
const HEAD_LENGTH_RATIO = 2.4
const HEAD_HALF_WIDTH_RATIO = 1.6
const GROW_SEC = 0.18


var rank: int = 1
var key: Variant = null
var progress: float = 1.0:
	set(value):
		progress = value
		queue_redraw()
var source := Callable()
var _from := Vector2.ZERO
var _to := Vector2.ZERO


func _init() -> void:
	process_priority = 1


func _ready() -> void:
	set_process(source.is_valid())


func _process(_delta: float) -> void:
	var from: Vector2 = source.call()
	if from != _from:
		_from = from
		queue_redraw()


func setup(from: Vector2, to: Vector2, arrow_rank: int, from_source: Callable = Callable()) -> void:
	var new_rank := clampi(arrow_rank, 1, WIDTHS.size())
	var is_changed := from != _from or to != _to or new_rank != rank
	_from = from
	_to = to
	rank = new_rank
	source = from_source
	set_process(source.is_valid())
	if is_changed:
		queue_redraw()


func grow() -> void:
	progress = 0.0
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(self, "progress", 1.0, GROW_SEC)


static func has_room(from: Vector2, to: Vector2, width: float) -> bool:
	return from.distance_to(to) > START_GAP + TIP_GAP + width * HEAD_LENGTH_RATIO


static func reveal_mask(from: Vector2, to: Vector2, ratio: float) -> PackedVector2Array:
	var direction := (to - from).normalized()
	var reach := WIDTHS[0] * HEAD_HALF_WIDTH_RATIO + RIM_WIDTH * 2.0
	var side := direction.orthogonal() * reach
	var cut := from + direction * lerpf(START_GAP - RIM_WIDTH, from.distance_to(to) - TIP_GAP + RIM_WIDTH, ratio)
	return PackedVector2Array([from + side, cut + side, cut - side, from - side])


static func body_points(from: Vector2, to: Vector2, width: float) -> PackedVector2Array:
	var direction := (to - from).normalized()
	var side := direction.orthogonal()
	var start := from + direction * START_GAP
	var tip := to - direction * TIP_GAP
	var neck := tip - direction * width * HEAD_LENGTH_RATIO
	var shaft_half := side * width / 2.0
	var head_half := side * width * HEAD_HALF_WIDTH_RATIO
	return PackedVector2Array([
		start + shaft_half, neck + shaft_half, neck + head_half, tip,
		neck - head_half, neck - shaft_half, start - shaft_half,
	])


func _draw() -> void:
	var width := WIDTHS[rank - 1]
	if not has_room(_from, _to, width):
		return

	var alpha := ALPHAS[rank - 1]
	var body := body_points(_from, _to, width)
	var rims := Geometry2D.offset_polygon(body, RIM_WIDTH / 2.0, Geometry2D.JOIN_ROUND)
	if rims.is_empty():
		return

	var rim: PackedVector2Array = rims[0]
	rim.append(rim[0])
	var rim_color := Color(WaTheme.WASHI, RIM_ALPHA * alpha)
	var body_color := Color(COLOR, alpha)
	if progress >= 1.0:
		draw_polyline(rim, rim_color, RIM_WIDTH)
		draw_colored_polygon(body, body_color)
		return

	var mask := reveal_mask(_from, _to, progress)
	for line in Geometry2D.intersect_polyline_with_polygon(rim, mask):
		draw_polyline(line, rim_color, RIM_WIDTH)
	for part in Geometry2D.intersect_polygons(body, mask):
		draw_colored_polygon(part, body_color)

class_name HintArrow

extends Node2D


const WIDTHS: Array[float] = [11.0, 9.0, 7.5]
const ALPHAS: Array[float] = [1.0, 0.76, 0.55]
const TAIL_ALPHA = 0.62
const RIM_ALPHA = 0.94
const RIM_WIDTH = 2.0
const RIM_OFFSET = 0.6
const DIAMOND_RADIUS = 4.5
const START_GAP = 20.0
const TIP_GAP = 12.0
const HEAD_LENGTH_RATIO = 2.4
const HEAD_HALF_WIDTH_RATIO = 1.6
const GROW_SEC = 0.18
const PULSE_SEC = 3.6
const PULSE_TINT = Color(1.28, 1.23, 1.3)


var rank: int = 1
var key: Variant = null
var progress: float = 1.0:
	set(value):
		progress = value
		queue_redraw()
var source := Callable()
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _pulse: Tween


func _init() -> void:
	process_priority = 1


func _ready() -> void:
	set_process(source.is_valid())
	_update_pulse()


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
		_update_pulse()
		queue_redraw()


func _update_pulse() -> void:
	if rank != 1:
		if _pulse != null:
			_pulse.kill()
			_pulse = null
			self_modulate = Color.WHITE
		return
	if _pulse != null or not is_node_ready():
		return

	_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse.tween_property(self, "self_modulate", PULSE_TINT, PULSE_SEC / 2.0)
	_pulse.tween_property(self, "self_modulate", Color.WHITE, PULSE_SEC / 2.0)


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
	# Let the center lead so the swept-back wings never appear detached from the shaft.
	var back := from - direction * reach
	var shoulder := cut - direction * reach
	return PackedVector2Array([back + side, shoulder + side, cut, shoulder - side, back - side])


static func body_points(from: Vector2, to: Vector2, width: float) -> PackedVector2Array:
	var direction := (to - from).normalized()
	var side := direction.orthogonal()
	var start := from + direction * START_GAP
	var tip := to - direction * TIP_GAP
	var wings := tip - direction * width * HEAD_LENGTH_RATIO
	var neck := wings.lerp(tip, 0.3)
	var shaft_half := side * width / 2.0
	var tail_half := shaft_half * 0.5
	var head_half := side * width * HEAD_HALF_WIDTH_RATIO
	return PackedVector2Array([
		start + tail_half, neck + shaft_half, wings + head_half, tip,
		wings - head_half, neck - shaft_half, start - tail_half,
	])


func _draw() -> void:
	var width := WIDTHS[rank - 1]
	if not has_room(_from, _to, width):
		return

	var body := body_points(_from, _to, width)
	var rims := Geometry2D.offset_polygon(body, RIM_OFFSET, Geometry2D.JOIN_ROUND)
	if rims.is_empty():
		return

	var rim: PackedVector2Array = rims[0]
	rim.append(rim[0])
	var parts: Array[PackedVector2Array] = [body]
	var lines: Array[PackedVector2Array] = [rim]
	if progress < 1.0:
		var mask := reveal_mask(_from, _to, progress)
		parts = Geometry2D.intersect_polygons(body, mask)
		lines = Geometry2D.intersect_polyline_with_polygon(rim, mask)

	var direction := _from.direction_to(_to)
	var start := _from + direction * START_GAP
	var tip := _to - direction * TIP_GAP
	for part in parts:
		draw_polygon(part, _body_colors(part, start, tip))

	var rim_color := Color(WaTheme.GOLD.lerp(WaTheme.WASHI, 0.5), RIM_ALPHA * ALPHAS[rank - 1])
	for line in lines:
		draw_polyline(line, rim_color, RIM_WIDTH, true)

	if rank == 1:
		var inset := width * HEAD_LENGTH_RATIO * 0.5
		var remaining := start.distance_to(tip) * (1.0 - progress)
		var radius := DIAMOND_RADIUS * (1.0 - remaining / inset)
		# Subpixel diamonds can collapse to a single point during triangulation.
		if radius >= 0.5:
			WaTheme.diamond(self, tip - direction * inset, radius, WaTheme.GOLD)


func _body_colors(points: PackedVector2Array, start: Vector2, tip: Vector2) -> PackedColorArray:
	var ink := WaTheme.SHU if rank == 1 else WaTheme.SUMI
	var alpha := ALPHAS[rank - 1]
	var axis := tip - start
	var colors := PackedColorArray()
	for point in points:
		var ratio := (point - start).dot(axis) / axis.length_squared()
		colors.append(Color(ink, alpha * lerpf(TAIL_ALPHA, 1.0, ratio)))
	return colors

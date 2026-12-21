class_name PieceStand

extends Node2D


@export var is_gote: bool = false


const DISPLAY_ORDER: Array[PieceState.Type] = [
	PieceState.Type.PAWN,
	PieceState.Type.LANCE,
	PieceState.Type.KNIGHT,
	PieceState.Type.SILVER,
	PieceState.Type.GOLD,
	PieceState.Type.BISHOP,
	PieceState.Type.ROOK,
]
const DESK_SIZE = Vector2(318, 178)
const WIDE_SIZE = Vector2(672, 94)
const DESK_SLOT = Vector2(73, 76)
const WIDE_SLOT = Vector2(92, 76)
const INLAY: Texture2D = preload("res://assets/images/yubae/inlay.svg")
const EDGE_REGION = Rect2(374, 534, 742, 14)
const COUNT_SIZE = Vector2(32, 32)


var is_horizontal: bool = false
var is_board_flipped: bool = false:
	set(value):
		if value != is_board_flipped:
			is_board_flipped = value
			queue_redraw()
var _empty := true
var _labels: Dictionary[PieceState.Type, Label] = {}
var _layout_tweens: Array[Tween] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var size := get_stand_size()
	var depth := 9.0 if is_horizontal else 15.0
	var lip := depth * 0.5 if is_far_side() else depth
	var surface := Rect2(Vector2.ZERO, size)
	var foot := surface.grow_side(SIDE_BOTTOM, lip)
	var edge := Rect2(2, size.y - 2, size.x - 4, lip)
	var inner := surface.grow(-2.0)
	draw_style_box(WaTheme.shadowed_box(Color("130601"), Color("080101ce"), 19, Vector2(-10, 13)), foot.grow(-1))
	draw_style_box(WaTheme.flat(Color("311407"), Color("491e0c"), 4), foot)
	draw_texture_rect_region(Background.TABLE, edge, EDGE_REGION, Color("b8836b"))
	draw_style_box(WaTheme.flat(Color("8b4e24"), Color("54290e"), 4), surface)
	draw_texture_rect_region(Background.TABLE, inner, _wood_region(), Color("d3dce5"))
	WaTheme.draw_wood_light(self, inner, PackedColorArray([
		Color("73291116"), Color("ffbb6835"), Color("91452512"), Color("13070026"),
	]))
	draw_line(Vector2(3, 1), Vector2(size.x - 3, 1), Color("fdb55b90"), 2.0, true)
	draw_line(Vector2(size.x - 1, 2), Vector2(size.x - 1, size.y - 2), Color("ffbd69a1"), 1.5, true)
	draw_line(Vector2(2, size.y - 1), Vector2(size.x - 2, size.y - 1), Color("b05d2980"), 1.5, true)
	draw_rect(surface.grow(-6.5), Color("260d06b0"), false, 1.0, true)
	draw_rect(surface.grow(-7.5), Color("ffbf6d41"), false, 1.0, true)
	if _empty:
		_draw_inlay(size * 0.5, 45.0 if is_horizontal else 66.0)


func _wood_region() -> Rect2:
	# Keep clear of the maple shadows in the table texture.
	if is_horizontal:
		return Rect2(258, 324 if is_far_side() else 505, 932, 131)
	return Rect2(380, 275 if is_far_side() else 380, 742, 286)


func _draw_inlay(center: Vector2, width: float) -> void:
	var size := INLAY.get_size() * width / INLAY.get_width()
	var target := Rect2(center - size * 0.5, size)
	draw_texture_rect(INLAY, Rect2(target.position + Vector2(0, 1.4), size), false, Color("16070280"))
	draw_texture_rect(INLAY, target, false, Color("ffcd7f75"))


func is_far_side() -> bool:
	return is_gote != is_board_flipped


func get_stand_size() -> Vector2:
	return WIDE_SIZE if is_horizontal else DESK_SIZE


func set_horizontal(value: bool) -> void:
	if is_horizontal == value:
		return

	is_horizontal = value
	queue_redraw()
	update_layout(true)


func add_piece(piece: Piece, immediate: bool = false) -> void:
	piece.move_to_parent(self)

	move_child(piece, 0)

	if immediate:
		piece.stop_motion()
	else:
		piece.refresh_display(false)
		piece.is_in_flight = true
		piece.lift_to(1.0)
		piece.turn_to_facing()

	update_layout(immediate)


func hide_count_labels() -> void:
	_empty = true
	queue_redraw()
	for label in _labels.values():
		label.visible = false


func piece_at(local_pos: Vector2) -> PieceState:
	var cell_size := WIDE_SLOT if is_horizontal else DESK_SLOT
	var hit: PieceState
	for child in get_children():
		if not child is Piece or child.is_queued_for_deletion() or not child.visible or child.follows_mouse or child.is_in_flight:
			continue
		# A badge may overhang the next slot but still belongs to this stack.
		var label: Label = _labels.get(child.state.piece_type)
		if label and label.visible and label.get_rect().has_point(local_pos):
			return child.state
		if Rect2(child.position - cell_size / 2, cell_size).has_point(local_pos):
			hit = child.state
	return hit


func update_layout(immediate: bool = false) -> void:
	for tween in _layout_tweens:
		tween.kill()
	_layout_tweens.clear()

	var groups: Dictionary[PieceState.Type, Array] = {}
	for piece_type in DISPLAY_ORDER:
		groups[piece_type] = []

	for child in get_children():
		if child is Piece and not child.is_queued_for_deletion() and not child.follows_mouse:
			groups[child.state.piece_type].append(child)

	for label in _labels.values():
		label.visible = false

	var stack_index := 0
	for piece_type in DISPLAY_ORDER:
		var pieces: Array = groups[piece_type]
		if pieces.is_empty():
			continue

		var target_pos := _slot_center(stack_index)
		stack_index += 1

		var representative: Piece = pieces[0]
		representative.visible = true
		var in_transit := 0

		if immediate:
			representative.position = target_pos
			if representative.is_in_flight:
				representative.stop_motion()

			for i in range(1, pieces.size()):
				pieces[i].visible = false
				pieces[i].position = target_pos
				if pieces[i].is_in_flight:
					pieces[i].stop_motion()
		else:
			var distance := representative.position.distance_to(target_pos)
			var is_capturing := distance > GameConfig.GRID_SIZE
			if is_capturing and representative.is_in_flight:
				in_transit = 1

			var tween := create_tween()
			_layout_tweens.append(tween)
			tween.tween_property(representative, "position", target_pos, GameConfig.PIECE_MOVE_TIME_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			if representative.is_in_flight:
				if is_capturing:
					tween.tween_callback(representative.finish_flight)
				else:
					representative.finish_flight()

			if is_capturing:
				tween.tween_callback(update_layout)

			for i in range(1, pieces.size()):
				if pieces[i].is_in_flight:
					pieces[i].stop_motion()
					pieces[i].visible = false
					pieces[i].position = target_pos
				elif not is_capturing:
					pieces[i].visible = false
					pieces[i].position = target_pos

		var count := pieces.size() - in_transit
		if count > 1:
			var label := _get_label(piece_type)
			label.text = str(count)
			label.visible = true

			var offset := Vector2(28, 21) if is_horizontal else Vector2(24, 22)
			label.position = target_pos + (-offset if is_far_side() else offset) - COUNT_SIZE / 2

	_empty = stack_index == 0
	queue_redraw()


func _slot_center(stack_index: int) -> Vector2:
	var slot := WIDE_SLOT if is_horizontal else DESK_SLOT
	var cells := Vector2(7, 1) if is_horizontal else Vector2(4, 2)
	var index := Vector2(stack_index % int(cells.x), floorf(stack_index / cells.x))
	var center := (get_stand_size() - cells * slot) / 2 + (index + Vector2.ONE / 2) * slot
	return center if is_far_side() else get_stand_size() - center


func _get_label(piece_type: PieceState.Type) -> Label:
	if _labels.has(piece_type):
		return _labels[piece_type]

	var label := Label.new()
	label.size = COUNT_SIZE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", WaTheme.WASHI)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_font_override("font", WaTheme.STRONG_FONT)
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color("211813")
	badge.set_corner_radius_all(16)
	badge.set_border_width_all(1)
	badge.border_color = Color("dfbc79")
	badge.set_content_margin_all(0)
	label.add_theme_stylebox_override("normal", badge)
	label.z_index = 5
	add_child(label)
	_labels[piece_type] = label
	return label

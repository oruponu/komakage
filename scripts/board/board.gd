class_name Board

extends Node2D


@export var piece_scene: PackedScene


const SURFACE_TEXTURE: Texture2D = preload("res://assets/images/yubae/kaya.webp")
const STAR_POINTS: Array[Vector2] = [Vector2(210, 210), Vector2(420, 210), Vector2(210, 420), Vector2(420, 420)]
const TEXT_COLOR = Color("422008")
const LINE_COLOR = Color("492612d6")
const LINE_WIDTH = 1.2
const STAR_COLOR = Color("422008")
const STAR_RADIUS = 3.7
const GUIDE_DOT_COLOR = Color("55301eaa")
const GUIDE_DOT_RADIUS = 8.0
const GUIDE_DOT_RIM_COLOR = Color(WaTheme.WASHI, 0.7)
const GUIDE_DOT_RIM_WIDTH = 1.5
const CAPTURE_CORNER_COLOR = Color("b32414")
const CAPTURE_CORNER_LENGTH = 13.0
const CAPTURE_CORNER_WIDTH = 3.0
const CAPTURE_CORNER_INSET = 2.0
const HOVER_FRAME_COLOR = Color("733314")
const HOVER_FRAME_WIDTH = 2.0
const NO_HOVER = Vector2i(-1, -1)
const LAST_MOVE_COLOR = Color("b2231166")
const LAST_MOVE_FADE_SEC = 0.2
const ORIGIN_FADE_IN_SEC = 0.2
const ORIGIN_HOLD_SEC = 0.5
const ORIGIN_FADE_OUT_SEC = 0.3
const SELECTION_WIDTH = 4.0
const SELECTION_RIM_WIDTH = 1.5
const CHECK_FILL_COLOR = Color("bf1f15b5")
const MARGIN = 27.0
const GRID_WIDTH = GameConfig.GRID_SIZE * GameConfig.BOARD_COLS


var is_flipped: bool = false
var hover_coord: Vector2i = NO_HOVER

var _active_guides: Array[Vector2i] = []
var _capture_guides: Array[Vector2i] = []
var _guide_layer: Node2D = null
var _last_move_rect: ColorRect = null
var _last_move_tween: Tween = null
var _origin_rect: ColorRect = null
var _origin_tween: Tween = null
var _hint_arrows: Array[HintArrow] = []
var _selection_rect: Node2D = null
var _check_fill: ColorRect = null
var _check_seal: CheckSeal = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func fit(top_left: Vector2, cell_width: float) -> void:
	position = top_left + Vector2.ONE * MARGIN
	scale = Vector2.ONE * cell_width / GameConfig.GRID_SIZE
	queue_redraw()


func set_seal_center(seal_center: Vector2, portrait: bool = false) -> void:
	var seal := _seal()
	seal.position = to_local(seal_center)
	seal.set_portrait(portrait)


func surface_rect() -> Rect2:
	return Rect2(position - Vector2.ONE * MARGIN, Vector2.ONE * (GRID_WIDTH * scale.x + MARGIN * 2))


func set_flipped(flipped: bool) -> void:
	is_flipped = flipped
	queue_redraw()


func cell_to_position(col: int, row: int) -> Vector2:
	return _cell_top_left(col, row) + Vector2.ONE * GameConfig.GRID_SIZE / 2.0


func position_to_cell(local_pos: Vector2) -> Vector2i:
	var display := Vector2i(floori(local_pos.x / GameConfig.GRID_SIZE), floori(local_pos.y / GameConfig.GRID_SIZE))
	return _flip_coord(display)


func col_label(display_col: int) -> String:
	return GameConfig.COL_LABELS[GameConfig.BOARD_COLS - 1 - display_col if is_flipped else display_col]


func row_label(display_row: int) -> String:
	return GameConfig.ROW_LABELS[GameConfig.BOARD_ROWS - 1 - display_row if is_flipped else display_row]


func _flip_coord(coord: Vector2i) -> Vector2i:
	if not is_flipped:
		return coord
	return Vector2i(GameConfig.BOARD_COLS - 1 - coord.x, GameConfig.BOARD_ROWS - 1 - coord.y)


func _cell_top_left(col: int, row: int) -> Vector2:
	return Vector2(_flip_coord(Vector2i(col, row)) * GameConfig.GRID_SIZE)


func _draw() -> void:
	var board_width := GameConfig.GRID_SIZE * GameConfig.BOARD_COLS
	var board_height := GameConfig.GRID_SIZE * GameConfig.BOARD_ROWS
	var rim := MARGIN / scale.x
	var surface := Rect2(0, 0, board_width, board_height).grow(rim)
	var face := surface.grow_side(SIDE_BOTTOM, 12.0 if scale.x == 1.0 else 16.0)
	draw_style_box(WaTheme.shadowed_box(Color("4c250f"), Color("0d0200c4"), 35, Vector2(-21, 24)), face)
	draw_texture_rect(SURFACE_TEXTURE, face, false)
	WaTheme.draw_wood_light(self, face, PackedColorArray([
		Color("dc581513"), Color("ffd16836"), Color("f8791719"), Color("83290538"),
	]))

	for col in range(GameConfig.BOARD_COLS + 1):
		var start_pos := Vector2(col * GameConfig.GRID_SIZE, 0)
		var end_pos := Vector2(col * GameConfig.GRID_SIZE, board_height)
		draw_line(start_pos, end_pos, LINE_COLOR, LINE_WIDTH, true)

	for row in range(GameConfig.BOARD_ROWS + 1):
		var start_pos := Vector2(0, row * GameConfig.GRID_SIZE)
		var end_pos := Vector2(board_width, row * GameConfig.GRID_SIZE)
		draw_line(start_pos, end_pos, LINE_COLOR, LINE_WIDTH, true)

	draw_rect(Rect2(0, 0, board_width, board_height), LINE_COLOR, false, 1.5, true)

	for point in STAR_POINTS:
		draw_circle(point, STAR_RADIUS, STAR_COLOR, true, -1.0, true)

	_draw_coordinates()


func _draw_coordinates() -> void:
	var font := WaTheme.STRONG_FONT
	var font_size := 17
	var rim := MARGIN / scale.x
	var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5

	for col in range(GameConfig.BOARD_COLS):
		var text := col_label(col)
		var pos_x := col * GameConfig.GRID_SIZE
		var pos := Vector2(pos_x, baseline - rim * 0.5)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, GameConfig.GRID_SIZE, font_size, TEXT_COLOR)

	for row in range(GameConfig.BOARD_ROWS):
		var text := row_label(row)
		var pos_x := GRID_WIDTH
		var cell_center_y := row * GameConfig.GRID_SIZE + (GameConfig.GRID_SIZE / 2.0) + baseline
		var pos := Vector2(pos_x, cell_center_y)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, rim, font_size, TEXT_COLOR)


func clear_overlays() -> void:
	clear_guides()
	clear_selection()
	clear_last_move_highlight()
	clear_hint_arrows()
	clear_check_highlight()


func show_guides(destinations: Array[Vector2i], captures: Array[Vector2i]) -> void:
	if _guide_layer == null:
		_guide_layer = Node2D.new()
		_guide_layer.z_index = 7
		_guide_layer.draw.connect(_draw_guides)
		add_child(_guide_layer)

	_active_guides = destinations.duplicate()
	_capture_guides = captures.duplicate()
	_guide_layer.queue_redraw()


func clear_guides() -> void:
	_active_guides.clear()
	_capture_guides.clear()
	hover_coord = NO_HOVER
	if _guide_layer != null:
		_guide_layer.queue_redraw()


func _draw_guides() -> void:
	var half := Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE) / 2.0
	for coord in _active_guides:
		var center := cell_to_position(coord.x, coord.y)
		if coord in _capture_guides:
			_draw_capture_corners(_guide_layer, center, half)
		else:
			_guide_layer.draw_circle(center, GUIDE_DOT_RADIUS, GUIDE_DOT_COLOR)
			_guide_layer.draw_arc(center, GUIDE_DOT_RADIUS + GUIDE_DOT_RIM_WIDTH / 2.0, 0.0, TAU, 32, GUIDE_DOT_RIM_COLOR, GUIDE_DOT_RIM_WIDTH, true)

	if hover_coord in _active_guides:
		var cell := Rect2(_cell_top_left(hover_coord.x, hover_coord.y), Vector2.ONE * GameConfig.GRID_SIZE)
		for rect in frame_rects(cell, HOVER_FRAME_WIDTH):
			_guide_layer.draw_rect(rect, HOVER_FRAME_COLOR)


func show_hover(coord: Vector2i) -> void:
	if hover_coord == coord:
		return
	hover_coord = coord
	if _guide_layer != null:
		_guide_layer.queue_redraw()


func clear_hover() -> void:
	show_hover(NO_HOVER)


func _draw_capture_corners(layer: CanvasItem, center: Vector2, half: Vector2) -> void:
	var near := CAPTURE_CORNER_INSET
	var far := CAPTURE_CORNER_INSET + CAPTURE_CORNER_LENGTH
	var inner := CAPTURE_CORNER_INSET + CAPTURE_CORNER_WIDTH
	var corner := PackedVector2Array([
		Vector2(near, near), Vector2(far, near), Vector2(far, inner),
		Vector2(inner, inner), Vector2(inner, far), Vector2(near, far),
	])
	for flip: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var points := PackedVector2Array()
		for point in corner:
			points.append(center + (point - half) * flip)
		layer.draw_colored_polygon(points, CAPTURE_CORNER_COLOR)


func show_selection(coord: Vector2i) -> void:
	if _selection_rect == null:
		_selection_rect = Node2D.new()
		_selection_rect.z_index = 12
		_selection_rect.draw.connect(_draw_selection)
		add_child(_selection_rect)

	_selection_rect.position = _cell_top_left(coord.x, coord.y)
	_selection_rect.visible = true


func _draw_selection() -> void:
	var cell := Rect2(0, 0, GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
	for rect in frame_rects(cell, SELECTION_WIDTH):
		_selection_rect.draw_rect(rect, HOVER_FRAME_COLOR)
	for rect in frame_rects(cell.grow(-SELECTION_WIDTH), SELECTION_RIM_WIDTH):
		_selection_rect.draw_rect(rect, WaTheme.WASHI)


static func frame_rects(rect: Rect2, width: float) -> Array[Rect2]:
	var side_height := rect.size.y - width * 2
	var rects: Array[Rect2] = [
		Rect2(rect.position.x, rect.position.y, rect.size.x, width),
		Rect2(rect.position.x, rect.end.y - width, rect.size.x, width),
		Rect2(rect.position.x, rect.position.y + width, width, side_height),
		Rect2(rect.end.x - width, rect.position.y + width, width, side_height),
	]
	return rects


func clear_selection() -> void:
	if _selection_rect != null:
		_selection_rect.visible = false


func update_last_move_highlight(col: int, row: int) -> void:
	clear_move_origin()
	if _last_move_rect == null:
		_last_move_rect = ColorRect.new()
		_last_move_rect.size = Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
		_last_move_rect.color = LAST_MOVE_COLOR
		_last_move_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_last_move_rect)
		move_child(_last_move_rect, 0)

	_last_move_rect.position = _cell_top_left(col, row)

	if _last_move_tween:
		_last_move_tween.kill()

	_last_move_rect.modulate.a = 0.0

	_last_move_tween = create_tween()
	_last_move_tween.tween_property(_last_move_rect, "modulate:a", 1.0, LAST_MOVE_FADE_SEC)


func clear_last_move_highlight() -> void:
	clear_move_origin()
	if _last_move_tween != null:
		_last_move_tween.kill()
		_last_move_tween = null

	if _last_move_rect != null:
		_last_move_rect.queue_free()
		_last_move_rect = null


func flash_move_origin(col: int, row: int) -> void:
	clear_move_origin()
	_origin_rect = ColorRect.new()
	_origin_rect.size = Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
	_origin_rect.color = LAST_MOVE_COLOR
	_origin_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_origin_rect.position = _cell_top_left(col, row)
	_origin_rect.modulate.a = 0.0
	add_child(_origin_rect)
	move_child(_origin_rect, 0)

	_origin_tween = create_tween()
	_origin_tween.tween_property(_origin_rect, "modulate:a", 1.0, ORIGIN_FADE_IN_SEC)
	_origin_tween.tween_interval(ORIGIN_HOLD_SEC)
	_origin_tween.tween_property(_origin_rect, "modulate:a", 0.0, ORIGIN_FADE_OUT_SEC)
	_origin_tween.tween_callback(clear_move_origin)


func clear_move_origin() -> void:
	if _origin_tween != null:
		_origin_tween.kill()
		_origin_tween = null

	if _origin_rect != null:
		_origin_rect.queue_free()
		_origin_rect = null


func show_check_highlight(col: int, row: int) -> void:
	if _check_fill == null:
		_check_fill = ColorRect.new()
		_check_fill.size = Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
		_check_fill.color = CHECK_FILL_COLOR
		_check_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var half := _check_fill.size / 2.0
		_check_fill.draw.connect(_draw_capture_corners.bind(_check_fill, half, half))
		add_child(_check_fill)
		move_child(_check_fill, 0)
		if _last_move_rect != null:
			move_child(_last_move_rect, 0)

	_check_fill.position = _cell_top_left(col, row)


func clear_check_highlight() -> void:
	if _check_fill != null:
		_check_fill.queue_free()
		_check_fill = null


func play_check_seal() -> void:
	_seal().play()


func show_resting_check_seal() -> void:
	_seal().show_resting_check()


func play_checkmate_seal() -> void:
	var seal := _seal()
	seal.play_checkmate()
	await seal.finished


func dismiss_check_seal() -> void:
	if is_check_seal_visible():
		_check_seal.dismiss()
		await _check_seal.hidden


func cancel_check_seal() -> void:
	if _check_seal != null:
		_check_seal.cancel()


func is_check_seal_visible() -> bool:
	return _check_seal != null and _check_seal.visible


func is_check_seal_playing() -> bool:
	return _check_seal != null and _check_seal.is_playing()


func _seal() -> CheckSeal:
	if _check_seal == null:
		_check_seal = CheckSeal.new()
		_check_seal.position = Vector2(GRID_WIDTH / 2.0, -70.0)
		_check_seal.z_index = 15
		add_child(_check_seal)
	return _check_seal


func show_hint_arrows(entries: Array[Dictionary]) -> void:
	var unused := _hint_arrows.duplicate()
	_hint_arrows.clear()

	var ordered := entries.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank > b.rank)
	for entry in ordered:
		var key: Variant = entry.get("key")
		var arrow := _take_hint_arrow(unused, key)
		var is_new := arrow == null
		if is_new:
			arrow = HintArrow.new()
			arrow.z_index = 6
			arrow.key = key
			add_child(arrow)
		arrow.setup(entry.from, entry.to, entry.rank, entry.get("source", Callable()))
		if is_new:
			arrow.grow()
		move_child(arrow, -1)
		_hint_arrows.append(arrow)

	_free_hint_arrows(unused)


func _take_hint_arrow(arrows: Array[HintArrow], key: Variant) -> HintArrow:
	if key == null:
		return null

	for i in arrows.size():
		if arrows[i].key == key:
			return arrows.pop_at(i)
	return null


func clear_hint_arrows() -> void:
	_free_hint_arrows(_hint_arrows)
	_hint_arrows.clear()


func _free_hint_arrows(arrows: Array[HintArrow]) -> void:
	for arrow in arrows:
		arrow.set_process(false)
		arrow.queue_free()

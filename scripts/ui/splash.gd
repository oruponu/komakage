class_name Splash

extends Control


const PIECES := 9
const STEP_SEC := 0.06
const HOP_SEC := 0.16
const FILL_SEC := STEP_SEC * (PIECES - 1) + HOP_SEC
const LIFT := 5.0 / 32.0
const FADE_SEC := 0.25
const WIDE := Vector2(1600, 900)
const TALL := Vector2(720, 1280)
const SHADE := Color("120603")
const MAX_ASPECT := Vector2(2.08, 3.0)


var _landscape: Texture2D
var _portrait: Texture2D
var _shade: GradientTexture1D
var _title_shade: GradientTexture2D
var _logo: Texture2D
var _progress: Texture2D
var _elapsed := 0.0


func prepare() -> void:
	# Loaded only on native platforms. The Web export ships these outside the PCK.
	_landscape = load("res://assets/splash/landscape.webp")
	_portrait = load("res://assets/splash/portrait.webp")
	_logo = load("res://assets/splash/logo.png")
	_progress = load("res://assets/splash/progress.png")
	_shade = GradientTexture1D.new()
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0, 0.3, 0.54])
	_shade.gradient.colors = PackedColorArray([SHADE, Color(SHADE, 0.62), Color(SHADE, 0)])
	_title_shade = GradientTexture2D.new()
	_title_shade.width = 256
	_title_shade.height = 128
	_title_shade.fill = GradientTexture2D.FILL_RADIAL
	_title_shade.fill_from = Vector2(0.5, 0.5)
	_title_shade.fill_to = Vector2(1.0, 0.5)
	_title_shade.gradient = Gradient.new()
	_title_shade.gradient.offsets = PackedFloat32Array([0.0, 0.48, 0.62, 0.82, 1.0])
	_title_shade.gradient.colors = PackedColorArray([
		Color(SHADE, 0.88), Color(SHADE, 0.88), Color(SHADE, 0.74),
		Color(SHADE, 0.23), Color(SHADE, 0.0)
	])
	resized.connect(queue_redraw)
	queue_redraw()


func finish() -> void:
	# Skip the long frames around the scene change, which would jump over the first pieces.
	for i in 2:
		await get_tree().process_frame

	var tween := create_tween()
	tween.tween_method(_set_elapsed, 0.0, FILL_SEC, FILL_SEC)
	tween.tween_callback(set_mouse_filter.bind(Control.MOUSE_FILTER_IGNORE))
	tween.tween_property(self, "modulate:a", 0.0, FADE_SEC).set_trans(Tween.TRANS_SINE)
	await tween.finished


func _set_elapsed(value: float) -> void:
	_elapsed = value
	queue_redraw()


func show_error() -> void:
	_progress = null
	queue_redraw()
	var label := Label.new()
	label.text = "対局を開始できませんでした。"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)


func _draw() -> void:
	if _logo == null:
		return
	var tall := size.y > size.x
	var base := TALL if tall else WIDE
	_draw_board(tall, base)

	var scale_factor := minf(size.x / base.x, size.y / base.y)
	var anchor := Vector2(0.5, 0.22) if tall else Vector2(0.25, 0.5)
	draw_set_transform((size - base * scale_factor) * anchor, 0.0, Vector2.ONE * scale_factor)
	if not tall:
		# Soften the grid where it runs behind the lettering and seal.
		draw_texture_rect(_title_shade, Rect2(-88, 198, 952, 504), false)
	var title := Rect2(48, 35, 635.25, 366.3) if tall else Rect2(45, 144, 739.2, 426.24)
	draw_texture_rect(_logo, title, false)
	if _progress != null:
		var meter := Rect2(187.2, 426.8, 345.6, 86.4) if tall else Rect2(264, 621, 288, 72)
		_draw_progress(meter)


func _draw_board(tall: bool, base: Vector2) -> void:
	# Match web/shell.html. Cap the aspect ratio to keep the king and its shadow in view.
	var area := size.min(Vector2(size.y, size.x) * MAX_ASPECT)
	var origin := size - area
	if area != size:
		draw_rect(Rect2(Vector2.ZERO, size), SHADE)
	var board := base * maxf(area.x / base.x, area.y / base.y)
	var focus := Vector2(0.55, 0.86) if tall else Vector2(0.74, 0.85)
	var offset := (area - board) * focus
	if tall:
		# The tip is one board width below the top. Keep it clear of the progress text.
		offset.y = clampf(0.45 * area.y - area.x, offset.y, 0.0)
	var rect := Rect2(origin + offset, board)
	draw_texture_rect(_portrait if tall else _landscape, rect, false)
	draw_texture_rect(_shade, Rect2(origin, area), false, Color.WHITE, tall)


func _draw_progress(meter: Rect2) -> void:
	# Each row has nine square cells above the same stationary caption.
	var row := _progress.get_size() * Vector2(1.0, 0.5)
	var cell := row.x / PIECES
	var width := meter.size.x / PIECES
	draw_texture_rect_region(_progress,
		Rect2(meter.position + Vector2.DOWN * width, meter.size - Vector2.DOWN * width),
		Rect2(Vector2.DOWN * cell, row - Vector2.DOWN * cell))

	for i in PIECES:
		var phase := clampf((_elapsed - i * STEP_SEC) / HOP_SEC, 0.0, 1.0)
		var lift := smoothstep(0.0, 1.0, 1.0 - absf(2.0 * phase - 1.0))
		var pos := meter.position + Vector2(i, -LIFT * lift) * width
		var source := Vector2(i * cell, row.y if phase >= 0.3 else 0.0)
		draw_texture_rect_region(_progress, Rect2(pos, Vector2.ONE * width),
			Rect2(source, Vector2.ONE * cell))

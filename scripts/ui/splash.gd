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


var _landscape: Texture2D
var _portrait: Texture2D
var _logo: Texture2D
var _progress: Texture2D
var _elapsed := 0.0


func prepare() -> void:
	# Loaded only on native platforms. The Web export ships these outside the PCK.
	_landscape = load("res://assets/splash/landscape.webp")
	_portrait = load("res://assets/splash/portrait.webp")
	_logo = load("res://assets/splash/logo.png")
	_progress = load("res://assets/splash/progress.png")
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
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var tall := size.y > size.x
	var base := TALL if tall else WIDE
	var scale_factor := minf(size.x / base.x, size.y / base.y)
	draw_set_transform((size - base * scale_factor) * 0.5, 0.0, Vector2.ONE * scale_factor)
	draw_texture_rect(_portrait if tall else _landscape, Rect2(Vector2.ZERO, base), false)
	var title := Rect2(48, 35, 635.25, 366.3) if tall else Rect2(45, 181, 739.2, 426.24)
	draw_texture_rect(_logo, title, false)
	if _progress != null:
		var meter := Rect2(187.2, 426.8, 345.6, 86.4) if tall else Rect2(264, 647, 288, 72)
		_draw_progress(meter)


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

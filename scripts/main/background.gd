class_name Background

extends CanvasLayer


const TABLE: Texture2D = preload("res://assets/images/yubae/table.webp")
const PHONE_TABLE: Texture2D = preload("res://assets/images/yubae/phone-table.webp")
const LANDSCAPE_ZOOM = 1.235
const LANDSCAPE_FOCUS = Vector2(0.44, 0.70)


var _wood := TextureRect.new()
var _shade := TextureRect.new()
var _landscape := _gradient([0.0, 0.5, 1.0], ["0a0503c5", "100703a1", "0b0604d2"])
var _portrait := _gradient(
	[0.0, 0.04, 0.12, 0.21, 0.52, 0.80, 0.9, 1.0],
	["110703b3", "110703cb", "110703d5", "14080386", "19090352", "13090483", "1007038c", "0c0402bb"]
)


static func _gradient(offsets: Array[float], colors: Array[String]) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	var shades := PackedColorArray()
	for shade: String in colors:
		shades.append(Color(shade))
	gradient.colors = shades
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 1
	texture.height = 256
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN
	return texture


func _init() -> void:
	layer = -1
	_wood.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for rect: TextureRect in [_wood, _shade]:
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)


func fit(visible_size: Vector2) -> void:
	var tall := visible_size.y > visible_size.x
	_wood.texture = PHONE_TABLE if tall else TABLE
	_shade.texture = _portrait if tall else _landscape
	_shade.size = visible_size
	# Keep the maple shadows clear of both check seals.
	var ratio := visible_size / _wood.texture.get_size()
	var zoom := 1.0 if tall else LANDSCAPE_ZOOM
	_wood.size = _wood.texture.get_size() * maxf(ratio.x, ratio.y) * zoom
	var focus := Vector2(0.5, 0.5) if tall else LANDSCAPE_FOCUS
	_wood.position = (visible_size - _wood.size) * focus

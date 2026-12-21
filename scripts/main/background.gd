class_name Background

extends CanvasLayer


const TATAMI_TEXTURE: Texture2D = preload("res://assets/images/yubae/tatami.webp")


var _tatami := TextureRect.new()
var _shade := TextureRect.new()


func _init() -> void:
	layer = -1
	_tatami.texture = TATAMI_TEXTURE
	_tatami.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var tint := GradientTexture2D.new()
	tint.gradient = Gradient.new()
	tint.gradient.offsets = PackedFloat32Array([0, 0.5, 1])
	tint.gradient.colors = PackedColorArray([Color("0602004f"), Color("14080100"), Color("12070128")])
	_shade.texture = tint

	for rect: TextureRect in [_tatami, _shade]:
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)


func fit(visible_size: Vector2) -> void:
	# Keep the sunlit area of the texture in view in portrait.
	var ratio := visible_size / TATAMI_TEXTURE.get_size()
	_tatami.size = TATAMI_TEXTURE.get_size() * maxf(ratio.x, ratio.y)
	var focus := Vector2(0.78, 0.5) if visible_size.y > visible_size.x else Vector2(0.5, 0.5)
	_tatami.position = (visible_size - _tatami.size) * focus
	_shade.size = visible_size

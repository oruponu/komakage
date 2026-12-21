class_name PiecePreview

extends Control


const PIECE_SCALE = 0.5
const PIXEL_SCALE = 2.0
const CAMERA_HEIGHT = 100.0


var body: PieceBody
var _piece_type: PieceState.Type
var _is_promoted: bool


func _init(piece_type: PieceState.Type, is_promoted: bool) -> void:
	_piece_type = piece_type
	_is_promoted = is_promoted
	custom_minimum_size = Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var pixels := int(GameConfig.GRID_SIZE * PIXEL_SCALE)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = PieceWorld.MSAA
	viewport.size = Vector2i(pixels, pixels)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = GameConfig.GRID_SIZE
	camera.environment = PieceLighting.create_environment()
	camera.transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(0.0, CAMERA_HEIGHT, 0.0))
	world.add_child(camera)
	PieceLighting.add_light(world)

	body = PieceBody.new()
	world.add_child(body)
	var state := PieceState.new(_piece_type)
	state.is_promoted = _is_promoted
	body.set_state(state)
	var flip_angle := PI if _is_promoted else 0.0
	body.transform = PieceWorld.EDGE_VIEW * PieceBody.body_transform(Transform2D(0.0, Vector2.ONE * PIECE_SCALE, 0.0, Vector2.ZERO), 0.0, flip_angle)

	var texture_rect := TextureRect.new()
	texture_rect.texture = viewport.get_texture()
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.size = Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
	texture_rect.stretch_mode = TextureRect.STRETCH_SCALE
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(texture_rect)

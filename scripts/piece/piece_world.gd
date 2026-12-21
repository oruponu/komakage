class_name PieceWorld

extends Node2D


const GROUP = "piece_world"
const RESTING_LAYER = 1
const RAISED_LAYER = 2
const SHADOW_LAYER = 4
const RESTING_Z_INDEX = 1
const RAISED_Z_INDEX = 11
const MAX_DEVICE_SCALE = 2.0
const MSAA = Viewport.MSAA_4X
const CAMERA_HEIGHT = 1000.0
const SHADOW_LAYER_SCALE = 0.5
# A shallow oblique view reveals the wooden edges while keeping the grid square.
const EDGE_VIEW = Transform3D(Vector3.RIGHT, Vector3(0.05, 1, -0.26), Vector3.BACK, Vector3(0, 0, 2))


var resting_viewport: SubViewport
var raised_viewport: SubViewport
var resting_sprite: Sprite2D
var raised_sprite: Sprite2D
var shadow_viewport: SubViewport
var shadow_sprite: Sprite2D
var shadow_catcher: MeshInstance3D
var _resting_camera: Camera3D
var _raised_camera: Camera3D
var _shadow_camera: Camera3D
var _root_3d: Node3D
var _piece_space := Node3D.new()
var _light: DirectionalLight3D
var _shadow_light: DirectionalLight3D
var _bodies: Dictionary = {}
var _body_layers: Dictionary = {}
var _dirty_layers: int = 0
var _trailing_layers: int = 0


func _init() -> void:
	var world := World3D.new()
	world.environment = PieceLighting.create_environment()

	resting_viewport = _create_viewport(world)
	raised_viewport = _create_viewport(world)

	_root_3d = Node3D.new()
	resting_viewport.add_child(_root_3d)
	_piece_space.transform = EDGE_VIEW
	_root_3d.add_child(_piece_space)
	_light = PieceLighting.add_light(_root_3d)
	_light.layers = RESTING_LAYER | RAISED_LAYER

	_resting_camera = _create_camera(resting_viewport, RESTING_LAYER)
	_raised_camera = _create_camera(raised_viewport, RAISED_LAYER)

	_add_shadow_layer(world)
	resting_sprite = _create_sprite(resting_viewport, RESTING_Z_INDEX)
	raised_sprite = _create_sprite(raised_viewport, RAISED_Z_INDEX)
	raised_sprite.visible = false


func _add_shadow_layer(world: World3D) -> void:
	shadow_viewport = _create_viewport(world)
	shadow_viewport.transparent_bg = false
	shadow_viewport.msaa_3d = Viewport.MSAA_DISABLED

	_shadow_light = PieceLighting.add_shadow_light(_root_3d, CAMERA_HEIGHT)
	_shadow_light.layers = SHADOW_LAYER
	_shadow_light.light_cull_mask = SHADOW_LAYER

	shadow_catcher = MeshInstance3D.new()
	shadow_catcher.mesh = PlaneMesh.new()
	shadow_catcher.material_override = PieceLighting.create_shadow_catcher_material()
	shadow_catcher.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_catcher.layers = SHADOW_LAYER
	_root_3d.add_child(shadow_catcher)

	_shadow_camera = _create_camera(shadow_viewport, SHADOW_LAYER)
	# With an orthogonal camera, the shadow map is stretched over the whole depth up to far.
	_shadow_camera.far = CAMERA_HEIGHT + PieceLighting.SHADOW_DEPTH_MARGIN
	shadow_sprite = _create_sprite(shadow_viewport, RESTING_Z_INDEX)
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	shadow_sprite.material = material


func _ready() -> void:
	add_to_group(GROUP)


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(sync)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(sync)


func track(piece: Piece) -> void:
	var body := PieceBody.new()
	body.set_render_layer(RESTING_LAYER)
	if piece.state != null:
		body.set_state(piece.state)
	_piece_space.add_child(body)
	_bodies[piece] = body
	_body_layers[piece] = RESTING_LAYER
	_dirty_layers |= RESTING_LAYER


func body_for(piece: Piece) -> PieceBody:
	return _bodies.get(piece)


func sync() -> void:
	var raised_shown := false
	for piece: Variant in _bodies.keys():
		var body: PieceBody = _bodies[piece]
		var last_layer: int = _body_layers[piece]
		if not is_instance_valid(piece) or (piece as Piece).is_queued_for_deletion():
			if body.visible:
				_dirty_layers |= last_layer
			body.free()
			_bodies.erase(piece)
			_body_layers.erase(piece)
			continue
		var layer := _sync_body(piece, body, last_layer)
		if layer == RAISED_LAYER and body.visible:
			raised_shown = true

	if _dirty_layers != 0:
		_dirty_layers |= SHADOW_LAYER
	var redraw := _dirty_layers | _trailing_layers
	resting_viewport.render_target_update_mode = _update_mode((redraw & RESTING_LAYER) != 0)
	raised_viewport.render_target_update_mode = _update_mode((redraw & RAISED_LAYER) != 0)
	shadow_viewport.render_target_update_mode = _update_mode((redraw & SHADOW_LAYER) != 0)
	_trailing_layers = _dirty_layers
	_dirty_layers = 0
	raised_sprite.visible = raised_shown


func _sync_body(piece: Piece, body: PieceBody, last_layer: int) -> int:
	var was_visible := body.visible
	var last_transform := body.transform
	var changed := false

	body.visible = piece.is_inside_tree() and piece.is_visible_in_tree() and piece.state != null
	if body.visible:
		var far_side := cos(piece.global_rotation) < 0.0
		if body.far_side != far_side:
			body.far_side = far_side
			changed = true
		if body.front_label.text != Piece.face_text(piece.state, false) or body.back_label.text != Piece.face_text(piece.state, true):
			body.set_state(piece.state)
			changed = true
		body.transform = PieceBody.body_transform(piece.get_global_transform(), piece.lift, piece.flip_angle)
		if body.transform != last_transform:
			for child: Node3D in body.get_children():
				child.force_update_transform()
			changed = true

	var layer := RAISED_LAYER if piece.z_index >= Piece.RAISED_Z_INDEX else RESTING_LAYER
	if layer != last_layer:
		body.set_render_layer(layer)
		_body_layers[piece] = layer
		if was_visible or body.visible:
			_dirty_layers |= last_layer | layer
	elif was_visible != body.visible or (body.visible and changed):
		_dirty_layers |= layer
	return layer


func fit(visible_size: Vector2) -> void:
	var size := layer_pixel_size(visible_size, get_tree().root.size, DisplayServer.screen_get_scale())
	_fit_layer(resting_viewport, _resting_camera, resting_sprite, size, visible_size)
	_fit_layer(raised_viewport, _raised_camera, raised_sprite, size, visible_size)
	var shadow_size := shadow_layer_pixel_size(size)
	_fit_layer(shadow_viewport, _shadow_camera, shadow_sprite, shadow_size, visible_size)
	var k := visible_size.y / shadow_size.y
	(shadow_catcher.mesh as PlaneMesh).size = Vector2(shadow_size.x + 2, shadow_size.y + 2) * k
	shadow_catcher.position = Vector3(shadow_size.x * k / 2.0, 0.0, visible_size.y / 2.0)
	_dirty_layers |= RESTING_LAYER | RAISED_LAYER


func _fit_layer(viewport: SubViewport, camera: Camera3D, sprite: Sprite2D, size: Vector2i, visible_size: Vector2) -> void:
	var k := visible_size.y / size.y
	viewport.size = size
	camera.size = visible_size.y
	camera.position = Vector3(size.x * k / 2.0, CAMERA_HEIGHT, visible_size.y / 2.0)
	camera.force_update_transform()
	sprite.position = Vector2.ZERO
	sprite.scale = Vector2(k, k)


static func layer_pixel_size(visible_size: Vector2, window_size: Vector2i, device_scale: float) -> Vector2i:
	var pixel_scale := window_size.x / visible_size.x * minf(1.0, MAX_DEVICE_SCALE / maxf(device_scale, 1.0))
	var height := roundi(visible_size.y * pixel_scale)
	return Vector2i(roundi(height * visible_size.x / visible_size.y), height)


static func shadow_layer_pixel_size(layer_size: Vector2i) -> Vector2i:
	var height := ceili(layer_size.y * SHADOW_LAYER_SCALE)
	return Vector2i(ceili(float(height) * layer_size.x / layer_size.y), height)


func _update_mode(redraws: bool) -> SubViewport.UpdateMode:
	return SubViewport.UPDATE_ONCE if redraws else SubViewport.UPDATE_DISABLED


func _create_viewport(world: World3D) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.world_3d = world
	viewport.transparent_bg = true
	viewport.msaa_3d = MSAA
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	return viewport


func _create_camera(viewport: SubViewport, layer: int) -> Camera3D:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.cull_mask = layer
	camera.basis = Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	viewport.add_child(camera)
	return camera


func _create_sprite(viewport: SubViewport, sprite_z_index: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.z_index = sprite_z_index
	sprite.texture = viewport.get_texture()
	add_child(sprite)
	return sprite

extends SceneTree


var _failures := 0


func _initialize() -> void:
	var aabb := PieceMesh.get_mesh().get_aabb()
	_expect("piece mesh: spans the outline of the piece image", absf(aabb.size.x - 126.0) < 1.0 and absf(aabb.size.z - 127.0) < 1.0)
	_expect("piece mesh: has the given thickness", is_equal_approx(aabb.size.y, PieceMesh.THICKNESS))
	_expect("piece mesh: returns the same mesh every time", PieceMesh.get_mesh() == PieceMesh.get_mesh())
	_expect("piece mesh: has a wood face surface and a side surface", PieceMesh.get_mesh().get_surface_count() == 2)

	var arrays := PieceMesh.get_mesh().surface_get_arrays(0)
	var is_uv_aligned := true
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var vertex: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var seen_x := vertex.x * signf(vertex.y)
		if absf(arrays[Mesh.ARRAY_TEX_UV][i].x - (seen_x / PieceMesh.UV_SIZE + 0.5)) > 0.001:
			is_uv_aligned = false
	_expect("piece mesh: lights the front and the flipped back from the same side", is_uv_aligned)

	var body := PieceBody.new()
	root.add_child(body)
	body.set_state(PieceState.new(PieceState.Type.PAWN))
	_expect("piece body: shows the default character on the front and the promoted one on the back", body.front_label.text == "歩" and body.back_label.text == "と")
	_expect("piece body: draws the front in black and the back in crimson", body.front_label.modulate == Color.BLACK and body.back_label.modulate == Piece.PROMOTED_TEXT_COLOR)
	var pawn_scale := body._mesh_instance.scale
	var pawn_font_size := body.front_label.font_size
	var gote_king := PieceState.new(PieceState.Type.KING)
	gote_king.is_gote = true
	body.set_state(gote_king)
	_expect("piece body: scales up the width and face of the king", body._mesh_instance.scale.x > pawn_scale.x and body.front_label.font_size > pawn_font_size)
	_expect("piece body: fits the shadow to the piece", body._shadow_caster.scale == body._mesh_instance.scale)
	_expect("piece body: shows the gote king character and leaves the back blank", body.front_label.text == "王" and body.back_label.text == "")
	_expect("piece body: lays the front character on the top face and the back one under the bottom face", body.front_label.position.y > PieceMesh.THICKNESS / 2.0 and body.back_label.position.y < -PieceMesh.THICKNESS / 2.0)
	_expect("piece body: draws characters without an outline", body.front_label.outline_size == 0 and body.back_label.outline_size == 0)
	body.set_render_layer(2)
	_expect("piece body: puts the mesh and both characters on the given render layer", body.get_child(0).layers == 2 and body.front_label.layers == 2 and body.back_label.layers == 2)
	_expect("piece body: casts its shadow from a shadow-only copy kept on the shadow layer", body._shadow_caster.mesh == PieceMesh.get_mesh() and body._shadow_caster.layers == PieceWorld.SHADOW_LAYER and body._shadow_caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)

	var rest := PieceBody.body_transform(Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2(100, 200)), 0.0, 0.0)
	_expect("piece body: sits on the floor at the canvas position", rest.origin.is_equal_approx(Vector3(100, 0.5 * PieceMesh.THICKNESS / 2.0, 200)))
	_expect("piece body: copies the canvas scale", rest.basis.y.is_equal_approx(Vector3(0, 0.5, 0)))
	var turned := PieceBody.body_transform(Transform2D(PI, Vector2(0.5, 0.5), 0.0, Vector2.ZERO), 0.0, 0.0)
	_expect("piece body: turns around the vertical axis with the canvas rotation", turned.basis.x.is_equal_approx(Vector3(-0.5, 0, 0)) and turned.basis.z.is_equal_approx(Vector3(0, 0, -0.5)))
	var flipped := PieceBody.body_transform(Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO), 0.0, PI)
	_expect("piece body: shows the back after a half turn and rests on the floor again", flipped.basis.y.y < 0.0 and is_equal_approx(flipped.origin.y, 0.5 * PieceMesh.THICKNESS / 2.0))
	var half := PieceBody.body_transform(Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO), 0.0, PI / 2.0)
	_expect("piece body: rises mid flip so the edge stays above the floor", is_equal_approx(half.origin.y, 0.5 * PieceMesh.HALF_WIDTH))
	var lowest := INF
	for angle: float in [PI / 12.0, PI / 6.0, PI / 4.0, PI / 3.0, 5.0 * PI / 12.0, 2.0 * PI / 3.0, 5.0 * PI / 6.0]:
		var t := PieceBody.body_transform(Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO), 0.0, angle)
		for surface in PieceMesh.get_mesh().get_surface_count():
			for vertex: Vector3 in PieceMesh.get_mesh().surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				lowest = minf(lowest, (t * vertex).y)
	_expect("piece body: keeps every vertex above the floor at any flip angle", lowest >= -0.001)
	var lifted := PieceBody.body_transform(Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO), 1.0, 0.0)
	_expect("piece body: rises by the lift height when lifted", is_equal_approx(lifted.origin.y - rest.origin.y, PieceBody.LIFT_HEIGHT))

	var light_parent := Node3D.new()
	var light := PieceLighting.add_light(light_parent)
	_expect("piece lighting: shines from the upper right toward the lower left", (-light.basis.z).is_equal_approx(PieceLighting.LIGHT_DIRECTION.normalized()) and light.basis.z.x > 0.0 and light.basis.z.z < 0.0)
	_expect("piece lighting: lights the shadow side with ambient light", is_equal_approx(PieceLighting.create_environment().ambient_light_energy, PieceLighting.AMBIENT_ENERGY))

	var loose := Piece.new()
	loose.state = PieceState.new(PieceState.Type.PAWN)
	loose.scale = Vector2(2, 2)
	loose.lift = 1.0
	loose.refresh_display()
	_expect("piece: leaves the scale alone until it is ready", loose.scale == Vector2(2, 2))
	root.add_child(loose)
	await process_frame
	_expect("piece: applies the lift to its scale when it becomes ready", loose.scale.is_equal_approx(Vector2(2, 2) * Piece.SELECTED_SCALE))
	loose.free()

	light_parent.free()
	body.queue_free()
	for i in 3:
		await process_frame

	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame
	_check_world(main)
	main.queue_free()
	for i in 10:
		await process_frame

	print("== piece3d_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _check_world(main: Node2D) -> void:
	var world: PieceWorld = main.get_tree().get_first_node_in_group(PieceWorld.GROUP)
	main.board_view.rebuild()
	var rebuilt: Piece = main.board_view._node_for(main.game_state.get_piece(2, 6))
	_expect("piece world: shows the character of a rebuilt piece before the first sync", world.body_for(rebuilt).front_label.text == "歩")
	_expect("piece world: lights held pieces like resting pieces", (world._light.layers & PieceWorld.RESTING_LAYER) != 0 and (world._light.layers & PieceWorld.RAISED_LAYER) != 0)
	var state: PieceState = main.game_state.get_piece(2, 6)
	var piece: Piece = main.board_view._node_for(state)
	world.sync()
	var body := world.body_for(piece)
	_expect("piece world: places the body at the piece's canvas position", Vector2(body.position.x, body.position.z).is_equal_approx(piece.global_position))
	_expect("piece world: draws a resting piece on the resting layer", body.get_child(0).layers == PieceWorld.RESTING_LAYER)
	var gote: Piece = main.board_view._node_for(main.game_state.get_piece(4, 2))
	world.sync()
	_expect("piece world: turns a gote body around", world.body_for(gote).basis.x.x < 0.0)
	_expect("piece world: uses the far face only for a turned piece", world.body_for(gote).far_side and not body.far_side)
	gote.state.is_gote = false
	world.sync()
	_expect("piece world: keeps the face of a captured piece until it turns", world.body_for(gote).far_side)
	gote.refresh_display()
	world.sync()
	_expect("piece world: switches the face once a captured piece has turned", not world.body_for(gote).far_side)
	gote.state.is_gote = true
	gote.refresh_display()
	world.sync()
	world.sync()
	world.sync()
	var shadow_camera: Camera3D = world.shadow_viewport.get_camera_3d()
	_expect("piece world: limits the shadow map to the depth that holds the pieces", is_equal_approx(shadow_camera.far, PieceWorld.CAMERA_HEIGHT + PieceLighting.SHADOW_DEPTH_MARGIN))
	_expect("piece world: catches shadows only on the shadow layer", world.shadow_catcher.layers == PieceWorld.SHADOW_LAYER and shadow_camera.cull_mask == PieceWorld.SHADOW_LAYER and (world.resting_viewport.get_camera_3d().cull_mask & PieceWorld.SHADOW_LAYER) == 0 and (world.raised_viewport.get_camera_3d().cull_mask & PieceWorld.SHADOW_LAYER) == 0)
	_expect("piece world: casts shadows only from a light seen by the shadow layer", world._shadow_light.shadow_enabled and world._shadow_light.layers == PieceWorld.SHADOW_LAYER and world._shadow_light.light_cull_mask == PieceWorld.SHADOW_LAYER and not world._light.shadow_enabled and (world._light.layers & PieceWorld.SHADOW_LAYER) == 0)
	_expect("piece world: multiplies the shadow layer onto the board below the resting layer", (world.shadow_sprite.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_MUL and world.shadow_sprite.z_index == PieceWorld.RESTING_Z_INDEX and world.shadow_sprite.get_index() < world.resting_sprite.get_index())
	_expect("piece world: keeps the shadow catcher out of the shadows it catches", world.shadow_catcher.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var plane: PlaneMesh = world.shadow_catcher.mesh
	var covered := Vector2(world.shadow_viewport.size) * world.shadow_sprite.scale
	var resting_covered := Vector2(world.resting_viewport.size) * world.resting_sprite.scale
	_expect("piece world: fit spreads the shadow catcher over the visible area", world.shadow_sprite.position == Vector2.ZERO and Vector2(world.shadow_catcher.position.x, world.shadow_catcher.position.z).is_equal_approx(Vector2(shadow_camera.position.x, shadow_camera.position.z)) and plane.size.x >= covered.x and plane.size.y >= covered.y and is_equal_approx(covered.y, resting_covered.y) and covered.x >= resting_covered.x - 0.01 and covered.x < resting_covered.x + world.shadow_sprite.scale.x)
	_expect("piece world: draws the shadow layer at a lower resolution", world.shadow_viewport.size == PieceWorld.shadow_layer_pixel_size(world.resting_viewport.size) and world.shadow_viewport.size.y < world.resting_viewport.size.y)
	_expect("piece world: stops redrawing the shadow layer when nothing moves", world.shadow_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	_expect("piece world: stops redrawing when nothing moves", world.resting_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and world.raised_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and not world.raised_sprite.visible)
	piece.set_held(true, false)
	piece._lift_tween.custom_step(1.0)
	world.sync()
	_expect("piece world: moves a held piece to the raised layer and redraws both layers", body.get_child(0).layers == PieceWorld.RAISED_LAYER and world.resting_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE and world.raised_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE and world.raised_sprite.visible)
	_expect("piece world: scales a held body up like the piece", is_equal_approx(body.basis.y.length(), piece.get_global_transform().get_scale().y))
	_expect("piece world: lifts a held body by the lift height above its resting height", is_equal_approx(body.position.y, piece.get_global_transform().get_scale().x * PieceMesh.THICKNESS / 2.0 + PieceBody.LIFT_HEIGHT))
	world.sync()
	piece.position += Vector2(5, 0)
	world.sync()
	_expect("piece world: redraws only the raised layer while a held piece moves", world.raised_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE and world.resting_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	_expect("piece world: redraws the shadow layer whenever a piece layer changes", world.shadow_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE)
	world.sync()
	_expect("piece world: redraws a changed layer once more on the next sync", world.raised_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE and world.resting_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	_expect("piece world: redraws the shadow layer once more on the next sync", world.shadow_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE)
	world.sync()
	_expect("piece world: stops redrawing a layer one sync after its last change", world.raised_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	_expect("piece world: stops redrawing the shadow layer one sync after the last change", world.shadow_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	piece.position -= Vector2(5, 0)
	piece.set_held(false, false)
	piece._lift_tween.custom_step(1.0)
	world.sync()
	_expect("piece world: hides the raised layer once its last piece lands", not world.raised_sprite.visible)
	_expect("piece world: lowers a released body back to its resting height", is_equal_approx(body.position.y, piece.get_global_transform().get_scale().x * PieceMesh.THICKNESS / 2.0))
	piece.visible = false
	world.sync()
	_expect("piece world: hides the body of a hidden piece", not body.visible)
	piece.visible = true
	world.sync()
	world.sync()
	piece.queue_free()
	world.sync()
	_expect("piece world: frees the body of a freed piece and redraws its layer", not is_instance_valid(body) and world.resting_viewport.render_target_update_mode == SubViewport.UPDATE_ONCE)
	_expect("piece world: sizes a layer to the window pixels", PieceWorld.layer_pixel_size(Vector2(1600, 900), Vector2i(2400, 1350), 1.0) == Vector2i(2400, 1350))
	_expect("piece world: caps a layer at twice the device scale", PieceWorld.layer_pixel_size(Vector2(720, 1558), Vector2i(2160, 4674), 3.0) == Vector2i(1440, 3116))
	for window: Vector2i in [Vector2i(1920, 945), Vector2i(1366, 641), Vector2i(1600, 900), Vector2i(430, 932), Vector2i(1080, 2400)]:
		_expect("piece world: sizes a layer exactly to a %dx%d window" % [window.x, window.y], PieceWorld.layer_pixel_size(MainLayout.visible_size_for(Vector2(window)), window, 1.0) == window)
	_expect("piece world: keeps an odd-sized layer covered by the shadow layer", PieceWorld.shadow_layer_pixel_size(Vector2i(1602, 901)) == Vector2i(802, 451))


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)

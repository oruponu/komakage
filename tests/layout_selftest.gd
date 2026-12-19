extends SceneTree


const BOARD_SIZE = 675.0
const BOARD_MARGIN = 22.5


var _failures := 0


func _initialize() -> void:
	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	var main: Node2D = scene.instantiate()
	root.add_child(main)
	await process_frame

	main.layout.apply(false, Vector2(1600, 900))
	var layout_script: GDScript = load("res://scripts/main/main_layout.gd")
	_check_static(layout_script)
	_check_landscape(main)
	_check_background(main)
	_check_deferred_update(main)
	var snapshot := _snapshot(main)
	_check_cancel_on_change(main)
	for size in [Vector2(720, 1280), Vector2(720, 1558), Vector2(756, 1280)]:
		_check_fit(main, size)
	_check_button_heights(main, 80.0)
	_check_portrait_visibility(main)
	_check_history(main)
	_check_wide(main, snapshot)
	_check_flipped_layout(main, snapshot)
	_check_piece_world(main)
	_check_restore(main, snapshot)

	main.queue_free()
	await process_frame

	print("== layout_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _check_static(layout_script: GDScript) -> void:
	_expect("is_portrait: returns true for a tall screen", layout_script.is_portrait(Vector2(390, 844)))
	_expect("is_portrait: returns false for a wide screen", not layout_script.is_portrait(Vector2(1600, 900)))
	_expect("is_portrait: returns false for a square screen", not layout_script.is_portrait(Vector2(800, 800)))
	_expect("visible_size_for: extends the height on a tall phone screen", layout_script.visible_size_for(Vector2(390, 844)).is_equal_approx(Vector2(720, 844 * 720 / 390.0)))
	_expect("visible_size_for: extends the width when the height is cut", layout_script.visible_size_for(Vector2(390, 660)).is_equal_approx(Vector2(390 * 1280 / 660.0, 1280)))
	_expect("visible_size_for: returns 1600x900 for a 16:9 landscape screen", layout_script.visible_size_for(Vector2(1920, 1080)) == Vector2(1600, 900))
	_expect("visible_size_for: extends the width on a 21:9 screen", layout_script.visible_size_for(Vector2(2560, 1080)).is_equal_approx(Vector2(2560 * 900 / 1080.0, 900)))
	_expect("visible_size_for: extends the height on a 4:3 screen", layout_script.visible_size_for(Vector2(1024, 768)).is_equal_approx(Vector2(1600, 1200)))


func _snapshot(main: Node2D) -> Dictionary:
	return {
		"board": main.board.position,
		"sente_stand": main.sente_piece_stand.position,
		"gote_stand": main.gote_piece_stand.position,
		"history_position": main.move_history_panel.position,
		"history_size": main.move_history_panel.size,
		"buttons_position": main.button_container.position,
		"buttons_size": main.button_container.size,
		"win_rate_bar": main.win_rate_bar.position,
		"button_height": main.new_game_button.custom_minimum_size.y,
		"dialog_button_height": main.common_dialog.yes_button.custom_minimum_size.y,
		"sente_card": main.sente_turn_card.position,
		"gote_card": main.gote_turn_card.position,
		"card_size": main.sente_turn_card.size,
		"buttons_vertical": main.button_container.vertical,
	}


func _check_cancel_on_change(main: Node2D) -> void:
	var state: PieceState = main.game_state.get_piece(2, 6)
	var piece: Piece = main.board_view._node_for(state)
	var base_scale := piece.scale
	main.input_controller.handle_tap(Vector2i(2, 6), state, true)
	var arrows: Array[Dictionary] = [{"from": Vector2(35, 35), "to": Vector2(105, 105), "rank": 1}]
	main.board.show_hint_arrows(arrows)

	main.layout.apply(true, Vector2(720, 1280))
	_expect("layout switch: switches to portrait", main.layout.is_portrait_layout)
	_expect("layout switch: releases the selected piece", not piece.is_held and piece.scale.is_equal_approx(base_scale))
	_expect("layout switch: hides the selection frame", not main.board._selection_rect.visible)
	_expect("layout switch: clears the hint arrows", main.board._hint_arrows.is_empty())


func _rects(main: Node2D) -> Dictionary:
	return {
		"gote piece stand": Rect2(main.gote_piece_stand.position, main.gote_piece_stand.get_stand_size()),
		"board": Rect2(main.board.position - Vector2(BOARD_MARGIN, BOARD_MARGIN), Vector2(BOARD_SIZE, BOARD_SIZE)),
		"sente piece stand": Rect2(main.sente_piece_stand.position, main.sente_piece_stand.get_stand_size()),
		"win-rate bar": Rect2(main.win_rate_bar.position, main.win_rate_bar.size),
		"button container": Rect2(main.button_container.position, main.button_container.size),
		"last-move panel": Rect2(main.last_move_panel.position, main.last_move_panel.size),
		"gote turn card": Rect2(main.gote_turn_card.position, main.gote_turn_card.size),
		"sente turn card": Rect2(main.sente_turn_card.position, main.sente_turn_card.size),
	}


func _check_fit(main: Node2D, size: Vector2) -> void:
	main.layout.apply(true, size)
	var screen := Rect2(Vector2.ZERO, size)
	var rects := _rects(main)
	var names: Array = rects.keys()
	for name in names:
		_expect("%s: %s fits on screen" % [size, name], screen.encloses(rects[name]))
	for i in range(names.size()):
		for j in range(i + 1, names.size()):
			_expect("%s: %s and %s do not overlap" % [size, names[i], names[j]], not rects[names[i]].intersects(rects[names[j]]))
	_expect("%s: board is centered horizontally" % size, is_equal_approx(rects["board"].get_center().x, size.x / 2.0))
	_expect("%s: gote piece stand's left edge aligns with the board" % size, is_equal_approx(rects["gote piece stand"].position.x, rects["board"].position.x))
	_expect("%s: sente piece stand's right edge aligns with the board" % size, is_equal_approx(rects["sente piece stand"].end.x, rects["board"].end.x))
	_expect("%s: gote piece stand sits above the board" % size, rects["gote piece stand"].end.y <= rects["board"].position.y)
	_expect("%s: sente piece stand sits below the board" % size, rects["sente piece stand"].position.y >= rects["board"].end.y)
	_expect("%s: button container sits at the bottom with a 40px margin" % size, is_equal_approx(rects["button container"].end.y, size.y - 40.0))
	_expect("%s: gote turn card's left edge aligns with the board" % size, is_equal_approx(rects["gote turn card"].position.x, rects["board"].position.x))
	_expect("%s: last-move panel's right edge aligns with the board" % size, is_equal_approx(rects["last-move panel"].end.x, rects["board"].end.x))
	_expect("%s: turn cards and last-move panel share one row 40px from the top" % size, rects["gote turn card"].position.y == 40.0 and rects["sente turn card"].position.y == 40.0 and rects["last-move panel"].position.y == 40.0)
	_expect("%s: turn cards measure 190x80" % size, rects["gote turn card"].size == Vector2(190, 80) and rects["sente turn card"].size == Vector2(190, 80))
	_expect("%s: last-move panel measures 275x80" % size, rects["last-move panel"].size == Vector2(275, 80))
	_expect("%s: background covers the screen" % size, main.background._tatami.size == size and main.background._light.size == size)
	_expect("%s: light is centered on the board" % size, _light_center(main).is_equal_approx(_board_center(main)))


func _check_button_heights(main: Node2D, height: float) -> void:
	for child in main.button_container.get_children():
		if child is Button:
			_expect("button minimum height: %s is %s" % [child.name, height], child.custom_minimum_size.y == height)
	_expect("button minimum height: dialog Yes button is %s" % height, main.common_dialog.yes_button.custom_minimum_size.y == height)
	_expect("button minimum height: dialog No button is %s" % height, main.common_dialog.no_button.custom_minimum_size.y == height)


func _check_portrait_visibility(main: Node2D) -> void:
	_expect("portrait: lays out the piece stands horizontally", main.sente_piece_stand.is_horizontal and main.gote_piece_stand.is_horizontal)
	_expect("portrait: shows the move history button", main.history_button.visible)
	_expect("portrait: shows the last-move panel", main.last_move_panel.visible)
	_expect("portrait: lays out the buttons horizontally", not main.button_container.vertical)
	var text: String = main.last_move_label.text
	main.last_move_label.text = "123 ▲同　成銀"
	_expect("portrait: last-move panel fits the longest move text within 275px", main.last_move_panel.get_combined_minimum_size().x <= 275.0)
	main.last_move_label.text = text
	_expect("portrait: keeps the move history closed", not main.move_history_panel.visible and not main.history_backdrop.visible)


func _check_history(main: Node2D) -> void:
	main.layout.set_history_open(true)
	_expect("move history: shows the panel and backdrop when opened", main.layout.is_history_open() and main.move_history_panel.visible and main.history_backdrop.visible)
	_expect("move history: draws the panel above a backdrop at z_index 20 or higher", main.move_history_panel.z_index > main.history_backdrop.z_index and main.history_backdrop.z_index >= 20)
	_expect("move history: moves the panel to the last child so it receives input first", main.get_child(main.get_child_count() - 1) == main.move_history_panel)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	main._on_history_backdrop_gui_input(click)
	_expect("move history: closes when the backdrop is clicked", not main.layout.is_history_open() and not main.history_backdrop.visible)

	main._on_history_button_pressed()
	_expect("move history: opens with the move history button", main.layout.is_history_open())
	main.layout.apply(true, Vector2(720, 1558))
	_expect("move history: stays open when the screen size changes in portrait", main.layout.is_history_open() and main.history_backdrop.visible)
	main.layout.apply(false, Vector2(1600, 900))
	main.layout.apply(true, Vector2(720, 1280))
	_expect("move history: closes when the orientation changes", not main.layout.is_history_open() and not main.history_backdrop.visible)


func _check_flipped_layout(main: Node2D, snapshot: Dictionary) -> void:
	main.layout.apply(false, Vector2(1600, 900))
	main.layout.set_flipped(true)
	_expect("landscape: swaps the sente and gote piece stand positions when flipped", main.sente_piece_stand.position == snapshot.gote_stand and main.gote_piece_stand.position == snapshot.sente_stand)
	_expect("landscape: swaps the sente and gote turn card positions when flipped", main.sente_turn_card.position == snapshot.gote_card and main.gote_turn_card.position == snapshot.sente_card)
	main.layout.apply(true, Vector2(720, 1280))
	_expect("portrait: places the sente piece stand above the board when flipped", main.sente_piece_stand.position.y < main.board.position.y)
	_expect("portrait: places the gote piece stand below the board when flipped", main.gote_piece_stand.position.y > main.board.position.y)
	_expect("portrait: places the sente turn card left of the gote turn card when flipped", main.sente_turn_card.position.x < main.gote_turn_card.position.x)
	_expect("portrait: keeps all layout elements from overlapping when flipped", _no_overlap(main))
	main.layout.apply(false, Vector2(1600, 900))
	_expect("back to landscape: keeps the sente piece stand at the gote position while flipped", main.sente_piece_stand.position == snapshot.gote_stand)
	main.layout.set_flipped(false)
	_expect("landscape: restores the sente piece stand position when unflipped", main.sente_piece_stand.position == snapshot.sente_stand)
	_expect("landscape: restores the gote turn card position when unflipped", main.gote_turn_card.position == snapshot.gote_card)


func _no_overlap(main: Node2D) -> bool:
	var rects := _rects(main)
	var names: Array = rects.keys()
	for i in range(names.size()):
		for j in range(i + 1, names.size()):
			if rects[names[i]].intersects(rects[names[j]]):
				return false
	return true


func _check_restore(main: Node2D, snapshot: Dictionary) -> void:
	main.layout.apply(false, Vector2(1600, 900))
	var now := _snapshot(main)
	for key in snapshot:
		_expect("back to landscape: restores %s" % key, now[key] == snapshot[key])
	_expect("back to landscape: lays out the piece stands vertically", not main.sente_piece_stand.is_horizontal and not main.gote_piece_stand.is_horizontal)
	_expect("back to landscape: shows the move history panel", main.move_history_panel.visible)
	_expect("back to landscape: hides the move history button", not main.history_button.visible)
	_expect("back to landscape: hides the last-move panel", not main.last_move_panel.visible)
	main.layout.set_history_open(false)
	_expect("back to landscape: ignores requests to close the move history", main.move_history_panel.visible)


func _check_wide(main: Node2D, snapshot: Dictionary) -> void:
	for size: Vector2 in [Vector2(2100, 900), Vector2(1600, 1200)]:
		main.layout.apply(false, size)
		var offset := (size - Vector2(1600, 900)) / 2.0
		var now := _snapshot(main)
		for key in ["board", "sente_stand", "gote_stand", "history_position", "buttons_position", "win_rate_bar", "sente_card", "gote_card"]:
			_expect("%s: %s shifts with the 1600x900 layout to stay centered" % [size, key], now[key] == snapshot[key] + offset)
		_expect("%s: background covers the screen" % size, main.background._tatami.size == size and main.background._light.size == size)
		_expect("%s: light is centered on the board" % size, _light_center(main).is_equal_approx(_board_center(main)))
		var event := InputEventMouseButton.new()
		event.position = main.board.position + Vector2(35 + 70 * 2, 35 + 70 * 6)
		_expect("%s: a click at a square's center maps to that square" % size, main._tap_coord(event) == Vector2i(2, 6))
		_expect("%s: button hit area shifts to the center as well" % size, main.button_container.get_global_rect().position == Vector2(75, 330) + offset)


func _board_center(main: Node2D) -> Vector2:
	return main.board.position + Vector2(315, 315)


func _light_center(main: Node2D) -> Vector2:
	var light: GradientTexture2D = main.background._light.texture
	return light.fill_from * main.background._light.size


func _check_piece_world(main: Node2D) -> void:
	main.layout.apply(true, Vector2(720, 1280))
	var world: PieceWorld = main.get_tree().get_first_node_in_group(PieceWorld.GROUP)
	var covered := Vector2(world.resting_viewport.size) * world.resting_sprite.scale
	_expect("piece world: fit covers the visible portrait area", world.resting_sprite.position == Vector2.ZERO and covered.x >= 720.0 - world.resting_sprite.scale.x and is_equal_approx(covered.y, 1280.0))
	for args: Array in [[true, Vector2(720, 1558.3)], [false, Vector2(1733.7, 900)]]:
		main.layout.apply(args[0], args[1])
		world.sync()
		var corner: Piece = main.board_view._node_for(main.game_state.get_piece(0, 8))
		var camera: Camera3D = world.resting_viewport.get_camera_3d()
		var projected := world.resting_sprite.position + camera.unproject_position(world.body_for(corner).position) * world.resting_sprite.scale
		_expect("piece world: projects a corner piece onto its canvas position at a fractional scale", projected.distance_to(corner.global_position) < 0.01)


func _check_background(main: Node2D) -> void:
	var background: Background = main.background
	var light: GradientTexture2D = background._light.texture
	_expect("background: draws behind the board", background.layer == -1)
	_expect("background: tatami and light ignore mouse input", background._tatami.mouse_filter == Control.MOUSE_FILTER_IGNORE and background._light.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_expect("background: tiles the tatami and shrinks it with mipmaps", background._tatami.stretch_mode == TextureRect.STRETCH_TILE and background._tatami.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED and background._tatami.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_expect("background: light is bright at the center, clear at 55% and dark at the rim", light.fill == GradientTexture2D.FILL_RADIAL and light.gradient.offsets == PackedFloat32Array([0.0, 0.55, 0.5501, 1.0]) and light.gradient.colors == PackedColorArray([Color("fff6dc1f"), Color("fff6dc00"), Color("2b262200"), Color("2b262224")]))
	_expect("background: light radius is sqrt(2)/2 of each visible side", is_equal_approx((light.fill_to - light.fill_from).x, sqrt(0.5)) and is_zero_approx((light.fill_to - light.fill_from).y))
	_expect("landscape: background covers 1600x900", background._tatami.position == Vector2.ZERO and background._tatami.size == Vector2(1600, 900) and background._light.size == Vector2(1600, 900))
	_expect("landscape: light is centered on the board", _light_center(main).is_equal_approx(_board_center(main)))
	var clear_color: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	var tatami := Color("b3b58a")
	var tolerance := 1.5 / 255.0
	_expect("background: window clear color matches the tatami", absf(clear_color.r - tatami.r) <= tolerance and absf(clear_color.g - tatami.g) <= tolerance and absf(clear_color.b - tatami.b) <= tolerance and clear_color.a == 1.0)


func _check_deferred_update(main: Node2D) -> void:
	var flags := -1
	for connection in root.size_changed.get_connections():
		if connection.callable == Callable(main.layout, "update"):
			flags = connection.flags
	_expect("layout switch: receives size_changed through a deferred connection", flags != -1 and flags & CONNECT_DEFERRED != 0)


func _check_landscape(main: Node2D) -> void:
	var buttons := Rect2(main.button_container.position, main.button_container.size)
	var gote_card := Rect2(main.gote_turn_card.position, main.gote_turn_card.size)
	var sente_card := Rect2(main.sente_turn_card.position, main.sente_turn_card.size)
	_expect("landscape: stacks the buttons vertically", main.button_container.vertical)
	_expect("landscape: button container sits at (75, 330) and is 225px wide", buttons.position == Vector2(75, 330) and buttons.size.x == 225.0)
	_expect("landscape: button container fits between the two turn cards", buttons.position.y >= gote_card.end.y and buttons.end.y <= sente_card.position.y)
	_expect("landscape: turn cards measure 225x80", gote_card.size == Vector2(225, 80) and sente_card.size == Vector2(225, 80))
	_expect("landscape: gote turn card does not overlap the gote piece stand", not gote_card.intersects(Rect2(main.gote_piece_stand.position, main.gote_piece_stand.get_stand_size())))
	_expect("landscape: hides the last-move panel", not main.last_move_panel.visible)
	_expect("landscape: expands the visible area on non-16:9 screens", root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)

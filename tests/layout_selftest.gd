extends SceneTree


var _failures := 0


func _initialize() -> void:
	root.get_node("GameConfig").save_path = ""
	var scene: PackedScene = load("res://scenes/main/main.tscn")
	await _check_scene_positions(scene)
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
	_check_button_heights(main, 100.0)
	_check_menu(main)
	_check_license_button(main)
	await _check_license_panel(main)
	await _check_license_keys(main)
	await _check_license_touch(main)
	_check_portrait_visibility(main)
	_check_history(main)
	await _check_overlay_touch(main)
	await _check_history_scroll(main)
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
		"board": main.board.surface_rect(),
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
	_expect("%s: board measures 684px across" % size, rects["board"].size == Vector2(684, 684))
	for stand in ["gote piece stand", "sente piece stand"]:
		_expect("%s: %s is centered and inset by 6px" % [size, stand], rects[stand].position.x == rects["board"].position.x + 6 and rects[stand].end.x == rects["board"].end.x - 6)
	_expect("%s: gote piece stand sits above the board" % size, rects["gote piece stand"].end.y <= rects["board"].position.y)
	_expect("%s: sente piece stand sits below the board" % size, rects["sente piece stand"].position.y >= rects["board"].end.y)
	var bottom_margin := 19.0 + roundf((size.y - 1280.0) * 0.125)
	_expect("%s: buttons leave a safe bottom margin" % size, is_equal_approx(rects["button container"].end.y, size.y - bottom_margin))
	_expect("%s: the inactive card and move share one row" % size, rects["gote turn card"].position.y == rects["last-move panel"].position.y)
	_expect("%s: the near player sits under the tray" % size, rects["sente turn card"].position.y >= rects["sente piece stand"].end.y)
	_expect("%s: player labels and notation share the same outer margins" % size, rects["last-move panel"].end.x == rects["sente turn card"].end.x)
	_expect("%s: turn cards and move summary accommodate the longer names" % size, rects["gote turn card"].size == Vector2(330, 64) and rects["last-move panel"].size == Vector2(318, 64))
	_check_cover(main, size)
	_check_cell_input(main)


func _check_button_heights(main: Node2D, height: float) -> void:
	for child in main.button_container.get_children():
		if child is Button:
			_expect("button minimum height: %s is %s" % [child.name, height], child.custom_minimum_size.y == height)
	_expect("button minimum height: portrait dialog has 88px targets", main.common_dialog.yes_button.custom_minimum_size.y == 88 and main.common_dialog.no_button.custom_minimum_size.y == 88)


func _check_menu(main: Node2D) -> void:
	_expect("menu: shows a single trigger in portrait", main.menu_button.visible and not main.actions.visible)
	main.menu_button.pressed.emit()
	_expect("menu: shows both commands above the backdrop", main.layout.is_menu_open() and main.actions.visible and main.history_backdrop.visible and main.actions.z_index > main.history_backdrop.z_index)
	_expect("menu: the toolbar cannot steal keyboard focus", main.button_container.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED)
	_expect("menu: offers both new game and resignation", main.new_game_button.is_visible_in_tree() and main.resign_button.is_visible_in_tree())
	_expect("menu: the commands receive input before the backdrop", main.get_child(-1) == main.actions)
	main.layout.apply(true, Vector2(720, 1558))
	_expect("menu: remains anchored above the toolbar after resizing", main.layout.is_menu_open() and main.actions.get_rect().end.y < main.button_container.position.y)
	main.new_game_button.pressed.emit()
	_expect("dialog: blocks focus from reaching the board controls", main.actions.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED)
	_expect("menu: starting a game opens only the dialog", main.common_dialog.is_open and not main.actions.visible and not main.history_backdrop.visible)
	main.common_dialog.no_button.pressed.emit()
	main.menu_button.pressed.emit()
	main.layout.apply(false, Vector2(1600, 900))
	_expect("menu: orientation change restores direct access to both actions", not main.layout.is_menu_open() and not main.menu_button.visible and main.actions.visible and not main.actions.vertical and not main.history_backdrop.visible)
	main.layout.apply(true, Vector2(720, 1280))


func _check_license_button(main: Node2D) -> void:
	main.layout.apply(false, Vector2(1600, 900))
	var button: Button = main.license_button
	var rects := _rects(main)
	rects["actions"] = main.actions.get_global_rect()
	_expect("license: sits below the landscape actions", button.is_visible_in_tree() and button.get_global_rect() == Rect2(81, 813, 282, 48) and rects.values().all(func(rect: Rect2) -> bool: return not rect.intersects(button.get_global_rect())))
	main.layout.apply(false, Vector2(2100, 900))
	_expect("license: shifts with the centered layout on wide screens", button.get_global_rect() == Rect2(331, 813, 282, 48))

	for size in [Vector2(720, 1280), Vector2(720, 1558)]:
		main.layout.apply(true, size)
		_expect("%s: license appears only in the portrait menu" % size, not button.is_visible_in_tree())
		main.menu_button.pressed.emit()
		var actions: BoxContainer = main.actions
		var commands: Array[Button] = [main.new_game_button, main.resign_button, button]
		_expect("%s: license is the last command in the menu" % size, button.is_visible_in_tree() and actions.get_children() == commands)
		_expect("%s: the menu fits above the toolbar" % size, actions.position.y >= 0.0 and actions.get_rect().end.y < main.button_container.position.y and commands.all(func(b: Button) -> bool: return b.custom_minimum_size.y == 92.0) and actions.get_combined_minimum_size().y <= actions.size.y)
		main.layout.close_overlay()

	for flag: String in ["is_ai_thinking", "is_piece_moving", "is_presenting_ending"]:
		main.set(flag, true)
		main._update_button_states()
		_expect("license: is unavailable during %s" % flag, button.disabled)
		main.set(flag, false)
		main._update_button_states()
		_expect("license: becomes available again after %s" % flag, not button.disabled)
	main.layout.apply(true, Vector2(720, 1280))


func _close_license(main: Node2D) -> void:
	main.license_panel.close()
	main.license_panel._tween.custom_step(1.0)


func _check_license_panel(main: Node2D) -> void:
	var panel: LicensePanel = main.license_panel
	main.menu_button.pressed.emit()
	main.license_button.pressed.emit()
	_expect("license: opens the panel and closes the menu", panel.is_open and not main.layout.is_menu_open() and not main.history_backdrop.visible)
	_close_license(main)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = main.board.to_global(main.board.cell_to_position(2, 6))
	main._unhandled_input(click)
	_expect("license: a click selects a piece while the panel is closed", main.input_controller.holding_state() != null)
	main.license_button.pressed.emit()
	_expect("license: releases the selected piece", panel.is_open and main.input_controller.holding_state() == null)
	main._unhandled_input(click)
	_expect("license: ignores board input while open", main.input_controller.holding_state() == null)

	panel.rows[1].pressed.emit()
	for args: Array in [[false, Vector2(1600, 900)], [true, Vector2(720, 1280)]]:
		main.layout.apply(args[0], args[1])
		await _wait_frames(2)
		_expect("%s: license stays open and on screen when the orientation changes" % args[1], panel.is_open and panel.text_scroll.visible and panel.title_label.text == panel.rows[1].text and Rect2(Vector2.ZERO, args[1]).encloses(panel.panel.get_global_rect()))
	_close_license(main)

	main.game_dialogs.request_resign()
	main.license_button.pressed.emit()
	_expect("license: does not open over a dialog", main.common_dialog.is_open and not panel.is_open)
	main.common_dialog.no_button.pressed.emit()
	main.common_dialog._tween.custom_step(1.0)

	main.layout.apply(false, Vector2(1600, 900))
	var behind: Array[Control] = [main.button_container, main.actions, main.license_button, main.move_history_panel]
	main.license_button.pressed.emit()
	_expect("license: blocks focus from reaching the controls behind", behind.all(func(c: Control) -> bool: return c.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED))
	_close_license(main)
	_expect("license: returns focus to the controls after closing", behind.all(func(c: Control) -> bool: return c.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED))
	main.layout.set_history_open(true)
	_expect("license: cannot take focus while the move history is open", main.license_button.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED)
	main.layout.close_overlay()
	main.layout.apply(true, Vector2(720, 1280))


func _press_key(keycode: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event)
	await process_frame


func _check_license_keys(main: Node2D) -> void:
	var panel: LicensePanel = main.license_panel
	var pressed: Array[Button] = []
	var behind: Array[Button] = [main.undo_button, main.hint_button, main.history_button, main.menu_button, main.new_game_button, main.resign_button, main.license_button, main.move_history_panel.header]
	for args: Array in [[true, Vector2(720, 1280)], [false, Vector2(1600, 900)]]:
		main.layout.apply(args[0], args[1])
		for view: String in ["list", "notice"]:
			main.menu_button.disabled = false
			(main.menu_button if args[0] else main.license_button).grab_focus()
			main.license_button.pressed.emit()
			if view == "notice":
				panel.rows[1].pressed.emit()
			await _wait_frames(2)
			for button in behind:
				button.disabled = false
				button.pressed.connect(pressed.append.bind(button))
			await _press_key(KEY_ENTER)
			_expect("%s: Enter does not press the focused control behind the license %s" % [args[1], view], pressed.is_empty() and panel.is_open and panel.text_scroll.visible == (view == "notice"))
			panel.footer_button.grab_focus()
			var stays_inside := true
			for i in 9:
				await _press_key(KEY_TAB, i >= 3)
				var focused := root.gui_get_focus_owner()
				stays_inside = stays_inside and focused != null and panel.is_ancestor_of(focused)
			await _press_key(KEY_ENTER)
			_expect("%s: Tab and Enter stay inside the license %s" % [args[1], view], stays_inside and pressed.is_empty())
			for button in behind:
				button.pressed.disconnect(pressed.append.bind(button))
			pressed.clear()
			_close_license(main)
	main._update_button_states()
	main.layout.apply(true, Vector2(720, 1280))


func _check_license_touch(main: Node2D) -> void:
	var panel: LicensePanel = main.license_panel
	var pressed: Array[Button] = []
	var button: Button = main.history_button
	var record := pressed.append.bind(button)
	button.pressed.connect(record)
	main.license_button.pressed.emit()
	panel._tween.custom_step(1.0)
	await _wait_frames(2)
	main.win_rate_bar.hide()
	var target := panel.footer_button.get_global_rect().get_center()
	main.button_container.position += target - button.get_global_rect().get_center()
	await _touch(target)
	_expect("license: touching close closes the panel", not panel.is_open)
	_expect("license: touching close does not press the controls behind", pressed.is_empty() and not main.layout.is_history_open())
	panel._tween.custom_step(1.0)
	await _touch(target)
	_expect("license: the controls behind respond again after closing", pressed == [button])
	button.pressed.disconnect(record)
	main.win_rate_bar.show()
	main.layout.close_overlay()
	main.layout.apply(true, Vector2(720, 1280))


func _check_portrait_visibility(main: Node2D) -> void:
	_expect("portrait: lays out the piece stands horizontally", main.sente_piece_stand.is_horizontal and main.gote_piece_stand.is_horizontal)
	_expect("portrait: shows the move history button", main.history_button.visible)
	_expect("portrait: shows the last-move panel", main.last_move_panel.visible)
	_expect("portrait: lays out the buttons horizontally", not main.button_container.vertical)
	var text: String = main.last_move_label.text
	main.last_move_label.text = "123手目　▲同　成銀"
	_expect("portrait: last-move panel fits the longest move text within 318px", main.last_move_panel.get_combined_minimum_size().x <= 318.0)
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


func _check_overlay_touch(main: Node2D) -> void:
	var pressed: Array[Button] = []
	var buttons: Array[Node] = main.button_container.get_children()
	for button: Button in buttons:
		button.pressed.connect(func() -> void: pressed.append(button))
	var overlays := {
		"move history": main.layout.set_history_open,
		"menu": main.layout.set_menu_open,
	}
	for subject: String in overlays:
		for button: Button in buttons:
			overlays[subject].call(true)
			button.disabled = false
			pressed.clear()
			await _touch(button.get_global_rect().get_center())
			_expect("%s: closes when %s below the backdrop is touched" % [subject, button.name], not main.layout.is_history_open() and not main.layout.is_menu_open())
			_expect("%s: does not press %s below the backdrop when touched" % [subject, button.name], pressed.is_empty())
			main.layout.close_overlay()
	main.history_button.disabled = false
	pressed.clear()
	await _touch(main.history_button.get_global_rect().get_center())
	_expect("move history: opens when the move history button is touched", pressed == [main.history_button] and main.layout.is_history_open())
	main.layout.close_overlay()
	main._update_button_states()


func _touch(position: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * position
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait_frames(2)


func _check_history_scroll(main: Node2D) -> void:
	var panel: MoveHistoryPanel = main.move_history_panel
	var scroll := panel.history_scroll
	var record := MoveRecord.new(main.game_state.get_piece(2, 6), 2, 6, 2, 5)
	for i in range(60):
		panel.add_move(i + 1, record, null)
	for args: Array in [[true, Vector2(720, 1280), Vector2(720, 1400)], [false, Vector2(1600, 900), Vector2(1700, 900)]]:
		var orientation := "portrait" if args[0] else "landscape"
		main.layout.apply(args[0], args[1])
		main.layout.set_history_open(true)
		await _wait_frames(3)
		_expect("%s: opening the move history scrolls to the latest move" % orientation, scroll.scroll_vertical > 0)
		scroll.scroll_vertical = 0
		main.layout.apply(args[0], args[2])
		await _wait_frames(3)
		_expect("%s: resizing keeps the scroll position of the move history" % orientation, scroll.scroll_vertical == 0)
		main.layout.close_overlay()
		await _wait_frames(3)
	_expect("landscape: closing the move history returns the preview to the latest move", scroll.scroll_vertical > 0)
	main.layout.apply(true, Vector2(720, 1280))
	scroll.scroll_vertical = 0
	main.layout.apply(false, Vector2(1600, 900))
	await _wait_frames(3)
	_expect("back to landscape: scrolls the preview to the latest move", scroll.scroll_vertical > 0)
	for i in range(60):
		panel.remove_last_move()
	main.layout.apply(true, Vector2(720, 1280))


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _check_scene_positions(scene: PackedScene) -> void:
	var main: Node2D = scene.instantiate()
	var names: Array[String] = ["Board", "SentePieceStand", "GotePieceStand", "SenteTurnCard", "GoteTurnCard", "MoveHistoryPanel", "ButtonContainer", "Actions", "WinRateBar"]
	var expected := {}
	for i in names.size():
		var node := main.get_node(names[i])
		node.position += Vector2(i + 1, -i - 1)
		expected[names[i]] = node.position
	var board_scale := Vector2.ONE * 1.05
	main.get_node("Board").scale = board_scale
	var bar_size := Vector2(700, 50)
	main.get_node("WinRateBar").size = bar_size
	main.get_node("Actions").add_theme_constant_override("separation", 22)
	root.add_child(main)
	await process_frame
	main.layout.apply(true, Vector2(720, 1280))
	main.layout.apply(false, Vector2(1600, 900))
	for node_name in names:
		_expect("landscape: keeps the scene position of %s" % node_name, main.get_node(node_name).position.is_equal_approx(expected[node_name]))
	_expect("landscape: keeps the scene scale of the board", main.board.scale.is_equal_approx(board_scale))
	_expect("landscape: keeps the scene size of the win-rate bar", main.win_rate_bar.size == bar_size)
	_expect("landscape: keeps the scene separation of the actions", main.actions.get_theme_constant("separation") == 22)
	main.layout.set_checked_side(true)
	var seal: CheckSeal = main.board._check_seal
	_expect("landscape: anchors gote's mark to the edited far stand", seal.global_position.is_equal_approx(expected.GotePieceStand + Vector2(159, 242)))
	main.layout.set_flipped(true)
	_expect("landscape: follows the same player to the edited near stand when flipped", seal.global_position.is_equal_approx(expected.SentePieceStand + Vector2(159, -64)))
	main.queue_free()
	await _wait_frames(3)


func _check_flipped_layout(main: Node2D, snapshot: Dictionary) -> void:
	main.layout.apply(false, Vector2(1600, 900))
	main.layout.set_flipped(true)
	_expect("landscape: swaps the sente and gote piece stand positions when flipped", main.sente_piece_stand.position == snapshot.gote_stand and main.gote_piece_stand.position == snapshot.sente_stand)
	_expect("landscape: swaps the sente and gote turn card positions when flipped", main.sente_turn_card.position == snapshot.gote_card and main.gote_turn_card.position == snapshot.sente_card)
	main.layout.apply(true, Vector2(720, 1280))
	_expect("portrait: places the sente piece stand above the board when flipped", main.sente_piece_stand.position.y < main.board.position.y)
	_expect("portrait: places the gote piece stand below the board when flipped", main.gote_piece_stand.position.y > main.board.position.y)
	_expect("portrait: places the sente turn card above the gote turn card when flipped", main.sente_turn_card.position.y < main.gote_turn_card.position.y)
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
		_check_cover(main, size)
		_check_cell_input(main)
		_expect("%s: button hit area shifts to the center as well" % size, main.button_container.get_global_rect().position == Vector2(81, 570) + offset)


func _check_cell_input(main: Node2D) -> void:
	var event := InputEventMouseButton.new()
	var correct := 0
	for row in 9:
		for col in 9:
			event.position = main.board.to_global(main.board.cell_to_position(col, row))
			if main._tap_coord(event) == Vector2i(col, row):
				correct += 1
	_expect("board input: all 81 square centers map to the correct cell", correct == 81)
	event.position = main.board.surface_rect().position + Vector2(5, 5)
	_expect("board input: the wooden rim is outside the grid", main._tap_coord(event) == InputController.OUTSIDE)


func _check_cover(main: Node2D, size: Vector2) -> void:
	var wood: TextureRect = main.background._wood
	_expect("%s: wood matches screen orientation" % size, wood.texture == (Background.PHONE_TABLE if size.y > size.x else Background.TABLE))
	var aspect := wood.texture.get_size().aspect()
	_expect("%s: wood covers the entire screen" % size, wood.get_rect().grow(0.01).encloses(Rect2(Vector2.ZERO, size)))
	_expect("%s: wood preserves its aspect ratio" % size, is_equal_approx(wood.size.aspect(), aspect))
	_expect("%s: shade matches the viewport" % size, main.background._shade.size == size)
	var shade: GradientTexture2D = main.background._shade.texture
	var middle := shade.gradient.sample(0.5).a
	if size.y > size.x:
		_expect("%s: darkens the area behind the opponent's status" % size, shade.gradient.sample(0.08).a > middle)
	else:
		_expect("%s: keeps the wood subdued beside the board" % size, middle > 0.5)
		_expect("%s: shades both edges more than the middle" % size, shade.gradient.sample(0.0).a > middle and shade.gradient.sample(1.0).a > middle)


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
	_expect("background: draws behind the board", background.layer == -1)
	_expect("background: wood and shading ignore mouse input", background._wood.mouse_filter == Control.MOUSE_FILTER_IGNORE and background._shade.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_expect("background: samples the wood surface with mipmaps", background._wood.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_check_cover(main, Vector2(1600, 900))
	var clear_color: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	_expect("background: window clears to dark brown", clear_color.is_equal_approx(Color("0c0704")))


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
	_expect("landscape: button container sits at (81, 570) and is 282px wide", buttons.position == Vector2(81, 570) and buttons.size.x == 282.0)
	_expect("landscape: button container fits between the two turn cards", buttons.position.y >= gote_card.end.y and buttons.end.y <= sente_card.position.y)
	_expect("landscape: turn cards measure 314x60", gote_card.size == Vector2(314, 60) and sente_card.size == Vector2(314, 60))
	_expect("landscape: gote turn card does not overlap the gote piece stand", not gote_card.intersects(Rect2(main.gote_piece_stand.position, main.gote_piece_stand.get_stand_size())))
	_expect("landscape: board fills a 756px square", main.board.surface_rect().is_equal_approx(Rect2(422, 41, 756, 756)))
	_expect("landscape: makes room beside each icon", main.undo_button.icon != null and main.undo_button.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT and main.hint_button.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT)
	_expect("landscape: the license button is quieter than the actions", main.license_button.theme_type_variation == &"QuietButton" and main.license_button.get_theme_font_size("font_size") < main.new_game_button.get_theme_font_size("font_size"))
	var history: MoveHistoryPanel = main.move_history_panel
	var compact_size := history.size
	history.header.pressed.emit()
	_expect("landscape: the heading opens the expanded game record", main.layout.is_history_open() and history.size.x > compact_size.x and history.size.y < compact_size.y and main.history_backdrop.visible)
	history.header.pressed.emit()
	_expect("landscape: the heading closes back to the six-row preview", not main.layout.is_history_open() and history.visible and history.size == compact_size)
	_expect("landscape: hides the last-move panel", not main.last_move_panel.visible)
	_expect("landscape: expands the visible area on non-16:9 screens", root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)

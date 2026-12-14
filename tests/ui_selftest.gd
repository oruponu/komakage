extends SceneTree


const ROW_CHOICE_COUNTS = [2, 2, 3]


var _failures := 0


func _initialize() -> void:
	_check_theme_images()
	_check_theme()
	await _check_choice_button()
	await _check_dialog()
	await _check_dialog_motion()
	await _check_win_rate_bar()
	await _check_turn_card()

	print("== ui_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _near(a: Color, b: Color) -> bool:
	var tolerance := 1.5 / 255.0
	return absf(a.r - b.r) <= tolerance and absf(a.g - b.g) <= tolerance and absf(a.b - b.b) <= tolerance and absf(a.a - b.a) <= tolerance


func _check_theme_images() -> void:
	var frame := WaTheme.frame_image(WaTheme.SUMI)
	_expect("ink panel: fills the center with ink", _near(frame.get_pixel(12, 12), WaTheme.SUMI))
	_expect("ink panel: draws a washi-colored rule 7px inside the outer edge", _near(frame.get_pixel(12, 7), WaTheme.SUMI.blend(Color(WaTheme.WASHI, 0.25))))
	_expect("ink panel: leaves the corners transparent", frame.get_pixel(0, 0).a == 0.0)

	var top := Color("403832")
	var bottom := Color("2b2622")
	var highlight := Color("fbf8f033")
	var button := WaTheme.button_image(top, bottom, WaTheme.SUMI_EDGE, highlight, false)
	_expect("wooden button: draws the face as a top-to-bottom gradient", _near(button.get_pixel(12, 20), top.lerp(bottom, 20.0 / 35.0)))
	_expect("wooden button: draws a highlight along the top edge", _near(button.get_pixel(12, 0), top.blend(highlight)))
	_expect("wooden button: draws a 6px-thick edge below the face", _near(button.get_pixel(12, 36), WaTheme.SUMI_EDGE) and _near(button.get_pixel(12, 41), WaTheme.SUMI_EDGE))
	_expect("wooden button: draws a faint shadow below the edge", button.get_pixel(12, 43).a > 0.0 and button.get_pixel(12, 43).a < 0.41)
	_expect("wooden button: leaves the corners transparent", button.get_pixel(0, 0).a == 0.0)
	var pressed := WaTheme.button_image(top, bottom, WaTheme.SUMI_EDGE, highlight, true)
	_expect("wooden button: leaves the top 6px empty when pressed", pressed.get_pixel(12, 2).a == 0.0)
	_expect("wooden button: draws no edge or shadow when pressed", not _near(pressed.get_pixel(12, 38), WaTheme.SUMI_EDGE) and pressed.get_pixel(12, 44).a == 0.0)


func _check_theme() -> void:
	var theme := WaTheme.create()
	_expect("theme: defines the vermilion DangerButton as a Button variation", theme.get_type_variation_base(&"DangerButton") == &"Button")
	_expect("theme: defines the lighter-ink DialogButton as a Button variation", theme.get_type_variation_base(&"DialogButton") == &"Button")
	var dialog_normal = theme.get_stylebox(&"normal", &"DialogButton")
	var dialog_hover = theme.get_stylebox(&"hover", &"DialogButton")
	_expect("wooden button: draws the DialogButton face in one shade lighter ink", dialog_normal is StyleBoxTexture and _near(dialog_normal.texture.get_image().get_pixel(12, 20), Color("5e544b").lerp(Color("463e37"), 20.0 / 35.0)))
	_expect("wooden button: lightens the DialogButton face on hover", dialog_hover is StyleBoxTexture and _near(dialog_hover.texture.get_image().get_pixel(12, 20), Color("6a5f55").lerp(Color("524840"), 20.0 / 35.0)))
	_expect("wooden button: draws the DialogButton edge in dark ink too", dialog_normal is StyleBoxTexture and _near(dialog_normal.texture.get_image().get_pixel(12, 38), WaTheme.SUMI_EDGE))
	_expect("theme: defines TurnCard as a PanelContainer variation", theme.get_type_variation_base(&"TurnCard") == &"PanelContainer")
	_expect("theme: sets no default font", not theme.has_default_font())
	var normal: StyleBoxTexture = theme.get_stylebox(&"normal", &"Button")
	var disabled: StyleBoxTexture = theme.get_stylebox(&"disabled", &"Button")
	var pressed_box: StyleBoxTexture = theme.get_stylebox(&"pressed", &"Button")
	_expect("wooden button: keeps the margins and image size when disabled", disabled.get_minimum_size() == normal.get_minimum_size() and disabled.texture.get_size() == normal.texture.get_size())
	_expect("wooden button: shifts the text down 6px when pressed", pressed_box.content_margin_top == normal.content_margin_top + 6.0 and pressed_box.content_margin_bottom == normal.content_margin_bottom - 6.0)
	_expect("wooden button: draws disabled text in dark washi color", theme.get_color(&"font_disabled_color", &"Button").is_equal_approx(WaTheme.DISABLED_TEXT))
	_expect("theme: draws label text in washi color", theme.get_color(&"font_color", &"Label").is_equal_approx(WaTheme.WASHI))
	var focus: StyleBoxFlat = theme.get_stylebox(&"focus", &"Button")
	_expect("wooden button: shows focus as a 2px outline without changing the margins", not focus.draw_center and focus.border_width_top == 2 and focus.get_minimum_size() == Vector2.ZERO)


func _check_dialog() -> void:
	var dialog: CommonDialog = load("res://scenes/ui/common_dialog.tscn").instantiate()
	root.add_child(dialog)
	await process_frame
	var dialogs := GameDialogs.new(dialog)

	var gote_player := MatchSettings.new()
	gote_player.player_is_gote = true
	var two_player := MatchSettings.new()
	two_player.opponent = MatchSettings.Opponent.HUMAN
	_expect("dialog: describes a checkmate win against the AI", GameDialogs.format_result(30, GameEnding.Type.CHECKMATE, false, "△４九龍", gote_player) == "30手目 △４九龍で詰み\nあなたの勝ち")
	_expect("dialog: describes a checkmate loss against the AI without the padding space after the same-square mark", GameDialogs.format_result(30, GameEnding.Type.CHECKMATE, true, "▲同　龍", gote_player) == "30手目 ▲同龍で詰み\nあなたの負け")
	_expect("dialog: names the winner of a two-player resignation", GameDialogs.format_result(30, GameEnding.Type.RESIGNATION, false, "", two_player) == "30手で先手の投了\n後手の勝ち")
	_expect("dialog: describes sennichite as a draw", GameDialogs.format_result(30, GameEnding.Type.SENNICHITE, false, "", gote_player) == "30手で千日手\n引き分け")
	_expect("dialog: names the side that broke the perpetual check rule", GameDialogs.format_result(30, GameEnding.Type.PERPETUAL_CHECK, false, "", two_player) == "30手で連続王手の千日手（先手の反則）\n後手の勝ち")

	dialogs.request_resign()
	_expect("dialog: uses DangerButton for the Yes button when asking whether to resign", dialog.yes_button.theme_type_variation == &"DangerButton")
	_expect("dialog: uses DialogButton for the No button when asking whether to resign", dialog.no_button.theme_type_variation == &"DialogButton")
	dialog._on_no_pressed()
	var yes_header := Control.new()
	var no_header := Control.new()
	dialog.ask_user_with_button_headers("成りますか？", "成る", "成らない", yes_header, no_header)
	await process_frame
	_expect("dialog: puts the Yes header right above the Yes button", dialog.yes_header_slot.get_child(0) == yes_header and is_equal_approx(dialog.yes_header_slot.get_global_rect().get_center().x, dialog.yes_button.get_global_rect().get_center().x))
	_expect("dialog: puts the No header right above the No button", dialog.no_header_slot.get_child(0) == no_header and is_equal_approx(dialog.no_header_slot.get_global_rect().get_center().x, dialog.no_button.get_global_rect().get_center().x))
	_expect("dialog: places the headers above the buttons", dialog.yes_header_slot.get_global_rect().end.y <= dialog.yes_button.get_global_rect().position.y)
	dialog._on_no_pressed()
	dialog.ask_user_with_button_headers("成りますか？", "成る", "この文言はボタンの最小幅より長い", Control.new(), Control.new())
	await process_frame
	_expect("dialog: keeps the No header centered above a button widened by its new text", is_equal_approx(dialog.no_header_slot.get_global_rect().get_center().x, dialog.no_button.get_global_rect().get_center().x))
	dialog._on_no_pressed()
	dialogs.request_resign()
	await process_frame
	_expect("dialog: hides the button headers in a dialog without them", not dialog.yes_header_slot.is_visible_in_tree() and dialog.yes_header_slot.get_child_count() == 0 and dialog.no_header_slot.get_child_count() == 0)
	dialog._on_no_pressed()
	dialogs.request_promotion(PieceState.new(PieceState.Type.BISHOP, true, 7, 1))
	await process_frame
	var stay_preview: PiecePreview = dialog.no_header_slot.get_child(0)
	var promote_preview: PiecePreview = dialog.yes_header_slot.get_child(0)
	_expect("promotion dialog: shows the unpromoted piece face up above the No button", stay_preview.body.front_label.text == "角" and not stay_preview.body.shows_back())
	_expect("promotion dialog: shows the promoted piece back up above the Yes button", promote_preview.body.back_label.text == "馬" and promote_preview.body.shows_back())
	_expect("promotion dialog: shows a gote piece upright", stay_preview.body.global_basis.z.z > 0.0 and promote_preview.body.global_basis.z.z > 0.0)
	var preview_square := Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
	_expect("promotion dialog: fits the 3D preview in a grid-sized square", stay_preview.get_child(1).size == preview_square and promote_preview.get_child(1).size == preview_square)
	_expect("dialog: reverts the Yes button to DialogButton when next asking whether to promote", dialog.yes_button.theme_type_variation == &"DialogButton")
	_expect("dialog: uses DialogButton for the No button too when asking whether to promote", dialog.no_button.theme_type_variation == &"DialogButton")
	dialog._on_yes_pressed()
	dialogs.request_checkmate(false)
	_expect("dialog: uses DangerButton for the Yes button when checkmated", dialog.yes_button.theme_type_variation == &"DangerButton")
	dialog._on_no_pressed()
	dialog.overlay.theme = WaTheme.create()
	dialog.set_min_button_height(96.0)
	var current := MatchSettings.new()
	current.ai_level = AiLevel.Level.NORMAL
	var chosen := [null]
	var ask_new_game := func() -> void: chosen[0] = await dialogs.request_new_game(current)
	ask_new_game.call()
	_expect("choice button: draws selected underlines fully extended right after the dialog opens", dialog.choice_button(0, 0).underline_ratio == 1.0 and dialog.choice_button(1, 0).underline_ratio == 1.0 and dialog.choice_button(2, 1).underline_ratio == 1.0)
	_expect("choice button: draws no underline for unselected words right after the dialog opens", dialog.choice_button(0, 1).underline_ratio == 0.0 and dialog.choice_button(1, 1).underline_ratio == 0.0 and dialog.choice_button(2, 0).underline_ratio == 0.0 and dialog.choice_button(2, 2).underline_ratio == 0.0)
	var names := func(row: int, count: int) -> Array: return range(count).map(func(i: int) -> String: return dialog.choice_button(row, i).text)
	var choice_buttons: Array[Button] = [dialog.choice_button(0, 0), dialog.choice_button(0, 1), dialog.choice_button(1, 0), dialog.choice_button(1, 1), dialog.choice_button(2, 0), dialog.choice_button(2, 1), dialog.choice_button(2, 2)]
	dialog.set_min_button_height(80.0)
	await process_frame
	_expect("choice button: keeps the 56px minimum height when the Yes/No minimum height changes", dialog.choice_button(1, 0).custom_minimum_size.y == 56.0)
	_expect("choice button: aligns the left edges of the first choice in each row", is_equal_approx(dialog.choice_button(0, 0).global_position.x, dialog.choice_button(1, 0).global_position.x) and is_equal_approx(dialog.choice_button(1, 0).global_position.x, dialog.choice_button(2, 0).global_position.x))
	_expect("dialog: uses DangerButton for the Start button for a new game", dialog.yes_button.theme_type_variation == &"DangerButton")
	_expect("dialog: sets the new-game message and the Start and No button texts", dialog.message_label.text == "対局をはじめますか？" and dialog.yes_button.text == "はじめる" and dialog.no_button.text == "はじめない")
	_expect("dialog: shows vs-AI and two-player modes in that order in row 1 for a new game", names.call(0, 2) == ["AIと対局", "ふたりで対局"] and _row_shown(dialog, 0))
	_expect("dialog: shows sente and gote in that order in row 2 for a new game", names.call(1, 2) == ["先手", "後手"] and _row_shown(dialog, 1))
	_expect("dialog: shows strong, normal and weak levels in that order in row 3 for a new game", names.call(2, 3) == ["つよい", "ふつう", "よわい"] and _row_shown(dialog, 2))
	_expect("dialog: presses the mode, side and strength buttons given as arguments for a new game", dialog.choice_button(0, 0).button_pressed and dialog.choice_button(1, 0).button_pressed and dialog.choice_button(2, 1).button_pressed)
	var panel: Control = dialog.message_label.get_parent().get_parent()
	_expect("dialog: fits within the 720px portrait width with all three rows shown", panel.get_combined_minimum_size().x <= 720.0)
	_expect("row heading: shows mode, side and strength from row 1 down", [0, 1, 2].map(func(r: int) -> String: return dialog.choice_row_label(r).text) == ["対局", "先後", "強さ"])
	_expect("row heading: uses a 20px font size", dialog.choice_row_label(0).get_theme_font_size(&"font_size") == 20)
	_expect("row heading: ignores input", dialog.choice_row_label(0).mouse_filter == Control.MOUSE_FILTER_IGNORE)
	await process_frame
	dialog._tween.custom_step(1.0)
	var buttons_y := [dialog.yes_button.global_position.y, dialog.no_button.global_position.y]
	var panel_height := panel.size.y
	dialog.choice_button(0, 1).button_pressed = true
	_expect("dialog: makes the side and strength rows transparent and inert when two-player is pressed", _row_hidden(dialog, 1) and _row_hidden(dialog, 2))
	await process_frame
	_expect("dialog: keeps the Start and No buttons in place when those rows turn transparent", [dialog.yes_button.global_position.y, dialog.no_button.global_position.y] == buttons_y)
	_expect("dialog: keeps its height when the side and strength rows turn transparent", panel.size.y == panel_height)
	var note := dialog.choice_row_note(1)
	_expect("dialog: notes that two players take turns on the same screen in the side row for two-player", note.is_visible_in_tree() and note.text == "同じ画面で交互に指します")
	_expect("dialog: aligns the two-player note with the left edge of the choice buttons", is_equal_approx(note.global_position.x, dialog.choice_button(1, 0).global_position.x))
	_expect("dialog: shows no note in the strength row for two-player", not dialog.choice_row_note(2).is_visible_in_tree())
	dialog.choice_button(0, 0).button_pressed = true
	_expect("dialog: makes the side and strength rows opaque and interactive when vs-AI is pressed", _row_shown(dialog, 1) and _row_shown(dialog, 2))
	_expect("dialog: hides the two-player note when vs-AI is pressed", not dialog.choice_row_note(1).is_visible_in_tree())
	await process_frame
	_expect("dialog: keeps its height when the side and strength rows turn opaque again", panel.size.y == panel_height)
	dialog.choice_button(0, 1).button_pressed = true
	_expect("dialog: makes the side and strength rows transparent and inert again on two-player re-press", _row_hidden(dialog, 1) and _row_hidden(dialog, 2))
	dialog.choice_button(0, 0).button_pressed = true
	_expect("dialog: makes the side and strength rows opaque and interactive again on vs-AI re-press", _row_shown(dialog, 1) and _row_shown(dialog, 2))
	dialog.choice_button(1, 1).button_pressed = true
	dialog.choice_button(2, 2).button_pressed = true
	_expect("dialog: allows only one pressed choice button per row", not dialog.choice_button(1, 0).button_pressed and not dialog.choice_button(2, 1).button_pressed and dialog.choice_button(0, 0).button_pressed)
	dialog._on_yes_pressed()
	await process_frame
	_expect("dialog: returns the chosen mode, side and strength when Start is pressed", chosen[0].opponent == MatchSettings.Opponent.AI and chosen[0].player_is_gote and chosen[0].ai_level == AiLevel.Level.WEAK)
	_expect("dialog: leaves the settings given as arguments unchanged when Start is pressed", not current.player_is_gote and current.ai_level == AiLevel.Level.NORMAL)

	ask_new_game.call()
	dialog.choice_button(1, 1).button_pressed = true
	dialog.choice_button(0, 1).button_pressed = true
	dialog.choice_button(0, 1)._tween.custom_step(0.05)
	dialog.choice_button(0, 0)._tween.custom_step(0.05)
	_expect("choice button: keeps both underlines between zero and full width while switching modes", dialog.choice_button(0, 1).underline_ratio > 0.0 and dialog.choice_button(0, 1).underline_ratio < 1.0 and dialog.choice_button(0, 0).underline_ratio > 0.0 and dialog.choice_button(0, 0).underline_ratio < 1.0)
	dialog._on_yes_pressed()
	await process_frame
	_expect("dialog: returns the argument side and strength, not the hidden rows, on two-player Start", chosen[0].opponent == MatchSettings.Opponent.HUMAN and not chosen[0].player_is_gote and chosen[0].ai_level == AiLevel.Level.NORMAL)

	current.opponent = MatchSettings.Opponent.HUMAN
	ask_new_game.call()
	_expect("choice button: extends the selected underline and clears others when reopened mid-motion", dialog.choice_button(0, 1).underline_ratio == 1.0 and dialog.choice_button(0, 0).underline_ratio == 0.0)
	_expect("choice button: stops the underline motion when reopened mid-motion", dialog.choice_button(0, 1)._tween == null and dialog.choice_button(0, 0)._tween == null)
	await create_timer(0.3).timeout
	_expect("choice button: keeps the underline widths over time after being reopened mid-motion", dialog.choice_button(0, 1).underline_ratio == 1.0 and dialog.choice_button(0, 0).underline_ratio == 0.0)
	_expect("dialog: presses two-player when the mode given as an argument is two-player", dialog.choice_button(0, 1).button_pressed)
	_expect("dialog: makes the side and strength rows transparent and inert for a two-player argument", _row_hidden(dialog, 1) and _row_hidden(dialog, 2))
	_expect("dialog: shows the two-player note when opened with two-player as the argument", dialog.choice_row_note(1).is_visible_in_tree())
	dialog._on_no_pressed()
	await process_frame
	_expect("dialog: returns null when the No button is pressed", chosen[0] == null)

	current.opponent = MatchSettings.Opponent.AI
	ask_new_game.call()
	dialog._on_no_pressed()
	await process_frame
	dialogs.request_resign()
	_expect("dialog: hides the choice buttons when asking anything else", choice_buttons.all(func(b: Button) -> bool: return not b.is_visible_in_tree()))
	_expect("dialog: shows no note when asking anything else", not dialog.choice_row_note(1).is_visible_in_tree())
	dialog._on_no_pressed()

	dialog.queue_free()
	await process_frame


func _check_dialog_motion() -> void:
	var dialog: CommonDialog = load("res://scenes/ui/common_dialog.tscn").instantiate()
	root.add_child(dialog)
	await process_frame
	var answers: Array[bool] = []
	var ask := func() -> void: answers.append(await dialog.ask_user("成りますか？", "成る", "成らない"))
	ask.call()
	_expect("dialog: opens with a transparent panel and overlay and the panel at 0.96 scale", dialog.is_open and dialog.visible and dialog.overlay.modulate.a == 0.0 and dialog.panel.scale == Vector2.ONE * CommonDialog.OPEN_SCALE)
	_expect("dialog: scales the panel around its center", dialog.panel.pivot_offset == dialog.panel.size / 2.0)
	dialog._tween.custom_step(CommonDialog.OPEN_SEC)
	_expect("dialog: makes the panel and overlay opaque and restores the panel scale in 0.15 s", dialog.overlay.modulate.a == 1.0 and dialog.panel.scale == Vector2.ONE)
	dialog._on_yes_pressed()
	_expect("dialog: returns the result before fully closing when the Yes button is pressed", answers == [true])
	_expect("dialog: stays visible and ignores input while closing", dialog.visible and not dialog.is_open and dialog.overlay.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED)
	dialog._on_yes_pressed()
	dialog._on_no_pressed()
	_expect("dialog: does not return a result again when Yes or No is pressed while closing", answers == [true])
	dialog._tween.custom_step(CommonDialog.CLOSE_SEC)
	_expect("dialog: makes the panel and overlay transparent and hides in 0.1 s", dialog.overlay.modulate.a == 0.0 and not dialog.visible)

	ask.call()
	dialog._on_no_pressed()
	ask.call()
	dialog._tween.custom_step(1.0)
	_expect("dialog: restores opacity and input without hiding when reopened while closing", dialog.visible and dialog.is_open and dialog.overlay.modulate.a == 1.0 and dialog.overlay.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED)
	dialog._on_yes_pressed()
	dialog._tween.custom_step(1.0)
	ask.call()
	dialog._on_yes_pressed()
	_expect("dialog: returns the result when the Yes button is pressed while opening", answers == [true, false, true, true])
	dialog._tween.custom_step(1.0)

	var choices := [null]
	var ask_choices := func() -> void: choices[0] = await dialog.ask_user_with_choices("対局をはじめますか？", ["対局"], [["AIと対局", "ふたりで対局"]], [0], "はじめる", "はじめない")
	ask_choices.call()
	dialog._tween.custom_step(1.0)
	dialog._on_yes_pressed()
	_expect("dialog: keeps the choice buttons visible while closing", choices[0] == [0] and dialog.choice_button(0, 0).is_visible_in_tree())
	dialog._tween.custom_step(1.0)
	dialog.queue_free()
	await process_frame


func _row_buttons(dialog: CommonDialog, row: int) -> Array:
	return range(ROW_CHOICE_COUNTS[row]).map(func(i: int) -> Button: return dialog.choice_button(row, i))


func _row_shown(dialog: CommonDialog, row: int) -> bool:
	var buttons := _row_buttons(dialog, row)
	return buttons[0].get_parent().modulate.a == 1.0 and dialog.choice_row_label(row).modulate.a == 1.0 and buttons.all(func(b: Button) -> bool: return b.mouse_filter == Control.MOUSE_FILTER_STOP and b.is_visible_in_tree())


func _row_hidden(dialog: CommonDialog, row: int) -> bool:
	var buttons := _row_buttons(dialog, row)
	return buttons[0].get_parent().modulate.a == 0.0 and dialog.choice_row_label(row).modulate.a == 0.0 and buttons.all(func(b: Button) -> bool: return b.mouse_filter == Control.MOUSE_FILTER_IGNORE and b.is_visible_in_tree())


func _check_choice_button() -> void:
	var holder := Control.new()
	holder.theme = WaTheme.create()
	root.add_child(holder)
	var longest := ChoiceButton.new()
	longest.text = "ふたりで対局"
	holder.add_child(longest)
	var shortest := ChoiceButton.new()
	shortest.text = "先手"
	holder.add_child(shortest)
	await process_frame
	_expect("choice button: draws no frame or background", shortest.get_theme_stylebox(&"normal") is StyleBoxEmpty and shortest.get_theme_stylebox(&"pressed") is StyleBoxEmpty and shortest.get_theme_stylebox(&"hover") is StyleBoxEmpty)
	_expect("choice button: uses a 24px font size", shortest.get_theme_font_size(&"font_size") == 24)
	_expect("choice button: draws unselected words in pale washi color", shortest.get_theme_color(&"font_color") == Color("a59b90"))
	_expect("choice button: draws the selected word in washi color", shortest.get_theme_color(&"font_pressed_color") == Color("fbf8f0"))
	_expect("choice button: takes no keyboard focus", shortest.focus_mode == Control.FOCUS_NONE)
	_expect("choice button: has a hit area at least 56px wide and tall", shortest.size.x >= 56.0 and shortest.size.y >= 56.0)
	var font := longest.get_theme_font(&"font")
	var text_width := font.get_string_size(longest.text, HORIZONTAL_ALIGNMENT_LEFT, -1, longest.get_theme_font_size(&"font_size")).x
	var line: Rect2 = longest.underline_rect()
	_expect("choice button: draws the underline as wide as the word and 3px thick", is_equal_approx(line.size.x, text_width) and line.size.y == 3.0)
	_expect("choice button: draws the underline below the text within the hit area", line.position.y > longest.size.y / 2.0 and line.end.y <= longest.size.y and line.position.x >= 0.0 and line.end.x <= longest.size.x)
	_expect("choice button: grows the underline in 0.15 s and shrinks it in 0.1 s", ChoiceButton.GROW_SEC == 0.15 and ChoiceButton.SHRINK_SEC == 0.1)
	_expect("motion_sec: scales the time to full or zero width by the remaining width", ChoiceButton.motion_sec(0.0, true) == 0.15 and ChoiceButton.motion_sec(1.0, false) == 0.1 and is_equal_approx(ChoiceButton.motion_sec(0.5, true), 0.075) and is_equal_approx(ChoiceButton.motion_sec(0.5, false), 0.05))
	var group := ButtonGroup.new()
	var a := ChoiceButton.new()
	a.text = "先手"
	a.button_group = group
	holder.add_child(a)
	var b := ChoiceButton.new()
	b.text = "後手"
	b.button_group = group
	holder.add_child(b)
	await process_frame
	a.button_pressed = true
	a.snap_underline()
	b.snap_underline()
	_expect("snap_underline: fully extends the selected underline and clears the others", a.underline_ratio == 1.0 and b.underline_ratio == 0.0)
	b.button_pressed = true
	_expect("choice button: does not fully extend the underline right after a press", b.underline_ratio < 1.0)
	a._tween.custom_step(0.05)
	var shrinking := a.underline_ratio
	a.button_pressed = true
	var restarted := a.underline_ratio
	a._tween.custom_step(0.01)
	_expect("choice button: regrows from the current width when re-pressed while shrinking", shrinking > 0.0 and shrinking < 1.0 and restarted == shrinking and a.underline_ratio > restarted)
	await create_timer(0.3).timeout
	_expect("choice button: extends the underline to the word width when pressed", a.underline_ratio == 1.0)
	_expect("choice button: clears the underline when another word is pressed", b.underline_ratio == 0.0)
	a.underline_ratio = 0.5
	var full: Rect2 = a.underline_rect()
	var half: Rect2 = a.drawn_underline_rect()
	_expect("choice button: draws a partial underline centered on the word", is_equal_approx(half.get_center().x, full.get_center().x) and is_equal_approx(half.size.x, full.size.x * 0.5) and half.position.y == full.position.y)
	holder.queue_free()
	var bare := ChoiceButton.new()
	bare.text = "先手"
	_expect("choice button: computes the underline position before a theme is set", bare.underline_rect().size.y == 3.0)
	bare.free()
	await process_frame


func _check_win_rate_bar() -> void:
	root.get_node("GameConfig").save_path = ""
	var main: Node2D = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame

	var bar: WinRateBar = main.win_rate_bar
	var bar_area := bar.get_node("LayoutContainer/MarginContainer/BarArea")
	_expect("win-rate bar: draws the sente side of the bar in washi color", bar_area.get_node("SenteBar").color.is_equal_approx(WaTheme.WASHI))
	_expect("win-rate bar: draws the gote side of the bar in grayish ink", bar_area.get_node("GoteBackground").color.is_equal_approx(WaTheme.GOTE_RATE))
	_expect("win-rate bar: lays an input-ignoring ink panel underneath", bar.get_node_or_null("Frame") is Panel and bar.get_node("Frame").mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var outline := bar_area.get_node_or_null("BarOutline") as ReferenceRect
	_expect("win-rate bar: outlines the bar with a thin washi-colored border", outline != null and not outline.editor_only and outline.border_color.is_equal_approx(WaTheme.RULE) and outline.border_width == 1.0)
	_expect("win-rate bar: is 675x48", bar.size == Vector2(675, 48))
	_expect("win-rate bar: draws the value text in washi color", bar.sente_value_label.label_settings.font_color.is_equal_approx(WaTheme.WASHI) and bar.gote_value_label.label_settings.font_color.is_equal_approx(WaTheme.WASHI))
	_expect("win-rate bar: assigns a theme", bar.theme != null)
	main.engine_worker.stop()
	bar.update_bar(0.8, true)
	_expect("win-rate bar: shows the value and the bar at once when immediate", bar.sente_value_label.text == "80" and bar.gote_value_label.text == "20" and is_equal_approx(bar.sente_bar.anchor_right, 0.8))
	bar.update_bar(0.2)
	bar._tween.custom_step(0.1)
	var shown := int(bar.sente_value_label.text)
	_expect("win-rate bar: moves the number along with the bar mid-animation", shown < 80 and shown > 20 and absf(bar.sente_bar.anchor_right - bar.displayed_rate) < 0.001 and shown == int(bar.displayed_rate * 100))
	_expect("win-rate bar: keeps the two numbers summing to 100 mid-animation", int(bar.sente_value_label.text) + int(bar.gote_value_label.text) == 100)
	bar.update_bar(0.6)
	_expect("win-rate bar: restarts from the shown value when a new value arrives mid-animation", int(bar.sente_value_label.text) == shown)
	bar._tween.custom_step(1.0)
	_expect("win-rate bar: ends at the latest value", bar.sente_value_label.text == "60" and is_equal_approx(bar.sente_bar.anchor_right, 0.6))
	bar.update_bar(0.3)
	bar.update_bar(0.9, true)
	await create_timer(0.6).timeout
	_expect("win-rate bar: is not overwritten by an earlier animation after an immediate update", bar.sente_value_label.text == "90")
	bar.update_bar(0.001, true)
	_expect("win-rate bar: shows at least 1 for a sente win rate above zero", bar.sente_value_label.text == "1" and bar.gote_value_label.text == "99")

	main.queue_free()
	await process_frame


func _check_turn_card() -> void:
	var card_script: GDScript = load("res://scripts/ui/turn_card.gd")
	var theme := WaTheme.create()

	var sente = card_script.new()
	sente.is_gote = false
	sente.theme = theme
	root.add_child(sente)
	await process_frame
	_expect("turn card: shows the sente seal and the human player's name for sente", sente.seal_label.text == "先" and sente.name_label.text == "あなた")
	sente.set_active(true)
	_expect("turn card: shows the your-turn status when sente is the side to move", sente.status_label.visible and sente.status_label.text == "あなたの番")
	var inset := Vector2(10, 10)
	_expect("turn card: insets the highlight 10px from each edge when active", sente.is_active and sente.highlight_rect() == Rect2(inset, sente.size - inset * 2.0))
	_expect("turn card: fits within 80px height with the status line shown", sente.get_combined_minimum_size().y <= 80.0)
	_expect("turn card: fits within the 190px portrait width with the status line shown", sente.get_combined_minimum_size().x <= 190.0)
	var seal: Control = sente.seal_label.get_parent()
	var line_right: float = sente.highlight_rect().position.x + 4.0
	_expect("turn card: leaves 12px between the vermilion line and the seal", is_equal_approx(seal.get_global_rect().position.x - sente.get_global_rect().position.x - line_right, 12.0))
	sente.set_active(true)
	sente.play_emphasis()
	sente._emphasis_tween.custom_step(TurnCard.EMPHASIS_RISE_SEC)
	_expect("turn card: deepens the highlight fully over 0.3 s", is_equal_approx(sente.emphasis, 1.0))
	sente._emphasis_tween.custom_step(TurnCard.EMPHASIS_FALL_SEC)
	_expect("turn card: returns the highlight to normal over the next 0.5 s", is_zero_approx(sente.emphasis))
	sente.play_emphasis()
	sente._emphasis_tween.custom_step(0.1)
	sente.set_active(true)
	_expect("turn card: keeps the emphasis when set active again", sente.emphasis > 0.0)
	sente.set_active(false)
	_expect("turn card: drops the emphasis when no longer active", is_zero_approx(sente.emphasis) and (sente._emphasis_tween == null or not sente._emphasis_tween.is_valid()))
	sente.set_active(true)
	sente.play_emphasis()
	sente._emphasis_tween.custom_step(0.2)
	sente.play_emphasis()
	_expect("turn card: restarts the emphasis from zero when played again", is_zero_approx(sente.emphasis))
	sente.stop_emphasis()
	sente.set_active(false)
	_expect("turn card: hides the status line and the highlight when no longer active", not sente.is_active and not sente.status_label.visible)
	sente.set_active(true)
	_expect("turn card: sets the highlight at once without animation", is_equal_approx(sente.highlight, 1.0))
	sente.set_active(false, true)
	_expect("turn card: switches the active state and status line at once when fading out", not sente.is_active and not sente.status_label.visible and is_equal_approx(sente.highlight, 1.0))
	sente._highlight_tween.custom_step(TurnCard.HANDOFF_SEC)
	_expect("turn card: fades the highlight out over 0.15 s", is_zero_approx(sente.highlight))
	sente.set_active(true, true)
	_expect("turn card: switches the active state and status line at once when fading in", sente.is_active and sente.status_label.visible and is_zero_approx(sente.highlight))
	sente._highlight_tween.custom_step(TurnCard.HANDOFF_SEC - 0.02)
	_expect("turn card: is still fading in just before 0.15 s", sente.highlight > 0.0 and sente.highlight < 1.0)
	sente._highlight_tween.custom_step(0.02)
	_expect("turn card: fades the highlight in over 0.15 s", is_equal_approx(sente.highlight, 1.0))
	sente.set_active(true, true)
	_expect("turn card: does not animate when already fully highlighted", sente._highlight_tween == null or not sente._highlight_tween.is_valid())
	sente.set_active(true)
	sente.set_active(false, true)
	sente._highlight_tween.custom_step(0.05)
	var faded: float = sente.highlight
	sente.set_active(true, true)
	_expect("turn card: turns a fade around from the current highlight when switched again with animation", is_equal_approx(sente.highlight, faded) and sente._highlight_tween.is_valid())
	sente._highlight_tween.custom_step(TurnCard.HANDOFF_SEC)
	_expect("turn card: reaches the new target after a turned-around fade", is_equal_approx(sente.highlight, 1.0))
	sente.set_active(false, true)
	sente._highlight_tween.custom_step(0.05)
	sente.set_active(false)
	_expect("turn card: stops a fade and clears the highlight when deactivated without animation", is_zero_approx(sente.highlight) and not sente._highlight_tween.is_valid())

	var gote = card_script.new()
	gote.is_gote = true
	gote.theme = theme
	root.add_child(gote)
	await process_frame
	_expect("turn card: shows the gote seal and the AI name for gote", gote.seal_label.text == "後" and gote.name_label.text == "AI")
	gote.set_active(true)
	_expect("turn card: shows the thinking status when the AI is the side to move", gote.status_label.visible and gote.status_label.text == "考え中…")
	gote.set_level_name("ふつう")
	await process_frame
	_expect("turn card: shows the normal level to the right of the name for gote", gote.level_label.visible and gote.level_label.text == "ふつう")
	_expect("turn card: fits within 80px height with the level and status line shown", gote.get_combined_minimum_size().y <= 80.0)
	_expect("turn card: fits within the 190px portrait width with the level and status line shown", gote.get_combined_minimum_size().x <= 190.0)
	gote.set_active(false)
	_expect("turn card: keeps the level shown when no longer active", gote.level_label.visible)
	sente.set_level_name("ふつう")
	_expect("turn card: shows no level for a human sente", not sente.level_label.visible)
	gote.set_player("あなた", false)
	_expect("turn card: switches the name to the human player's when gote changes from AI to human", gote.name_label.text == "あなた")
	_expect("turn card: switches the status to your-turn when gote changes from AI to human", gote.status_label.text == "あなたの番")
	_expect("turn card: hides the level when gote changes from AI to human", not gote.level_label.visible)
	sente.set_player("AI", true)
	sente.set_level_name("よわい")
	_expect("turn card: switches the status to thinking when sente changes from human to AI", sente.status_label.text == "考え中…")
	_expect("turn card: shows the weak level when sente changes from human to AI", sente.level_label.visible and sente.level_label.text == "よわい")
	sente.set_player("先手", false)
	_expect("turn card: switches the name to sente when sente changes from AI to human", sente.name_label.text == "先手")
	_expect("turn card: hides the level when sente changes from AI to human", not sente.level_label.visible)

	sente.queue_free()
	gote.queue_free()
	await process_frame

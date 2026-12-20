extends SceneTree


const TIMEOUT_MSEC := 10000
const TOTAL_TIMEOUT_SEC := 60.0


var _failed := false


func _initialize() -> void:
	# A script error ends the running check without reaching quit().
	create_timer(TOTAL_TIMEOUT_SEC).timeout.connect(func() -> void:
		printerr("FAIL: startup: finishes every check in time")
		quit(1))

	root.get_node("GameConfig").save_path = ""
	await _check_new_game()

	if not _failed:
		print("== boot_selftest: ALL PASS ==")
	quit(1 if _failed else 0)


func _check_new_game() -> void:
	var blocks_input := {}
	await _start(func(_main: Node) -> void:
		var artwork: Splash = root.get_node("Loading/Artwork")
		blocks_input[artwork.modulate.a < 1.0] = artwork.mouse_filter != Control.MOUSE_FILTER_IGNORE)
	_expect("startup: blocks input while the loading screen is opaque", blocks_input.get(false) == true)
	_expect("startup: lets input through while the loading screen fades out", blocks_input.get(true) == false)
	_expect("startup: reaches an active game", current_scene.scene_file_path == "res://scenes/main/main.tscn" and current_scene.is_game_active)


func _start(watch_main: Callable) -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var overlay := current_scene.get_node_or_null("Loading") as CanvasLayer
	_expect("startup: shows the loading screen", overlay != null and overlay.visible)

	var deadline := Time.get_ticks_msec() + TIMEOUT_MSEC
	while is_instance_valid(overlay) and Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main/main.tscn":
			watch_main.call(current_scene)
		await process_frame
	_expect("startup: frees the loading screen", not is_instance_valid(overlay))


func _expect(test_name: String, condition: bool) -> void:
	if condition:
		print("PASS: " + test_name)
	else:
		_failed = true
		printerr("FAIL: " + test_name)

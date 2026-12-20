extends CanvasLayer


const MAIN := "res://scenes/main/main.tscn"


@onready var artwork: Splash = $Artwork


func _ready() -> void:
	var tree := get_tree()
	var web := OS.has_feature("web")
	if web:
		# The HTML shell already covers the canvas during the download.
		artwork.hide()
	else:
		tree.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		artwork.prepare()

	# Keep the overlay through the scene change.
	await tree.process_frame
	reparent(tree.root)
	if not web:
		# Draw the artwork once before loading local resources on the main thread.
		await tree.process_frame
	if tree.change_scene_to_file(MAIN) != OK:
		if web:
			_notify_web("board-error")
		else:
			artwork.show_error()
		return

	await tree.scene_changed
	if web:
		await RenderingServer.frame_post_draw
		_notify_web("board-ready")
		var document := JavaScriptBridge.get_interface("document")
		while document.getElementById("splash") != null:
			await tree.process_frame
	else:
		await artwork.finish()
	queue_free()


func _notify_web(event_name: String) -> void:
	var window := JavaScriptBridge.get_interface("window")
	window.dispatchEvent(JavaScriptBridge.create_object("Event", event_name))

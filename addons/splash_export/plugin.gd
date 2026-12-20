@tool
extends EditorPlugin


var _exporter := SplashExporter.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)


class SplashExporter extends EditorExportPlugin:
	func _get_name() -> String:
		return "WebSplash"

	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		if not features.has("web"):
			return
		var output_path := path.get_base_dir().path_join("splash.json")
		# A failed export must not leave the artwork of an earlier one.
		if FileAccess.file_exists(output_path):
			DirAccess.remove_absolute(output_path)

		# Shown before the PCK loads. JSON because the editor's Web server does not serve WebP.
		var artwork := {}
		for file in ["landscape.webp", "portrait.webp", "logo.png", "progress.png"]:
			var bytes := FileAccess.get_file_as_bytes("res://assets/splash/" + file)
			if bytes.is_empty():
				push_error("Missing splash image: " + file)
				return
			artwork[file.get_basename()] = "data:image/%s;base64,%s" % [
				file.get_extension(), Marshalls.raw_to_base64(bytes)
			]
		var output := FileAccess.open(output_path, FileAccess.WRITE)
		if output == null:
			push_error("Cannot export splash artwork: " + error_string(FileAccess.get_open_error()))
			return
		output.store_string(JSON.stringify(artwork))

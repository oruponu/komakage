extends SceneTree


const FONT_PATH := "res://assets/fonts/YujiSyuku-Regular.ttf"
const MAX_FONT_BYTES := 1048576


var _failures: int = 0
var _unreadable: Array[String] = []


func _initialize() -> void:
	var chars := _collect_chars()
	print("font subset: chars=%d" % chars.size())
	_check("font subset: reads every script and scene file", _unreadable.is_empty())
	if not _unreadable.is_empty():
		printerr("unreadable: " + ", ".join(_unreadable))

	var bytes := FileAccess.get_file_as_bytes(FONT_PATH)
	_check("font subset: reads the font file", bytes.size() > 0)
	if bytes.is_empty():
		printerr("unreadable: " + FONT_PATH)
	_check("font subset: file is smaller than 1 MB", bytes.size() < MAX_FONT_BYTES)

	if not bytes.is_empty():
		var font := FontFile.new()
		font.data = bytes
		_check_coverage("font subset: has every character used in scripts and scenes", font, chars)
		_check_coverage("font subset: has every character used in the license notices", font, _collect_license_chars())

	if _failures == 0:
		print("Font subset selftest: all passed")
	else:
		printerr("Font subset selftest: %d failed" % _failures)

	quit(1 if _failures > 0 else 0)


func _check(test_name: String, condition: bool) -> void:
	if condition:
		print("ok: " + test_name)
	else:
		_failures += 1
		printerr("FAILED: " + test_name)


func _check_coverage(test_name: String, font: FontFile, chars: Dictionary) -> void:
	var missing: Array[String] = []
	for code: int in chars:
		if not font.has_char(code):
			missing.append("%s(U+%04X)" % [char(code), code])
	_check(test_name, missing.is_empty())
	if not missing.is_empty():
		printerr("missing: %s; run tools/fonts/subset_font.py" % " ".join(missing))


func _collect_license_chars() -> Dictionary:
	var chars := {}
	for section in LicenseCatalog.sections():
		for entry: Dictionary in section.entries:
			for notice: Dictionary in entry.get("entries", [entry]):
				_add_chars(notice.name + notice.license + LicenseCatalog.text_of(notice), chars)
	return chars


func _collect_chars() -> Dictionary:
	var chars := {}
	for code in range(0x20, 0x7F):
		chars[code] = true
	_scan("res://scripts", ".gd", chars)
	_scan("res://scenes", ".tscn", chars)
	return chars


func _scan(dir_path: String, extension: String, chars: Dictionary) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		_unreadable.append(dir_path)
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(extension):
			continue
		var path := dir_path.path_join(file_name)
		var text := FileAccess.get_file_as_string(path)
		if FileAccess.get_open_error() != OK:
			_unreadable.append(path)
			continue
		_add_chars(text, chars)
	for sub_dir in dir.get_directories():
		_scan(dir_path.path_join(sub_dir), extension, chars)


func _add_chars(text: String, chars: Dictionary) -> void:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x20:
			chars[code] = true

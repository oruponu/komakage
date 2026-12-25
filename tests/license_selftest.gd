extends SceneTree


const BUNDLED_NAMES: Array[String] = ["駒影", "Yuji Syuku", "新ペタショック定跡", "godot-cpp", "Emscripten", "musl", "LLVM libc++", "LLVM libc++abi", "LLVM compiler-rt"]
const UPSTREAM_SHA256 = {
	"res://assets/fonts/OFL.txt": "1320a4a57635dec4d75965ae85657d06eb0d1531123e8e7df9fe4c1812e0fd86",
	"res://assets/licenses/godot-cpp.txt": "26a5b210d90760156ce886267ce9df235787dcc6cebfd7ecd95ef5b6fdcc95bf",
	"res://assets/licenses/emscripten.txt": "620a78084fc7ca97c0b5dea9abf891f3ffcadfdbf305276f099c9c4e12fc1d86",
	"res://assets/licenses/musl.txt": "f9bc4423732350eb0b3f7ed7e91d530298476f8fec0c6c427a1c04ade22655af",
	"res://assets/licenses/libcxx.txt": "539dd7aed86e8a4f12cbdd0e6c50c189c7d74847e4fecc64ce2c6ee3a01da38b",
	"res://assets/licenses/libcxxabi.txt": "e2b35be49f7284a45b7baca8fc7b3ab7440e7902392b2528a457816b5bb2a15c",
	"res://assets/licenses/compiler-rt.txt": "1a8f1058753f1ba890de984e48f0242a3a5c29a6a8f2ed9fd813f36985387e8d",
}


var _failures := 0


func _initialize() -> void:
	_check_catalog()
	_check_component_notices()
	_check_bundled_notices()

	print("== license_selftest: %s ==" % ("FAIL (%d)" % _failures if _failures > 0 else "ALL PASS"))
	quit(1 if _failures > 0 else 0)


func _expect(label: String, condition: bool) -> void:
	if condition:
		print("PASS: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for section in LicenseCatalog.sections():
		for entry: Dictionary in section.entries:
			entries.append_array(entry.get("entries", [entry]))
	return entries


func _components() -> Array:
	return LicenseCatalog.sections().back().entries[0].entries


func _entry(entry_name: String) -> Dictionary:
	return _entries().filter(func(e: Dictionary) -> bool: return e.name == entry_name)[0]


func _check_catalog() -> void:
	var sections := LicenseCatalog.sections()
	_expect("license catalog: groups entries into the app, materials, software and others", sections.map(func(s: Dictionary) -> String: return s.title) == ["本アプリ", "フォント・定跡", "使用ソフトウェア", "その他"])
	_expect("license catalog: starts the software section with Godot Engine", sections[2].entries[0].name == "Godot Engine")
	_expect("license catalog: keeps the engine components behind one entry", sections[3].entries.size() == 1 and sections[3].entries[0].name == "Godot Engineのサードパーティーライセンス" and _components().size() == Engine.get_copyright_info().size() - 1)

	var entries := _entries()
	var names := entries.map(func(e: Dictionary) -> String: return e.name)
	var expected: Array = BUNDLED_NAMES.duplicate()
	for info: Dictionary in Engine.get_copyright_info():
		expected.append(info.name)
	names.sort()
	expected.sort()
	_expect("license catalog: lists every engine component and bundled notice exactly once", names == expected)
	_expect("license catalog: gives every entry a license name and a text", entries.all(func(e: Dictionary) -> bool: return not e.license.is_empty() and LicenseCatalog.text_of(e).length() > 200))


func _check_component_notices() -> void:
	var texts := Engine.get_license_info()
	var unresolved: Array[String] = []
	var unpaired: Array[String] = []
	for info: Dictionary in Engine.get_copyright_info():
		var text := LicenseCatalog.text_of(_entry(info.name))
		for part: Dictionary in info.parts:
			for id in LicenseCatalog.license_ids(part.license):
				if not texts.has(id):
					unresolved.append(id)
			var lines := Array(part.copyright).map(func(line: String) -> String: return "Copyright (c) " + line)
			lines.append("License: " + part.license.replace("Expat", "MIT"))
			if not text.contains("\n".join(lines)):
				unpaired.append(info.name)
	_expect("license catalog: resolves every license ID the engine reports", unresolved.is_empty())
	_expect("license catalog: pairs each part's copyright with its license", unpaired.is_empty())

	_expect("license catalog: keeps alternatives and combinations as written", _entry("SPIRV-Cross").license == "Apache-2.0 or MIT" and _entry("Bullet Continuous Collision Detection and Physics Library").license == "MIT and Zlib")
	_expect("license catalog: shows license texts without mojibake", _entries().all(func(e: Dictionary) -> bool: return not LicenseCatalog.text_of(e).contains("Â")) and LicenseCatalog.text_of(_entry("The FreeType Project")).contains("copyright © <year> The FreeType"))
	_expect("license catalog: credits the projects whose licenses require it", LicenseCatalog.text_of(_entry("The FreeType Project")).begins_with("This software is based in part on the work of the FreeType Team.\n\nCopyright (c) ") and LicenseCatalog.text_of(_entry("libjpeg-turbo")).begins_with("This software is based in part on the work of the Independent JPEG Group.\n\nCopyright (c) "))
	var glad := LicenseCatalog.text_of(_entry("glad"))
	_expect("license catalog: includes each referenced license text once", glad.count(texts["CC0-1.0"]) == 1 and glad.count(texts["Apache-2.0"]) == 1)
	var bullet := LicenseCatalog.text_of(_entry("Bullet Continuous Collision Detection and Physics Library"))
	_expect("license catalog: does not repeat a license text shared by several parts", bullet.count(texts["Expat"]) == 1 and bullet.count(texts["Zlib"]) == 1)


func _check_bundled_notices() -> void:
	var config := ConfigFile.new()
	config.load("res://export_presets.cfg")
	var patterns: PackedStringArray = config.get_value("preset.0", "include_filter", "").split(",")
	var bundled := LicenseCatalog.bundled()
	_expect("license catalog: bundles nine notices", bundled.map(func(e: Dictionary) -> String: return e.name) == Array(BUNDLED_NAMES))
	_expect("license catalog: names licenses in the engine's style", bundled.map(func(e: Dictionary) -> String: return e.license) == ["GPL-3.0", "OFL-1.1", "MIT", "MIT", "MIT or NCSA", "MIT", "Apache-2.0 with LLVM-exception", "Apache-2.0 with LLVM-exception", "Apache-2.0 with LLVM-exception"])
	_expect("license catalog: shows the whole bundled file", bundled.all(func(e: Dictionary) -> bool: return LicenseCatalog.text_of(e) == FileAccess.get_file_as_string(e.path)))
	_expect("license catalog: exports every bundled notice", bundled.all(func(e: Dictionary) -> bool: return Array(patterns).any(func(pattern: String) -> bool: return e.path.trim_prefix("res://").match(pattern))))

	var app := LicenseCatalog.text_of(_entry("駒影"))
	_expect("license catalog: shows the app's copyright, source and the repository's license", app.contains("\nCopyright (c) 2026 oruponu\nhttps://github.com/oruponu/komakage\n") and app.ends_with(FileAccess.get_file_as_string("res://LICENSE")))

	var paths := bundled.map(func(e: Dictionary) -> String: return e.path)
	_expect("license catalog: keeps the upstream notices unmodified", UPSTREAM_SHA256.keys().all(func(path: String) -> bool: return path in paths and FileAccess.get_sha256(path) == UPSTREAM_SHA256[path]))

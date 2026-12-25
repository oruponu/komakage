class_name LicenseCatalog

extends RefCounted


const ENGINE_NAME = "Godot Engine"
const APP: Array[Dictionary] = [
	{"name": "駒影", "license": "GPL-3.0", "path": "res://assets/licenses/komakage.txt"},
]
const MATERIALS: Array[Dictionary] = [
	{"name": "Yuji Syuku", "license": "OFL-1.1", "path": "res://assets/fonts/OFL.txt"},
	{"name": "新ペタショック定跡", "license": "MIT", "path": "res://assets/licenses/petabook.txt"},
]
const SOFTWARE: Array[Dictionary] = [
	{"name": "godot-cpp", "license": "MIT", "path": "res://assets/licenses/godot-cpp.txt"},
	{"name": "Emscripten", "license": "MIT or NCSA", "path": "res://assets/licenses/emscripten.txt"},
	{"name": "musl", "license": "MIT", "path": "res://assets/licenses/musl.txt"},
	{"name": "LLVM libc++", "license": "Apache-2.0 with LLVM-exception", "path": "res://assets/licenses/libcxx.txt"},
	{"name": "LLVM libc++abi", "license": "Apache-2.0 with LLVM-exception", "path": "res://assets/licenses/libcxxabi.txt"},
	{"name": "LLVM compiler-rt", "license": "Apache-2.0 with LLVM-exception", "path": "res://assets/licenses/compiler-rt.txt"},
]
# Statements that the FTL and IJG licenses require alongside binaries.
const CREDITS: Dictionary[String, String] = {
	"The FreeType Project": "This software is based in part on the work of the FreeType Team.",
	"libjpeg-turbo": "This software is based in part on the work of the Independent JPEG Group.",
}


static func sections() -> Array[Dictionary]:
	var software: Array[Dictionary] = []
	var components: Array[Dictionary] = []
	for info: Dictionary in Engine.get_copyright_info():
		var entry := _component_entry(info)
		if info.name == ENGINE_NAME:
			software.append(entry)
		else:
			components.append(entry)
	software.append_array(SOFTWARE)
	return [
		{"title": "本アプリ", "entries": APP},
		{"title": "フォント・定跡", "entries": MATERIALS},
		{"title": "使用ソフトウェア", "entries": software},
		{"title": "その他", "entries": [{"name": "Godot Engineのサードパーティーライセンス", "title": "サードパーティーライセンス", "entries": components}]},
	]


static func bundled() -> Array[Dictionary]:
	return APP + MATERIALS + SOFTWARE


static func text_of(entry: Dictionary) -> String:
	if entry.has("path"):
		return FileAccess.get_file_as_string(entry.path)

	var blocks: Array[String] = []
	if CREDITS.has(entry.name):
		blocks.append(CREDITS[entry.name])
	var ids: Array[String] = []
	for part: Dictionary in entry.parts:
		var lines: Array[String] = []
		for line: String in part.copyright:
			lines.append("Copyright (c) " + line)
		lines.append("License: " + _display_name(part.license))
		blocks.append("\n".join(lines))
		for id in license_ids(part.license):
			if id not in ids:
				ids.append(id)

	var texts := Engine.get_license_info()
	for id in ids:
		# The engine decodes these texts as Latin-1.
		var text: String = texts.get(id, "").replace("Â©", "©")
		blocks.append("%s\n%s\n\n%s" % ["-".repeat(40), _display_name(id), text])
	return "\n\n".join(blocks)


static func license_ids(expression: String) -> PackedStringArray:
	return expression.replace(" or ", " and ").split(" and ")


static func _component_entry(info: Dictionary) -> Dictionary:
	var licenses: Array[String] = []
	for part: Dictionary in info.parts:
		var license := _display_name(part.license)
		if license not in licenses:
			licenses.append(license)
	return {"name": info.name, "license": ", ".join(licenses), "parts": info.parts}


static func _display_name(license: String) -> String:
	# Debian's name for the MIT License.
	return license.replace("Expat", "MIT")

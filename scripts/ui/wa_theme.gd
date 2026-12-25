class_name WaTheme

extends RefCounted


const SUMI = Color("1b0d07")
const WASHI = Color("fff5df")
const SUB_TEXT = Color("eed4b5")
const DISABLED_TEXT = Color("ad927c")
const GOLD = Color("fbd07a")
const SHU = Color("b3311b")
const RULE = Color("d4a86180")
const GOTE_RATE = Color("76695f")
const SENTE_RATE = Color("f2cf82")
const CREST: Texture2D = preload("res://icon.svg")
const LICENSE_ROW_PADDING = 10
const LICENSE_COLUMN_WIDTH = 190
const LICENSE_CHEVRON_SIZE = 18


static var STRONG_FONT := _brush_font(0.32)


static func _brush_font(weight: float) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = preload("res://assets/fonts/YujiSyuku-Regular.ttf")
	font.variation_embolden = weight
	return font


static func create() -> Theme:
	var theme := Theme.new()
	theme.set_font(&"font", &"Button", STRONG_FONT)
	theme.set_font(&"font", &"Label", _brush_font(0.17))
	_add_buttons(theme)
	_add_panels(theme)
	_add_labels(theme)
	_add_scroll_bar(theme)
	return theme


static func diamond(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for direction: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		points.append(center + direction * radius)
	canvas.draw_colored_polygon(points, color)


static func draw_wood_light(canvas: CanvasItem, surface: Rect2, colors: PackedColorArray) -> void:
	# Colors run clockwise from the top left.
	var corners := PackedVector2Array([
		surface.position, Vector2(surface.end.x, surface.position.y),
		surface.end, Vector2(surface.position.x, surface.end.y),
	])
	canvas.draw_polygon(corners, colors)


static func shadowed_box(color: Color, shadow: Color, blur: int, offset: Vector2) -> StyleBoxFlat:
	var box := flat(color)
	box.shadow_color = shadow
	box.shadow_size = blur
	box.shadow_offset = offset
	return box


static func draw_panel_details(panel: Control) -> void:
	var rect := Rect2(Vector2.ZERO, panel.size)
	panel.draw_style_box(flat(Color.TRANSPARENT, RULE, 4), rect.grow(-8.0))
	var lip := Rect2(4, panel.size.y, panel.size.x - 8, 7)
	panel.draw_style_box(flat(Color("673010"), Color.TRANSPARENT, 3), lip)


static func flat(face: Color, edge := Color.TRANSPARENT, radius := 5) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = face
	box.set_corner_radius_all(radius)
	if edge.a > 0:
		box.border_color = edge
		box.set_border_width_all(1)
	box.set_content_margin_all(0)
	return box


static func _button_box(top: Color, bottom: Color, edge: Color) -> StyleBoxTexture:
	const WIDTH = 48
	const HEIGHT = 64
	const RADIUS = 5.0
	var image := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	for y in HEIGHT:
		var face := top.lerp(bottom, float(y) / (HEIGHT - 1))
		for x in WIDTH:
			var inset := Vector2(mini(x, WIDTH - 1 - x), mini(y, HEIGHT - 1 - y)) + Vector2.ONE * 0.5
			var distance := RADIUS - (Vector2.ONE * RADIUS - inset).max(Vector2.ZERO).length()
			var rim := edge.lightened(0.24 * x / WIDTH)
			var color := face.lerp(rim, clampf(1.6 - distance, 0, 1))
			color.a *= clampf(0.5 + distance, 0, 1)
			image.set_pixel(x, y, color)
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	box.set_texture_margin_all(7.0)
	box.set_content_margin_all(6.0)
	return box


static func _button_style(theme: Theme, type: StringName, normal: StyleBox, hover: StyleBox, pressed: StyleBox) -> void:
	if type != &"Button":
		theme.set_type_variation(type, &"Button")
	theme.set_stylebox(&"normal", type, normal)
	theme.set_stylebox(&"hover", type, hover)
	theme.set_stylebox(&"pressed", type, pressed)
	theme.set_stylebox(&"hover_pressed", type, pressed)
	theme.set_stylebox(&"disabled", type, normal)


static func _add_buttons(theme: Theme) -> void:
	var pressed := flat(Color("422318"), GOLD)
	_button_style(theme, &"Button",
		_button_box(Color("432717"), Color("1b0c06"), Color("c48446")),
		_button_box(Color("503424"), Color("26150e"), GOLD), pressed)
	theme.set_stylebox(&"disabled", &"Button", flat(Color("22120be6"), Color("725735")))
	theme.set_stylebox(&"focus", &"Button", flat(Color.TRANSPARENT, WASHI))
	theme.set_constant(&"h_separation", &"Button", 8)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := theme.get_stylebox(state, &"Button")
		box.content_margin_left = 66.0
		box.content_margin_right = 66.0
	theme.set_font_size(&"font_size", &"Button", 27)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		theme.set_color(state, &"Button", WASHI)
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color", &"icon_focus_color"]:
		theme.set_color(state, &"Button", GOLD)
	theme.set_color(&"font_disabled_color", &"Button", DISABLED_TEXT)
	theme.set_color(&"icon_disabled_color", &"Button", Color("977545"))

	var hover := flat(Color("e59d361f"))
	for type: StringName in [&"QuietButton", &"NavigationButton", &"HistoryHeader"]:
		_button_style(theme, type, StyleBoxEmpty.new(), hover, flat(Color("dba94936")))
	theme.set_font_size(&"font_size", &"QuietButton", 23)
	theme.set_color(&"font_color", &"QuietButton", SUB_TEXT)
	theme.set_font_size(&"font_size", &"NavigationButton", 26)
	theme.set_constant(&"h_separation", &"NavigationButton", 5)
	theme.set_constant(&"icon_max_width", &"NavigationButton", 32)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box := theme.get_stylebox(state, &"NavigationButton").duplicate() as StyleBox
		box.content_margin_top = 13
		box.content_margin_bottom = 5
		theme.set_stylebox(state, &"NavigationButton", box)
	theme.set_constant(&"h_separation", &"HistoryHeader", 9)
	theme.set_constant(&"icon_max_width", &"HistoryHeader", 25)
	theme.set_color(&"font_color", &"HistoryHeader", GOLD)

	_button_style(theme, &"DangerButton",
		_button_box(Color("be3b23"), Color("962614"), GOLD),
		_button_box(Color("d64e2c"), SHU, WASHI), flat(Color("832213"), GOLD))
	_button_style(theme, &"DialogButton", flat(SUMI, RULE), flat(Color("382419"), GOLD), flat(Color("422318"), GOLD))
	_button_style(theme, &"ChoiceButton", flat(Color("1e1712"), RULE),
		flat(Color("352419"), Color("b99055")), flat(Color("4e2a1a"), GOLD))
	theme.set_font_size(&"font_size", &"ChoiceButton", 24)
	theme.set_color(&"font_color", &"ChoiceButton", SUB_TEXT)
	for args: Array in [[&"LicenseRow", LICENSE_COLUMN_WIDTH], [&"LicenseGroupRow", LICENSE_CHEVRON_SIZE + LICENSE_ROW_PADDING]]:
		_button_style(theme, args[0], _license_row_box(Color.TRANSPARENT, args[1]),
			_license_row_box(Color("e59d361f"), args[1]), _license_row_box(Color("dba94936"), args[1]))
		theme.set_font_size(&"font_size", args[0], 23)


static func _license_row_box(face: Color, column_width: float) -> StyleBoxFlat:
	var box := flat(face, Color.TRANSPARENT, 0)
	box.border_color = RULE
	box.border_width_bottom = 2
	box.set_content_margin_all(LICENSE_ROW_PADDING)
	box.content_margin_right = column_width + LICENSE_ROW_PADDING
	return box


static func _history_row_box(current: bool) -> StyleBox:
	var box: StyleBox = StyleBoxEmpty.new()
	if current:
		var ribbon := GradientTexture2D.new()
		ribbon.width = 286
		ribbon.height = 1
		ribbon.gradient = Gradient.new()
		ribbon.gradient.offsets = PackedFloat32Array([0, 0.011, 0.012, 0.8, 1])
		ribbon.gradient.colors = PackedColorArray([SHU, SHU, Color("942e1aaa"), Color("68201324"), Color("68201300")])
		var texture_box := StyleBoxTexture.new()
		texture_box.texture = ribbon
		box = texture_box
	box.content_margin_left = 12
	box.content_margin_right = 8
	return box


static func _add_panels(theme: Theme) -> void:
	theme.set_stylebox(&"panel", &"PanelContainer", StyleBoxEmpty.new())
	theme.set_stylebox(&"panel", &"Panel", StyleBoxEmpty.new())
	theme.set_type_variation(&"HistoryPreview", &"Panel")
	theme.set_stylebox(&"panel", &"HistoryPreview", flat(Color("1a0904b9"), Color("e4a76145"), 5))
	theme.set_type_variation(&"HistorySheet", &"Panel")
	theme.set_type_variation(&"DialogPanel", &"PanelContainer")
	var dialog := flat(SUMI, Color("d9ab61"), 9)
	dialog.set_border_width_all(2)
	dialog.shadow_color = Color("000000cc")
	dialog.shadow_size = 22
	dialog.shadow_offset = Vector2(-5, 12)
	dialog.content_margin_left = 56
	dialog.content_margin_right = 56
	dialog.content_margin_top = 30
	dialog.content_margin_bottom = 48
	theme.set_stylebox(&"panel", &"DialogPanel", dialog)
	theme.set_stylebox(&"panel", &"HistorySheet", dialog)

	theme.set_type_variation(&"HistoryRow", &"PanelContainer")
	theme.set_stylebox(&"panel", &"HistoryRow", _history_row_box(false))
	theme.set_type_variation(&"HistoryRowCurrent", &"PanelContainer")
	theme.set_stylebox(&"panel", &"HistoryRowCurrent", _history_row_box(true))


static func _add_labels(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", WASHI)
	for type: StringName in [&"SubLabel", &"ChoiceRowLabel", &"LastMoveLabel"]:
		theme.set_type_variation(type, &"Label")
		theme.set_color(&"font_color", type, WASHI if type == &"LastMoveLabel" else SUB_TEXT)
	theme.set_font_size(&"font_size", &"ChoiceRowLabel", 22)
	theme.set_font_size(&"font_size", &"LastMoveLabel", 27)
	theme.set_type_variation(&"LicenseHeading", &"Label")
	theme.set_color(&"font_color", &"LicenseHeading", GOLD)
	theme.set_font_size(&"font_size", &"LicenseHeading", 22)
	var heading := StyleBoxEmpty.new()
	heading.content_margin_top = 22
	heading.content_margin_bottom = 8
	theme.set_stylebox(&"normal", &"LicenseHeading", heading)


static func _add_scroll_bar(theme: Theme) -> void:
	var scroll := flat(Color("fbf8f014"))
	scroll.content_margin_left = 4.0
	scroll.content_margin_right = 4.0
	theme.set_stylebox(&"scroll", &"VScrollBar", scroll)
	theme.set_stylebox(&"grabber", &"VScrollBar", flat(RULE))
	for state: StringName in [&"grabber_highlight", &"grabber_pressed"]:
		theme.set_stylebox(state, &"VScrollBar", flat(GOLD))

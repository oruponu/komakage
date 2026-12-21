class_name TurnCard

extends PanelContainer


const SEAL_SIZE = Vector2(69, 40)
const EMPHASIS_RISE_SEC = 0.3
const EMPHASIS_FALL_SEC = 0.5
const HANDOFF_SEC = 0.15


@export var is_gote: bool = false

var is_active: bool = false
var highlight: float = 0.0:
	set(value):
		highlight = value
		_update_seal()
var emphasis: float = 0.0:
	set(value):
		emphasis = value
		_update_seal()
var seal_label: Label
var name_label: Label
var level_label: Label
var status_label: Label

var _row := HBoxContainer.new()
var _seal := StyleBoxFlat.new()
var _is_ai: bool = false
var _emphasis_tween: Tween
var _highlight_tween: Tween


func _ready() -> void:
	add_child(_row)
	seal_label = Label.new()
	seal_label.text = "後手" if is_gote else "先手"
	seal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seal.set_border_width_all(1)
	_seal.set_corner_radius_all(4)
	_seal.set_content_margin_all(0)
	seal_label.add_theme_stylebox_override("normal", _seal)
	seal_label.draw.connect(_draw_inner_rule)
	_row.add_child(seal_label)

	name_label = Label.new()
	name_label.add_theme_font_override("font", WaTheme.STRONG_FONT)
	_row.add_child(name_label)
	level_label = Label.new()
	level_label.theme_type_variation = &"SubLabel"
	level_label.hide()
	_row.add_child(level_label)

	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	status_label.add_theme_color_override("font_color", WaTheme.GOLD)
	status_label.draw.connect(_draw_turn_marker)
	_row.add_child(status_label)

	set_player("AI" if is_gote else "あなた", is_gote)
	set_portrait(false)
	set_active(false)


func set_portrait(portrait: bool) -> void:
	_row.add_theme_constant_override("separation", 19 if portrait else 14)
	seal_label.custom_minimum_size = Vector2(79, 45) if portrait else SEAL_SIZE
	seal_label.add_theme_font_size_override("font_size", 25 if portrait else 22)
	name_label.add_theme_font_size_override("font_size", 35 if portrait else 31)
	level_label.add_theme_font_size_override("font_size", 23 if portrait else 20)
	status_label.add_theme_font_size_override("font_size", 26 if portrait else 21)


func _draw_turn_marker() -> void:
	WaTheme.diamond(status_label, Vector2(-13, status_label.size.y / 2.0), 4.0, WaTheme.GOLD)


func _draw_inner_rule() -> void:
	if highlight > 0:
		var rule := WaTheme.flat(Color.TRANSPARENT, Color(WaTheme.GOLD, 0.6 * highlight), 2)
		seal_label.draw_style_box(rule, Rect2(Vector2.ZERO, seal_label.size).grow(-3.0))


func _update_seal() -> void:
	if seal_label == null:
		return
	var active_color := WaTheme.SHU.lerp(Color("ed6731"), emphasis * 0.6)
	_seal.bg_color = Color("100905d9").lerp(active_color, highlight)
	_seal.border_color = Color("bc965b").lerp(WaTheme.GOLD, highlight)
	_seal.shadow_size = roundi(12 * emphasis)
	_seal.shadow_color = Color(WaTheme.GOLD, 0.6 * emphasis)
	seal_label.add_theme_color_override("font_color", WaTheme.GOLD.lerp(WaTheme.WASHI, highlight))


func set_active(active: bool, animated: bool = false) -> void:
	is_active = active
	if not active:
		stop_emphasis()
	status_label.visible = active
	if _highlight_tween != null:
		_highlight_tween.kill()
	var target := 1.0 if active else 0.0
	if animated and not is_equal_approx(highlight, target):
		_highlight_tween = create_tween()
		_highlight_tween.tween_property(self, "highlight", target, HANDOFF_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		highlight = target


func play_emphasis() -> void:
	stop_emphasis()
	_emphasis_tween = create_tween()
	_emphasis_tween.tween_property(self, "emphasis", 1.0, EMPHASIS_RISE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_emphasis_tween.tween_property(self, "emphasis", 0.0, EMPHASIS_FALL_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func stop_emphasis() -> void:
	if _emphasis_tween != null:
		_emphasis_tween.kill()
		_emphasis_tween = null
	emphasis = 0.0


func hide_status() -> void:
	status_label.visible = false


func set_player(display_name: String, is_ai: bool) -> void:
	_is_ai = is_ai
	name_label.text = display_name
	name_label.visible = display_name != seal_label.text
	status_label.text = "考え中…" if is_ai else "手番"
	if not is_ai:
		level_label.hide()


func set_level_name(text: String) -> void:
	if not _is_ai:
		return
	level_label.text = text
	level_label.show()

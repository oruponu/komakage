class_name WinRateBar

extends Control


@onready var sente_bar: ColorRect = $LayoutContainer/MarginContainer/BarArea/SenteBar
@onready var sente_value_label: Label = $LayoutContainer/SenteValueLabel
@onready var gote_value_label: Label = $LayoutContainer/GoteValueLabel


var displayed_rate: float = 0.5:
	set(value):
		displayed_rate = value
		_apply_displayed_rate()

var _tween: Tween


func _ready() -> void:
	sente_bar.color = WaTheme.SENTE_RATE
	$LayoutContainer/MarginContainer/BarArea/GoteBackground.color = WaTheme.GOTE_RATE
	sente_bar.draw.connect(_draw_marker)
	reset_bar(true)


func _draw_marker() -> void:
	var center := Vector2(sente_bar.size.x, sente_bar.size.y / 2.0)
	WaTheme.diamond(sente_bar, center, 8, WaTheme.SUMI)
	WaTheme.diamond(sente_bar, center, 5, WaTheme.SENTE_RATE)


func reset_bar(immediate: bool) -> void:
	update_bar(0.5, immediate)


func update_bar(sente_win_rate: float, immediate: bool = false) -> void:
	var target_ratio := clampf(sente_win_rate, 0.0, 1.0)

	if _tween:
		_tween.kill()

	if immediate:
		displayed_rate = target_ratio
	else:
		_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_tween.tween_property(self, "displayed_rate", target_ratio, 0.5)


func _apply_displayed_rate() -> void:
	var sente_percent := int(displayed_rate * 100)
	if sente_percent == 0 and displayed_rate > 0.0:
		sente_percent = 1
	var gote_percent := 100 - sente_percent

	sente_value_label.text = str(sente_percent)
	gote_value_label.text = str(gote_percent)
	sente_bar.anchor_right = displayed_rate

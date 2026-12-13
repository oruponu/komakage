class_name PiecePreview

extends Control


const PIECE_SCENE: PackedScene = preload("res://scenes/piece/piece.tscn")


var piece: Piece
var _piece_type: PieceState.Type
var _is_promoted: bool


func _init(piece_type: PieceState.Type, is_promoted: bool) -> void:
	_piece_type = piece_type
	_is_promoted = is_promoted
	custom_minimum_size = Vector2(GameConfig.GRID_SIZE, GameConfig.GRID_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	piece = PIECE_SCENE.instantiate()
	add_child(piece)
	piece.state = PieceState.new(_piece_type)
	piece.state.is_promoted = _is_promoted
	piece.refresh_display()
	resized.connect(_center_piece)
	_center_piece()


func _center_piece() -> void:
	piece.position = size / 2.0

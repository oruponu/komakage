class_name PieceBody

extends Node3D


const LIFT_HEIGHT = 10.0
const FONT_SIZE = 79
# Flips and landings assume uniform piece thickness.
const FOOTPRINTS = {
	PieceState.Type.PAWN: Vector2(0.76, 0.87),
	PieceState.Type.LANCE: Vector2(0.78, 0.9),
	PieceState.Type.KNIGHT: Vector2(0.79, 0.91),
	PieceState.Type.SILVER: Vector2(0.83, 0.95),
	PieceState.Type.GOLD: Vector2(0.84, 0.96),
	PieceState.Type.BISHOP: Vector2(0.87, 0.98),
	PieceState.Type.ROOK: Vector2(0.87, 0.99),
	PieceState.Type.KING: Vector2(0.89, 1.0),
}
const LABEL_GAP = 0.5


var front_label: Label3D
var back_label: Label3D
var far_side := false:
	set(value):
		if far_side != value:
			far_side = value
			_mesh_instance.set_surface_override_material(0, PieceMesh.far_face() if far_side else null)
var _mesh_instance: MeshInstance3D
var _shadow_caster: MeshInstance3D


func _init() -> void:
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = PieceMesh.get_mesh()
	add_child(_mesh_instance)

	var front_basis := Basis(Vector3.RIGHT, -PI / 2.0)
	var front_origin := Vector3(0.0, PieceMesh.THICKNESS / 2.0 + LABEL_GAP, 0.0)
	var flip := Basis(Vector3.BACK, PI)
	front_label = _create_label(Transform3D(front_basis, front_origin))
	back_label = _create_label(Transform3D(flip * front_basis, flip * front_origin))

	_shadow_caster = MeshInstance3D.new()
	_shadow_caster.mesh = _mesh_instance.mesh
	_shadow_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_caster.layers = PieceWorld.SHADOW_LAYER
	add_child(_shadow_caster)


func set_state(state: PieceState) -> void:
	var footprint: Vector2 = FOOTPRINTS[state.piece_type]
	_mesh_instance.scale = Vector3(footprint.x, 1.0, footprint.y)
	_shadow_caster.scale = _mesh_instance.scale
	front_label.font_size = roundi(FONT_SIZE * footprint.y)
	back_label.font_size = front_label.font_size
	front_label.text = Piece.face_text(state, false)
	front_label.modulate = Color.BLACK
	back_label.text = Piece.face_text(state, true)
	back_label.modulate = Piece.PROMOTED_TEXT_COLOR


func set_render_layer(mask: int) -> void:
	_mesh_instance.layers = mask
	front_label.layers = mask
	back_label.layers = mask


func shows_back() -> bool:
	return global_basis.y.y < 0.0


func _create_label(label_transform: Transform3D) -> Label3D:
	var label := Label3D.new()
	label.font = WaTheme.STRONG_FONT
	label.font_size = FONT_SIZE
	label.pixel_size = 1.0
	label.offset.y = -3.0
	label.shaded = true
	label.outline_size = 0
	label.transform = label_transform
	add_child(label)
	return label


static func body_transform(canvas: Transform2D, lift: float, flip_angle: float) -> Transform3D:
	var s := canvas.get_scale().x
	var basis := Basis(Vector3.UP, -canvas.get_rotation()) * Basis(Vector3.BACK, flip_angle)
	var height := s * (PieceMesh.HALF_WIDTH * absf(sin(flip_angle)) + PieceMesh.THICKNESS / 2.0 * absf(cos(flip_angle))) + lift * LIFT_HEIGHT
	return Transform3D(basis.scaled(Vector3.ONE * s), Vector3(canvas.origin.x, height, canvas.origin.y))

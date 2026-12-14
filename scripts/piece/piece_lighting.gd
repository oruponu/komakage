class_name PieceLighting

extends RefCounted


const LIGHT_DIRECTION = Vector3(2, -14, 4)
const LIGHT_ENERGY = 0.6
const AMBIENT_ENERGY = 0.45


static func add_light(parent: Node3D) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_energy = LIGHT_ENERGY
	light.basis = Basis.looking_at(LIGHT_DIRECTION.normalized(), Vector3.BACK)
	parent.add_child(light)
	return light


static func create_environment() -> Environment:
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = AMBIENT_ENERGY
	return environment

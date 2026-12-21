class_name PieceLighting

extends RefCounted


const LIGHT_DIRECTION = Vector3(-8.5, -14, 7.5)
const LIGHT_ENERGY = 0.81
const AMBIENT_ENERGY = 0.36
const SHADOW_LIGHT_ENERGY = 1.1
const SHADOW_TINT = Color(0.56, 0.43, 0.34)
const SHADOW_DEPTH_MARGIN = 100.0
const SHADOW_MAP_SIZE = 2048


static func add_light(parent: Node3D) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_energy = LIGHT_ENERGY
	light.light_color = Color("fff4e2")
	light.basis = Basis.looking_at(LIGHT_DIRECTION.normalized(), Vector3.BACK)
	parent.add_child(light)
	return light


static func create_environment() -> Environment:
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff2e3")
	environment.ambient_light_energy = AMBIENT_ENERGY
	return environment


static func add_shadow_light(parent: Node3D, camera_height: float) -> DirectionalLight3D:
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_MAP_SIZE, true)
	var light := add_light(parent)
	light.light_energy = SHADOW_LIGHT_ENERGY
	light.light_color = Color.WHITE
	light.shadow_enabled = true
	light.shadow_bias = 0.0
	light.shadow_normal_bias = 0.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = camera_height + SHADOW_DEPTH_MARGIN
	light.directional_shadow_fade_start = 1.0
	return light


static func create_shadow_catcher_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.disable_ambient_light = true
	material.emission_enabled = true
	material.emission = SHADOW_TINT
	return material

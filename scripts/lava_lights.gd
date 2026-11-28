extends MeshInstance3D
## Puts a light inside each raymarched wax blob, so the room's lighting and shadows move
## with the wax. Also owns the animation clock (the shader's `lava_time`), so the lights
## and the shader always agree on where the blobs are.
## The blob motion below must match GetDist() in raymarch.gdshader.

const SPEEDS: Array[Vector3] = [
	Vector3(0.337, 0.428, -0.989),
	Vector3(-0.214, -0.725, 0.56),
	Vector3(-0.671, 0.272, 0.773),
	Vector3(0.53, 0.351, -0.47),
]
const SIZES: Array[float] = [0.5, 0.75, 1.0, 0.6] # times SHAPE_SIZE
const MOVESCALE := Vector3(0.2, 3.0, 0.2)

@export var light_color := Color(1.0, 0.82, 0.4)
@export var energy_per_m2 := 10.0 # light per blob, scaled by its cross-section
## Blobs smaller than this light the room without casting shadows (saves a shadow map each).
@export var min_shadow_size := 0.6 # in SIZES units
@export var light_range := 2.5 # world metres
@export var min_light_size := 0.3 # world metres; smaller gives hard shadow edges

var _time := 0.0
var _lights: Array[OmniLight3D] = []
@onready var _material := material_override as ShaderMaterial


func _ready() -> void:
	for i in SPEEDS.size():
		var light := OmniLight3D.new()
		light.light_color = light_color
		# These lights only stand in for how the glowing glass column lights the room.
		# They are not visible objects, so they must not show up as highlights: the real
		# reflections of the glowing wax come from the ReflectionProbe.
		light.light_specular = 0.0
		light.light_cull_mask = 1 # light the room, not the wax (layer 2)
		light.shadow_enabled = SIZES[i] >= min_shadow_size
		light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE # dual-paraboloid speckles at its seam
		light.omni_range = light_range
		add_child(light)
		_lights.append(light)


# A uniform left at its shader default isn't stored on the material, so fall back to it.
func _param(param: StringName) -> Variant:
	var value: Variant = _material.get_shader_parameter(param)
	if value == null:
		value = RenderingServer.shader_get_parameter_default(_material.shader.get_rid(), param)
	return value


func _process(delta: float) -> void:
	_time += delta
	_material.set_shader_parameter(&"lava_time", _time)

	var t: float = _time * _param(&"TIMESCALE")
	var offset: Vector3 = _param(&"POSITION_OFFSET")
	var shape_size: float = _param(&"SHAPE_SIZE")
	var origin: Vector3 = _param(&"lamp_origin")
	var s: float = _param(&"lamp_scale")
	for i in SPEEDS.size():
		var sp := SPEEDS[i]
		var pos := Vector3(sin(t * sp.x), absf(sin(t * sp.y)), sin(t * sp.z)) * MOVESCALE
		var radius := shape_size * SIZES[i] * s # world metres
		var light := _lights[i]
		# The shader works in lamp units around lamp_origin, so convert the same way here.
		light.global_position = origin + (offset + pos) * s
		# The glowing column, not the blob alone, is the real light source: keep shadows soft.
		light.light_size = maxf(radius, min_light_size)
		# Irradiance scales with the square of the scene size: keep the room as bright as
		# it was at lamp scale 1 by scaling energy with the blob's world area.
		light.light_energy = energy_per_m2 * radius * radius

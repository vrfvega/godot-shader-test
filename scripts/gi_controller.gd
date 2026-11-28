extends Node3D
# Global illumination switcher, adapted from the Global Illumination demo's test.gd.
# Same keys and same overlay text: Space cycles GI modes, R cycles reflection probe modes,
# F cycles screen-space lighting effects (Shift reverses any of them).
# This scene has no baked LightmapGI, so the GI modes are Environment, VoxelGI and SDFGI.

enum GIMode {
	NONE,
	VOXEL_GI,
	SDFGI,
	MAX,  # Maximum value of the enum, used internally.
}

enum ReflectionProbeMode {
	NONE,
	ONCE,
	ALWAYS,
	MAX,  # Maximum value of the enum, used internally.
}

enum SSILMode {
	NONE,
	SSAO,
	SSIL,
	SSAO_AND_SSIL,
	MAX,  # Maximum value of the enum, used internally.
}

# Keep this in sync with the SSILMode enum (except for MAX).
const SSIL_MODE_TEXTS = [
	"Disabled (Fastest)",
	"Screen-space ambient occlusion (Fast)",
	"Screen-space indirect lighting (Average)",
	"SSAO + SSIL (Slow)",
]

# Keep this in sync with the ReflectionProbeMode enum (except for MAX).
var reflection_probe_mode_texts: Array[String] = [
	"Disabled - Using environment, VoxelGI or SDFGI reflections (Fast)",
	"Enabled - \"Once\" Update Mode (Average)",
	"Enabled - \"Always\" Update Mode (Slow)",
]

# Keep this in sync with the GIMode enum (except for MAX).
var gi_mode_texts: Array[String] = [
	"Environment Lighting (Fastest)",
	"VoxelGI (Slow)",
	"SDFGI (Slow)",
]

const HELP_TEXT := "Space: Cycle between GI modes
R: Cycle between reflection probe modes
F: Cycle between screen-space lighting effect modes
Escape or F10: Toggle mouse capture"

# Start where the scene was tuned: VoxelGI, an always-updating probe, and SSAO + SSIL.
var gi_mode := GIMode.VOXEL_GI
var reflection_probe_mode := ReflectionProbeMode.ALWAYS
var ssil_mode := SSILMode.SSAO_AND_SSIL

@onready var environment: Environment = $WorldEnvironment.environment
@onready var voxel_gi: VoxelGI = $VoxelGI
@onready var window_light: Light3D = get_node_or_null("Window") as Light3D # optional: may be removed from the scene
@onready var pool_light: Light3D = $Lamp/PoolLight
@onready var reflection_probe: ReflectionProbe = $ReflectionProbe
@onready var gi_mode_label: Label = $HUD/GIMode
@onready var reflection_probe_mode_label: Label = $HUD/ReflectionProbeMode
@onready var ssil_mode_label: Label = $HUD/SSILMode
@onready var help_label: Label = $HUD/Help


func _ready() -> void:
	help_label.text = HELP_TEXT
	set_gi_mode(gi_mode)
	set_reflection_probe_mode(reflection_probe_mode)
	set_ssil_mode(ssil_mode)


func _input(input_event: InputEvent) -> void:
	if input_event.is_action_pressed(&"cycle_gi_mode"):
		var incr: int = -1 if Input.is_key_pressed(KEY_SHIFT) else 1
		set_gi_mode(wrapi(gi_mode + incr, 0, GIMode.MAX))

	if input_event.is_action_pressed(&"cycle_reflection_probe_mode"):
		var incr: int = -1 if Input.is_key_pressed(KEY_SHIFT) else 1
		set_reflection_probe_mode(wrapi(reflection_probe_mode + incr, 0, ReflectionProbeMode.MAX))

	if input_event.is_action_pressed(&"cycle_ssil_mode"):
		var incr: int = -1 if Input.is_key_pressed(KEY_SHIFT) else 1
		set_ssil_mode(wrapi(ssil_mode + incr, 0, SSILMode.MAX))


func set_gi_mode(p_gi_mode: GIMode) -> void:
	gi_mode = p_gi_mode
	gi_mode_label.text = "Global illumination: %s " % gi_mode_texts[gi_mode]

	# Lights must be Dynamic (not Disabled) for GI to pick them up, as in the demo.
	if window_light:
		window_light.light_bake_mode = Light3D.BAKE_DYNAMIC
	pool_light.light_bake_mode = Light3D.BAKE_DYNAMIC

	match p_gi_mode:
		GIMode.NONE:
			# Halve sky contribution to prevent shaded areas from looking too bright and blue.
			environment.ambient_light_sky_contribution = 0.5
			voxel_gi.visible = false
			environment.sdfgi_enabled = false

		GIMode.VOXEL_GI:
			environment.ambient_light_sky_contribution = 1.0
			voxel_gi.visible = true
			environment.sdfgi_enabled = false

		GIMode.SDFGI:
			environment.ambient_light_sky_contribution = 1.0
			voxel_gi.visible = false
			environment.sdfgi_enabled = true


func set_reflection_probe_mode(p_reflection_probe_mode: ReflectionProbeMode) -> void:
	reflection_probe_mode = p_reflection_probe_mode
	reflection_probe_mode_label.text = "Reflection probe: %s " % reflection_probe_mode_texts[reflection_probe_mode]

	match p_reflection_probe_mode:
		ReflectionProbeMode.NONE:
			reflection_probe.visible = false
			reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		ReflectionProbeMode.ONCE:
			reflection_probe.visible = true
			reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		ReflectionProbeMode.ALWAYS:
			reflection_probe.visible = true
			reflection_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS


func set_ssil_mode(p_ssil_mode: SSILMode) -> void:
	ssil_mode = p_ssil_mode
	ssil_mode_label.text = "Screen-space lighting effects: %s " % SSIL_MODE_TEXTS[ssil_mode]

	match p_ssil_mode:
		SSILMode.NONE:
			environment.ssao_enabled = false
			environment.ssil_enabled = false
		SSILMode.SSAO:
			environment.ssao_enabled = true
			environment.ssil_enabled = false
		SSILMode.SSIL:
			environment.ssao_enabled = false
			environment.ssil_enabled = true
		SSILMode.SSAO_AND_SSIL:
			environment.ssao_enabled = true
			environment.ssil_enabled = true

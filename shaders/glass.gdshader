shader_type spatial;
// Lava lamp glass + liquid.
// Premultiplied alpha: light from the glass (reflections, the liquid's glow) is added on
// top, and ALPHA is how much the glass/liquid dims what's behind it.
render_mode blend_premul_alpha, depth_draw_never, cull_back;

uniform vec3 liquid_tint : source_color = vec3(1.0, 0.88, 0.4);
uniform float liquid_glow = 0.035;  // bulb light scattered by the liquid toward the eye
uniform float bulb_height = 2.3;    // world height of the bulb in the base
uniform float glow_falloff = 0.8;   // how quickly that glow fades going up the column
uniform float edge_strength = 0.5;  // glass looks denser and brighter seen edge-on
uniform float base_alpha = 0.05;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float height = max(world_pos.y - bulb_height, 0.0);
	float glow = liquid_glow / (1.0 + glow_falloff * height * height);

	ALBEDO = liquid_tint * 0.05;
	ROUGHNESS = 0.03;
	SPECULAR = 0.5; // n = 1.5 glass
	EMISSION = liquid_tint * glow;
	ALPHA = clamp(base_alpha + edge_strength * edge, 0.0, 1.0);
}

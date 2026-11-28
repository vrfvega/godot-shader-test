shader_type spatial;
// Lava lamp glass with physically based optics:
//  - Fresnel reflectance: Schlick's approximation for the glass's index of refraction
//  - Refraction: Snell's law, so the view behind the glass is bent like a real lens
//  - Absorption: Beer-Lambert, for the glass wall and for the liquid's chord length
//  - Scattering: the bulb's light scattered in the liquid, with the inverse-square law
// Premultiplied alpha: EMISSION is light added to the frame, ALPHA is how much of what is
// behind the glass gets blocked (1 - average transmittance).
render_mode blend_premul_alpha, depth_draw_never, cull_back;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform float ior = 1.5;                           // borosilicate glass / acrylic
uniform float wall_thickness = 0.0015;             // metres
uniform float liquid_radius = 0.0675;              // metres (lamp radius 0.45 x 0.15 scale)
uniform vec3 liquid_absorption = vec3(0.2, 0.6, 1.5); // Beer-Lambert, per metre (R, G, B)
uniform vec3 glass_absorption = vec3(0.5, 0.8, 1.2);  // Beer-Lambert, per metre (R, G, B)
uniform float refraction = 0.1;                    // screen-UV shift per unit of ray bend
uniform vec3 bulb_world = vec3(0.0, 1.025, 0.0);   // bulb position, metres
uniform float bulb_power = 0.0005;                 // bulb intensity for the inverse-square law
uniform float liquid_scatter = 1.0;                // how much of the bulb's light the liquid scatters
uniform float room_reflection = 0.15;              // screen-space stand-in for the room's reflection

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);      // surface -> eye
	vec3 incident = -v;            // eye -> surface
	float cos_i = clamp(dot(n, v), 0.0, 1.0);

	// Fresnel (Schlick): the share of light reflected rather than transmitted.
	float f0 = pow((ior - 1.0) / (ior + 1.0), 2.0); // 0.04 for n = 1.5
	float fres = f0 + (1.0 - f0) * pow(1.0 - cos_i, 5.0);

	// Snell's law: the ray bends toward the normal on entering the glass.
	vec3 bent = refract(incident, n, 1.0 / ior);
	float cos_t = clamp(-dot(bent, n), 0.05, 1.0); // cosine of the refracted angle

	// Lens displacement: where the bent ray lands on screen compared with going straight.
	vec2 shift = (bent.xy - incident.xy) * refraction;
	vec3 bg_refracted = textureLod(screen_tex, SCREEN_UV + shift, 0.0).rgb;
	vec3 bg_direct = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;

	// Beer-Lambert: absorption grows with the path length through the liquid and the wall.
	float chord = 2.0 * liquid_radius * cos_t;                       // metres of liquid crossed
	vec3 t_liquid = exp(-liquid_absorption * chord);
	vec3 t_wall = exp(-glass_absorption * (wall_thickness / cos_t)); // longer path at the edges
	vec3 transmit = (1.0 - fres) * t_liquid * t_wall;

	// Reflection of the room (screen-space stand-in for the environment).
	vec3 r = reflect(incident, n);
	vec3 room = textureLod(screen_tex, SCREEN_UV + r.xy * room_reflection, 0.0).rgb;

	// Bulb light scattered by the liquid: inverse-square falloff with distance from the bulb.
	vec3 from_bulb = world_pos - bulb_world;
	float d2 = max(dot(from_bulb, from_bulb), 1e-4);
	vec3 scatter = liquid_scatter * bulb_power / d2 * chord * t_liquid;

	// Transmitted view = background seen through the lens, attenuated by the glass.
	// (bg_refracted - bg_direct) is the lens shift; the direct background is already in the frame.
	vec3 light_out = fres * room + scatter + transmit * (bg_refracted - bg_direct);

	ALBEDO = vec3(0.0);
	SPECULAR = 0.5;   // F0 = 0.04 for scene lights, matching the Fresnel term above
	ROUGHNESS = 0.04; // polished glass: crisp highlights
	EMISSION = max(light_out, vec3(0.0));
	ALPHA = 1.0 - dot(transmit, vec3(1.0 / 3.0));
}

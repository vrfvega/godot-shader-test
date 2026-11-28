shader_type spatial;
render_mode depth_test_disabled;

uniform int MAX_STEPS = 100;
uniform float MAX_DIST = 100.0;
uniform float SURF_DIST = 0.01;
uniform float TIMESCALE = 0.1;
uniform float lava_time = 0.0;      // animation clock, advanced by lava_lights.gd
uniform float SHAPE_SIZE = 2.0;
uniform float SMOOTHNESS = 0.5;
uniform float POOL_SIZE = 0.8;      // radius of the wax pool at the bottom
uniform float TOP_HEIGHT = 0.0;     // height of the wax layer stuck under the cap (above POSITION_OFFSET; 0 = none)
uniform float TOP_SIZE = 0.36;      // radius of that layer
uniform float DRIP_SPEED = 0.35;    // drips per unit of animation time
uniform vec3 POSITION_OFFSET = vec3(0.0);
uniform float BRIGHTNESS = 10.0;
uniform float HEIGHT_START = 2.0;    // wax below this height uses the hot end of the gradient
uniform float HEIGHT_FALLOFF = 0.25; // how quickly it cools toward the cold end going up
uniform float BULB_HEIGHT = 0.0;     // world height of the bulb in the base (lights the wax from below)
uniform float BULB_FALLOFF = 0.0;    // how quickly the wax dims away from the bulb (0 = off)
uniform float UNDERLIGHT = 0.0;      // extra glow on wax surfaces facing down toward the bulb
uniform float WAX_DENSITY = 0.0;     // how quickly wax blocks light: thin wax glows paler (0 = off)
uniform vec3 THIN_COLOR : source_color = vec3(1.0, 0.97, 0.75); // color of light through thin wax
uniform vec3 CONE_POSITION = vec3(0.0, 2.0, 0.0); // tip of the cone
uniform vec2 CONE_SIZE = vec2(1.0, -2.0);         // (base radius, -height): opens downward
uniform vec3 lamp_origin = vec3(0.0);            // world position of the lamp's base
uniform float lamp_scale = 1.0;                  // world size of one lamp unit

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D GRADIENT : source_color, repeat_disable; // lava colors, edge (0) -> center (1)

// **** Boolean Operators ****
float union(float a, float b){
	return min(a, b);
}

float smoothUnion(float d1, float d2, float k){
	float h = clamp(0.5 + 0.5*(d2-d1)/k, 0.0, 1.0);
	return mix(d2, d1, h) - k*h*(1.0-h);
}

float subtraction(float a, float b){
	return max(-a, b);
}

float smoothSubtraction(float d1, float d2, float k){
	float h = clamp(0.5 - 0.5*(d2+d1)/k, 0.0, 1.0);
	return mix(d2, -d1, h) + k*h*(1.0-h);
}

float intersection(float a, float b){
	return max(a, b);
}

float smoothIntersection(float d1, float d2, float k){
	float h = clamp(0.5 - 0.5*(d2-d1)/k, 0.0, 1.0);
	return mix(d2, d1, h) + k*h*(1.0-h);
}

// **** Shapes ****
float sdSphere(vec3 p, vec3 sp, float r){
	return length(sp - p) - r;
}

float sdCone(vec3 p, vec2 q)
{
  vec2 w = vec2( length(p.xz), p.y );
  vec2 a = w - q*clamp( dot(w,q)/dot(q,q), 0.0, 1.0 );
  vec2 b = w - q*vec2( clamp( w.x/q.x, 0.0, 1.0 ), 1.0 );
  float k = sign( q.y );
  float d = min(dot( a, a ),dot(b, b));
  float s = max( k*(w.x*q.y-w.y*q.x),k*(w.y-q.y)  );
  return sqrt(d)*sign(s);
}

float GetDist(vec3 p){
	float t = lava_time * TIMESCALE;
	p -= POSITION_OFFSET;

	vec3 shape1_pos = (vec3(sin(t * 0.337), abs(sin(t * 0.428)), sin(t * -0.989)));
	vec3 shape2_pos = (vec3(sin(t * -0.214), abs(sin(t * -0.725)), sin(t * 0.56)));
	vec3 shape3_pos = (vec3(sin(t * -0.671), abs(sin(t * 0.272)), sin(t * 0.773)));
	vec3 shape4_pos = (vec3(sin(t * 0.53), abs(sin(t * 0.351)), sin(t * -0.47)));

	vec3 movescale = vec3(0.2, 3.0, 0.2);

	float sp1 = sdSphere(p, shape1_pos * movescale, SHAPE_SIZE * 0.5);
	float sp2 = sdSphere(p, shape2_pos * movescale, SHAPE_SIZE * 0.75);
	float sp3 = sdSphere(p, shape3_pos * movescale, SHAPE_SIZE);
	float sp4 = sdSphere(p, vec3(0.0), POOL_SIZE);
	float sp5 = sdSphere(p, shape4_pos * movescale, SHAPE_SIZE * 0.6);

	float spheres = smoothUnion(sp1, sp2, SMOOTHNESS);
	spheres = smoothUnion(spheres, sp3, SMOOTHNESS);
	spheres = smoothUnion(spheres, sp4, SMOOTHNESS);
	spheres = smoothUnion(spheres, sp5, SMOOTHNESS);

	// Cooled wax stuck under the cap, slowly letting go of a drip: the drip stretches
	// down (accelerating), thins out and is reabsorbed, then the next one starts.
	if(TOP_HEIGHT > 0.0){
		float top = sdSphere(p, vec3(0.0, TOP_HEIGHT + TOP_SIZE * 0.45, 0.0), TOP_SIZE);
		float phase = fract(t * DRIP_SPEED);
		float drip_r = SHAPE_SIZE * mix(0.2, 0.4, phase) * smoothstep(1.0, 0.8, phase);
		vec3 drip_pos = vec3(0.04, TOP_HEIGHT - 0.1 - phase * phase * 1.6, 0.0);
		float drip = sdSphere(p, drip_pos, drip_r);
		spheres = smoothUnion(spheres, smoothUnion(top, drip, 0.25), SMOOTHNESS * 0.6);
	}

	float cn1 = sdCone(p - CONE_POSITION, CONE_SIZE);

	return smoothIntersection(spheres, cn1, 0.05);
}

vec3 GetNormal(vec3 p) {
	float d = GetDist(p);
	vec2 e = vec2(0.01, 0.0);
	vec3 n = d - vec3(
	    GetDist(p-e.xyy),
		GetDist(p-e.yxy),
		GetDist(p-e.yyx)
	);
	return normalize(n);
}

// Sphere-traces the ray. Also reports where the ray passed closest to the surface,
// measured as an angle (distance / distance travelled), for edge anti-aliasing.
float RayMarch(vec3 ro, vec3 rd, out float closest_angle, out float closest_d){
	float d=0.0;  // d = current distance
	closest_angle = 1e9;
	closest_d = 0.0;
	for(int i=0; i<MAX_STEPS; i++){
		vec3 p = ro + rd*d;  // step along ray
		float dS = GetDist(p);
		float angle = dS / max(d, 1e-3);
		if(angle < closest_angle){
			closest_angle = angle;
			closest_d = d;
		}
		d += dS;
		if(d > MAX_DIST || dS<SURF_DIST) break;
	}
	return d;
}

// How much wax the view ray crosses after entering at p (steps through the inside).
float WaxThickness(vec3 p, vec3 rd){
	float t = 0.02;
	for(int i=0; i<24; i++){
		float dS = GetDist(p + rd*t);
		if(dS > 0.0) break;
		t += max(-dS, 0.02);
	}
	return t;
}

void fragment() {
	float depth = texture(DEPTH_TEXTURE, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	float linear_depth = -view.z;

	vec3 ws_pixel_pos = ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float s = lamp_scale;
	vec3 rd = normalize(ws_pixel_pos - CAMERA_POSITION_WORLD);
	vec3 ro = (CAMERA_POSITION_WORLD - lamp_origin) / s; // raymarch in lamp units

	float closest_angle;
	float closest_d;
	float d = RayMarch(ro, rd, closest_angle, closest_d);

	// Edge anti-aliasing: a ray that misses the wax by less than one pixel's width
	// (as an angle) still gets partial coverage, so silhouettes fade over one pixel.
	float pixel_angle = length(fwidth(rd));
	bool hit = d < MAX_DIST;
	float coverage = hit ? 1.0 : clamp(1.0 - closest_angle / pixel_angle, 0.0, 1.0);
	if(!hit) d = closest_d; // shade near-misses at the point the ray passed closest
	ALPHA = coverage * step(d * s, linear_depth); // compare in world units

	vec3 n = GetNormal(ro + rd * d);

	float h = (ro + rd * d).y;
	h = 1.0 - (h - HEIGHT_START) * HEIGHT_FALLOFF;

	float f = dot(rd, n);
	float g = f * h;

	vec2 gradient_uv = vec2(clamp(g * g, 0.01, 1.0));

	// The bulb sits under the glass: wax near it is brighter, and undersides facing it glow.
	float above_bulb = max((ro + rd * d).y - BULB_HEIGHT, 0.0);
	float bulb_light = 1.0 / (1.0 + BULB_FALLOFF * above_bulb * above_bulb);
	float underside = 1.0 + UNDERLIGHT * max(-n.y, 0.0);

	// Translucency: light from the bulb passes through thin wax (paler, brighter) and is
	// absorbed by thick wax (deeper color).
	float through = WAX_DENSITY > 0.0 ? exp(-WAX_DENSITY * WaxThickness(ro + rd * d, rd)) : 0.0;
	vec3 wax = mix(texture(GRADIENT, gradient_uv).rgb, THIN_COLOR, through);

	// Wax is lit by the bulb from inside (subsurface glow, kept as emission) and by the room
	// outside (a dark diffuse body plus a glossy sheen, so highlights and reflections show).
	EMISSION = wax * BRIGHTNESS * bulb_light * underside * (1.0 + 0.25 * through) * 0.85;
	ALBEDO = wax * 0.08;
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); // SDF normal (lamp node has no rotation)
}

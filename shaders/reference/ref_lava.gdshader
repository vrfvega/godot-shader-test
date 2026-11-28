shader_type spatia;
render_mode unshaded, depth_test_disabled;

uniform int MAX_STEPS = 100;
uniform float MAX_DIST = 100.0;
uniform float SURF_DIST = 0.01;

void fragment() {
    vec3 ws_pixel_pos = (INV_VIEW_MATRIX 
    * vec4(VERTEX))
}
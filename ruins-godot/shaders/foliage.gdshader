// Leaves: a canopy that breathes in the breeze, lit through from behind, its greens varied tree to tree.
shader_type spatial;
render_mode diffuse_burley;
#include "res://shaders/common.gdshaderinc"

uniform vec3 color_a : source_color = vec3(0.16, 0.34, 0.09);
uniform vec3 color_b : source_color = vec3(0.30, 0.46, 0.13);
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float sway = 0.12;

varying vec3 wpos;
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float k = clamp(VERTEX.y / 6.0, 0.0, 1.5);
	float t = TIME * 1.3 + root.x * 0.3 + root.z * 0.2;
	VERTEX.x += sin(t) * sway * k + sin(t * 3.1 + VERTEX.y) * 0.03 * k;
	VERTEX.z += cos(t * 0.8) * sway * 0.6 * k;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float n = fbm(opos.xz * 1.7 + opos.y * 1.3 + root.xz);
	vec3 tex = texture(leaf_tex, (wpos.xz + wpos.y) * 0.35).rgb;
	vec3 col = mix(color_a, color_b, smoothstep(0.3, 0.75, n + hash21(root.xz) * 0.3));
	col *= mix(vec3(0.8), tex * 2.2, 0.35);
	col *= mix(0.6, 1.0, smoothstep(0.0, 4.0, opos.y));
	ALBEDO = col * cloud_shade(wpos.xz, TIME);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = col * 0.6;
}

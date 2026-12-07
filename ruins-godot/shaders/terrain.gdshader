// The fields: two grasses blended at a large scale so they never tile, worn dirt on the paths (vertex colour r), stone
// on the steep, and the clouds' shadows passing over.
shader_type spatial;
render_mode diffuse_burley;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_a_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 0.22;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = wpos.xz * tile;
	float macro = fbm(wpos.xz * 0.012);
	float macro2 = fbm(wpos.xz * 0.05 + 7.0);
	vec3 ga = texture(grass_a, uv).rgb;
	vec3 ga2 = texture(grass_a, uv * 0.23 + 0.37).rgb;
	vec3 gb = texture(grass_b, uv * 0.8 + 0.5).rgb;
	vec3 g = mix(mix(ga, ga2, 0.35), gb, smoothstep(0.35, 0.65, macro));
	g *= mix(vec3(0.92, 0.98, 0.85), vec3(1.08, 1.04, 0.92), macro2);   // warm and cool patches
	vec3 dcol = texture(dirt, uv * 1.3).rgb * vec3(1.02, 0.97, 0.92);
	vec3 rcol = texture(rock, uv * 0.7).rgb;
	float path = smoothstep(0.15, 0.85, COLOR.r + (macro2 - 0.5) * 0.35);
	float steep = smoothstep(0.78, 0.6, wnrm.y);
	vec3 col = mix(g, dcol, path);
	col = mix(col, rcol * vec3(0.9, 0.92, 0.88), steep);
	vec3 nA = texture(grass_a_n, uv).rgb;
	vec3 nD = texture(dirt_n, uv * 1.3).rgb;
	vec3 nR = texture(rock_n, uv * 0.7).rgb;
	NORMAL_MAP = mix(mix(nA, nD, path), nR, steep);
	NORMAL_MAP_DEPTH = 0.8;
	ALBEDO = col * cloud_shade(wpos.xz, TIME);
	ROUGHNESS = mix(0.95, 0.85, steep);
	SPECULAR = 0.25;
}

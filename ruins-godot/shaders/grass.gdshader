// Blades of grass: one MultiMesh of clumps laid on a grid that follows the camera. Each clump finds the ground's
// height and how much grass grows there in the field texture (r: height, g: grass), sways in the noon breeze, and
// thins out at the edge of the patch so no border shows.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D field : filter_linear, repeat_disable;
uniform vec2 field_origin = vec2(-260.0, -260.0);
uniform float field_size = 520.0;
uniform float h_min = 0.0;
uniform float h_range = 1.0;
uniform vec3 center = vec3(0.0);
uniform float spacing = 0.3;
uniform float radius = 40.0;
uniform vec3 base_col : source_color = vec3(0.10, 0.24, 0.05);
uniform vec3 tip_col : source_color = vec3(0.45, 0.62, 0.20);
uniform vec3 dry_col : source_color = vec3(0.62, 0.62, 0.28);

varying float tip;
varying vec3 wpos;
varying float tint_n;

void vertex() {
	vec3 o = INSTANCE_CUSTOM.xyz;              // the clump's place on the grid (local, metres)
	vec2 snapc = floor(center.xz / spacing) * spacing;
	vec2 xz = o.xz + snapc;
	// a little jitter that stays put in the world
	xz += (vec2(hash21(xz * 1.3), hash21(xz * 2.7)) - 0.5) * spacing * 1.6;
	vec2 fuv = (xz - field_origin) / field_size;
	vec4 f = textureLod(field, fuv, 0.0);
	float h = h_min + f.r * h_range;
	float d = length(xz - center.xz);
	float fade = 1.0 - smoothstep(radius * 0.65, radius, d);
	float grow = f.g * fade * step(0.0, fuv.x) * step(fuv.x, 1.0) * step(0.0, fuv.y) * step(fuv.y, 1.0);
	float r = hash21(xz * 0.71);
	float hscale = mix(0.45, 0.85, r) * mix(0.75, 1.1, vnoise(xz * 0.08)) * grow;
	float ang = hash21(xz * 3.1) * 6.2831;
	vec3 v = VERTEX;
	v.y *= hscale;
	v.xz *= mix(0.6, 1.0, grow);
	float c = cos(ang), s = sin(ang);
	v.xz = vec2(c * v.x - s * v.z, s * v.x + c * v.z);
	tip = clamp(VERTEX.y / 0.5, 0.0, 1.0);
	float wind = sin(TIME * 1.7 + xz.x * 0.21 + xz.y * 0.13) * 0.5 + sin(TIME * 2.9 + xz.x * 0.6) * 0.18 + vnoise(xz * 0.05 + TIME * 0.25) * 0.7;
	v.x += wind * 0.16 * tip * tip * hscale;
	v.z += wind * 0.07 * tip * tip * hscale;
	// trodden: blades near you bend away and flatten
	vec2 away = xz - center.xz;
	float tread = 1.0 - smoothstep(0.35, 1.2, length(away));
	v.y *= 1.0 - tread * 0.55;
	v.xz += normalize(away + vec2(0.001)) * tread * 0.3 * tip;
	v.y -= (1.0 - grow) * 2.0;   // none here: sunk out of sight
	VERTEX = v + vec3(xz.x, h, xz.y);
	wpos = VERTEX;
	tint_n = vnoise(xz * 0.03);
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, 0.25));
}

void fragment() {
	vec3 tipc = mix(tip_col, dry_col, smoothstep(0.55, 0.85, tint_n) * 0.6);
	vec3 col = mix(base_col, tipc, tip);
	col *= mix(0.85, 1.1, tint_n);
	ALBEDO = col * cloud_shade(wpos.xz, TIME);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.35, 0.45, 0.15) * tip;
	AO = mix(0.45, 1.0, tip);
	AO_LIGHT_AFFECT = 0.6;
}

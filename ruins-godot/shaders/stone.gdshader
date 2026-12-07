// Castle stone, mapped from the world (triplanar) so any wall Blender made takes it: dressed blocks on the faces, moss
// on whatever looks up at the sky and creeping up from the grass, grime at the foot, the clouds' shadows over it all.
shader_type spatial;
#include "res://shaders/common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 scale = vec2(0.25, 0.4375);   // the wall sheets are 1792 x 1024: 4 m by 2.3 m a tile
uniform vec3 tint : source_color = vec3(1.0);
uniform float moss = 0.55;
uniform float top_scale = 0.3;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy * scale).rgb * w.x + texture(t, p.xy * scale).rgb * w.z + texture(t, p.xz * top_scale).rgb * w.y;
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= (w.x + w.y + w.z);
	vec3 col = tri(albedo_tex, wpos, w) * tint;
	// normals: each plane's map turned into the world, blended (whiteout)
	vec3 tx = texture(normal_tex, wpos.zy * scale).rgb * 2.0 - 1.0;
	vec3 tz = texture(normal_tex, wpos.xy * scale).rgb * 2.0 - 1.0;
	vec3 ty = texture(normal_tex, wpos.xz * top_scale).rgb * 2.0 - 1.0;
	vec3 nx = vec3(0.0, tx.y, tx.x * sign(n.x)) * 0.8 + vec3(n.x, 0.0, 0.0);
	vec3 nz = vec3(tz.x * sign(n.z), tz.y, 0.0) * 0.8 + vec3(0.0, 0.0, n.z);
	vec3 ny = vec3(ty.x, 0.0, ty.y) * 0.8 + vec3(0.0, n.y, 0.0);
	vec3 wn = normalize(nx * w.x + ny * w.y + nz * w.z);
	float noise_m = fbm(wpos.xz * 0.35 + wpos.y * 0.2);
	float top = smoothstep(0.55, 0.9, n.y) * smoothstep(0.25, 0.6, noise_m + 0.15);
	float foot = smoothstep(1.4, 0.0, wpos.y - (noise_m - 0.5) * 1.6) * 0.85;
	float m = clamp(max(top, foot) * moss * 1.6, 0.0, 1.0);
	vec3 mc = texture(moss_tex, wpos.xz * 0.35 + wpos.y * 0.2).rgb * vec3(0.85, 1.0, 0.75);
	col = mix(col, mc, m);
	col *= mix(0.72, 1.0, smoothstep(0.0, 1.2, wpos.y));   // damp and grime at the foot
	col *= mix(0.9, 1.06, noise_m);
	ALBEDO = col * cloud_shade(wpos.xz, TIME);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = mix(0.88, 0.97, m);
	SPECULAR = 0.3;
}

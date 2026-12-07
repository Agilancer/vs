// Noon all day: a deep blue overhead fading to a pale horizon, the sun high, and slow fair-weather clouds.
shader_type sky;
render_mode use_debanding;
#include "res://shaders/common.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.16, 0.38, 0.82);
uniform vec3 horizon : source_color = vec3(0.66, 0.80, 0.95);
uniform vec3 ground : source_color = vec3(0.35, 0.40, 0.32);
uniform float cover = 0.48;

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon, zenith, pow(max(up, 0.0), 0.55));
	col = mix(col, ground, smoothstep(0.0, -0.08, up));
	vec3 sd = LIGHT0_DIRECTION;
	float s = max(dot(d, sd), 0.0);
	col += LIGHT0_COLOR * (pow(s, 2200.0) * 40.0 + pow(s, 60.0) * 0.35 + pow(s, 6.0) * 0.08);
	if (up > 0.0) {
		vec2 uv = d.xz / (up + 0.12) * 1.6 + vec2(TIME * 0.012, TIME * 0.005);
		float n = fbm(uv);
		float n2 = fbm(uv * 2.7 + 3.1);
		float c = smoothstep(cover, cover + 0.22, n * 0.8 + n2 * 0.3) * smoothstep(0.0, 0.18, up);
		// lit tops, soft grey undersides
		float lit = clamp(0.55 + (fbm(uv + sd.xz * 0.05) - n) * 3.0, 0.0, 1.0);
		vec3 cc = mix(vec3(0.70, 0.74, 0.80), vec3(1.02, 1.01, 0.98), lit);
		cc += LIGHT0_COLOR * pow(s, 8.0) * 0.25;
		col = mix(col, cc, c * 0.92);
	}
	COLOR = col;
}

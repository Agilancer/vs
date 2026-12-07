// The circle of runes a shrine burns into the grass: two rings, ticks and glyph-like marks, pulsing slowly.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 color : source_color = vec3(0.7, 0.25, 1.0);
uniform float power = 1.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ring1 = smoothstep(0.03, 0.0, abs(r - 0.92)) + smoothstep(0.02, 0.0, abs(r - 0.78));
	float seg = floor((a + 3.14159) / 6.28318 * 24.0);
	float glyph = step(0.8, r) * step(r, 0.9) * step(0.35, hash(seg)) * step(0.15, fract((a + 3.14159) / 6.28318 * 24.0)) * step(fract((a + 3.14159) / 6.28318 * 24.0), 0.85);
	glyph *= step(0.5, hash(seg * 7.0 + floor(r * 40.0)));
	float spokes = smoothstep(0.02, 0.0, abs(sin(a * 3.0 + TIME * 0.2))) * step(r, 0.76) * step(0.2, r) * 0.6;
	float core = smoothstep(0.35, 0.0, r) * 0.35;
	float pulse = 0.65 + 0.35 * sin(TIME * 2.0);
	float v = (ring1 + glyph * 0.9 + spokes + core) * pulse * power;
	ALBEDO = color * v * 2.0;
	ALPHA = clamp(v, 0.0, 1.0) * smoothstep(1.0, 0.95, r);
}

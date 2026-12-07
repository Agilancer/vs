// Shared bits: noise, and the shadows of the clouds drifting over the land at noon.
float hash21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * vnoise(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; }
	return v;
}
// 1 in sunlight, less under a cloud (world xz, metres)
float cloud_shade(vec2 xz, float t) {
	float n = fbm(xz * 0.0045 + vec2(t * 0.006, t * 0.0025));
	return 1.0 - 0.32 * smoothstep(0.5, 0.68, n);
}

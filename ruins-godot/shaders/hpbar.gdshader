// A health bar that always faces the camera; how full it is comes per instance.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
instance uniform float fill = 1.0;
instance uniform vec4 bar_color : source_color = vec4(0.85, 0.15, 0.1, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	float border = step(uv.x, 0.02) + step(0.98, uv.x) + step(uv.y, 0.1) + step(0.9, uv.y);
	vec3 c = uv.x < fill ? bar_color.rgb * (0.8 + 0.4 * (1.0 - uv.y)) : vec3(0.06, 0.05, 0.05);
	ALBEDO = mix(c, vec3(0.0), clamp(border, 0.0, 1.0));
}

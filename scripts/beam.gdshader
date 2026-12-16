shader_type spatial;
// Objective beam: soft-edged column of light that fades out as you walk up to it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.25, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float d = distance(CAMERA_POSITION_WORLD, wp);
	float near = smoothstep(2.5, 14.0, d);
	float up = 1.0 - smoothstep(0.0, 60.0, wp.y);
	float pulse = 0.85 + 0.15 * sin(TIME * 2.2 - wp.y * 0.15);
	ALBEDO = tint.rgb * edge * near * up * pulse * 0.55;
}

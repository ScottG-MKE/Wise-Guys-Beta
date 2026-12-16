shader_type spatial;
// Street-tree canopy: leafy colour breakup from 3D noise, ragged silhouette (alpha scissor on
// the rim), a little light coming through the leaves and a slow breeze.
render_mode cull_disabled, depth_draw_opaque;
uniform vec3 leaf_a : source_color = vec3(0.16, 0.3, 0.11);
uniform vec3 leaf_b : source_color = vec3(0.36, 0.46, 0.17);
uniform float autumn = 0.0;
varying vec3 wp;
varying vec3 vn;
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
	           mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 0.9 + wp.x * 0.3 + wp.z * 0.2) * 0.04;
	VERTEX.x += sway * (VERTEX.y + 1.0);
	VERTEX += NORMAL * (n3(wp * 1.7) - 0.5) * 0.35;
	vn = NORMAL;
}
void fragment() {
	float leaves = n3(wp * 6.0) * 0.6 + n3(wp * 13.0) * 0.4;
	float clumps = n3(wp * 1.3);
	vec3 col = mix(leaf_a, leaf_b, smoothstep(0.3, 0.8, leaves * 0.7 + clumps * 0.5));
	col = mix(col, vec3(0.55, 0.38, 0.12), autumn * smoothstep(0.55, 0.8, clumps));
	// darker deep inside the canopy, lighter on top
	col *= mix(0.55, 1.05, clamp(vn.y * 0.5 + 0.5, 0.0, 1.0));
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	if (leaves < rim * 0.85 - 0.05) discard;
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = col * 0.35;
}

shader_type spatial;
uniform vec4 hair : source_color = vec4(0.1, 0.07, 0.05, 1.0);
uniform float shine = 0.6;   // pomade
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float strands = vnoise(UV * vec2(40.0, 700.0)) * 0.6 + vnoise(UV * vec2(12.0, 220.0)) * 0.4;
	ALBEDO = hair.rgb * (0.7 + strands * 0.6);
	ROUGHNESS = mix(0.75, 0.3, shine);
	SPECULAR = 0.5;
	ANISOTROPY = 0.6;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
}

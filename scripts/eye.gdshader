shader_type spatial;
// Procedural eyeball: the iris faces the model's +Z (MakeHuman forward).
uniform vec4 iris : source_color = vec4(0.28, 0.18, 0.1, 1.0);
varying vec3 mn;
void vertex() { mn = NORMAL; }
void fragment() {
	float f = dot(normalize(mn), vec3(0.0, 0.0, 1.0));
	vec3 col = vec3(0.88, 0.86, 0.82);
	col = mix(col, iris.rgb, smoothstep(0.88, 0.9, f));
	col = mix(col, iris.rgb * 0.6, smoothstep(0.93, 0.95, f) * 0.5);
	col = mix(col, vec3(0.02), smoothstep(0.972, 0.978, f));
	ALBEDO = col;
	ROUGHNESS = 0.1;
	SPECULAR = 0.7;
}

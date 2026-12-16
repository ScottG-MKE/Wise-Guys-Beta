shader_type sky;
// Wise Guys sky: gradient, sun glow, drifting cumulus and city haze by day; stars over the glow of the city at night.
uniform vec4 sky_top_color : source_color = vec4(0.22, 0.42, 0.78, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.66, 0.7, 0.74, 1.0);
uniform vec4 ground_horizon_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 ground_bottom_color : source_color = vec4(0.05, 0.05, 0.06, 1.0);
uniform float night = 0.0;
uniform float cloud_cover = 0.45;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = d.y;
	vec3 col;
	if (up >= 0.0) {
		float t = pow(clamp(up, 0.0, 1.0), 0.45);
		col = mix(sky_horizon_color.rgb, sky_top_color.rgb, t);
		// sun glow and disk
		vec3 sd = LIGHT0_DIRECTION;
		float sdot = max(dot(d, sd), 0.0);
		vec3 sc = LIGHT0_COLOR * (1.0 - night);
		col += sc * pow(sdot, 8.0) * 0.25 + sc * pow(sdot, 200.0) * 0.6;
		col += sc * smoothstep(0.9993, 0.9997, sdot) * 6.0;
		// clouds on a flat layer
		vec2 cp = d.xz / max(up + 0.08, 0.02) * 1.4;
		float c = fbm(cp);
		c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.32, c);
		float shade = fbm(cp * 1.3 + 4.0);
		vec3 cloud_day = mix(vec3(0.95, 0.93, 0.9), vec3(0.62, 0.63, 0.66), shade);
		cloud_day = mix(cloud_day, cloud_day * vec3(1.15, 0.8, 0.6), clamp(1.0 - sd.y * 4.0, 0.0, 1.0) * (1.0 - night));
		cloud_day += sc * pow(sdot, 6.0) * 0.4;
		vec3 cloud_night = vec3(0.09, 0.075, 0.08) + vec3(0.12, 0.07, 0.04) * (1.0 - up);   // lit from below by the city
		vec3 cc = mix(cloud_day, cloud_night, night);
		col = mix(col, cc, c * smoothstep(0.0, 0.12, up) * 0.92);
		// stars
		if (night > 0.0) {
			vec2 sp = d.xz / (up + 0.3) * 160.0;
			float st = step(0.9965, hash(floor(sp))) * smoothstep(0.08, 0.4, up) * (1.0 - c);
			col += vec3(st) * night * 0.8;
		}
		// city haze near the horizon
		col = mix(col, sky_horizon_color.rgb * 1.05, (1.0 - smoothstep(0.0, 0.08, up)) * 0.6);
	} else {
		col = mix(ground_horizon_color.rgb, ground_bottom_color.rgb, clamp(-up * 3.0, 0.0, 1.0));
	}
	COLOR = col;
}

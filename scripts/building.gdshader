shader_type spatial;
// Textured facade (brick, brownstone or limestone) with real-looking windows:
// painted frames, stone sills and lintels, and interior-mapped rooms behind the glass
// that light up at night. Ground floors can be storefronts.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tex_size = 0.8;          // meters covered by one texture tile
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 trim : source_color = vec4(0.72, 0.68, 0.6, 1.0);     // sills, lintels
uniform vec4 frame : source_color = vec4(0.85, 0.85, 0.8, 1.0);    // window frames
uniform float night = 0.0;
uniform float floor_h = 3.2;
uniform float win_w = 2.4;
uniform float ground_floor = 4.6;
uniform float lit_ratio = 0.35;
uniform float storefront = 0.0;
uniform float seed = 0.0;
varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// ray into a box room behind the window: returns color of what you see
vec3 room(vec2 f, vec3 rd, vec2 cell, float lit) {
	// f in 0..1 across the window, rd = (along, up, into) in window space
	vec3 ro = vec3(f.x, f.y, 0.0);
	float depth = 0.9;
	vec3 inv = 1.0 / max(abs(rd), vec3(1e-4));
	float tx = rd.x > 0.0 ? (1.0 - ro.x) * inv.x : ro.x * inv.x;
	float ty = rd.y > 0.0 ? (1.0 - ro.y) * inv.y : ro.y * inv.y;
	float tz = depth * inv.z;
	float t = min(min(tx, ty), tz);
	vec3 p = ro + rd * t;
	float h = hash(cell * 1.7 + seed);
	vec3 wall = mix(vec3(0.55, 0.48, 0.38), vec3(0.4, 0.45, 0.38), step(0.5, h));
	wall = mix(wall, vec3(0.62, 0.55, 0.45), step(0.8, h));
	vec3 c;
	if (t == tz) c = wall * 0.8;                                    // back wall
	else if (t == ty) c = rd.y > 0.0 ? vec3(0.65, 0.62, 0.58) : vec3(0.28, 0.2, 0.14);   // ceiling / floor
	else c = wall * 0.65;                                            // side walls
	float shade = mix(0.12, 1.0, lit);
	c *= shade;
	// furniture silhouette near the back
	if (t == tz && p.y < 0.35 && abs(p.x - 0.5 + (h - 0.5) * 0.4) < 0.25) c *= 0.45;
	// curtains or blinds on some windows
	float cur = hash(cell + 9.3 + seed);
	if (cur > 0.55) {
		float edge = cur > 0.8 ? step(0.85 - (cur - 0.8) * 2.0, f.y) : (step(f.x, 0.22) + step(0.78, f.x));
		vec3 cc = mix(vec3(0.8, 0.72, 0.5), vec3(0.6, 0.25, 0.2), step(0.7, cur));
		c = mix(c, cc * mix(0.15, 1.1, lit), clamp(edge, 0.0, 1.0));
	}
	return c;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col;
	vec3 emis = vec3(0.0);
	float rough = 0.9;
	vec3 nmap = vec3(0.0, 0.0, 1.0);
	vec3 tang = abs(wnorm.x) > 0.5 ? vec3(0.0, 0.0, -sign(wnorm.x)) : vec3(sign(wnorm.z), 0.0, 0.0);
	if (abs(wnorm.y) < 0.5) {
		float u = dot(wpos, tang);
		float v = wpos.y;
		vec2 tuv = vec2(u, -v) / tex_size;
		col = texture(albedo_tex, tuv).rgb * tint.rgb;
		vec4 nr = texture(nrm_tex, tuv);
		nmap = nr.rgb * 2.0 - 1.0;
		rough = nr.a;
		vec2 cell = vec2(floor(u / win_w), floor((v - ground_floor) / floor_h));
		vec2 f = vec2(fract(u / win_w), fract((v - ground_floor) / floor_h));
		// window opening in cell space
		float wx0 = 0.24, wx1 = 0.76, wy0 = 0.22, wy1 = 0.8;
		vec2 wf = vec2((f.x - wx0) / (wx1 - wx0), (f.y - wy0) / (wy1 - wy0));
		bool in_win = wf.x > 0.0 && wf.x < 1.0 && wf.y > 0.0 && wf.y < 1.0;
		vec3 camp = INV_VIEW_MATRIX[3].xyz;
		vec3 vd = normalize(wpos - camp);
		vec3 rd = vec3(dot(vd, tang), vd.y, dot(vd, -wnorm));
		if (v > ground_floor) {
			// stone sill under and lintel over each window
			bool sill = f.x > wx0 - 0.04 && f.x < wx1 + 0.04 && f.y > wy0 - 0.05 && f.y < wy0;
			bool lintel = f.x > wx0 - 0.03 && f.x < wx1 + 0.03 && f.y > wy1 && f.y < wy1 + 0.06;
			if (sill || lintel) { col = trim.rgb * (0.85 + 0.15 * texture(albedo_tex, tuv * 3.0).r); rough = 0.8; nmap = vec3(0, sill ? 0.5 : -0.3, 1.0); }
			if (in_win) {
				float r = hash(cell + vec2(wnorm.x * 17.0 + wnorm.z * 5.0 + seed, floor(wpos.x * 0.05) + floor(wpos.z * 0.05) * 3.0));
				float lit = step(1.0 - lit_ratio, r) * night;
				float fr = 0.05;
				bool fr_edge = wf.x < fr || wf.x > 1.0 - fr || wf.y < fr * 0.8 || wf.y > 1.0 - fr * 0.8;
				bool mullion = abs(wf.y - 0.5) < fr * 0.5 || abs(wf.x - 0.5) < fr * 0.35;
				if (fr_edge || mullion) {
					col = frame.rgb; rough = 0.6; nmap = vec3(0, 0, 1);
				} else {
					// glass: interior room + sky reflection
					vec3 rc = room(wf, normalize(vec3(rd.x, rd.y, max(rd.z, 0.05))), cell, lit);
					vec3 warm = mix(vec3(1.0, 0.78, 0.45), vec3(0.75, 0.85, 1.0), step(0.85, hash(cell * 3.1)));
					float fres = pow(1.0 - clamp(abs(rd.z), 0.0, 1.0), 3.0);
					col = mix(rc * (lit > 0.5 ? warm : vec3(1.0)), vec3(0.5, 0.55, 0.6) * (1.0 - night * 0.8), 0.15 + fres * 0.5);
					emis = rc * warm * lit * 1.6;
					rough = 0.05;
					nmap = vec3(0, 0, 1);
				}
			}
			// thin cornice band at each floor line on brownstones
		} else if (storefront > 0.5 && v < ground_floor - 0.6) {
			// big plate-glass shop windows with a kick plate and a door
			float su = fract(u / 6.0);
			float sv = v / (ground_floor - 0.6);
			bool glass = su > 0.06 && su < 0.94 && sv > 0.18 && sv < 0.92 && !(su > 0.42 && su < 0.58);
			bool door = su > 0.43 && su < 0.57 && sv < 0.85;
			if (glass) {
				vec2 sf = vec2((su - 0.06) / 0.88, (sv - 0.18) / 0.74);
				float lit = max(night, 0.35);
				vec3 rc = room(sf, normalize(vec3(rd.x, rd.y, max(rd.z, 0.05))), vec2(floor(u / 6.0), 7.0), lit);
				col = mix(rc, vec3(0.45, 0.5, 0.55), 0.25); emis = rc * night * 1.2; rough = 0.05; nmap = vec3(0, 0, 1);
			} else if (door) {
				col = vec3(0.2, 0.13, 0.08); rough = 0.5; nmap = vec3(0, 0, 1);
				if (sv > 0.4 && sv < 0.8 && su > 0.45 && su < 0.55) { col = vec3(0.1, 0.11, 0.12); rough = 0.05; }
			} else {
				col = frame.rgb * 0.6; rough = 0.5; nmap = vec3(0, 0, 1);
			}
		}
		// ground grime and roofline soot
		col *= 1.0 - 0.25 * smoothstep(1.2, 0.0, v);
	} else {
		// roofs: tar paper
		col = vec3(0.16, 0.15, 0.15) * (0.8 + 0.4 * hash(floor(wpos.xz * 2.0)));
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = emis;
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 nw = abs(wnorm.y) < 0.5 ? normalize(tang * nmap.x * 1.2 + up * nmap.y * 1.2 + wnorm * nmap.z) : wnorm;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}

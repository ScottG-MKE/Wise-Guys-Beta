shader_type spatial;
render_mode cull_disabled;
// Clothing + skin for the MakeHuman-based bodies. The mask texture marks regions
// (skin, jacket, shirt, tie, trousers, shoes, hair, lips, belt, brows, buttons, stubble);
// colors come from uniforms so one body can dress a hundred different people.
uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec4 skin : source_color = vec4(0.86, 0.66, 0.52, 1.0);
uniform vec4 jacket : source_color = vec4(0.25, 0.22, 0.2, 1.0);
uniform vec4 shirt : source_color = vec4(0.9, 0.88, 0.82, 1.0);
uniform vec4 tie : source_color = vec4(0.5, 0.1, 0.1, 1.0);
uniform vec4 pants : source_color = vec4(0.2, 0.2, 0.22, 1.0);
uniform vec4 shoes : source_color = vec4(0.07, 0.05, 0.04, 1.0);
uniform vec4 hair : source_color = vec4(0.1, 0.07, 0.05, 1.0);
uniform float stubble = 0.35;
uniform float pinstripe = 0.0;      // 1 = pinstripe suit
uniform float plaid = 0.0;          // 1 = loud 70s plaid jacket
uniform float wide_collar = 0.0;
uniform float debug_ids = 0.0;    // 1 = open shirt collar, no tie (tie region shows shirt/chest)
uniform int force_id = -1;          // garments: paint the whole mesh as one region
uniform float use_mask_ao = 1.0;    // 0 for garments with no UVs of their own
uniform float leather = 0.0;        // 1 = leather jacket
uniform int hide_bits = 0;          // body only: skip texels covered by worn garments (1 suit, 2 leather, 4 trousers)
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec4 mk = texture(mask, UV);
	float m = mk.r * 255.0;
	int id = int(floor((m - 10.0) / 20.0 + 0.5));
	if (force_id >= 0) id = force_id;
	if (hide_bits != 0 && force_id < 0) {
		int bits = int(floor((mk.a * 255.0 - 15.0) / 20.0 + 0.5));
		if ((bits & hide_bits) != 0) discard;
	}
	if (use_mask_ao < 0.5) mk.g = 1.0;
	// back faces are the inside of a garment: darker
	float inside = FRONT_FACING ? 1.0 : 0.45;
	vec3 col = jacket.rgb;
	float rough = 0.85;
	float sss = 0.0;
	float rim = 0.18;       // cloth sheen at grazing angles (velvet-ish, reads well under rim lights)
	float rim_tint = 0.6;
	vec3 back = vec3(0.0);
	float weave = vnoise(UV * 900.0) * 0.06 - 0.03;
	if (id == 0 || id == 7 || id == 11) {
		col = skin.rgb * vec3(0.86, 0.8, 0.78);
		// a little blotchy color so skin isn't plastic
		col *= 0.94 + vnoise(UV * 160.0) * 0.1;
		col = mix(col, col * vec3(1.06, 0.92, 0.9), vnoise(UV * 30.0) * 0.4);
		rough = 0.5;
		sss = 0.5;
		rim = 0.3; rim_tint = 0.85;
		back = skin.rgb * vec3(0.5, 0.18, 0.12);   // light bleeding through ears and nose
		if (id == 7) { col = mix(col, vec3(0.55, 0.25, 0.24), 0.45); rough = 0.4; }
		col = mix(col, vec3(0.22, 0.21, 0.22) * (0.6 + hair.rgb), mk.b * stubble * (0.6 + vnoise(UV * 700.0) * 0.4));
	} else if (id == 1 && leather > 0.5) {
		float wr = vnoise(lpos.xy * vec2(30.0, 9.0)) * 0.5 + vnoise(lpos.xy * 90.0) * 0.5;
		col = jacket.rgb * (0.8 + wr * 0.35);
		rough = 0.32 + wr * 0.2;
	} else if (id == 1) {
		col = jacket.rgb * (1.0 + weave);
		if (pinstripe > 0.5 && fract(lpos.x * 55.0) < 0.06) col = mix(col, vec3(0.75), 0.5);
		if (plaid > 0.5) {
			float a = step(0.8, fract(lpos.x * 10.0)) + step(0.8, fract(lpos.y * 10.0));
			col = mix(col, col * 0.55 + vec3(0.25, 0.18, 0.05), a * 0.5);
		}
	} else if (id == 2) {
		col = shirt.rgb * (1.0 + weave * 0.5); rough = 0.75;
	} else if (id == 3) {
		col = wide_collar > 0.5 ? mix(shirt.rgb, skin.rgb, 0.0) : tie.rgb * (1.0 + weave);
		if (wide_collar < 0.5 && fract(lpos.y * 40.0 + lpos.x * 40.0) < 0.15) col *= 0.8;
		rough = 0.6;
	} else if (id == 4) {
		col = pants.rgb * (1.0 + weave);
	} else if (id == 5) {
		col = shoes.rgb; rough = 0.28; rim = 0.0;
	} else if (id == 6 || id == 9) {
		col = hair.rgb * (0.85 + vnoise(UV * vec2(80.0, 900.0)) * 0.3); rough = 0.38; rim = 0.25; rim_tint = 0.3;
	} else if (id == 8) {
		col = vec3(0.06, 0.04, 0.03); rough = 0.4;
	} else if (id == 12) {
		col = jacket.rgb * 0.78 * (1.0 + weave); rough = 0.6;
	} else if (id == 10) {
		col = shirt.rgb * 0.75; rough = 0.3;
	}
	ALBEDO = col * mix(1.0, mk.g, 0.7) * inside;
	if (debug_ids > 0.5) { ALBEDO = vec3(float(id % 3) / 2.0, float((id / 3) % 3) / 2.0, float(id / 9)); }
	AO = mk.g;
	ROUGHNESS = rough;
	SSS_STRENGTH = sss;
	RIM = rim * inside;
	RIM_TINT = rim_tint;
	BACKLIGHT = back;
	SPECULAR = (id == 1 && leather > 0.5) ? 0.6 : 0.4;
}

shader_type spatial;
render_mode unshaded, cull_disabled;
// Zapisuje dane zamiast koloru: R = jasność, G = udział koloru 1, B = udział koloru 2.
// Klucz (0, 1, 1) oznacza "przezroczyste": tak rysowane są zasłaniające części.
uniform vec2 region = vec2(1.0, 0.0);
uniform float tone = 1.0;
uniform bool holdout = false;
uniform bool flat_tone = false;
uniform vec4 occluders[4]; // xyz = środek w świecie, w = promień
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	if (holdout) {
		ALBEDO = vec3(0.0, 1.0, 1.0);
	} else {
		vec3 n = normalize(world_normal);
		vec3 to_camera = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
		if (dot(n, to_camera) < 0.0) n = -n;
		// Światło z lewej góry ekranu, zawsze to samo względem kamery.
		vec3 light = normalize((INV_VIEW_MATRIX * vec4(-0.55, 0.65, 0.55, 0.0)).xyz);
		float lit = dot(n, light);
		float shade = 0.50 + 0.30 * smoothstep(-0.10, 0.28, lit) + 0.20 * smoothstep(0.55, 0.92, lit);
		for (int i = 0; i < 4; i++) {
			vec3 d = occluders[i].xyz - world_pos;
			float r = occluders[i].w;
			float dist = max(length(d), r);
			float amount = max(dot(n, d / dist), 0.0) * (r * r) / (dist * dist);
			shade *= 1.0 - 0.45 * amount;
		}
		if (flat_tone) shade = 1.0;
		// Tryb Compatibility zapisuje te wartości bez przeliczania przestrzeni barw.
		ALBEDO = vec3(clamp(shade * tone, 0.0, 1.0), region);
	}
}

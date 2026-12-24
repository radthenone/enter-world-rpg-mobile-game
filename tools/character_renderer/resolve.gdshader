shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Zmniejsza obraz 4x z wygładzaniem, wycina klucz i dorysowuje kontur.
uniform sampler2D source : filter_nearest, repeat_disable;
uniform vec2 out_size;
uniform float outline = 2.0; // w pikselach wyniku

bool solid(vec3 c) {
	return !(c.r < 0.02 && c.g > 0.9 && c.b > 0.9);
}

void fragment() {
	ivec2 base = ivec2(floor(UV * out_size)) * 4;
	ivec2 limit = ivec2(out_size) * 4 - 1;
	vec3 sum = vec3(0.0);
	float n = 0.0;
	float edge = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			ivec2 p = base + ivec2(x, y);
			vec3 c = texelFetch(source, p, 0).rgb;
			if (solid(c)) {
				sum += c;
				n += 1.0;
			} else {
				float hit = 0.0;
				for (int a = 0; a < 16; a++) {
					float t = float(a) * TAU / 16.0;
					for (int k = 1; k <= 2; k++) {
						ivec2 q = p + ivec2(round(vec2(cos(t), sin(t)) * outline * 4.0 * float(k) / 2.0));
						if (solid(texelFetch(source, clamp(q, ivec2(0), limit), 0).rgb)) hit = 1.0;
					}
				}
				edge += hit;
			}
		}
	}
	// Kontur to jasność 0 bez udziału kolorów 1 i 2: shader gry maluje go na brązowo.
	float total = n + edge;
	COLOR = total > 0.0 ? vec4(sum / total, total / 16.0) : vec4(0.0);
}

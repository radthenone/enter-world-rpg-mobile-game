shader_type spatial;
// Bohater i potwory: kolor z metalem w alfie, normalna z szorstkością i zacienieniem, chłodna krawędź,
// błysk po trafieniu, szron i rozsypywanie się po śmierci.
render_mode cull_disabled;

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic;
uniform vec3 rim_color : source_color = vec3(0.45, 0.62, 1.0);
uniform vec3 tint = vec3(1.0);
uniform float flash = 0.0;
uniform float frost = 0.0;
uniform float fade = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float burn = 0.0;
	if (fade > 0.0) {
		float n = vnoise(UV * 90.0) * 0.7 + vnoise(UV * 240.0) * 0.3;
		if (n < fade) {
			discard;
		}
		burn = 1.0 - smoothstep(0.0, 0.12, n - fade);
	}
	vec4 c = texture(color_tex, UV);
	vec4 d = texture(detail_tex, UV);
	ALBEDO = mix(c.rgb * tint, vec3(0.42, 0.6, 0.85), frost * 0.5);
	// bez odbić otoczenia pełny metal byłby czarny
	METALLIC = c.a * 0.72;
	NORMAL_MAP = vec3(d.rg, 1.0);
	ROUGHNESS = clamp(d.b, 0.12, 1.0);
	AO = d.a;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color * edge * d.a * (0.05 + 0.16 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.3, 0.0, 1.0));
	EMISSION += vec3(1.0, 0.72, 0.5) * flash * (0.25 + edge) + vec3(1.6, 0.55, 0.12) * burn;
}

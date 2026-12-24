shader_type spatial;
// Bohater: kolor z metalem w alfie, normalna z szorstkością i zacienieniem, chłodna krawędź.
render_mode cull_disabled;

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic;
uniform vec3 rim_color : source_color = vec3(0.45, 0.62, 1.0);

void fragment() {
	vec4 c = texture(color_tex, UV);
	vec4 d = texture(detail_tex, UV);
	ALBEDO = c.rgb;
	// bez odbić otoczenia pełny metal byłby czarny
	METALLIC = c.a * 0.72;
	NORMAL_MAP = vec3(d.rg, 1.0);
	ROUGHNESS = clamp(d.b, 0.12, 1.0);
	AO = d.a;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color * edge * d.a * (0.05 + 0.16 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y + 0.3, 0.0, 1.0));
}

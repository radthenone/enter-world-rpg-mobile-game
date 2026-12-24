shader_type spatial;
// Bohaterowie i potwory jak z anime: płaski kolor, jeden ostry cień, błysk na metalu, błysk po trafieniu, szron i rozsypywanie się po śmierci.
// Alfa wierzchołka mówi, co to jest: 0 zwykłe, 0.25 twarz, 0.35 oczy, 0.6 świecące, 1 metal.
render_mode unshaded, cull_back, shadows_disabled;
#include "toon.gdshaderinc"
#include "dye.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform vec3 ember : source_color = vec3(1.0, 0.45, 0.12);
// modele z Blendera mają kolory liniowe; bohater jest już przeliczony przy sklejaniu
uniform bool linear_colors = true;
uniform bool painted = false;     // potwory: kolor z tekstury, bez opisu w wierzchołkach
uniform bool in_hand = false;     // podgląd w interfejsie: bez światła okolicy
uniform float flash = 0.0;
uniform float frost = 0.0;
uniform float fade = 0.0;

varying flat vec4 land;
varying vec3 wnormal;
varying vec3 local;
varying flat float kind;

void vertex() {
	land = in_hand ? vec4(1.0, 1.0, 0.0, 0.0) : ground_light(MODEL_MATRIX[3].xyz);
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
	local = VERTEX;
	kind = painted ? 0.0 : COLOR.a;
	dyed = pick_dye(UV2.x);
	UV = pick_uv(UV2.x, UV);
}

void fragment() {
	float burn = 0.0;
	if (fade > 0.0) {
		float n = vnoise(local.xy * 14.0 + local.z * 9.0) * 0.7 + vnoise(local.zy * 37.0) * 0.3;
		if (n < fade) {
			discard;
		}
		burn = 1.0 - smoothstep(0.0, 0.12, n - fade);
	}
	vec4 t = texture(atlas, UV);
	if (t.a < 0.45) {
		discard;
	}
	bool face = kind > 0.15 && kind < 0.45;
	vec3 base = t.rgb * (linear_colors ? pow(COLOR.rgb, vec3(0.4545)) : COLOR.rgb) * tint * dyed;
	base = mix(base, vec3(0.45, 0.68, 0.95), frost * 0.55);
	vec3 n = normalize(wnormal);
	float d = dot(n, SUN);
	float sun = smoothstep(0.25, 0.6, land.r);
	float lit = sun * (face ? smoothstep(-0.42, -0.34, d) : smoothstep(0.0, 0.07, d));
	vec3 light = toon_light(lit, 1.0, land.b, land.a);
	// w mroku postać ma być czytelna
	light = max(light, vec3(0.72, 0.74, 0.88));
	vec3 c = base * light;
	if (kind > 0.85) {
		vec3 h = normalize(SUN + normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz));
		c *= mix(0.78, 1.0, smoothstep(-0.32, -0.24, d));
		c = mix(c, c * 1.35 + 0.16 * light, smoothstep(0.90, 0.93, dot(n, h)) * mix(0.4, 1.0, lit));
	} else if (kind > 0.45) {
		c = ember * t.rgb * (1.15 + 0.25 * flicker);
	}
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	c += vec3(0.30, 0.42, 0.75) * smoothstep(0.62, 0.72, edge) * land.a * 0.5 * (face ? 0.0 : 1.0);
	ALBEDO = mix(c, vec3(1.0, 0.93, 0.85), clamp(flash, 0.0, 1.0) * 0.75) + vec3(1.6, 0.6, 0.15) * burn;
}

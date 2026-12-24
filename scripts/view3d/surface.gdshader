shader_type spatial;
// Budynki: malowana tekstura w metrach i wypalone światło w kolorze wierzchołków
// (r słońce bez cienia, g niebo, b lampy, a odcień kawałka).
render_mode unshaded, cull_disabled, shadows_disabled;
#include "toon.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float glow = 0.0;
uniform float shine = 0.0;
// 0: nic, 1: ściany karczmy od strony kamery, 2: piętro i dach
uniform int part = 0;
global uniform float inn_open;

varying vec3 wpos;
varying float facing;
varying vec2 lamp_gloom;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	facing = dot(n, SUN);
	lamp_gloom = vec2(COLOR.b, textureLod(light_tex, wpos.xz / ground_size + 0.5, 0.0).a);
	carry_light(wpos, lamp_gloom.x, lamp_gloom.y);
}

void fragment() {
	float lamp = lamp_gloom.x;
	float gloom = lamp_gloom.y;
	float d = bayer(FRAGCOORD.xy);
	if (part == 1 && wpos.y > mix(3.4, 0.95, inn_open)) {
		discard;
	} else if (part == 2 && d < inn_open * 1.05) {
		discard;
	} else if (part != 1 || inn_open < 0.5) {
		if (d < hides_hero(wpos, 1.3, 1.15, 0.7, 1.35) * 0.92) {
			discard;
		}
	}
	vec3 base = texture(albedo_tex, UV).rgb * tint * (0.72 + 0.5 * COLOR.a);
	if (FRONT_FACING) {
		float lit = smoothstep(0.0, 0.10, facing) * smoothstep(0.30, 0.62, COLOR.r) * (0.80 + 0.20 * smoothstep(0.3, 0.75, facing));
		ALBEDO = base * toon_light(lit, COLOR.g, lamp, gloom) + base * shine * smoothstep(0.7, 0.8, facing) * lit;
		ALBEDO = mix(ALBEDO, base, clamp(glow, 0.0, 1.0)) + base * max(glow - 1.0, 0.0) * mix(0.35, 1.0, gloom) * flicker;
	} else if (part == 0) {
		ALBEDO = base * vec3(0.42, 0.36, 0.46);   // wnętrze rzeczy, np. worka
	} else {
		ALBEDO = vec3(0.05, 0.035, 0.05);   // przekrój ściany
	}
}

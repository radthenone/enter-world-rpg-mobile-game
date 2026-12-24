shader_type spatial;
// Drzewa, krzaki, trawa i głazy z MultiMesh: płaskie kolory w wierzchołkach, alfa to kołysanie.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "toon.gdshaderinc"

varying vec3 wpos;
varying flat vec4 land;
varying flat float shade_all;
varying flat float soft;
varying vec3 wnormal;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	land = ground_light(root);
	// drzewo stoi we własnym cieniu, więc cień ziemi biorą tylko niskie rośliny
	land.r = mix(1.0, land.r, INSTANCE_CUSTOM.x);
	land.g = mix(1.0, land.g, INSTANCE_CUSTOM.x);
	soft = INSTANCE_CUSTOM.y;
	shade_all = 0.92 + 0.16 * hash(root.xz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = mat3(MODEL_MATRIX) * NORMAL;
	float gust = sin(TIME * 1.1 + root.x * 0.35 + root.z * 0.2) + 0.5 * sin(TIME * 2.7 + wpos.x * 1.3 + wpos.z);
	VERTEX.xz += vec2(0.045, 0.03) * COLOR.a * gust;
	// trawa ugina się pod nogami
	float near = 1.0 - smoothstep(0.0, 0.8, length(root.xz - hero_pos.xz));
	VERTEX.y *= 1.0 - 0.55 * near * INSTANCE_CUSTOM.x * COLOR.a;
}

void fragment() {
	if (bayer(FRAGCOORD.xy) < hides_hero(wpos, 0.9, 1.0, 0.75, 1.5) * 0.9) {
		discard;
	}
	vec3 n = normalize(wnormal);
	float d = mix(dot(n, SUN), 0.7, soft);
	float lit = smoothstep(0.02, 0.10, d) * smoothstep(0.30, 0.6, land.r);
	vec3 base = pow(COLOR.rgb, vec3(0.4545)) * shade_all;
	base = mix(base, vec3(dot(base, vec3(0.3, 0.55, 0.15))) * vec3(0.85, 0.95, 1.05), land.a * 0.35);
	ALBEDO = base * toon_light(lit, mix(land.g, 1.0, 0.4), land.b, land.a) * (1.0 + 0.10 * smoothstep(0.62, 0.70, d) * lit);
}

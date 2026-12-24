shader_type spatial;
// Ziemia: trawa, wydeptana droga i bruk na rynku, z wypalonym światłem.
render_mode unshaded, shadows_disabled;
#include "toon.gdshaderinc"

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap, repeat_enable;
// wnętrze karczmy: pod deskami jest ciemno
uniform vec4 inn = vec4(0.0);
// polany z obozami: x, y, promień
uniform vec3 clear[8];
uniform int clear_count = 0;
varying vec3 wpos;

float box(vec2 p, vec2 c, vec2 h) { vec2 q = abs(p - c) - h; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = vec2(wpos.x, -wpos.z);
	float n = vnoise(p * 0.45) * 0.55 + vnoise(p * 1.7) * 0.45;
	// rynek, ulica na północ i na południe
	float d = min(box(p, vec2(-2.6, -4.5), vec2(11.2, 9.6)), min(box(p, vec2(-1.2, 12.0), vec2(1.9, 14.0)), box(p, vec2(0.1, -17.0), vec2(1.7, 6.0))));
	float paved = d + (n - 0.5) * 1.6;
	float road = abs(p.x - 1.7 * sin((p.y + 15.0) * 0.16) - 0.1) - 1.5;
	road = max(road, p.y + 18.0);
	road = min(road, box(p, vec2(12.0, -9.5), vec2(3.2, 0.7)) - 0.4);
	for (int i = 0; i < clear_count; i++) {
		road = min(road, length((p - clear[i].xy) * vec2(1.0, 1.1)) - clear[i].z * 0.62);
	}
	float dirt = min(road, d - 1.3) + (n - 0.5) * 2.2;
	vec3 base = texture(grass_tex, p / 5.2).rgb * mix(vec3(0.90, 0.95, 0.86), vec3(1.05, 1.03, 0.95), vnoise(p * 0.13 + 3.0));
	base *= mix(1.0, 0.80, 1.0 - smoothstep(0.0, 0.35, dirt)) ;        // ciemniejszy brzeg trawy
	base = mix(texture(path_tex, p / 4.6).rgb, base, smoothstep(-0.05, 0.05, dirt));
	vec3 stone = texture(stone_tex, p / 3.4).rgb * mix(0.90, 1.05, vnoise(p * 0.3 + 7.0));
	base = mix(stone, base, smoothstep(-0.04, 0.04, paved));
	base *= mix(0.78, 1.0, smoothstep(0.0, 0.18, abs(paved)));           // kreska wokół bruku
	vec4 l = texture(light_tex, wpos.xz / ground_size + 0.5);
	if (p.x > inn.x && p.x < inn.y && p.y > inn.z + 0.4 && p.y < inn.w) {
		base = vec3(0.02);
	}
	// w mrocznych strefach trawa traci zieleń
	base = mix(base, vec3(dot(base, vec3(0.3, 0.55, 0.15))) * vec3(0.9, 1.0, 1.02), l.a * 0.45);
	ALBEDO = base * toon_light(smoothstep(0.34, 0.60, l.r), l.g, l.b, l.a);
}

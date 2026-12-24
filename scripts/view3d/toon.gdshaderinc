// Wspólne światło rysunkowego świata: dwa tony (słońce i chłodny cień), mrok stref z potworami i ciepłe lampy.
// Renderer Compatibility bez tonemappingu miesza kolory tak, jak widać je na ekranie (sRGB), więc mnożniki są dobrane pod tę przestrzeń.
// Całe światło jest wypalone w Blenderze, więc gra nie liczy cieni ani lamp w czasie rzeczywistym.

// kierunek do słońca, jak w tools/blender3d/town.py
const vec3 SUN = vec3(-0.4208, 0.6613, 0.6212);

// ziemia: r słońce bez cienia, g otwarte niebo, b lampy, a mrok strefy
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float ground_size = 132.0;
global uniform float flicker;
global uniform vec3 hero_pos;
global uniform vec3 cam_pos;
// jak mocno świeci latarnia bohatera
global uniform float lantern;

// W mrocznych strefach bohater niesie światło: lampa rośnie, a mrok się cofa.
void carry_light(vec3 at, inout float lamp, inout float gloom) {
	float near = 1.0 - smoothstep(0.2, 1.0, length(at.xz - hero_pos.xz) / (2.5 + 5.0 * lantern));
	lamp = max(lamp, 0.36 * near * gloom);
	gloom *= 1.0 - 0.45 * near;
}

vec4 ground_light(vec3 at) {
	vec4 l = textureLod(light_tex, at.xz / ground_size + 0.5, 0.0);
	carry_light(at, l.b, l.a);
	return l;
}

vec3 toon_light(float lit, float sky, float lamp, float gloom) {
	vec3 day = mix(vec3(0.70, 0.71, 0.90), vec3(1.03, 1.0, 0.95), lit) * mix(0.86, 1.0, sky);
	vec3 dusk = mix(vec3(0.38, 0.41, 0.66), vec3(0.55, 0.61, 0.86), lit) * mix(0.82, 1.0, sky);
	float inside = 1.0 - smoothstep(0.03, 0.2, sky);
	float warm = min(lamp * lamp * 6.0, 1.3) * mix(1.0, flicker, 0.7);
	return mix(day, dusk, gloom) + vec3(0.62, 0.38, 0.14) * warm * max(mix(0.10, 1.05, gloom), inside * 0.55);
}

float bayer(vec2 p) {
	ivec2 i = ivec2(p) % 4;
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i.x + i.y * 4]) + 0.5) / 16.0;
}

// ile zasłania bohatera: walec między nim a kamerą
float hides_hero(vec3 wpos, float ahead, float above, float near, float far) {
	vec3 axis = normalize(cam_pos - hero_pos);
	vec3 rel = wpos - hero_pos;
	float along = dot(rel, axis);
	return along > ahead && wpos.y > hero_pos.y + above ? 1.0 - smoothstep(near, far, length(rel - axis * along)) : 0.0;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

shader_type spatial;
// Ziemia: bruk przechodzący w błoto, kałuże i wypalone światło.
render_mode ambient_light_disabled;

uniform sampler2D stone_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float light_range = 5.0;
uniform float ground_size = 56.0;
// wnętrze karczmy: pod deskami jest ciemno
uniform vec4 inn = vec4(0.0);
global uniform float flicker;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float box(vec2 p, vec2 c, vec2 h) { vec2 q = abs(p - c) - h; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = vec2(wpos.x, -wpos.z);
	float n = vnoise(p * 0.45) * 0.6 + vnoise(p * 1.4) * 0.3 + vnoise(p * 4.0) * 0.1;
	// rynek, ulica na północ i na południe
	float d = min(box(p, vec2(-2.6, -4.5), vec2(11.2, 9.6)), min(box(p, vec2(-1.2, 12.0), vec2(1.9, 14.0)), box(p, vec2(0.1, -20.0), vec2(1.6, 10.0))));
	float paved = 1.0 - smoothstep(-0.9, 0.7, d + (n - 0.5) * 3.4);
	vec2 uv = p / 2.7, uv2 = p / 3.6 + 0.31;
	vec4 sn = texture(stone_n, uv), dn = texture(dirt_n, uv2);
	// brud wchodzi najpierw w szczeliny
	float m = smoothstep(0.25, 0.6, paved * 1.25 - (1.0 - sn.a) * 0.35);
	vec3 base = mix(texture(dirt_a, uv2).rgb, texture(stone_a, uv).rgb * (0.72 + 0.5 * vnoise(p * 0.3 + 7.0)), m);
	vec4 det = mix(dn, sn, m);
	float wet = smoothstep(0.56, 0.68, vnoise(p * 0.33 + 3.7) * 0.75 + vnoise(p * 1.1) * 0.25 + (1.0 - det.a) * 0.12);
	base *= mix(1.0, 0.62, wet);
	vec2 nn = (det.rg - 0.5) * mix(1.0, 0.22, wet) + 0.5;
	vec3 l = texture(light_tex, vec2(wpos.x, wpos.z) / ground_size + 0.5).rgb;
	l = l * l * light_range * 2.2;
	l *= mix(1.0, flicker, clamp((l.r - l.b) * 3.0, 0.0, 1.0) * 0.6);
	if (p.x > inn.x && p.x < inn.y && p.y > inn.z + 0.4 && p.y < inn.w) {
		base = vec3(0.0);
		det = vec4(0.5, 0.5, 1.0, 0.0);
		wet = 0.0;
		SPECULAR = 0.0;
	} else {
		SPECULAR = 0.5;
	}
	ALBEDO = base;
	NORMAL_MAP = vec3(nn, 1.0);
	ROUGHNESS = mix(det.b * 0.85, 0.12, wet);
	AO = det.a;
	vec2 k = nn * 2.0 - 1.0;
	EMISSION = base * l * det.a * clamp(1.0 + k.y * 0.6 - k.x * 0.4, 0.35, 1.8);
	// w kałużach odbija się nocne niebo i światło okolicy
	EMISSION += wet * step(0.01, det.a) * (vec3(0.03, 0.042, 0.075) + l * 0.035) * (0.55 + 1.6 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0));
}

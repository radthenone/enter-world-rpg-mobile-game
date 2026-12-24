shader_type spatial;
// Drzewa, krzaki, trawa i głazy z MultiMesh. Wypalone światło ziemi pod rośliną oświetla całą roślinę.
render_mode cull_disabled, ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float light_range = 5.0;
uniform float ground_size = 56.0;
uniform vec3 tint = vec3(1.0);
uniform bool cutout = true;

global uniform vec3 hero_pos;
global uniform vec3 cam_pos;
global uniform float flicker;

varying vec3 wpos;
varying flat vec3 lit;

float bayer(vec2 p) {
	ivec2 i = ivec2(p) % 4;
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i.x + i.y * 4]) + 0.5) / 16.0;
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 l = textureLod(light_tex, root.xz / ground_size + 0.5, 0.0).rgb;
	lit = l * l * light_range * 2.2;
	lit *= mix(1.0, flicker, clamp((lit.r - lit.b) * 3.0, 0.0, 1.0) * 0.6);
	lit *= 0.75 + 0.5 * fract(sin(dot(root.xz, vec2(12.9, 78.2))) * 437.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + root.x * 0.35 + root.z * 0.2) + 0.5 * sin(TIME * 2.7 + w.x * 1.3 + w.z);
	VERTEX.xz += vec2(0.045, 0.03) * COLOR.g * gust;
	// trawa ugina się pod nogami
	vec2 away = root.xz - hero_pos.xz;
	float near = 1.0 - smoothstep(0.0, 0.8, length(away));
	VERTEX.y *= 1.0 - 0.55 * near * step(VERTEX.y, 1.3) * COLOR.g;
	wpos = w;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (cutout && c.a < 0.42) {
		discard;
	}
	vec3 axis = cam_pos - hero_pos;
	axis /= length(axis);
	vec3 rel = wpos - hero_pos;
	float along = dot(rel, axis);
	if (along > 0.9 && wpos.y > hero_pos.y + 1.0) {
		float hide = 1.0 - smoothstep(0.75, 1.5, length(rel - axis * along));
		if (bayer(FRAGCOORD.xy) < hide * 0.9) {
			discard;
		}
	}
	ALBEDO = c.rgb * tint * (0.35 + 0.65 * COLOR.r);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	EMISSION = ALBEDO * lit * COLOR.r;
}

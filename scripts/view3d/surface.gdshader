shader_type spatial;
// Powierzchnie miasteczka: tekstura w metrach, wypalone światło w kolorze wierzchołków,
// odcień kawałka w alfie i prześwit, gdy coś zasłania bohatera.
render_mode cull_disabled, ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metal = 0.0;
uniform float rough_scale = 1.0;
uniform float light_range = 5.0;
uniform float glow = 0.0;
// 0: nic, 1: ściany karczmy od strony kamery, 2: piętro i dach
uniform int part = 0;

global uniform vec3 hero_pos;
global uniform vec3 cam_pos;
global uniform float flicker;
global uniform float inn_open;

varying vec3 wpos;

float bayer(vec2 p) {
	ivec2 i = ivec2(p) % 4;
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[i.x + i.y * 4]) + 0.5) / 16.0;
}

void vertex() {
	if (!(dot(TANGENT, TANGENT) > 0.5)) {
		TANGENT = normalize(cross(NORMAL, abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		BINORMAL = cross(NORMAL, TANGENT);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = bayer(FRAGCOORD.xy);
	if (part == 1 && wpos.y > mix(3.4, 0.95, inn_open)) {
		discard;
	} else if (part == 2 && d < inn_open * 1.05) {
		discard;
	} else if (part != 1 || inn_open < 0.5) {
		// walec prześwitu między kamerą a bohaterem
		vec3 axis = cam_pos - hero_pos;
		float len = length(axis);
		axis /= len;
		vec3 rel = wpos - hero_pos;
		float along = dot(rel, axis);
		float side = length(rel - axis * along);
		if (along > 1.3 && wpos.y > hero_pos.y + 1.15) {
			float hide = 1.0 - smoothstep(0.7, 1.35, side);
			if (d < hide * 0.92) {
				discard;
			}
		}
	}
	vec3 base = texture(albedo_tex, UV).rgb * tint * (0.55 + 0.9 * COLOR.a);
	vec4 det = texture(detail_tex, UV);
	vec2 n = det.rg * 2.0 - 1.0;
	vec3 baked = COLOR.rgb * COLOR.rgb * light_range * 2.2;
	float warm = clamp((baked.r - baked.b) * 3.0, 0.0, 1.0);
	baked *= mix(1.0, flicker, warm * 0.6);
	if (!FRONT_FACING) {
		// przekrój ściany
		ALBEDO = vec3(0.012, 0.01, 0.01);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else {
		ALBEDO = base;
		NORMAL_MAP = vec3(det.rg, 1.0);
		NORMAL_MAP_DEPTH = 1.0;
		ROUGHNESS = clamp(det.b * rough_scale, 0.05, 1.0);
		METALLIC = metal;
		// w wypalonym cieniu nie ma połysku
		SPECULAR = 0.5 * clamp(dot(baked, vec3(0.6)), 0.0, 1.0);
		AO = det.a;
		// wypalone światło nie zna nierówności, więc dodajemy je z mapy normalnych
		float relief = clamp(1.0 + (n.y * 0.55 - n.x * 0.35), 0.35, 1.7);
		EMISSION = base * baked * det.a * relief + base * glow * flicker;
	}
}

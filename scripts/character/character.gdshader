shader_type canvas_item;
// Tekstura to dane: R = jasność (0 = kontur), G = udział koloru 1, B = udział koloru 2,
// reszta to kolor stały. Patrz tools/blender/characters.py.

uniform vec3 color_1 : source_color;
uniform vec3 color_2 : source_color;
uniform vec3 color_fixed : source_color;

const vec3 OUTLINE = vec3(0.063, 0.039, 0.055); // #100a0e
const vec3 SHADE_TINT = vec3(0.56, 0.49, 0.64);
const vec3 LIT_TINT = vec3(1.28, 1.22, 1.10);

void fragment() {
	vec4 data = texture(TEXTURE, UV);
	vec3 base = color_1 * data.g + color_2 * data.b + color_fixed * clamp(1.0 - data.g - data.b, 0.0, 1.0);
	vec3 lit = base * mix(SHADE_TINT, LIT_TINT, clamp((data.r - 0.5) * 2.0, 0.0, 1.0));
	// trochę więcej nasycenia, żeby postać odcinała się od ciemnego tła
	lit = mix(vec3(dot(lit, vec3(0.3, 0.59, 0.11))), lit, 1.14);
	COLOR = vec4(clamp(mix(OUTLINE, lit, clamp(data.r * 2.0, 0.0, 1.0)), 0.0, 1.0), data.a);
}

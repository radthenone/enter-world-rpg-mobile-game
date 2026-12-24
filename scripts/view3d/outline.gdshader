shader_type spatial;
// Kontur postaci: ta sama siatka odwrócona i minimalnie grubsza, w ciemniejszym odcieniu tego, co obrysowuje.
render_mode unshaded, cull_front, shadows_disabled;

#include "dye.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, hint_default_white;
uniform float width = 0.0055;       // metry na postaci; z daleka rośnie do ok. 1,2 piksela
uniform vec3 ink : source_color = vec3(0.20, 0.13, 0.20);
uniform vec3 tint = vec3(1.0);
uniform bool linear_colors = true;
uniform float fade = 0.0;

varying float skip;

void vertex() {
	dyed = pick_dye(UV2.x);
	UV = pick_uv(UV2.x, UV);
	// oczy, usta i brwi nie mają konturu
	skip = COLOR.a > 0.3 && COLOR.a < 0.45 ? 1.0 : 0.0;
	float size = length(MODEL_MATRIX[0].xyz);
	float pixel = 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX += NORMAL * clamp(pixel * 1.2, width, width * 2.6) / size;
	// cofnięty w głąb, żeby rysował sylwetkę, a nie kreski między pasmami włosów
	VERTEX -= (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz * 0.014 / size;
}

void fragment() {
	if (skip > 0.01 || fade > 0.15 || texture(atlas, UV).a < 0.45) {
		discard;
	}
	vec3 base = linear_colors ? pow(COLOR.rgb, vec3(0.4545)) : COLOR.rgb;
	ALBEDO = mix(ink, base * tint * dyed * vec3(0.46, 0.36, 0.42), 0.62);
}

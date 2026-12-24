shader_type spatial;
// Plama cienia pod postacią. W cieniu budynków i drzew prawie znika.
render_mode unshaded, blend_mix, shadows_disabled, depth_draw_never;
#include "toon.gdshaderinc"

varying flat float sunny;

void vertex() { sunny = smoothstep(0.25, 0.6, ground_light(MODEL_MATRIX[3].xyz).r); }

void fragment() {
	ALBEDO = vec3(0.16, 0.14, 0.32);
	ALPHA = (1.0 - smoothstep(0.80, 0.95, length(UV * 2.0 - 1.0))) * mix(0.16, 0.34, sunny);
}

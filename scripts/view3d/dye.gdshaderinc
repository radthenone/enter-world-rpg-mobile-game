// Barwienie postaci: UV2.x to numer grupy (0 bez zmian, 1 materiał stroju, 2 skóra, 3 włosy, 4 tęczówka), a kolor daje kreator.
uniform vec3 dye_cloth = vec3(1.0);
uniform vec3 dye_skin = vec3(1.0);
uniform vec3 dye_hair = vec3(1.0);
uniform vec3 dye_iris = vec3(1.0);
uniform vec2 iris_shift = vec2(0.0);

varying flat vec3 dyed;

vec3 pick_dye(float group) {
	int i = int(group + 0.5);
	return i == 1 ? dye_cloth : i == 2 ? dye_skin : i == 3 ? dye_hair : i == 4 ? dye_iris : vec3(1.0);
}

vec2 pick_uv(float group, vec2 uv) { return group > 3.5 ? uv + iris_shift : uv; }

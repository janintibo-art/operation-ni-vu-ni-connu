shader_type spatial;
// Collines et montagnes lointaines (lot 6, maillage Blender relief_lointain).
// La couleur par sommet porte la teinte du terrain (prés, roche, neige) et, en alpha, la part de
// forêt : là, le shader dessine des houppiers sombres et serrés. La brume de l'environnement fait le reste.
#include "res://shaders/bruit.gdshaderinc"

uniform vec3 foret_sombre : source_color = vec3(0.1, 0.15, 0.09);
uniform vec3 foret_claire : source_color = vec3(0.2, 0.27, 0.15);
uniform float taille_arbres = 7.0;

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_monde.xz;
	float detail = fbm(p * 0.08);
	float houppiers = bruit(p / taille_arbres) * 0.6 + bruit(p / (taille_arbres * 0.45)) * 0.4;
	vec3 foret = mix(foret_sombre, foret_claire, smoothstep(0.35, 0.75, houppiers));
	vec3 terrain = COLOR.rgb * (0.82 + 0.36 * detail);
	float part_foret = smoothstep(0.2, 0.6, COLOR.a + (detail - 0.5) * 0.4);
	ALBEDO = mix(terrain, foret, part_foret);
	ROUGHNESS = 0.96;
}

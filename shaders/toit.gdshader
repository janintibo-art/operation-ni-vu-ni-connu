shader_type spatial;
// Toit en carton bitumé : bandes parallèles à la pente et usure.
#include "res://shaders/bruit.gdshaderinc"

uniform vec3 couleur : source_color = vec3(0.2, 0.21, 0.2);
uniform float largeur_bande = 0.9;

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float b = fract((pos_monde.y * 1.4 + pos_monde.z * 0.0) / largeur_bande);
	float recouvrement = smoothstep(0.0, 0.08, b);
	float n = fbm(pos_monde.xz * 1.3);
	float mousse = smoothstep(0.62, 0.85, fbm(pos_monde.xz * 0.35));
	vec3 c = couleur * (0.8 + 0.35 * n) * mix(0.6, 1.0, recouvrement);
	c = mix(c, vec3(0.28, 0.33, 0.22), mousse * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.8;
}

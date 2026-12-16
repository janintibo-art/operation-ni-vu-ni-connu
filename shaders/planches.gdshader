shader_type spatial;
// Bardage en planches horizontales, calculé en coordonnées monde :
// pas d'UV à préparer, les murs générés par CSG s'habillent tout seuls.
#include "res://shaders/bruit.gdshaderinc"

uniform vec3 couleur : source_color = vec3(0.42, 0.33, 0.24);
uniform float hauteur_planche = 0.22;
uniform float variation = 0.22;
uniform float usure = 0.35;

varying vec3 pos_monde;
varying vec3 normale_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(normale_monde);
	// Coordonnée le long de la planche : x ou z selon l'orientation du mur.
	float le_long = n.x > n.z ? pos_monde.z : pos_monde.x;
	float rang = floor(pos_monde.y / hauteur_planche);
	float dans = fract(pos_monde.y / hauteur_planche);
	float teinte = hash12(vec2(rang, floor(le_long / 3.1 + rang * 0.37)));
	float fibres = fbm(vec2(le_long * 3.0, pos_monde.y * 40.0));
	float joint = smoothstep(0.0, 0.06, dans) * smoothstep(1.0, 0.94, dans);
	float taches = smoothstep(0.55, 0.8, fbm(pos_monde.xz * 0.7 + pos_monde.y * 0.9));
	vec3 c = couleur * (1.0 - variation * 0.5 + variation * teinte);
	c *= 0.85 + 0.3 * fibres;
	c = mix(c, c * 0.55, taches * usure);
	c *= mix(0.35, 1.0, joint);
	if (n.y > 0.7) {
		c = couleur * (0.8 + 0.3 * fibres);
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
}

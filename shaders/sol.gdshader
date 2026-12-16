shader_type spatial;
// Sol de la vallée : herbe rase, terre battue du camp, allées plus claires.
#include "res://shaders/bruit.gdshaderinc"

uniform vec3 herbe : source_color = vec3(0.33, 0.38, 0.22);
uniform vec3 herbe_seche : source_color = vec3(0.48, 0.46, 0.3);
uniform vec3 terre : source_color = vec3(0.42, 0.36, 0.27);
uniform vec3 boue : source_color = vec3(0.3, 0.25, 0.19);
// Rectangle du camp (xmin, zmin, xmax, zmax) : terre battue à l'intérieur.
uniform vec4 camp = vec4(-32.0, -28.0, 32.0, 30.0);

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_monde.xz;
	float n = fbm(p * 0.15);
	float d = fbm(p * 1.7);
	vec2 dedans = step(camp.xy - vec2(3.0), p) * step(p, camp.zw + vec2(3.0));
	float zone_camp = dedans.x * dedans.y;
	float bord = smoothstep(0.35, 0.65, n + 0.25 * fbm(p * 0.6));
	vec3 nature = mix(herbe, herbe_seche, bord);
	vec3 pietine = mix(terre, boue, smoothstep(0.55, 0.75, fbm(p * 0.4 + 7.0)));
	float herbe_camp = smoothstep(0.62, 0.8, fbm(p * 0.5 + 3.0));
	vec3 c = mix(nature, mix(pietine, nature, herbe_camp * 0.7), zone_camp);
	c *= 0.82 + 0.3 * d;
	ALBEDO = c;
	ROUGHNESS = 0.97;
}

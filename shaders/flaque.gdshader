shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Flaques (lot 6, modèles Blender flaque_a/b/c). Couleur par sommet : rouge = eau, alpha = opacité.
// L'eau, presque noire et très lisse, reflète le ciel ; de petites rides bougent avec le vent.
// Autour, une auréole de boue humide s'efface dans le sol.
#include "res://shaders/bruit.gdshaderinc"

uniform sampler2D boue_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 couleur_eau : source_color = vec3(0.05, 0.05, 0.045);
uniform float force_rides = 0.04;
uniform float vitesse_rides = 0.35;

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_monde.xz;
	float eau = smoothstep(0.3, 0.9, COLOR.r);
	vec3 boue = texture(boue_couleur, p / 1.5).rgb * 0.75;
	// Rides : deux bruits qui glissent l'un contre l'autre.
	vec2 t = vec2(TIME * vitesse_rides, TIME * vitesse_rides * 0.7);
	float h0 = bruit(p * 1.5 + t);
	float h1 = bruit(p * 1.5 + t + vec2(0.05, 0.0));
	float h2 = bruit(p * 1.5 + t + vec2(0.0, 0.05));
	vec2 pente = vec2(h1 - h0, h2 - h0) * force_rides * 20.0 * eau;
	ALBEDO = mix(boue, couleur_eau, eau);
	ROUGHNESS = mix(0.45, 0.03, eau);
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.9, eau);
	vec3 n_monde = normalize(vec3(-pente.x, 1.0, -pente.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_monde, 0.0)).xyz);
	ALPHA = COLOR.a * mix(0.85, 1.0, eau);
}

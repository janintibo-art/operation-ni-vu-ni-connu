shader_type spatial;
// Sol de la vallée (lot 6) : herbe rase dehors, terre battue dans le camp, gravier des allées et de
// la route (avec ornières boueuses), boue dans les creux. Textures PBR faites par
// tools/blender/textures_objets.py (herbe, terre_battue, gravier, boue), posées au mètre en coordonnées
// du monde ; le bruit à grande échelle casse la répétition et dessine les zones.
#include "res://shaders/bruit.gdshaderinc"

uniform sampler2D herbe_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D herbe_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terre_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravier_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravier_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D boue_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D boue_mr : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D boue_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// Taille d'une répétition de texture, en mètres.
uniform float echelle_herbe = 1.6;
uniform float echelle_terre = 1.8;
uniform float echelle_gravier = 1.2;
// Teintes à grande échelle de la vallée (multiplient les textures).
uniform vec3 teinte_herbe : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 teinte_herbe_seche : source_color = vec3(1.25, 1.12, 0.85);
// Rectangle du camp (xmin, zmin, xmax, zmax) : terre battue à l'intérieur.
uniform vec4 camp = vec4(-32.0, -28.0, 32.0, 30.0);
// Chemins de gravier : (centre x, centre z, demi-largeur x, demi-longueur z). Le premier est la route,
// la seule qui a des ornières (deux bandes de boue parallèles à l'axe z).
uniform vec4 chemins[6];
uniform int nombre_chemins = 0;
uniform float ecart_ornieres = 0.8;

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float rectangle_doux(vec2 p, vec4 r, float flou) {
	vec2 d = abs(p - r.xy) - r.zw;
	return 1.0 - smoothstep(-flou, flou, max(d.x, d.y));
}

void fragment() {
	vec2 p = pos_monde.xz;
	float grand = fbm(p * 0.15);
	float bord_bruit = fbm(p * 1.3) - 0.5;

	// Zones.
	float zone_camp = rectangle_doux(p, vec4((camp.xy + camp.zw) * 0.5, (camp.zw - camp.xy) * 0.5 + vec2(3.0)), 1.5 + 2.0 * bord_bruit);
	float chemin = 0.0;
	float orniere = 0.0;
	for (int i = 0; i < nombre_chemins; i++) {
		vec4 r = chemins[i];
		float c = rectangle_doux(p + vec2(bord_bruit) * 0.35, r, 0.25);
		chemin = max(chemin, c);
		if (i == 0) {
			float x = abs(p.x - r.x + 0.12 * sin(p.y * 0.21));
			float trace = 1.0 - smoothstep(0.12, 0.3, abs(x - ecart_ornieres));
			trace *= 0.45 + 0.55 * smoothstep(0.3, 0.55, fbm(p * vec2(0.6, 0.15)));
			orniere = max(orniere, trace * c);
		}
	}
	float creux = smoothstep(0.58, 0.72, fbm(p * 0.4 + 7.0));
	float herbe_camp = smoothstep(0.64, 0.8, fbm(p * 0.5 + 3.0));
	float seche = smoothstep(0.35, 0.65, grand + 0.25 * fbm(p * 0.6));

	// Textures.
	vec2 uv_h = p / echelle_herbe;
	vec2 uv_t = p / echelle_terre;
	vec2 uv_g = p / echelle_gravier;
	vec2 uv_b = p / 1.5;
	// Herbe : deuxième lecture tournée et plus grande, mêlée par un bruit, pour casser la répétition.
	vec2 uv_h2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (echelle_herbe * 2.3) + vec2(0.37, 0.71);
	float m_h = smoothstep(0.35, 0.65, fbm(p * 0.35 + 11.0));
	vec3 c_herbe = mix(texture(herbe_couleur, uv_h).rgb, texture(herbe_couleur, uv_h2).rgb, m_h)
		* mix(teinte_herbe, teinte_herbe_seche, seche);
	vec3 c_terre = texture(terre_couleur, uv_t).rgb;
	vec3 c_gravier = texture(gravier_couleur, uv_g).rgb;
	vec3 c_boue = texture(boue_couleur, uv_b).rgb;
	vec3 n_herbe = texture(herbe_normale, uv_h).rgb;
	vec3 n_terre = texture(terre_normale, uv_t).rgb;
	vec3 n_gravier = texture(gravier_normale, uv_g).rgb;
	vec3 n_boue = texture(boue_normale, uv_b).rgb;
	float r_boue = texture(boue_mr, uv_b).g;

	// Mélange : dehors l'herbe ; dans le camp la terre battue, un peu d'herbe le long des murs et
	// de la boue dans les creux ; par-dessus, le gravier des chemins et les ornières.
	float t_terre = zone_camp * (1.0 - herbe_camp * 0.75);
	float t_boue = max(zone_camp * creux * 0.85, orniere * 0.9);
	float t_gravier = chemin * (1.0 - orniere * 0.9);
	vec3 c = mix(c_herbe, c_terre, t_terre);
	vec3 n = mix(n_herbe, n_terre, t_terre);
	float rug = mix(0.95, 0.92, t_terre);
	c = mix(c, c_gravier, t_gravier);
	n = mix(n, n_gravier, t_gravier);
	rug = mix(rug, 0.88, t_gravier);
	c = mix(c, c_boue, t_boue);
	n = mix(n, n_boue, t_boue);
	rug = mix(rug, max(r_boue, 0.55), t_boue);

	ALBEDO = c * (0.9 + 0.2 * grand);
	ROUGHNESS = rug;
	// Le sol est horizontal : la normale de texture passe directement en repère monde
	// (u = +x, v = +z, vert de la carte vers -z), puis en repère vue.
	vec3 nt = n * 2.0 - 1.0;
	vec3 n_monde = normalize(vec3(nt.x, nt.z, -nt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_monde, 0.0)).xyz);
}

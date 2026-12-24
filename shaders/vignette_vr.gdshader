// Vignette de confort VR (doc 05 : « vignette optionnelle ») : pendant un déplacement au stick ou une
// rotation continue, le bord du champ de vision s'assombrit, ce qui réduit le mal des transports.
// Posée sur un grand carré collé devant la caméra du casque ; l'angle est mesuré dans le repère de
// chaque œil (VERTEX est en coordonnées de vue), donc la même vignette pour les deux yeux.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// 0 : invisible ; 1 : noir complet au bord.
uniform float force : hint_range(0.0, 1.0) = 0.0;
// Angle (radians, depuis l'axe du regard) où l'assombrissement commence, puis largeur du dégradé.
uniform float angle_interieur = 0.87;
uniform float largeur = 0.35;

void fragment() {
	vec3 dir = normalize(VERTEX);
	float angle = acos(clamp(-dir.z, -1.0, 1.0));
	ALBEDO = vec3(0.0);
	ALPHA = force * smoothstep(angle_interieur, angle_interieur + largeur, angle);
}

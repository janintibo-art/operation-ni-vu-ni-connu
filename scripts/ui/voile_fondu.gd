class_name VoileFondu
extends Node
## Voile noir des déplacements imposés (sortie de service, retour au point sûr) : l'image passe au
## noir d'un coup, le joueur est déplacé, puis l'image revient en DUREE secondes. Sur PC, un rectangle
## sous les textes de l'interface ; en VR, un écran noir collé devant la caméra du casque (sans test
## de profondeur), pour ne jamais montrer le déplacement lui-même. VR non testée en casque.

const DUREE := 0.6
## Temps passé tout noir avant que l'image revienne (s).
const PAUSE := 0.08

## 0 : rien ; 1 : tout noir.
var opacite := 0.0:
	set = _regler_opacite
var _rect: ColorRect
var _ecran: MeshInstance3D
var _tween: Tween


## interface : la couche 2D du niveau ; camera_vr : la caméra du casque, ou null sur PC.
func installer(interface: CanvasLayer, camera_vr: Node3D = null) -> void:
	_rect = ColorRect.new()
	_rect.name = "Voile"
	_rect.color = Color(0, 0, 0, 0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	interface.add_child(_rect)
	interface.move_child(_rect, 0)
	if camera_vr:
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = Material.RENDER_PRIORITY_MAX
		m.albedo_color = Color(0, 0, 0, 0)
		_ecran = MeshInstance3D.new()
		_ecran.name = "Voile"
		_ecran.mesh = q
		_ecran.material_override = m
		_ecran.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ecran.position = Vector3(0, 0, -0.15)
		_ecran.visible = false
		camera_vr.add_child(_ecran)


## Noir tout de suite, puis l'image revient.
func cligner(duree := DUREE) -> void:
	if _tween:
		_tween.kill()
	opacite = 1.0
	_tween = create_tween()
	_tween.tween_property(self, "opacite", 0.0, duree).set_delay(PAUSE)


func _regler_opacite(a: float) -> void:
	opacite = clampf(a, 0.0, 1.0)
	if _rect:
		_rect.color.a = opacite
		_rect.visible = opacite > 0.0
	if _ecran:
		(_ecran.material_override as StandardMaterial3D).albedo_color.a = opacite
		_ecran.visible = opacite > 0.0

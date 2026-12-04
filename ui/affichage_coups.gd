class_name AffichageCoups
extends Control
# Reçoit les coups de la logique et crée un chiffre pour chacun.

const DELAI_ENTRE_COUPS := 0.15
const DECALAGE_COTE := 25.0

var camera: Camera3D
var vues: Dictionary  # Entite -> EntiteVue


func _init(p_camera: Camera3D, p_vues: Dictionary):
	camera = p_camera
	vues = p_vues
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func afficher(coups: Array[Coup]):
	for i in coups.size():
		var coup := coups[i]
		if not vues.has(coup.cible):
			continue
		var vue: EntiteVue = vues[coup.cible]
		var tete := vue.global_position + Vector3.UP * vue.hauteur()
		var point := camera.unproject_position(tete)
		point.x += randf_range(-DECALAGE_COTE, DECALAGE_COTE)
		add_child(ChiffreFlottant.new(coup, point, i * DELAI_ENTRE_COUPS))

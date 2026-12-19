extends Node3D
## Instancier sous un noeud EauOrganique. La brume épouse ses berges.
## Aucun changement au maillage, au matériau ou aux règles de déplacement.

const SHADER_BRUME := preload("res://vue/brume_eau.gdshader")

@export_range(0.0, 0.35, 0.01) var intensite := 0.16
@export var couleur := Color(0.72, 0.66, 0.88, 1.0)
@export_range(0.0, 0.5, 0.01) var vitesse := 0.10
@export_range(0.25, 2.0, 0.05) var echelle := 0.85
@export_range(0.04, 0.40, 0.01) var hauteur := 0.10
## Laisser lisibles les cases de combat ; l'eau de décor garde sa brume.
@export var visible_en_combat := false

var eau: EauOrganique
var couches: Array[MeshInstance3D] = []


func _ready() -> void:
	eau = get_parent() as EauOrganique
	if eau == null:
		push_warning("BrumeEau doit être enfant d'un noeud EauOrganique.")
		set_process(false)
		return

	# Les enfants sont initialisés avant leur parent : attendre son masque.
	if not eau.is_node_ready():
		await eau.ready
	if eau.champ_berges == null or eau.maillage_initial == null:
		push_warning("BrumeEau : contour d'eau indisponible.")
		set_process(false)
		return

	# Alignement automatique avec le champ local du parent.
	transform = Transform3D.IDENTITY
	creer_couche(0.0, hauteur, 2)
	creer_couche(1.0, hauteur + 0.12, 3)
	actualiser_visibilite()


func creer_couche(indice: float, elevation: float, priorite: int) -> void:
	var plan := PlaneMesh.new()
	plan.size = eau.taille_champ
	var centre := eau.origine_champ + eau.taille_champ * 0.5
	var niveau := eau.maillage_initial.get_aabb().get_center().y
	plan.center_offset = Vector3(centre.x, niveau + elevation, centre.y)

	var mat := ShaderMaterial.new()
	mat.shader = SHADER_BRUME
	# Après l'eau transparente, sans désactiver son test de profondeur.
	mat.render_priority = priorite
	mat.set_shader_parameter("champ_berges", eau.champ_berges)
	mat.set_shader_parameter("origine_champ", eau.origine_champ)
	mat.set_shader_parameter("taille_champ", eau.taille_champ)
	mat.set_shader_parameter("distance_max", EauOrganique.DISTANCE_MAX)
	mat.set_shader_parameter("irregularite", eau.irregularite)
	mat.set_shader_parameter("intensite", intensite)
	mat.set_shader_parameter("couleur_brume", couleur)
	mat.set_shader_parameter("vitesse", vitesse)
	mat.set_shader_parameter("echelle", echelle)
	mat.set_shader_parameter("couche", indice)

	var voile := MeshInstance3D.new()
	voile.name = "VoileBas" if indice == 0.0 else "VoileHaut"
	voile.mesh = plan
	voile.material_override = mat
	voile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(voile)
	couches.append(voile)


func _process(_delta: float) -> void:
	actualiser_visibilite()


func actualiser_visibilite() -> void:
	if not is_instance_valid(eau) or couches.is_empty():
		return
	var montrer := (visible_en_combat or eau.mesh == eau.maillage_organique)
	for voile in couches:
		if voile.visible != montrer:
			voile.visible = montrer

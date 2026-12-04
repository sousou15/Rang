class_name EntiteVue
extends Node3D
# Tout ce qui est visuel pour une entité : animations, orientation, hauteur.
# À mettre sur la racine de chaque scène de personnage / mob.
# Les réglages se font dans l'Inspecteur de chaque scène (valeurs par défaut = Flambeur).

@export var anim_repos := "Idle_3"
@export var anim_marche := "Walking"
# Vitesse de lecture de la marche (1.0 = normale). Walking dure 1,03 s par cycle,
# alors qu'on traverse 4 cases/s : ~3 pour que les pas collent.
@export var vitesse_marche := 3.0
# Nom d'un état actif -> animation de repos à utiliser tant qu'il dure.
@export var repos_par_etat: Dictionary[String, String] = {"Aura de Sang": "Idle_8"}
# Hauteur en mètres (réelle, échelle comprise). 0 = calculée automatiquement
# d'après le modèle. À renseigner seulement si le calcul auto est faux.
@export var hauteur_manuelle := 0.0
# Si le modèle regarde du mauvais côté, mettre 180 (ou 90 / -90).
@export var decalage_rotation := 0.0
@export var duree_fondu := 0.2

var lecteur: AnimationPlayer


func _ready():
	lecteur = find_child("AnimationPlayer", true, false) as AnimationPlayer
	var aucun: Array[Etat] = []
	jouer_repos(aucun)
	# Temporaire : pour vérifier la hauteur calculée (à retirer quand c'est bon)
	print("%s : hauteur %.2f m" % [name, hauteur()])


# Hauteur réelle de l'entité, du sol au sommet de la tête (en mètres).
func hauteur() -> float:
	if hauteur_manuelle > 0.0:
		return hauteur_manuelle
	var haut := 0.0
	for noeud in find_children("*", "MeshInstance3D", true, false):
		var maillage := noeud as MeshInstance3D
		var relatif := global_transform.affine_inverse() * maillage.global_transform
		var boite := relatif * maillage.get_aabb()
		haut = maxf(haut, boite.end.y)
	return haut * global_transform.basis.get_scale().y


func jouer_marche():
	_jouer(anim_marche, vitesse_marche)


func jouer_repos(etats: Array[Etat]):
	var clip := anim_repos
	for etat: Etat in etats:
		if repos_par_etat.has(etat.nom):
			clip = repos_par_etat[etat.nom]
			break
	_jouer(clip, 1.0)


# direction : pas sur la grille, ex. Vector2i(1, 0) = vers +X, Vector2i(0, -1) = vers -Z
func regarder(direction: Vector2i):
	if direction == Vector2i.ZERO:
		return
	rotation.y = atan2(float(direction.x), float(direction.y)) + deg_to_rad(decalage_rotation)


func _jouer(clip: String, vitesse: float):
	if lecteur == null or not lecteur.has_animation(clip):
		return
	if lecteur.is_playing() and lecteur.current_animation == clip:
		return
	lecteur.play(clip, duree_fondu, vitesse)

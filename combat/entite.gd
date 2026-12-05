class_name Entite
extends RefCounted

var nom: String
var pv_max: int
var boucliers: Array[Bouclier] = []
var pv: int
var pa_max: int
var pa: int
var pm_max: int
var pm: int
var cellule: Vector2i
var equipe: int
var lancers_ce_tour := {}
var relances := {}
var etats: Array[Etat] = []
var sorts: Array[Sort] = []
var ia: Ia = null

var caracteristiques := Caracteristiques.new()


func _init(
	p_nom: String,
	p_pv: int,
	p_pa: int,
	p_pm: int,
	p_cellule: Vector2i,
	p_equipe: int,
):
	nom = p_nom
	pv_max = p_pv
	pv = p_pv
	pa_max = p_pa
	pa = p_pa
	pm_max = p_pm
	pm = p_pm
	cellule = p_cellule
	equipe = p_equipe


func bonus_degats(couleur: int) -> int:
	var total := 0
	for etat_actif in etats:
		if etat_actif.couleur == couleur:
			total += etat_actif.bonus_degats
	return total


func total_bouclier() -> int:
	var total := 0

	for bouclier in boucliers:
		total += bouclier.points

	return total


func ajouter_bouclier(points: int, duree: int) -> int:
	if pv <= 0 or points <= 0 or duree <= 0:
		return 0

	boucliers.append(Bouclier.new(points, duree))

	return points


func recevoir_degats(
	quantite: int,
	couleur: int,
	critique: bool = false
) -> Coup:
	var restants := maxi(0, quantite)
	var absorbes := 0

	while restants > 0 and not boucliers.is_empty():
		var bouclier := boucliers[0]

		var absorption := mini(
			restants, bouclier.points
		)

		bouclier.points -= absorption
		restants -= absorption
		absorbes += absorption

		if bouclier.points <= 0:
			boucliers.pop_front()

	pv = maxi(0, pv - restants)

	var coup := Coup.new(
		self, restants, couleur, false, critique
	)

	coup.bouclier_absorbe = absorbes

	return coup


func diminuer_duree_boucliers() -> int:
	var points_expires := 0

	for i in range(boucliers.size() - 1, -1, -1):
		var bouclier := boucliers[i]

		bouclier.tours_restants -= 1

		if bouclier.tours_restants <= 0:
			points_expires += bouclier.points
			boucliers.remove_at(i)

	return points_expires

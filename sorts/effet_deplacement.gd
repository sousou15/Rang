class_name EffetDeplacement
extends Effet

enum TypeDeplacement {
	POUSSEE,
	ATTRACTION,
	TELEPORTATION,
	RAPPROCHEMENT
}

@export var type_deplacement := TypeDeplacement.POUSSEE
@export var nombre_cases := 2


func appliquer_en_combat(
	etat: EtatCombat, lanceur: Entite, cible: Entite
) -> Coup:
	if cible == lanceur or cible.pv <= 0 or lanceur.pv <= 0:
		return null

	var difference := cible.cellule - lanceur.cellule

	# Les déplacements forcés se font en ligne droite
	if difference.x != 0 and difference.y != 0:
		return null

	var direction := difference.sign()

	match type_deplacement:
		TypeDeplacement.POUSSEE:
			etat.deplacer_en_ligne(
				cible, direction, nombre_cases
			)

		TypeDeplacement.ATTRACTION:
			etat.deplacer_en_ligne(
				cible, -direction, nombre_cases
			)

		TypeDeplacement.RAPPROCHEMENT:
			etat.deplacer_en_ligne(
				lanceur, direction, nombre_cases
			)

	return null


func appliquer_sur_case(
	etat: EtatCombat, lanceur: Entite, cellule: Vector2i
) -> void:
	if type_deplacement == TypeDeplacement.TELEPORTATION:
		if lanceur.pv > 0:
			etat.deplacer_force(lanceur, cellule, true)


func case_valide(
	etat: EtatCombat, _lanceur: Entite, cellule: Vector2i
) -> bool:
	if type_deplacement == TypeDeplacement.TELEPORTATION:
		return etat.cellule_libre(cellule)

	return true


func infos_infobulle(_lanceur: Entite) -> Dictionary:
	var texte := ""

	match type_deplacement:
		TypeDeplacement.POUSSEE:
			texte = "Pousse de %d case(s)" % nombre_cases

		TypeDeplacement.ATTRACTION:
			texte = "Attire de %d case(s)" % nombre_cases

		TypeDeplacement.RAPPROCHEMENT:
			texte = "Rapproche de %d case(s)" % nombre_cases

		TypeDeplacement.TELEPORTATION:
			return {
				"type": "neutre",
				"texte": "Téléporte sur la case ciblée",
				"afficher_filtre": false,
				"detail": "Destination libre obligatoire"
			}

	return {
		"type": "neutre",
		"texte": texte,
		"detail": "Déplacement sans consommation de PM"
	}

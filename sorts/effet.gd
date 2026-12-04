class_name Effet
extends Resource

enum Filtre { ENNEMIS, ALLIES, TOUS }

@export var filtre := Filtre.ENNEMIS


func concerne(lanceur: Entite, entite: Entite) -> bool:
	match filtre:
		Filtre.ENNEMIS:
			return entite.equipe != lanceur.equipe
		Filtre.ALLIES:
			return entite.equipe == lanceur.equipe
	return true


func appliquer(_lanceur: Entite, _cible: Entite) -> Coup:
	return null


func appliquer_en_combat(
	_etat: EtatCombat, lanceur: Entite, cible: Entite
) -> Coup:
	return appliquer(lanceur, cible)


func appliquer_sur_case(
	_etat: EtatCombat, _lanceur: Entite, _cellule: Vector2i
) -> void:
	pass


func case_valide(
	_etat: EtatCombat, _lanceur: Entite, _cellule: Vector2i
) -> bool:
	return true

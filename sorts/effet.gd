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


# Renvoie le coup à afficher, ou null s'il n'y en a pas
func appliquer(_lanceur: Entite, _cible: Entite) -> Coup:
	return null

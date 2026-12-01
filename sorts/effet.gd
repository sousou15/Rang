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


func appliquer(_lanceur: Entite, _cible: Entite) -> void:
	pass

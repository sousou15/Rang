class_name EffetRetraitPA
extends EffetVariationPoints

@export_range(0, 20, 1, "or_greater")
var nombre_pa := 2


func appliquer(lanceur: Entite, cible: Entite) -> Coup:
	return appliquer_points(
		lanceur,
		cible,
		Coup.Nature.PA,
		-maxi(0, nombre_pa)
	)

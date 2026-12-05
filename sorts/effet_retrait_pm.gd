class_name EffetRetraitPM
extends Effet

@export_range(0, 20, 1, "or_greater")
var nombre_pm := 2


func appliquer(_lanceur: Entite, cible: Entite) -> Coup:
	if cible.pv <= 0:
		return null

	var perte := mini(
		maxi(0, nombre_pm),
		maxi(0, cible.pm)
	)

	if perte == 0:
		return null

	cible.pm -= perte

	return Coup.variation(
		cible, Coup.Nature.PM, -perte
	)

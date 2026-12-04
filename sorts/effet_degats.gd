class_name EffetDegats
extends Effet

@export var degats_min := 12
@export var degats_max := 15
@export_enum("Rouge", "Bleu", "Jaune", "Vert", "Mauve") var couleur := 0


func calculer_degats(
	lanceur: Entite, cible: Entite, jet: int
) -> int:
	var puissance := lanceur.caracteristiques.puissance(couleur)
	var intensite := lanceur.caracteristiques.intensite
	var densite := maxi(0, cible.caracteristiques.densite(couleur))
	var bonus_aura := lanceur.bonus_degats(couleur)

	var multiplicateur := maxf(
		0.0, (100.0 + puissance + intensite) / 100.0
	)

	var degats_bruts := jet * multiplicateur + bonus_aura
	var reduction := 100.0 / (100.0 + densite)

	return maxi(0, roundi(degats_bruts * reduction))


func appliquer(lanceur: Entite, cible: Entite) -> Coup:
	var jet := randi_range(degats_min, degats_max)
	var degats := calculer_degats(lanceur, cible, jet)

	cible.pv = maxi(0, cible.pv - degats)

	return Coup.new(cible, degats, couleur)

class_name EffetDegats
extends Effet

@export var degats_min := 12
@export var degats_max := 15
@export_enum("Rouge", "Bleu", "Jaune", "Vert", "Mauve") var couleur := 0


func calculer_degats(
	lanceur: Entite,
	cible: Entite,
	jet: int,
	critique: bool = false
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

	var degats := degats_bruts * reduction

	if critique:
		var amplification := lanceur.caracteristiques.amplification
		degats *= 1.0 + maxf(0.0, amplification) / 100.0

	return maxi(0, roundi(degats))


func appliquer(lanceur: Entite, cible: Entite) -> Coup:
	var jet := randi_range(degats_min, degats_max)
	var chance := clampi(lanceur.caracteristiques.critique, 0, 100)
	var critique := randi_range(1, 100) <= chance

	var degats := calculer_degats(lanceur, cible, jet, critique)

	cible.pv = maxi(0, cible.pv - degats)

	return Coup.new(cible, degats, couleur, false, critique)

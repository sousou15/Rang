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
	var densite := 0

	if cible != null:
		densite = cible.caracteristiques.densite(couleur)
		print("Dégâts sur ", cible.nom, " | Couleur : ", couleur, " | Densité : ", densite)
	var bonus_aura := lanceur.bonus_degats(couleur)

	var multiplicateur := maxf(
		0.0, (100.0 + puissance + intensite) / 100.0
	)

	var degats_bruts := jet * multiplicateur + bonus_aura

	var reduction := 1.0

	if densite >= 0:
		reduction = 100.0 / (100.0 + densite)
	else:
		reduction = 2.0 - 100.0 / (100.0 + absf(densite))

	var degats := degats_bruts * reduction

	if critique:
		var amplification := lanceur.caracteristiques.amplification
		degats *= 1.0 + maxf(0.0, amplification) / 100.0

	return maxi(0, roundi(degats))


func infos_infobulle(lanceur: Entite) -> Dictionary:
	var minimum := calculer_degats(
		lanceur, null, degats_min
	)

	var maximum := calculer_degats(
		lanceur, null, degats_max
	)

	var critique_min := calculer_degats(
		lanceur, null, degats_min, true
	)

	var critique_max := calculer_degats(
		lanceur, null, degats_max, true
	)

	return {
		"type": "degats",
		"couleur": couleur,
		"texte": "%d à %d dégâts %s" % [
			minimum,
			maximum,
			NOMS_COULEURS[couleur]
		],
		"detail": "Base : %d–%d | Critique : %d–%d" % [
			degats_min,
			degats_max,
			critique_min,
			critique_max
		]
	}


func appliquer(lanceur: Entite, cible: Entite) -> Coup:
	var jet := randi_range(degats_min, degats_max)

	var chance := clampi(
		lanceur.caracteristiques.critique, 0, 100
	)

	var critique := randi_range(1, 100) <= chance

	var degats := calculer_degats(
		lanceur, cible, jet, critique
	)

	var absorbes := cible.recevoir_degats(degats)

	var coup := Coup.new(
		cible,
		degats - absorbes,
		couleur,
		false,
		critique
	)

	coup.bouclier_absorbe = absorbes

	return coup

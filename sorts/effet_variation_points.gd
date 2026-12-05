class_name EffetVariationPoints
extends Effet


func calculer_retrait(
	_lanceur: Entite,
	_cible: Entite,
	_nature: Coup.Nature,
	quantite: int
) -> int:
	# Future mécanique d'esquive PA / PM.
	# Pour l'instant, le retrait est garanti.
	return maxi(0, quantite)


func appliquer_points(
	lanceur: Entite,
	cible: Entite,
	nature: Coup.Nature,
	variation: int
) -> Coup:
	if cible.pv <= 0 or variation == 0:
		return null

	var avant: int

	match nature:
		Coup.Nature.PA:
			avant = cible.pa
		Coup.Nature.PM:
			avant = cible.pm
		_:
			return null

	var variation_effective := variation

	if variation < 0:
		var retrait := calculer_retrait(
			lanceur,
			cible,
			nature,
			absi(variation)
		)

		variation_effective = -clampi(
			retrait,
			0,
			mini(absi(variation), maxi(0, avant))
		)

	if variation_effective == 0:
		return null

	match nature:
		Coup.Nature.PA:
			cible.pa += variation_effective
		Coup.Nature.PM:
			cible.pm += variation_effective

	return Coup.variation(
		cible,
		nature,
		variation_effective
	)


func infos_points(
	nature: Coup.Nature,
	variation: int
) -> Dictionary:
	var unite := "PA" if nature == Coup.Nature.PA else "PM"

	var signe := "+" if variation >= 0 else "-"

	return {
		"type": unite.to_lower(),
		"texte": "%s%d %s" % [
			signe,
			absi(variation),
			unite
		],
		"detail": "Variation immédiate"
	}

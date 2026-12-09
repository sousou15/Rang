class_name RecompensesCombat
extends RefCounted

var equipe_gagnante := -1
var experience := 0
var monnaie := 0
# Identifiant -> {objet: ObjetButin, quantite: int}
var objets: Dictionary = {}


static func calculer(
	etat: EtatCombat,
	beneficiaire: Entite,
	definitions: Dictionary
) -> RecompensesCombat:
	var resultat := RecompensesCombat.new()
	if etat.phase != EtatCombat.Phase.TERMINE:
		return resultat

	# Une équipe gagne uniquement si elle possède encore un survivant.
	# Une absence de survivants est un match nul.
	for entite in etat.entites:
		if entite.pv > 0:
			resultat.equipe_gagnante = entite.equipe
			break

	if beneficiaire == null or beneficiaire.equipe != resultat.equipe_gagnante:
		return resultat

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	for entite in etat.participants:
		if entite.equipe == beneficiaire.equipe or entite.pv > 0:
			continue

		var monstre := definitions.get(entite) as DefinitionMonstre
		if monstre == null:
			continue

		resultat.experience += maxi(0, monstre.experience)
		resultat.monnaie += maxi(0, monstre.monnaie)

		if monstre.table_butin == null:
			continue

		for entree in monstre.table_butin.entrees:
			if entree == null:
				continue

			var quantite := entree.tirer(rng)
			if quantite > 0:
				resultat.ajouter_objet(entree.objet, quantite)

	return resultat


func ajouter_objet(objet: ObjetButin, quantite: int) -> void:
	if objet == null or quantite <= 0:
		return

	var cle := objet.identifiant.strip_edges()
	if cle.is_empty():
		return

	if objets.has(cle):
		var ligne: Dictionary = objets[cle]
		ligne["quantite"] = int(ligne["quantite"]) + quantite
	else:
		objets[cle] = {"objet": objet, "quantite": quantite}

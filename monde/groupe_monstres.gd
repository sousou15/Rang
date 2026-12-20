class_name GroupeMonstres
extends RefCounted
## Groupe de monstres d'une instance de carte, contrôlé par le serveur.
## Aucun nœud 3D, IA ni Entite de combat n'est créé ici.

var id := 0
# Taille de l'emplacement (2, 4 ou 6), conservée pour la future réapparition.
var taille := 0
var ancre := Vector2i.ZERO
# {"definition": DefinitionMonstre, "cellule": Vector2i, "direction": Vector2i}
var membres: Array[Dictionary] = []


func niveau_total() -> int:
	var total := 0
	for membre in membres:
		var definition: DefinitionMonstre = membre["definition"]
		total += definition.niveau
	return total


func vers_dictionnaire() -> Dictionary:
	var donnees: Array[Dictionary] = []
	for membre in membres:
		var definition: DefinitionMonstre = membre["definition"]
		donnees.append({
			"monstre": definition.resource_path,
			"nom": definition.nom,
			"niveau": definition.niveau,
			"cellule": membre["cellule"],
			"direction": membre["direction"],
		})
	return {
		"id": id,
		"taille": taille,
		"ancre": ancre,
		"niveau_total": niveau_total(),
		"membres": donnees,
	}

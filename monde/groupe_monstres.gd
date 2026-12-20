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
	var marches := []
	var maintenant := Time.get_ticks_msec()
	for index in membres.size():
		if membres[index].get("fin", 0) > maintenant:
			marches.append(mouvement(index, maintenant))
	return {
		"marches": marches,
		"id": id,
		"taille": taille,
		"ancre": ancre,
		"niveau_total": niveau_total(),
		"membres": donnees,
	}


func arreter(index: int) -> void:
	for cle in ["depart", "trajet", "fin", "duree"]:
		membres[index].erase(cle)


func en_pause() -> void:
	for index in membres.size():
		arreter(index)
		membres[index].erase("decision")


func mouvement(index: int, maintenant: int) -> Dictionary:
	var m: Dictionary = membres[index]
	return {
		"id": id, "index": index, "cellule": m.cellule, "direction": m.direction,
		"depart": m.get("depart", m.cellule), "duree": m.get("duree", 0),
		"reste": maxi(0, m.get("fin", maintenant) - maintenant),
	}

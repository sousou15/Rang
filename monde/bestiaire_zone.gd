class_name BestiaireZone
extends Resource
## Une liste commune à toutes les cartes portant le même nom de zone.
## Chaque définition externe valide ne figure qu'une fois dans le tirage.

const DOSSIER := "res://donnees/bestiaires"

@export var monstres: Array[DefinitionMonstre] = []


static func chemin_pour_zone(zone: String) -> String:
	var identifiant := zone.strip_edges().to_snake_case().validate_filename()
	if identifiant.is_empty():
		return ""
	return DOSSIER.path_join(identifiant + ".tres")


# Chargement à la demande : aucune nécessité de charger tous les modèles
# de toutes les zones au lancement du serveur ou du client.
static func charger(zone: String) -> BestiaireZone:
	var chemin := chemin_pour_zone(zone)
	if chemin.is_empty() or not ResourceLoader.exists(chemin):
		return null
	var bestiaire := load(chemin) as BestiaireZone
	if bestiaire == null:
		push_warning("Bestiaire invalide : " + chemin)
	return bestiaire


# L'identifiant réseau est le chemin d'une ressource du catalogue local,
# jamais un chemin arbitraire à charger reçu d'un autre client.
func definitions_valides() -> Array[DefinitionMonstre]:
	var resultat: Array[DefinitionMonstre] = []
	var deja_vus := {}
	for definition in monstres:
		if definition == null:
			continue
		var id := definition.resource_path
		if not id.begins_with("res://") or not id.ends_with(".tres") or "::" in id \
				or definition.scene == null or definition.nom.strip_edges().is_empty() \
				or definition.niveau < 1:
			push_warning("Définition de monstre incomplète dans le bestiaire : " + id)
			continue
		if deja_vus.has(id):
			continue
		deja_vus[id] = true
		resultat.append(definition)
	return resultat


func indexer() -> Dictionary:
	var resultat := {}
	for definition in definitions_valides():
		resultat[definition.resource_path] = definition
	return resultat

class_name Personnage
extends RefCounted
# La fiche d'un personnage joueur : des données simples, sans nœud.
# Elle se convertit en dictionnaire pour passer sur le réseau
# ou être sauvegardée (plus tard dans la base de données).

const RENOMMEE := preload("res://monde/catalogue_renommee.gd")

var id := 0
var nom := ""
# Identifiant de la classe, ex. "flambeur" (voir ClassesJouables)
var classe := ""
var niveau := 1
# Valeurs permanentes du personnage, calculées par le serveur à partir
# de sa classe. Aucun coût de PA/PM ne s'applique à la marche MMO.
var pv := 0
var pv_max := 1
var pa := 0
var pa_max := 0
var pm := 0
var pm_max := 0
var caracteristiques: Dictionary = {}
var ornement := RENOMMEE.ORNEMENT_INITIAL
var titre := RENOMMEE.TITRE_INITIAL
var ornements_debloques: Array[String] = [RENOMMEE.ORNEMENT_INITIAL]
var titres_debloques: Array[String] = [RENOMMEE.TITRE_INITIAL]
# Carte où il se trouve, en coordonnées du monde [x, y]
var carte := Vector2i.ZERO
# Case où il se trouve sur cette carte
var cellule := Vector2i.ZERO


func initialiser_points() -> void:
	var definition := ClassesJouables.charger(classe)
	if definition == null:
		return
	var entite := definition.creer_entite(cellule, 0)
	pv = entite.pv
	pv_max = entite.pv_max
	pa = entite.pa
	pa_max = entite.pa_max
	pm = entite.pm
	pm_max = entite.pm_max
	caracteristiques.clear()
	for propriete in Caracteristiques.PROPRIETES:
		caracteristiques[String(propriete)] = int(entite.caracteristiques.get(propriete))


func renommee_vers_dictionnaire() -> Dictionary:
	return {
		"ornement": ornement,
		"titre": titre,
		"ornements_debloques": ornements_debloques.duplicate(),
		"titres_debloques": titres_debloques.duplicate(),
	}


func actualiser_renommee(donnees: Dictionary) -> void:
	ornement = donnees.get("ornement", RENOMMEE.ORNEMENT_INITIAL)
	titre = donnees.get("titre", RENOMMEE.TITRE_INITIAL)
	ornements_debloques.assign(donnees.get("ornements_debloques", [RENOMMEE.ORNEMENT_INITIAL]))
	titres_debloques.assign(donnees.get("titres_debloques", [RENOMMEE.TITRE_INITIAL]))


func vers_dictionnaire() -> Dictionary:
	return {
		"id": id,
		"nom": nom,
		"classe": classe,
		"niveau": niveau,
		"pv": pv,
		"pv_max": pv_max,
		"pa": pa,
		"pa_max": pa_max,
		"pm": pm,
		"pm_max": pm_max,
		"caracteristiques": caracteristiques.duplicate(),
		"renommee": renommee_vers_dictionnaire(),
		"carte": carte,
		"cellule": cellule,
	}


static func depuis_dictionnaire(donnees: Dictionary) -> Personnage:
	var personnage := Personnage.new()
	personnage.id = donnees["id"]
	personnage.nom = donnees["nom"]
	personnage.classe = donnees["classe"]
	personnage.niveau = donnees["niveau"]
	personnage.pv = donnees.get("pv", 0)
	personnage.pv_max = donnees.get("pv_max", 1)
	personnage.pa = donnees.get("pa", 0)
	personnage.pa_max = donnees.get("pa_max", 0)
	personnage.pm = donnees.get("pm", 0)
	personnage.pm_max = donnees.get("pm_max", 0)
	personnage.caracteristiques = donnees.get("caracteristiques", {}).duplicate()
	personnage.actualiser_renommee(donnees.get("renommee", {}))
	personnage.carte = donnees["carte"]
	personnage.cellule = donnees["cellule"]
	return personnage

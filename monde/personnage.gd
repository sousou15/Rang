class_name Personnage
extends RefCounted
# La fiche d'un personnage joueur : des données simples, sans nœud.
# Elle se convertit en dictionnaire pour passer sur le réseau
# ou être sauvegardée (plus tard dans la base de données).

var id := 0
var nom := ""
# Chemin de la ressource de classe, ex. "res://donnees/classes/flambeur.tres"
var classe := ""
var niveau := 1
# Carte où il se trouve, en coordonnées du monde [x, y]
var carte := Vector2i.ZERO
# Case où il se trouve sur cette carte
var cellule := Vector2i.ZERO


func vers_dictionnaire() -> Dictionary:
	return {
		"id": id,
		"nom": nom,
		"classe": classe,
		"niveau": niveau,
		"carte": carte,
		"cellule": cellule,
	}


static func depuis_dictionnaire(donnees: Dictionary) -> Personnage:
	var personnage := Personnage.new()
	personnage.id = donnees["id"]
	personnage.nom = donnees["nom"]
	personnage.classe = donnees["classe"]
	personnage.niveau = donnees["niveau"]
	personnage.carte = donnees["carte"]
	personnage.cellule = donnees["cellule"]
	return personnage

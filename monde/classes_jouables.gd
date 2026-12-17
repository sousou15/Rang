class_name ClassesJouables
extends RefCounted
# Les classes qu'un joueur peut choisir : identifiant -> fichier.
# Sur le réseau, on ne fait circuler que l'identifiant ("flambeur"),
# jamais un chemin de fichier : le serveur refuse tout ce qui n'est
# pas dans cette liste.

const LISTE := {
	"flambeur": "res://donnees/classes/flambeur.tres",
}


static func existe(id: String) -> bool:
	return LISTE.has(id)


static func charger(id: String) -> ClassePersonnage:
	return load(LISTE[id]) as ClassePersonnage

class_name Coup
extends RefCounted
# Ce qui est arrivé à une cible : données pures, sans affichage.

var cible: Entite
var valeur: int
var couleur: int
var soin: bool


func _init(p_cible: Entite, p_valeur: int, p_couleur: int, p_soin := false):
	cible = p_cible
	valeur = p_valeur
	couleur = p_couleur
	soin = p_soin

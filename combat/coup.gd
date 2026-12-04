class_name Coup
extends RefCounted

var cible: Entite
var valeur: int
var couleur: int
var soin: bool
var critique: bool


func _init(
	p_cible: Entite,
	p_valeur: int,
	p_couleur: int,
	p_soin := false,
	p_critique := false
):
	cible = p_cible
	valeur = p_valeur
	couleur = p_couleur
	soin = p_soin
	critique = p_critique

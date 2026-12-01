class_name Entite
extends RefCounted

var nom: String
var pv_max: int
var pv: int
var pa_max: int
var pa: int
var pm_max: int
var pm: int
var cellule: Vector2i
var equipe: int
var lancers_ce_tour := {}
var relances := {}


func _init(
	p_nom: String,
	p_pv: int,
	p_pa: int,
	p_pm: int,
	p_cellule: Vector2i,
	p_equipe: int,
):
	nom = p_nom
	pv_max = p_pv
	pv = p_pv
	pa_max = p_pa
	pa = p_pa
	pm_max = p_pm
	pm = p_pm
	cellule = p_cellule
	equipe = p_equipe

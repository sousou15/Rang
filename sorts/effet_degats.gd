class_name EffetDegats
extends Effet

@export var degats_min := 12
@export var degats_max := 15
@export_enum("Rouge", "Bleu", "Jaune", "Vert", "Mauve") var couleur := 0


func appliquer(_lanceur: Entite, cible: Entite) -> Coup:
	var degats := randi_range(degats_min, degats_max)
	cible.pv = max(0, cible.pv - degats)
	return Coup.new(cible, degats, couleur)

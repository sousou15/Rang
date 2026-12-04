class_name EffetDegats
extends Effet

@export var degats_min := 12
@export var degats_max := 15
@export_enum("Rouge", "Bleu", "Jaune", "Vert", "Mauve") var couleur := 0


func appliquer(lanceur: Entite, cible: Entite) -> Coup:
	var jet := randi_range(degats_min, degats_max)
	# Bonus fixe des états du lanceur pour cette couleur (ex. Aura de Sang)
	var degats := jet + lanceur.bonus_degats(couleur)
	cible.pv = max(0, cible.pv - degats)
	return Coup.new(cible, degats, couleur)

class_name EntreeButin
extends Resource

@export var objet: ObjetButin
@export_range(0.0, 100.0, 0.1) var probabilite := 100.0
@export_range(1, 1000, 1, "or_greater") var quantite_min := 1
@export_range(1, 1000, 1, "or_greater") var quantite_max := 1


func tirer(rng: RandomNumberGenerator) -> int:
	if objet == null or objet.identifiant.strip_edges().is_empty():
		return 0

	var chance := clampf(probabilite, 0.0, 100.0)
	if chance <= 0.0:
		return 0
	if chance < 100.0 and rng.randf() * 100.0 >= chance:
		return 0

	var minimum := maxi(1, mini(quantite_min, quantite_max))
	var maximum := maxi(minimum, maxi(quantite_min, quantite_max))
	return rng.randi_range(minimum, maximum)

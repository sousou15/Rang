class_name PiloteIa
extends Node
# Joue les tours des combattants contrôlés par une IA (les monstres).
# Il décide et applique les actions sur l'EtatCombat ; l'affichage
# (marche, animations, HUD) est confié aux deux fonctions reçues.

const DUREE_MIN_TOUR := 1.0
const PAUSE_ACTION := 0.4

var etat: EtatCombat
# deplacer.call(cellule) : anime et résout un déplacement.
var deplacer: Callable
# apres_action.call() : animations, retrait des morts, rafraîchissement.
var apres_action: Callable


func preparer(
	p_etat: EtatCombat,
	p_deplacer: Callable,
	p_apres_action: Callable
) -> void:
	etat = p_etat
	deplacer = p_deplacer
	apres_action = p_apres_action


# Enchaîne les tours d'IA jusqu'à ce que ce soit à un joueur de jouer.
func jouer_tours() -> void:
	while (
		etat.phase == EtatCombat.Phase.COMBAT
		and not etat.combat_termine()
		and etat.entite_active().ia != null
	):
		var entite := etat.entite_active()

		await jouer_tour()

		if etat.combat_termine():
			return

		if etat.entite_active() == entite:
			etat.fin_de_tour()

		await apres_action.call()


func jouer_tour() -> void:
	await get_tree().create_timer(DUREE_MIN_TOUR).timeout

	if etat.combat_termine():
		return

	var acteur := etat.entite_active()
	var ia := acteur.ia

	if ia == null:
		return

	for i in 20:
		if etat.combat_termine():
			return

		if etat.entite_active() != acteur:
			return

		var action := ia.prochaine_action(etat)

		match action["type"]:
			"deplacer":
				await deplacer.call(action["cellule"])

			"sort":
				if not etat.lancer_sort(
					action["sort"],
					action["cellule"]
				):
					return

				await apres_action.call()

				await get_tree().create_timer(PAUSE_ACTION).timeout

			_:
				return

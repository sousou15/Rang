class_name CompositionCombat
extends Resource

# Configuration d'une rencontre, indépendante du déroulement du combat.
# Une seule entité est contrôlée localement pour le prototype actuel.
@export var carte: Carte
@export var joueur: ClassePersonnage
@export var allies: Array[DefinitionMonstre] = []
@export var ennemis: Array[DefinitionMonstre] = []


func erreur_configuration() -> String:
	if carte == null:
		return "Aucune carte configurée."

	if joueur == null:
		return "Aucune classe de joueur configurée."

	var erreur := carte.erreur_placement(1 + allies.size(), ennemis.size())

	if not erreur.is_empty():
		return erreur

	var definitions: Array[DefinitionCombattant] = [joueur]

	for definition in allies:
		definitions.append(definition)

	for definition in ennemis:
		definitions.append(definition)

	for definition in definitions:
		if definition == null:
			return "Une définition de combattant est manquante."

		if definition.scene == null or not definition.scene.can_instantiate():
			return "Scène manquante ou invalide : %s" % definition.nom

		for sort in definition.sorts:
			if sort == null:
				return "Un sort est manquant pour : %s" % definition.nom

	return ""


func creer_participants() -> Dictionary:
	# Aucun état de combat ne doit être partagé entre deux rencontres.
	# L'ordre d'insertion est conservé par Dictionary : joueur, alliés, ennemis.
	var definitions: Dictionary[Entite, DefinitionCombattant] = {}

	if not erreur_configuration().is_empty():
		return definitions

	var cases_allies := carte.cases_de("A")
	var cases_ennemis := carte.cases_de("B")

	var entite_joueur := joueur.creer_entite(cases_allies[0], 0)
	definitions[entite_joueur] = joueur

	for i in allies.size():
		var definition := allies[i]
		var entite := definition.creer_entite(cases_allies[i + 1], 0)
		definitions[entite] = definition

	for i in ennemis.size():
		var definition := ennemis[i]
		var entite := definition.creer_entite(cases_ennemis[i], 1)
		definitions[entite] = definition

	return definitions

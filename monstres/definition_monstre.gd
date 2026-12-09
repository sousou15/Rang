class_name DefinitionMonstre
extends DefinitionCombattant

# De nouveaux comportements pourront être ajoutés sans modifier Main.
# Conserver l'ordre des valeurs déjà sérialisées dans les Resources.
enum TypeIA {
	AGRESSIVE,
	PASSIVE
}

@export var niveau := 1
@export var type_ia: TypeIA = TypeIA.AGRESSIVE


func creer_entite(
	cellule: Vector2i,
	equipe: int
) -> Entite:
	var entite := super.creer_entite(cellule, equipe)

	# Chaque monstre possède sa propre instance d'intelligence artificielle.
	match type_ia:
		TypeIA.AGRESSIVE:
			entite.ia = IaAggressive.new()
		_:
			entite.ia = Ia.new()

	return entite

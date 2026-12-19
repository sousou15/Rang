@tool
extends Node3D
## Base : réglages isolés par instance, aperçu dans l'éditeur et visibilité
## facultative en combat. Aucun changement de la carte ou de sa grille.

@export_group("Visibilité")
@export var visible_en_combat := true

var _signature: Array = []
var _delai := 0.0
var _carte: Node3D
var _visible_effet := true

func _ready() -> void:
	_actualiser()
	_signature = _reglages()
	if not Engine.is_editor_hint():
		var parent := get_parent()
		while parent != null:
			if parent is DecorCarteRang:
				_carte = parent as Node3D
				break
			parent = parent.get_parent()
	_actualiser_visibilite(true)

func _process(delta: float) -> void:
	_delai += delta
	if _delai >= 0.20:
		_delai = 0.0
		var signature := _reglages()
		if signature != _signature:
			_signature = signature
			_actualiser()
			_actualiser_visibilite(true)
		else:
			_actualiser_visibilite(false)
	_animer(delta)

func _reglages() -> Array:
	return []

func _actualiser() -> void:
	pass

func _animer(_delta: float) -> void:
	pass

func _actualiser_visibilite(force: bool) -> void:
	var valeur: Variant = get("visible_en_combat")
	var montrer: bool = true if valeur == null else bool(valeur)
	if Engine.is_editor_hint() or not is_instance_valid(_carte):
		montrer = true
	elif not bool(_carte.get("mode_tactique")):
		montrer = true
	if not force and montrer == _visible_effet:
		return
	_visible_effet = montrer
	_appliquer_visibilite(montrer)

func _appliquer_visibilite(_montrer: bool) -> void:
	pass

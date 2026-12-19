@tool
extends Node3D
## Aperçu dans l'éditeur et instances indépendantes, sans dépendance au moteur de combat.

@export_group("Visibilité")
@export var visible_en_combat := false
@export var apercu_editeur := true

var _visuel: Node3D
var _carte: Node
var _signature: Array = []
var _delai := 0.0
var _actif := false
var _initialise := false
var _temps := 0.0
var _phase := 0.0

func _ready() -> void:
	_visuel = get_node_or_null("Visuel") as Node3D
	if _visuel == null:
		return
	_phase = float(get_instance_id() % 997) * 0.173
	if not Engine.is_editor_hint():
		var parent := get_parent()
		while parent != null:
			for propriete in parent.get_property_list():
				if propriete.name == &"mode_tactique":
					_carte = parent
					break
			if _carte != null:
				break
			parent = parent.get_parent()
	_reconstruire()
	_initialise = true
	_actualiser_visibilite(true)

func _process(delta: float) -> void:
	if not _initialise or not is_instance_valid(_visuel):
		return
	_delai += delta
	if _delai >= 0.20:
		_delai = 0.0
		var signature := _reglages()
		if signature != _signature:
			_reconstruire()
			_actualiser_visibilite(true)
		else:
			_actualiser_visibilite(false)
	if _actif and is_visible_in_tree():
		_temps += delta
		_animer(delta)

func _reconstruire() -> void:
	for enfant in _visuel.get_children():
		_visuel.remove_child(enfant)
		enfant.queue_free()
	_signature = _reglages()
	_construire()

func _reglages() -> Array:
	return []

func _construire() -> void:
	pass

func _animer(_delta: float) -> void:
	pass

func _sur_visibilite(_montrer: bool) -> void:
	pass

func _actualiser_visibilite(force: bool) -> void:
	# get() peut renvoyer null brièvement lors d'un rechargement de script.
	var montrer: bool = get("apercu_editeur") != false if Engine.is_editor_hint() else true
	if not Engine.is_editor_hint() and is_instance_valid(_carte):
		if _carte.get("mode_tactique") == true:
			montrer = get("visible_en_combat") == true
	montrer = montrer and is_visible_in_tree()
	if force or montrer != _actif:
		_actif = montrer
		_visuel.visible = montrer
		_sur_visibilite(montrer)

func _ajouter_mesh(nom: String, mesh: Mesh, materiau: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = nom
	instance.mesh = mesh
	instance.material_override = materiau
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visuel.add_child(instance)
	return instance

extends Control
## Même rendu pour la prévisualisation et pour les noms en exploration.
const CATALOGUE := preload("res://monde/catalogue_renommee.gd")
const GRISAILLE := preload("res://ui/exploration/ornements/grisaille.gdshader")
const CHEMIN_ATLAS := "res://ui/exploration/ornements/atlas.png"
static var atlas: Texture2D
static var textures: Dictionary = {}

var image: TextureRect
var nom_label: Label
var titre_label: Label
var verrouille := false

static func texture_ornement(id: String) -> Texture2D:
	if not CATALOGUE.INDICES_ATLAS.has(id):
		id = CATALOGUE.ORNEMENT_INITIAL
	if textures.has(id):
		return textures[id]
	if atlas == null:
		if ResourceLoader.exists(CHEMIN_ATLAS, "Texture2D"):
			atlas = load(CHEMIN_ATLAS) as Texture2D
		else:
			var source := Image.load_from_file(CHEMIN_ATLAS)
			if source != null and not source.is_empty():
				atlas = ImageTexture.create_from_image(source)
	if atlas == null:
		return null
	var cellule: Vector2i = CATALOGUE.INDICES_ATLAS[id]
	var largeur := atlas.get_width() / 2.0
	var hauteur := atlas.get_height() / 3.0
	var region := Rect2(Vector2(cellule) * Vector2(largeur, hauteur), Vector2(largeur, hauteur))
	var tex := AtlasTexture.new()
	tex.atlas = atlas
	tex.region = region
	tex.filter_clip = true
	textures[id] = tex
	return tex


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	image = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nom_label = Label.new()
	titre_label = Label.new()
	for l: Label in [nom_label, titre_label]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.add_theme_color_override("font_shadow_color", Color("#160d20"))
		l.add_theme_constant_override("shadow_offset_y", 2)
		add_child(l)
	resized.connect(disposer)
	disposer()


func afficher(nom: String, ornement: String, titre: String, verrou := false) -> void:
	image.texture = texture_ornement(ornement)
	nom_label.text = nom
	titre_label.text = CATALOGUE.TITRES.get(titre, "") if not titre.is_empty() else ""
	titre_label.visible = not titre_label.text.is_empty()
	verrouille = verrou
	if verrou:
		var mat := ShaderMaterial.new()
		mat.shader = GRISAILLE
		image.material = mat
	else:
		image.material = null
	nom_label.add_theme_color_override("font_color", Color("#a49da9") if verrou else Color("#f5e9d7"))
	titre_label.add_theme_color_override("font_color", Color("#8d9189") if verrou else Color("#9bd58c"))
	disposer()


func disposer() -> void:
	if image == null:
		return
	# Le centre des six plaques est libre, avec de larges marges aux bords.
	var dimensions := size
	if image.texture != null:
		var rapport := image.texture.get_size()
		var facteur := minf(size.x / rapport.x, size.y / rapport.y)
		dimensions = rapport * facteur
	var origine := (size - dimensions) * 0.5
	var centre := origine + dimensions * Vector2(0.5, 0.50)
	var taille_nom := clampi(roundi(dimensions.x * 0.056), 12, 27)
	var taille_titre := clampi(roundi(dimensions.x * 0.043), 10, 19)
	nom_label.add_theme_font_size_override("font_size", taille_nom)
	titre_label.add_theme_font_size_override("font_size", taille_titre)
	var h_nom := float(taille_nom + 6)
	var h_titre := float(taille_titre + 4)
	var largeur := dimensions.x * 0.58
	var y := centre.y - h_nom / 2
	if titre_label.visible:
		y = centre.y - (h_nom + h_titre) / 2
	nom_label.position = Vector2(centre.x - largeur / 2, y)
	nom_label.size = Vector2(largeur, h_nom)
	titre_label.position = Vector2(centre.x - largeur / 2, y + h_nom - 2)
	titre_label.size = Vector2(largeur, h_titre)

extends PanelContainer
## Infobulle de groupe (MMO uniquement). Six lignes réutilisables, aucun
## traitement réseau ni reconstruction de l'interface à chaque image.

const STYLE := preload("res://ui/exploration/style_fiche.gd")

var resume: Label
var noms: Array[Label] = []
var niveaux: Array[Label] = []
var lignes: Array[HBoxContainer] = []
var dernier_id := -1
var derniere_fiche: Dictionary = {}


func _ready() -> void:
	name = "FicheGroupeMonstres"
	z_index = 45
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = 340
	var fond := STYLE.style(Color("#241b2df5"), STYLE.CUIVRE, 2, 8, 15)
	fond.shadow_color = Color("#100b17b3")
	fond.shadow_size = 6
	fond.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override("panel", fond)
	var colonne := STYLE.emplacement(self, 7)
	var titre := STYLE.texte(colonne, "Groupe de monstres", 23, STYLE.DORE)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume = STYLE.texte(colonne, "", 17, STYLE.SECONDAIRE)
	resume.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var separation := HSeparator.new()
	var ligne_cuivre := StyleBoxLine.new()
	ligne_cuivre.color = STYLE.CUIVRE.darkened(0.1)
	ligne_cuivre.thickness = 1
	separation.add_theme_stylebox_override("separator", ligne_cuivre)
	colonne.add_child(separation)
	for i in range(6):
		var h := STYLE.ligne(colonne, 12)
		var nom := STYLE.texte(h, "", 19, STYLE.TEXTE)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nom.clip_text = true
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var niveau := STYLE.texte(h, "", 17, STYLE.DORE)
		lignes.append(h)
		noms.append(nom)
		niveaux.append(niveau)
	ignorer_souris(self)
	hide()


func ignorer_souris(noeud: Node) -> void:
	if noeud is Control:
		(noeud as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for enfant in noeud.get_children():
		ignorer_souris(enfant)


func afficher(groupe: Dictionary, tete: Vector2) -> void:
	if groupe["id"] != dernier_id or groupe != derniere_fiche:
		dernier_id = groupe["id"]
		derniere_fiche = groupe.duplicate(true)
		var membres: Array = groupe["membres"]
		resume.text = "%d monstres  ·  Niveau total %d" % [membres.size(), groupe["niveau_total"]]
		for i in range(lignes.size()):
			lignes[i].visible = i < membres.size()
			if i < membres.size():
				noms[i].text = membres[i]["nom"]
				niveaux[i].text = "Niv. %d" % membres[i]["niveau"]
		reset_size()
		size = get_combined_minimum_size()
	show()
	var ecran := get_viewport_rect().size
	var y := tete.y - size.y - 12
	# Lorsque le monstre se trouve en haut de l'écran, placer à côté
	# plutôt que de masquer le modèle sous la fiche.
	if y < 0:
		global_position = Vector2(
			clampf(tete.x + 30, 0, maxf(0, ecran.x - size.x)),
			clampf(tete.y, 0, maxf(0, ecran.y - size.y)))
	else:
		global_position = Vector2(
			clampf(tete.x - size.x * 0.5, 0, maxf(0, ecran.x - size.x)),
			clampf(y, 0, maxf(0, ecran.y - size.y)))

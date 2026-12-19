extends Node

const EXPLORATION := preload("res://exploration/exploration.tscn")
var exploration: SceneExploration
var role := ""

func _ready() -> void:
	role = "serveur" if "--serveur" in OS.get_cmdline_user_args() else ("Alice" if "--nom=Alice" in OS.get_cmdline_user_args() else "Bob")
	exploration = EXPLORATION.instantiate()
	add_child(exploration)
	if role == "serveur":
		await serveur()
	else:
		await client()

func attendre(predicat: Callable, message: String, timeout := 12.0) -> bool:
	var fin := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < fin:
		if predicat.call():
			return true
		await get_tree().create_timer(0.05).timeout
	push_error(role + " : " + message)
	get_tree().quit(1)
	return false

func serveur() -> void:
	if not await attendre(func(): return Reseau.joueurs.size() == 2, "connexions"): return
	var alice: Personnage
	var bob: Personnage
	for p: Personnage in Reseau.serveur_monde.personnages.values():
		if p.nom == "Alice": alice = p
		if p.nom == "Bob": bob = p
	await get_tree().create_timer(1.0).timeout
	if alice.ornement != "terne" or bob.ornement != "terne":
		push_error("Choix interdit accepté")
		get_tree().quit(1)
		return
	Reseau.serveur_monde.debloquer_renommee(alice.id, "ornement", "maitre_spectre")
	Reseau.serveur_monde.debloquer_renommee(alice.id, "titre", "gardien_fanaux")
	if not await attendre(func(): return alice.ornement == "maitre_spectre" and alice.titre == "gardien_fanaux", "équipement serveur"): return
	if bob.ornement != "terne" or not bob.titre.is_empty():
		push_error("Bob équipé sans autorisation")
		get_tree().quit(1)
		return
	print("SERVEUR OK")
	await get_tree().create_timer(2.0).timeout
	get_tree().quit()

func client() -> void:
	if not await attendre(func(): return exploration.personnage != null and exploration.fiches_presentes.size() == 2, "présence des deux joueurs"): return
	var p := exploration.personnage
	var hud := exploration.hud_exploration
	Reseau.envoyer_renommee("ornement", "maitre_spectre")
	Reseau.envoyer_renommee("titre", "gardien_fanaux")
	if role == "Alice":
		if not await attendre(func(): return "maitre_spectre" in p.ornements_debloques and "gardien_fanaux" in p.titres_debloques, "déblocage reçu"): return
		hud.basculer_renommee()
		hud.menu_renommee.selectionner("ornement", "maitre_spectre")
		hud.menu_renommee.demander_equipement()
		if not await attendre(func(): return p.ornement == "maitre_spectre", "confirmation ornement"): return
		hud.menu_renommee.afficher_onglet(1)
		hud.menu_renommee.selectionner("titre", "gardien_fanaux")
		hud.menu_renommee.demander_equipement()
		if not await attendre(func(): return p.titre == "gardien_fanaux", "confirmation titre"): return
	else:
		var alice: Personnage
		for fiche: Personnage in exploration.fiches_presentes.values():
			if fiche.nom == "Alice": alice = fiche
		if not await attendre(func(): return alice.ornement == "maitre_spectre" and alice.titre == "gardien_fanaux", "renommée distante"): return
		var vue: EntiteVue = exploration.vues[alice.id]
		var point := exploration.camera.unproject_position(vue.global_position + Vector3.UP * float(exploration.dimensions_survol[alice.id]) * 0.5)
		if exploration.joueur_survole(point) < 0:
			push_error("Survol projeté introuvable")
			get_tree().quit(1)
			return
		hud.afficher_survol(alice, point)
		if hud.cartouche.nom_label.text != "Alice" or hud.cartouche.titre_label.text != "Gardien des Fanaux":
			push_error("Cartouche distant incorrect")
			get_tree().quit(1)
			return
	print(role, " OK")
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

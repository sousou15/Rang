extends RefCounted
## Décisions du serveur. Les membres gardent leur index toute la vie du groupe.
const PAUSE_MIN := 4000
const PAUSE_MAX := 12000
const PAS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT,
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]


# Un lien doit rester valable pour toutes les positions des deux marcheurs.
# Sur des segments droits, la distance maximale est atteinte aux extrémités.
# On exige un même graphe connexe durant tout le mouvement.
static func compact(fins: Array, departs: Array = []) -> bool:
	var liens := []
	for a in fins.size():
		liens.append([])
		for b in a:
			var d: int = fins[a].distance_squared_to(fins[b])
			if not departs.is_empty():
				d = maxi(d, departs[a].distance_squared_to(fins[b]))
				d = maxi(d, fins[a].distance_squared_to(departs[b]))
				d = maxi(d, departs[a].distance_squared_to(departs[b]))
			if d > 16:
				return false
			if d <= 4:
				liens[a].append(b)
				liens[b].append(a)
	var visites := {0: true}
	var file := [0]
	while not file.is_empty():
		for voisin in liens[file.pop_back()]:
			if not visites.has(voisin):
				visites[voisin] = true
				file.append(voisin)
	return visites.size() == fins.size()


static func libre(i: InstanceCarte, c: Vector2i, reserves: Array, g: GroupeMonstres) -> bool:
	if c.x <= 0 or c.y <= 0 or c.x >= i.grille.largeur - 1 or c.y >= i.grille.hauteur - 1:
		return false
	if i.grille.distance(c, g.ancre) > (2 if g.taille == 2 else 3) or c in reserves:
		return false
	if i.grille.distance(c, i.carte.case_arrivee) <= 2 or i.carte.direction_sortie(c) != Vector2i.ZERO:
		return false
	for p: Personnage in i.personnages.values():
		if c == p.cellule:
			return false
	for autre: GroupeMonstres in i.groupes.values():
		if autre == g:
			continue
		if i.grille.distance(c, autre.ancre) < 3:
			return false
		for m in autre.membres:
			if i.grille.distance(c, m.cellule) < 3:
				return false
			for case_reservee in m.get("trajet", []):
				if i.grille.distance(c, case_reservee) < 3:
					return false
	return true


static func marcher(i: InstanceCarte, g: GroupeMonstres, index: int, reserves: Array,
		rng: RandomNumberGenerator, maintenant: int) -> bool:
	var fins := []
	var departs := []
	var actifs := 0
	for membre in g.membres:
		fins.append(membre.cellule)
		departs.append(membre.get("depart", membre.cellule))
		if membre.has("depart"):
			actifs += 1
	if actifs >= (2 if g.taille == 6 else 1):
		return false
	var m: Dictionary = g.membres[index]
	var origine: Vector2i = m.cellule
	var retour := i.grille.distance(origine, g.ancre) >= 2 and rng.randf() < 0.75
	var debut := rng.randi_range(0, PAS.size() - 1)
	for n in PAS.size():
		var pas: Vector2i = PAS[(debut + n) % PAS.size()]
		var cible := origine + pas
		if retour and cible.distance_squared_to(g.ancre) >= origine.distance_squared_to(g.ancre):
			continue
		if not libre(i, cible, reserves, g) or not i.segment_praticable(origine, cible):
			continue
		var trajet := [origine]
		if pas.length_squared() == 4:
			var milieu := origine + pas / 2
			if not libre(i, milieu, reserves, g):
				continue
			trajet.append(milieu)
		elif pas.length_squared() == 2:
			# Réserver aussi les coins pour interdire les diagonales croisées.
			var x := Vector2i(cible.x, origine.y)
			var y := Vector2i(origine.x, cible.y)
			if not libre(i, x, reserves, g) or not libre(i, y, reserves, g):
				continue
			trajet.append_array([x, y])
		fins[index] = cible
		if not compact(fins, departs):
			continue
		m.depart = origine
		m.trajet = trajet
		m.cellule = cible
		m.direction = pas.sign()
		m.duree = roundi(2000.0 * ServeurMonde.duree_segment(origine, cible))
		m.fin = maintenant + m.duree
		return true
	return false


static func actualiser(monde: ServeurMonde, i: InstanceCarte, maintenant: int) -> Array:
	var changements := []
	if i.personnages.is_empty() or maintenant < i.prochaine_decision:
		return changements
	i.prochaine_decision = maintenant + PAUSE_MAX
	var rng := monde.hasard_errance
	for g: GroupeMonstres in i.groupes.values():
		for index in g.membres.size():
			var m: Dictionary = g.membres[index]
			if m.has("fin") and maintenant >= m.fin:
				g.arreter(index)
			if not m.has("decision"):
				m.decision = maintenant + rng.randi_range(PAUSE_MIN, PAUSE_MAX)
			if maintenant >= m.decision:
				m.decision = maintenant + rng.randi_range(PAUSE_MIN, PAUSE_MAX)
				var choix := rng.randi_range(0, 99)
				if choix < 40:
					if marcher(i, g, index, monde.cellules_reservees(i), rng, maintenant):
						changements.append(g.mouvement(index, maintenant))
				elif choix < 60:
					var direction: Vector2i = PAS[rng.randi_range(0, 7)]
					if direction != m.direction:
						m.direction = direction
						changements.append(g.mouvement(index, maintenant))
			i.prochaine_decision = mini(i.prochaine_decision, m.get("fin", m.decision))
	return changements

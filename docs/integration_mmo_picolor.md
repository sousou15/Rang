# Rang — intégration des trois premières cartes MMO

Patch basé sur la branche `new-maps`, commit `fe2ade3`.
Copier les dossiers du ZIP **à la racine du projet Rang** (à côté de
`project.godot`) et accepter le remplacement des cinq scripts concernés.
Ne pas effacer d'autres fichiers. Le patch ne contient aucun modèle/texture
ni fichier de carte : les ressources déjà créées restent intactes.

## Monde chargé

- Source unique : `res://donnees/cartes_generees/`.
- Départ provisoire : Picolor 01, coordonnées (2, 0), case (9, 4).
- Picolor 01 (2, 0) ↔ Picolor 02 (3, 0) ↔ Picolor 03 (4, 0).
- Une sortie n'est utilisable que si la voisine possède une sortie réciproque.
- En exploration, seules les flèches des sorties disponibles sont affichées.
  Les marqueurs de l'éditeur et les aperçus Atlas/F6 sont conservés.
- Les nouveaux personnages sont placés sur des cases libres distinctes
  lorsque possible. Les joueurs ne deviennent pas des obstacles.
- Le serveur valide les déplacements, les obstacles et l'eau ; chaque client
  instancie le décor depuis le même plan généré et anime les décisions
  autorisées. Les joueurs ne sont pas encore sauvegardés entre connexions.

Le F5 de combat n'est pas modifié, ni le gabarit TSCN, ni les trois cartes
existantes. La touche M, les comptes et les personnages persistants feront
l'objet de développements ultérieurs.

## Test local avec deux clients (Windows)

Dans PowerShell, se placer dans le dossier du projet. Si Godot est dans le
PATH, définir `$godot = "godot"`. Sinon, remplacer le chemin ci-dessous
par celui de l'exécutable Godot (de préférence la version console).

```powershell
$godot = "C:\chemin\vers\Godot_v4.7.2-stable_win64_console.exe"
$racine = (Get-Location).Path
Start-Process -FilePath $godot -WorkingDirectory $racine -ArgumentList @("--headless", "--path", ".", "res://exploration/exploration.tscn", "--", "--serveur")
```

Attendre l'affichage `Serveur lancé sur le port 7777 — 3 cartes, départ (2, 0)`.
Puis dans **le même PowerShell** :

```powershell
Start-Process -FilePath $godot -WorkingDirectory $racine -ArgumentList @("--windowed", "--resolution", "1280x720", "--path", ".", "res://exploration/exploration.tscn", "--", "--nom=Alice")
Start-Process -FilePath $godot -WorkingDirectory $racine -ArgumentList @("--windowed", "--resolution", "1280x720", "--path", ".", "res://exploration/exploration.tscn", "--", "--nom=Bob")
```

1. Les deux Flambeurs doivent apparaître près du point d'arrivée.
2. Cliquer sur une case libre avec Alice : Bob observe sa marche.
3. Cliquer sur un obstacle ou un bassin : le déplacement est refusé.
4. Cliquer sur les cases du bord autour de la flèche vers l'est (Picolor 02).
5. Bob reste sur Picolor 01 et ne voit plus Alice après sa marche.
6. Faire rejoindre Bob sur Picolor 02 ; ils se voient à nouveau.
7. Répéter en direction de Picolor 03, puis en sens inverse.
8. Fermer un client : l'autre ne doit plus voir son personnage.

Ne pas lancer une seconde instance du serveur sur le même port. Fermer
les clients et arrêter la console du serveur (Ctrl+C) à la fin du test.

## Test logique optionnel

```powershell
& $godot --headless --path . --script res://tests/verifier_monde_picolor.gd
```

Ce test couvre les trois plans actuels de 19×19 et leurs coordonnées, les
apparitions distinctes, les déplacements interdits, plusieurs transitions,
la séparation des instances et la déconnexion. Les modifications futures des
cartes peuvent nécessiter de mettre à jour les cellules de test.

## Commit recommandé après validation

```powershell
git add monde/carte_monde.gd monde/serveur_monde.gd reseau/reseau.gd exploration/scene_exploration.gd vue/decor_carte_template.gd tests/verifier_monde_picolor.gd docs/integration_mmo_picolor.md
git commit -m "feat: integration multijoueur des trois cartes Picolor"
git push
```

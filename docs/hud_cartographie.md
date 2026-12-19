# Rang : HUD et cartographie en exploration MMO

Patch à installer après **Rang_Marche_MMO**. Copier les dossiers à la
racine de Rang (à côté de project.godot) et accepter les remplacements.
Fermer le serveur et les clients avant d'installer, puis tous les relancer.
Aucun fichier de combat, de modèle ou de décor n'est remplacé.

## HUD

- Trois fioles de PA, PV et PM ainsi que barre de sorts et cadre actuels.
- Points initiaux calculés par le serveur avec la classe du personnage;
  la fiche réseau transporte ces valeurs, sans système de sauvegarde
  ni progression supplémentaire pour l'instant.
- La barre de sorts est consultable mais les sorts ne sont pas
  lançables en exploration. Pas de timeline ni bouton de fin de tour.
- Pas de portrait ni de nom dans le HUD.
- Menu dépliable en bas à droite. Une entrée Carte fonctionnelle,
  l'API ajouter_entree_menu permet d'ajouter les futurs menus.

## Cartographie

- Le bouton Carte du menu, le clic sur la minimap ou M ouvre/ferme
  la carte du monde; Échap ferme cette dernière.
- Molette : zoom centré sur le pointeur. Glisser : déplacement.
  Boutons +/−, Vue d'ensemble et Ma position.
- La minimap suit le déplacement interpolé local et est orientée nord-haut.
- La même source de miniatures est utilisée dans les deux vues.
- Sur chaque client graphique, génération séquentielle des photos
  des scènes existantes par une caméra orthographique verticale dans
  un SubViewport/World3D séparé, sans HUD, joueurs, grille ni flèches.
  Le cadre de chaque photo correspond au rectangle utile de la carte.
  Les photos générées en mémoire sont assemblées selon les coordonnées
  du monde; un fondu léger adoucit les bords entre cartes adjacentes.
- En attendant la génération (ou sans scène 3D), des aperçus du plan
  texte sont affichés. Les photos sont régénérées à chaque connexion
  afin de prendre en compte les modifications de décors, sans cache
  obsolète. Ce fondu ne crée pas de nouveaux raccords géographiques
  ni de terrain dans les zones sans carte.

## Commandes PowerShell

Depuis la racine du projet, en utilisant le même chemin réel de Godot :

```powershell
$godot = "C:\Users\ezzyo\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . res://exploration/exploration.tscn -- --serveur
```

Dans un deuxième PowerShell :

```powershell
$godot = "C:\Users\ezzyo\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
Start-Process $godot -ArgumentList "--windowed --resolution 1280x720 --path . res://exploration/exploration.tscn -- --nom=Alice"
Start-Process $godot -ArgumentList "--windowed --resolution 1280x720 --path . res://exploration/exploration.tscn -- --nom=Bob"
```

## Vérifications

```powershell
& $godot --headless --path . --script res://tests/verifier_hud_cartographie.gd
& $godot --headless --path . --script res://tests/verifier_marche_mmo.gd
& $godot --headless --path . --script res://tests/verifier_monde_picolor.gd
```

Le test cartographique suppose les trois cartes Picolor actuellement
publiées. Le rendu graphique a été testé avec Godot 4.8, OpenGL/Compatibility
et des ressources visuelles de substitution dans l'environnement de test.
Vérifier l'apparence définitive sur Godot 4.7.2 avec les vrais assets locaux.

## Commit recommandé après validation

```powershell
git add monde/personnage.gd monde/serveur_monde.gd exploration/scene_exploration.gd ui/exploration tests/verifier_hud_cartographie.gd docs/hud_cartographie.md
git commit -m "feat: HUD exploration et cartographie MMO"
git push
```

# Rang — déplacement lissé en exploration MMO

Ce patch complète l'intégration MMO des trois cartes Picolor.
Décompresser les dossiers à la racine du projet (à côté de project.godot),
en acceptant le remplacement des trois scripts concernés.
Arrêter puis relancer le serveur et tous les clients après l'installation.

## Comportement

- Le serveur calcule le chemin A* existant puis retire les points
  intermédiaires lorsqu'un segment direct est praticable.
- Les cases d'obstacle, d'eau et hors carte, ainsi que les coins bloqués,
  interdisent les raccourcis. Le contrôle porte sur le centre du personnage
  (pas de collision 3D supplémentaire).
- Le serveur diffuse les mêmes points à tous les clients. La durée est
  proportionnelle à la distance réelle, à raison de 0,2 s/unité.
- Un tween linéaire enchaîne les segments en réorientant le personnage.
- Les cases de départ/d'arrivée et le système de sorties sont conservés.
- Aucun script ni règle de combat n'est modifié.

## Tests

Depuis la racine du projet, avec la variable PowerShell $godot définie :

```powershell
& $godot --headless --path . --script res://tests/verifier_marche_mmo.gd
& $godot --headless --path . --script res://tests/verifier_monde_picolor.gd
```

En jeu : cliquer sur une case éloignée en espace libre, puis derrière un
obstacle ou de l'eau. Vérifier la marche depuis deux clients et les
transitions entre cartes. En combat, les trajets restent de case en case.

## Commit recommandé

```powershell
git add monde/instance_carte.gd monde/serveur_monde.gd exploration/scene_exploration.gd tests/verifier_marche_mmo.gd docs/marche_mmo.md
git commit -m "feat: lissage des déplacements en exploration MMO"
git push
```

@tool
extends Node3D
## Conteneur facultatif pour un obstacle de plusieurs cases.
## La taille logique est indépendante du maillage, de sa rotation et de son échelle.
@export_range(1, 16, 1) var cases_x := 2
@export_range(1, 16, 1) var cases_z := 2

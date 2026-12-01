extends Node3D

const TAILLE := 10

func _ready():
	for x in TAILLE:
		for z in TAILLE:
			var case_mesh := MeshInstance3D.new()
			var plan := PlaneMesh.new()
			plan.size = Vector2(0.95, 0.95)
			case_mesh.mesh = plan
			case_mesh.position = Vector3(x - 4.5, 0, z - 4.5)
			add_child(case_mesh)

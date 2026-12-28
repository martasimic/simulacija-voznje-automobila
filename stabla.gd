extends Node3D
# Sadi stabla uz obje strane ceste kad se igra pokrene.
# Sam trazi modele "tree_*" (.glb, .gltf, .dae, .fbx) bilo gdje u projektu.

@export var broj_vrsta := 8          # koliko razlicitih modela koristiti
@export var razmak := 12.0           # prosjecni razmak uzduz ceste (m)
@export var od_ruba := 8.0           # najblize stablo od sredine ceste (m)
@export var do_ruba := 35.0
@export var visina_min := 4.0
@export var visina_max := 9.0
@export var pocetak_z := 280.0
@export var kraj_z := -4815.0
@export var sjeme := 7               # drugi broj = drugi raspored

func _ready():
	var putanje: Array[String] = []
	_trazi("res://", putanje)
	if putanje.is_empty():
		push_warning("Stabla: nema tree_* modela. Kopiraj 'GLTF format' iz Nature Kita u projekt.")
		return
	putanje.sort()

	var rng := RandomNumberGenerator.new()
	rng.seed = sjeme

	var vrste := []
	while vrste.size() < broj_vrsta and not putanje.is_empty():
		var p: String = putanje.pop_at(rng.randi() % putanje.size())
		var scena := load(p) as PackedScene
		if scena == null:
			continue
		var uzorak := scena.instantiate()
		var visina := _visina(uzorak, Transform3D.IDENTITY)
		uzorak.free()
		if visina > 0.01:
			vrste.append([scena, visina])
	if vrste.is_empty():
		return

	var z := pocetak_z
	while z > kraj_z:
		for strana in [-1.0, 1.0]:
			# nekad praznina, nekad jedno stablo, nekad skupina
			var koliko: int = [0, 1, 1, 1, 2, 3, 4][rng.randi() % 7]
			for i in koliko:
				var vrsta = vrste[rng.randi() % vrste.size()]
				var s: Node3D = vrsta[0].instantiate()
				s.position = Vector3(strana * rng.randf_range(od_ruba, do_ruba), 0,
					z + rng.randf_range(-razmak / 2, razmak / 2))
				s.rotation.y = rng.randf() * TAU
				s.scale = Vector3.ONE * (rng.randf_range(visina_min, visina_max) / vrsta[1])
				add_child(s)
				_ogranici_vidljivost(s)
		z -= razmak

func _trazi(mapa: String, rezultat: Array[String]):
	for d in DirAccess.get_directories_at(mapa):
		if not d.begins_with("."):
			_trazi(mapa.path_join(d), rezultat)
	for f in DirAccess.get_files_at(mapa):
		var ime := f.trim_suffix(".import").trim_suffix(".remap")
		var puno := mapa.path_join(ime)
		if ime.begins_with("tree_") and not "palm" in ime.to_lower() and ime.get_extension() in ["glb", "gltf", "dae", "fbx"] and not puno in rezultat:
			rezultat.append(puno)

func _visina(n: Node, t: Transform3D) -> float:
	var v := 0.0
	if n is Node3D:
		t = t * n.transform
	if n is MeshInstance3D and n.mesh:
		v = (t * n.get_aabb()).end.y
	for c in n.get_children():
		v = max(v, _visina(c, t))
	return v

func _ogranici_vidljivost(n: Node):
	if n is GeometryInstance3D:
		n.visibility_range_end = 700.0  # daleka stabla se ne crtaju
	for c in n.get_children():
		_ogranici_vidljivost(c)

extends PathFollow3D

@export var speed := 16.7  # m/s, oko 60 km/h

var current_speed := speed

func _ready():
	current_speed = speed
	loop = false  # stani na kraju ceste

func _process(delta):
	var target := speed
	var scenario = get_tree().get_first_node_in_group("scenario")
	if scenario:
		if scenario.fog_on:
			target *= 0.6  # magla: sporije
		if scenario.grip < 1.0:
			target *= 0.7  # klizavo: još sporije

	current_speed = move_toward(current_speed, target, 4.0 * delta)
	progress += current_speed * delta

	if name == "PathFollow3D" and Engine.get_process_frames() % 60 == 0:
		print("Brzina: ", roundi(current_speed * 3.6), " km/h")

extends PathFollow3D

@export var speed = 16.7

func _process(delta):
	progress += speed * delta
	

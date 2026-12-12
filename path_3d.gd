extends Path3D

func _ready():
	var c = Curve3D.new()
	c.add_point(Vector3(2, 0.75, -30))
	c.add_point(Vector3(2, 0.75, -5000))
	curve = c

extends Node

# Upravljač scenarija: prati prijeđeni put i mijenja uvjete vožnje.

signal conditions_changed(fog: bool, grip: float)

@export var target_path: NodePath = ^"../Traffic/Path3D/PathFollow3D" # kasnije: auto igrača
@export var environment_path: NodePath = ^"../WorldEnvironment"
@export var road_path: NodePath = ^"../cesta"
@export var sun_path: NodePath = ^"../DirectionalLight3D"
# Kratke udaljenosti za isprobavanje; za predaju npr. 500, 1500, 2500
@export var fog_at := 100.0       # m
@export var slippery_at := 250.0  # m
@export var night_at := 400.0     # m
@export var fog_density := 0.035
@export var slippery_grip := 0.3

var distance := 0.0
var grip := 1.0 # 1.0 = suha cesta; model vozila (uloga 1) čita ovo
var fog_on := false
var night_on := false

var _fired := {} # koji su se okidači već dogodili
var _road: MeshInstance3D
var _sun: DirectionalLight3D
var _headlights: Array[SpotLight3D] = []
var _message: Label
var _fog_tween: Tween

var _target: Node3D
var _env: Environment
var _last_pos := Vector3.ZERO
var _has_last := false
var _label: Label


func _ready() -> void:
	add_to_group("scenario")
	_target = get_node_or_null(target_path)
	if _target == null:
		push_warning("ScenarioManager: nije pronađen auto na " + str(target_path))

	# Kopija okruženja, da magla ne ostane nakon restarta
	var world_env: WorldEnvironment = get_node(environment_path)
	_env = world_env.environment.duplicate()
	world_env.environment = _env
	_env.fog_enabled = false

	_road = get_node_or_null(road_path)
	_sun = get_node_or_null(sun_path)
	if _target:
		for x in [-0.6, 0.6]:
			var lamp := SpotLight3D.new()
			lamp.position = Vector3(x, 0.1, -2.2)
			lamp.rotation_degrees.x = -6.0
			lamp.spot_range = 60.0
			lamp.spot_angle = 28.0
			lamp.light_energy = 8.0
			lamp.light_color = Color(1.0, 0.95, 0.8)
			lamp.visible = false
			_target.add_child.call_deferred(lamp)
			_headlights.append(lamp)

	# Privremeni ispis, dok uloga 4 ne napravi HUD
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20, 20)
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)

	_message = Label.new()
	_message.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_message.offset_top = 120
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 48)
	_message.add_theme_color_override("font_color", Color.YELLOW)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 10)
	_message.modulate.a = 0.0
	layer.add_child(_message)


func _physics_process(_delta: float) -> void:
	if _target == null:
		return

	var pos := _target.global_position
	if _has_last:
		var step := pos.distance_to(_last_pos)
		if step < 20.0: # preskoči teleportiranje
			distance += step
	_last_pos = pos
	_has_last = true

	if _reached("fog", fog_at):
		set_fog(true)
	if _reached("slippery", slippery_at):
		set_slippery(true)
	if _reached("night", night_at):
		set_night(true)

	var speed_text := "-"
	var speed = _target.get("current_speed") # m/s
	if speed != null:
		speed_text = "%d km/h" % roundi(speed * 3.6)

	_label.text = "Brzina: %s\nPut: %d m\nMagla: %s\nCesta: %s\nDoba: %s\n1 = magla, 2 = klizavo, 3 = noć, R = restart" % [
		speed_text,
		int(distance),
		"DA" if fog_on else "ne",
		"KLIZAVA" if grip < 1.0 else "suha",
		"noć" if night_on else "dan"
	]


func _reached(event_name: String, at: float) -> bool:
	if distance < at or _fired.has(event_name):
		return false
	_fired[event_name] = true
	return true


func set_fog(on: bool) -> void:
	fog_on = on
	if _fog_tween:
		_fog_tween.kill()
	_env.fog_enabled = on
	if on:
		_env.fog_light_color = _fog_color()
		_env.fog_density = 0.0
		_fog_tween = create_tween()
		_fog_tween.tween_property(_env, "fog_density", fog_density, 3.0)
		_show_message("GUSTA MAGLA")
	conditions_changed.emit(fog_on, grip)


func set_slippery(on: bool) -> void:
	grip = slippery_grip if on else 1.0
	if _road:
		var ice: StandardMaterial3D = null
		if on:
			ice = StandardMaterial3D.new()
			ice.albedo_color = Color(0.45, 0.6, 0.75)
			ice.metallic = 0.6
			ice.roughness = 0.08
		_road.material_override = ice
	if on:
		_show_message("KLIZAVA CESTA")
	conditions_changed.emit(fog_on, grip)


func set_night(on: bool) -> void:
	night_on = on
	if _sun:
		_sun.light_energy = 0.05 if on else 1.0
	_env.background_energy_multiplier = 0.03 if on else 1.0
	_env.fog_light_color = _fog_color()
	for lamp in _headlights:
		lamp.visible = on
	if on:
		_show_message("NOĆ - svjetla upaljena")


func _fog_color() -> Color:
	return Color(0.05, 0.05, 0.07) if night_on else Color(0.7, 0.72, 0.75)


func _show_message(text: String) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	create_tween().tween_property(_message, "modulate:a", 0.0, 1.0).set_delay(2.5)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_1: set_fog(not fog_on)
		KEY_2: set_slippery(grip == 1.0)
		KEY_3: set_night(not night_on)
		KEY_R: get_tree().reload_current_scene()

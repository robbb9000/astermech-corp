class_name ArcaneSeeker
extends "res://vfx/arcane_projectile.gd"
## Arcane missile 2, the Seeker: slower and homing. It launches off at an angle and curves in, with three motes
## spiralling round its orb, each drawing its own thin ribbon. Magenta. Fire several for a volley.

const FX := preload("res://vfx/arcane_fx.gd")
const BurstScript := preload("res://vfx/arcane_burst.gd")

@export var turn_rate := 2.2          ## how hard it bends towards the target; it grows during flight so it always arrives
@export var launch_spread := 40.0     ## degrees it can veer off at launch
@export var seed_value := 0           ## 0 = a different curve every shot

var _orb: MeshInstance3D
var _shell: MeshInstance3D
var _spinner: Node3D
var _light: OmniLight3D
var _age := 0.0


func _init() -> void:
	speed = 13.0
	palette_name = "seeker"


func _ready() -> void:
	super()
	var pal := FX.palette(palette_name)

	_orb = FX.mesh_node(FX.faceted_sphere(0.13 * size, 0.0, 2, 1), FX.glow_material(pal.hot, pal.main, 3.5, 1.5))
	visual.add_child(_orb)
	_shell = FX.mesh_node(FX.faceted_sphere(0.24 * size, 0.12, 9, 1), FX.glow_material(Color.BLACK, pal.main, 3.0, 1.1, 0.5))
	visual.add_child(_shell)

	_spinner = Node3D.new()
	visual.add_child(_spinner)
	var mote_mat := FX.glow_material(pal.hot, pal.main, 4.0, 1.0)
	for i in 3:
		var mote := FX.mesh_node(FX.faceted_sphere(0.045 * size, 0.0, 0, 0), mote_mat)
		var a := TAU * i / 3.0
		mote.position = Vector3(cos(a), sin(a), 0.0) * 0.3 * size
		_spinner.add_child(mote)
		_add_trail(FX.trail(mote, 0.07 * size, 0.32, pal.hot, pal.deep, 3.0, 0.2))

	_light = FX.light(pal.main, 1.6, 3.5 * size)
	visual.add_child(_light)

	_add_emitter(FX.particles({
		"amount": 20, "lifetime": 0.6, "radius": 0.15 * size, "velocity": Vector2(0.2, 0.7) * size,
		"gravity": Vector3(0, 0.6, 0), "damping": 1.0, "size": 0.1 * size, "shape": FX.Shape.STAR, "intensity": 3.0,
		"colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))

	_add_trail(FX.trail(self, 0.3 * size, 0.3, pal.main, pal.deep, 2.2, 0.7))


func _on_launch() -> void:
	var rng := RandomNumberGenerator.new()
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var dir := velocity.normalized()
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	dir = dir.rotated(Vector3.UP, deg_to_rad(rng.randf_range(-launch_spread, launch_spread)))
	dir = dir.rotated(side, deg_to_rad(rng.randf_range(10.0, launch_spread)))
	velocity = dir * speed
	_age = rng.randf() * 10.0
	visual.scale = Vector3.ONE * 0.2
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _steer(delta: float) -> void:
	var desired := (aim_point() - global_position).normalized() * speed
	var k := clampf((turn_rate + flight_time * turn_rate * 2.5) * delta, 0.0, 1.0)
	velocity = velocity.lerp(desired, k).normalized() * speed


func _process(delta: float) -> void:
	_age += delta
	_spinner.rotation.z = _age * 11.0
	_shell.scale = Vector3.ONE * (1.0 + 0.15 * sin(_age * 24.0))
	_shell.rotation = Vector3(_age * 2.3, _age * 3.7, 0.0)
	_light.light_energy = 1.6 * (0.8 + 0.2 * sin(_age * 19.0))


func _spawn_impact(pos: Vector3, normal: Vector3, fizzle: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var b := BurstScript.new()
	parent.add_child(b)
	b.global_position = pos
	if fizzle:
		b.play(FX.palette(palette_name), 0.45 * size, normal, {"rune": false, "sparks": 10, "motes": 5, "light": 0.5})
	else:
		b.play(FX.palette(palette_name), 0.85 * size, normal, {"sparks": 22, "motes": 16, "ring": 1.4})

class_name ArcaneBolt
extends "res://vfx/arcane_projectile.gd"
## Arcane missile 1, the Bolt: fast and straight. A faceted crystal core inside a pulsing shell, three shards
## circling it, a two-layer trail and shed sparks. Violet.

const FX := preload("res://vfx/arcane_fx.gd")
const BurstScript := preload("res://vfx/arcane_burst.gd")

var _core: MeshInstance3D
var _shell: MeshInstance3D
var _shards: Node3D
var _light: OmniLight3D
var _age := 0.0


func _init() -> void:
	speed = 26.0
	palette_name = "bolt"


func _ready() -> void:
	super()
	var pal := FX.palette(palette_name)

	_core = FX.mesh_node(FX.faceted_sphere(0.11 * size, 0.0, 1, 1), FX.glow_material(pal.hot, pal.main, 3.5, 1.6))
	visual.add_child(_core)
	_shell = FX.mesh_node(FX.faceted_sphere(0.22 * size, 0.1, 7, 1), FX.glow_material(Color.BLACK, pal.main, 3.0, 1.2, 0.4))
	visual.add_child(_shell)

	_shards = Node3D.new()
	visual.add_child(_shards)
	var shard_mat := FX.glow_material(pal.hot, pal.deep, 3.0, 1.0)
	for i in 3:
		var shard := FX.mesh_node(FX.crystal(Vector3(0.035, 0.035, 0.13) * size), shard_mat)
		var a := TAU * i / 3.0
		shard.position = Vector3(cos(a), sin(a), 0.1) * 0.27 * size
		_shards.add_child(shard)

	_light = FX.light(pal.main, 1.8, 3.5 * size)
	visual.add_child(_light)

	_add_emitter(FX.particles({
		"amount": 28, "lifetime": 0.45, "radius": 0.12 * size, "velocity": Vector2(0.3, 1.1) * size,
		"damping": 1.5, "size": 0.08 * size, "shape": FX.Shape.DIAMOND, "intensity": 3.5,
		"colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))

	_add_trail(FX.trail(self, 0.36 * size, 0.22, pal.main, pal.deep, 2.4, 0.6))
	_add_trail(FX.trail(self, 0.1 * size, 0.1, pal.hot, pal.main, 4.0, 0.0))


func _on_launch() -> void:
	visual.scale = Vector3.ONE * 0.3
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst(global_position, -velocity.normalized(), 0.35, {"rune": false, "sparks": 10, "motes": 3, "ring": 1.0, "light": 0.6})


func _process(delta: float) -> void:
	_age += delta
	_shards.rotation.z = _age * 9.0
	_shell.scale = Vector3.ONE * (1.0 + 0.12 * sin(_age * 38.0))
	_shell.rotation = Vector3(_age * 3.1, _age * 4.3, 0.0)
	_core.rotation.y = _age * 6.0
	_light.light_energy = 1.8 * (0.85 + 0.15 * sin(_age * 31.0))


func _spawn_impact(pos: Vector3, normal: Vector3, fizzle: bool) -> void:
	if fizzle:
		_burst(pos, normal, 0.45 * size, {"rune": false, "sparks": 12, "motes": 4, "light": 0.5})
	else:
		_burst(pos, normal, 1.0 * size, {"sparks": 30, "motes": 10})


func _burst(pos: Vector3, normal: Vector3, burst_size: float, style: Dictionary) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var b := BurstScript.new()
	parent.add_child(b)
	b.global_position = pos
	b.play(FX.palette(palette_name), burst_size, normal, style)

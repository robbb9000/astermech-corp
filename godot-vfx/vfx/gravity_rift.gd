class_name GravityRift
extends Node3D
## Gravity Rift: placed at a point. A swirling vortex tears open on the ground and an orb of churning arcane energy
## hovers above it, drawing motes in, for a few seconds. Then everything collapses inward and bursts.
##
## Usage: add the scene, then call place(ground_point). tick(position, radius) fires every tick_interval while it is
## open (deal damage or pull enemies there); burst(position, radius) fires at the end. Frees itself when done.

signal tick(position: Vector3, radius: float)
signal burst(position: Vector3, radius: float)
signal shake_requested(strength: float, duration: float)
signal finished

const FX := preload("res://vfx/arcane_fx.gd")
const BurstScript := preload("res://vfx/arcane_burst.gd")

@export var radius := 3.2             ## size of the ground vortex (also the damage radius)
@export var orb_size := 0.85
@export var hover := 1.9              ## orb height above the ground
@export var duration := 4.0
@export var tick_interval := 0.5
@export var palette_name := "orb"

var _pal: Dictionary
var _vortex: MeshInstance3D
var _vortex_mat: ShaderMaterial
var _rim: MeshInstance3D
var _orb: Node3D
var _heart_mat: ShaderMaterial
var _shell: MeshInstance3D
var _shell_mat: ShaderMaterial
var _halo_rings: Array[MeshInstance3D] = []
var _spinner: Node3D
var _light: OmniLight3D
var _emitters: Array[GPUParticles3D] = []
var _trails: Array = []
var _age := 0.0
var _open := false


func place(at: Vector3) -> void:
	global_position = at
	_pal = FX.palette(palette_name)
	_build()
	_run()


func _build() -> void:
	# the ground vortex
	_vortex_mat = FX.vortex_material(_pal, 5.0, 2.4, 1.2, 0.17)
	_vortex_mat.set_shader_parameter("body_alpha", 0.92)
	_vortex = FX.mesh_node(FX.quad_plane(), _vortex_mat)
	_vortex.position = Vector3(0, 0.04, 0)
	_vortex.scale = Vector3.ONE * 0.01
	add_child(_vortex)
	_rim = FX.mesh_node(FX.quad_plane(), FX.ring_material(_pal.main, _pal.hot, 1.4, 0.05))
	_rim.position = Vector3(0, 0.05, 0)
	_rim.scale = Vector3.ONE * 0.01
	add_child(_rim)

	# the orb: a camera-facing swirl as its heart, a faceted shell, tilted rings and orbiting motes
	_orb = Node3D.new()
	_orb.position = Vector3(0, hover + 1.5, 0)
	_orb.scale = Vector3.ONE * 0.01
	add_child(_orb)
	_heart_mat = FX.vortex_material(_pal, 3.0, 3.4, 2.6, 0.2, true)
	_heart_mat.set_shader_parameter("intensity", 1.5)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var heart := FX.mesh_node(quad, _heart_mat)
	heart.scale = Vector3.ONE * orb_size
	_orb.add_child(heart)
	_shell_mat = FX.glow_material(Color.BLACK, _pal.main, 1.5, 1.6, 0.55)
	_shell = FX.mesh_node(FX.faceted_sphere(orb_size * 1.08, 0.08, 17, 1), _shell_mat)
	_orb.add_child(_shell)
	for i in 2:
		var ring := FX.mesh_node(FX.quad_plane(), FX.ring_material(_pal.main, _pal.hot, 1.5, 0.06))
		ring.scale = Vector3.ONE * orb_size * (1.55 + 0.25 * i)
		_orb.add_child(ring)
		_halo_rings.append(ring)
	_spinner = Node3D.new()
	_orb.add_child(_spinner)
	var mote_mat := FX.glow_material(_pal.hot, _pal.main, 3.5, 1.0)
	for i in 3:
		var mote := FX.mesh_node(FX.faceted_sphere(0.06, 0.0, 0, 0), mote_mat)
		var a := TAU * i / 3.0
		mote.position = Vector3(cos(a), 0.0, sin(a)) * orb_size * 1.5
		_spinner.add_child(mote)
		var tr := FX.trail(mote, 0.08, 0.35, _pal.hot, _pal.deep, 2.6, 0.25)
		add_child(tr)
		_trails.append(tr)
	_light = FX.light(_pal.main, 0.0, radius * 2.6)
	_orb.add_child(_light)

	# motes swirling inwards across the vortex
	var inflow := FX.particles({
		"amount": 70, "lifetime": 1.1, "local": true, "velocity": Vector2(0.0, 0.1),
		"radial": -radius * 1.4, "tangential": radius * 1.1, "size": 0.12, "shape": FX.Shape.DIAMOND,
		"intensity": 3.5, "lifetime_random": 0.3, "scale_curve": [Vector2(0, 0.3), Vector2(0.3, 1), Vector2(1, 0.2)],
		"colors": [Color(_pal.deep, 0.0), _pal.main, _pal.hot]})
	var im := inflow.process_material as ParticleProcessMaterial
	im.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	im.emission_ring_axis = Vector3.UP
	im.emission_ring_radius = radius * 0.95
	im.emission_ring_inner_radius = radius * 0.6
	im.emission_ring_height = 0.0
	inflow.position = Vector3(0, 0.15, 0)
	_add_emitter(inflow)
	# a stream of energy rising from the vortex's heart into the orb
	_add_emitter(FX.particles({
		"amount": 36, "lifetime": 0.7, "radius": 0.25, "direction": Vector3.UP, "spread": 8.0,
		"velocity": Vector2(hover * 1.1, hover * 1.6), "damping": 0.5, "size": 0.14, "shape": FX.Shape.STAR,
		"intensity": 4.0, "scale_curve": [Vector2(0, 0.4), Vector2(0.4, 1), Vector2(1, 0)],
		"colors": [_pal.main, _pal.hot, Color(_pal.main, 0.0)]}))
	# sparkles drifting up off the swirl
	var drift := FX.particles({
		"amount": 40, "lifetime": 1.3, "velocity": Vector2(0.3, 1.0), "direction": Vector3.UP, "spread": 25.0,
		"gravity": Vector3(0, 0.6, 0), "size": 0.09, "shape": FX.Shape.STAR, "intensity": 3.5,
		"scale_curve": [Vector2(0, 0.2), Vector2(0.3, 1), Vector2(1, 0)],
		"colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]})
	var dm := drift.process_material as ParticleProcessMaterial
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	dm.emission_ring_axis = Vector3.UP
	dm.emission_ring_radius = radius * 0.9
	dm.emission_ring_inner_radius = 0.3
	dm.emission_ring_height = 0.0
	_add_emitter(drift)
	# crackling sparks around the orb itself
	_add_emitter(FX.particles({
		"amount": 30, "lifetime": 0.45, "radius": orb_size * 1.1, "surface": true, "velocity": Vector2(0.5, 1.5),
		"damping": 2.0, "size": 0.1, "shape": FX.Shape.STAR, "intensity": 4.0,
		"colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]}), _orb)


func _add_emitter(e: GPUParticles3D, parent: Node3D = null) -> void:
	e.emitting = false
	_emitters.append(e)
	(parent if parent else self).add_child(e)


func _run() -> void:
	# open: the vortex tears open and the orb drops in
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_vortex, "scale", Vector3.ONE * radius, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rim, "scale", Vector3.ONE * radius * 1.06, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_orb, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_orb, "position:y", hover, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_light, "light_energy", 2.5, 0.4)
	shake_requested.emit(0.3, 0.25)
	for e in _emitters:
		e.emitting = true
	_open = true

	var t := 0.0
	while t < duration:
		await get_tree().create_timer(tick_interval).timeout
		t += tick_interval
		tick.emit(global_position, radius)

	_collapse()


func _collapse() -> void:
	_open = false
	for e in _emitters:
		e.emitting = false
	for tr in _trails:
		if is_instance_valid(tr):
			tr.stop()
	# everything spins faster and is sucked into the orb
	var tw := create_tween().set_parallel(true)
	FX.tween_param(tw, _vortex_mat, "spin", 1.2, 7.0, 0.35)
	tw.tween_property(_vortex, "scale", Vector3.ONE * 0.05, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(_rim, "scale", Vector3.ONE * 0.05, 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(_orb, "scale", Vector3.ONE * 0.45, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(_light, "light_energy", 7.0, 0.35)
	await tw.finished

	# and bursts
	var orb_pos := _orb.global_position
	_rim.visible = false
	# the vortex blasts back outward as a fading shockwave
	var blast := create_tween().set_parallel(true)
	blast.tween_property(_vortex, "scale", Vector3.ONE * radius * 1.5, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(blast, _vortex_mat, "fade", 1.0, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	FX.tween_param(blast, _vortex_mat, "spin", 7.0, -2.0, 0.45)
	_orb.visible = false
	burst.emit(global_position, radius)
	shake_requested.emit(0.7, 0.5)
	var b := BurstScript.new()
	add_child(b)
	b.global_position = orb_pos
	b.play(_pal, radius * 0.55, Vector3.UP, {"rune": false, "sparks": 60, "motes": 26, "ring": 2.0, "light": 1.4, "spark_speed": 1.3})
	var ground := BurstScript.new()
	add_child(ground)
	ground.global_position = global_position + Vector3(0, 0.05, 0)
	ground.play(_pal, radius * 0.6, Vector3.UP, {"rune": false, "sparks": 0, "motes": 14, "ring": 2.6, "light": 0.0})
	var lt := create_tween()
	lt.tween_property(_light, "light_energy", 0.0, 0.5)
	await get_tree().create_timer(1.8).timeout
	finished.emit()
	queue_free()


func _process(delta: float) -> void:
	if _orb == null:
		return
	_age += delta
	if _open:
		_orb.position.y = hover + 0.12 * sin(_age * 2.2)
		_light.light_energy = 2.5 * (0.85 + 0.15 * sin(_age * 17.0))
	_shell.rotation = Vector3(_age * 0.9, _age * 1.6, _age * 0.4)
	_shell.scale = Vector3.ONE * (1.0 + 0.05 * sin(_age * 9.0))
	_halo_rings[0].rotation = Vector3(0.9, _age * 2.0, 0.3)
	_halo_rings[1].rotation = Vector3(-0.6, -_age * 1.5, -0.5)
	_spinner.rotation = Vector3(0.35, _age * 4.5, 0.0)
	_rim.rotation.y = -_age * 0.3

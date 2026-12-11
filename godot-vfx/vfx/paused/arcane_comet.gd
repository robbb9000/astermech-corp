class_name ArcaneComet
extends Node3D
## Arcane Comet: a rune circle warns where it will land and fills up, a glowing faceted rock streaks down from the
## sky in arcane fire, and the impact throws out a flash, a dome of light, two shockwaves, debris, sparks and smoke.
## The rock stays in the crater, cools down and sinks away.
##
## Usage: add the scene to your level, then call strike(ground_point). Connect impacted to deal damage, and
## shake_requested to your camera shake.

signal impacted(position: Vector3)
signal shake_requested(strength: float, duration: float)

const FX := preload("res://vfx/arcane_fx.gd")
const BurstScript := preload("res://vfx/arcane_burst.gd")

@export var warning_time := 0.45      ## the rune shows this long before the comet appears
@export var fall_time := 0.85         ## seconds from the sky to the ground
@export var height := 26.0
@export var approach := Vector3(-9.0, 0.0, 5.0)   ## sideways offset it comes in from
@export var rock_radius := 0.9
@export var impact_radius := 4.5
@export var palette_name := "comet"

var _pal: Dictionary
var _start := Vector3.ZERO
var _body: Node3D
var _rock: MeshInstance3D
var _rock_mat: ShaderMaterial
var _shell_mats: Array = []
var _shells: Array = []
var _rune_mat: ShaderMaterial
var _light: OmniLight3D
var _trails: Array = []
var _emitters: Array = []
var _clock := 0.0
var _phase := 0   # 0 idle, 1 warning, 2 falling, 3 landed


func strike(at: Vector3) -> void:
	global_transform = Transform3D(Basis(), at)
	_pal = FX.palette(palette_name)
	_start = approach + Vector3.UP * height
	_build_rune()
	_build_comet()
	_clock = 0.0
	_phase = 1


func _build_rune() -> void:
	_rune_mat = FX.rune_material(_pal.main, _pal.deep, 2.4)
	_rune_mat.set_shader_parameter("progress", 0.0)
	_rune_mat.set_shader_parameter("fade", 0.0)
	var rune := FX.mesh_node(FX.quad_plane(), _rune_mat)
	rune.position = Vector3(0, 0.04, 0)
	rune.scale = Vector3.ONE * impact_radius * 0.8
	add_child(rune)
	var tw := create_tween()
	FX.tween_param(tw, _rune_mat, "fade", 0.0, 1.0, 0.2)


func _build_comet() -> void:
	_body = Node3D.new()
	_body.position = _start
	_body.visible = false
	add_child(_body)
	var dir := (Vector3.ZERO - _start).normalized()
	_body.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)

	_rock_mat = FX.rock_material(_pal.main, 1.0)
	_rock = MeshInstance3D.new()
	_rock.mesh = FX.faceted_sphere(rock_radius, 0.28, 11, 1)
	_rock.material_override = _rock_mat
	_body.add_child(_rock)

	# flame shells, stretched out behind (+Z is behind; the body looks along -Z)
	var shell_specs := [
		[1.35, Vector3(1, 1, 2.1), 0.65, Color.BLACK, _pal.main, 3.2, 1.3],
		[1.12, Vector3(1, 1, 1.5), 0.35, Color.BLACK, _pal.hot, 2.6, 1.8],
	]
	for spec in shell_specs:
		var mat := FX.glow_material(spec[3], spec[4], spec[5], spec[6], 0.7)
		mat.set_shader_parameter("noise_dir", Vector3(0, 0, 1))
		mat.set_shader_parameter("noise_speed", 6.0)
		mat.set_shader_parameter("noise_scale", 2.2)
		var shell := FX.mesh_node(FX.faceted_sphere(rock_radius * spec[0], 0.1, 5, 1), mat)
		shell.scale = spec[1]
		shell.position = Vector3(0, 0, rock_radius * spec[2])
		_body.add_child(shell)
		_shells.append(shell)
		_shell_mats.append(mat)

	_light = FX.light(_pal.main, 7.0, 16.0)
	_body.add_child(_light)

	var embers := FX.particles({
		"amount": 90, "lifetime": 0.7, "radius": rock_radius * 0.9, "velocity": Vector2(0.5, 2.5),
		"damping": 1.0, "size": 0.16, "shape": FX.Shape.DIAMOND, "intensity": 3.5,
		"colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]})
	_body.add_child(embers)
	_emitters.append(embers)

	var smoke := FX.particles({
		"amount": 30, "lifetime": 0.6, "radius": rock_radius * 0.7, "velocity": Vector2(0.2, 1.0),
		"gravity": Vector3(0, 0.6, 0), "damping": 1.0, "scale": Vector2(0.5, 1.1) * rock_radius,
		"scale_curve": [Vector2(0, 0.4), Vector2(0.3, 1), Vector2(1, 0.7)],
		"colors": [Color(1, 1, 1, 1), Color(0.8, 0.7, 1, 0.6), Color(0.5, 0.4, 0.7, 0.0)],
		"mesh": _smoke_mesh(0.5)})
	_body.add_child(smoke)
	_emitters.append(smoke)

	for e in _emitters:
		e.emitting = false

	for spec in [[rock_radius * 3.2, 0.45, _pal.main, _pal.deep, 2.2, 0.8], [rock_radius * 1.3, 0.25, _pal.hot, _pal.main, 3.5, 0.2]]:
		var tr := FX.trail(_body, spec[0], spec[1], spec[2], spec[3], spec[4], spec[5])
		tr.emitting = false
		add_child(tr)
		_trails.append(tr)


func _smoke_mesh(radius: float) -> ArrayMesh:
	var m := FX.faceted_sphere(radius, 0.2, 5, 0)
	m.surface_set_material(0, FX.smoke_material(Color(0.24, 0.18, 0.34), _pal.main))
	return m


func _process(delta: float) -> void:
	if _phase == 0:
		return
	_clock += delta
	var land_at := warning_time + fall_time
	if _phase < 3:
		_rune_mat.set_shader_parameter("progress", clampf(_clock / land_at, 0.0, 1.0))
	if _phase == 1 and _clock >= warning_time:
		_phase = 2
		_body.visible = true
		for e in _emitters:
			e.emitting = true
		for tr in _trails:
			tr.emitting = true
	if _phase == 2:
		var k := clampf((_clock - warning_time) / fall_time, 0.0, 1.0)
		_body.position = _start.lerp(Vector3(0, rock_radius * 0.2, 0), pow(k, 1.35))
		_rock.rotation += Vector3(3.1, 2.3, 0.7) * delta
		if k >= 1.0:
			_land()


func _land() -> void:
	_phase = 3
	impacted.emit(global_position)
	shake_requested.emit(0.9, 0.6)

	for tr in _trails:
		tr.stop()
	for e in _emitters:
		e.emitting = false

	var tw := create_tween().set_parallel(true)

	# the rock buries itself and its fire goes out
	_body.position = Vector3(0, -rock_radius * 0.35, 0)
	for i in _shells.size():
		FX.tween_param(tw, _shell_mats[i], "fade", 1.0, 0.0, 0.15)
	tw.tween_property(_light, "light_energy", 22.0, 0.05)
	tw.tween_property(_light, "light_energy", 0.0, 1.0).set_delay(0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, _rock_mat, "heat", 1.0, 0.12, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rock, "scale", Vector3.ONE * 0.01, 0.6).set_delay(3.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	# the warning rune snaps off; a scorched crater with glowing cracks is left behind and slowly cools
	FX.tween_param(tw, _rune_mat, "fade", 1.0, 0.0, 0.3)
	var crater_mat := FX.crater_material(_pal.main, randf() * 50.0)
	var crater := FX.mesh_node(FX.quad_plane(), crater_mat)
	crater.position = Vector3(0, 0.025, 0)
	crater.scale = Vector3.ONE * impact_radius * 0.8
	add_child(crater)
	var ct := create_tween()
	FX.tween_param(ct, crater_mat, "heat", 1.0, 0.0, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	FX.tween_param(ct, crater_mat, "fade", 1.0, 0.0, 0.9)

	# flash, sparks, light pop and a first ring
	var burst := BurstScript.new()
	add_child(burst)
	burst.position = Vector3(0, 0.1, 0)
	burst.play(_pal, impact_radius / 1.8, Vector3.UP, {"rune": false, "sparks": 70, "motes": 24, "ring": 2.4, "light": 0.0, "spark_speed": 1.3})

	# dome of light
	var dome_mat := FX.glow_material(Color.BLACK, _pal.main, 3.5, 1.1, 0.35)
	var dome := FX.mesh_node(FX.faceted_sphere(1.0, 0.05, 13, 1), dome_mat)
	dome.scale = Vector3.ONE * 0.3
	add_child(dome)
	tw.tween_property(dome, "scale", Vector3.ONE * impact_radius * 0.75, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, dome_mat, "fade", 1.0, 0.0, 0.55).set_delay(0.1)

	# two shockwaves along the ground, a fast bright one and a slow wide one
	for spec in [[impact_radius * 1.2, 0.45, 0.16, 4.0, 0.0], [impact_radius * 2.0, 0.9, 0.08, 2.5, 0.08]]:
		var ring_mat := FX.ring_material(_pal.main, _pal.hot, spec[3], spec[2])
		var ring := FX.mesh_node(FX.quad_plane(), ring_mat)
		ring.position = Vector3(0, 0.06, 0)
		ring.scale = Vector3.ONE * 0.3
		add_child(ring)
		tw.tween_property(ring, "scale", Vector3.ONE * spec[0], spec[1]).set_delay(spec[4]).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		FX.tween_param(tw, ring_mat, "fade", 1.0, 0.0, spec[1]).set_delay(spec[4]).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# debris: hot faceted chunks thrown up and out
	var chunk := FX.faceted_sphere(0.2, 0.35, 21, 0)
	chunk.surface_set_material(0, FX.rock_material(_pal.main, 0.7))
	var debris := FX.particles({
		"amount": 26, "lifetime": 1.3, "one_shot": true, "explosiveness": 1.0, "radius": 0.6,
		"spread": 55.0, "velocity": Vector2(5.0, 11.0), "gravity": Vector3(0, -22, 0), "damping": 0.5,
		"scale": Vector2(0.6, 1.7), "scale_curve": [Vector2(0, 1), Vector2(0.8, 1), Vector2(1, 0)],
		"colors": [Color.WHITE, Color.WHITE], "mesh": chunk})
	add_child(debris)

	# smoke rolling out from the crater
	var smoke := FX.particles({
		"amount": 18, "lifetime": 1.4, "one_shot": true, "explosiveness": 0.9, "radius": impact_radius * 0.3,
		"spread": 85.0, "velocity": Vector2(2.0, 5.0), "gravity": Vector3(0, 0.8, 0), "damping": 3.0,
		"scale": Vector2(0.7, 1.5), "scale_curve": [Vector2(0, 0.3), Vector2(0.25, 1), Vector2(1, 0.8)],
		"colors": [Color(1, 1, 1, 1), Color(0.8, 0.7, 1, 0.7), Color(0.5, 0.4, 0.7, 0.0)],
		"mesh": _smoke_mesh(0.6)})
	add_child(smoke)

	get_tree().create_timer(4.2).timeout.connect(queue_free)

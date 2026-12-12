extends Node3D
## Concept sheet: six Arcane Orb directions, built from the same parts as the real effects, so any of them can be
## turned into the final spell as-is. Each orb drifts on a small loop so its trail shows.
## Run: godot --path . res://concepts/concept_orb.tscn

const FX := preload("res://vfx/arcane_fx.gd")

var _orbs: Array[Node3D] = []
var _homes: Array[Vector3] = []
var _spin: Array[Node3D] = []
var _jitter: Array[Node3D] = []
var _fast: Array[Node3D] = []
var _t := 0.0


func _ready() -> void:
	_world()
	var pal := FX.palette("orb")
	var builders := [_orb_swirl, _orb_crystal, _orb_ringed, _orb_plasma, _orb_hollow, _orb_comet]
	var names := ["A  Swirl Sphere", "B  Cracked Crystal", "C  Ringed Orb", "D  Plasma Storm", "E  Hollow Shell", "F  Comet Orb"]
	for i in 6:
		var home := Vector3((i % 3 - 1) * 4.6, 1.4, (i / 3) * 4.4 - 2.2)
		var orb := Node3D.new()
		add_child(orb)
		orb.position = home
		_orbs.append(orb)
		_homes.append(home)
		builders[i].call(orb, pal)
		var label := Label3D.new()
		label.text = names[i]
		label.font_size = 48
		label.outline_size = 12
		label.modulate = Color(0.92, 0.88, 1.0)
		label.position = Vector3(home.x, 0.05, home.z + 1.75)
		label.rotation.x = -PI / 2.0
		label.pixel_size = 0.01
		add_child(label)


func _process(delta: float) -> void:
	_t += delta
	for i in _orbs.size():
		var a := _t * 2.6 + i
		_orbs[i].position = _homes[i] + Vector3(cos(a) * 1.25, 0.15 * sin(a * 2.0), sin(a) * 0.45)
	for s in _spin:
		s.rotation += Vector3(0.7, 1.9, 0.3) * delta
	for f in _fast:
		f.rotation += Vector3(0.0, 5.5, 0.0) * delta
	for j in _jitter:
		j.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(0.5, 0.95)


# A: dense swirling bands round a bright core
func _orb_swirl(o: Node3D, pal: Dictionary) -> void:
	var heart := FX.vortex_material(pal, 3.0, 3.0, 2.4, 0.0, true)
	heart.set_shader_parameter("intensity", 1.6)
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7)
	o.add_child(FX.mesh_node(q, heart))
	var shell := FX.mesh_node(FX.faceted_sphere(0.9, 0.05, 3, 1), FX.glow_material(Color.BLACK, pal.main, 1.4, 1.6, 0.7))
	o.add_child(shell)
	_spin.append(shell)
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.22, 0.0, 1, 1), FX.glow_material(pal.hot, pal.main, 3.0, 1.2)))
	_common(o, pal, 0.25)


# B: a faceted crystal with energy bleeding out of its cracks
func _orb_crystal(o: Node3D, pal: Dictionary) -> void:
	var rock := FX.rock_material(pal.main, 1.0)
	rock.set_shader_parameter("rock_color", Color(0.16, 0.08, 0.26))
	rock.set_shader_parameter("vein_intensity", 4.0)
	var c := FX.mesh_node(FX.faceted_sphere(0.75, 0.3, 11, 0), rock)
	o.add_child(c)
	_spin.append(c)
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.95, 0.2, 12, 0), FX.glow_material(Color.BLACK, pal.main, 1.6, 1.2, 0.5)))
	o.add_child(FX.particles({
		"amount": 40, "lifetime": 0.7, "radius": 0.7, "surface": true, "velocity": Vector2(0.6, 1.6), "damping": 1.0,
		"size": 0.12, "shape": FX.Shape.DIAMOND, "intensity": 3.5, "colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))
	_common(o, pal, 0.3)


# C: a bright core inside three spinning rings and orbiting motes
func _orb_ringed(o: Node3D, pal: Dictionary) -> void:
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.42, 0.0, 2, 1), FX.glow_material(pal.hot, pal.main, 2.6, 1.3)))
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.6, 0.1, 4, 1), FX.glow_material(Color.BLACK, pal.main, 1.6, 1.2, 0.4)))
	for i in 3:
		var holder := Node3D.new()
		holder.rotation = Vector3(0.6 * i, 1.1 * i, 0.4)
		o.add_child(holder)
		var ring := FX.mesh_node(FX.quad_plane(), FX.ring_material(pal.main, pal.hot, 1.8, 0.05))
		ring.scale = Vector3.ONE * (0.95 + 0.15 * i)
		holder.add_child(ring)
		var spinner := Node3D.new()
		holder.add_child(spinner)
		_fast.append(spinner)
		var mote := FX.mesh_node(FX.faceted_sphere(0.06, 0.0, 0, 0), FX.glow_material(pal.hot, pal.main, 3.5, 1.0))
		mote.position = Vector3(0.95 + 0.15 * i, 0, 0)
		spinner.add_child(mote)
		add_child(FX.trail(mote, 0.08, 0.4, pal.hot, pal.deep, 2.8, 0.2))
	_common(o, pal, 0.2)


# D: a plasma ball with crackling arcs jumping around it
func _orb_plasma(o: Node3D, pal: Dictionary) -> void:
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.35, 0.0, 2, 1), FX.glow_material(pal.hot, pal.hot, 3.2, 1.0)))
	var shell := FX.mesh_node(FX.faceted_sphere(0.8, 0.12, 7, 1), FX.glow_material(pal.deep, pal.main, 1.3, 1.0, 0.9))
	o.add_child(shell)
	_spin.append(shell)
	for i in 4:
		var j := Node3D.new()
		o.add_child(j)
		_jitter.append(j)
		add_child(FX.trail(j, 0.05, 0.12, pal.hot, pal.main, 3.5, 0.1))
	o.add_child(FX.particles({
		"amount": 50, "lifetime": 0.3, "radius": 0.8, "surface": true, "velocity": Vector2(1.0, 3.0),
		"size": 0.09, "shape": FX.Shape.STAR, "intensity": 4.0, "colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))
	_common(o, pal, 0.25)


# E: a big see-through shell with a small hot core floating inside
func _orb_hollow(o: Node3D, pal: Dictionary) -> void:
	var outer := FX.mesh_node(FX.faceted_sphere(1.0, 0.0, 5, 1), FX.glow_material(Color.BLACK, pal.main, 2.0, 2.4, 0.3))
	o.add_child(outer)
	_spin.append(outer)
	var inner := FX.mesh_node(FX.faceted_sphere(0.75, 0.12, 6, 0), FX.glow_material(Color.BLACK, pal.deep, 1.4, 1.6, 0.6))
	o.add_child(inner)
	_spin.append(inner)
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.2, 0.0, 1, 1), FX.glow_material(pal.hot, pal.main, 3.5, 1.0)))
	o.add_child(FX.particles({
		"amount": 24, "lifetime": 1.0, "radius": 0.6, "local": true, "velocity": Vector2(0.1, 0.4),
		"size": 0.08, "shape": FX.Shape.DIAMOND, "intensity": 3.0, "colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))
	_common(o, pal, 0.2)


# F: a dense orb dragging a thick sparkling ribbon
func _orb_comet(o: Node3D, pal: Dictionary) -> void:
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.4, 0.0, 2, 1), FX.glow_material(pal.hot, pal.main, 2.8, 1.2)))
	o.add_child(FX.mesh_node(FX.faceted_sphere(0.6, 0.15, 8, 1), FX.glow_material(Color.BLACK, pal.main, 1.6, 1.0, 0.6)))
	add_child(FX.trail(o, 1.0, 0.85, pal.main, pal.deep, 2.2, 0.45))
	add_child(FX.trail(o, 0.4, 0.55, pal.hot, pal.main, 2.8, 0.25))
	o.add_child(FX.particles({
		"amount": 60, "lifetime": 0.9, "radius": 0.45, "velocity": Vector2(0.1, 0.5), "damping": 1.0,
		"size": 0.11, "shape": FX.Shape.STAR, "intensity": 3.5, "colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))
	_common(o, pal, 0.3)


func _common(o: Node3D, pal: Dictionary, sparkle: float) -> void:
	o.add_child(FX.light(pal.main, 2.0, 4.0))
	o.add_child(FX.particles({
		"amount": int(40 * sparkle) + 4, "lifetime": 0.8, "radius": 0.9, "velocity": Vector2(0.1, 0.5),
		"size": 0.08, "shape": FX.Shape.STAR, "intensity": 3.0, "colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]}))


func _world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.4, 0.5)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.17, 0.24)
	ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.position = Vector3(0, 8.2, 8.6)
	cam.look_at(Vector3(0, 0.6, 0.35))

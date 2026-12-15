extends Node3D
## Test range for the arcane effects.
##   1 = Arcane Bolt   2 = Arcane Seekers (volley of 3)   3 = Arcane Torrent (ultimate; hold the mouse on targets to sweep it)
##   4 = Gravity Rift (placed at the mouse). Run with "-- --rift" to play just the rift.
##   5 = Arcane Orb (floats towards the mouse). Run with "-- --orb" to play just the orb.
##   Move the mouse over the ground to aim. Space plays the showcase. Run with "-- --demo" to play it on start.
##   (The paused spells live in vfx/paused/.)

const FX := preload("res://vfx/arcane_fx.gd")
const BoltScene := preload("res://vfx/arcane_bolt.tscn")
const SeekerScene := preload("res://vfx/arcane_seeker.tscn")
const TorrentScene := preload("res://vfx/arcane_torrent.tscn")
const RiftScene := preload("res://vfx/gravity_rift.tscn")
const ArcaneOrbScene := preload("res://vfx/arcane_orb.tscn")
const LOWPOLY := preload("res://demo/lowpoly.gdshader")

var _cam: Camera3D
var _aim := Vector3(0, 0, -12)
var _aim_marker: MeshInstance3D
var _targets: Array[Node3D] = []
var _hand := Vector3(0.0, 1.7, 2.2)   # where spells leave the caster
var _orb: MeshInstance3D
var _shake := 0.0
var _shake_time := 0.0
var _shake_len := 0.0
var _clock := 0.0
var _busy := false
var _torrent: Node3D
var _sweep := Vector3.ZERO
var _sweeping := false


func _ready() -> void:
	_build_world()
	var args := OS.get_cmdline_user_args()
	if "--demo" in args:
		_showcase()
	elif "--rift" in args:
		_rift_showcase()
	elif "--orb" in args:
		_orb_showcase()
	elif "--torrent" in args:
		_torrent_showcase()


# ---------- spells ----------

func fire_bolt(at: Vector3) -> void:
	var b := BoltScene.instantiate()
	add_child(b)
	b.launch(_hand, at)


func fire_seekers(at: Vector3, count := 3) -> void:
	for i in count:
		var s := SeekerScene.instantiate()
		add_child(s)
		s.launch(_hand, at)
		await get_tree().create_timer(0.14).timeout


func cast_torrent(at: Vector3) -> Node3D:
	if is_instance_valid(_torrent):
		return _torrent
	_torrent = TorrentScene.instantiate()
	add_child(_torrent)
	_torrent.shake_requested.connect(shake)
	_torrent.channel(_orb, at)
	return _torrent


func place_rift(at: Vector3) -> void:
	var o := RiftScene.instantiate()
	add_child(o)
	o.shake_requested.connect(shake)
	o.place(Vector3(at.x, 0.0, at.z))


func cast_orb(at: Vector3, travel := 16.0) -> void:
	var o := ArcaneOrbScene.instantiate()
	add_child(o)
	o.travel = travel
	o.shake_requested.connect(shake)
	o.cast(_orb, at)


func _orb_showcase() -> void:
	# three stand-in "zombies" on the enemy layer, so the orb has something to pass through
	var dummy_mat := _flat(Color(0.42, 0.4, 0.38))
	for p in [Vector3(-1.2, 0, -3.4), Vector3(-2.3, 0, -5.0), Vector3(-3.3, 0, -7.4)]:
		var d := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.32
		cap.height = 1.7
		cap.radial_segments = 6
		cap.rings = 1
		d.mesh = cap
		d.material_override = dummy_mat
		d.position = p + Vector3(0, 0.85, 0)
		add_child(d)
		var body := _static_box(d.position, Vector3(0.6, 1.7, 0.6))
		body.collision_layer = 2
	await _wait(0.4)
	cast_orb(Vector3(-2.2, 1.0, -6.0), 9.5)


func _torrent_showcase() -> void:
	await _wait(0.3)
	_sweep = _targets[0].global_position + Vector3(-1.5, 0.4, 0)
	_sweeping = true
	cast_torrent(_sweep)
	var tw := create_tween()
	tw.tween_property(self, "_sweep", _targets[2].global_position + Vector3(1.5, 0.4, 0), 2.0).set_delay(1.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(1.0 + 0.9 + 3.0 + 1.2)
	_sweeping = false


func _rift_showcase() -> void:
	await _wait(0.4)
	place_rift(Vector3(0.0, 0.0, -10.0))


func _showcase() -> void:
	if _busy:
		return
	_busy = true
	await _wait(0.5)
	for i in 3:
		fire_bolt(_targets[i].global_position + Vector3(0, 1.4, 0))
		await _wait(0.3)
	await _wait(0.7)
	fire_seekers(_targets[1].global_position + Vector3(0, 1.4, 0), 3)
	await _wait(2.4)
	# the ultimate, swept across all three pillars
	_sweep = _targets[0].global_position + Vector3(-1.5, 0.4, 0)
	_sweeping = true
	cast_torrent(_sweep)
	var tw := create_tween()
	tw.tween_property(self, "_sweep", _targets[2].global_position + Vector3(1.5, 0.4, 0), 3.2).set_delay(0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(4.4)
	_sweeping = false
	_busy = false


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds).timeout


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var origin := _cam.project_ray_origin(event.position)
		var dir := _cam.project_ray_normal(event.position)
		var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
		if hit != null:
			_aim = hit
			_aim_marker.position = _aim + Vector3(0, 0.03, 0)
	elif event is InputEventKey and event.pressed and not event.echo:
		var at := _aim + Vector3(0, 1.0, 0)
		match event.keycode:
			KEY_1: fire_bolt(at)
			KEY_2: fire_seekers(at, 3)
			KEY_3: cast_torrent(at)
			KEY_4: place_rift(_aim)
			KEY_5: cast_orb(_aim)
			KEY_SPACE: _showcase()


# ---------- camera shake ----------

func shake(strength: float, duration: float) -> void:
	_shake = strength
	_shake_len = duration
	_shake_time = 0.0


func _process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(_torrent):
		_torrent.aim_at(_sweep if _sweeping else _aim + Vector3(0, 1.0, 0))
	_orb.rotation.y = _clock * 1.5
	_orb.position.y = 1.7 + 0.06 * sin(_clock * 2.0)
	if _shake_time < _shake_len:
		_shake_time += delta
		var k := pow(1.0 - _shake_time / _shake_len, 2.0) * _shake * 0.35
		_cam.h_offset = k * (sin(_clock * 61.0) + 0.5 * sin(_clock * 97.0))
		_cam.v_offset = k * (sin(_clock * 53.0 + 1.3) + 0.5 * sin(_clock * 89.0))
	else:
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0


# ---------- the set ----------

func _flat(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LOWPOLY
	m.set_shader_parameter("albedo", color)
	return m


func _build_world() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.04, 0.07)
	sky_mat.sky_horizon_color = Color(0.09, 0.14, 0.18)
	sky_mat.ground_horizon_color = Color(0.07, 0.09, 0.1)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.04)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.1, 0.13)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, -30, 0)
	moon.light_color = Color(0.6, 0.68, 1.0)
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	add_child(moon)

	# ground with collision, so missiles stop on it
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	plane.subdivide_width = 30
	plane.subdivide_depth = 30
	ground.mesh = plane
	ground.material_override = _flat(Color(0.15, 0.17, 0.16))
	add_child(ground)
	_static_box(Vector3(0, -0.5, 0), Vector3(90, 1, 90))

	# scattered low-poly rocks and dim crystals
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var rock_mat := _flat(Color(0.22, 0.24, 0.24))
	var crystal_mat := FX.glow_material(Color(0.25, 0.15, 0.5), Color(0.5, 0.3, 1.0), 0.9, 1.5)
	for i in 34:
		var p := Vector3(rng.randf_range(-22, 22), 0, rng.randf_range(-30, 6))
		if absf(p.x) < 6.0 and p.z > -18.0:
			continue
		var r := rng.randf_range(0.3, 1.3)
		var rock := FX.mesh_node(FX.faceted_sphere(r, 0.32, i + 1, 0, Vector3(1, rng.randf_range(0.5, 0.9), 1)), rock_mat)
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rock.position = p + Vector3(0, r * 0.3, 0)
		rock.rotation.y = rng.randf() * TAU
		add_child(rock)
		if i % 4 == 0:
			var c := FX.mesh_node(FX.crystal(Vector3(0.18, 0.18, 0.9) * rng.randf_range(0.7, 1.4)), crystal_mat)
			c.position = p + Vector3(0.8, 0.6, 0.3)
			c.rotation = Vector3(-PI / 2 + rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
			add_child(c)

	# three target pillars
	var pillar_mat := _flat(Color(0.34, 0.35, 0.36))
	for x in [-4.0, 0.0, 4.0]:
		var z := -12.0 if x != 0.0 else -14.0
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.55
		cyl.height = 2.6
		cyl.radial_segments = 6
		cyl.rings = 1
		pillar.mesh = cyl
		pillar.material_override = pillar_mat
		pillar.position = Vector3(x, 1.3, z)
		add_child(pillar)
		var body := _static_box(pillar.position, Vector3(0.9, 2.6, 0.9))
		body.collision_layer = 3   # layer 2 = "enemies", which the Arcane Orb passes through
		_targets.append(body)

	# the caster: a pedestal and a floating crystal
	var ped := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.35
	pcyl.bottom_radius = 0.6
	pcyl.height = 1.2
	pcyl.radial_segments = 6
	pcyl.rings = 1
	ped.mesh = pcyl
	ped.material_override = pillar_mat
	ped.position = Vector3(_hand.x, 0.6, _hand.z)
	add_child(ped)
	_orb = FX.mesh_node(FX.crystal(Vector3(0.16, 0.3, 0.16)), FX.glow_material(Color(0.9, 0.85, 1.0), Color(0.6, 0.3, 1.0), 2.5, 1.5))
	_orb.position = _hand
	add_child(_orb)
	var orb_light := FX.light(Color(0.6, 0.35, 1.0), 1.2, 4.0)
	orb_light.position = _hand
	add_child(orb_light)

	# aim marker
	var marker_mat := FX.ring_material(Color(0.5, 0.3, 1.0), Color(0.9, 0.8, 1.0), 1.5, 0.2)
	_aim_marker = FX.mesh_node(FX.quad_plane(0.8), marker_mat)
	_aim_marker.position = _aim + Vector3(0, 0.03, 0)
	add_child(_aim_marker)

	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.position = Vector3(5.5, 3.0, 7.5)
	_cam.look_at(Vector3(-0.6, 2.6, -8.0))
	for a in OS.get_cmdline_user_args():   # --cam=x,y,z,look_x,look_y,look_z for a different angle
		if a.begins_with("--cam="):
			var v := a.trim_prefix("--cam=").split_floats(",")
			_cam.position = Vector3(v[0], v[1], v[2])
			_cam.look_at(Vector3(v[3], v[4], v[5]))

	if not ("--demo" in OS.get_cmdline_user_args() or "--rift" in OS.get_cmdline_user_args() or "--orb" in OS.get_cmdline_user_args() or "--torrent" in OS.get_cmdline_user_args()):
		var ui := CanvasLayer.new()
		var label := Label.new()
		label.text = "1  Arcane Bolt     2  Arcane Seekers     3  Arcane Torrent (ultimate)     4  Gravity Rift     5  Arcane Orb     (aim with the mouse)     Space  showcase"
		label.position = Vector2(16, 12)
		label.add_theme_color_override("font_color", Color(0.85, 0.8, 1.0))
		ui.add_child(label)
		add_child(ui)


func _static_box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)
	return body

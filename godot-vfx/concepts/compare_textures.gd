extends Node3D
## Side-by-side test: the same arcane explosion, same timing and colours, looping every few seconds.
## Left: code only (shapes and shader maths). Right: the same parts using painted textures.
## Run: godot --path . res://concepts/compare_textures.tscn

const FX := preload("res://vfx/arcane_fx.gd")
const SMOKE_TEX := preload("res://vfx/textures/smoke_puff.png")
const FLARE_TEX := preload("res://vfx/textures/flare.png")
const WISP_TEX := preload("res://vfx/textures/wisp.png")

const LEFT := Vector3(-3.6, 1.2, 0)
const RIGHT := Vector3(3.6, 1.2, 0)

var _pal: Dictionary


func _ready() -> void:
	_pal = FX.palette("arcane_orb")
	_world()
	_label("Code only", LEFT)
	_label("Code + painted textures", RIGHT)
	_loop()


func _loop() -> void:
	while true:
		await get_tree().create_timer(0.4).timeout
		_code_only(LEFT)
		_textured(RIGHT)
		await get_tree().create_timer(2.8).timeout


# ---------- left: what we have now ----------

func _code_only(at: Vector3) -> void:
	var root := _root(at)
	var tw := create_tween().set_parallel(true)
	var flash_mat := FX.glow_material(_pal.hot, _pal.main, 3.5, 1.2)
	var flash := FX.mesh_node(FX.faceted_sphere(1.0, 0.1, 3, 1), flash_mat)
	flash.scale = Vector3.ONE * 0.2
	root.add_child(flash)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.6, 0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, flash_mat, "fade", 1.0, 0.0, 0.3).set_delay(0.05)
	_ring(root, tw)
	_shot(root, FX.particles(_spark_cfg({"size": 0.16, "shape": FX.Shape.STAR, "intensity": 4.0})))
	var smoke_mesh := FX.faceted_sphere(0.5, 0.25, 23, 1)
	smoke_mesh.surface_set_material(0, FX.smoke_material(Color(0.3, 0.2, 0.45), _pal.main))
	_shot(root, FX.particles(_smoke_cfg({"mesh": smoke_mesh, "scale": Vector2(1.0, 1.8),
		"colors": [Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)]})))
	_shot(root, FX.particles(_mote_cfg({"size": 0.12, "shape": FX.Shape.DIAMOND, "intensity": 3.5})))
	root.add_child(_light())


# ---------- right: the same, with painted textures ----------

func _textured(at: Vector3) -> void:
	var root := _root(at)
	var tw := create_tween().set_parallel(true)
	# flash: a painted flare plus a soft glow, instead of a faceted ball
	var fm := _tex_material(FLARE_TEX, true, false)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_color = Color(_pal.hot.r * 2.0, _pal.hot.g * 1.6, _pal.hot.b * 2.0, 1.0)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var flare := FX.mesh_node(q, fm)
	flare.scale = Vector3.ONE * 0.4
	root.add_child(flare)
	tw.tween_property(flare, "scale", Vector3.ONE * 3.6, 0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(fm, "albedo_color:a", 0.0, 0.35).set_delay(0.05)
	var gm := _tex_material(FLARE_TEX, true, false)
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.albedo_color = Color(_pal.main.r * 2.0, _pal.main.g * 2.0, _pal.main.b * 2.0, 0.8)
	var glow := FX.mesh_node(q, gm)
	glow.scale = Vector3.ONE * 1.0
	root.add_child(glow)
	tw.tween_property(glow, "scale", Vector3.ONE * 2.4, 0.2)
	tw.tween_property(gm, "albedo_color:a", 0.0, 0.5)
	_ring(root, tw)
	_shot(root, _tex_particles(_spark_cfg({}), FLARE_TEX, true, false, 0.42))
	_shot(root, _tex_particles(_smoke_cfg({"scale": Vector2(1.0, 1.8),
		"colors": [Color(0.75, 0.55, 1.0, 0.95), Color(0.5, 0.36, 0.72, 0.85), Color(0.3, 0.22, 0.45, 0.0)]}),
		SMOKE_TEX, false, true, 1.3))
	_shot(root, _tex_particles(_mote_cfg({"spin": 5.0}), WISP_TEX, true, false, 0.5))
	root.add_child(_light())


# ---------- shared ----------

func _spark_cfg(extra: Dictionary) -> Dictionary:
	var c := {"amount": 60, "lifetime": 1.0, "one_shot": true, "explosiveness": 0.95, "radius": 0.3, "spread": 75.0,
		"velocity": Vector2(4.0, 9.0), "gravity": Vector3(0, -4, 0), "damping": 2.5,
		"colors": [_pal.hot, _pal.main, Color(_pal.deep, 0.0)]}
	c.merge(extra, true)
	return c


func _smoke_cfg(extra: Dictionary) -> Dictionary:
	var c := {"amount": 14, "lifetime": 1.9, "one_shot": true, "explosiveness": 0.85, "radius": 0.6,
		"direction": Vector3.UP, "spread": 80.0, "velocity": Vector2(0.8, 2.2), "damping": 1.6,
		"gravity": Vector3(0, 0.6, 0), "spin": 1.0, "scale_curve": [Vector2(0, 0.35), Vector2(0.4, 1), Vector2(1, 0.85)]}
	c.merge(extra, true)
	return c


func _mote_cfg(extra: Dictionary) -> Dictionary:
	var c := {"amount": 18, "lifetime": 1.5, "one_shot": true, "explosiveness": 0.8, "radius": 0.5, "spread": 80.0,
		"velocity": Vector2(0.4, 1.4), "gravity": Vector3(0, 1.0, 0), "damping": 1.2,
		"scale_curve": [Vector2(0, 0.2), Vector2(0.25, 1), Vector2(1, 0)],
		"colors": [_pal.hot, _pal.accent, Color(_pal.main, 0.0)]}
	c.merge(extra, true)
	return c


func _ring(root: Node3D, tw: Tween) -> void:
	var rm := FX.ring_material(_pal.main, _pal.hot, 3.0, 0.14)
	var ring := FX.mesh_node(FX.quad_plane(), rm)
	ring.position = Vector3(0, -1.15, 0)
	ring.scale = Vector3.ONE * 0.2
	root.add_child(ring)
	tw.tween_property(ring, "scale", Vector3.ONE * 2.6, 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, rm, "fade", 1.0, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _tex_material(tex: Texture2D, additive: bool, atlas: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	if atlas:
		m.particles_anim_h_frames = 2
		m.particles_anim_v_frames = 2
		m.particles_anim_loop = false
	return m


func _tex_particles(cfg: Dictionary, tex: Texture2D, additive: bool, atlas: bool, size: float) -> GPUParticles3D:
	var p := FX.particles(cfg)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _tex_material(tex, additive, atlas)
	p.draw_pass_1 = q
	if atlas:
		var pm := p.process_material as ParticleProcessMaterial
		pm.anim_offset_min = 0.0
		pm.anim_offset_max = 1.0
	return p


func _root(at: Vector3) -> Node3D:
	var r := Node3D.new()
	add_child(r)
	r.position = at
	get_tree().create_timer(3.0).timeout.connect(r.queue_free)
	return r


func _shot(root: Node3D, p: GPUParticles3D) -> void:
	p.one_shot = true
	root.add_child(p)
	p.emitting = true


func _light() -> OmniLight3D:
	var l := FX.light(_pal.main, 8.0, 7.0)
	create_tween().tween_property(l, "light_energy", 0.0, 0.8)
	return l


func _label(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 56
	l.outline_size = 12
	l.pixel_size = 0.01
	l.position = Vector3(at.x, 4.6, 0)
	l.modulate = Color(0.92, 0.88, 1.0)
	add_child(l)


func _world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.09)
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
	gm.albedo_color = Color(0.13, 0.14, 0.2)
	ground.material_override = gm
	add_child(ground)
	var div := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 6, 0.04)
	div.mesh = bm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.4, 0.4, 0.5)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	div.material_override = dm
	div.position = Vector3(0, 3, -2)
	add_child(div)
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	cam.position = Vector3(0, 3.6, 10.5)
	cam.look_at(Vector3(0, 1.8, 0))

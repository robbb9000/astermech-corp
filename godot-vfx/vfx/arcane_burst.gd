class_name ArcaneBurst
extends Node3D
## One-shot arcane impact: a light pop, an expanding flash, a shockwave ring, a rune mark, sparks and floating motes.
## Add it to the scene, place it, then call play(). It frees itself when done.

const FX := preload("res://vfx/arcane_fx.gd")


## style keys (all optional): rune (bool), sparks (int), motes (int), ring (float, ring size), light (float),
## spark_speed (float).
func play(pal: Dictionary, size := 1.0, normal := Vector3.UP, style := {}) -> void:
	var lay := FX.basis_from_normal(normal)
	var up := lay.y
	var tw := create_tween().set_parallel(true)

	# light pop
	var l := FX.light(pal.main, 5.0 * size * float(style.get("light", 1.0)), 5.5 * size)
	l.position = up * 0.5 * size
	add_child(l)
	tw.tween_property(l, "light_energy", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# flash: a faceted ball that punches out fast and fades
	var flash_mat := FX.glow_material(pal.hot, pal.main, 4.0, 1.4)
	var flash := FX.mesh_node(FX.faceted_sphere(0.5, 0.18, 3, 1), flash_mat)
	flash.scale = Vector3.ONE * 0.15 * size
	add_child(flash)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.25 * size, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, flash_mat, "fade", 1.0, 0.0, 0.22).set_delay(0.06)

	# shockwave ring along the surface
	var ring_mat := FX.ring_material(pal.main, pal.hot, 3.5)
	var ring := FX.mesh_node(FX.quad_plane(), ring_mat)
	ring.basis = lay.scaled(Vector3.ONE * 0.1 * size)
	ring.position = up * 0.04
	add_child(ring)
	var ring_size := float(style.get("ring", 1.6)) * size
	tw.tween_property(ring, "scale", Vector3.ONE * ring_size, 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	FX.tween_param(tw, ring_mat, "fade", 1.0, 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# rune burned onto the surface for a moment
	if bool(style.get("rune", true)):
		var rune_mat := FX.rune_material(pal.main, pal.deep, 2.2)
		rune_mat.set_shader_parameter("fade", 0.0)
		rune_mat.set_shader_parameter("spin", 1.2)
		var rune := FX.mesh_node(FX.quad_plane(), rune_mat)
		rune.basis = lay.scaled(Vector3.ONE * 0.55 * size)
		rune.position = up * 0.03
		add_child(rune)
		tw.tween_property(rune, "scale", Vector3.ONE * 0.85 * size, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		FX.tween_param(tw, rune_mat, "fade", 0.0, 1.0, 0.06)
		FX.tween_param(tw, rune_mat, "fade", 1.0, 0.0, 0.7).set_delay(0.3)

	# sparks thrown off the surface
	var speed := float(style.get("spark_speed", 1.0))
	var spark_count := int(style.get("sparks", 28))
	if spark_count > 0:
		var sparks := FX.particles({
			"amount": spark_count, "lifetime": 0.55, "one_shot": true, "explosiveness": 1.0,
			"radius": 0.1 * size, "spread": 75.0, "velocity": Vector2(3.0, 7.5) * size * speed,
			"gravity": Vector3(0, -9, 0), "damping": 3.0, "size": 0.13 * size, "shape": FX.Shape.STAR, "intensity": 4.0,
			"colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]})
		sparks.basis = lay
		add_child(sparks)

	# slow motes that drift up after the pop
	var motes := FX.particles({
		"amount": int(style.get("motes", 10)), "lifetime": 1.2, "one_shot": true, "explosiveness": 0.85,
		"radius": 0.25 * size, "spread": 80.0, "velocity": Vector2(0.4, 1.4) * size,
		"gravity": Vector3(0, 1.2, 0), "damping": 1.5, "size": 0.1 * size, "shape": FX.Shape.DIAMOND, "intensity": 3.0,
		"scale_curve": [Vector2(0, 0.2), Vector2(0.2, 1), Vector2(1, 0)],
		"colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]})
	motes.basis = lay
	add_child(motes)

	get_tree().create_timer(1.6).timeout.connect(queue_free)

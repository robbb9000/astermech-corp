extends Node3D
## What every ability does. use(slot) runs the function named "<hero id>_<slot>": 0 to 2 are the regular ones, 3 is
## the ultimate. Damage goes through game.damage(), which also lights any cold brazier it touches.

const Kit := preload("res://game/kit.gd")
const FX := preload("res://vfx/arcane_fx.gd")
const BoltScene := preload("res://vfx/arcane_bolt.tscn")
const SeekerScene := preload("res://vfx/arcane_seeker.tscn")
const OrbScene := preload("res://vfx/arcane_orb.tscn")
const RiftScene := preload("res://vfx/gravity_rift.tscn")
const TorrentScene := preload("res://vfx/arcane_torrent.tscn")

const RANGE := 14.0

var game: Node
var me: Node3D
var pal_name := "torrent"
var pal: Dictionary

var _shots: Array = []        # things in flight, moved in _process
var _ticks: Array = []        # things that act over time: [function(delta) -> bool still going]


func use(hero: Dictionary, slot: int) -> void:
	pal_name = hero.palette
	pal = FX.palette(pal_name)
	call("%s_%d" % [hero.id, slot])


# ---------- shared pieces ----------

func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout


func _hand() -> Vector3:
	return me.position + Vector3(0, 1.25, 0) + me.forward() * 0.5


## Where to aim: the nearest shade or cold brazier in range, or straight ahead. Turns the hero towards it.
func _aim(reach := RANGE) -> Dictionary:
	var t: Dictionary = game.nearest_target(reach)
	if t.is_empty():
		return {"at": _hand() + me.forward() * reach, "node": null}
	me.face(t.at - me.position)
	return t


func _ground(p: Vector3, lift := 0.08) -> Vector3:
	return Vector3(p.x, maxf(game.island.height_at(p.x, p.z), 0.0) + lift, p.z)


func _burst(at: Vector3, size: float, style := {}, palette := {}) -> void:
	var b := ArcaneBurst.new()
	add_child(b)
	b.global_position = at
	var s := {"rune": false, "sparks": 18, "motes": 6, "light": 0.6}
	s.merge(style, true)
	b.play(pal if palette.is_empty() else palette, size, Vector3.UP, s)


func _trail(follow: Node3D, width: float, time: float, strength := 1.1) -> Node3D:
	var tr := FX.trail(follow, width, time, pal.main, pal.deep, strength, 0.35)
	add_child(tr)
	return tr


func _glow(color: Color, amount := 0.7) -> ShaderMaterial:
	return Kit.mat(color, amount)


func _sprinkle(parent: Node3D, amount: int, spread_radius: float, up := 1.5, size := 0.14) -> GPUParticles3D:
	var p := FX.particles({"amount": amount, "lifetime": 0.7, "radius": spread_radius, "direction": Vector3.UP, "spread": 50.0, "velocity": Vector2(0.4, up),
		"size": size, "intensity": 1.6, "colors": [pal.hot, pal.main, Color(pal.deep, 0.0)]})
	parent.add_child(p)
	return p


## Repeat every frame until the function returns false.
func _while(f: Callable) -> void:
	_ticks.append(f)


## Launch something. opts: speed, reach, radius, damage, knock, pierce, back (returns), lob (arc), spin, blast, sound
func _shoot(body: Node3D, from: Vector3, at: Vector3, opts := {}) -> void:
	add_child(body)
	body.position = from
	var s := {"node": body, "from": from, "speed": 20.0, "reach": RANGE + 2.0, "radius": 0.5, "damage": 1.0, "knock": 4.0, "pierce": false,
		"back": false, "lob": 0.0, "spin": Vector3.ZERO, "blast": 0.0, "gone": 0.0, "skip": [], "trail": null, "returning": false, "sound": ""}
	s.merge(opts, true)
	s.dir = (at - from).normalized()
	s.span = from.distance_to(at)
	body.look_at(from + s.dir, Vector3.UP if absf(s.dir.y) < 0.95 else Vector3.RIGHT)
	_shots.append(s)


func _process(delta: float) -> void:
	if me == null:
		return
	for i in range(_ticks.size() - 1, -1, -1):
		if not _ticks[i].call(delta):
			_ticks.remove_at(i)
	for i in range(_shots.size() - 1, -1, -1):
		if _fly(_shots[i], delta):
			_shots.remove_at(i)


func _fly(s: Dictionary, delta: float) -> bool:
	var n: Node3D = s.node
	if s.returning:
		s.dir = (me.position + Vector3(0, 1.2, 0) - n.position).normalized()
	var step: Vector3 = s.dir * s.speed * delta
	n.position += step
	s.gone += step.length()
	if s.lob > 0.0:
		var t: float = s.gone / s.span
		n.position.y += s.lob * (4.0 * (1.0 - 2.0 * t)) * step.length() / s.span
	n.rotation += s.spin * delta
	var struck: Array = game.damage(n.position, s.radius, s.damage, s.knock, s.skip)
	s.skip.append_array(struck)
	var done: bool = not struck.is_empty() and not s.pierce
	if s.returning:
		done = n.position.distance_to(me.position + Vector3(0, 1.2, 0)) < 1.0 or s.gone > 60.0
	elif s.gone >= s.reach or n.position.y < game.island.height_at(n.position.x, n.position.z) + 0.05:
		if s.back:
			s.returning = true
			s.skip = []
		else:
			done = true
	if not done:
		if not struck.is_empty():
			_burst(n.position, 0.5, {"sparks": 10, "motes": 2})
		return false
	if s.blast > 0.0:
		game.damage(n.position, s.blast, s.damage, s.knock * 1.5, s.skip)
		game.shake(0.25)
	if not s.returning:
		_burst(n.position, 0.7 + s.blast * 0.45)
		if s.sound != "":
			game.sfx.play(s.sound)
	if s.trail:
		s.trail.stop()
	n.queue_free()
	return true


## Hero rushes forward, hurting whatever is in the way.
func _rush(dir: Vector3, speed: float, time: float, width: float, each: Callable = Callable()) -> void:
	me.dash(dir, speed, time)
	var tr := _trail(me.figure.hair, 1.1, 0.35, 0.9)
	var low := Kit.pivot(me, Vector3(0, 0.5, 0))
	var tr2 := _trail(low, 0.8, 0.3, 0.9)
	var skip := []
	var state := {"t": time, "next": 0.0}
	_while(func(delta: float) -> bool:
		state.t -= delta
		state.next -= delta
		skip.append_array(game.damage(me.position + Vector3(0, 0.9, 0), width, 2.0, 9.0, skip))
		if each.is_valid() and state.next <= 0.0:
			state.next = 0.06
			each.call(me.position)
		if state.t > 0.0 and me.dashing():
			return true
		tr.stop()
		tr2.stop()
		low.queue_free()
		return false)


## A patch of ground that hurts shades for a while.
func _zone(at: Vector3, radius: float, time: float, damage_each := 1.0, rune := true) -> Node3D:
	var z := Kit.pivot(self, _ground(at, 0.14))
	var mat := FX.rune_material(pal.main, pal.deep, 0.9) if rune else FX.ring_material(pal.main, pal.hot, 1.0, 0.1)
	var disc := FX.mesh_node(FX.quad_plane(), mat)
	disc.scale = Vector3.ONE * 0.05
	z.add_child(disc)
	_sprinkle(z, 40, radius * 0.8, 2.2)
	var tw := create_tween()
	tw.tween_property(disc, "scale", Vector3.ONE * radius, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var state := {"t": time, "next": 0.2}
	_while(func(delta: float) -> bool:
		state.t -= delta
		state.next -= delta
		if state.next <= 0.0:
			state.next = 0.5
			game.damage(z.position + Vector3(0, 0.9, 0), radius, damage_each, 0.5)
		if state.t > 0.0:
			return true
		var out := create_tween()
		out.tween_property(z, "scale", Vector3.ONE * 0.01, 0.25)
		out.tween_callback(z.queue_free)
		return false)
	return z


# Something that thrusts up out of the ground, stands a moment and sinks back.
func _erupt(at: Vector3, mesh: Mesh, mat: Material, height: float, stay: float, tilt := Vector3.ZERO) -> void:
	var g := _ground(at, 0.0)
	var n := Kit.add(self, mesh, mat, g - Vector3(0, height, 0), tilt)
	var tw := n.create_tween()
	tw.tween_property(n, "position", g + Vector3(0, height * 0.42, 0), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(stay)
	tw.tween_property(n, "position", g - Vector3(0, height, 0), 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


# A flat curved blade, from tip to tip across x, bulging along -z.
static func _crescent(width: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 12
	var outer := []
	var inner := []
	for i in STEPS + 1:
		var a := lerpf(-1.25, 1.25, float(i) / STEPS)
		outer.append(Vector3(sin(a) * width, 0, -cos(a) * width))
		inner.append(Vector3(sin(a) * width * 0.98, 0, -cos(a) * (width - thick) + 0.0))
	for i in STEPS:
		for tri in [[outer[i], outer[i + 1], inner[i]], [inner[i], outer[i + 1], inner[i + 1]]]:
			for v in [tri[0], tri[1], tri[2], tri[2], tri[1], tri[0]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v + Vector3(0, 0, width * 0.7))
	return st.commit()


# ---------- the Mage: arcane ----------

func mage_0() -> void:
	var t := _aim()
	var b := BoltScene.instantiate()
	b.use_physics = false
	b.max_distance = RANGE + 2.0
	add_child(b)
	b.impacted.connect(func(p: Vector3, _n: Vector3, _c: Object) -> void: game.damage(p, 0.9, 1.0, 5.0))
	b.launch(_hand(), t.at)
	game.sfx.play("bolt")


func mage_1() -> void:
	for i in 3:
		var t := _aim()
		var s := SeekerScene.instantiate()
		s.use_physics = false
		s.turn_rate = 5.0
		add_child(s)
		s.impacted.connect(func(p: Vector3, _n: Vector3, _c: Object) -> void: game.damage(p, 1.1, 1.5, 4.0))
		s.launch(_hand(), t.at, t.node)
		game.sfx.play("bolt")
		await _wait(0.13)


func mage_2() -> void:
	var t := _aim(10.0)
	var o := OrbScene.instantiate()
	o.wind_up = 0.3
	o.speed = 7.5
	o.travel = clampf(_hand().distance_to(t.at), 3.0, 9.0)
	o.blast_radius = 3.4
	o.orb_radius = 0.6
	add_child(o)
	o.shake_requested.connect(func(s: float, _d: float) -> void: game.shake(s * 0.5))
	o.exploded.connect(func(p: Vector3, r: float) -> void:
		game.damage(p, r, 3.0, 10.0)
		game.sfx.play("boom"))
	o.cast(me.figure.hand, t.at)
	game.sfx.play("swap")


func mage_3() -> void:
	var t := _aim()
	var beam := TorrentScene.instantiate()
	beam.duration = 2.4
	beam.wind_up = 0.6
	beam.width = 0.45
	beam.max_length = 15.0
	beam.turn_rate = 90.0
	add_child(beam)
	beam.shake_requested.connect(func(s: float, _d: float) -> void: game.shake(s * 0.5))
	beam.channel(me.figure.hand, t.at)
	game.sfx.play("beam")
	game.hold(3.0)
	var state := {"next": 0.6, "beam": beam}
	_while(func(delta: float) -> bool:
		if not is_instance_valid(state.beam) or state.beam.is_queued_for_deletion():
			return false
		var aim := _aim()
		state.beam.aim_at(aim.at)
		state.next -= delta
		if state.beam.is_firing() and state.next <= 0.0:
			state.next = 0.2
			var from: Vector3 = state.beam.global_position
			var to: Vector3 = state.beam.beam_end()
			var skip := []
			for i in 16:
				skip.append_array(game.damage(from.lerp(to, i / 15.0), 0.8, 1.0, 2.0, skip))
		return true)


# ---------- Rokan: fire ----------

func rokan_0() -> void:
	var t := _aim()
	var ball := Node3D.new()
	Kit.add(ball, FX.faceted_sphere(0.34, 0.2, 5, 1), _glow(Color(1.0, 0.24, 0.04), 0.8))
	Kit.add(ball, FX.faceted_sphere(0.24, 0.2, 2, 1), _glow(Color(1.0, 0.85, 0.35), 1.6), Vector3(0, 0, -0.16))
	_sprinkle(ball, 26, 0.2, 1.4, 0.2)
	ball.add_child(FX.light(pal.main, 1.6, 5.0))
	_shoot(ball, _hand(), t.at, {"speed": 19.0, "spin": Vector3(0, 0, 9), "blast": 1.3, "sound": "fire"})
	_shots[-1].trail = _trail(ball, 0.6, 0.28)
	game.sfx.play("fire")


func rokan_1() -> void:
	_aim(6.0)
	game.sfx.play("fire")
	var hub := Kit.pivot(me, Vector3(0, 1.0, 0))
	hub.rotation.y = atan2(-me.forward().x, -me.forward().z) + 2.2
	var tips := []
	for r in [3.9, 3.2, 2.4]:
		var tip := Kit.pivot(hub, Vector3(0, 0, -r))
		tips.append(_trail(tip, 0.95 if r > 3.0 else 0.6, 0.3, 1.2))
	_sprinkle(hub.get_child(0), 60, 0.4, 2.4, 0.22)
	var tw := create_tween()
	tw.tween_property(hub, "rotation:y", hub.rotation.y - TAU * 0.95, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _wait(0.16)
	game.damage(me.position + Vector3(0, 0.9, 0) + me.forward() * 0.6, 4.2, 2.0, 9.0)
	game.shake(0.2)
	await _wait(0.3)
	for t in tips:
		t.stop()
	hub.queue_free()


func rokan_2() -> void:
	game.sfx.play("fire")
	_rush(me.forward(), 21.0, 0.3, 1.4, func(p: Vector3) -> void: _flame_patch(p, 1.6))


func _flame_patch(at: Vector3, time: float) -> void:
	var f := Kit.pivot(self, _ground(at, 0.0))
	Kit.add(f, Kit.flame(0.3, 0.95), _glow(Color(1.0, 0.24, 0.04), 0.8))
	Kit.add(f, Kit.flame(0.18, 0.55), _glow(Color(1.0, 0.68, 0.14), 0.9), Vector3(0, 0, 0.16))
	f.scale = Vector3.ONE * 0.1
	var tw := f.create_tween()
	tw.tween_property(f, "scale", Vector3.ONE * randf_range(0.9, 1.4), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(time)
	tw.tween_callback(func() -> void: game.damage(f.position + Vector3(0, 0.8, 0), 1.0, 0.5, 1.0))
	tw.tween_property(f, "scale", Vector3.ONE * 0.05, 0.3)
	tw.tween_callback(f.queue_free)


func rokan_3() -> void:
	game.hold(1.5)
	game.sfx.play("beam")
	var at: Vector3 = me.position
	_burst(_ground(at, 0.2), 1.6, {"ring": 2.0})
	await _wait(0.35)
	for ring in 4:
		var r := 1.8 + ring * 1.75
		var count := 6 + ring * 3
		for i in count:
			var a := TAU * i / count + ring * 0.5
			_flame_pillar(at + Vector3(cos(a) * r, 0, sin(a) * r), 1.0 + ring * 0.12)
		game.damage(at + Vector3(0, 0.9, 0), r + 0.9, 3.0, 9.0)
		game.shake(0.45)
		game.sfx.play("fire" if ring < 3 else "boom")
		await _wait(0.2)


func _flame_pillar(at: Vector3, s: float) -> void:
	var f := Kit.pivot(self, _ground(at, 0.0))
	Kit.add(f, Kit.flame(0.72, 2.9), _glow(Color(1.0, 0.22, 0.03), 0.75))
	Kit.add(f, Kit.flame(0.42, 1.7), _glow(Color(1.0, 0.62, 0.1), 0.9), Vector3(0.1, 0, 0.36))
	Kit.add(f, Kit.flame(0.42, 1.7), _glow(Color(1.0, 0.62, 0.1), 0.9), Vector3(-0.1, 0, -0.36))
	f.scale = Vector3(0.3, 0.02, 0.3)
	f.rotation.y = randf() * TAU
	var tw := f.create_tween()
	tw.tween_property(f, "scale", Vector3(s, s, s), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(f, "rotation:y", f.rotation.y + 4.0, 0.8)
	tw.tween_property(f, "scale", Vector3(0.02, s * 1.3, 0.02), 0.3)
	tw.tween_callback(f.queue_free)


# ---------- Izhan: water ----------

func izhan_0() -> void:
	var t := _aim()
	var blade := Node3D.new()
	Kit.add(blade, _crescent(1.15, 0.5), _glow(Color(0.1, 0.5, 1.0), 0.7), Vector3.ZERO, Vector3(0, 0, 14))
	Kit.add(blade, _crescent(1.0, 0.22), _glow(Color(0.75, 0.95, 1.0), 0.9), Vector3(0, 0.05, 0), Vector3(0, 0, 14))
	_sprinkle(blade, 24, 0.7, 1.0)
	_shoot(blade, _hand(), t.at, {"speed": 17.0, "radius": 1.0, "pierce": true, "reach": 13.0, "sound": "water"})
	game.sfx.play("water")


func izhan_1() -> void:
	game.sfx.play("water")
	_rush(me.forward(), 23.0, 0.32, 1.5, func(p: Vector3) -> void: _burst(_ground(p, 0.3), 0.45, {"sparks": 10, "motes": 3, "light": 0.2}))


func izhan_2() -> void:
	var t := _aim(9.0)
	var r := RiftScene.instantiate()
	r.palette_name = "water"
	r.duration = 3.0
	r.hover = 1.3
	r.orb_size = 0.55
	add_child(r)
	var at := _ground(t.at if t.node != null else me.position + me.forward() * 5.0, 0.2)
	r.place(at)
	r.shake_requested.connect(func(s: float, _d: float) -> void: game.shake(s * 0.4))
	r.tick.connect(func(p: Vector3, rad: float) -> void: game.damage(p, rad, 0.5, 0.0))
	r.burst.connect(func(p: Vector3, rad: float) -> void:
		game.damage(p, rad + 0.5, 2.0, 12.0)
		game.sfx.play("water"))
	game.sfx.play("water")
	var state := {"t": 3.0}
	_while(func(delta: float) -> bool:
		state.t -= delta
		for s in game.shades:
			if s.alive and s.position.distance_to(at) < 6.0:
				s.pull(at, 7.0)
		return state.t > 0.0)


func izhan_3() -> void:
	game.hold(0.9)
	_aim()
	game.sfx.play("beam")
	var dir: Vector3 = me.forward()
	var wave := Kit.pivot(self, me.position - dir * 1.0)
	wave.rotation.y = atan2(-dir.x, -dir.z)
	# a curling wall, built in bands from deep blue to foam
	var profile := [Vector2(1.5, 0.0), Vector2(0.75, 1.1), Vector2(0.25, 2.1), Vector2(-0.35, 2.85), Vector2(-1.15, 3.0), Vector2(-1.7, 2.45)]
	var colors := [Color(0.03, 0.24, 0.6), Color(0.05, 0.36, 0.78), Color(0.1, 0.52, 0.92), Color(0.35, 0.75, 0.98), Color(0.88, 0.98, 1.0)]
	for k in 5:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 12:
			var q := []
			for c in [[i, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]:
				var x: float = (c[0] / 12.0 - 0.5) * 10.0
				var edge := 1.0 - pow(absf(x) / 5.4, 3.0)
				q.append(Vector3(x, profile[c[1]].y * edge * (1.0 + 0.09 * sin(x * 2.3)), profile[c[1]].x + x * x * 0.07))
			for v in [q[0], q[1], q[2], q[1], q[3], q[2], q[2], q[1], q[0], q[2], q[3], q[1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		Kit.add(wave, st.commit(), _glow(colors[k], 0.35))
	var foam := FX.particles({"amount": 110, "lifetime": 0.7, "radius": 1.0, "direction": Vector3.UP, "spread": 60.0, "velocity": Vector2(1.0, 4.0), "gravity": Vector3(0, -9, 0),
		"size": 0.24, "intensity": 1.2, "colors": [Color.WHITE, Color(0.6, 0.9, 1.0), Color(0.1, 0.5, 1.0, 0.0)]})
	var pm: ParticleProcessMaterial = foam.process_material
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.6, 0.3, 0.5)
	foam.position = Vector3(0, 2.4, -0.8)
	wave.add_child(foam)
	wave.scale = Vector3(0.5, 0.05, 0.5)
	create_tween().tween_property(wave, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var skip := []
	var state := {"t": 0.0}
	_while(func(delta: float) -> bool:
		state.t += delta
		if state.t > 0.3:
			wave.position += dir * 11.0 * delta
			wave.position.y = lerpf(wave.position.y, game.island.height_at(wave.position.x, wave.position.z), 0.25)
			game.shake(0.16)
			for x in [-3.6, -1.2, 1.2, 3.6]:
				skip.append_array(game.damage(wave.to_global(Vector3(x, 1.2, -0.4)), 1.8, 6.0, 14.0, skip))
		if state.t < 1.7:
			return true
		foam.emitting = false
		game.sfx.play("water")
		var out := create_tween()
		out.tween_property(wave, "scale", Vector3(1.15, 0.03, 1.5), 0.35)
		out.tween_callback(wave.queue_free)
		return false)


# ---------- Torren: earth ----------

func torren_0() -> void:
	var t := _aim(12.0)
	var rock := Node3D.new()
	Kit.add(rock, FX.faceted_sphere(0.46, 0.25, 7, 0), Kit.mat(Color(0.46, 0.4, 0.36)))
	Kit.add(rock, FX.faceted_sphere(0.39, 0.4, 3, 0), _glow(Color(1.0, 0.42, 0.06), 0.8))
	var span := _hand().distance_to(t.at)
	_shoot(rock, _hand() + Vector3(0, 0.6, 0), t.at, {"speed": 14.0, "lob": minf(span * 0.12, 1.4), "reach": span + 1.0, "radius": 0.7, "damage": 1.5, "knock": 7.0,
		"spin": Vector3(5, 3, 0), "blast": 1.5, "sound": "stone"})
	_shots[-1].trail = _trail(rock, 0.5, 0.22, 0.7)
	game.sfx.play("stone")


func torren_1() -> void:
	game.sfx.play("stone")
	var hub := Kit.pivot(me, Vector3(0, 1.0, 0))
	for i in 6:
		var a := TAU * i / 6.0
		var arm := Kit.pivot(hub, Vector3(cos(a) * 1.9, 0.25 * sin(i * 2.1), sin(a) * 1.9))
		Kit.add(arm, FX.faceted_sphere(0.36, 0.28, i, 0), Kit.mat(Color(0.48, 0.42, 0.38)))
		Kit.add(arm, FX.faceted_sphere(0.3, 0.42, i + 3, 0), _glow(Color(1.0, 0.42, 0.06), 0.8))
	hub.scale = Vector3.ONE * 0.1
	create_tween().tween_property(hub, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var state := {"t": 6.0, "next": 0.0}
	_while(func(delta: float) -> bool:
		if not is_instance_valid(hub):
			return false
		state.t -= delta
		state.next -= delta
		hub.rotation.y += delta * 4.2
		if state.next <= 0.0:
			state.next = 0.35
			game.damage(me.position + Vector3(0, 0.9, 0), 2.4, 1.0, 9.0)
		if state.t > 0.0:
			return true
		var out := create_tween()
		out.tween_property(hub, "scale", Vector3.ONE * 0.05, 0.25)
		out.tween_callback(hub.queue_free)
		return false)


func torren_2() -> void:
	game.sfx.play("jump")
	if not me.leap():
		me.velocity.y = -13.0
	me.landed.connect(func() -> void:
		var at: Vector3 = me.position
		game.damage(at + Vector3(0, 0.9, 0), 4.6, 2.5, 11.0)
		_burst(_ground(at, 0.15), 1.5, {"ring": 2.7, "sparks": 24})
		Kit.debris(self, _ground(at, 0.3), Color(0.45, 0.38, 0.32), 26, 0.26)
		for i in 9:
			var a := TAU * i / 9.0
			_erupt(at + Vector3(cos(a), 0, sin(a)) * 2.6, Kit.cyl(0.0, 0.42, 1.5, 5), Kit.mat(Color(0.46, 0.4, 0.37)), 1.5, 0.45, Vector3(sin(a) * 25, 0, -cos(a) * 25))
		game.shake(0.6)
		game.sfx.play("stone"), CONNECT_ONE_SHOT)


func torren_3() -> void:
	game.hold(1.4)
	game.sfx.play("beam")
	var at: Vector3 = me.position
	var turn := randf() * TAU
	var stone := Kit.mat(Color(0.45, 0.39, 0.37))
	var vein := _glow(Color(1.0, 0.42, 0.06), 0.8)
	_burst(_ground(at, 0.2), 1.4, {"ring": 2.2})
	await _wait(0.3)
	for step in 6:
		var r := 1.7 + step * 1.35
		var tall := 1.6 + step * 0.42
		for i in 7:
			var a := turn + TAU * i / 7.0 + step * 0.13
			var spot := at + Vector3(cos(a) * r, 0, sin(a) * r)
			var lean := Vector3(sin(a) * 16, 0, -cos(a) * 16)
			_erupt(spot, Kit.cyl(0.0, 0.34 + step * 0.06, tall, 5), stone, tall, 0.9 - step * 0.06, lean)
			_erupt(spot + Vector3(0.25, 0, 0.2), Kit.cyl(0.0, 0.2, tall * 0.65, 4), vein, tall * 0.65, 0.8 - step * 0.06, lean)
			if step % 2 == 0:
				Kit.debris(self, _ground(spot, 0.2), Color(0.4, 0.34, 0.3), 5, 0.2)
		game.damage(at + Vector3(0, 0.9, 0), r + 0.9, 2.5, 8.0)
		game.shake(0.5)
		game.sfx.play("stone" if step < 5 else "boom")
		await _wait(0.12)


# ---------- Seryth: bow and thorns ----------

func _arrow(from: Vector3, at: Vector3, opts := {}) -> void:
	var a := Node3D.new()
	Kit.add(a, Kit.box(Vector3(0.05, 0.05, 0.95)), Kit.mat(Color(0.5, 0.36, 0.22)))
	Kit.add(a, FX.crystal(Vector3(0.11, 0.11, 0.26)), _glow(Color(0.35, 0.95, 0.4), 1.0), Vector3(0, 0, -0.55))
	Kit.add(a, Kit.box(Vector3(0.22, 0.02, 0.2)), Kit.mat(Color(0.9, 0.9, 0.85)), Vector3(0, 0, 0.42))
	var o := {"speed": 32.0, "radius": 0.55, "pierce": true, "damage": 1.0, "reach": 18.0}
	o.merge(opts, true)
	_shoot(a, from, at, o)
	_shots[-1].trail = _trail(a, 0.22, 0.2, 0.9)


func seryth_0() -> void:
	var t := _aim(17.0)
	_arrow(_hand(), t.at, {"damage": 1.5})
	game.sfx.play("arrow")


func seryth_1() -> void:
	var t := _aim()
	var dir: Vector3 = (t.at - _hand()).normalized()
	for i in 5:
		_arrow(_hand(), _hand() + dir.rotated(Vector3.UP, (i - 2) * 0.17) * 12.0, {"reach": 13.0})
	game.sfx.play("arrow")


func seryth_2() -> void:
	game.sfx.play("dash")
	_aim(8.0)
	var at: Vector3 = me.position
	me.dash(-me.forward(), 19.0, 0.26)
	_zone(at, 2.4, 3.5, 0.75)
	for i in 10:
		var a := TAU * i / 10.0
		var r := 1.9 if i % 2 == 0 else 1.0
		_erupt(at + Vector3(cos(a) * r, 0, sin(a) * r), Kit.cyl(0.0, 0.15, 1.3, 4), Kit.mat(Color(0.16, 0.42, 0.16), 0.1), 1.3, 3.1, Vector3(sin(a) * 24, 0, -cos(a) * 24))


func seryth_3() -> void:
	game.hold(0.7)
	var t := _aim(13.0)
	var at := _ground(t.at if t.node != null else me.position + me.forward() * 7.0, 0.1)
	_zone(at, 4.4, 3.0, 0.0, false)
	game.sfx.play("beam")
	await _wait(0.45)
	for volley in 12:
		for i in 6:
			var spot := _ground(at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * 4.0, 0.0)
			var sky := spot + Vector3(2.5, 13.0, 1.0)
			_arrow(sky, spot, {"speed": 38.0, "damage": 0.0, "radius": 0.1, "reach": 13.2})
		if volley % 2 == 1:
			game.damage(at + Vector3(0, 0.9, 0), 4.4, 1.5, 2.0)
			game.sfx.play("arrow")
			game.shake(0.15)
		await _wait(0.17)


# ---------- Brannoc: hammer and light ----------

func _hammer(s: float) -> Node3D:
	var h := Node3D.new()
	var steel := _glow(Color(0.62, 0.63, 0.7), 0.0)
	var gold := _glow(Color(1.0, 0.7, 0.2), 0.9)
	Kit.add(h, Kit.cyl(0.07, 0.07, 1.5, 6), Kit.mat(Color(0.3, 0.2, 0.15)), Vector3(0, -0.5, 0))
	Kit.add(h, Kit.box(Vector3(1.05, 0.56, 0.6)), steel, Vector3(0, 0.35, 0))
	for x in [-1.0, 1.0]:
		Kit.add(h, Kit.box(Vector3(0.16, 0.66, 0.7)), gold, Vector3(0.45 * x, 0.35, 0))
	h.scale = Vector3.ONE * s
	return h


func brannoc_0() -> void:
	var t := _aim(11.0)
	var spinner := Node3D.new()
	var h := _hammer(0.62)
	h.rotation_degrees = Vector3(90, 0, 0)
	spinner.add_child(h)
	_shoot(spinner, _hand(), t.at, {"speed": 18.0, "radius": 0.9, "pierce": true, "back": true, "reach": 11.0, "damage": 1.0, "knock": 6.0, "spin": Vector3(0, 22, 0)})
	_shots[-1].trail = _trail(spinner, 0.55, 0.25, 0.8)
	game.sfx.play("dash")


func brannoc_1() -> void:
	game.sfx.play("dash")
	var shield := Kit.pivot(me.figure, Vector3(0, 1.0, -0.95))
	Kit.add(shield, Kit.box(Vector3(1.35, 1.6, 0.1)), _glow(Color(1.0, 0.72, 0.22), 0.6))
	Kit.add(shield, Kit.box(Vector3(0.95, 1.2, 0.14)), _glow(Color(1.0, 0.93, 0.7), 0.7))
	_rush(me.forward(), 20.0, 0.36, 1.7)
	await _wait(0.36)
	_burst(me.position + Vector3(0, 1.0, 0) + me.forward() * 1.1, 1.1, {"ring": 1.8})
	game.damage(me.position + Vector3(0, 0.9, 0) + me.forward(), 2.6, 1.0, 13.0)
	game.shake(0.35)
	game.sfx.play("stone")
	if is_instance_valid(shield):
		shield.queue_free()


func brannoc_2() -> void:
	game.sfx.play("holy")
	var z := _zone(me.position, 3.8, 5.0)
	for i in 6:
		var a := TAU * i / 6.0
		var post := Kit.add(z, FX.crystal(Vector3(0.13, 0.13, 0.5)), _glow(Color(1.0, 0.76, 0.28), 0.9), Vector3(cos(a) * 3.6, 0.9, sin(a) * 3.6), Vector3(90, 0, 0))
		var tw := post.create_tween().set_loops(3)
		tw.tween_property(post, "position:y", 1.3, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(post, "position:y", 0.9, 0.9).set_trans(Tween.TRANS_SINE)


func brannoc_3() -> void:
	game.hold(1.2)
	var t := _aim(12.0)
	var at := _ground(t.at if t.node != null else me.position + me.forward() * 6.0, 0.1)
	game.sfx.play("holy")
	_zone(at, 5.0, 1.3, 0.0)
	var h := _hammer(3.4)
	add_child(h)
	h.position = at + Vector3(0, 15, 0)
	h.rotation = Vector3(PI, me.rotation.y, 0.0)
	var tw := create_tween()
	tw.tween_property(h, "position", at + Vector3(0, 10.5, 0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "position", at + Vector3(0, 2.0, 0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	game.damage(at + Vector3(0, 0.9, 0), 5.8, 8.0, 15.0)
	_burst(at + Vector3(0, 0.2, 0), 2.4, {"ring": 3.0, "sparks": 50, "motes": 20})
	Kit.debris(self, at + Vector3(0, 0.3, 0), Color(0.5, 0.44, 0.36), 34, 0.3)
	for i in 10:
		var a := TAU * i / 10.0
		_erupt(at + Vector3(cos(a), 0, sin(a)) * 3.8, Kit.cyl(0.0, 0.3, 2.4, 4), _glow(Color(1.0, 0.76, 0.28), 0.7), 2.4, 0.5, Vector3(sin(a) * 18, 0, -cos(a) * 18))
	game.shake(1.0)
	game.sfx.play("boom")
	await _wait(0.7)
	var out := create_tween()
	out.tween_property(h, "scale", Vector3.ONE * 0.02, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	out.tween_callback(h.queue_free)

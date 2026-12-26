extends Node3D
## The mage you play. Walk, jump, climb cliffs, hop in mid-air and glide.
## Sparks are the climbing energy: climbing and air hops burn them, standing on level ground refills them, and
## every brazier you light adds one more.

const Kit := preload("res://game/kit.gd")
const FX := preload("res://vfx/arcane_fx.gd")
const Figure := preload("res://game/figure.gd")

## Tuning. Change these to change how the game feels.
const RUN := 6.8
const GRAVITY := 21.0
const JUMP := 8.2
const HOP := 7.6
const CLIMB := 3.1            # metres up per second
const SPARK_CLIMB := 3.4      # metres of cliff per spark
const TOO_STEEP := 1.05       # rise over run; anything steeper has to be climbed
const GLIDE_FALL := 1.7
const GLIDE_SPEED := 9.5

enum {GROUND, AIR, CLIMBING, SLIDING, SWIM}

var island: Node3D
var sfx: Node
var velocity := Vector3.ZERO
var state := GROUND
var gliding := false
var max_sparks := 1
var sparks := 1.0
var figure: Node3D

var _walk := 0.0
var _facing := 0.0
var _wings: Node3D
var _wing_trails: Array = []
var _coyote := 0.0


func _ready() -> void:
	figure = Figure.new()
	add_child(figure)
	figure.build({"coat": Color(0.2, 0.13, 0.3), "trim": Color(0.9, 0.62, 0.26), "skin": Color(0.62, 0.4, 0.27),
		"hair": Color(0.9, 0.87, 0.97), "cloth": Color(0.75, 0.1, 0.14), "long_hair": true, "ears": true})
	# the glider: two panes of arcane light
	_wings = Kit.pivot(figure, Vector3(0, 1.75, 0.15))
	var pane := FX.crystal(Vector3(1.15, 0.05, 0.42))
	var wm := Kit.mat(Color(0.55, 0.3, 0.95), 0.45)
	for x in [-1.0, 1.0]:
		Kit.add(_wings, pane, wm, Vector3(1.05 * x, 0.25, 0), Vector3(0, 12.0 * x, 14.0 * x)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_wings.scale = Vector3.ONE * 0.01
	_wings.visible = false


## Advance one step. want: direction to move in (world space, length 0..1). No engine physics, so it can also be
## run flat out by the automatic playthrough.
func step(delta: float, want: Vector3, jump: bool, hold: bool) -> void:
	var p := position
	var flat := Vector2(want.x, want.z).limit_length(1.0)
	var slope: Vector2 = island.slope_at(p.x, p.z)
	var steep := slope.length() > TOO_STEEP
	gliding = false
	_coyote = maxf(_coyote - delta, 0.0)

	if state != AIR:
		if p.y < -0.4 and island.height_at(p.x, p.z) < -0.5:
			state = SWIM
		elif steep:
			state = CLIMBING if sparks > 0.0 and state != SLIDING else SLIDING
		else:
			state = GROUND

	match state:
		GROUND, SWIM:
			var top := RUN if state == GROUND else RUN * 0.5
			var v := Vector2(velocity.x, velocity.z).lerp(flat * top, 1.0 - exp(-13.0 * delta))
			velocity = Vector3(v.x, 0.0, v.y)
			sparks = minf(sparks + delta * 5.0, max_sparks)
			_coyote = 0.12
			if jump:
				_leave(JUMP)
				_play("jump")
		CLIMBING:
			var up := slope.normalized()
			var along := Vector2(-up.y, up.x)
			var rise := flat.dot(up)
			var side := flat.dot(along)
			if absf(rise) < 0.25:
				rise = 0.0
			var v := up * (rise * CLIMB / slope.length()) + along * side * 1.8
			velocity = Vector3(v.x, 0.0, v.y)
			sparks -= delta * (maxf(rise, 0.0) * CLIMB / SPARK_CLIMB + absf(side) * 0.2 + 0.05)
			if sparks <= 0.0:
				sparks = 0.0
				state = SLIDING
			elif jump:   # kick off the wall
				sparks = maxf(sparks - 0.5, 0.0)
				_leave(5.0)
				velocity -= Vector3(up.x, 0, up.y) * 6.0
				_play("jump")
		SLIDING:
			var down := -slope.normalized()
			var v := Vector2(velocity.x, velocity.z).lerp(down * 9.0 / maxf(slope.length(), 1.0), 1.0 - exp(-6.0 * delta))
			velocity = Vector3(v.x, 0.0, v.y)
			if jump:
				_leave(2.0)
				velocity += Vector3(down.x, 0, down.y) * 4.0
		AIR:
			velocity.y -= GRAVITY * delta
			if jump and _coyote > 0.0:
				_leave(JUMP)
				_coyote = 0.0
				_play("jump")
			elif jump and sparks >= 1.0:
				sparks -= 1.0
				velocity.y = HOP
				_play("hop")
				_puff()
			gliding = hold and velocity.y < 0.0
			if gliding:
				velocity.y = maxf(velocity.y, -GLIDE_FALL)
			var top := GLIDE_SPEED if gliding else RUN
			var v := Vector2(velocity.x, velocity.z).lerp(flat * top, 1.0 - exp((-2.2 if gliding else -4.5) * delta))
			velocity.x = v.x
			velocity.z = v.y

	p += velocity * delta
	# invisible edge of the world, far out at sea
	var out := Vector2(p.x, p.z)
	if out.length() > 76.0:
		out = out.normalized() * 76.0
		p.x = out.x
		p.z = out.y
	for s in island.solids:
		if p.y < s[3]:
			var away := Vector2(p.x - s[0], p.z - s[1])
			var gap: float = s[2] + 0.32
			if away.length_squared() < gap * gap and away.length_squared() > 0.0001:
				away = away.normalized() * gap
				p.x = s[0] + away.x
				p.z = s[1] + away.y

	var floor_y := maxf(island.height_at(p.x, p.z), -0.6)
	if state == AIR:
		if p.y <= floor_y:
			p.y = floor_y
			if velocity.y < -7.0:
				_play("land")
			velocity.y = 0.0
			state = SLIDING if island.slope_at(p.x, p.z).length() > TOO_STEEP and sparks <= 0.0 else GROUND
	elif state == GROUND and p.y - floor_y > 0.04 and island.slope_at(p.x, p.z).length() > TOO_STEEP:
		state = AIR     # ran off an edge
	else:
		p.y = floor_y
	position = p


func _leave(up: float) -> void:
	state = AIR
	_coyote = 0.0
	velocity.y = up


func _play(sound: String) -> void:
	if sfx:
		sfx.play(sound)


func _puff() -> void:
	if not is_inside_tree():
		return
	var pal := FX.palette("bolt")
	var b := ArcaneBurst.new()
	get_parent().add_child(b)
	b.global_position = global_position
	b.play(pal, 0.6, Vector3.UP, {"rune": false, "sparks": 10, "motes": 4, "ring": 1.6, "light": 0.4})


func face(dir: Vector3) -> void:
	_facing = atan2(-dir.x, -dir.z)


func animate(delta: float, casting: bool) -> void:
	var flat := Vector2(velocity.x, velocity.z)
	var slope: Vector2 = island.slope_at(position.x, position.z)
	if state == CLIMBING:
		_facing = atan2(-slope.x, -slope.y)
	elif flat.length() > 0.6 and not casting:
		_facing = atan2(-flat.x, -flat.y)
	figure.rotation.y = lerp_angle(figure.rotation.y, _facing, 1.0 - exp(-13.0 * delta))
	var pace := minf(flat.length() / RUN, 1.0) if state != CLIMBING else minf(flat.length() * slope.length() / CLIMB, 1.0)
	_walk += delta * (12.5 if state != CLIMBING else 9.0) * pace
	var swing := sin(_walk) * 0.8 * pace
	var l := [swing, -swing]
	var a := [-swing * 0.8, swing * 0.8]
	var lean := -0.1 * pace
	match state:
		CLIMBING:
			a = [2.6 + swing * 0.6, 2.6 - swing * 0.6]
			lean = -0.2
		AIR:
			l = [0.5, -0.35]
			a = [2.9, 2.9] if gliding else [0.7, 0.9]
			lean = -0.45 if gliding else -0.05
		SLIDING:
			a = [2.0, 2.2]
			lean = 0.3
		SWIM:
			a = [1.6 + swing, 1.6 - swing]
	if casting:
		a[1] = 1.6
	var k := 1.0 - exp(-16.0 * delta)
	for i in 2:
		figure.legs[i].rotation.x = lerpf(figure.legs[i].rotation.x, l[i], k)
		figure.arms[i].rotation.x = lerpf(figure.arms[i].rotation.x, a[i], k)
	figure.rotation.x = lerpf(figure.rotation.x, lean, k)
	figure.position.y = absf(sin(_walk)) * 0.09 * pace if state == GROUND else (-0.5 + 0.06 * sin(_walk * 0.5) if state == SWIM else 0.0)
	figure.hair.rotation.x = lerpf(figure.hair.rotation.x, 1.3 if gliding else 0.12 + 0.6 * pace + 0.1 * sin(_walk), k * 0.5)

	_wings.visible = _wings.scale.x > 0.05 or gliding
	_wings.scale = _wings.scale.lerp(Vector3.ONE * (1.0 if gliding else 0.01), 1.0 - exp(-18.0 * delta))
	if gliding and _wing_trails.is_empty():
		var pal := FX.palette("bolt")
		for x in [-2.0, 2.0]:
			var tip := Kit.pivot(_wings, Vector3(x, 0.5, 0))
			var tr := FX.trail(tip, 0.16, 0.5, pal.main, pal.deep, 1.2, 0.2)
			get_parent().add_child(tr)
			_wing_trails.append([tr, tip])
	elif not gliding and not _wing_trails.is_empty():
		for t in _wing_trails:
			t[0].stop()
			t[1].queue_free()
		_wing_trails.clear()

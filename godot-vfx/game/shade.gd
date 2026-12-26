extends Node3D
## An ash shade: a nuisance, not a danger. It drifts after you, and if it touches you it pinches a spark and shoves
## you. Beaten shades come back after a while.

const Kit := preload("res://game/kit.gd")
const FX := preload("res://vfx/arcane_fx.gd")

const SIGHT := 9.0
const LEASH := 11.0
const RETURN_TIME := 40.0

var game: Node
var home := Vector3.ZERO
var big := false
var hp := 3.0
var alive := true
var still := false            # test dummies stay put

var _body: Node3D
var _mats: Array[ShaderMaterial] = []
var _push := Vector3.ZERO
var _flash := 0.0
var _rest := 0.0
var _gone := 0.0
var _age := randf() * 10.0


func _ready() -> void:
	hp = max_hp()
	_body = Kit.pivot(self, Vector3.ZERO)
	var ash := Kit.mat(Color(0.13, 0.1, 0.17))
	var rim := Kit.mat(Color(0.24, 0.17, 0.3))
	var eye := Kit.mat(Color(1.0, 0.45, 0.15), 1.6)
	_mats = [ash, rim]
	Kit.add(_body, FX.faceted_sphere(0.5, 0.16, 3, 1), ash)
	Kit.add(_body, Kit.cyl(0.42, 0.0, 0.9, 6), rim, Vector3(0, -0.45, 0))
	for x in [-1.0, 1.0]:
		Kit.add(_body, Kit.box(Vector3(0.13, 0.17, 0.08)), eye, Vector3(0.18 * x, 0.08, -0.46), Vector3(0, 0, 14.0 * x))
		Kit.add(_body, Kit.cyl(0.0, 0.13, 0.42, 4), rim, Vector3(0.27 * x, 0.52, 0), Vector3(0, 0, -22.0 * x))
	_body.scale = Vector3.ONE * (1.7 if big else 1.0)


func max_hp() -> float:
	return 9.0 if big else 3.0


func radius() -> float:
	return 0.9 if big else 0.55


func hurt(amount: float, from: Vector3, knock: float) -> void:
	if not alive:
		return
	hp -= amount
	_flash = 0.12
	var away := position - from
	away.y = 0.0
	_push = (_push + away.normalized() * knock * (0.5 if big else 1.0)).limit_length(14.0)
	if hp <= 0.0:
		alive = false
		visible = false
		_gone = RETURN_TIME
		Kit.debris(game.world, position, Color(0.16, 0.12, 0.2), 18 if big else 10, 0.22)
		var b := ArcaneBurst.new()
		game.world.add_child(b)
		b.global_position = position
		b.play(FX.palette("fire"), 1.1 if big else 0.7, Vector3.UP, {"rune": false, "sparks": 14, "motes": 10, "light": 0.4})
		game.sfx.play("puff")


## Dragged towards a point by a whirlpool.
func pull(to: Vector3, strength: float) -> void:
	var d := to - position
	d.y = 0.0
	if d.length() > 0.4:
		_push = _push.lerp(d.normalized() * strength, 0.2)


func _process(delta: float) -> void:
	if not alive:
		_gone -= delta
		if _gone <= 0.0 and game.hiker.position.distance_to(home) > 12.0:
			alive = true
			visible = true
			hp = max_hp()
			position = home
		return
	_age += delta
	_flash -= delta
	_rest = maxf(_rest - delta, 0.0)
	for m in _mats:
		m.set_shader_parameter("flash", 0.8 if _flash > 0.0 else 0.0)
	var player: Node3D = game.hiker
	var to := player.position + Vector3(0, 0.9, 0) - position
	var level := absf(to.y) < 2.5
	var flat := Vector3(to.x, 0, to.z)
	var want := Vector3.ZERO
	if not still:
		if _rest <= 0.0 and level and flat.length() < SIGHT and position.distance_to(home) < LEASH and game.mode == "play" and game.talking.is_empty():
			want = flat.normalized() * (2.6 if big else 3.6)
			if flat.length() < radius() + 0.45 and player.state <= 1:
				_rest = 2.5
				player.sparks = maxf(player.sparks - 1.0, 0.0)
				player.knock(flat.normalized() * 6.0)
				_push = -flat.normalized() * 6.0
				game.on_pinched()
		else:
			var back := home - position
			back.y = 0.0
			if back.length() > 1.0:
				want = back.normalized() * 1.8
	_push = _push.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	var next := position + (want + _push) * delta
	# stay on the ledge: never step onto a cliff
	if game.island.slope_at(next.x, next.z).length() < 1.3 and game.island.height_at(next.x, next.z) > 0.2:
		position.x = next.x
		position.z = next.z
	position.y = lerpf(position.y, game.island.height_at(position.x, position.z) + (1.5 if big else 1.0) + 0.14 * sin(_age * 2.6), 1.0 - exp(-8.0 * delta))
	var look := flat if flat.length() < SIGHT * 1.5 else home - position
	if look.length() > 0.3:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-6.0 * delta))
	_body.rotation.z = 0.08 * sin(_age * 3.1)

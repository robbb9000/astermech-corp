extends Node
## Emberclimb, a playtest: a small, unhurried climbing and gliding game.
## Light the cold braziers with any ability; six heroes (heroes.gd) have four each (powers.gd). Each fire adds a
## spark, which lets you climb taller cliffs, up to the beacon at the summit.
##
## Test arguments (after "--"): --bot plays it through (--lit=3 starts it with three fires burning), --glide leaps off
## a high ledge, --gate checks how many sparks each cliff needs, --abilities tests all 24 abilities, --show=2 shows
## one hero's four in turn.

const Kit := preload("res://game/kit.gd")
const FX := preload("res://vfx/arcane_fx.gd")
const Island := preload("res://game/island.gd")
const Hiker := preload("res://game/hiker.gd")
const Figure := preload("res://game/figure.gd")
const Hud := preload("res://game/hud.gd")
const Sfx := preload("res://game/sfx.gd")
const Heroes := preload("res://game/heroes.gd")
const Powers := preload("res://game/powers.gd")
const Shade := preload("res://game/shade.gd")
const TorrentScene := preload("res://vfx/arcane_torrent.tscn")

const PIXEL_ROWS := [270, 200, 0]     # P cycles through these picture heights; 0 = full resolution
# where the braziers stand: x, z
const BRAZIERS := [Vector2(15, 45), Vector2(-33, 34), Vector2(26, 23), Vector2(-14, 20), Vector2(10, 11)]

var mode := "title"           # title, play, finale, end
var clock := 0.0
var play_time := 0.0
var finish_time := 0.0
var hiker: Node3D
var island: Node3D
var sfx: Node
var world: Node3D
var braziers: Array = []      # {pos, lit, flame, light, wisp}
var petals: Array = []
var petals_found := 0
var petals_total := 0
var talking := {}
var prompt := ""
var near_person := false
var prompt_at := Vector3.ZERO
var banner := ""
var banner_sub := ""
var banner_time := 0.0

var hero := 0                 # who you are playing, an index into Heroes.ALL
var cooldowns: Array = []     # seconds left, per hero and slot
var shades: Array = []
var powers: Node3D
var touch := false            # a finger has touched the screen, so show the touch controls
var stick := Vector2.ZERO     # touch joystick, length 0..1
var stick_at := Vector2.ZERO
var hud: Control

var _stick_finger := -1
var _turn_finger := -1
var _jump_finger := -1
var _hold_time := 0.0
var _met := {}
var _people: Array = []
var _frame: SubViewportContainer
var _view: SubViewport
var _cam: Camera3D
var _pixel_mode := 0
var _yaw := 0.0
var _turn := 0.0
var _inward := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0
var _glide_view := 0.0
var _jump_queued := false
var _cast_time := 0.0
var _beacon: Node3D
var _beacon_top := Vector3.ZERO
var _env: Environment
var _clouds: Array = []
var _sun: DirectionalLight3D
var _bot := false
var _gliding_test := false
var _bot_still := false
var _bot_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	FX.daylight = true
	_frame = SubViewportContainer.new()
	_frame.stretch = true
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.positional_shadow_atlas_size = 0
	_frame.add_child(_view)
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_view.add_child(world)
	sfx = Sfx.new()
	add_child(sfx)

	_build_sky()
	_add_clouds()
	island = Island.new()
	world.add_child(island)
	var clear := [Vector3(0, 0, 52), Island.PEAK]
	for b in BRAZIERS:
		var p: Vector3 = island.flat_spot(b.x, b.y)
		clear.append(p)
		_add_brazier(p)
	for who in Heroes.ALL:
		cooldowns.append([0.0, 0.0, 0.0, 0.0])
		if who.id == "mage":
			continue
		var p: Vector3 = island.flat_spot(who.at.x, who.at.y)
		clear.append(p)
		_add_person(who, p)
	_add_beacon()
	island.scatter(clear)
	_add_petals()

	_add_shades(clear)

	hiker = Hiker.new()
	hiker.island = island
	hiker.sfx = sfx
	world.add_child(hiker)
	powers = Powers.new()
	powers.game = self
	powers.me = hiker
	world.add_child(powers)
	_wear(0)
	hiker.position = island.on_ground(0, 52)
	_focus = hiker.position

	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 1600.0
	_cam.near = 0.5
	world.add_child(_cam)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var om := ShaderMaterial.new()
	om.shader = preload("res://game/shaders/outline.gdshader")
	om.render_priority = -100
	var outline := MeshInstance3D.new()
	outline.mesh = quad
	outline.material_override = om
	outline.extra_cull_margin = 10000.0
	_cam.add_child(outline)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	touch = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	get_window().size_changed.connect(_fit)
	_fit()
	_move_camera(1.0)

	var args := OS.get_cmdline_user_args()
	if "--gate" in args:
		_gate_test()
	elif "--bot" in args:
		_bot = true
		mode = "play"
	elif "--glide" in args:
		_bot = true
		_gliding_test = true
		mode = "play"
		hiker.position = island.on_ground(9, 11)
		_focus = hiker.position
		_move_camera(1.0)
	elif "--abilities" in args:
		_ability_test()
	for a in args:
		if a.begins_with("--show="):   # every ability of one hero in turn
			_show_hero(int(a.trim_prefix("--show=")))
		if a.begins_with("--lit="):
			for i in int(a.trim_prefix("--lit=")):
				_light(braziers[i])
				hiker.position = island.on_ground(braziers[i].pos.x + 2.0, braziers[i].pos.z)
			if lit_count() == braziers.size():
				hiker.position = island.on_ground(Island.PEAK.x, Island.PEAK.z + 6.0)
			_focus = hiker.position
			_move_camera(1.0)


func _fit() -> void:
	var rows: int = PIXEL_ROWS[_pixel_mode]
	var win := get_window().size
	_frame.stretch_shrink = 1 if rows == 0 else maxi(roundi(mini(win.x, win.y) / float(rows)), 1)
	if _cam:   # upright phones need a taller view to see enough to the sides
		_cam.fov = 42.0 if win.x >= win.y else 60.0


# ---------- the world ----------

func _build_sky() -> void:
	_env = Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.45, 0.68)
	sm.sky_horizon_color = Color(0.93, 0.76, 0.6)
	sm.ground_horizon_color = Color(0.86, 0.75, 0.64)
	sm.ground_bottom_color = Color(0.86, 0.75, 0.64)
	sm.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sm
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.55, 0.62, 0.85)
	_env.ambient_light_energy = 0.75
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.15
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.86, 0.75, 0.64)
	_env.fog_density = 0.003
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	world.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 38, 0)
	_sun.light_color = Color(1.0, 0.86, 0.64)
	_sun.light_energy = 1.5
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.12
	_sun.shadow_normal_bias = 3.5
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 75.0
	world.add_child(_sun)


func _add_clouds() -> void:
	var puff := FX.faceted_sphere(1.0, 0.16, 8, 1, Vector3(1, 0.55, 1))
	var white := Kit.mat(Color(0.95, 0.88, 0.85), 0.22)
	for i in 11:
		var a := TAU * i / 11.0
		var c := Kit.pivot(world, Vector3(cos(a) * (62.0 + 9.0 * (i % 4)), 22.0 + 6.5 * (i % 5), sin(a) * (62.0 + 9.0 * (i % 4))))
		for k in 4:
			var m := Kit.add(c, puff, white, Vector3(k * 2.6 - 4.0, sin(k * 1.9 + i) * 0.5, cos(k * 2.3) * 1.1))
			m.scale = Vector3.ONE * (1.6 + 0.9 * sin(k * 1.4 + 0.6))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_clouds.append(c)


func _flame(parent: Node3D, at: Vector3, s: float) -> Node3D:
	var f := Kit.pivot(parent, at)
	Kit.add(f, Kit.flame(0.34, 1.0), Kit.mat(Color(1.0, 0.24, 0.04), 0.9))
	Kit.add(f, Kit.flame(0.2, 0.6), Kit.mat(Color(1.0, 0.68, 0.14), 1.0), Vector3(0, 0.02, 0.17))
	for c in f.get_children():
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(FX.particles({"amount": 14, "lifetime": 1.3, "radius": 0.2, "direction": Vector3.UP, "spread": 20.0, "velocity": Vector2(1.0, 2.4),
		"size": 0.13, "intensity": 2.0, "colors": [Color(1, 0.8, 0.4), Color(1, 0.35, 0.1), Color(0.6, 0.1, 0.05, 0.0)]}))
	f.scale = Vector3.ONE * s
	return f


func _add_brazier(p: Vector3) -> void:
	var root := Kit.pivot(world, p)
	var stone := Kit.mat(Color(0.5, 0.46, 0.44))
	var trim := Kit.mat(Color(0.38, 0.34, 0.35))
	Kit.add(root, Kit.box(Vector3(1.5, 0.4, 1.5)), trim, Vector3(0, 0.15, 0))
	Kit.add(root, Kit.box(Vector3(1.05, 1.2, 1.05)), stone, Vector3(0, 0.9, 0))
	Kit.add(root, Kit.box(Vector3(1.3, 0.22, 1.3)), trim, Vector3(0, 1.55, 0))
	Kit.add(root, Kit.cyl(0.52, 0.36, 0.34), stone, Vector3(0, 1.8, 0))
	var flame := _flame(root, Vector3(0, 1.95, 0), 1.25)
	flame.visible = false
	var light := FX.light(Color(1.0, 0.55, 0.2), 0.0, 9.0)
	light.position = Vector3(0, 2.7, 0)
	root.add_child(light)
	# a small arcane wisp hangs over cold braziers, so you can spot them from afar
	var wisp := FX.mesh_node(FX.crystal(Vector3(0.22, 0.22, 0.42)), Kit.mat(Color(0.62, 0.3, 1.0), 0.9))
	wisp.position = Vector3(0, 3.3, 0)
	wisp.rotation.x = PI / 2.0
	root.add_child(wisp)
	island.solids.append([p.x, p.z, 0.75, p.y + 1.6])
	braziers.append({"pos": p, "lit": false, "flame": flame, "light": light, "wisp": wisp})


func _add_beacon() -> void:
	var p: Vector3 = island.on_ground(Island.PEAK.x, Island.PEAK.z)
	_beacon = Kit.pivot(world, p)
	var stone := Kit.mat(Color(0.52, 0.5, 0.55))
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		Kit.add(_beacon, Kit.cyl(0.22, 0.34, 3.4), stone, Vector3(cos(a) * 1.7, 1.5, sin(a) * 1.7))
		island.solids.append([p.x + cos(a) * 1.7, p.z + sin(a) * 1.7, 0.3, p.y + 3.2])
	Kit.add(_beacon, Kit.cyl(1.0, 1.3, 0.7), stone, Vector3(0, 0.2, 0))
	island.solids.append([p.x, p.z, 1.0, p.y + 0.6])
	var crystal := Kit.add(_beacon, FX.crystal(Vector3(0.55, 0.55, 1.25)), Kit.mat(Color(0.35, 0.3, 0.5), 0.15), Vector3(0, 2.4, 0), Vector3(90, 0, 0))
	crystal.name = "Crystal"
	_beacon_top = p + Vector3(0, 2.4, 0)


func _add_person(who: Dictionary, p: Vector3) -> void:
	var f := Figure.new()
	world.add_child(f)
	f.build(who.look)
	f.position = p
	f.rotation.y = atan2(-(0.0 - p.x), -(60.0 - p.z))
	island.solids.append([p.x, p.z, 0.4, p.y + 1.8])
	if who.name == "Torren":   # his stones hover beside him
		for i in 3:
			var r := Kit.add(f, FX.faceted_sphere(0.17, 0.25, i, 0), Kit.mat(Color(0.5, 0.45, 0.4)), Vector3(0.7 + 0.25 * i, 1.7 + 0.35 * (i % 2), -0.2))
			r.name = "Stone%d" % i
	_people.append({"id": who.id, "name": who.name, "lines": who.lines, "node": f, "home": p})


func _add_shades(clear: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var spots: Array[Vector3] = []
	for attempt in 900:
		if spots.size() >= 20:
			break
		var x := rng.randf_range(-54, 54)
		var z := rng.randf_range(-54, 54)
		var p: Vector3 = island.on_ground(x, z)
		if p.y > 1.4 and p.y < 40.0 and island.slope_at(x, z).length() < 0.4 and island._clear(p, clear, 9.0) and island._clear(p, spots, 9.0) and Vector2(x, z - 52.0).length() > 16.0:
			spots.append(p)
	for i in spots.size():
		var s := Shade.new()
		s.game = self
		s.big = i % 5 == 4
		s.position = spots[i] + Vector3(0, 1, 0)
		s.home = s.position
		world.add_child(s)
		shades.append(s)


func _add_petals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var mesh := FX.crystal(Vector3(0.2, 0.08, 0.32))
	var m := Kit.mat(Color(1.0, 0.5, 0.68), 0.9)
	var spots: Array[Vector3] = []
	for attempt in 600:
		if spots.size() >= 18:
			break
		var x := rng.randf_range(-56, 56)
		var z := rng.randf_range(-56, 56)
		var p: Vector3 = island.on_ground(x, z)
		if p.y > 1.4 and island.slope_at(x, z).length() < 0.4 and island._clear_solids(p, 0.9) and island._clear(p, spots, 13.0):
			spots.append(p + Vector3(0, 0.95, 0))
	# and some hanging in the air past the ledges, to glide through
	for v in [Vector3(16, 14, 40), Vector3(-34, 12, 26), Vector3(38, 13, 10), Vector3(-24, 24, 27), Vector3(24, 28, 14), Vector3(8, 38, 22)]:
		spots.append(v)
	for p in spots:
		petals.append(Kit.add(world, mesh, m, p))
	petals_total = petals.size()


# ---------- input ----------

# Anything on the HUD that can be tapped or clicked ends up here, as does the matching key.
func press(id: String) -> void:
	if get_tree().paused:
		match id:
			"resume", "pause": get_tree().paused = false
			"restart": _restart()
			"sound": sfx.muted = not sfx.muted
		return
	match id:
		"start": _begin()
		"pause":
			if mode != "title":
				get_tree().paused = true
		"restart": _restart()
		"swap": swap_hero(1)
		"talk": _talk()
		"jump":
			if mode == "title":
				_begin()
			elif talking.is_empty():
				_jump_queued = true
			else:
				_next_line()
		"0", "1", "2", "3":
			if mode == "title":
				_begin()
			elif talking.is_empty():
				cast(int(id))
			else:
				_next_line()


func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch = true
		if event.pressed:
			_finger_down(event.index, event.position)
		else:
			_stick_finger = -1 if event.index == _stick_finger else _stick_finger
			_turn_finger = -1 if event.index == _turn_finger else _turn_finger
			_jump_finger = -1 if event.index == _jump_finger else _jump_finger
			if _stick_finger == -1:
				stick = Vector2.ZERO
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			stick = ((event.position - stick_at) / (hud.unit() * 62.0)).limit_length(1.0)
		elif event.index == _turn_finger:
			_turn -= event.relative.x / hud.unit() * 0.006
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_turn -= event.relative.x * 0.006
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id: String = hud.button_at(event.position)
		press(id if id != "" else "0")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode != 0 else event.keycode:
			KEY_SPACE: press("jump")
			KEY_F, KEY_1: press("0")
			KEY_Q, KEY_2:
				if get_tree().paused and event.keycode == KEY_Q and not OS.has_feature("web"):
					get_tree().quit()
				press("1")
			KEY_C, KEY_3: press("2")
			KEY_R, KEY_4: press("3")
			KEY_E: press("talk")
			KEY_TAB, KEY_T: press("swap")
			KEY_ESCAPE: press("pause")
			KEY_P:
				_pixel_mode = (_pixel_mode + 1) % PIXEL_ROWS.size()
				_fit()
			KEY_M: sfx.muted = not sfx.muted
			KEY_F11:
				var full := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
			KEY_ENTER, KEY_KP_ENTER:
				if get_tree().paused or mode == "end":
					_restart()


func _finger_down(finger: int, at: Vector2) -> void:
	var id: String = hud.button_at(at)
	if id != "":
		if id == "jump":
			_jump_finger = finger
		press(id)
	elif get_tree().paused:
		pass
	elif mode == "title":
		_begin()
	elif not talking.is_empty():
		_next_line()
	elif at.x < get_window().size.x * 0.45 and _stick_finger == -1:
		_stick_finger = finger
		stick_at = at
		stick = Vector2.ZERO
	elif _turn_finger == -1:
		_turn_finger = finger


func _begin() -> void:
	mode = "play"
	_say("Emberclimb", "Rokan is waving you over")


func _say(big: String, small: String, time := 4.0) -> void:
	banner = big
	banner_sub = small
	banner_time = time


func _talk() -> void:
	if not talking.is_empty():
		_next_line()
		return
	if mode not in ["play", "end"]:
		return
	for who in _people:
		if who.node.visible and who.node.position.distance_to(hiker.position) < 3.0:
			talking = {"name": who.name, "lines": who.lines, "at": 0, "typed": 0.0, "node": who.node}
			_met[who.id] = true
			hiker.face(who.node.position - hiker.position)
			return


func _next_line() -> void:
	var line: String = talking.lines[talking.at]
	if talking.typed < line.length():
		talking.typed = line.length()
	elif talking.at + 1 < talking.lines.size():
		talking.at += 1
		talking.typed = 0.0
	else:
		talking = {}


# ---------- magic ----------

func lit_count() -> int:
	return braziers.reduce(func(n: int, b: Dictionary) -> int: return n + int(b.lit), 0)


func swap_hero(by: int) -> void:
	if _hold_time > 0.0 or _cast_time > 0.0 or mode == "finale" or not talking.is_empty() or hiker.dashing():
		return
	_wear(posmod(hero + by, Heroes.ALL.size()))
	sfx.play("swap")
	if mode != "title":
		powers.pal = FX.palette(Heroes.ALL[hero].palette)
		powers._burst(hiker.position + Vector3(0, 0.9, 0), 0.9, {"ring": 1.4})


func _wear(index: int) -> void:
	hero = index
	hiker.dress(Heroes.ALL[index].look)
	for who in _people:   # you cannot meet yourself
		who.node.visible = who.id != Heroes.ALL[index].id


## Keep the hero slow and casting for a while (for channelled ultimates).
func hold(seconds: float) -> void:
	_hold_time = seconds
	_cast_time = seconds


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func on_pinched() -> void:
	sfx.play("ouch")
	shake(0.35)
	if not _met.has("pinched"):
		_met["pinched"] = true
		_say("Pinched!", "Shades steal sparks. Hit them with your abilities.", 3.5)


## The nearest shade or cold brazier within reach, as {at, node}, or {} if there is none.
func nearest_target(reach: float) -> Dictionary:
	var from: Vector3 = hiker.position + Vector3(0, 1.2, 0)
	var best := reach
	var found := {}
	for s in shades:
		var d: float = from.distance_to(s.position)
		if s.alive and d < best:
			best = d
			found = {"at": s.position, "node": s}
	for b in braziers:
		var at: Vector3 = b.pos + Vector3(0, 2.0, 0)
		if not b.lit and from.distance_to(at) < best:
			best = from.distance_to(at)
			found = {"at": at, "node": b.wisp}
	return found


## Hurt every shade in a ball and light every brazier it touches. Returns the shades hit; pass them back as skip to
## hit each one only once.
func damage(at: Vector3, radius: float, amount: float, knock: float, skip: Array = []) -> Array:
	var struck := []
	for s in shades:
		if s.alive and s not in skip and at.distance_to(s.position) < radius + s.radius():
			struck.append(s)
			if amount > 0.0:
				s.hurt(amount, at, knock)
	for b in braziers:
		if not b.lit and amount > 0.0 and at.distance_to(b.pos + Vector3(0, 1.7, 0)) < radius + 1.0:
			_light(b)
			struck.append(b)
	return struck


func cast(slot: int) -> void:
	if mode not in ["play", "end"] or _hold_time > 0.0:
		return
	if mode == "play" and hiker.position.distance_to(_beacon.position) < 7.0 and slot in [0, 3]:
		if lit_count() == braziers.size():
			_finale()
			return
		_say("The beacon stays dark", "Light all five fires first", 3.0)
	if cooldowns[hero][slot] > 0.0 or hiker.dashing():
		return
	cooldowns[hero][slot] = Heroes.ALL[hero].powers[slot][2]
	_cast_time = 0.35
	powers.use(Heroes.ALL[hero], slot)


func _light(b: Dictionary) -> void:
	if b.lit:
		return
	b.lit = true
	b.flame.visible = true
	b.wisp.visible = false
	b.flame.scale = Vector3.ONE * 0.1
	var tw := world.create_tween().set_parallel(true)
	tw.tween_property(b.flame, "scale", Vector3.ONE * 1.25, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(b.light, "light_energy", 2.2, 0.5)
	var burst := ArcaneBurst.new()
	world.add_child(burst)
	burst.global_position = b.pos + Vector3(0, 2.1, 0)
	burst.play(FX.palette("fire"), 1.6, Vector3.UP, {"rune": false, "sparks": 40, "motes": 14, "ring": 2.2})
	b.wisp.visible = false
	hiker.max_sparks += 1
	hiker.sparks = hiker.max_sparks
	sfx.play("light")
	_shake = maxf(_shake, 0.25)
	var left := braziers.size() - lit_count()
	if _bot:
		print("%5.1fs  fire %d lit at %.0f m" % [play_time, lit_count(), b.pos.y])
	_say("A fire wakes", "+1 spark: you can climb higher" if left > 0 else "All fires lit. The beacon is waiting at the summit.")


func _finale() -> void:
	mode = "finale"
	finish_time = play_time
	if _bot:
		print("%5.1fs  beacon reached at %.0f m" % [play_time, hiker.position.y])
	hiker.face(_beacon_top - hiker.position)
	_turn += 1.0     # swing round to see the beam from the side
	var t := TorrentScene.instantiate()
	t.use_physics = false
	t.palette_name = Heroes.ALL[hero].palette
	t.duration = 2.6
	t.width = 0.3
	t.max_length = hiker.figure.hand.global_position.distance_to(_beacon_top)
	world.add_child(t)
	t.shake_requested.connect(func(s: float, _d: float) -> void: _shake = maxf(_shake, s * 0.6))
	t.channel(hiker.figure.hand, _beacon_top)
	sfx.play("beam")
	var crystal: MeshInstance3D = _beacon.get_node("Crystal")
	crystal.material_override.set_shader_parameter("albedo", Color(0.8, 0.55, 1.0))
	var tw := world.create_tween()
	tw.tween_method(func(v: float) -> void: crystal.material_override.set_shader_parameter("glow", v), 0.2, 3.0, 3.3)
	await tw.finished
	sfx.play("boom")
	_shake = 1.0
	var burst := ArcaneBurst.new()
	world.add_child(burst)
	burst.global_position = _beacon_top
	burst.play(FX.palette("torrent"), 3.5, Vector3.UP, {"rune": false, "sparks": 80, "motes": 30, "ring": 4.0})
	# a pillar of light, and the evening turns violet around it
	var pm := FX.glow_material(Color(0.9, 0.75, 1.0), Color(0.6, 0.3, 1.0), 1.3, 1.0)
	var pillar := FX.mesh_node(Kit.cyl(0.55, 0.55, 120.0, 8), pm)
	world.add_child(pillar)
	pillar.global_position = _beacon_top + Vector3(0, 60, 0)
	pillar.scale = Vector3(0.05, 1, 0.05)
	var sky := world.create_tween().set_parallel(true)
	sky.tween_property(pillar, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var sm: ProceduralSkyMaterial = _env.sky.sky_material
	sky.tween_property(sm, "sky_top_color", Color(0.13, 0.12, 0.38), 3.0)
	sky.tween_property(sm, "sky_horizon_color", Color(1.0, 0.55, 0.5), 3.0)
	for part in ["ground_horizon_color", "ground_bottom_color"]:
		sky.tween_property(sm, part, Color(0.65, 0.45, 0.6), 3.0)
	sky.tween_property(_env, "fog_light_color", Color(0.65, 0.45, 0.6), 3.0)
	sky.tween_property(_sun, "light_color", Color(1.0, 0.66, 0.5), 3.0)
	await get_tree().create_timer(2.5, false).timeout
	mode = "end"


# ---------- every frame ----------

func to_screen(p: Vector3) -> Vector2:
	return _cam.unproject_position(p) * float(_frame.stretch_shrink)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	delta = minf(delta, 0.05)
	clock += delta
	banner_time = maxf(banner_time - delta, 0.0)
	_cast_time = maxf(_cast_time - delta, 0.0)
	_hold_time = maxf(_hold_time - delta, 0.0)
	for row in cooldowns:
		for i in 4:
			row[i] = maxf(row[i] - delta, 0.0)
	_shake = maxf(_shake - delta * 1.6, 0.0)
	if mode == "play":
		play_time += delta

	# movement is relative to the camera
	var key := Vector2.ZERO
	if mode in ["play", "end"] and talking.is_empty() and not _bot:
		key.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		key.y = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		if stick.length() > 0.12:
			key = Vector2(stick.x, -stick.y)
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var want := (fwd * key.y + Vector3(-fwd.z, 0, fwd.x) * key.x).limit_length(1.0)
	if _hold_time > 0.0:
		want *= 0.3
	var glide := Input.is_physical_key_pressed(KEY_SPACE) or _jump_finger != -1
	if _bot:
		var plan := _bot_think(delta)
		want = plan[0]
		_jump_queued = plan[1]
		glide = plan[2]
	if mode != "title":
		hiker.step(delta, want, _jump_queued, glide)
	_jump_queued = false
	hiker.animate(delta, _cast_time > 0.15 or mode == "finale")

	_turn += delta * 1.8 * (float(Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_RIGHT)))
	_move_camera(1.0 - exp(-4.0 * delta))
	_animate_world(delta)

	if not talking.is_empty():
		var before := int(talking.typed)
		talking.typed += delta * 45.0
		if int(talking.typed) / 4 != before / 4 and talking.typed < talking.lines[talking.at].length():
			sfx.play("talk")
	prompt = ""
	near_person = false
	if mode == "play" and hiker.position.distance_to(_beacon.position) < 7.0 and lit_count() == braziers.size():
		prompt = "Use your ultimate"
		prompt_at = _beacon_top + Vector3(0, 2.0, 0)
	for b in braziers:
		if not b.lit and hiker.position.distance_to(b.pos) < 11.0:
			prompt = "Light it with an ability"
			prompt_at = b.pos + Vector3(0, 4.2, 0)
	for who in _people:
		if who.node.visible and who.node.position.distance_to(hiker.position) < 3.0:
			near_person = true
			prompt = ("Talk to " if touch else "E  talk to ") + who.name
			prompt_at = who.node.position + Vector3(0, 2.6, 0)


# The camera always stands on the seaward side looking in at the mountain, so the way up is in front of you.
func _move_camera(k: float) -> void:
	var out := Vector2(hiker.position.x - Island.PEAK.x, hiker.position.z - Island.PEAK.z)
	if out.length() > 5.0 and mode != "finale":
		_inward = atan2(out.x, out.y)
	_yaw = lerp_angle(_yaw, _inward + _turn, minf(k * 0.5, 1.0))
	_glide_view = lerpf(_glide_view, 1.0 if hiker.gliding else 0.0, k * 0.4)
	var goal_at: Vector3 = hiker.position + hiker.velocity * 0.45 * _glide_view   # look a little ahead in the air
	_focus.x = lerpf(_focus.x, goal_at.x, minf(k * 1.6, 1.0))
	_focus.z = lerpf(_focus.z, goal_at.z, minf(k * 1.6, 1.0))
	_focus.y = lerpf(_focus.y, hiker.position.y, k)
	var far := 15.0 + 11.0 * _glide_view
	var pitch := 0.36 + 0.12 * _glide_view
	if mode == "title":
		far = 78.0
		pitch = 0.2
	elif mode in ["finale", "end"]:
		far = 19.0
		pitch = 0.12
	var back := Vector3(sin(_yaw) * cos(pitch), sin(pitch), cos(_yaw) * cos(pitch))
	var at := _focus + Vector3(0, 17.0 if mode == "title" else 2.2, 0)
	var p := at + back * far
	p.y = maxf(p.y, maxf(island.height_at(p.x, p.z), 0.0) + 1.2)
	_cam.position = _cam.position.lerp(p, minf(k * 3.0, 1.0)) if k < 1.0 else p
	_cam.look_at(at)
	_cam.h_offset = _shake * 0.25 * sin(clock * 61.0)
	_cam.v_offset = _shake * 0.25 * sin(clock * 53.0 + 1.0)


func _animate_world(delta: float) -> void:
	for i in _clouds.size():
		_clouds[i].position = _clouds[i].position.rotated(Vector3.UP, delta * (0.006 + 0.002 * (i % 3)))
	for b in braziers:
		b.wisp.position.y = 3.3 + 0.18 * sin(clock * 2.0 + b.pos.x)
		b.wisp.rotation.y = clock
		if b.lit:
			b.flame.get_child(0).scale = Vector3(1, 1.0 + 0.18 * sin(clock * 11.0 + b.pos.x), 1)
			b.flame.get_child(1).scale = Vector3(1, 1.0 + 0.22 * sin(clock * 15.0 + b.pos.z), 1)
	for i in range(petals.size() - 1, -1, -1):
		var p: Node3D = petals[i]
		p.rotation = Vector3(0.4, clock * 2.0 + i, 0)
		if p.position.distance_to(hiker.position + Vector3(0, 1.0, 0)) < 1.7:
			petals.remove_at(i)
			petals_found += 1
			sfx.play("petal")
			var burst := ArcaneBurst.new()
			world.add_child(burst)
			burst.global_position = p.position
			burst.play(FX.palette("seeker"), 0.5, Vector3.UP, {"rune": false, "sparks": 12, "motes": 6, "light": 0.3})
			p.queue_free()
	for who in _people:
		var f: Node3D = who.node
		f.scale.y = 1.0 + 0.015 * sin(clock * 2.2 + f.position.x)
		var to: Vector3 = hiker.position - f.position
		if to.length() < 7.0:
			f.rotation.y = lerp_angle(f.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * delta))
		f.arms[1].rotation.x = 2.7 + 0.3 * sin(clock * 9.0) if who.name == "Rokan" and lit_count() == 0 and to.length() > 4.0 else 0.06 * sin(clock * 1.7)
		for i in 3:
			var s := f.get_node_or_null("Stone%d" % i)
			if s:
				s.position.y = 1.7 + 0.35 * (i % 2) + 0.12 * sin(clock * 1.8 + i * 2.0)


# ---------- automatic tests ----------

# Walk straight at the next fire, climbing whatever is in the way.
func _bot_think(delta: float) -> Array:
	_bot_time += delta
	if _bot_still:
		return [Vector3.ZERO, false, false]
	if _gliding_test:
		return [Vector3(0.35, 0, 1), _bot_time < 0.05, true]
	var goal: Vector3 = _beacon.position
	for b in braziers:
		if not b.lit:
			goal = b.pos
			break
	var to: Vector3 = goal - hiker.position
	var level := absf(to.y) < 3.0
	to.y = 0.0
	if to.length() < (4.5 if lit_count() == braziers.size() else 7.0) and level:
		cast(0)
		return [Vector3.ZERO, false, false]
	# round obstacles, and wait for full sparks at the foot of a cliff
	var dir := to.normalized()
	var ahead: Vector3 = hiker.position + dir * 1.2
	if hiker.state == Hiker.GROUND and island.slope_at(ahead.x, ahead.z).length() > 1.0 and hiker.sparks < hiker.max_sparks:
		return [Vector3.ZERO, false, false]
	for s in island.solids:
		var off := Vector3(s[0] - hiker.position.x, 0, s[1] - hiker.position.z)
		if hiker.position.y < s[3] and off.length() < s[2] + 1.2 and off.dot(dir) > 0.0:
			dir = (dir + Vector3(off.z, 0, -off.x).normalized() * 1.5 * (1.0 if fmod(_bot_time, 8.0) < 4.0 else -1.0)).normalized()
	return [dir, false, true]


# Put stationary shades in front of the hero.
func _dummies(count: int, away := 4.6) -> void:
	for i in shades.size():
		var s: Node3D = shades[i]
		s.still = true
		s.hp = s.max_hp()
		s.alive = i < count
		s.visible = i < count
		if i < count:
			var a := (i - (count - 1) * 0.5) * 0.5
			s.position = island.on_ground(hiker.position.x + sin(a) * away, hiker.position.z - cos(a) * away) + Vector3(0, 1, 0)
			s.home = s.position
			s._push = Vector3.ZERO


func _test_ground() -> void:
	_bot = true
	_gliding_test = true
	_bot_still = true
	mode = "play"
	hiker.position = island.on_ground(0, 49)
	hiker.state = Hiker.GROUND
	hiker._facing = 0.0
	hiker.velocity = Vector3.ZERO


func _show_hero(index: int) -> void:
	_wear(index)
	for slot in 4:
		_test_ground()
		_dummies(3)
		await get_tree().create_timer(0.4).timeout
		cast(slot)
		await get_tree().create_timer([1.1, 1.8, 2.6, 3.6][slot]).timeout


# Does every ability reach a shade in front of the hero, and light a brazier it is used beside?
func _ability_test() -> void:
	var bad := 0
	for h in Heroes.ALL.size():
		_wear(h)
		for slot in 4:
			_test_ground()
			_dummies(1, 2.2 if Heroes.ALL[h].powers[slot][0] in ["Stone Guard", "Sanctuary", "Thorn Vault"] else 4.6)   # those only reach what is close
			shades[0].hp = 100.0
			_hold_time = 0.0
			await get_tree().create_timer(0.1).timeout
			_dummies(1, 2.2 if Heroes.ALL[h].powers[slot][0] in ["Stone Guard", "Sanctuary", "Thorn Vault"] else 4.6)   # those only reach what is close
			shades[0].hp = 100.0
			hiker.face(Vector3(0, 0, -1))
			cast(slot)
			await get_tree().create_timer(4.5).timeout
			var dealt: float = 100.0 - shades[0].hp
			_dummies(0)
			var b: Dictionary = braziers[0]
			b.lit = false
			b.wisp.visible = true
			hiker.position = island.on_ground(b.pos.x, b.pos.z + 3.2)
			hiker.velocity = Vector3.ZERO
			hiker.face(Vector3(0, 0, -1))
			cooldowns[h][slot] = 0.0
			_hold_time = 0.0
			await get_tree().create_timer(0.1).timeout
			cast(slot)
			await get_tree().create_timer(4.5).timeout
			bad += int(dealt <= 0.0 or not b.lit)
			print("%s %-9s %-18s damage %4.1f   lights brazier: %s" % ["ok  " if dealt > 0.0 and b.lit else "FAIL", Heroes.ALL[h].name, Heroes.ALL[h].powers[slot][0], dealt, b.lit])
	print("abilities failing: %d" % bad)
	get_tree().quit()


# From many places round the foot of each cliff, can you get up with this many sparks?
func _gate_test() -> void:
	mode = "play"
	island.solids.clear()
	hiker.sfx = null
	for i in Island.TIERS.size():
		var t: Dictionary = Island.TIERS[i]
		var row := "cliff %d (top %.0f m):" % [i + 1, t.h]
		for power in [i, i + 1]:
			var made := 0
			var tried := 0
			for k in 24:
				var a := TAU * k / 24.0
				var foot := Vector3.ZERO
				var c := Vector2(0, t.z)
				var below: float = 2.0 if i == 0 else float(Island.TIERS[i - 1].h)
				for r in range(int(t.r * 6.0), int(t.r * 14.0 + 40.0)):   # walk out from the top to the foot
					var q := c + Vector2.from_angle(a) * r * 0.1
					if island.height_at(q.x, q.y) < below + 1.0 and island.slope_at(q.x, q.y).length() < 0.8:
						foot = island.on_ground(q.x, q.y)
						break
				if foot == Vector3.ZERO or foot.y < below - 1.2:
					continue
				tried += 1
				hiker.position = foot
				hiker.velocity = Vector3.ZERO
				hiker.state = Hiker.GROUND
				hiker.max_sparks = maxi(power, 0)
				hiker.sparks = hiker.max_sparks
				var inward := Vector3(-cos(a), 0, -sin(a))
				for n in 900:
					hiker.step(1.0 / 60.0, inward, n == 0, false)
					if hiker.state == Hiker.GROUND and hiker.position.y > float(t.h) - 1.6:
						made += 1
						break
			row += "   %d sparks -> %d/%d get up" % [power, made, tried]
		print(row)
	get_tree().quit()

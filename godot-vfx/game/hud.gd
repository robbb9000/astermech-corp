extends Control
## Everything drawn over the picture, at full resolution so text stays readable. Also knows where the buttons are:
## button_at() turns a tap or click into a button name for game.press().

const Heroes := preload("res://game/heroes.gd")

const INK := Color(0.1, 0.07, 0.14)
const PAPER := Color(0.98, 0.95, 0.88)
const SPARK := Color(0.75, 0.45, 1.0)
const GOLD := Color(1.0, 0.75, 0.35)
const KEYS := ["F", "Q", "C", "R"]
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

var game: Node

var _w := 0.0                 # canvas size in layout units
var _h := 0.0


func _process(_delta: float) -> void:
	queue_redraw()


## Pixels per layout unit. Phones get bigger buttons and text.
func unit() -> float:
	if game.touch:
		return minf(size.x, size.y) / 480.0
	return minf(size.y / 720.0, size.x / 760.0)


## Every button on screen now: name -> [centre, radius], or a Rect2, in layout units.
func buttons() -> Dictionary:
	var w := size.x / unit()
	var h := size.y / unit()
	var b := {}
	if get_tree().paused:
		var names := ["resume", "restart", "sound"]
		for i in 3:
			b[names[i]] = Rect2(w * 0.5 - 130, h * 0.5 - 60 + i * 66, 260, 54)
		return b
	if game.mode == "title":
		b["swap"] = Rect2(w * 0.5 - 130, _title_top(h) + 224, 260, 48)
		return b
	b["pause"] = [Vector2(w - 38, 38), 24.0]
	if game.mode == "finale" or not game.talking.is_empty():
		return b
	if game.touch:
		var c := Vector2(w - 74, h - 74)
		b["jump"] = [c, 48.0]
		b["0"] = [c + Vector2(-104, 14), 40.0]
		b["1"] = [c + Vector2(-88, -76), 35.0]
		b["2"] = [c + Vector2(-4, -104), 35.0]
		b["3"] = [c + Vector2(-88, -164), 40.0]
		b["swap"] = [Vector2(w - 98, 38), 24.0]
		if game.near_person:
			b["talk"] = [c + Vector2(-190, -8), 34.0]
	else:
		for i in 4:
			b[str(i)] = [Vector2(w * 0.5 + (i - 1.5) * 78 + (10 if i == 3 else 0), h - 58), 34.0 if i == 3 else 29.0]
		b["swap"] = [Vector2(w * 0.5 - 200, h - 58), 25.0]
	if game.mode == "end":
		b["restart"] = Rect2(w * 0.5 - 110, 196, 220, 46)
	return b


func button_at(pixel: Vector2) -> String:
	var at := pixel / unit()
	var b := buttons()
	for id in b:
		if b[id] is Rect2:
			if b[id].has_point(at):
				return id
		elif at.distance_to(b[id][0]) < b[id][1] + 5.0:
			return id
	return ""


func _title_top(h: float) -> float:
	return maxf(h * 0.5 - (150.0 if game.touch else 205.0), 20.0)


# ---------- pieces ----------

func _text(at: Vector2, text: String, font_size: int, color := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := get_theme_default_font()
	if width > 0.0:   # shrink to fit instead of being cut off
		var wide := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if wide > width:
			font_size = maxi(int(font_size * width / wide), 8)
	draw_string_outline(f, at, text, align, width, font_size, maxi(font_size / 4, 5), Color(INK, 0.9 * color.a))
	draw_string(f, at, text, align, width, font_size, color)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	if r < 0.5:
		return
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 1.25), at + Vector2(r, 0), at + Vector2(0, r * 1.25), at + Vector2(-r, 0)]), color)


func _panel(rect: Rect2, color := Color(0.1, 0.07, 0.14, 0.86), border := Color(GOLD, 0.7)) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(14)
	s.border_color = border
	s.set_border_width_all(2)
	draw_style_box(s, rect)


func _wide_button(rect: Rect2, text: String) -> void:
	_panel(rect, Color(0.24, 0.17, 0.32, 0.95), GOLD)
	_text(Vector2(rect.position.x + 10, rect.get_center().y + 7), text, 21, PAPER, CENTER, rect.size.x - 20)


func _disc(at: Vector2, r: float, border: Color, fill := Color(0.1, 0.07, 0.14, 0.72)) -> void:
	draw_circle(at, r, fill, true, -1.0, true)
	draw_arc(at, r, 0, TAU, 40, border, 3.0, true)


# How much of the cooldown is left, as a dark slice that closes clockwise.
func _slice(at: Vector2, r: float, part: float) -> void:
	if part < 0.01:
		return
	var pts := PackedVector2Array([at])
	var steps := maxi(int(part * 32), 2)
	for i in steps + 1:
		pts.append(at + Vector2.UP.rotated(-TAU * part * (1.0 - float(i) / steps)) * r)
	draw_colored_polygon(pts, Color(0.04, 0.02, 0.07, 0.74))


# Little drawings for the ability buttons, inside a circle of radius r.
func _icon(kind: String, at: Vector2, r: float, c: Color) -> void:
	var hot := c.lerp(Color.WHITE, 0.65)
	var t := r * 0.13
	match kind:
		"bolt":
			draw_line(at + Vector2(-0.55, 0.5) * r, at + Vector2(0.15, -0.12) * r, c, t * 1.6, true)
			_diamond(at + Vector2(0.26, -0.24) * r, r * 0.32, hot)
		"three":
			for d in [Vector2(-0.4, -0.12), Vector2(0.02, -0.42), Vector2(0.42, -0.02)]:
				draw_line(at + (d + Vector2(-0.16, 0.5)) * r, at + d * r, c, t, true)
				_diamond(at + d * r, r * 0.17, hot)
		"orb":
			draw_circle(at, r * 0.42, c, true, -1.0, true)
			draw_circle(at + Vector2(-0.12, -0.14) * r, r * 0.16, hot, true, -1.0, true)
		"beam":
			draw_line(at + Vector2(-0.6, 0.45) * r, at + Vector2(0.6, -0.45) * r, c, r * 0.42, true)
			draw_line(at + Vector2(-0.6, 0.45) * r, at + Vector2(0.6, -0.45) * r, hot, r * 0.16, true)
		"arc":
			draw_arc(at + Vector2(0, 0.3) * r, r * 0.68, PI * 1.08, PI * 1.92, 20, c, t * 2.4, true)
			draw_arc(at + Vector2(0, 0.3) * r, r * 0.76, PI * 1.2, PI * 1.8, 20, hot, t, true)
		"dash":
			for i in 3:
				var x := (i - 1) * 0.34 - 0.12
				draw_polyline(PackedVector2Array([at + Vector2(x, -0.4) * r, at + Vector2(x + 0.32, 0) * r, at + Vector2(x, 0.4) * r]), hot if i == 2 else c, t * 1.4, true)
		"burst":
			for i in 8:
				var d := Vector2.UP.rotated(TAU * i / 8.0)
				draw_line(at + d * r * 0.26, at + d * r * (0.68 if i % 2 == 0 else 0.5), c, t * 1.4, true)
			draw_circle(at, r * 0.2, hot, true, -1.0, true)
		"swirl":
			for k in 3:
				var pts := PackedVector2Array()
				for i in 12:
					pts.append(at + Vector2.UP.rotated(TAU * k / 3.0 + i * 0.17) * r * (0.12 + i * 0.05))
				draw_polyline(pts, hot if k == 0 else c, t * 1.3, true)
		"wave":
			for k in 2:
				var pts := PackedVector2Array()
				for i in 17:
					var x := (i / 16.0 - 0.5) * 1.3
					pts.append(at + Vector2(x, sin(x * 7.0) * 0.17 + (k - 0.5) * 0.42) * r)
				draw_polyline(pts, hot if k == 0 else c, t * 1.6, true)
		"ring":
			draw_arc(at, r * 0.52, 0, TAU, 28, c, t * 1.3, true)
			for i in 6:
				_diamond(at + Vector2.UP.rotated(TAU * i / 6.0) * r * 0.52, r * 0.13, hot)
		"spikes":
			for i in 3:
				var x := (i - 1) * 0.4
				var tall := 1.0 if i == 1 else 0.68
				draw_colored_polygon(PackedVector2Array([at + Vector2(x - 0.2, 0.46) * r, at + Vector2(x, 0.46 - tall) * r, at + Vector2(x + 0.2, 0.46) * r]), hot if i == 1 else c)
		"rain":
			for i in 4:
				var a := at + Vector2(-0.42 + i * 0.3, -0.5 + 0.22 * (i % 2)) * r
				draw_line(a, a + Vector2(-0.12, 0.52) * r, c, t, true)
				_diamond(a + Vector2(-0.13, 0.6) * r, r * 0.11, hot)
		"hammer":
			draw_line(at + Vector2(0, -0.2) * r, at + Vector2(0, 0.62) * r, c, t * 1.6, true)
			draw_rect(Rect2(at + Vector2(-0.5, -0.56) * r, Vector2(1.0, 0.48) * r), hot)


func _ability(slot: int, spot: Array) -> void:
	var hero: Dictionary = Heroes.ALL[game.hero]
	var power: Array = hero.powers[slot]
	var at: Vector2 = spot[0]
	var r: float = spot[1]
	var left: float = game.cooldowns[game.hero][slot]
	var ready := left <= 0.0
	if slot == 3 and ready:   # the ultimate glows when it can be used
		draw_circle(at, r + 6.0 + 2.0 * sin(game.clock * 5.0), Color(hero.color, 0.3), true, -1.0, true)
	_disc(at, r, GOLD if slot == 3 else (hero.color if ready else Color(hero.color, 0.4)))
	_icon(power[1], at, r, hero.color)
	_slice(at, r - 1.0, left / power[2])
	if left > 1.0:
		_text(at + Vector2(-r, 8), str(ceili(left)), 22, PAPER, CENTER, r * 2)
	if not game.touch:
		_text(at + Vector2(-r, r + 17), KEYS[slot], 15, GOLD, CENTER, r * 2)


# ---------- the whole picture ----------

func _draw() -> void:
	var k := unit()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	_w = size.x / k
	_h = size.y / k
	if game.mode == "title":
		_draw_title()
		return
	_draw_play(k)
	if not game.talking.is_empty():
		_draw_talk()
	if game.banner_time > 0.0 and game.talking.is_empty() and not get_tree().paused:
		var a := clampf(game.banner_time, 0.0, 1.0)
		var y := maxf(_h * 0.2, 120.0)
		_text(Vector2(16, y), game.banner, 38, Color(GOLD, a), CENTER, _w - 32)
		_text(Vector2(16, y + 34), game.banner_sub, 21, Color(PAPER, a), CENTER, _w - 32)
	if game.mode == "end":
		var pw := minf(560.0, _w - 24.0)
		var x := (_w - pw) * 0.5
		_panel(Rect2(x, 84, pw, 172))
		_text(Vector2(x + 14, 128), "The beacon burns again", 34, GOLD, CENTER, pw - 28)
		_text(Vector2(x + 14, 164), "Time %d:%02d     Petals %d / %d" % [int(game.finish_time) / 60, int(game.finish_time) % 60, game.petals_found, game.petals_total], 21, PAPER, CENTER, pw - 28)
		if not get_tree().paused:
			_wide_button(buttons()["restart"], "Start again")
	if get_tree().paused:
		draw_rect(Rect2(0, 0, _w, _h), Color(INK, 0.66))
		_text(Vector2(0, _h * 0.5 - 92), "Paused", 48, GOLD, CENTER, _w)
		var b := buttons()
		_wide_button(b.resume, "Resume")
		_wide_button(b.restart, "Start again")
		_wide_button(b.sound, "Sound: off" if game.sfx.muted else "Sound: on")
		if not game.touch:
			_text(Vector2(16, _h * 0.5 + 170), "Esc  resume     P  pixel size" + ("" if OS.has_feature("web") else "     F11  full screen     Q  quit"), 18, PAPER, CENTER, _w - 32)


func _draw_title() -> void:
	var top := _title_top(_h)
	var hero: Dictionary = Heroes.ALL[game.hero]
	_text(Vector2(12, top + 62), "EMBERCLIMB", 72, GOLD, CENTER, _w - 24)
	_text(Vector2(12, top + 98), "The mountain fires have gone out. Take your time.", 22, PAPER, CENTER, _w - 24)
	# the chosen hero and what they can do
	var pw := minf(480.0, _w - 24.0)
	var x := (_w - pw) * 0.5
	_panel(Rect2(x, top + 116, pw, 166))
	_text(Vector2(x + 16, top + 145), hero.name, 25, hero.color, CENTER, pw - 32)
	for i in 4:
		var cx := x + pw * (i + 0.5) / 4.0
		_disc(Vector2(cx, top + 177), 21, GOLD if i == 3 else hero.color)
		_icon(hero.powers[i][1], Vector2(cx, top + 177), 21, hero.color)
		_text(Vector2(cx - pw / 8.0 + 3, top + 215), hero.powers[i][0], 14, PAPER, CENTER, pw / 4.0 - 6)
	_wide_button(buttons()["swap"], "Change hero" if game.touch else "Change hero  (Tab)")
	if game.touch:
		_text(Vector2(12, top + 312), "Left thumb moves. Drag on the right to look.", 17, PAPER, CENTER, _w - 24)
	else:
		_panel(Rect2(x, top + 294, pw, 116))
		var rows := [["W A S D", "walk, and push into a cliff to climb"], ["Space", "jump, hop in mid-air, hold to glide"],
			["F  Q  C  R", "abilities (or 1 to 4, or click)"], ["E", "talk"]]
		for i in rows.size():
			_text(Vector2(x + 18, top + 320 + i * 25), rows[i][0], 17, GOLD)
			_text(Vector2(x + 138, top + 320 + i * 25), rows[i][1], 17, PAPER, HORIZONTAL_ALIGNMENT_LEFT, pw - 150)
	if fmod(game.clock, 1.2) < 0.85:
		_text(Vector2(0, top + (346 if game.touch else 452)), "Tap to start" if game.touch else "Press Space to start", 25, PAPER, CENTER, _w)


func _draw_play(k: float) -> void:
	var hiker: Node3D = game.hiker
	# sparks: always in the corner, and over the hero's head while in use
	var corner := Vector2(40, 100) if game.touch else Vector2(44, _h - 44)
	for i in hiker.max_sparks:
		var at := corner + Vector2(i * (30 if game.touch else 38), 0)
		var r := 10.0 if game.touch else 13.0
		_diamond(at, r + 4, INK)
		_diamond(at, r, Color(0.28, 0.22, 0.36))
		_diamond(at, r * sqrt(clampf(hiker.sparks - i, 0.0, 1.0)), SPARK)
	if hiker.sparks < hiker.max_sparks - 0.02:
		var head: Vector2 = game.to_screen(hiker.position + Vector3(0, 2.7, 0)) / k
		for i in hiker.max_sparks:
			var at := head + Vector2((i - (hiker.max_sparks - 1) * 0.5) * 18, 0)
			_diamond(at, 8, INK)
			_diamond(at, 6 * sqrt(clampf(hiker.sparks - i, 0.0, 1.0)), SPARK)
	_text(Vector2(24, 42), "Fires  %d / %d" % [game.lit_count(), game.braziers.size()], 23, GOLD)
	_text(Vector2(24, 70), "Petals  %d / %d" % [game.petals_found, game.petals_total], 19, Color(1.0, 0.75, 0.85))
	_text(Vector2(_w - 226, 88), "%d m" % maxi(int(hiker.position.y), 0), 20, PAPER, RIGHT, 200)

	if game.prompt != "" and game.talking.is_empty():
		var at: Vector2 = game.to_screen(game.prompt_at) / k
		at.x = clampf(at.x, 150.0, _w - 150.0)
		_text(at - Vector2(140, 0), game.prompt, 20, PAPER, CENTER, 280)

	var b := buttons()
	if get_tree().paused:
		return
	for id in b:
		if b[id] is Rect2:
			continue
		var at: Vector2 = b[id][0]
		var r: float = b[id][1]
		match id:
			"pause":
				_disc(at, r, Color(PAPER, 0.6))
				for x in [-5.0, 5.0]:
					draw_line(at + Vector2(x, -8), at + Vector2(x, 8), PAPER, 4.0)
			"swap":
				var next: Dictionary = Heroes.ALL[(game.hero + 1) % Heroes.ALL.size()]
				_disc(at, r, next.color)
				draw_circle(at + Vector2(0, -r * 0.28), r * 0.27, next.look.skin, true, -1.0, true)
				draw_arc(at + Vector2(0, -r * 0.28), r * 0.27, PI, TAU, 14, next.look.hair, r * 0.16, true)
				draw_colored_polygon(PackedVector2Array([at + Vector2(-0.24, 0.06) * r, at + Vector2(0.24, 0.06) * r, at + Vector2(0.5, 0.66) * r, at + Vector2(-0.5, 0.66) * r]), next.look.coat.lightened(0.15))
				if not game.touch:
					_text(at + Vector2(-r - 12, r + 20), "Tab", 15, GOLD, CENTER, r * 2 + 24)
			"jump":
				_disc(at, r, Color(PAPER, 0.85))
				draw_polyline(PackedVector2Array([at + Vector2(-17, 4), at + Vector2(0, -14), at + Vector2(17, 4)]), PAPER, 6.0, true)
				_text(at + Vector2(-r, 28), "Jump", 14, PAPER, CENTER, r * 2)
			"talk":
				_disc(at, r, GOLD)
				_text(at + Vector2(-r, 7), "Talk", 18, GOLD, CENTER, r * 2)
			_:
				_ability(int(id), b[id])
	if not game.touch and game.mode != "finale" and game.talking.is_empty():
		_text(Vector2(_w * 0.5 - 60 - 170, _h - 104), Heroes.ALL[game.hero].name, 17, Heroes.ALL[game.hero].color)
	if game.touch and game.mode != "finale" and game.talking.is_empty():
		# the joystick: a faint resting place until a thumb lands
		var held: bool = game._stick_finger != -1
		var base: Vector2 = game.stick_at / k if held else Vector2(92, _h - 92)
		_disc(base, 58, Color(PAPER, 0.5 if held else 0.25), Color(INK, 0.35 if held else 0.2))
		draw_circle(base + game.stick * 40.0, 25, Color(PAPER, 0.75 if held else 0.3), true, -1.0, true)


func _draw_talk() -> void:
	var pw := minf(680.0, _w - 24.0)
	var x := (_w - pw) * 0.5
	var y := _h - 158.0
	_panel(Rect2(x, y, pw, 140))
	_text(Vector2(x + 20, y + 32), game.talking.name, 22, GOLD)
	var shown: String = game.talking.lines[game.talking.at].left(int(game.talking.typed))
	draw_multiline_string(get_theme_default_font(), Vector2(x + 20, y + 60), shown, HORIZONTAL_ALIGNMENT_LEFT, pw - 40, 19, 3, PAPER)
	_text(Vector2(x + pw - 140, y + 32), "Tap  next" if game.touch else "E  next", 15, Color(PAPER, 0.7), RIGHT, 120)

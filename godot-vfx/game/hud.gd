extends Control
## Everything drawn over the picture, at full resolution so text stays readable.

const INK := Color(0.1, 0.07, 0.14)
const PAPER := Color(0.98, 0.95, 0.88)
const SPARK := Color(0.75, 0.45, 1.0)
const GOLD := Color(1.0, 0.75, 0.35)

var game: Node


func _process(_delta: float) -> void:
	queue_redraw()


func _text(at: Vector2, text: String, size: int, color := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := get_theme_default_font()
	draw_string_outline(f, at, text, align, width, size, maxi(size / 4, 5), Color(INK, 0.9 * color.a))
	draw_string(f, at, text, align, width, size, color)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	if r < 0.5:
		return
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 1.25), at + Vector2(r, 0), at + Vector2(0, r * 1.25), at + Vector2(-r, 0)]), color)


func _panel(rect: Rect2, color := Color(0.1, 0.07, 0.14, 0.86)) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(14)
	s.border_color = Color(GOLD, 0.7)
	s.set_border_width_all(2)
	draw_style_box(s, rect)


func _draw() -> void:
	# lay everything out on a 720-high canvas, whatever the window size
	var k := size.y / 720.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var w := size.x / k
	var mid := w * 0.5

	if game.mode == "title":
		_text(Vector2(0, 175), "EMBERCLIMB", 84, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(Vector2(0, 218), "The mountain fires have gone out. Take your time.", 24, PAPER, HORIZONTAL_ALIGNMENT_CENTER, w)
		_panel(Rect2(mid - 300, 440, 600, 196))
		var rows := [["W A S D", "walk, climb (push into a cliff)"], ["Space", "jump, and again to hop in mid-air"], ["Hold Space", "glide"],
			["F or click", "cast an Arcane Bolt"], ["E", "talk"], ["Right-drag or arrows", "turn the camera"]]
		for i in rows.size():
			_text(Vector2(mid - 275, 474 + i * 28), rows[i][0], 19, GOLD)
			_text(Vector2(mid - 60, 474 + i * 28), rows[i][1], 19)
		if fmod(game.clock, 1.2) < 0.85:
			_text(Vector2(0, 682), "Press Space to start", 26, PAPER, HORIZONTAL_ALIGNMENT_CENTER, w)
		return

	# sparks: one diamond each, over the mage's head while in use, always at the bottom left
	var hiker: Node3D = game.hiker
	for i in hiker.max_sparks:
		var at := Vector2(44 + i * 38, 676)
		_diamond(at, 17, INK)
		_diamond(at, 13, Color(0.28, 0.22, 0.36))
		var fill := clampf(hiker.sparks - i, 0.0, 1.0)
		if fill > 0.0:
			_diamond(at, 13 * sqrt(fill), SPARK)
	if hiker.sparks < hiker.max_sparks - 0.02:
		var head: Vector2 = game.to_screen(hiker.position + Vector3(0, 2.7, 0)) / k
		for i in hiker.max_sparks:
			var at := head + Vector2((i - (hiker.max_sparks - 1) * 0.5) * 18, 0)
			_diamond(at, 8, INK)
			_diamond(at, 6 * sqrt(clampf(hiker.sparks - i, 0.0, 1.0)), SPARK)
	_text(Vector2(28, 44), "Fires  %d / %d" % [game.lit_count(), game.braziers.size()], 24, GOLD)
	_text(Vector2(28, 74), "Petals  %d / %d" % [game.petals_found, game.petals_total], 20, Color(1.0, 0.75, 0.85))
	_text(Vector2(w - 228, 44), "%d m" % maxi(int(hiker.position.y), 0), 24, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	_text(Vector2(w - 428, 704), "P pixels    M sound    Esc pause", 15, Color(PAPER, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 400)

	if game.prompt != "" and game.talking.is_empty():
		var at: Vector2 = game.to_screen(game.prompt_at) / k
		_text(at - Vector2(200, 0), game.prompt, 21, PAPER, HORIZONTAL_ALIGNMENT_CENTER, 400)

	if not game.talking.is_empty():
		_panel(Rect2(mid - 340, 530, 680, 118))
		_text(Vector2(mid - 312, 564), game.talking.name, 22, GOLD)
		var shown: String = game.talking.lines[game.talking.at].left(int(game.talking.typed))
		draw_multiline_string(get_theme_default_font(), Vector2(mid - 312, 594), shown, HORIZONTAL_ALIGNMENT_LEFT, 624, 20, 2, PAPER)
		_text(Vector2(mid + 200, 640), "E  next", 15, Color(PAPER, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, 120)

	if game.banner_time > 0.0:
		var a := clampf(game.banner_time, 0.0, 1.0)
		_text(Vector2(0, 170), game.banner, 40, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(Vector2(0, 206), game.banner_sub, 22, Color(PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, w)

	if game.mode == "end":
		_panel(Rect2(mid - 300, 80, 600, 176))
		_text(Vector2(mid - 300, 136), "The beacon burns again", 40, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600)
		_text(Vector2(mid - 300, 178), "Time %d:%02d     Petals %d / %d" % [int(game.finish_time) / 60, int(game.finish_time) % 60, game.petals_found, game.petals_total], 23, PAPER, HORIZONTAL_ALIGNMENT_CENTER, 600)
		_text(Vector2(mid - 300, 224), "Keep exploring, or press Enter to start again", 19, Color(PAPER, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 600)
	if get_tree().paused:
		draw_rect(Rect2(0, 0, w, 720), Color(INK, 0.6))
		_text(Vector2(0, 340), "Paused", 56, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
		_text(Vector2(0, 390), "Esc  resume        Enter  start again" + ("" if OS.has_feature("web") else "        F11  full screen        Q  quit"), 21, PAPER, HORIZONTAL_ALIGNMENT_CENTER, w)

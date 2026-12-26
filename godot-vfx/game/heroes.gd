extends RefCounted
## The heroes: how they look, what they say when you meet them, and their four abilities.
## An ability is [name, icon, cooldown in seconds]; the last one is the ultimate. What it does is the function named
## in powers.gd by hero and slot, e.g. "rokan_0".

const ALL := [
	{"id": "mage", "name": "Mage", "palette": "torrent", "color": Color(0.66, 0.36, 1.0),
		"look": {"coat": Color(0.2, 0.13, 0.3), "trim": Color(0.9, 0.62, 0.26), "skin": Color(0.62, 0.4, 0.27), "hair": Color(0.9, 0.87, 0.97), "cloth": Color(0.75, 0.1, 0.14), "long_hair": true, "ears": true, "holds": "staff", "glow": Color(0.55, 0.3, 0.95)},
		"powers": [["Arcane Bolt", "bolt", 0.45], ["Seekers", "three", 4.0], ["Arcane Orb", "orb", 7.0], ["Arcane Torrent", "beam", 20.0]]},
	{"id": "rokan", "name": "Rokan", "palette": "fire", "color": Color(1.0, 0.42, 0.1), "at": Vector2(9, 48),
		"look": {"coat": Color(0.24, 0.2, 0.24), "trim": Color(0.83, 0.55, 0.25), "skin": Color(0.72, 0.46, 0.3), "hair": Color(0.12, 0.09, 0.11), "cloth": Color(0.6, 0.12, 0.1), "bare": true, "bulk": 1.15, "glow": Color(1.0, 0.4, 0.1)},
		"powers": [["Fire Punch", "bolt", 0.5], ["Flame Whip", "arc", 3.5], ["Ember Dash", "dash", 5.0], ["Inferno", "burst", 20.0]],
		"lines": ["You came! The fires on the mountain went cold last night.", "There's a brazier just over there. Go close and use your first ability.", "Every fire you wake lends you a spark. More sparks, taller cliffs.", "Mind the ash shades. They can't hurt you, but they'll pinch a spark."]},
	{"id": "izhan", "name": "Izhan", "palette": "water", "color": Color(0.2, 0.65, 1.0), "at": Vector2(-38, 38),
		"look": {"coat": Color(0.12, 0.3, 0.38), "trim": Color(0.75, 0.8, 0.88), "skin": Color(0.82, 0.62, 0.5), "hair": Color(0.18, 0.22, 0.42), "cloth": Color(0.4, 0.55, 0.85), "holds": "blades", "glow": Color(0.15, 0.6, 1.0)},
		"powers": [["Tide Blade", "arc", 0.6], ["Riptide", "dash", 4.0], ["Whirlpool", "swirl", 9.0], ["Tidal Wave", "wave", 20.0]],
		"lines": ["The tide says there's no hurry. I tend to agree with it.", "If you fall in, just swim back. The sea is warm."]},
	{"id": "torren", "name": "Torren", "palette": "earth", "color": Color(0.95, 0.6, 0.2), "at": Vector2(21, 28),
		"look": {"coat": Color(0.8, 0.48, 0.14), "trim": Color(0.2, 0.2, 0.34), "skin": Color(0.66, 0.42, 0.28), "hair": Color.BLACK, "cloth": Color(0.85, 0.78, 0.62), "bare": true, "bald": true, "bulk": 1.3, "glow": Color(0.95, 0.55, 0.15)},
		"powers": [["Boulder", "orb", 0.8], ["Stone Guard", "ring", 9.0], ["Quake Leap", "burst", 5.0], ["Mountain's Wrath", "spikes", 20.0]],
		"lines": ["Good rock, this. Push into a cliff and you'll climb it.", "Out of sparks? You'll slide. Stand on level ground and they come back.", "A jump before you grab on saves a little."]},
	{"id": "seryth", "name": "Seryth", "palette": "nature", "color": Color(0.35, 0.85, 0.35), "at": Vector2(-19, 17),
		"look": {"coat": Color(0.4, 0.1, 0.2), "trim": Color(0.75, 0.68, 0.5), "skin": Color(0.62, 0.5, 0.72), "hair": Color(0.92, 0.9, 0.96), "cloth": Color(0.14, 0.34, 0.24), "long_hair": true, "ears": true, "holds": "bow", "glow": Color(0.25, 0.8, 0.35)},
		"powers": [["Longshot", "bolt", 0.55], ["Fan Volley", "three", 4.0], ["Thorn Vault", "dash", 6.0], ["Rain of Arrows", "rain", 20.0]],
		"lines": ["Look how far you can see from here.", "Leap off and hold jump. The air will carry you.", "Petals drift out past the ledges. You'll only reach those by gliding."]},
	{"id": "brannoc", "name": "Brannoc", "palette": "holy", "color": Color(1.0, 0.8, 0.35), "at": Vector2(4, 13),
		"look": {"coat": Color(0.12, 0.36, 0.38), "trim": Color(0.62, 0.62, 0.68), "skin": Color(0.45, 0.28, 0.2), "hair": Color(0.1, 0.07, 0.07), "cloth": Color(0.88, 0.84, 0.74), "bulk": 1.35, "holds": "hammer", "glow": Color(1.0, 0.72, 0.25)},
		"powers": [["Hammer Throw", "orb", 0.9], ["Shield Rush", "dash", 5.0], ["Sanctuary", "ring", 9.0], ["Judgement", "hammer", 20.0]],
		"lines": ["I climbed up here in full armour. I do not recommend it.", "The beacon's just above. It needs more than a spark.", "All five fires first. Then give it everything you've got."]}]

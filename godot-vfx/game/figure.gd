extends Node3D
## A low-poly person made of boxes, facing -Z. The mage and everyone you meet use it with different colours.

const Kit := preload("res://game/kit.gd")

var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var hair: Node3D
var hand: Node3D


## look keys: coat, trim, skin, hair, cloth (scarf or cape), long_hair (bool), ears (bool), bulk (float), bald (bool),
## holds ("staff", "bow", "hammer" or "blades")
func build(look: Dictionary) -> void:
	var coat := Kit.mat(look.coat)
	var trim := Kit.mat(look.trim, 0.1)
	var skin := Kit.mat(look.skin)
	var hair_mat := Kit.mat(look.hair, 0.05)
	var cloth := Kit.mat(look.cloth)
	var dark := Kit.mat(Color(0.12, 0.09, 0.12))
	var b: float = look.get("bulk", 1.0)
	for x in [-0.15, 0.15]:
		var leg := Kit.pivot(self, Vector3(x * b, 0.72, 0))
		Kit.add(leg, Kit.box(Vector3(0.2, 0.72, 0.24)), dark, Vector3(0, -0.36, 0))
		legs.append(leg)
	Kit.add(self, Kit.box(Vector3(0.52 * b, 0.6, 0.34)), coat, Vector3(0, 1.08, 0))
	Kit.add(self, Kit.box(Vector3(0.56 * b, 0.1, 0.38)), trim, Vector3(0, 0.82, 0))
	Kit.add(self, Kit.box(Vector3(0.1, 0.5, 0.36)), trim, Vector3(0, 1.1, -0.01))
	Kit.add(self, Kit.cyl(0.28 * b, 0.46 * b, 0.5), coat, Vector3(0, 0.56, 0.04))
	for x in [-1.0, 1.0]:
		var arm := Kit.pivot(self, Vector3(0.36 * b * x, 1.32, 0))
		Kit.add(arm, Kit.box(Vector3(0.24, 0.16, 0.36)), trim, Vector3(0.02 * x, 0.02, 0), Vector3(0, 0, -15.0 * x))
		Kit.add(arm, Kit.box(Vector3(0.16, 0.52, 0.19)), skin if look.get("bare", false) else dark, Vector3(0, -0.28, 0))
		arms.append(arm)
	hand = Kit.pivot(arms[1], Vector3(0, -0.58, -0.05))
	Kit.add(self, Kit.box(Vector3(0.38, 0.38, 0.38)), skin, Vector3(0, 1.62, 0))
	for x in [-0.09, 0.09]:
		Kit.add(self, Kit.box(Vector3(0.06, 0.08, 0.03)), dark, Vector3(x, 1.63, -0.2))
	if look.get("ears", false):
		for x in [-1.0, 1.0]:
			Kit.add(self, Kit.cyl(0.0, 0.07, 0.3, 4), skin, Vector3(0.29 * x, 1.68, 0.02), Vector3(0, 0, -65.0 * x))
	hair = Kit.pivot(self, Vector3(0, 1.72, 0.22))
	if not look.get("bald", false):
		Kit.add(self, Kit.box(Vector3(0.46, 0.18, 0.46)), hair_mat, Vector3(0, 1.85, 0.03))
		Kit.add(self, Kit.box(Vector3(0.44, 0.34, 0.14)), hair_mat, Vector3(0, 1.68, 0.2))
		if look.get("long_hair", false):
			Kit.add(hair, Kit.box(Vector3(0.4, 0.8, 0.12)), hair_mat, Vector3(0, -0.4, 0.04))
	Kit.add(hair, Kit.box(Vector3(0.14, 0.75, 0.05)), cloth, Vector3(0.22, -0.55, 0.08), Vector3(0, 0, 10))
	Kit.add(self, Kit.box(Vector3(0.46, 0.14, 0.42)), cloth, Vector3(0, 1.4, 0.0))
	match look.get("holds", ""):
		"staff":
			Kit.add(hand, Kit.cyl(0.035, 0.05, 1.5, 5), Kit.mat(Color(0.34, 0.2, 0.13)), Vector3(0, 0.1, -0.08), Vector3(-12, 0, 0))
			Kit.add(hand, preload("res://vfx/arcane_fx.gd").crystal(Vector3(0.1, 0.1, 0.2)), Kit.mat(Color(0.62, 0.3, 1.0), 0.9), Vector3(0, 0.98, -0.26), Vector3(90, 0, 0))
		"bow":
			for y in [-1.0, 1.0]:
				Kit.add(hand, Kit.box(Vector3(0.07, 0.62, 0.09)), Kit.mat(Color(0.35, 0.17, 0.2)), Vector3(0, 0.27 * y, -0.12), Vector3(-22.0 * y, 0, 0))
		"hammer":
			Kit.add(hand, Kit.cyl(0.04, 0.04, 0.9, 5), dark, Vector3(0, 0.15, -0.05))
			Kit.add(hand, Kit.box(Vector3(0.26, 0.24, 0.42)), trim, Vector3(0, 0.6, -0.05))
			Kit.add(arms[0], Kit.box(Vector3(0.1, 0.8, 0.62)), trim, Vector3(-0.17, -0.35, -0.05))
			Kit.add(arms[0], Kit.box(Vector3(0.11, 0.6, 0.42)), coat, Vector3(-0.19, -0.35, -0.05))
		"blades":
			for arm in arms:
				Kit.add(arm, Kit.box(Vector3(0.03, 0.09, 0.85)), trim, Vector3(0, -0.6, -0.42), Vector3(-14, 0, 0))

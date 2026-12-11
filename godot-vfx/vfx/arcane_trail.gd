class_name ArcaneTrail
extends MeshInstance3D
## A camera-facing ribbon that follows a node. It lives in world space, so it keeps fading out after the thing
## it follows stops. Set follow, width, lifetime and material_override (arcane_fx.gd's trail() does all four).

@export var lifetime := 0.3       ## seconds each point lives
@export var width := 0.3          ## metres at the head
@export var taper := 1.0          ## how quickly it thins towards the tail
@export var min_spacing := 0.05   ## metres between stored points

var follow: Node3D

var _points: Array = []           # [position, birth time, distance travelled], newest first
var _clock := 0.0
var _travel := 0.0
var emitting := true             ## false = hold still and add no new points
var _im := ImmediateMesh.new()
var _stopped := false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1000.0
	process_priority = 100   # after the thing it follows has moved this frame


## Stop adding points; the ribbon fades out over its lifetime and then frees itself.
func stop() -> void:
	if emitting and is_instance_valid(follow):
		_push(follow.global_position)
	emitting = false
	_stopped = true
	follow = null


func _push(p: Vector3) -> void:
	if not _points.is_empty():
		_travel += p.distance_to(_points[0][0])
	_points.push_front([p, _clock, _travel])


func _process(delta: float) -> void:
	_clock += delta
	if emitting and is_instance_valid(follow):
		var p := follow.global_position
		if _points.is_empty() or p.distance_to(_points[0][0]) >= min_spacing:
			_push(p)
	while not _points.is_empty() and _clock - float(_points[-1][1]) > lifetime:
		_points.pop_back()
	if _stopped and _points.is_empty():
		queue_free()
		return
	_rebuild()


func _rebuild() -> void:
	_im.clear_surfaces()
	var n := _points.size()
	if n < 2:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n:
		var p: Vector3 = _points[i][0]
		var ahead: Vector3 = _points[maxi(i - 1, 0)][0]
		var behind: Vector3 = _points[mini(i + 1, n - 1)][0]
		var along := ahead - behind
		if along.length_squared() < 0.000001:
			along = Vector3.FORWARD
		var side := along.cross(eye - p)
		if side.length_squared() < 0.000001:
			side = Vector3.UP
		side = side.normalized()
		var age := clampf((_clock - float(_points[i][1])) / lifetime, 0.0, 1.0)
		var half := width * 0.5 * pow(1.0 - age, taper)
		var dist := float(_points[i][2])
		_im.surface_set_uv(Vector2(age, 0.0))
		_im.surface_set_uv2(Vector2(dist, 0.0))
		_im.surface_add_vertex(p - side * half)
		_im.surface_set_uv(Vector2(age, 1.0))
		_im.surface_set_uv2(Vector2(dist, 0.0))
		_im.surface_add_vertex(p + side * half)
	_im.surface_end()

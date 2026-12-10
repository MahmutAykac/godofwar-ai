class_name SwordTrail
extends MeshInstance3D
## SwordTrail: kılıç savuruşlarında oluşan alev izi (trail mesh).
## Her karede kılıcın kök ve uç noktası kaydedilir, ImmediateMesh ile
## zamanla solan bir şerit (triangle strip) çizilir.

const LIFE := 0.17

var color := Color(1.0, 0.42, 0.08)
var _pts: Array = []
var _imesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(2.2, 2.2, 2.2)
	material_override = m
	custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))


func add_point(base: Vector3, tip: Vector3) -> void:
	_pts.append([base, tip, 0.0])


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	for p in _pts:
		p[2] += delta
	while _pts.size() > 0 and float(_pts[0][2]) > LIFE:
		_pts.pop_front()
	_imesh.clear_surfaces()
	if _pts.size() < 2:
		return
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in _pts:
		var a: float = clampf(1.0 - float(p[2]) / LIFE, 0.0, 1.0)
		_imesh.surface_set_color(Color(color.r, color.g * 0.6, color.b, a * 0.25))
		_imesh.surface_add_vertex(p[0])
		_imesh.surface_set_color(Color(color.r, color.g, color.b, a * 0.9))
		_imesh.surface_add_vertex(p[1])
	_imesh.surface_end()

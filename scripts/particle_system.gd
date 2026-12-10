class_name ParticleSystem
extends MultiMeshInstance3D
## ParticleSystem: MultiMesh (tek draw call, instanced) tabanlı partikül havuzu.
## Kızıl kıvılcımlar, kül, toz bulutları, ruh izleri ve şok halkaları için kullanılır.
## Kan yerine kıvılcım + kül kullanılır.

const MAX := 1400
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""

var quality := 1.0

var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _life := PackedFloat32Array()
var _max := PackedFloat32Array()
var _size := PackedFloat32Array()
var _grav := PackedFloat32Array()
var _drag := PackedFloat32Array()
var _stretch := PackedFloat32Array()
var _col := PackedColorArray()
var _cursor := 0
var _zero := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0, -5000, 0))
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = MAX
	multimesh = mm
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	material_override = m
	custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	_pos.resize(MAX)
	_vel.resize(MAX)
	_life.resize(MAX)
	_max.resize(MAX)
	_size.resize(MAX)
	_grav.resize(MAX)
	_drag.resize(MAX)
	_stretch.resize(MAX)
	_col.resize(MAX)
	for i in MAX:
		_life[i] = 0.0
		mm.set_instance_transform(i, _zero)
		mm.set_instance_color(i, Color(0, 0, 0))


func emit(p: Vector3, v: Vector3, life: float, size: float, c: Color, grav: float = 9.8,
		drag: float = 1.0, stretch: float = 0.0) -> void:
	var i := _cursor
	_cursor = (_cursor + 1) % MAX
	_pos[i] = p
	_vel[i] = v
	_life[i] = life
	_max[i] = life
	_size[i] = size
	_col[i] = c
	_grav[i] = grav
	_drag[i] = drag
	_stretch[i] = stretch


func _count(n: int) -> int:
	return maxi(1, int(n * quality))


func _rand_dir() -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()


# --- Hazır efektler -------------------------------------------------------------
## Vuruş kıvılcımları (hızlı, uzayan, parlak)
func sparks(pos: Vector3, n: int = 14, c: Color = Color(3.0, 0.9, 0.2), speed: float = 9.0) -> void:
	for i in _count(n):
		var d := _rand_dir()
		d.y = absf(d.y) * 0.8 + 0.2
		emit(pos, d.normalized() * speed * _rng.randf_range(0.4, 1.1), _rng.randf_range(0.2, 0.45),
			_rng.randf_range(0.03, 0.06), c * _rng.randf_range(0.8, 1.3), 14.0, 2.0, 0.05)


## Kül parçacıkları (yavaş, gri, süzülen)
func ash(pos: Vector3, n: int = 12, spread: float = 0.6) -> void:
	for i in _count(n):
		var g := _rng.randf_range(0.12, 0.32)
		var off := _rand_dir() * spread
		emit(pos + off, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.5, 2.5), _rng.randf_range(-1, 1)),
			_rng.randf_range(0.8, 1.6), _rng.randf_range(0.05, 0.11), Color(g, g * 0.95, g * 0.9), 1.2, 1.5)


## Yükselen korlar
func embers(pos: Vector3, n: int = 6, spread: float = 0.4) -> void:
	for i in _count(n):
		var off := Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(-0.1, 0.3), _rng.randf_range(-spread, spread))
		emit(pos + off, Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(1.0, 2.5), _rng.randf_range(-0.4, 0.4)),
			_rng.randf_range(0.6, 1.3), _rng.randf_range(0.03, 0.06), Color(3.0, 1.0, 0.2), -0.5, 0.8)


## Yerden toz halkası
func dust(pos: Vector3, n: int = 20, radius: float = 1.0, c: Color = Color(0.35, 0.3, 0.26), speed: float = 4.0) -> void:
	for i in _count(n):
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		emit(pos + d * radius * _rng.randf_range(0.2, 1.0) + Vector3.UP * 0.15,
			d * speed * _rng.randf_range(0.5, 1.2) + Vector3.UP * _rng.randf_range(0.3, 1.5),
			_rng.randf_range(0.5, 1.0), _rng.randf_range(0.18, 0.4), c * _rng.randf_range(0.8, 1.2), -0.4, 3.0)


## Belirli yarıçapta parlayan halka
func ring(pos: Vector3, radius: float, n: int = 40, c: Color = Color(3.0, 0.8, 0.15), speed: float = 2.0) -> void:
	for i in _count(n):
		var a := float(i) / n * TAU
		var d := Vector3(cos(a), 0, sin(a))
		emit(pos + d * radius + Vector3.UP * 0.2, d * speed + Vector3.UP * 0.6, 0.5, 0.12, c, 0.0, 1.0)


## Genel patlama
func burst(pos: Vector3, n: int, c: Color, speed: float = 5.0, life: float = 0.6, size: float = 0.08, grav: float = 6.0) -> void:
	for i in _count(n):
		emit(pos, _rand_dir() * speed * _rng.randf_range(0.3, 1.0), life * _rng.randf_range(0.6, 1.2), size, c, grav, 1.5)


func _process(delta: float) -> void:
	var mm := multimesh
	for i in MAX:
		var l := _life[i]
		if l <= 0.0:
			continue
		l -= delta
		_life[i] = l
		if l <= 0.0:
			mm.set_instance_transform(i, _zero)
			continue
		var v := _vel[i]
		v.y -= _grav[i] * delta
		v *= maxf(0.0, 1.0 - _drag[i] * delta)
		_vel[i] = v
		var p := _pos[i] + v * delta
		_pos[i] = p
		var k := l / _max[i]
		var s := _size[i] * (0.35 + 0.65 * k)
		var b := Basis.from_scale(Vector3(s, s, s))
		var st := _stretch[i]
		if st > 0.0:
			var sp := v.length()
			if sp > 0.5:
				var dir := v / sp
				if absf(dir.y) < 0.98:
					b = Basis.looking_at(dir, Vector3.UP) * Basis.from_scale(Vector3(s, s, s + sp * st))
		mm.set_instance_transform(i, Transform3D(b, p))
		var c := _col[i]
		mm.set_instance_color(i, Color(c.r * k, c.g * k, c.b * k))

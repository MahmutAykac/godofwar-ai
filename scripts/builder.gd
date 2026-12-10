class_name Builder
extends RefCounted
## Builder: primitive mesh, materyal ve prosedürel doku yardımcıları.
## Oyundaki tüm modeller Box/Cylinder/Sphere/Capsule/Cone primitive'lerinin
## birleştirilmesiyle bu fonksiyonlar üzerinden kodla oluşturulur.

static var _cache: Dictionary = {}


# --- Materyaller ------------------------------------------------------------------
static func mat(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var key := "m%s_%.2f_%.2f" % [color.to_html(), rough, metal]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	_cache[key] = m
	return m


## Kendinden ışıyan (bloom'a giren) materyal. Her çağrıda yeni örnek döner.
static func emissive(color: Color, energy: float = 3.0, albedo: Color = Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo if albedo.a > 0.0 else color.darkened(0.3)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


## Işıklandırılmayan, saydam ve toplamalı (additive) materyal: alev, iz, işaretler.
static func additive(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.disable_receive_shadows = true
	return m


static func unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Dünya uzayında triplanar eşlenen yüzey materyali (kutular esnese de doku bozulmaz).
static func surface_mat(tex: Texture2D, uv_scale: float = 0.25, rough: float = 0.92, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


# --- Prosedürel dokular (CanvasTexture karşılığı: Image ile piksel piksel) ----------
static func noise_texture(c1: Color, c2: Color, freq: float = 0.05, seed_v: int = 1,
		size: int = 128, cracks: int = 0) -> ImageTexture:
	var key := "t%s%s%.3f%d%d" % [c1.to_html(), c2.to_html(), freq, seed_v, cracks]
	if _cache.has(key):
		return _cache[key]
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 4
	var gray: Image = n.get_seamless_image(size, size)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := gray.get_pixel(x, y).r
			img.set_pixel(x, y, c1.lerp(c2, v))
	# Çatlaklar: koyu rastgele yürüyüş çizgileri
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31
	for c in cracks:
		var p := Vector2(rng.randf() * size, rng.randf() * size)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		for s in 40:
			dir = dir.rotated(rng.randf_range(-0.5, 0.5))
			p += dir
			var px := int(fposmod(p.x, size))
			var py := int(fposmod(p.y, size))
			img.set_pixel(px, py, c1.darkened(0.55))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Arkon'un kül teni: gri-beyaz zemin, üzerinde kızıl desenler.
static func ash_skin_texture() -> ImageTexture:
	if _cache.has("ash_skin"):
		return _cache["ash_skin"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in size:
		for x in size:
			var v := 0.74 + rng.randf() * 0.08
			img.set_pixel(x, y, Color(v, v * 0.985, v * 0.97))
	var red := Color(0.62, 0.04, 0.03)
	# Dalgalı dikey kızıl şerit
	for y in size:
		var cx := 40 + int(sin(y * 0.11) * 10.0)
		for dx in range(-3, 4):
			img.set_pixel(clampi(cx + dx, 0, size - 1), y, red)
	# Spiral / halka desenleri (kol ve göğüs dövmesi)
	for ring in 3:
		var center := Vector2(90, 30 + ring * 36)
		for a in 160:
			var ang := a * 0.12
			var r := 3.0 + ang * 1.4
			var p := center + Vector2.from_angle(ang) * r
			for o in 2:
				var px := clampi(int(p.x) + o, 0, size - 1)
				img.set_pixel(px, clampi(int(p.y), 0, size - 1), red)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache["ash_skin"] = tex
	return tex


# --- Mesh yardımcıları -----------------------------------------------------------
static func _mi(parent: Node, mesh: Mesh, m: Material, pos: Vector3, rot: Vector3, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func pivot(parent: Node, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


static func box(parent: Node, size: Vector3, m: Material, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(parent, bm, m, pos, rot, shadow)


static func cyl(parent: Node, r_top: float, r_bot: float, h: float, m: Material,
		pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, seg: int = 12, shadow: bool = true) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return _mi(parent, cm, m, pos, rot, shadow)


static func cone(parent: Node, r: float, h: float, m: Material, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, seg: int = 10) -> MeshInstance3D:
	return cyl(parent, 0.0, r, h, m, pos, rot, seg)


static func sphere(parent: Node, r: float, m: Material, pos: Vector3 = Vector3.ZERO,
		scl: Vector3 = Vector3.ONE, seg: int = 12, shadow: bool = true) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = seg
	sm.rings = maxi(4, seg / 2)
	var mi := _mi(parent, sm, m, pos, Vector3.ZERO, shadow)
	mi.scale = scl
	return mi


static func capsule(parent: Node, r: float, h: float, m: Material, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(h, r * 2.0 + 0.01)
	cm.radial_segments = 10
	cm.rings = 3
	return _mi(parent, cm, m, pos, rot, shadow)


static func torus(parent: Node, inner: float, outer: float, m: Material, pos: Vector3 = Vector3.ZERO,
		rot: Vector3 = Vector3.ZERO, shadow: bool = false) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 24
	tm.ring_segments = 8
	return _mi(parent, tm, m, pos, rot, shadow)


# --- Çarpışmalı statik geometri ----------------------------------------------------
static func static_box(parent: Node, pos: Vector3, size: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = rot
	parent.add_child(sb)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	box(sb, size, m)
	return sb


static func static_cyl(parent: Node, pos: Vector3, r: float, h: float, m: Material,
		rot: Vector3 = Vector3.ZERO, seg: int = 16, r_top: float = -1.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation = rot
	parent.add_child(sb)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	sb.add_child(cs)
	cyl(sb, r if r_top < 0.0 else r_top, r, h, m, Vector3.ZERO, Vector3.ZERO, seg)
	return sb

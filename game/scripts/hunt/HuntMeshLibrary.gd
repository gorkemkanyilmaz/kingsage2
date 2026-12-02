extends RefCounted
## HuntMeshLibrary — Paylaşımlı 3D geometri ve stilize Archero / Orta Çağ PBR materyal havuzu.
## Her karede bellek/materyal oluşturulmasını önleyerek mobilde akıcı 60 FPS sağlar.

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


static func get_mat(key: String, col: Color, metallic: float = 0.0, roughness: float = 0.65, emission: Color = Color(0, 0, 0), emission_energy: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_color.a = alpha
	m.metallic = metallic
	m.roughness = roughness
	m.rim_enabled = true
	m.rim = 0.42
	m.rim_tint = 0.55
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


static func get_unshaded_mat(key: String, col: Color, alpha: float = 1.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.albedo_color.a = alpha
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


static func get_box(key: String, size: Vector3) -> BoxMesh:
	if _meshes.has(key):
		return _meshes[key] as BoxMesh
	var b := BoxMesh.new()
	b.size = size
	_meshes[key] = b
	return b


static func get_sphere(key: String, radius: float, height: float = -1.0) -> SphereMesh:
	if _meshes.has(key):
		return _meshes[key] as SphereMesh
	var s := SphereMesh.new()
	s.radius = radius
	s.height = (radius * 2.0) if height < 0.0 else height
	s.radial_segments = 14
	s.rings = 8
	_meshes[key] = s
	return s


static func get_capsule(key: String, radius: float, height: float) -> CapsuleMesh:
	if _meshes.has(key):
		return _meshes[key] as CapsuleMesh
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	c.radial_segments = 12
	c.rings = 4
	_meshes[key] = c
	return c


static func get_cyl(key: String, top_r: float, bot_r: float, height: float, segs: int = 12) -> CylinderMesh:
	if _meshes.has(key):
		return _meshes[key] as CylinderMesh
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = height
	c.radial_segments = segs
	_meshes[key] = c
	return c


static func get_torus(key: String, inner_r: float, outer_r: float) -> TorusMesh:
	if _meshes.has(key):
		return _meshes[key] as TorusMesh
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = 24
	t.ring_segments = 10
	_meshes[key] = t
	return t

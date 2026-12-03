class_name GoreSystem
extends Node3D

const MAX_DECALS := 320
const MAX_GIBS := 180
const MAX_FX := 220

var assets: AssetLibrary
var decal_count := 0

var _decals: Array[Decal] = []
var _gibs: Array[Dictionary] = []
var _fireballs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _acid_pools: Array[Dictionary] = []

var _sphere_mesh: SphereMesh
var _box_mesh: BoxMesh
var _ring_mesh: TorusMesh
var _blood_mat: StandardMaterial3D


func setup(lib: AssetLibrary) -> void:
	assets = lib
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radial_segments = 12
	_sphere_mesh.rings = 8
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3(0.32, 0.32, 0.32)
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.85
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 24
	_ring_mesh.ring_segments = 8
	_blood_mat = assets.make_emissive_material(Color(0.85, 0.05, 0.06), 1.6, 0.92)


func clear_all() -> void:
	for d in _decals:
		if is_instance_valid(d):
			d.queue_free()
	_decals.clear()
	decal_count = 0

	for arr in [_gibs, _fireballs, _sparks, _rings, _bolts, _acid_pools]:
		for item in arr:
			var n: Node = item.get("node")
			if is_instance_valid(n):
				n.queue_free()
		arr.clear()


func spawn_blood_decal(pos: Vector3, size: float = 3.2) -> void:
	var d := _alloc_decal()
	d.position = Vector3(pos.x, 0.15, pos.z)
	d.rotation.y = randf() * TAU
	d.size = Vector3(size, 3.2, size)
	d.texture_albedo = assets.textures.get("decal_blood_albedo")
	d.texture_normal = assets.textures.get("decal_blood_normal")
	d.texture_orm = assets.textures.get("decal_blood_orm")
	d.texture_emission = null
	d.emission_energy = 0.0
	d.albedo_mix = 1.0
	d.cull_mask = 1


func spawn_crater_decal(pos: Vector3, size: float = 7.5) -> void:
	var d := _alloc_decal()
	d.position = Vector3(pos.x, 0.15, pos.z)
	d.rotation.y = randf() * TAU
	d.size = Vector3(size, 3.6, size)
	d.texture_albedo = assets.textures.get("decal_crater_albedo")
	d.texture_normal = assets.textures.get("decal_crater_normal")
	d.texture_orm = null
	d.texture_emission = assets.textures.get("decal_crater_emission")
	d.emission_energy = 2.6
	d.albedo_mix = 1.0
	d.cull_mask = 1


func spawn_acid_pool(pos: Vector3, radius: float = 4.6, duration: float = 5.5) -> void:
	var d := Decal.new()
	d.position = Vector3(pos.x, 0.15, pos.z)
	d.rotation.y = randf() * TAU
	d.size = Vector3(radius * 2.0, 3.0, radius * 2.0)
	d.texture_albedo = assets.textures.get("decal_acid_albedo")
	d.texture_emission = assets.textures.get("decal_acid_emission")
	d.emission_energy = 2.2
	d.cull_mask = 1
	add_child(d)
	_acid_pools.append({"node": d, "pos": pos, "r": radius, "life": duration})


func get_acid_pools() -> Array[Dictionary]:
	return _acid_pools


func spawn_gore_burst(pos: Vector3, gib_count: int = 4, force: float = 15.0) -> void:
	spawn_blood_decal(pos + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2)), randf_range(2.6, 4.8))

	for i in range(gib_count):
		if _gibs.size() >= MAX_GIBS:
			var old: Dictionary = _gibs.pop_front()
			if is_instance_valid(old["node"]):
				old["node"].queue_free()
		var gib := assets.spawn_model("gore_gib", 2)
		var sc := randf_range(0.75, 1.55)
		gib.scale = Vector3.ONE * sc
		gib.position = Vector3(pos.x, maxf(0.5, pos.y), pos.z)
		add_child(gib)
		var ang := randf() * TAU
		var spd := randf_range(0.4, 1.0) * force
		_gibs.append({
			"node": gib,
			"vel": Vector3(cos(ang) * spd, randf_range(6.5, 6.5 + force * 0.7), sin(ang) * spd),
			"spin": Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0)),
			"life": randf_range(2.4, 3.8),
			"splashed": false,
		})

	for i in range(gib_count * 2):
		spawn_spark(Vector3(pos.x, maxf(0.8, pos.y), pos.z), Color(0.95, 0.06, 0.08), force * 0.85, _blood_mat)


func spawn_fireball(pos: Vector3, max_scale: float, color: Color = Color(1.0, 0.45, 0.12)) -> void:
	if _fireballs.size() >= 85:
		var old: Dictionary = _fireballs.pop_front()
		if is_instance_valid(old["node"]):
			old["node"].queue_free()
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere_mesh
	mi.material_override = assets.make_emissive_material(color, 4.2, 0.88)
	mi.position = pos
	mi.scale = Vector3.ONE * 0.4
	mi.layers = 2
	add_child(mi)
	_fireballs.append({"node": mi, "max_s": max_scale, "life": 0.42, "max_life": 0.42})


func spawn_spark(pos: Vector3, color: Color, speed: float = 14.0, shared_mat: Material = null) -> void:
	if _sparks.size() >= MAX_FX:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _box_mesh
	mi.material_override = shared_mat if shared_mat != null else assets.make_emissive_material(color, 3.2, 0.95)
	mi.position = pos
	mi.layers = 2
	add_child(mi)
	var ang := randf() * TAU
	var sp := randf_range(0.35, 1.0) * speed
	_sparks.append({
		"node": mi,
		"vel": Vector3(cos(ang) * sp, randf_range(5.0, 14.0), sin(ang) * sp),
		"life": randf_range(0.35, 0.65),
	})


func spawn_shockwave(pos: Vector3, max_r: float, color: Color = Color(1.0, 0.55, 0.15)) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.material_override = assets.make_emissive_material(color, 4.5, 0.9)
	mi.position = Vector3(pos.x, 0.35, pos.z)
	mi.scale = Vector3.ONE
	mi.layers = 2
	add_child(mi)
	_rings.append({"node": mi, "max_r": max_r, "life": 0.55, "max_life": 0.55})


func spawn_lightning_bolt(from_pos: Vector3, to_pos: Vector3, color: Color = Color(0.35, 0.92, 1.0)) -> void:
	var root := Node3D.new()
	var mat := assets.make_emissive_material(color, 6.0, 0.95)
	var segs := 6
	var prev := from_pos
	for i in range(1, segs + 1):
		var frac := float(i) / float(segs)
		var next_p := from_pos.lerp(to_pos, frac)
		if i < segs:
			next_p += Vector3(randf_range(-0.9, 0.9), randf_range(-0.6, 0.6), randf_range(-0.9, 0.9))
		var seg_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.14
		cyl.bottom_radius = 0.14
		cyl.height = maxf(0.1, prev.distance_to(next_p))
		seg_mi.mesh = cyl
		seg_mi.material_override = mat
		seg_mi.position = (prev + next_p) * 0.5
		seg_mi.layers = 2
		var dir := (next_p - prev).normalized()
		if absf(dir.y) < 0.99:
			seg_mi.look_at_from_position(seg_mi.position, next_p, Vector3.UP)
			seg_mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		root.add_child(seg_mi)
		prev = next_p
	add_child(root)
	_bolts.append({"node": root, "life": 0.16})


func update_fx(dt: float, map_id: String) -> void:
	# Bouncing 3D gore gibs that splash new blood decals on landing!
	for i in range(_gibs.size() - 1, -1, -1):
		var g := _gibs[i]
		g["life"] -= dt
		var n: Node3D = g["node"]
		var v: Vector3 = g["vel"]
		v.y -= 34.0 * dt
		n.position += v * dt
		n.rotation += (g["spin"] as Vector3) * dt
		var fl := -14.0 if (map_id == "bridge" and absf(n.position.x) > 23.5) else 0.18
		if n.position.y < fl:
			n.position.y = fl
			v.y *= -0.35
			v.x *= 0.62
			v.z *= 0.62
			if not g["splashed"] and fl > -1.0:
				g["splashed"] = true
				spawn_blood_decal(n.position, randf_range(1.4, 2.5))
		g["vel"] = v
		if g["life"] <= 0.0:
			n.queue_free()
			_gibs.remove_at(i)

	for i in range(_fireballs.size() - 1, -1, -1):
		var f := _fireballs[i]
		f["life"] -= dt
		var n: Node3D = f["node"]
		n.position.y += dt * 3.8
		var p := 1.0 - maxf(0.0, f["life"] / f["max_life"])
		var s: float = f["max_s"] * (p / 0.35 if p < 0.35 else maxf(0.05, 1.0 - (p - 0.35) * 1.15))
		n.scale = Vector3.ONE * s
		if f["life"] <= 0.0:
			n.queue_free()
			_fireballs.remove_at(i)

	for i in range(_sparks.size() - 1, -1, -1):
		var sp := _sparks[i]
		sp["life"] -= dt
		var n: Node3D = sp["node"]
		var v: Vector3 = sp["vel"]
		v.y -= 26.0 * dt
		n.position += v * dt
		n.position.y = maxf(0.1, n.position.y)
		sp["vel"] = v
		if sp["life"] <= 0.0:
			n.queue_free()
			_sparks.remove_at(i)

	for i in range(_rings.size() - 1, -1, -1):
		var r := _rings[i]
		r["life"] -= dt
		var n: Node3D = r["node"]
		var p := 1.0 - maxf(0.0, r["life"] / r["max_life"])
		var rad := 1.2 + p * float(r["max_r"])
		n.scale = Vector3(rad, 1.0, rad)
		if r["life"] <= 0.0:
			n.queue_free()
			_rings.remove_at(i)

	for i in range(_bolts.size() - 1, -1, -1):
		_bolts[i]["life"] -= dt
		if _bolts[i]["life"] <= 0.0:
			(_bolts[i]["node"] as Node).queue_free()
			_bolts.remove_at(i)

	for i in range(_acid_pools.size() - 1, -1, -1):
		_acid_pools[i]["life"] -= dt
		if _acid_pools[i]["life"] <= 0.0:
			(_acid_pools[i]["node"] as Node).queue_free()
			_acid_pools.remove_at(i)


func _alloc_decal() -> Decal:
	if _decals.size() >= MAX_DECALS:
		var reused := _decals.pop_front()
		_decals.append(reused)
		return reused
	var d := Decal.new()
	add_child(d)
	_decals.append(d)
	decal_count = _decals.size()
	return d

class_name AssetLibrary
extends RefCounted

var scenes: Dictionary = {}
var textures: Dictionary = {}
var ocean_shader: Shader
var asphalt_shader: Shader

const MODEL_KEYS := [
	"zombie_walker", "zombie_boomer", "zombie_leaper", "zombie_ram",
	"zombie_bomber", "zombie_flyer", "zombie_boss", "gore_gib",
	"tank_m1a2", "fighter_jet", "kaiju_mech",
	"wall_barricade", "trap_launchpad",
	"trap_grinder_base", "trap_grinder_drum",
	"turret_gatling_base", "turret_gatling_head", "tower_tesla",
	"car_wreck", "city_building", "fuel_tank", "bridge_tower", "airport_tower",
]

const TEX_KEYS := [
	"asphalt_albedo", "asphalt_normal", "asphalt_roughness",
	"concrete_albedo", "concrete_normal", "concrete_roughness",
	"steel_albedo", "steel_normal", "steel_roughness",
	"flesh_albedo", "flesh_normal", "flesh_roughness",
	"decal_blood_albedo", "decal_blood_normal", "decal_blood_orm",
	"decal_crater_albedo", "decal_crater_normal", "decal_crater_emission",
	"decal_acid_albedo", "decal_acid_emission",
]

var _enhanced_mats: Dictionary = {}


func load_all() -> void:
	for k in TEX_KEYS:
		var path := "res://assets/textures/%s.png" % k
		if ResourceLoader.exists(path):
			textures[k] = load(path)

	if ResourceLoader.exists("res://shaders/realistic_ocean.gdshader"):
		ocean_shader = load("res://shaders/realistic_ocean.gdshader")
	if ResourceLoader.exists("res://shaders/wet_asphalt.gdshader"):
		asphalt_shader = load("res://shaders/wet_asphalt.gdshader")

	for k in MODEL_KEYS:
		var path := "res://assets/models/%s.glb" % k
		if ResourceLoader.exists(path):
			scenes[k] = load(path)


func spawn_model(key: String, visual_layer: int = 2, tint: Color = Color.WHITE) -> Node3D:
	var root := Node3D.new()
	if scenes.has(key) and scenes[key] is PackedScene:
		var inst: Node = (scenes[key] as PackedScene).instantiate()
		root.add_child(inst)
		_upgrade_materials_recursive(inst, visual_layer, tint)
	else:
		# Safe fallback mesh if a resource is missing
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 1.8, 1.0)
		mi.mesh = box
		mi.layers = visual_layer
		root.add_child(mi)
	return root


func make_road_material(road_half: float, is_runway: bool) -> Material:
	if asphalt_shader != null and textures.has("asphalt_albedo"):
		var sm := ShaderMaterial.new()
		sm.shader = asphalt_shader
		sm.set_shader_parameter("albedo_tex", textures["asphalt_albedo"])
		sm.set_shader_parameter("normal_tex", textures.get("asphalt_normal"))
		sm.set_shader_parameter("roughness_tex", textures.get("asphalt_roughness"))
		sm.set_shader_parameter("road_half", road_half)
		sm.set_shader_parameter("is_runway", is_runway)
		return sm
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = Color(0.14, 0.16, 0.19)
	fallback.roughness = 0.72
	return fallback


func make_ocean_material() -> Material:
	if ocean_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = ocean_shader
		return sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.12, 0.2)
	m.roughness = 0.08
	return m


func make_concrete_material(color: Color = Color(0.45, 0.48, 0.52)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.84
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.22, 0.22, 0.22)
	if textures.has("concrete_albedo"):
		m.albedo_texture = textures["concrete_albedo"]
	if textures.has("concrete_normal"):
		m.normal_enabled = true
		m.normal_texture = textures["concrete_normal"]
		m.normal_scale = 1.15
	if textures.has("concrete_roughness"):
		m.roughness_texture = textures["concrete_roughness"]
	return m


func make_steel_material(color: Color = Color(0.32, 0.37, 0.42), met: float = 0.82) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = met
	m.roughness = 0.35
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.4, 0.4, 0.4)
	if textures.has("steel_albedo"):
		m.albedo_texture = textures["steel_albedo"]
	if textures.has("steel_normal"):
		m.normal_enabled = true
		m.normal_texture = textures["steel_normal"]
		m.normal_scale = 0.95
	if textures.has("steel_roughness"):
		m.roughness_texture = textures["steel_roughness"]
	return m


func make_emissive_material(color: Color, energy: float = 3.5, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m


func _upgrade_materials_recursive(node: Node, visual_layer: int, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.layers = visual_layer
		var mesh := mi.mesh
		if mesh != null:
			for s in range(mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s)
				if src_mat is StandardMaterial3D:
					var sm := src_mat as StandardMaterial3D
					var cache_key := "%s_%s" % [sm.resource_name, tint.to_html()]
					if not _enhanced_mats.has(cache_key):
						_enhanced_mats[cache_key] = _enhance_pbr_material(sm, tint)
					mi.set_surface_override_material(s, _enhanced_mats[cache_key])
	for child in node.get_children():
		_upgrade_materials_recursive(child, visual_layer, tint)


func _enhance_pbr_material(src: StandardMaterial3D, tint: Color) -> StandardMaterial3D:
	var m := src.duplicate() as StandardMaterial3D
	var n := m.resource_name
	if tint != Color.WHITE and not n.begins_with("Emit_"):
		m.albedo_color = m.albedo_color * tint

	if n.begins_with("Flesh_"):
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(1.2, 1.2, 1.2)
		if textures.has("flesh_albedo"):
			m.albedo_texture = textures["flesh_albedo"]
		if textures.has("flesh_normal"):
			m.normal_enabled = true
			m.normal_texture = textures["flesh_normal"]
			m.normal_scale = 1.35
		if textures.has("flesh_roughness"):
			m.roughness_texture = textures["flesh_roughness"]
		m.subsurf_scatter_enabled = true
		m.subsurf_scatter_strength = 0.42
	elif n.begins_with("Steel_"):
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.55, 0.55, 0.55)
		if textures.has("steel_normal"):
			m.normal_enabled = true
			m.normal_texture = textures["steel_normal"]
			m.normal_scale = 0.85
		if textures.has("steel_roughness"):
			m.roughness_texture = textures["steel_roughness"]
	elif n.begins_with("Concrete_"):
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.28, 0.28, 0.28)
		if textures.has("concrete_normal"):
			m.normal_enabled = true
			m.normal_texture = textures["concrete_normal"]
			m.normal_scale = 1.2
		if textures.has("concrete_roughness"):
			m.roughness_texture = textures["concrete_roughness"]
	return m

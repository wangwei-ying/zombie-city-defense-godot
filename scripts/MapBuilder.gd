class_name MapBuilder
extends Node3D

var assets: AssetLibrary
var fuel_tanks: Array[Dictionary] = []
var road_half := 21.0


func setup(lib: AssetLibrary) -> void:
	assets = lib


func build_map(map_id: String) -> float:
	for c in get_children():
		c.queue_free()
	fuel_tanks.clear()

	if map_id == "bridge":
		road_half = 20.5
		_build_bridge_map()
	elif map_id == "airport":
		road_half = 27.0
		_build_airport_map()
	else:
		road_half = 21.0
		_build_city_map()
	return road_half


func _add_box(pos: Vector3, sz: Vector3, mat: Material, layer: int = 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.layers = layer
	add_child(mi)
	return mi


func _build_fortified_gate(span: float) -> void:
	var conc := assets.make_concrete_material(Color(0.38, 0.42, 0.47))
	var steel := assets.make_steel_material(Color(0.32, 0.38, 0.44), 0.8)
	var glow := assets.make_emissive_material(Color(0.25, 0.95, 0.55), 3.6)

	var px := span * 0.5 + 3.0
	_add_box(Vector3(-px, 4.5, 62.0), Vector3(10.0, 9.0, 6.0), conc, 1)
	_add_box(Vector3(px, 4.5, 62.0), Vector3(10.0, 9.0, 6.0), conc, 1)
	_add_box(Vector3(0.0, 8.2, 62.0), Vector3(span + 12.0, 2.4, 4.2), steel, 1)
	_add_box(Vector3(0.0, 0.25, 59.8), Vector3(span, 0.4, 0.7), glow, 2)


func _build_city_map() -> void:
	var road_mat := assets.make_road_material(21.5, false)
	_add_box(Vector3(0.0, -0.3, 0.0), Vector3(120.0, 0.6, 220.0), road_mat, 1)

	# 18 Blender high-detail skyscrapers lining both sides of the boulevard
	for i in range(9):
		var z := -76.0 + float(i) * 19.0
		for si in range(2):
			var x := -34.0 if si == 0 else 34.0
			var b := assets.spawn_model("city_building", 1)
			var h_scale := 0.85 + float((i * 7 + si * 3) % 5) * 0.16
			b.position = Vector3(x, 0.0, z)
			b.scale = Vector3(1.0, h_scale, 1.0)
			if si == 1:
				b.rotation.y = PI
			add_child(b)

	# Abandoned car wrecks scattered across the asphalt
	var cars := [
		[Vector3(-15.0, 0.0, -46.0), 0.4, Color(0.95, 0.55, 0.5)],
		[Vector3(12.0, 0.0, -38.0), -0.7, Color(0.55, 0.78, 1.0)],
		[Vector3(-8.0, 0.0, -22.0), 1.1, Color(0.85, 0.88, 0.92)],
		[Vector3(16.0, 0.0, -12.0), 0.25, Color(1.0, 0.82, 0.45)],
		[Vector3(-17.0, 0.0, 4.0), -0.5, Color(0.52, 0.88, 0.68)],
		[Vector3(15.0, 0.0, 22.0), 0.85, Color(0.92, 0.48, 0.48)],
	]
	for c in cars:
		var car := assets.spawn_model("car_wreck", 1, c[2])
		car.position = c[0]
		car.rotation.y = c[1]
		add_child(car)

	_build_fortified_gate(38.0)


func _build_bridge_map() -> void:
	var road_mat := assets.make_road_material(21.5, false)
	var conc := assets.make_concrete_material(Color(0.52, 0.56, 0.60))
	_add_box(Vector3(0.0, -0.45, 0.0), Vector3(46.0, 0.9, 220.0), road_mat, 1)
	_add_box(Vector3(-22.6, 0.65, 0.0), Vector3(1.2, 1.3, 215.0), conc, 1)
	_add_box(Vector3(22.6, 0.65, 0.0), Vector3(1.2, 1.3, 215.0), conc, 1)

	# Animated realistic ocean below the suspension bridge
	var ocean_mat := assets.make_ocean_material()
	var pm := PlaneMesh.new()
	pm.size = Vector2(460.0, 440.0)
	pm.subdivide_width = 72
	pm.subdivide_depth = 72
	var ocean := MeshInstance3D.new()
	ocean.mesh = pm
	ocean.material_override = ocean_mat
	ocean.position = Vector3(0.0, -14.0, 0.0)
	ocean.layers = 2
	add_child(ocean)

	# Two giant 48m crimson steel suspension towers
	for tz in [-38.0, 26.0]:
		var tw := assets.spawn_model("bridge_tower", 1)
		tw.position = Vector3(0.0, 0.0, tz)
		add_child(tw)

	_build_fortified_gate(38.0)


func _build_airport_map() -> void:
	var runway_mat := assets.make_road_material(28.0, true)
	var conc := assets.make_concrete_material(Color(0.36, 0.42, 0.48))
	var glass := assets.make_emissive_material(Color(0.16, 0.58, 0.85), 1.4)
	var steel := assets.make_steel_material(Color(0.34, 0.40, 0.46), 0.78)

	_add_box(Vector3(0.0, -0.3, 0.0), Vector3(140.0, 0.6, 220.0), runway_mat, 1)

	# Glass Terminal on East flank
	_add_box(Vector3(44.0, 7.5, -10.0), Vector3(20.0, 15.0, 110.0), conc, 1)
	_add_box(Vector3(33.7, 8.0, -10.0), Vector3(0.6, 10.0, 102.0), glass, 2)

	# ATC Control Tower on West flank
	var atc := assets.spawn_model("airport_tower", 1)
	atc.position = Vector3(-42.0, 0.0, -28.0)
	add_child(atc)

	# Giant arched steel Hangar on West flank
	var hang := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 12.0
	cm.bottom_radius = 12.0
	cm.height = 28.0
	hang.mesh = cm
	hang.material_override = steel
	hang.position = Vector3(-44.0, 4.0, 18.0)
	hang.rotation.x = PI * 0.5
	hang.layers = 1
	add_child(hang)

	# 4 Interactive Chain-Detonating Giant Aviation Fuel Tanks!
	var tank_positions := [
		Vector3(-19.0, 0.0, -34.0),
		Vector3(19.0, 0.0, -24.0),
		Vector3(-18.0, 0.0, -4.0),
		Vector3(19.0, 0.0, 10.0),
	]
	for p in tank_positions:
		var ft := assets.spawn_model("fuel_tank", 2)
		ft.position = p
		add_child(ft)
		fuel_tanks.append({"node": ft, "pos": p, "hp": 120.0, "alive": true})

	_build_fortified_gate(46.0)

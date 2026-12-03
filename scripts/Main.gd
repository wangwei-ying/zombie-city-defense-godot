extends Node3D

const PLAY_MIN_Z := -68.0
const PLAY_MAX_Z := 56.0
const GATE_Z := 62.0

const TOOLS := {
	"wall":      {"kind": "build", "name": "钢筋防爆墙",   "cost": 60,  "hp": 480.0, "hw": 2.35, "hd": 0.85, "r": 0.0,  "tip": "点击道路放置混凝土拒马墙 + 铁丝网，阻挡普通与狂奔丧尸（小心跳墙猎手和自杀炸弹狂）"},
	"launchpad": {"kind": "build", "name": "液压弹射板",   "cost": 120, "hp": 340.0, "hw": 2.1,  "hd": 2.1,  "r": 4.0,  "tip": "将踩上的尸群狠狠弹飞上天！在跨海大桥地图直接把丧尸弹飞坠海！"},
	"grinder":   {"kind": "build", "name": "工业绞肉滚筒", "cost": 180, "hp": 400.0, "hw": 2.5,  "hd": 1.2,  "r": 3.5,  "tip": "高速旋转带刺钢滚筒，把冲锋尸群绞成漫天碎肉与满地湿润血泊！"},
	"gatling":   {"kind": "build", "name": "防空6管加特林", "cost": 220, "hp": 380.0, "hw": 2.1,  "hd": 2.1,  "r": 38.0, "tip": "双联6管高速扫射，优先拦截低空翼魔、自杀炸弹狂魔与跳墙猎手！"},
	"tesla":     {"kind": "build", "name": "高压特斯拉电塔", "cost": 320, "hp": 360.0, "hw": 1.9,  "hd": 1.9,  "r": 28.0, "tip": "释放 6 段高压连锁电弧，瞬间电焦成片尸群并附带击退！"},
	"tank":      {"kind": "super", "name": "派遣M1A2坦克", "cost": 200, "cd": 2.8,   "tip": "派出 M1A2 主战坦克沿大道逆冲碾碎尸潮，并连发 120mm 高爆穿甲炮弹！"},
	"airstrike": {"kind": "super", "name": "隐身机导弹",   "cost": 180, "cd": 1.8,   "tip": "3 架隐身战机超低空呼啸洗地，24 枚巡航导弹连环炸出焦黑余烬弹坑！"},
	"laser":     {"kind": "super", "name": "轨道死星激光", "cost": 0,   "cd": 0.08,  "tip": "按住鼠标左键自由拖烧！青白死星光柱瞬间气化沿途尸海并留下焦痕！"},
	"swords":    {"kind": "super", "name": "万剑归宗天雷", "cost": 160, "cd": 1.2,   "tip": "空中展开金色剑阵降下 32 道光剑雨 + 紫霄天雷，地面与空中翼魔全灭！"},
	"kaiju":     {"kind": "super", "name": "空投22m巨兽",  "cost": 380, "cd": 4.2,   "tip": "空投 22 米重装机械巨兽踏平尸海、踩碎攻城巨汉并喷射原子吐息！"},
	"nuke":      {"kind": "super", "name": "战术核弹 NUKE", "cost": 450, "cd": 4.8,   "tip": "全屏闪白 + 3D 火焰蘑菇云 + 48 米毁灭冲击波，把半张地图化为血肉焦土！"},
}

const MAX_CDS := {"tank": 2.8, "airstrike": 1.8, "laser": 0.08, "swords": 1.2, "kaiju": 4.2, "nuke": 4.8}

@onready var cam: Camera3D = $Camera3D

var assets: AssetLibrary
var sfx: ProceduralSFX
var gore: GoreSystem
var map_builder: MapBuilder
var hud: HUDController
var entities_root: Node3D
var flash_light: OmniLight3D
var target_ring: MeshInstance3D
var laser_beam: Node3D

var running := false
var game_over := false
var elapsed := 0.0
var map_id := "city"
var road_half := 21.0
var current_tool := "launchpad"

var funds := 2800.0
var gate_hp := 1200.0
var gate_max := 1200.0
var wave := 1
var wave_timer := 14.0
var kills := 0
var combo := 0
var combo_timer := 0.0

var cds := {"tank": 0.0, "airstrike": 0.0, "laser": 0.0, "swords": 0.0, "kaiju": 0.0, "nuke": 0.0}

# Camera controller
var cam_target := Vector3(0.0, 0.0, 14.0)
var cam_yaw := 0.0
var cam_pitch := 0.78
var cam_dist := 52.0
var cam_shake := 0.0
var right_dragging := false
var left_holding := false
var aim_pos := Vector3(0.0, 0.0, 14.0)

var nuke_flash := 0.0
var blood_vig := 0.0
var flash_life := 0.0

# Simulation arrays
var zombies: Array[Dictionary] = []
var boss: Dictionary = {}
var defs: Array[Dictionary] = []
var tanks: Array[Dictionary] = []
var jets: Array[Dictionary] = []
var missiles: Array[Dictionary] = []
var shells: Array[Dictionary] = []
var nukes: Array[Dictionary] = []
var mushrooms: Array[Dictionary] = []
var sword_rains: Array[Dictionary] = []
var mechs: Array[Dictionary] = []

var _shell_mesh: BoxMesh
var _sword_mesh: BoxMesh
var _mat_shell: StandardMaterial3D
var _mat_missile: StandardMaterial3D
var _mat_sword: StandardMaterial3D


func _ready() -> void:
	assets = AssetLibrary.new()
	assets.load_all()

	sfx = ProceduralSFX.new()
	add_child(sfx)

	map_builder = MapBuilder.new()
	map_builder.setup(assets)
	add_child(map_builder)

	gore = GoreSystem.new()
	gore.setup(assets)
	add_child(gore)

	entities_root = Node3D.new()
	add_child(entities_root)

	# Dynamic explosion point light
	flash_light = OmniLight3D.new()
	flash_light.omni_range = 65.0
	flash_light.light_energy = 0.0
	flash_light.position = Vector3(0.0, -20.0, 0.0)
	add_child(flash_light)

	# Tactical ground targeting ring
	var rm := TorusMesh.new()
	rm.inner_radius = 0.88
	rm.outer_radius = 1.0
	rm.rings = 32
	rm.ring_segments = 8
	target_ring = MeshInstance3D.new()
	target_ring.mesh = rm
	target_ring.material_override = assets.make_emissive_material(Color(0.3, 0.95, 0.65), 3.2, 0.85)
	target_ring.position = Vector3(0.0, 0.25, 14.0)
	target_ring.layers = 2
	add_child(target_ring)

	# Continuous Orbital Death Star Laser visual
	laser_beam = Node3D.new()
	var outer_c := CylinderMesh.new()
	outer_c.top_radius = 2.6
	outer_c.bottom_radius = 2.6
	outer_c.height = 75.0
	var outer_m := MeshInstance3D.new()
	outer_m.mesh = outer_c
	outer_m.position.y = 37.5
	outer_m.material_override = assets.make_emissive_material(Color(0.25, 0.88, 1.0), 4.5, 0.45)
	outer_m.layers = 2
	var inner_c := CylinderMesh.new()
	inner_c.top_radius = 0.95
	inner_c.bottom_radius = 0.95
	inner_c.height = 75.0
	var inner_m := MeshInstance3D.new()
	inner_m.mesh = inner_c
	inner_m.position.y = 37.5
	inner_m.material_override = assets.make_emissive_material(Color(0.95, 0.99, 1.0), 8.0, 0.92)
	inner_m.layers = 2
	laser_beam.add_child(outer_m)
	laser_beam.add_child(inner_m)
	laser_beam.visible = false
	add_child(laser_beam)

	_shell_mesh = BoxMesh.new()
	_shell_mesh.size = Vector3(0.42, 0.42, 1.1)
	_sword_mesh = BoxMesh.new()
	_sword_mesh.size = Vector3(0.28, 3.8, 0.14)
	_mat_shell = assets.make_emissive_material(Color(1.0, 0.82, 0.28), 5.0)
	_mat_missile = assets.make_emissive_material(Color(1.0, 0.42, 0.12), 5.5)
	_mat_sword = assets.make_emissive_material(Color(0.32, 1.0, 0.68), 5.5)

	hud = HUDController.new()
	add_child(hud)
	hud.start_requested.connect(_on_start)
	hud.restart_requested.connect(_on_restart)
	hud.map_selected.connect(_select_map)
	hud.tool_selected.connect(_select_tool)
	hud.spawn_horde_requested.connect(func():
		spawn_mixed_wave(1.15)
		hud.push_feed("🧟 空投 +180 混合高攻血潮（含跳墙猎手/攻城锤/翼魔）！", Color(1.0, 0.35, 0.35))
	)
	hud.spawn_boss_requested.connect(_spawn_boss)

	_select_map("city")
	_select_tool("launchpad")


func _on_start() -> void:
	running = true
	_reset_match()


func _on_restart() -> void:
	running = true
	_reset_match()


func _select_map(mid: String) -> void:
	map_id = mid
	road_half = map_builder.build_map(mid)
	hud.highlight_map(mid)
	if running:
		_reset_match()
		var names := {
			"city": "🏙 切换至【失陷都市主干道】—— 湿润积水柏油 + 18 栋废墟大楼",
			"bridge": "🌉 切换至【跨海悬索大桥】—— 弹射板可直接把尸潮弹飞坠海！",
			"airport": "✈️ 切换至【末日国际机场】—— 轰爆 4 座巨型储油罐触发连环火海！",
		}
		hud.push_feed(names[mid], Color(0.4, 0.92, 1.0))


func _select_tool(tid: String) -> void:
	if not TOOLS.has(tid):
		return
	current_tool = tid
	hud.highlight_tool(tid, TOOLS[tid]["tip"])


func _clear_entities() -> void:
	for c in entities_root.get_children():
		c.queue_free()
	zombies.clear()
	boss.clear()
	defs.clear()
	tanks.clear()
	jets.clear()
	missiles.clear()
	shells.clear()
	nukes.clear()
	mushrooms.clear()
	sword_rains.clear()
	mechs.clear()
	gore.clear_all()


func _reset_match() -> void:
	_clear_entities()
	road_half = map_builder.build_map(map_id)
	game_over = false
	elapsed = 0.0
	funds = 2800.0
	gate_hp = 1200.0
	gate_max = 1200.0
	wave = 1
	wave_timer = 14.0
	kills = 0
	combo = 0
	combo_timer = 0.0
	nuke_flash = 0.0
	blood_vig = 0.0
	for k in cds.keys():
		cds[k] = 0.0

	# Pre-built starter killbox so action explodes immediately!
	_place_defense("wall", -9.5, 22.0, true)
	_place_defense("wall", 9.5, 22.0, true)
	_place_defense("launchpad", 0.0, 22.0, true)
	_place_defense("grinder", -5.5, 31.0, true)
	_place_defense("grinder", 5.5, 31.0, true)
	_place_defense("gatling", -14.0, 38.0, true)
	_place_defense("gatling", 14.0, 38.0, true)
	_place_defense("tesla", 0.0, 44.0, true)

	spawn_mixed_wave(1.15)
	hud.push_feed("🩸 第 1 波 8 种高危血潮已涌入！全线开火，准备蹂躏！", Color(1.0, 0.35, 0.38))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = (event as InputEventKey).keycode
		match kc:
			KEY_1: _select_tool("wall")
			KEY_2: _select_tool("launchpad")
			KEY_3: _select_tool("grinder")
			KEY_4: _select_tool("gatling")
			KEY_5: _select_tool("tesla")
			KEY_Q: _select_tool("tank")
			KEY_E: _select_tool("airstrike")
			KEY_R: _select_tool("laser")
			KEY_F: _select_tool("swords")
			KEY_T: _select_tool("kaiju")
			KEY_G: _select_tool("nuke")

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			right_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 4.0, 24.0, 96.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 4.0, 24.0, 96.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			left_holding = mb.pressed
			if mb.pressed and running and not game_over:
				_trigger_tool_at(aim_pos)

	if event is InputEventMouseMotion and right_dragging:
		var mm := event as InputEventMouseMotion
		cam_yaw -= mm.relative.x * 0.005
		cam_pitch = clampf(cam_pitch + mm.relative.y * 0.004, 0.32, 1.32)


func _update_camera_and_aim(dt: float) -> void:
	var pan_spd := 44.0 * dt
	var fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		cam_target += fwd * pan_spd
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		cam_target -= fwd * pan_spd
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		cam_target -= right * pan_spd
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		cam_target += right * pan_spd

	cam_target.x = clampf(cam_target.x, -26.0, 26.0)
	cam_target.z = clampf(cam_target.z, -58.0, 56.0)

	var shake := Vector3.ZERO
	if cam_shake > 0.005:
		shake = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * cam_shake * 1.6
		cam_shake = maxf(0.0, cam_shake - dt * 2.8)

	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch) * cam_dist,
		sin(cam_pitch) * cam_dist,
		cos(cam_yaw) * cos(cam_pitch) * cam_dist
	)
	cam.position = cam_target + offset + shake
	cam.look_at(cam_target, Vector3.UP)

	# Intersect mouse ray with ground plane y = 0
	var mp := get_viewport().get_mouse_position()
	var ro := cam.project_ray_origin(mp)
	var rd := cam.project_ray_normal(mp)
	if absf(rd.y) > 0.001:
		var t_hit := -ro.y / rd.y
		if t_hit > 0.0:
			var hp := ro + rd * t_hit
			aim_pos = Vector3(clampf(hp.x, -road_half + 1.5, road_half - 1.5), 0.0, clampf(hp.z, PLAY_MIN_Z, PLAY_MAX_Z))

	# Update target ring visual
	target_ring.visible = running and not game_over
	target_ring.position = Vector3(aim_pos.x, 0.25, aim_pos.z)
	target_ring.rotation.y += dt * 1.8
	var rad := 4.5
	if TOOLS[current_tool]["kind"] == "build":
		rad = maxf(3.0, float(TOOLS[current_tool]["r"]) if float(TOOLS[current_tool]["r"]) > 0.0 and float(TOOLS[current_tool]["r"]) < 10.0 else 3.2)
	else:
		var rmap := {"tank": 4.5, "airstrike": 13.0, "laser": 8.0, "swords": 15.0, "kaiju": 8.0, "nuke": 22.0}
		rad = float(rmap.get(current_tool, 8.0))
	target_ring.scale = Vector3(rad, 1.0, rad)


func _flash(pos: Vector3, col: Color, energy: float = 18.0, dur: float = 0.26) -> void:
	flash_light.position = pos
	flash_light.light_color = col
	flash_light.light_energy = energy
	flash_life = maxf(flash_life, dur)


func _add_kills(n: int) -> void:
	if n <= 0:
		return
	kills += n
	combo += n
	combo_timer = 3.2
	hud.update_combo(combo)


# ==================== DEFENSE BUILDING ====================
func _can_place(x: float, z: float, spec: Dictionary) -> bool:
	if absf(x) > road_half - 1.8 or z < -54.0 or z > 54.0:
		return false
	for d in defs:
		if absf(x - d["x"]) < float(d["hw"]) + float(spec["hw"]) - 0.35 and absf(z - d["z"]) < float(d["hd"]) + float(spec["hd"]) - 0.35:
			return false
	return true


func _place_defense(type_id: String, x: float, z: float, free: bool = false) -> bool:
	var spec: Dictionary = TOOLS[type_id]
	if not free and (funds < float(spec["cost"]) or not _can_place(x, z, spec)):
		return false
	if not free:
		funds -= float(spec["cost"])
		sfx.play("build", -4.0)

	var root := Node3D.new()
	root.position = Vector3(x, 0.0, z)
	var anim_node: Node3D = null

	match type_id:
		"wall":
			root.add_child(assets.spawn_model("wall_barricade", 1))
		"launchpad":
			anim_node = assets.spawn_model("trap_launchpad", 2)
			root.add_child(anim_node)
		"grinder":
			root.add_child(assets.spawn_model("trap_grinder_base", 2))
			anim_node = assets.spawn_model("trap_grinder_drum", 2)
			anim_node.position.y = 1.05
			root.add_child(anim_node)
		"gatling":
			root.add_child(assets.spawn_model("turret_gatling_base", 2))
			anim_node = assets.spawn_model("turret_gatling_head", 2)
			anim_node.position.y = 1.85
			root.add_child(anim_node)
		"tesla":
			root.add_child(assets.spawn_model("tower_tesla", 2))

	entities_root.add_child(root)
	defs.append({
		"type": type_id, "node": root, "anim_node": anim_node,
		"x": x, "z": z, "hp": float(spec["hp"]), "hw": float(spec["hw"]), "hd": float(spec["hd"]),
		"cd": 0.0, "anim": 0.0, "rot_y": 0.0,
	})
	return true


# ==================== SUPERWEAPON TRIGGERS ====================
func _trigger_tool_at(pos: Vector3) -> void:
	var spec: Dictionary = TOOLS[current_tool]
	if spec["kind"] == "build":
		if not _place_defense(current_tool, pos.x, pos.z, false):
			hud.push_feed("无法部署：资金不足或位置重叠！", Color(1.0, 0.4, 0.4))
		return

	if current_tool == "laser":
		return # Continuous beam handled in _process

	if float(cds[current_tool]) > 0.0 or funds < float(spec["cost"]):
		hud.push_feed("资金不足或武器冷却中！", Color(1.0, 0.42, 0.42))
		return

	funds -= float(spec["cost"])
	cds[current_tool] = float(spec["cd"])

	match current_tool:
		"tank":
			var tn := assets.spawn_model("tank_m1a2", 2)
			tn.position = Vector3(pos.x, 0.0, 56.0)
			entities_root.add_child(tn)
			tanks.append({"node": tn, "x": pos.x, "z": 56.0, "fire_cd": 0.25, "life": 13.0})
			sfx.play("boom", -2.0)
			hud.push_feed("🚜 M1A2 坦克发车！全速碾碎沿途尸海并连发 120mm 高爆炮！", Color(1.0, 0.78, 0.3))
		"airstrike":
			sfx.play("jet", -2.0)
			for j in range(3):
				var jn := assets.spawn_model("fighter_jet", 2)
				jn.scale = Vector3.ONE * 1.35
				var jx := clampf(pos.x + (j - 1) * 10.0, -road_half + 2.0, road_half - 2.0)
				jn.position = Vector3(jx, 26.0, 82.0 + j * 14.0)
				entities_root.add_child(jn)
				jets.append({"node": jn, "x": jx, "z": 82.0 + j * 14.0, "tx": pos.x, "tz": pos.z, "dropped": false})
			hud.push_feed("✈️ 隐身编队超低空俯冲！24 枚巡航导弹地毯洗地！", Color(1.0, 0.62, 0.22))
		"swords":
			sfx.play("swords", -2.0)
			var blades: Array[Dictionary] = []
			for i in range(32):
				var bx := pos.x + randf_range(-13.0, 13.0)
				var bz := pos.z + randf_range(-13.0, 13.0)
				var by := 26.0 + randf() * 34.0
				var sm := MeshInstance3D.new()
				sm.mesh = _sword_mesh
				sm.material_override = _mat_sword
				sm.position = Vector3(bx, by, bz)
				sm.layers = 2
				entities_root.add_child(sm)
				blades.append({"node": sm, "x": bx, "y": by, "z": bz, "hit": false})
			sword_rains.append({"tx": pos.x, "tz": pos.z, "blades": blades, "life": 1.35})
			gore.spawn_lightning_bolt(Vector3(pos.x, 56.0, pos.z), Vector3(pos.x, 0.5, pos.z), Color(0.75, 0.35, 1.0))
			_aoe_blast(pos, 17.0, 620.0, 26.0, Color(0.65, 0.35, 1.0), true, true)
			hud.push_feed("⚔️ 万剑归宗 · 紫霄天雷斩落！地面与空中翼魔全数灰飞烟灭！", Color(0.35, 1.0, 0.72))
		"kaiju":
			var mn := assets.spawn_model("kaiju_mech", 2)
			mn.position = Vector3(pos.x, 58.0, pos.z)
			entities_root.add_child(mn)
			mechs.append({"node": mn, "x": pos.x, "y": 58.0, "z": pos.z, "land": false, "life": 24.0, "breath_cd": 1.6, "breath_t": 0.0, "rot_y": 0.0, "step": 0.0})
			sfx.play("roar", -1.0)
			hud.push_feed("🤖 22 米机械巨兽空投降临！踩爆尸海并释放原子吐息！", Color(0.35, 0.92, 1.0))
		"nuke":
			var warhead := MeshInstance3D.new()
			warhead.mesh = _shell_mesh
			warhead.scale = Vector3(3.2, 5.0, 3.2)
			warhead.material_override = assets.make_emissive_material(Color(1.0, 0.25, 0.15), 7.0)
			warhead.position = Vector3(pos.x, 82.0, pos.z)
			warhead.layers = 2
			entities_root.add_child(warhead)
			nukes.append({"node": warhead, "x": pos.x, "y": 82.0, "z": pos.z})
			hud.push_feed("☢️ 战术核弹已投放！全员隐蔽，准备迎接蘑菇云！", Color(1.0, 0.25, 0.28))


# ==================== ZOMBIE SPAWNING & GORE KILL ====================
func spawn_zombie(ztype: String, x: float, z: float) -> void:
	if zombies.size() >= 380:
		return
	var specs := {
		"walker":   {"model": "zombie_walker", "hp": 80.0,  "spd": randf_range(6.8, 9.2),   "r": 0.65, "dmg": 24.0,  "rw": 14, "y": 0.0, "tint": Color.WHITE},
		"sprinter": {"model": "zombie_walker", "hp": 65.0,  "spd": randf_range(12.5, 15.0), "r": 0.60, "dmg": 32.0,  "rw": 18, "y": 0.0, "tint": Color(1.35, 0.65, 0.65)},
		"boomer":   {"model": "zombie_boomer", "hp": 115.0, "spd": randf_range(5.4, 6.6),   "r": 1.05, "dmg": 42.0,  "rw": 32, "y": 0.0, "tint": Color.WHITE},
		"leaper":   {"model": "zombie_leaper", "hp": 120.0, "spd": randf_range(10.5, 12.4), "r": 0.75, "dmg": 52.0,  "rw": 38, "y": 0.0, "tint": Color.WHITE},
		"ram":      {"model": "zombie_ram",    "hp": 620.0, "spd": randf_range(4.8, 5.6),   "r": 1.55, "dmg": 135.0, "rw": 80, "y": 0.0, "tint": Color.WHITE},
		"bomber":   {"model": "zombie_bomber", "hp": 95.0,  "spd": randf_range(11.2, 12.8), "r": 0.75, "dmg": 240.0, "rw": 45, "y": 0.0, "tint": Color.WHITE},
		"flyer":    {"model": "zombie_flyer",  "hp": 90.0,  "spd": randf_range(11.5, 13.5), "r": 1.0,  "dmg": 36.0,  "rw": 35, "y": randf_range(9.5, 13.5), "tint": Color.WHITE},
	}
	var sp: Dictionary = specs[ztype]
	var n := assets.spawn_model(sp["model"], 2, sp["tint"])
	n.position = Vector3(x, float(sp["y"]), z)
	n.rotation.y = PI # Face South (+Z) toward shelter gate
	entities_root.add_child(n)
	zombies.append({
		"type": ztype, "node": n,
		"x": x, "y": float(sp["y"]), "base_y": float(sp["y"]), "z": z,
		"vel": Vector3.ZERO, "spin": Vector3.ZERO,
		"hp": float(sp["hp"]), "spd": float(sp["spd"]), "r": float(sp["r"]),
		"dmg": float(sp["dmg"]), "rw": int(sp["rw"]),
		"flying": false, "fly_l": 0.0, "atk_cd": randf() * 0.4,
		"jump_y": 0.0, "jump_v": 0.0, "ph": randf() * TAU,
	})


func spawn_mixed_wave(mult: float = 1.0) -> void:
	var rw := road_half * 1.88
	var counts := [
		["walker",   int(52 * mult)],
		["sprinter", int(22 * mult)],
		["boomer",   int(10 * mult)],
		["leaper",   int(10 * mult)],
		["ram",      int(5 * mult)],
		["bomber",   int(7 * mult)],
		["flyer",    int(8 * mult)],
	]
	for c in counts:
		for i in range(int(c[1])):
			spawn_zombie(c[0], randf_range(-rw * 0.5, rw * 0.5), randf_range(-84.0, -50.0))


func _spawn_boss() -> void:
	if not boss.is_empty():
		hud.push_feed("☠ 16 米血肉尸王已在场中肆虐！", Color(1.0, 0.35, 0.35))
		return
	var bn := assets.spawn_model("zombie_boss", 2)
	bn.position = Vector3(0.0, 0.0, -76.0)
	bn.rotation.y = PI
	entities_root.add_child(bn)
	boss = {"node": bn, "x": 0.0, "z": -76.0, "hp": 12000.0, "max_hp": 12000.0}
	sfx.play("roar", 0.0)
	cam_shake = 1.2
	hud.push_feed("🚨 16 米骨肋血肉尸王 BOSS 踏碎大道而来！立即集火轰炸！", Color(1.0, 0.22, 0.25))


func _kill_zombie(zb: Dictionary, launch: Vector3, gibs: int = 3) -> void:
	if zb["flying"]:
		return
	zb["flying"] = true
	zb["fly_l"] = 1.65
	zb["vel"] = launch
	zb["spin"] = Vector3(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0), randf_range(-12.0, 12.0))
	funds += float(zb["rw"])
	blood_vig = minf(1.0, blood_vig + 0.05)

	var p := Vector3(zb["x"], maxf(0.6, zb["y"]), zb["z"])
	gore.spawn_gore_burst(p, gibs, 14.0)
	sfx.play("splat", -10.0, 0.06)

	if zb["type"] == "boomer":
		gore.spawn_acid_pool(p, 4.8, 6.0)
		_aoe_blast(p, 8.5, 220.0, 22.0, Color(0.45, 1.0, 0.22), false, true)
	elif zb["type"] == "bomber":
		_aoe_blast(p, 9.5, 260.0, 24.0, Color(1.0, 0.4, 0.12), true, true)


func _detonate_fuel_tank(ft: Dictionary) -> void:
	if not ft["alive"]:
		return
	ft["alive"] = false
	if is_instance_valid(ft["node"]):
		(ft["node"] as Node).queue_free()
	var p: Vector3 = ft["pos"]
	sfx.play("nuke", -1.0)
	cam_shake = maxf(cam_shake, 1.55)
	_flash(p + Vector3(0.0, 8.0, 0.0), Color(1.0, 0.52, 0.15), 26.0, 0.65)
	gore.spawn_shockwave(p, 28.0, Color(1.0, 0.52, 0.15))
	gore.spawn_crater_decal(p, 16.0)
	_aoe_blast(p, 26.0, 1400.0, 38.0, Color(1.0, 0.45, 0.12), true, true)
	hud.push_feed("💥 机场巨型航空储油罐引爆！连环灭城火海吞噬一切！", Color(1.0, 0.58, 0.18))


func _aoe_blast(center: Vector3, rad: float, dmg: float, force: float, col: Color, hits_air: bool, make_crater: bool) -> int:
	gore.spawn_fireball(center + Vector3(0.0, 1.4, 0.0), clampf(rad * 0.45, 2.5, 14.0), col)
	if make_crater and rad >= 6.0:
		gore.spawn_crater_decal(center, clampf(rad * 0.85, 5.0, 18.0))
	for i in range(mini(12, int(rad * 0.7))):
		gore.spawn_spark(center + Vector3(0.0, 1.2, 0.0), col, force * 0.65)

	# Chain-detonate airport fuel tanks
	for ft in map_builder.fuel_tanks:
		if ft["alive"] and Vector2(ft["pos"].x - center.x, ft["pos"].z - center.z).length() < rad + 4.0:
			ft["hp"] -= dmg
			if ft["hp"] <= 0.0:
				_detonate_fuel_tank(ft)

	var k := 0
	for zb in zombies:
		if zb["flying"]:
			continue
		if zb["type"] == "flyer" and not hits_air:
			continue
		var dx := float(zb["x"]) - center.x
		var dz := float(zb["z"]) - center.z
		var d := sqrt(dx * dx + dz * dz)
		if d < rad + float(zb["r"]):
			zb["hp"] -= dmg
			if zb["hp"] <= 0.0:
				var sc := force / maxf(1.2, d)
				_kill_zombie(zb, Vector3(dx * sc * 0.75, force * 0.8 + randf() * 9.0, dz * sc * 0.75), 3 if rad < 20.0 else 2)
				k += 1

	if not boss.is_empty():
		var bd := Vector2(float(boss["x"]) - center.x, float(boss["z"]) - center.z).length()
		if bd < rad + 5.5:
			boss["hp"] -= dmg
			if float(boss["hp"]) <= 0.0:
				var bp := Vector3(boss["x"], 4.0, boss["z"])
				gore.spawn_gore_burst(bp, 22, 26.0)
				gore.spawn_crater_decal(bp, 14.0)
				gore.spawn_shockwave(bp, 28.0, Color(1.0, 0.25, 0.25))
				(boss["node"] as Node).queue_free()
				boss.clear()
				funds += 1500.0
				k += 40
				sfx.play("nuke", -1.0)
				cam_shake = 1.6
				hud.push_feed("🏆 16 米血肉尸王被炸成漫天碎块！奖励 $1,500！", Color(0.35, 1.0, 0.62))

	_add_kills(k)
	return k


func _spawn_mushroom_cloud(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	var stem := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 5.5
	sc.bottom_radius = 3.2
	sc.height = 24.0
	stem.mesh = sc
	stem.position.y = 12.0
	stem.material_override = assets.make_emissive_material(Color(1.0, 0.45, 0.12), 4.2, 0.88)
	stem.layers = 2

	var cap := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 12.5
	cs.height = 14.0
	cap.mesh = cs
	cap.position.y = 25.0
	cap.material_override = assets.make_emissive_material(Color(1.0, 0.78, 0.28), 5.5, 0.90)
	cap.layers = 2

	var ring := MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 7.5
	rt.outer_radius = 11.2
	ring.mesh = rt
	ring.position.y = 15.5
	ring.material_override = assets.make_emissive_material(Color(1.0, 0.92, 0.68), 3.8, 0.82)
	ring.layers = 2

	root.add_child(stem)
	root.add_child(cap)
	root.add_child(ring)
	entities_root.add_child(root)
	mushrooms.append({"node": root, "life": 4.2, "max_life": 4.2})


# ==================== MAIN FRAME TICK ====================
func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	_update_camera_and_aim(dt)

	if not running or game_over:
		laser_beam.visible = false
		return

	elapsed += dt
	for k in cds.keys():
		if float(cds[k]) > 0.0:
			cds[k] = maxf(0.0, float(cds[k]) - dt)
	if combo_timer > 0.0:
		combo_timer -= dt
		if combo_timer <= 0.0:
			combo = 0
			hud.update_combo(0)
	if nuke_flash > 0.0:
		nuke_flash = maxf(0.0, nuke_flash - dt * 1.45)
	if blood_vig > 0.0:
		blood_vig = maxf(0.0, blood_vig - dt * 0.85)
	if flash_life > 0.0:
		flash_life -= dt
		if flash_life <= 0.0:
			flash_light.light_energy = 0.0

	# Wave Director
	wave_timer -= dt
	if wave_timer <= 0.0:
		wave += 1
		wave_timer = maxf(8.5, 14.5 - float(wave) * 0.45)
		spawn_mixed_wave(1.0 + float(wave) * 0.25)
		hud.push_feed("🩸 第 %d 波狂暴混编血潮袭来！（含攻城锤/跳墙猎手/翼魔）" % wave, Color(1.0, 0.35, 0.38))
		if wave % 3 == 0 and boss.is_empty():
			_spawn_boss()

	# Continuous Orbital Death Star Laser
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		left_holding = false
	var laser_active := current_tool == "laser" and left_holding
	laser_beam.visible = laser_active
	if laser_active:
		laser_beam.position = aim_pos
		laser_beam.rotation.y += dt * 4.5
		if float(cds["laser"]) <= 0.0:
			cds["laser"] = 0.08
			sfx.play("laser", -6.0, 0.08)
			_flash(aim_pos + Vector3(0.0, 6.0, 0.0), Color(0.35, 0.92, 1.0), 16.0, 0.14)
			_aoe_blast(aim_pos, 8.2, 240.0, 20.0, Color(0.35, 0.92, 1.0), true, true)
			cam_shake = maxf(cam_shake, 0.16)

	# Acid pools erode defenses
	for ap in gore.get_acid_pools():
		var apos: Vector3 = ap["pos"]
		for d in defs:
			if Vector2(float(d["x"]) - apos.x, float(d["z"]) - apos.z).length() < float(ap["r"]) + 1.5:
				d["hp"] -= 26.0 * dt

	# Defenses AI & Animations
	for i in range(defs.size() - 1, -1, -1):
		var d := defs[i]
		if float(d["hp"]) <= 0.0:
			var dp := Vector3(d["x"], 1.5, d["z"])
			gore.spawn_fireball(dp, 3.8, Color(1.0, 0.45, 0.12))
			gore.spawn_crater_decal(dp, 5.5)
			sfx.play("boom", -5.0)
			(d["node"] as Node).queue_free()
			defs.remove_at(i)
			continue

		d["cd"] = maxf(0.0, float(d["cd"]) - dt)
		d["anim"] = maxf(0.0, float(d["anim"]) - dt)

		match d["type"]:
			"launchpad":
				if d["anim_node"] != null:
					(d["anim_node"] as Node3D).position.y = sin(float(d["anim"]) * 16.0) * 0.55
				if float(d["cd"]) <= 0.0:
					var flung := 0
					for zb in zombies:
						if not zb["flying"] and zb["type"] != "flyer" and absf(float(zb["x"]) - float(d["x"])) < 3.6 and absf(float(zb["z"]) - float(d["z"])) < 3.6:
							var side_vx := (34.0 if float(zb["x"]) >= 0.0 else -34.0) if map_id == "bridge" else randf_range(-18.0, 18.0)
							_kill_zombie(zb, Vector3(side_vx, 32.0 + randf() * 12.0, -34.0 - randf() * 14.0), 2)
							flung += 1
					if flung > 0:
						d["cd"] = 0.52
						d["anim"] = 0.28
						sfx.play("launchpad", -4.0)
						_add_kills(flung)
			"grinder":
				if d["anim_node"] != null:
					(d["anim_node"] as Node3D).rotation.x += dt * 11.5
				if float(d["cd"]) <= 0.0:
					var chewed := 0
					for zb in zombies:
						if not zb["flying"] and zb["type"] != "flyer" and absf(float(zb["x"]) - float(d["x"])) < 3.5 and absf(float(zb["z"]) - float(d["z"])) < 2.6:
							zb["hp"] -= 130.0
							if float(zb["hp"]) <= 0.0:
								_kill_zombie(zb, Vector3(randf_range(-9.0, 9.0), 14.0, -14.0), 4)
								chewed += 1
					if chewed > 0:
						d["cd"] = 0.14
						sfx.play("grind", -5.0)
						_add_kills(chewed)
			"gatling":
				if float(d["cd"]) <= 0.0:
					var target_pos := Vector3.ZERO
					var best_score := 9999.0
					var target_z: Dictionary = {}
					for zb in zombies:
						if zb["flying"]:
							continue
						var dist := Vector2(float(zb["x"]) - float(d["x"]), float(zb["z"]) - float(d["z"])).length()
						var pri := dist * (0.55 if (zb["type"] == "flyer" or zb["type"] == "bomber") else 1.0)
						if dist < 38.0 and pri < best_score:
							best_score = pri
							target_z = zb
							target_pos = Vector3(zb["x"], float(zb["y"]) + 1.1, zb["z"])
					if target_z.is_empty() and not boss.is_empty():
						target_pos = Vector3(boss["x"], 6.0, boss["z"])
					if target_pos != Vector3.ZERO:
						d["cd"] = 0.11
						var head: Node3D = d["anim_node"]
						var origin := Vector3(d["x"], 2.4, d["z"])
						if head != null and Vector2(target_pos.x - float(d["x"]), target_pos.z - float(d["z"])).length() > 0.15:
							head.look_at(Vector3(target_pos.x, 2.4, target_pos.z), Vector3.UP)
						var dir := (target_pos - origin).normalized()
						var sh := MeshInstance3D.new()
						sh.mesh = _shell_mesh
						sh.material_override = _mat_shell
						sh.position = origin + dir * 2.5
						if absf(dir.y) < 0.99:
							sh.look_at_from_position(sh.position, sh.position + dir, Vector3.UP)
						sh.layers = 2
						entities_root.add_child(sh)
						shells.append({"node": sh, "vel": dir * 88.0, "dmg": 48.0, "cannon": false, "life": 0.72})
						sfx.play("gatling", -10.0, 0.05)
			"tesla":
				if float(d["cd"]) <= 0.0:
					var hits: Array[Dictionary] = []
					for zb in zombies:
						if not zb["flying"] and Vector2(float(zb["x"]) - float(d["x"]), float(zb["z"]) - float(d["z"])).length() < 28.0:
							hits.append(zb)
							if hits.size() >= 6:
								break
					if hits.size() > 0 or not boss.is_empty():
						d["cd"] = 0.72
						sfx.play("tesla", -5.0)
						var from_p := Vector3(d["x"], 6.2, d["z"])
						var zk := 0
						for h in hits:
							var tp := Vector3(h["x"], float(h["y"]) + 1.2, h["z"])
							gore.spawn_lightning_bolt(from_p, tp, Color(0.35, 0.95, 1.0))
							h["hp"] -= 125.0
							if float(h["hp"]) <= 0.0:
								_kill_zombie(h, Vector3(randf_range(-7.0, 7.0), 16.0, -16.0), 3)
								zk += 1
						if not boss.is_empty() and Vector2(float(boss["x"]) - float(d["x"]), float(boss["z"]) - float(d["z"])).length() < 34.0:
							gore.spawn_lightning_bolt(from_p, Vector3(boss["x"], 8.0, boss["z"]), Color(0.35, 0.95, 1.0))
							boss["hp"] -= 140.0
						_add_kills(zk)

	# M1A2 Tanks
	for i in range(tanks.size() - 1, -1, -1):
		var tk := tanks[i]
		tk["life"] -= dt
		tk["z"] -= 15.0 * dt
		(tk["node"] as Node3D).position = Vector3(tk["x"], 0.0, tk["z"])
		var cr := 0
		for zb in zombies:
			if not zb["flying"] and zb["type"] != "flyer" and absf(float(zb["x"]) - float(tk["x"])) < 2.8 and absf(float(zb["z"]) - float(tk["z"])) < 4.2:
				_kill_zombie(zb, Vector3((18.0 if float(zb["x"]) > float(tk["x"]) else -18.0), 14.0, -18.0), 4)
				cr += 1
		_add_kills(cr)
		tk["fire_cd"] -= dt
		if float(tk["fire_cd"]) <= 0.0:
			tk["fire_cd"] = 0.58
			sfx.play("boom", -5.0)
			var sh := MeshInstance3D.new()
			sh.mesh = _shell_mesh
			sh.scale = Vector3(2.0, 2.0, 2.2)
			sh.material_override = _mat_shell
			sh.position = Vector3(tk["x"], 2.1, float(tk["z"]) - 5.2)
			sh.layers = 2
			entities_root.add_child(sh)
			shells.append({"node": sh, "vel": Vector3(0.0, 0.0, -76.0), "dmg": 340.0, "cannon": true, "life": 1.4})
		if float(tk["life"]) <= 0.0 or float(tk["z"]) < -78.0:
			(tk["node"] as Node).queue_free()
			tanks.remove_at(i)

	# Stealth Fighter Jets
	for i in range(jets.size() - 1, -1, -1):
		var j := jets[i]
		j["z"] -= 96.0 * dt
		(j["node"] as Node3D).position = Vector3(j["x"], 26.0, j["z"])
		if not j["dropped"] and float(j["z"]) <= float(j["tz"]) + 28.0:
			j["dropped"] = true
			for k in range(8):
				var mm := MeshInstance3D.new()
				mm.mesh = _shell_mesh
				mm.scale = Vector3(1.8, 1.8, 2.4)
				mm.material_override = _mat_missile
				mm.position = Vector3(float(j["x"]) + randf_range(-2.0, 2.0), 25.0, float(j["z"]))
				mm.layers = 2
				entities_root.add_child(mm)
				var tx := float(j["tx"]) + randf_range(-13.0, 13.0)
				var tz := float(j["tz"]) + randf_range(-16.0, 16.0)
				var dir := (Vector3(tx, 0.0, tz) - mm.position).normalized()
				mm.look_at_from_position(mm.position, mm.position + dir, Vector3.UP)
				missiles.append({"node": mm, "vel": dir * 74.0})
		if float(j["z"]) < -115.0:
			(j["node"] as Node).queue_free()
			jets.remove_at(i)

	# Cruise Missiles
	for i in range(missiles.size() - 1, -1, -1):
		var m := missiles[i]
		var n: Node3D = m["node"]
		n.position += (m["vel"] as Vector3) * dt
		if n.position.y <= 0.5:
			sfx.play("boom", -4.0, 0.06)
			cam_shake = maxf(cam_shake, 0.42)
			_flash(n.position + Vector3(0.0, 4.0, 0.0), Color(1.0, 0.52, 0.15), 14.0, 0.22)
			gore.spawn_shockwave(n.position, 11.0, Color(1.0, 0.5, 0.15))
			_aoe_blast(n.position, 11.0, 400.0, 26.0, Color(1.0, 0.48, 0.12), true, true)
			n.queue_free()
			missiles.remove_at(i)

	# Shells & Bullets
	for i in range(shells.size() - 1, -1, -1):
		var sh := shells[i]
		sh["life"] -= dt
		var n: Node3D = sh["node"]
		n.position += (sh["vel"] as Vector3) * dt
		var hit := false
		for zb in zombies:
			if zb["flying"]:
				continue
			if n.position.distance_to(Vector3(zb["x"], float(zb["y"]) + 1.0, zb["z"])) < float(zb["r"]) + (2.0 if sh["cannon"] else 0.9):
				if sh["cannon"]:
					_aoe_blast(n.position, 7.8, float(sh["dmg"]), 22.0, Color(1.0, 0.55, 0.15), false, true)
				else:
					zb["hp"] -= float(sh["dmg"])
					if float(zb["hp"]) <= 0.0:
						_kill_zombie(zb, Vector3(randf_range(-4.0, 4.0), 8.0, -10.0), 2)
						_add_kills(1)
				hit = true
				break
		if not hit and not boss.is_empty() and n.position.distance_to(Vector3(boss["x"], 6.0, boss["z"])) < 5.2:
			boss["hp"] -= float(sh["dmg"])
			hit = true
		if hit or float(sh["life"]) <= 0.0:
			n.queue_free()
			shells.remove_at(i)

	# Tactical Nukes
	for i in range(nukes.size() - 1, -1, -1):
		var nk := nukes[i]
		nk["y"] -= 54.0 * dt
		(nk["node"] as Node3D).position = Vector3(nk["x"], nk["y"], nk["z"])
		if float(nk["y"]) <= 1.0:
			var np := Vector3(nk["x"], 0.0, nk["z"])
			sfx.play("nuke", 1.0)
			nuke_flash = 1.0
			cam_shake = 2.0
			_flash(np + Vector3(0.0, 18.0, 0.0), Color(1.0, 0.72, 0.28), 36.0, 1.4)
			_spawn_mushroom_cloud(np)
			gore.spawn_shockwave(np, 48.0, Color(1.0, 0.65, 0.22))
			gore.spawn_crater_decal(np, 24.0)
			_aoe_blast(np, 46.0, 3200.0, 46.0, Color(1.0, 0.55, 0.18), true, true)
			(nk["node"] as Node).queue_free()
			nukes.remove_at(i)

	# Mushroom Clouds
	for i in range(mushrooms.size() - 1, -1, -1):
		var mc := mushrooms[i]
		mc["life"] -= dt
		var p := 1.0 - maxf(0.0, float(mc["life"]) / float(mc["max_life"]))
		var sc := 0.25 + pow(p, 0.45) * 1.45
		(mc["node"] as Node3D).scale = Vector3.ONE * sc
		(mc["node"] as Node3D).rotation.y += dt * 0.5
		if float(mc["life"]) <= 0.0:
			(mc["node"] as Node).queue_free()
			mushrooms.remove_at(i)

	# Sword Rains
	for i in range(sword_rains.size() - 1, -1, -1):
		var sr := sword_rains[i]
		sr["life"] -= dt
		for b in sr["blades"]:
			if not b["hit"]:
				b["y"] -= 66.0 * dt
				(b["node"] as Node3D).position.y = maxf(0.5, float(b["y"]))
				if float(b["y"]) <= 0.6:
					b["hit"] = true
					_aoe_blast(Vector3(b["x"], 0.0, b["z"]), 4.2, 220.0, 16.0, Color(0.35, 1.0, 0.68), true, false)
		if float(sr["life"]) <= 0.0:
			for b in sr["blades"]:
				(b["node"] as Node).queue_free()
			sword_rains.remove_at(i)

	# 22m Kaiju Mechs
	for i in range(mechs.size() - 1, -1, -1):
		var m := mechs[i]
		m["life"] -= dt
		var mn: Node3D = m["node"]
		if not m["land"]:
			m["y"] -= 120.0 * dt
			if float(m["y"]) <= 0.0:
				m["y"] = 0.0
				m["land"] = true
				sfx.play("boom", 0.0)
				cam_shake = 1.4
				gore.spawn_shockwave(Vector3(m["x"], 0.0, m["z"]), 26.0, Color(0.35, 0.92, 1.0))
				_aoe_blast(Vector3(m["x"], 0.0, m["z"]), 22.0, 1100.0, 34.0, Color(0.35, 0.92, 1.0), true, true)
			mn.position = Vector3(m["x"], m["y"], m["z"])
		else:
			var tx := float(m["x"])
			var tz := float(m["z"]) - 18.0
			if not boss.is_empty():
				tx = float(boss["x"])
				tz = float(boss["z"])
			else:
				var bd := 52.0
				for zb in zombies:
					if not zb["flying"]:
						var dist := Vector2(float(zb["x"]) - float(m["x"]), float(zb["z"]) - float(m["z"])).length()
						if dist < bd:
							bd = dist
							tx = float(zb["x"])
							tz = float(zb["z"])
			var dir2 := Vector2(tx - float(m["x"]), tz - float(m["z"]))
			if dir2.length() > 8.0:
				var step := dir2.normalized() * 8.0 * dt
				m["x"] = clampf(float(m["x"]) + step.x, -road_half + 3.0, road_half - 3.0)
				m["z"] = clampf(float(m["z"]) + step.y, PLAY_MIN_Z + 10.0, PLAY_MAX_Z - 6.0)
				m["step"] += dt * 4.5
			mn.position = Vector3(m["x"], absf(sin(float(m["step"]))) * 0.85, m["z"])
			if dir2.length() > 0.25:
				mn.look_at(Vector3(tx, mn.position.y, tz), Vector3.UP)

			var st := 0
			for zb in zombies:
				if not zb["flying"] and zb["type"] != "flyer" and Vector2(float(zb["x"]) - float(m["x"]), float(zb["z"]) - float(m["z"])).length() < 6.2 + float(zb["r"]):
					_kill_zombie(zb, Vector3((float(zb["x"]) - float(m["x"])) * 4.0, 16.0, (float(zb["z"]) - float(m["z"])) * 4.0), 2)
					st += 1
			_add_kills(st)

			m["breath_cd"] -= dt
			if float(m["breath_cd"]) <= 0.0:
				m["breath_cd"] = 3.1
				m["breath_t"] = 1.0
				sfx.play("roar", -1.0)
				_flash(mn.position + Vector3(0.0, 12.0, 0.0), Color(0.35, 0.92, 1.0), 20.0, 0.8)
			if float(m["breath_t"]) > 0.0:
				m["breath_t"] -= dt
				var fwd_b := -mn.global_transform.basis.z
				for s in range(1, 6):
					var bp := mn.position + fwd_b * float(s) * 8.0
					gore.spawn_fireball(Vector3(bp.x, 10.0, bp.z), 2.4, Color(0.35, 0.92, 1.0))
					_aoe_blast(Vector3(bp.x, 0.0, bp.z), 6.5, 240.0 * dt * 14.0, 22.0, Color(0.35, 0.92, 1.0), true, false)
		if float(m["life"]) <= 0.0:
			mn.queue_free()
			mechs.remove_at(i)

	# 8 Aggressive Zombie Archetypes AI
	for i in range(zombies.size() - 1, -1, -1):
		var zb := zombies[i]
		var zn: Node3D = zb["node"]
		if zb["flying"]:
			zb["fly_l"] -= dt
			var v: Vector3 = zb["vel"]
			v.y -= 36.0 * dt
			zb["x"] += v.x * dt
			zb["y"] += v.y * dt
			zb["z"] += v.z * dt
			var floor_y := -14.0 if (map_id == "bridge" and absf(float(zb["x"])) > 23.5) else 0.0
			if float(zb["y"]) < floor_y:
				zb["y"] = floor_y
				v.y *= -0.3
				if floor_y == 0.0:
					gore.spawn_blood_decal(Vector3(zb["x"], 0.0, zb["z"]), 2.0)
			zb["vel"] = v
			zn.position = Vector3(zb["x"], zb["y"], zb["z"])
			zn.rotation += (zb["spin"] as Vector3) * dt
			if float(zb["fly_l"]) <= 0.0:
				zn.queue_free()
				zombies.remove_at(i)
			continue

		zb["atk_cd"] = maxf(0.0, float(zb["atk_cd"]) - dt)
		var vx := sin(elapsed * 1.1 + float(zb["ph"])) * 1.4
		var vz := float(zb["spd"])

		if zb["type"] == "flyer":
			zb["x"] = clampf(float(zb["x"]) + vx * dt, -road_half, road_half)
			zb["z"] += vz * dt
			zb["y"] = float(zb["base_y"]) + sin(elapsed * 6.0 + float(zb["ph"])) * 1.2
			zn.position = Vector3(zb["x"], zb["y"], zb["z"])
			zn.rotation.y = atan2(vx, vz) + PI
		else:
			var nx := clampf(float(zb["x"]) + vx * dt, -road_half, road_half)
			var nz := float(zb["z"]) + vz * dt
			var blk: Dictionary = {}
			for d in defs:
				if d["type"] == "launchpad" or d["type"] == "grinder":
					continue
				if absf(nx - float(d["x"])) < float(d["hw"]) + float(zb["r"]) and absf(nz - float(d["z"])) < float(d["hd"]) + float(zb["r"]):
					blk = d
					break

			if not blk.is_empty():
				if zb["type"] == "leaper" and blk["type"] == "wall":
					if float(zb["jump_y"]) <= 0.01 and float(zb["jump_v"]) <= 0.0:
						zb["jump_v"] = 9.5
					zb["x"] = nx
					zb["z"] = nz
				elif zb["type"] == "bomber":
					blk["hp"] -= float(zb["dmg"])
					sfx.play("boom", -2.0)
					cam_shake = maxf(cam_shake, 0.45)
					blood_vig = maxf(blood_vig, 0.42)
					_kill_zombie(zb, Vector3(0.0, 18.0, -10.0), 5)
					continue
				elif float(zb["atk_cd"]) <= 0.0:
					zb["atk_cd"] = 0.72
					blk["hp"] -= float(zb["dmg"])
			else:
				zb["x"] = nx
				zb["z"] = nz

			if float(zb["jump_y"]) > 0.0 or float(zb["jump_v"]) > 0.0:
				zb["jump_y"] += float(zb["jump_v"]) * dt
				zb["jump_v"] -= 24.0 * dt
				if float(zb["jump_y"]) < 0.0:
					zb["jump_y"] = 0.0
					zb["jump_v"] = 0.0

			var bob := absf(sin(elapsed * (15.0 if zb["type"] == "sprinter" else 10.0) + float(zb["ph"]))) * 0.18
			zb["y"] = float(zb["jump_y"])
			zn.position = Vector3(zb["x"], float(zb["y"]) + bob, zb["z"])
			zn.rotation.y = atan2(vx, vz) + PI
			zn.rotation.z = sin(elapsed * 9.0 + float(zb["ph"])) * 0.08

		if float(zb["z"]) >= GATE_Z - 3.2:
			zb["z"] = GATE_Z - 3.2
			if float(zb["atk_cd"]) <= 0.0:
				zb["atk_cd"] = 0.75
				gate_hp -= float(zb["dmg"]) * 0.55
				cam_shake = maxf(cam_shake, 0.18)
				blood_vig = maxf(blood_vig, 0.42)
				if gate_hp <= 0.0:
					gate_hp = 0.0
					game_over = true
					hud.show_gameover("你在第 %d 波血腥狂潮中累计碎尸击杀 %d 只高危丧尸！" % [wave, kills])

	# 16m Colossus Boss AI
	if not boss.is_empty():
		if float(boss["hp"]) <= 0.0:
			var bp := Vector3(boss["x"], 4.0, boss["z"])
			gore.spawn_gore_burst(bp, 22, 26.0)
			gore.spawn_crater_decal(bp, 14.0)
			gore.spawn_shockwave(bp, 28.0, Color(1.0, 0.25, 0.25))
			(boss["node"] as Node).queue_free()
			boss.clear()
			funds += 1500.0
			_add_kills(40)
			sfx.play("nuke", -1.0)
			cam_shake = 1.6
			hud.push_feed("🏆 16 米血肉尸王被彻底粉碎！奖励 $1,500！", Color(0.35, 1.0, 0.62))
		else:
			boss["z"] += 4.2 * dt
			var bn: Node3D = boss["node"]
			bn.position = Vector3(boss["x"], absf(sin(elapsed * 3.2)) * 0.85, boss["z"])
			for d in defs:
				if Vector2(float(d["x"]) - float(boss["x"]), float(d["z"]) - float(boss["z"])).length() < 6.0:
					d["hp"] -= 180.0 * dt
			if float(boss["z"]) >= GATE_Z - 5.5:
				boss["z"] = GATE_Z - 5.5
				gate_hp -= 85.0 * dt
				blood_vig = maxf(blood_vig, 0.65)
				if gate_hp <= 0.0:
					gate_hp = 0.0
					game_over = true
					hud.show_gameover("16 米血肉尸王踏平了防线！第 %d 波累计碎尸击杀 %d 只！" % [wave, kills])

	gore.update_fx(dt, map_id)

	# Sync HUD
	hud.update_stats(
		gate_hp / gate_max * 100.0,
		wave,
		int(funds),
		zombies.size() + (0 if boss.is_empty() else 1),
		kills,
		gore.decal_count,
		Engine.get_frames_per_second()
	)
	hud.update_cooldowns(cds, MAX_CDS)
	hud.update_boss(not boss.is_empty(), float(boss.get("hp", 0.0)), float(boss.get("max_hp", 12000.0)))
	hud.update_screen_fx(blood_vig, nuke_flash)

class_name HUDController
extends CanvasLayer

signal start_requested
signal restart_requested
signal map_selected(map_id: String)
signal tool_selected(tool_id: String)
signal spawn_horde_requested
signal spawn_boss_requested

var gate_bar: ProgressBar
var gate_lbl: Label
var wave_lbl: Label
var funds_lbl: Label
var swarm_lbl: Label
var kills_lbl: Label
var decal_lbl: Label
var fps_lbl: Label
var tip_lbl: Label

var boss_box: PanelContainer
var boss_bar: ProgressBar
var boss_lbl: Label

var combo_box: VBoxContainer
var combo_num: Label
var combo_rank: Label

var feed_box: VBoxContainer
var nuke_flash_rect: ColorRect
var blood_vig_rect: ColorRect

var start_overlay: ColorRect
var gameover_overlay: ColorRect
var gameover_summary: Label

var _tool_buttons: Dictionary = {}
var _tool_cd_bars: Dictionary = {}
var _map_buttons: Dictionary = {}

const TOOL_ORDER := [
	["wall", "1", "防爆墙", "$60", false],
	["launchpad", "2", "弹射板", "$120", false],
	["grinder", "3", "绞肉机", "$180", false],
	["gatling", "4", "防空加特林", "$220", false],
	["tesla", "5", "特斯拉电塔", "$320", false],
	["tank", "Q", "M1A2坦克", "$200", true],
	["airstrike", "E", "隐身空袭", "$180", true],
	["laser", "R", "死星激光", "按住拖烧", true],
	["swords", "F", "万剑天雷", "$160", true],
	["kaiju", "T", "22m巨兽", "$380", true],
	["nuke", "G", "核弹NUKE", "$450", true],
]


func _ready() -> void:
	layer = 10
	_build_overlays()
	_build_hud()


func _make_panel_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _build_overlays() -> void:
	blood_vig_rect = ColorRect.new()
	blood_vig_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	blood_vig_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blood_vig_rect.color = Color(0.75, 0.02, 0.04, 0.0)
	add_child(blood_vig_rect)

	nuke_flash_rect = ColorRect.new()
	nuke_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	nuke_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nuke_flash_rect.color = Color(1.0, 0.96, 0.85, 0.0)
	add_child(nuke_flash_rect)


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# === TOP BAR ===
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 12
	top_bar.offset_bottom = 72
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)

	# Gate HP card
	var gate_panel := PanelContainer.new()
	gate_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.1, 0.86), Color(0.95, 0.65, 0.2, 0.35)))
	var gbox := VBoxContainer.new()
	var ghead := HBoxContainer.new()
	var gtitle := Label.new()
	gtitle.text = "庇护所防线"
	gtitle.add_theme_font_size_override("font_size", 12)
	gate_lbl = Label.new()
	gate_lbl.text = "100%"
	gate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gate_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ghead.add_child(gtitle)
	ghead.add_child(gate_lbl)
	gate_bar = ProgressBar.new()
	gate_bar.custom_minimum_size = Vector2(180, 12)
	gate_bar.max_value = 100.0
	gate_bar.value = 100.0
	gate_bar.show_percentage = false
	gbox.add_child(ghead)
	gbox.add_child(gate_bar)
	gate_panel.add_child(gbox)
	top_bar.add_child(gate_panel)

	# Telemetry chips
	wave_lbl = _add_stat_chip(top_bar, "WAVE 1", Color(0.96, 0.72, 0.22))
	funds_lbl = _add_stat_chip(top_bar, "$2,800", Color(0.28, 0.92, 0.56))
	swarm_lbl = _add_stat_chip(top_bar, "尸潮 0", Color(1.0, 0.35, 0.38))
	kills_lbl = _add_stat_chip(top_bar, "击杀 0", Color(0.92, 0.96, 1.0))
	decal_lbl = _add_stat_chip(top_bar, "血泊 0", Color(0.96, 0.35, 0.42))
	fps_lbl = _add_stat_chip(top_bar, "60 FPS", Color(0.35, 0.88, 1.0))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer)

	# 3-Map Switcher
	var map_panel := PanelContainer.new()
	map_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.1, 0.86), Color(0.4, 0.75, 1.0, 0.3)))
	var mbox := HBoxContainer.new()
	mbox.add_theme_constant_override("separation", 6)
	for entry in [["city", "🏙 都市大道"], ["bridge", "🌉 跨海大桥"], ["airport", "✈️ 末日机场"]]:
		var btn := Button.new()
		btn.text = entry[1]
		btn.pressed.connect(func(): map_selected.emit(entry[0]))
		mbox.add_child(btn)
		_map_buttons[entry[0]] = btn
	map_panel.add_child(mbox)
	top_bar.add_child(map_panel)

	# Horde + Boss buttons
	var b_horde := Button.new()
	b_horde.text = "🧟 +180 血潮"
	b_horde.pressed.connect(func(): spawn_horde_requested.emit())
	top_bar.add_child(b_horde)

	var b_boss := Button.new()
	b_boss.text = "☠ 16m 尸王"
	b_boss.pressed.connect(func(): spawn_boss_requested.emit())
	top_bar.add_child(b_boss)

	# === BOSS BAR ===
	boss_box = PanelContainer.new()
	boss_box.visible = false
	boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_box.offset_left = -240
	boss_box.offset_right = 240
	boss_box.offset_top = 82
	boss_box.offset_bottom = 132
	boss_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.03, 0.04, 0.92), Color(1.0, 0.22, 0.25, 0.75)))
	var bb := VBoxContainer.new()
	boss_lbl = Label.new()
	boss_lbl.text = "☠ 16m 骨肋血肉尸王 TITAN — 100%"
	boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.65))
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(450, 14)
	boss_bar.max_value = 100.0
	boss_bar.value = 100.0
	boss_bar.show_percentage = false
	bb.add_child(boss_lbl)
	bb.add_child(boss_bar)
	boss_box.add_child(bb)
	root.add_child(boss_box)

	# === COMBO BOX ===
	combo_box = VBoxContainer.new()
	combo_box.visible = false
	combo_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	combo_box.offset_left = -240
	combo_box.offset_right = -20
	combo_box.offset_top = 90
	combo_box.offset_bottom = 170
	combo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_num = Label.new()
	combo_num.text = "x0"
	combo_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_num.add_theme_font_size_override("font_size", 42)
	combo_num.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	combo_rank = Label.new()
	combo_rank.text = "MULTI KILL"
	combo_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	combo_rank.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	combo_box.add_child(combo_num)
	combo_box.add_child(combo_rank)
	root.add_child(combo_box)

	# === FEED LOG ===
	feed_box = VBoxContainer.new()
	feed_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	feed_box.offset_left = 16
	feed_box.offset_top = 86
	feed_box.offset_right = 460
	feed_box.offset_bottom = 260
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed_box)

	# === BOTTOM TACTICAL DOCK ===
	var dock_wrap := VBoxContainer.new()
	dock_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock_wrap.offset_left = -640
	dock_wrap.offset_right = 640
	dock_wrap.offset_top = -126
	dock_wrap.offset_bottom = -12
	dock_wrap.alignment = BoxContainer.ALIGNMENT_END
	dock_wrap.add_theme_constant_override("separation", 6)
	root.add_child(dock_wrap)

	tip_lbl = Label.new()
	tip_lbl.text = "左键部署防线或召唤大招 · 右键拖拽旋转视角 · WASD 移动 · 滚轮缩放"
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.add_theme_font_size_override("font_size", 13)
	tip_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.65))
	dock_wrap.add_child(tip_lbl)

	var dock_panel := PanelContainer.new()
	dock_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.1, 0.90), Color(1.0, 1.0, 1.0, 0.18), 14))
	var dock_row := HBoxContainer.new()
	dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_theme_constant_override("separation", 6)

	for item in TOOL_ORDER:
		var tid: String = item[0]
		var hotkey: String = item[1]
		var title: String = item[2]
		var cost: String = item[3]
		var is_super: bool = item[4]

		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(102, 72)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(102, 64)
		btn.text = "[%s] %s\n%s" % [hotkey, title, cost]
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func(): tool_selected.emit(tid))
		v.add_child(btn)

		var cd := ProgressBar.new()
		cd.custom_minimum_size = Vector2(102, 5)
		cd.max_value = 100.0
		cd.value = 0.0
		cd.show_percentage = false
		cd.visible = is_super
		v.add_child(cd)

		dock_row.add_child(v)
		_tool_buttons[tid] = btn
		_tool_cd_bars[tid] = cd

	dock_panel.add_child(dock_row)
	dock_wrap.add_child(dock_panel)

	# === START OVERLAY ===
	start_overlay = ColorRect.new()
	start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_overlay.color = Color(0.03, 0.04, 0.07, 0.82)
	add_child(start_overlay)

	var scenter := CenterContainer.new()
	scenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_overlay.add_child(scenter)

	var scard := PanelContainer.new()
	scard.custom_minimum_size = Vector2(680, 340)
	scard.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.96), Color(1.0, 0.25, 0.25, 0.55), 18))
	var sv := VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 14)

	var stitle := Label.new()
	stitle.text = "DEADLOCK CITY DEFENSE 3D"
	stitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stitle.add_theme_font_size_override("font_size", 36)
	stitle.add_theme_color_override("font_color", Color(1.0, 0.78, 0.3))

	var ssub := Label.new()
	ssub.text = "Godot 4 Forward+ 写实城防血腥蹂躏 · 23 套 Blender PBR 高模 + 512px 真实法线贴图\n8 种高攻拆线丧尸 · 原生 Decal 湿润血泊与余烬弹坑 · 3 张大地图实时切换"
	ssub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ssub.add_theme_font_size_override("font_size", 15)
	ssub.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))

	var sbtn := Button.new()
	sbtn.text = "🔥 进入战场 · 开始血腥蹂躏"
	sbtn.custom_minimum_size = Vector2(300, 56)
	sbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sbtn.add_theme_font_size_override("font_size", 20)
	sbtn.pressed.connect(func():
		start_overlay.visible = false
		start_requested.emit()
	)

	sv.add_child(stitle)
	sv.add_child(ssub)
	sv.add_child(sbtn)
	scard.add_child(sv)
	scenter.add_child(scard)

	# === GAME OVER OVERLAY ===
	gameover_overlay = ColorRect.new()
	gameover_overlay.visible = false
	gameover_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	gameover_overlay.color = Color(0.10, 0.02, 0.03, 0.85)
	add_child(gameover_overlay)

	var gcenter := CenterContainer.new()
	gcenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	gameover_overlay.add_child(gcenter)

	var gcard := PanelContainer.new()
	gcard.custom_minimum_size = Vector2(560, 260)
	gcard.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.03, 0.04, 0.96), Color(1.0, 0.25, 0.25, 0.75), 18))
	var gv := VBoxContainer.new()
	gv.alignment = BoxContainer.ALIGNMENT_CENTER
	gv.add_theme_constant_override("separation", 16)

	var ghead_lbl := Label.new()
	ghead_lbl.text = "☠ 城市防线已沦陷"
	ghead_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghead_lbl.add_theme_font_size_override("font_size", 32)
	ghead_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))

	gameover_summary = Label.new()
	gameover_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gameover_summary.add_theme_font_size_override("font_size", 16)

	var rbtn := Button.new()
	rbtn.text = "重新部署防线"
	rbtn.custom_minimum_size = Vector2(240, 50)
	rbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rbtn.add_theme_font_size_override("font_size", 18)
	rbtn.pressed.connect(func():
		gameover_overlay.visible = false
		restart_requested.emit()
	)

	gv.add_child(ghead_lbl)
	gv.add_child(gameover_summary)
	gv.add_child(rbtn)
	gcard.add_child(gv)
	gcenter.add_child(gcard)


func _add_stat_chip(parent: HBoxContainer, txt: String, col: Color) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.1, 0.86), Color(1.0, 1.0, 1.0, 0.14)))
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	parent.add_child(p)
	return l


func push_feed(msg: String, col: Color = Color(1.0, 0.82, 0.35)) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.1, 0.84), col, 8))
	var l := Label.new()
	l.text = msg
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	feed_box.add_child(p)
	feed_box.move_child(p, 0)
	while feed_box.get_child_count() > 4:
		feed_box.get_child(feed_box.get_child_count() - 1).queue_free()


func highlight_tool(tid: String, tip: String) -> void:
	tip_lbl.text = tip
	for k in _tool_buttons.keys():
		var b: Button = _tool_buttons[k]
		b.modulate = Color(1.35, 1.15, 0.72) if k == tid else Color.WHITE


func highlight_map(mid: String) -> void:
	for k in _map_buttons.keys():
		var b: Button = _map_buttons[k]
		b.modulate = Color(0.65, 1.25, 1.35) if k == mid else Color.WHITE


func update_stats(gate_pct: float, wave: int, funds: int, swarm: int, kills: int, decals: int, fps: int) -> void:
	gate_bar.value = gate_pct
	gate_lbl.text = "%d%%" % int(round(gate_pct))
	wave_lbl.text = "WAVE %d" % wave
	funds_lbl.text = "$%d" % funds
	swarm_lbl.text = "尸潮 %d" % swarm
	kills_lbl.text = "击杀 %d" % kills
	decal_lbl.text = "血泊 %d" % decals
	fps_lbl.text = "%d FPS" % fps


func update_cooldowns(cds: Dictionary, max_cds: Dictionary) -> void:
	for k in cds.keys():
		if _tool_cd_bars.has(k) and max_cds.has(k) and float(max_cds[k]) > 0.0:
			var bar: ProgressBar = _tool_cd_bars[k]
			bar.value = clampf(float(cds[k]) / float(max_cds[k]) * 100.0, 0.0, 100.0)


func update_combo(combo: int) -> void:
	if combo <= 0:
		combo_box.visible = false
		return
	combo_box.visible = true
	combo_num.text = "x%d" % combo
	if combo >= 500:
		combo_rank.text = "☢️ SLAUGHTER GOD!!"
	elif combo >= 220:
		combo_rank.text = "🩸 BLOODBATH!!"
	elif combo >= 90:
		combo_rank.text = "🔥 CARNAGE!!"
	elif combo >= 30:
		combo_rank.text = "💥 BRUTAL!"
	else:
		combo_rank.text = "MULTI KILL"


func update_boss(alive: bool, hp: float, max_hp: float) -> void:
	boss_box.visible = alive
	if alive:
		var pct := maxf(0.0, hp / max_hp * 100.0)
		boss_bar.value = pct
		boss_lbl.text = "☠ 16m 骨肋血肉尸王 TITAN — %d%% (%d)" % [int(round(pct)), int(ceil(maxf(0.0, hp)))]


func update_screen_fx(blood_alpha: float, nuke_alpha: float) -> void:
	blood_vig_rect.color.a = clampf(blood_alpha * 0.42, 0.0, 0.55)
	nuke_flash_rect.color.a = clampf(nuke_alpha, 0.0, 0.95)


func show_gameover(summary: String) -> void:
	gameover_summary.text = summary
	gameover_overlay.visible = true

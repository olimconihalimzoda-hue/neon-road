extends Node3D
# Неоновая трасса v2: звук, дороги, миссии, бонусы, гараж, турбо-апгрейд

const SAVE_PATH := "user://neon_save.json"
const OLD_SAVE_PATH := "user://record.save"
const SEGMENT := 14.0
const ROWS := 24
const LANES := [-4.5, -1.5, 1.5, 4.5]
const TRAFFIC_COUNT := 10
const PICKUP_COUNT := 6
const TRAFFIC_SPEED := 17.0
const MIN_SPEED := 24.0
const STREAKS := 14
const MODEL_SCALE := 1.3
const TEX_FILES := ["", "car_tex_yellow", "car_tex_cyan", "car_tex_purple"]
const RECOLOR_KINDS := ["sedan", "hatch", "suv", "suvl", "sport", "van", "truck"]
const DIFF_NAMES := ["Лёгкий", "Средний", "Сложный", "Эксперт"]
const DIFF_OPP := [44.0, 49.0, 54.0, 59.0]
const DIFF_GAP := [1.25, 1.0, 0.85, 0.72]
const DIFF_REWARD := [1.0, 1.5, 2.0, 3.0]
const PRIZES := [300, 200, 150, 100, 60, 40]
const TRACK_PARAMS := [
	[300.0, 190.0, 0.22, 0.12, 0.0],
	[320.0, 170.0, 0.18, 0.15, 1.0],
	[330.0, 200.0, 0.15, 0.2, 2.0],
	[290.0, 210.0, 0.25, 0.1, 0.5],
	[310.0, 180.0, 0.2, 0.18, 1.5],
]
const TRACK_W := 6.5
const LAPS := 3
const OPP_COUNT := 5
const GRID_MODELS := ["race", "sedan-sports", "hatchback-sports", "race-future"]


class MiniMap extends Control:
	var pts := PackedVector2Array()
	var dots: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		if pts.size() > 1:
			draw_polyline(pts, Color(1, 1, 1, 0.85), 4.0, true)
		for d in dots:
			draw_circle(d[0], 7.0, d[1])


var save: Dictionary = {
	"record": 0, "coins": 0, "mission": 0,
	"owned": [true, false, false, false],
	"car": 0, "turbo": 1, "theme": 0, "sound": true, "hq": true, "mode": "endless", "diff": 1, "best": {},
}

var THEMES: Array = []
var CARS: Array = []
var VEHICLES: Dictionary = {}
var TRAFFIC_KINDS: Array = []
var PICK_KINDS: Array = []

# мир
var env: Environment
var sun_light: DirectionalLight3D
var road_mi: MeshInstance3D
var edge_l: MeshInstance3D
var edge_r: MeshInstance3D
var ground_mi: MeshInstance3D
var water_mi: MeshInstance3D
var sun_disc: MeshInstance3D
var stars_mi: MultiMeshInstance3D
var bg_root: Node3D
var snow: GPUParticles3D
var camera: Camera3D
var player: Node3D
var player_wheels: Array = []
var shield_mi: MeshInstance3D
var head_spot: SpotLight3D
var scenery: Array = []
var traffic: Array = []
var pickups: Array = []
var streaks: Array = []
var M: Dictionary = {}
var pal_build: Array = []
var pal_glow: Array = []
var night_mode := true
var player_w := 1.8
var player_l := 3.8
var flames: Array = []
var burst: GPUParticles3D
var tex_mats: Dictionary = {}
var showroom := true
var showroom_t := 0.0
var career_on := false
var track_root: Node3D
var tr_pts := PackedVector3Array()
var tr_tan := PackedVector3Array()
var tr_curv := PackedFloat32Array()
var tr_len := 0.0
var tr_ds := 4.0
var tr_n := 0
var tr_theme := -1
var mini_min := Vector2.ZERO
var mini_sc := 0.3
var opps: Array = []
var fin_count := 0
var p_s := 0.0
var p_d := 0.0
var cd_t := 0.0
var race_t := 0.0
var fin_t := 0.0
var fin_title := ""
var fin_result := ""
var lap_best := 0.0
var lap_start_t := 0.0
var last_lap := 1
var bump_t := 0.0
var wall_t := 0.0
var disc_off := Vector3.ZERO
var mini: MiniMap
var race_lbl: Label
var time_lbl: Label
var mode_btn: Button
var diff_btn: Button

# состояние игры
var running := false
var speed := 0.0
var nitro := 100.0
var nitro_max := 100.0
var nitro_use := 30.0
var nitro_regen := 6.0
var score := 0.0
var coins_run := 0
var shield_t := 0.0
var x2_t := 0.0
var mega_t := 0.0
var invuln_t := 0.0
var crash_t := 0.0
var shake := 0.0
var boosting := false
var steer_vis := 0.0
var view_car := 0
var toast_t := 0.0

# миссии
var m_type := "overtake"
var m_target := 8.0
var m_prog := 0.0
var m_text := ""
var m_reward := 60

# интерфейс
var root_ui: Control
var hud: Control
var info: Label
var nitro_bar: ProgressBar
var bonus_lbl: Label
var mission_lbl: Label
var coins_lbl: Label
var toast: Label
var flash: ColorRect
var menu_root: Control
var tab_panels: Dictionary = {}
var nav_buttons: Dictionary = {}
var cur_tab := "home"
var coins_chip: Label
var title_lbl: Label
var result_lbl: Label
var home_stats: Label
var track_lbl: Label
var garage_name: Label
var garage_bars: Array = []
var car_btn: Button
var up_bar: ProgressBar
var up_lvl_lbl: Label
var up_info: Label
var turbo_btn: Button
var track_btns: Array = []
var snd_btn: Button
var gfx_btn: Button
var menu_msg: Label
var buttons := {}

# звук
var sounds: Dictionary = {}
var engine_p: AudioStreamPlayer
var wind_p: AudioStreamPlayer
var music_p: AudioStreamPlayer
var sfx_pool: Array = []
var sfx_idx := 0
var audio_ready := false


func _ready() -> void:
	randomize()
	_init_data()
	_load_save()
	_recalc_turbo()
	view_car = int(save.car)
	_build_world()
	_build_ui()
	_apply_theme(int(save.theme))
	_build_player(view_car)
	_show_menu("")
	await get_tree().process_frame
	_setup_audio()


# ---------------------------------------------------------------- данные

func _init_data() -> void:
	THEMES = [
		{
			"name": "Неоновый город · ночь", "kind": "city", "night": true, "stars": true, "water": false, "snow": false,
			"sky_top": Color(0.01, 0.0, 0.07), "sky_hor": Color(0.30, 0.06, 0.38),
			"fog": Color(0.12, 0.04, 0.2), "fog_d": 0.011,
			"ground": Color(0.03, 0.03, 0.05), "road": Color(0.07, 0.07, 0.1),
			"edge_a": Color(0.0, 0.9, 1.0), "edge_b": Color(1.0, 0.1, 0.7), "edge_e": 2.5,
			"line": Color(0.8, 0.8, 0.95), "lamp": Color(1.0, 0.8, 0.5),
			"sun_col": Color(0.5, 0.55, 1.0), "sun_e": 0.8, "sun_rot": Vector3(-50, 30, 0),
			"disc_col": Color(0.8, 0.88, 1.0), "disc_pos": Vector3(-90, 75, -360), "disc_r": 14.0,
			"amb": Color(0.35, 0.4, 0.7), "amb_e": 0.8,
			"build": [Color(0.04, 0.04, 0.1), Color(0.06, 0.05, 0.14), Color(0.05, 0.07, 0.12)],
			"glow": [Color(0.0, 0.9, 1.0), Color(1.0, 0.2, 0.7), Color(1.0, 0.85, 0.3), Color(0.5, 0.3, 1.0)], "glow_e": 2.0,
			"bg": Color(0.03, 0.02, 0.08),
		},
		{
			"name": "Город · солнечный день", "kind": "city", "night": false, "stars": false, "water": false, "snow": false,
			"sky_top": Color(0.2, 0.45, 0.9), "sky_hor": Color(0.78, 0.9, 1.0),
			"fog": Color(0.78, 0.89, 0.99), "fog_d": 0.007,
			"ground": Color(0.35, 0.37, 0.4), "road": Color(0.2, 0.2, 0.22),
			"edge_a": Color(0.95, 0.95, 0.95), "edge_b": Color(1.0, 0.8, 0.1), "edge_e": 0.5,
			"line": Color(0.95, 0.95, 0.95), "lamp": Color(0.9, 0.9, 0.85),
			"sun_col": Color(1.0, 0.95, 0.85), "sun_e": 1.2, "sun_rot": Vector3(-55, -30, 0),
			"disc_col": Color(1.0, 0.98, 0.85), "disc_pos": Vector3(60, 130, -380), "disc_r": 18.0,
			"amb": Color(0.75, 0.82, 0.95), "amb_e": 0.9,
			"build": [Color(0.7, 0.72, 0.78), Color(0.82, 0.78, 0.72), Color(0.6, 0.65, 0.72), Color(0.75, 0.6, 0.55)],
			"glow": [Color(0.35, 0.55, 0.75), Color(0.3, 0.5, 0.7), Color(0.4, 0.6, 0.8)], "glow_e": 0.0,
			"bg": Color(0.55, 0.62, 0.72),
		},
		{
			"name": "Пустыня · день", "kind": "desert", "night": false, "stars": false, "water": false, "snow": false,
			"sky_top": Color(0.2, 0.45, 0.85), "sky_hor": Color(0.95, 0.85, 0.65),
			"fog": Color(0.93, 0.8, 0.6), "fog_d": 0.007,
			"ground": Color(0.85, 0.65, 0.35), "road": Color(0.25, 0.23, 0.22),
			"edge_a": Color(0.9, 0.3, 0.1), "edge_b": Color(0.95, 0.95, 0.95), "edge_e": 0.4,
			"line": Color(0.95, 0.9, 0.7), "lamp": Color(0.9, 0.9, 0.8),
			"sun_col": Color(1.0, 0.9, 0.7), "sun_e": 1.3, "sun_rot": Vector3(-45, 20, 0),
			"disc_col": Color(1.0, 0.95, 0.8), "disc_pos": Vector3(-40, 110, -380), "disc_r": 20.0,
			"amb": Color(0.9, 0.75, 0.55), "amb_e": 0.9,
			"build": [Color(0.65, 0.38, 0.2), Color(0.7, 0.45, 0.25), Color(0.55, 0.32, 0.18)],
			"glow": [Color(0.5, 0.3, 0.2)], "glow_e": 0.0,
			"bg": Color(0.7, 0.42, 0.25),
		},
		{
			"name": "Закат · побережье", "kind": "beach", "night": false, "stars": false, "water": true, "snow": false,
			"sky_top": Color(0.2, 0.12, 0.45), "sky_hor": Color(1.0, 0.5, 0.25),
			"fog": Color(0.95, 0.45, 0.3), "fog_d": 0.008,
			"ground": Color(0.9, 0.75, 0.5), "road": Color(0.18, 0.16, 0.2),
			"edge_a": Color(1.0, 0.5, 0.2), "edge_b": Color(1.0, 0.2, 0.5), "edge_e": 1.5,
			"line": Color(1.0, 0.9, 0.8), "lamp": Color(1.0, 0.7, 0.4),
			"sun_col": Color(1.0, 0.55, 0.3), "sun_e": 1.1, "sun_rot": Vector3(-12, 40, 0),
			"disc_col": Color(1.0, 0.72, 0.35), "disc_pos": Vector3(20, 26, -380), "disc_r": 30.0,
			"amb": Color(0.9, 0.55, 0.5), "amb_e": 0.8,
			"build": [Color(0.5, 0.3, 0.3)],
			"glow": [Color(0.6, 0.4, 0.3)], "glow_e": 0.0,
			"bg": Color(0.35, 0.18, 0.3),
		},
		{
			"name": "Зима · ночной лес", "kind": "forest", "night": true, "stars": true, "water": false, "snow": true,
			"sky_top": Color(0.0, 0.02, 0.1), "sky_hor": Color(0.15, 0.25, 0.45),
			"fog": Color(0.1, 0.16, 0.3), "fog_d": 0.01,
			"ground": Color(0.8, 0.86, 1.0), "road": Color(0.12, 0.13, 0.17),
			"edge_a": Color(0.5, 0.8, 1.0), "edge_b": Color(1.0, 1.0, 1.0), "edge_e": 2.0,
			"line": Color(0.9, 0.95, 1.0), "lamp": Color(1.0, 0.85, 0.55),
			"sun_col": Color(0.6, 0.7, 1.0), "sun_e": 0.7, "sun_rot": Vector3(-50, -30, 0),
			"disc_col": Color(0.9, 0.95, 1.0), "disc_pos": Vector3(70, 85, -360), "disc_r": 12.0,
			"amb": Color(0.4, 0.5, 0.8), "amb_e": 1.0,
			"build": [Color(0.3, 0.35, 0.45)],
			"glow": [Color(0.5, 0.6, 0.8)], "glow_e": 0.0,
			"bg": Color(0.35, 0.45, 0.65),
		},
	]

	CARS = [
		{"name": "Оранж (формула)", "color": Color(1.0, 0.45, 0.0), "price": 0, "top": 0.0, "steer": 11.0, "acc": 22.0, "model": "race", "tex": 0, "w": 1.56, "l": 3.33},
		{"name": "Жёлтый спорт", "color": Color(1.0, 0.85, 0.05), "price": 500, "top": 4.0, "steer": 11.5, "acc": 26.0, "model": "sedan-sports", "tex": 1, "w": 1.7, "l": 3.3},
		{"name": "Голубое купе", "color": Color(0.1, 0.8, 1.0), "price": 900, "top": 3.0, "steer": 14.0, "acc": 24.0, "model": "hatchback-sports", "tex": 2, "w": 1.7, "l": 3.7},
		{"name": "Гиперкар", "color": Color(0.7, 0.2, 1.0), "price": 1800, "top": 9.0, "steer": 13.0, "acc": 32.0, "model": "race-future", "tex": 3, "w": 1.56, "l": 3.46},
	]

	VEHICLES = {
		"sedan": {"model": "sedan", "w": 1.95, "l": 3.3},
		"hatch": {"model": "hatchback-sports", "w": 1.7, "l": 3.7},
		"suv": {"model": "suv", "w": 1.95, "l": 3.3},
		"suvl": {"model": "suv-luxury", "w": 1.95, "l": 3.7},
		"van": {"model": "van", "w": 1.95, "l": 3.6},
		"truck": {"model": "truck", "w": 1.95, "l": 3.8},
		"delivery": {"model": "delivery", "w": 1.95, "l": 4.2},
		"taxi": {"model": "taxi", "w": 1.95, "l": 3.6},
		"police": {"model": "police", "w": 1.95, "l": 3.8},
		"ambulance": {"model": "ambulance", "w": 1.95, "l": 4.2},
		"firetruck": {"model": "firetruck", "w": 1.95, "l": 4.4},
		"garbage": {"model": "garbage-truck", "w": 2.1, "l": 4.5},
		"sport": {"model": "sedan-sports", "w": 1.7, "l": 3.3},
		"player": {"model": "race", "w": 1.8, "l": 3.8},
	}
	TRAFFIC_KINDS = ["sedan", "sedan", "sedan", "sedan", "hatch", "hatch", "suv", "suv", "suvl", "van", "van", "truck", "delivery", "delivery", "taxi", "taxi", "police", "ambulance", "firetruck", "garbage", "sport", "sport"]
	PICK_KINDS = ["coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin", "coin", "nitro", "nitro", "nitro", "nitro", "nitro", "shield", "shield", "x2", "x2", "mega"]


func _load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k in parsed.keys():
					save[k] = parsed[k]
	elif FileAccess.file_exists(OLD_SAVE_PATH):
		var f2 := FileAccess.open(OLD_SAVE_PATH, FileAccess.READ)
		if f2:
			save["record"] = f2.get_32()
	save["record"] = int(save.record)
	save["coins"] = int(save.coins)
	save["mission"] = int(save.mission)
	save["car"] = clampi(int(save.car), 0, CARS.size() - 1)
	save["theme"] = clampi(int(save.theme), 0, THEMES.size() - 1)
	save["turbo"] = clampi(int(save.turbo), 1, 5)
	save["mode"] = "career" if str(save.mode) == "career" else "endless"
	save["diff"] = clampi(int(save.diff), 0, 3)
	if not (save.best is Dictionary):
		save["best"] = {}
	var owned: Array = []
	for i in CARS.size():
		var o := false
		if save.owned is Array and i < save.owned.size():
			o = bool(save.owned[i])
		owned.append(o)
	owned[0] = true
	save["owned"] = owned
	if not save.owned[int(save.car)]:
		save["car"] = 0


func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))


func _recalc_turbo() -> void:
	var lvl := int(save.turbo)
	nitro_max = 100.0 + 10.0 * (lvl - 1)
	nitro_use = 30.0 - 3.0 * (lvl - 1)
	nitro_regen = 6.0 + 1.5 * (lvl - 1)


# ---------------------------------------------------------------- помощники

func _mat(color: Color, glow := 0.0, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material, shadow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	if shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _cyl(parent: Node, r_bottom: float, r_top: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r_bottom
	mesh.top_radius = r_top
	mesh.height = h
	mesh.radial_segments = 10
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _sphere(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


# ---------------------------------------------------------------- машины

func _make_vehicle(kind: String, color: Color, spoiler := false, detail := false) -> Node3D:
	var car := Node3D.new()
	var d: Dictionary = VEHICLES[kind]
	var w: float = d.w
	var l: float = d.l
	var paint := _mat(color, 0.15, 0.3, 0.4)
	var glass := _mat(Color(0.02, 0.04, 0.09), 0.0, 0.8, 0.1)
	var dark := _mat(Color(0.02, 0.02, 0.025))
	var hl := _mat(Color(1.0, 1.0, 0.85), 3.0)
	var tl := _mat(Color(1.0, 0.04, 0.04), 3.0)
	var wheel_z: Array = [-l * 0.32, l * 0.32]
	var ly := 0.65

	match kind:
		"truck":
			_box(car, Vector3(w - 0.1, 0.4, l - 0.3), Vector3(0, 0.5, 0), dark)
			_box(car, Vector3(w - 0.1, 1.5, 2.0), Vector3(0, 1.25, -l / 2.0 + 1.2), paint, true)
			_box(car, Vector3(w - 0.3, 0.6, 0.06), Vector3(0, 1.6, -l / 2.0 + 0.18), glass)
			_box(car, Vector3(w, 2.3, l - 3.0), Vector3(0, 1.75, 1.2), _mat(Color(0.75, 0.77, 0.8)), true)
			wheel_z = [-2.6, 1.0, 2.6]
			ly = 0.7
		"van":
			_box(car, Vector3(w, 1.6, l), Vector3(0, 1.15, 0), paint, true)
			_box(car, Vector3(w - 0.3, 0.6, 0.06), Vector3(0, 1.55, -l / 2.0 - 0.01), glass)
			ly = 0.8
		"suv":
			_box(car, Vector3(w, 0.7, l), Vector3(0, 0.85, 0), paint, true)
			_box(car, Vector3(w - 0.2, 0.6, l * 0.62), Vector3(0, 1.45, 0.4), glass, true)
			_box(car, Vector3(w - 0.25, 0.07, l * 0.6), Vector3(0, 1.78, 0.4), paint)
			ly = 0.85
		"hatch":
			_box(car, Vector3(w, 0.5, l), Vector3(0, 0.6, 0), paint, true)
			_box(car, Vector3(w - 0.2, 0.5, l * 0.55), Vector3(0, 1.1, 0.35), glass, true)
			_box(car, Vector3(w - 0.25, 0.06, l * 0.5), Vector3(0, 1.37, 0.35), paint)
		"sport", "player":
			_box(car, Vector3(w, 0.4, l), Vector3(0, 0.5, 0), paint, true)
			_box(car, Vector3(w - 0.35, 0.34, 1.5), Vector3(0, 0.86, 0.35), glass, true)
			_box(car, Vector3(w - 0.4, 0.06, 1.0), Vector3(0, 1.05, 0.4), paint)
			_box(car, Vector3(w - 0.2, 0.12, 1.2), Vector3(0, 0.72, -l / 2.0 + 0.9), paint)
			ly = 0.58
			if spoiler or kind == "sport":
				_box(car, Vector3(w, 0.07, 0.5), Vector3(0, 1.1, l / 2.0 - 0.2), dark)
				for sx in [-0.5, 0.5]:
					_box(car, Vector3(0.08, 0.35, 0.1), Vector3(sx, 0.9, l / 2.0 - 0.2), dark)
		_:
			_box(car, Vector3(w, 0.5, l), Vector3(0, 0.6, 0), paint, true)
			_box(car, Vector3(w - 0.3, 0.45, l * 0.47), Vector3(0, 1.05, 0.2), glass, true)
			_box(car, Vector3(w - 0.35, 0.06, l * 0.4), Vector3(0, 1.3, 0.2), paint)

	for sx in [-0.3, 0.3]:
		_box(car, Vector3(w * 0.22, 0.14, 0.06), Vector3(sx * w, ly, -l / 2.0 - 0.02), hl)
		_box(car, Vector3(w * 0.22, 0.14, 0.06), Vector3(sx * w, ly, l / 2.0 + 0.02), tl)

	var wheels: Array = []
	for z in wheel_z:
		for sx in [-1.0, 1.0]:
			var wn := Node3D.new()
			wn.position = Vector3(sx * (w / 2.0 - 0.02), 0.36, z)
			car.add_child(wn)
			var cm := CylinderMesh.new()
			cm.top_radius = 0.36
			cm.bottom_radius = 0.36
			cm.height = 0.3
			cm.radial_segments = 12
			cm.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.material_override = dark
			mi.rotation_degrees.z = 90.0
			wn.add_child(mi)
			if detail:
				var rim := _mat(Color(0.7, 0.72, 0.8), 0.5, 0.8, 0.3)
				_box(wn, Vector3(0.34, 0.55, 0.08), Vector3.ZERO, rim)
				_box(wn, Vector3(0.34, 0.08, 0.55), Vector3.ZERO, rim)
			wheels.append(wn)
	car.set_meta("wheels", wheels)
	return car


func _build_player(ci: int) -> void:
	if player != null:
		player.queue_free()
	var c: Dictionary = CARS[ci]
	var col: Color = c.color
	var mv: Node3D = _model_vehicle(str(c.model), int(c.tex))
	if mv != null:
		player = mv
		player_w = float(c.w)
		player_l = float(c.l)
	else:
		player = _make_vehicle("player", col, ci > 0, true)
		player_w = 1.8
		player_l = 3.8
	player.position = Vector3(0.0 if showroom else float(LANES[2]), 0, 0)
	add_child(player)
	player_wheels = player.get_meta("wheels")
	_box(player, Vector3(player_w - 0.2, 0.03, player_l - 0.4), Vector3(0, 0.1, 0), _mat(col, 4.0))
	flames = []
	for fx in [-0.4, 0.4]:
		var fl := _make_flame()
		fl.position = Vector3(fx, 0.5, player_l / 2.0)
		player.add_child(fl)
		flames.append(fl)

	shield_mi = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.9
	sm.height = 3.8
	var shm := StandardMaterial3D.new()
	shm.albedo_color = Color(0.2, 0.9, 1.0, 0.28)
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.emission_enabled = true
	shm.emission = Color(0.2, 0.9, 1.0)
	shm.emission_energy_multiplier = 1.5
	sm.material = shm
	shield_mi.mesh = sm
	shield_mi.position = Vector3(0, 0.9, 0)
	shield_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_mi.visible = false
	player.add_child(shield_mi)

	head_spot = SpotLight3D.new()
	head_spot.position = Vector3(0, 0.9, -1.5)
	head_spot.rotation_degrees.x = -4.0
	head_spot.spot_range = 45.0
	head_spot.spot_angle = 32.0
	head_spot.light_energy = 3.0
	head_spot.light_color = Color(1.0, 0.95, 0.8)
	player.add_child(head_spot)
	_apply_quality()


func _model_vehicle(model_name: String, tex_idx: int) -> Node3D:
	var path := "res://car_%s.glb" % model_name
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not (ps is PackedScene):
		return null
	var inst: Node3D = ps.instantiate()
	inst.rotation_degrees.y = 180.0
	inst.scale = Vector3.ONE * MODEL_SCALE
	var holder := Node3D.new()
	holder.add_child(inst)
	var wheels: Array = []
	_collect_wheels(inst, wheels)
	holder.set_meta("wheels", wheels)
	if tex_idx > 0:
		var m := _tex_mat(tex_idx)
		if m != null:
			_apply_mat(inst, m)
	return holder


func _collect_wheels(n: Node, out: Array) -> void:
	for c in n.get_children():
		if str(c.name).begins_with("wheel"):
			out.append(c)
		_collect_wheels(c, out)


func _apply_mat(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_apply_mat(c, mat)


func _tex_mat(idx: int) -> StandardMaterial3D:
	if tex_mats.has(idx):
		return tex_mats[idx]
	var path := "res://%s.png" % TEX_FILES[idx]
	if not ResourceLoader.exists(path):
		return null
	var tex = load(path)
	if not (tex is Texture2D):
		return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.8
	m.metallic = 0.0
	tex_mats[idx] = m
	return m


func _fx_ramp(c0: Color, c1: Color, c2: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([c0, c1, c2])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt


func _fx_mesh(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.vertex_color_use_as_albedo = true
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mm
	return m


func _make_flame() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.4
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 6, 30))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.1, 1)
	pm.spread = 8.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color_ramp = _fx_ramp(Color(1.0, 0.9, 0.4, 1.0), Color(1.0, 0.3, 0.05, 0.8), Color(0.2, 0.05, 0.0, 0.0))
	p.process_material = pm
	p.draw_pass_1 = _fx_mesh(0.12)
	return p


func _pick_kind() -> String:
	var k: String = TRAFFIC_KINDS.pick_random()
	return k


# ---------------------------------------------------------------- мир

func _build_world() -> void:
	env = Environment.new()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun_light = DirectionalLight3D.new()
	sun_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance = 60.0
	add_child(sun_light)

	ground_mi = _box(self, Vector3(3000, 0.2, 3000), Vector3(0, -0.35, -250), null)
	road_mi = _box(self, Vector3(13, 0.2, 420), Vector3(0, -0.1, -180), null)
	edge_l = _box(self, Vector3(0.2, 0.3, 420), Vector3(-6.5, 0.15, -180), null)
	edge_r = _box(self, Vector3(0.2, 0.3, 420), Vector3(6.5, 0.15, -180), null)
	water_mi = _box(self, Vector3(400, 0.2, 900), Vector3(-222, -0.25, -250), null)

	sun_disc = MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 1.0
	dm.height = 2.0
	dm.radial_segments = 24
	dm.rings = 12
	sun_disc.mesh = dm
	sun_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun_disc)

	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.7
	star_mesh.height = 1.4
	star_mesh.radial_segments = 4
	star_mesh.rings = 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = star_mesh
	mm.instance_count = 130
	for i in 130:
		var a := randf_range(0.0, TAU)
		var e := randf_range(0.18, 1.2)
		var p := Vector3(cos(a) * cos(e), sin(e), -absf(sin(a)) * cos(e)) * 380.0
		mm.set_instance_transform(i, Transform3D(Basis(), p))
	stars_mi = MultiMeshInstance3D.new()
	stars_mi.multimesh = mm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1, 1, 1)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.disable_fog = true
	stars_mi.material_override = smat
	stars_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars_mi)

	bg_root = Node3D.new()
	add_child(bg_root)
	track_root = Node3D.new()
	track_root.visible = false
	add_child(track_root)

	for i in ROWS:
		var row := Node3D.new()
		row.position.z = 20.0 - i * SEGMENT
		row.set_meta("i", i)
		add_child(row)
		scenery.append(row)

	for i in TRAFFIC_COUNT:
		var holder := Node3D.new()
		add_child(holder)
		traffic.append({"node": holder, "kind": "sedan", "w": 1.8, "l": 3.8, "base_x": 0.0, "phase": 0.0, "passed": false})

	for i in PICKUP_COUNT:
		var holder2 := Node3D.new()
		add_child(holder2)
		pickups.append({"node": holder2, "kind": "coin", "model": null})

	var streak_mat := _mat(Color(0.8, 0.9, 1.0), 2.0)
	for i in STREAKS:
		var s := _box(self, Vector3(0.06, 0.06, 4.0), Vector3(randf_range(-9.0, 9.0), randf_range(0.4, 5.0), -randf_range(10.0, 160.0)), streak_mat)
		s.visible = false
		streaks.append(s)

	snow = GPUParticles3D.new()
	snow.amount = 300
	snow.lifetime = 3.5
	snow.preprocess = 3.5
	snow.visibility_aabb = AABB(Vector3(-30, -16, -70), Vector3(60, 40, 90))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.5, 30)
	pm.direction = Vector3(0, -1, 0.6)
	pm.spread = 10.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -1.0, 0)
	snow.process_material = pm
	var snm := SphereMesh.new()
	snm.radius = 0.07
	snm.height = 0.14
	snm.radial_segments = 4
	snm.rings = 2
	var snmat := StandardMaterial3D.new()
	snmat.albedo_color = Color(1, 1, 1)
	snmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snm.material = snmat
	snow.draw_pass_1 = snm
	snow.position = Vector3(0, 14, -22)
	snow.emitting = false
	add_child(snow)

	burst = GPUParticles3D.new()
	burst.amount = 70
	burst.lifetime = 0.9
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.emitting = false
	burst.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 30, 40))
	var bpm := ParticleProcessMaterial.new()
	bpm.direction = Vector3(0, 1, 0)
	bpm.spread = 180.0
	bpm.initial_velocity_min = 6.0
	bpm.initial_velocity_max = 14.0
	bpm.gravity = Vector3(0, -12, 0)
	bpm.scale_min = 0.6
	bpm.scale_max = 1.6
	bpm.color_ramp = _fx_ramp(Color(1.0, 0.95, 0.5, 1.0), Color(1.0, 0.35, 0.05, 0.9), Color(0.15, 0.1, 0.1, 0.0))
	burst.process_material = bpm
	burst.draw_pass_1 = _fx_mesh(0.18)
	add_child(burst)

	camera = Camera3D.new()
	camera.position = Vector3(0, 4.2, 8.5)
	camera.rotation_degrees.x = -17.0
	camera.fov = 68.0
	camera.far = 900.0
	add_child(camera)
	camera.current = true


func _apply_theme(idx: int) -> void:
	var t: Dictionary = THEMES[idx]
	night_mode = bool(t.night)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = t.sky_top
	sky_mat.sky_horizon_color = t.sky_hor
	sky_mat.ground_horizon_color = t.sky_hor
	sky_mat.ground_bottom_color = t.sky_hor
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = t.amb
	env.ambient_light_energy = t.amb_e
	env.fog_enabled = true
	env.fog_light_color = t.fog
	env.fog_density = t.fog_d
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05

	sun_light.light_color = t.sun_col
	sun_light.light_energy = t.sun_e
	sun_light.rotation_degrees = t.sun_rot

	sun_disc.position = t.disc_pos
	sun_disc.scale = Vector3.ONE * float(t.disc_r)
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = t.disc_col
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.disable_fog = true
	sun_disc.material_override = disc_mat
	stars_mi.visible = bool(t.stars)

	ground_mi.material_override = _mat(t.ground, 0.0, 0.0, 0.9)
	road_mi.material_override = _mat(t.road, 0.0, 0.1, 0.35)
	edge_l.material_override = _mat(t.edge_a, float(t.edge_e))
	edge_r.material_override = _mat(t.edge_b, float(t.edge_e))
	water_mi.visible = bool(t.water) and not career_on
	disc_off = t.disc_pos
	if bool(t.water):
		water_mi.material_override = _mat(Color(0.12, 0.25, 0.5), 0.6, 0.6, 0.15)
	snow.emitting = bool(t.snow)

	M.clear()
	M["line"] = _mat(t.line, 0.8)
	M["pole"] = _mat(Color(0.12, 0.12, 0.15))
	M["lamp"] = _mat(t.lamp, 3.0 if night_mode else 0.4)
	M["ground"] = _mat(t.ground, 0.0, 0.0, 0.9)
	M["cactus"] = _mat(Color(0.2, 0.5, 0.25))
	M["trunk"] = _mat(Color(0.35, 0.22, 0.12))
	M["leaf"] = _mat(Color(0.15, 0.5, 0.2))
	M["fir"] = _mat(Color(0.06, 0.28, 0.17))
	M["snow"] = _mat(Color(0.92, 0.95, 1.0))

	pal_build = []
	for c in t.build:
		pal_build.append(_mat(c, 0.0, 0.0, 0.8))
	pal_glow = []
	var ge: float = t.glow_e
	for c in t.glow:
		pal_glow.append(_mat(c, ge, 0.5 if ge <= 0.0 else 0.0, 0.2))

	_build_background(t)
	for row in scenery:
		_clear_row(row)
		_fill_row(row)
	_apply_quality()


func _apply_quality() -> void:
	var hq: bool = bool(save.hq)
	if sun_light != null:
		sun_light.shadow_enabled = hq
	if env != null:
		env.glow_enabled = hq
	if head_spot != null:
		head_spot.visible = hq and night_mode
	get_viewport().msaa_3d = Viewport.MSAA_4X if hq else Viewport.MSAA_DISABLED


func _build_background(t: Dictionary) -> void:
	for c in bg_root.get_children():
		c.queue_free()
	var m := _mat(t.bg, 0.0, 0.0, 1.0)
	match t.kind:
		"city":
			for i in 22:
				var h := randf_range(25.0, 90.0)
				var w := randf_range(14.0, 28.0)
				_box(bg_root, Vector3(w, h, 14.0), Vector3(randf_range(-170.0, 170.0), h / 2.0, -330.0 - randf() * 30.0), m)
		"desert":
			for i in 14:
				var h2 := randf_range(14.0, 40.0)
				_box(bg_root, Vector3(randf_range(30.0, 60.0), h2, 30.0), Vector3(randf_range(-190.0, 190.0), h2 / 2.0 - 1.0, -330.0 - randf() * 30.0), m)
		"beach":
			for i in 6:
				var isl := _sphere(bg_root, 1.0, Vector3(randf_range(-120.0, 160.0), -1.0, -340.0 - randf() * 30.0), m)
				isl.scale = Vector3(randf_range(25.0, 50.0), randf_range(8.0, 16.0), 14.0)
		"forest":
			for i in 14:
				var h3 := randf_range(40.0, 80.0)
				_cyl(bg_root, randf_range(30.0, 60.0), 0.0, h3, Vector3(randf_range(-190.0, 190.0), h3 / 2.0 - 1.0, -330.0 - randf() * 30.0), m)


# ---------------------------------------------------------------- обочины

func _clear_row(row: Node3D) -> void:
	for c in row.get_children():
		c.queue_free()


func _fill_row(row: Node3D) -> void:
	var t: Dictionary = THEMES[int(save.theme)]
	for x in [-3.0, 0.0, 3.0]:
		_box(row, Vector3(0.15, 0.02, 4.5), Vector3(x, 0.03, 0), M.line)
	var idx: int = row.get_meta("i")
	for side in [-1.0, 1.0]:
		if idx % 2 == 0 and t.kind != "desert":
			_lamp(row, side)
		match t.kind:
			"city":
				_obj_city(row, side, night_mode)
			"desert":
				_obj_desert(row, side)
			"beach":
				_obj_beach(row, side)
			"forest":
				for k in 2:
					_fir(row, Vector3(side * randf_range(9.0, 28.0), 0, randf_range(-6.0, 6.0)))


func _lamp(row: Node3D, side: float) -> void:
	_box(row, Vector3(0.18, 6.5, 0.18), Vector3(side * 7.6, 3.25, 0), M.pole)
	_box(row, Vector3(1.4, 0.12, 0.12), Vector3(side * 6.9, 6.5, 0), M.pole)
	_box(row, Vector3(0.8, 0.14, 0.5), Vector3(side * 6.2, 6.4, 0), M.lamp)


func _obj_city(row: Node3D, side: float, night: bool) -> void:
	var h := randf_range(6.0, 28.0 if night else 22.0)
	var wd := randf_range(5.0, 9.0)
	var x := side * randf_range(12.0, 18.0)
	_box(row, Vector3(wd, h, 9.0), Vector3(x, h / 2.0, 0.0), pal_build.pick_random())
	var face := x - side * (wd / 2.0 + 0.04)
	_box(row, Vector3(0.1, h * 0.7, 7.5), Vector3(face, h * 0.5, 0.0), pal_glow.pick_random())
	if night:
		_box(row, Vector3(wd + 0.2, 0.3, 9.2), Vector3(x, h, 0.0), pal_glow.pick_random())
	else:
		_box(row, Vector3(wd * 0.5, 1.2, 4.0), Vector3(x, h + 0.6, 0.0), pal_build.pick_random())
	if randf() < 0.6:
		var h2 := randf_range(10.0, 40.0)
		var x2 := side * randf_range(24.0, 34.0)
		_box(row, Vector3(8.0, h2, 9.0), Vector3(x2, h2 / 2.0, 0.0), pal_build.pick_random())
		_box(row, Vector3(0.1, h2 * 0.7, 7.5), Vector3(x2 - side * 4.04, h2 * 0.5, 0.0), pal_glow.pick_random())


func _obj_desert(row: Node3D, side: float) -> void:
	var r := randf()
	var x := side * randf_range(10.0, 30.0)
	if r < 0.35:
		_cactus(row, Vector3(x, 0, randf_range(-5.0, 5.0)))
	elif r < 0.8:
		var s := Vector3(randf_range(2.0, 6.0), randf_range(1.5, 6.0), randf_range(2.0, 6.0))
		var rock := _box(row, s, Vector3(x, s.y / 2.0 - 0.2, randf_range(-5.0, 5.0)), pal_build.pick_random())
		rock.rotation_degrees = Vector3(randf_range(-6.0, 6.0), randf_range(0.0, 90.0), randf_range(-6.0, 6.0))
	else:
		var dune := _sphere(row, 1.0, Vector3(side * randf_range(22.0, 40.0), -0.5, 0), M.ground)
		dune.scale = Vector3(randf_range(8.0, 14.0), randf_range(1.5, 3.5), randf_range(8.0, 14.0))


func _cactus(row: Node3D, p: Vector3) -> void:
	var g: Material = M.cactus
	var h := randf_range(2.5, 5.0)
	_cyl(row, 0.3, 0.3, h, p + Vector3(0, h / 2.0, 0), g)
	for sx in [-1.0, 1.0]:
		var stub := _cyl(row, 0.15, 0.15, 0.7, p + Vector3(sx * 0.35, h * 0.5, 0), g)
		stub.rotation_degrees.z = 90.0
		_cyl(row, 0.15, 0.15, 1.2, p + Vector3(sx * 0.7, h * 0.5 + 0.6, 0), g)


func _obj_beach(row: Node3D, side: float) -> void:
	if side > 0.0:
		if randf() < 0.55:
			_palm(row, Vector3(randf_range(9.0, 22.0), 0, randf_range(-5.0, 5.0)))
		if randf() < 0.3:
			var s := Vector3(randf_range(2.0, 5.0), randf_range(1.0, 3.0), randf_range(2.0, 5.0))
			_box(row, s, Vector3(randf_range(10.0, 26.0), s.y / 2.0 - 0.2, randf_range(-5.0, 5.0)), pal_build.pick_random())
	else:
		if randf() < 0.5:
			_palm(row, Vector3(-randf_range(8.0, 14.0), 0, randf_range(-5.0, 5.0)))


func _palm(row: Node3D, p: Vector3) -> void:
	var h := randf_range(5.5, 8.5)
	var lean := randf_range(-10.0, 10.0)
	var trunk := _cyl(row, 0.3, 0.2, h, p + Vector3(0, h / 2.0, 0), M.trunk)
	trunk.rotation_degrees.z = lean
	var lr := deg_to_rad(lean)
	var top := p + Vector3(-sin(lr) * h / 2.0, h / 2.0 + cos(lr) * h / 2.0, 0)
	for k in 6:
		var a := k * TAU / 6.0
		var lf := _box(row, Vector3(3.2, 0.08, 0.8), top + Vector3(cos(a) * 1.5, -0.2, sin(a) * 1.5), M.leaf)
		lf.rotation_degrees = Vector3(0.0, -rad_to_deg(a), -22.0)


func _fir(row: Node3D, p: Vector3) -> void:
	var s := randf_range(0.8, 1.7)
	_cyl(row, 0.3 * s, 0.3 * s, 1.2 * s, p + Vector3(0, 0.6 * s, 0), M.trunk)
	_cyl(row, 2.2 * s, 0.0, 2.6 * s, p + Vector3(0, 2.5 * s, 0), M.fir)
	_cyl(row, 1.7 * s, 0.0, 2.4 * s, p + Vector3(0, 3.9 * s, 0), M.fir)
	_cyl(row, 1.2 * s, 0.0, 2.2 * s, p + Vector3(0, 5.3 * s, 0), M.snow)


# ---------------------------------------------------------------- интерфейс

func _style_btn(b: Button, col: Color) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.lightened(0.25) if state == "pressed" else col
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 1, 1, 0.35)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(state, sb)


func _btn(text: String, font := 28, min_size := Vector2(0, 64), col := Color(0.1, 0.16, 0.34, 0.95)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font)
	_style_btn(b, col)
	return b


func _label(text: String, font: int, color := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	root_ui = Control.new()
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root_ui)

	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 0, 0, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(flash)

	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(hud)

	info = _label("", 30)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.position = Vector2(30, 14)
	hud.add_child(info)

	nitro_bar = ProgressBar.new()
	nitro_bar.position = Vector2(30, 112)
	nitro_bar.size = Vector2(280, 26)
	nitro_bar.show_percentage = false
	hud.add_child(nitro_bar)

	bonus_lbl = _label("", 24, Color(1, 0.95, 0.4))
	bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bonus_lbl.position = Vector2(30, 146)
	hud.add_child(bonus_lbl)

	mission_lbl = _label("", 26, Color(0.6, 1, 0.9))
	mission_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	mission_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mission_lbl.offset_top = 14
	hud.add_child(mission_lbl)

	coins_lbl = _label("", 28, Color(1, 0.85, 0.2))
	coins_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	coins_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coins_lbl.offset_top = 14
	coins_lbl.offset_right = -30
	hud.add_child(coins_lbl)

	race_lbl = _label("", 34)
	race_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	race_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	race_lbl.offset_top = 14
	race_lbl.visible = false
	hud.add_child(race_lbl)

	time_lbl = _label("", 30, Color(1.0, 0.45, 0.85))
	time_lbl.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	time_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	time_lbl.offset_top = 56
	time_lbl.offset_right = -30
	time_lbl.visible = false
	hud.add_child(time_lbl)

	mini = MiniMap.new()
	mini.size = Vector2(230, 170)
	mini.position = Vector2(30, 176)
	mini.visible = false
	hud.add_child(mini)

	var exit_btn := _btn("ВЫХОД", 22, Vector2(130, 52), Color(0.5, 0.1, 0.15, 0.9))
	exit_btn.anchor_left = 1.0
	exit_btn.anchor_right = 1.0
	exit_btn.offset_left = -160.0
	exit_btn.offset_right = -30.0
	exit_btn.offset_top = 110.0
	exit_btn.offset_bottom = 162.0
	exit_btn.pressed.connect(_quit_race)
	hud.add_child(exit_btn)

	toast = _label("", 40, Color(1, 1, 0.4))
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.offset_top = 150
	toast.modulate.a = 0.0
	hud.add_child(toast)

	_touch_button(hud, "left", "<", Vector2(0, 1), Vector2(30, -190))
	_touch_button(hud, "right", ">", Vector2(0, 1), Vector2(220, -190))
	_touch_button(hud, "brake", "ТОРМОЗ", Vector2(1, 1), Vector2(-370, -190))
	_touch_button(hud, "nitro", "НИТРО", Vector2(1, 1), Vector2(-190, -190))

	_build_menu()


# Кнопки на TouchScreenButton поддерживают несколько пальцев сразу.
func _touch_button(parent: Control, key: String, text: String, anchor: Vector2, offset: Vector2) -> void:
	var holder := Control.new()
	holder.anchor_left = anchor.x
	holder.anchor_right = anchor.x
	holder.anchor_top = anchor.y
	holder.anchor_bottom = anchor.y
	holder.offset_left = offset.x
	holder.offset_top = offset.y
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)

	var panel := ColorRect.new()
	panel.size = Vector2(160, 150)
	panel.color = Color(0.2, 0.7, 1.0, 0.22)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(panel)

	var label := Label.new()
	label.text = text
	label.size = panel.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	panel.add_child(label)

	var touch := TouchScreenButton.new()
	var shape := RectangleShape2D.new()
	shape.size = panel.size
	touch.shape = shape
	touch.position = panel.size / 2.0
	holder.add_child(touch)
	buttons[key] = touch


func _held(key: String, keyboard: Key) -> bool:
	return buttons[key].is_pressed() or Input.is_key_pressed(keyboard)


func _toast(text: String, color: Color, secs := 1.6) -> void:
	toast.text = text
	toast.add_theme_color_override("font_color", color)
	toast.modulate.a = 1.0
	toast_t = secs


func _glass(alpha := 0.82) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.12, alpha)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.0, 0.9, 1.0, 0.55)
	sb.shadow_size = 14
	sb.shadow_color = Color(0.0, 0.8, 1.0, 0.18)
	sb.set_content_margin_all(18)
	return sb


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 100.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(8)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b


func _place_br(c: Control, right: float, bottom: float, w: float, h: float) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_right = -right
	c.offset_left = -right - w
	c.offset_bottom = -bottom
	c.offset_top = -bottom - h


func _side_panel(title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _glass())
	p.anchor_left = 0.0
	p.anchor_right = 0.0
	p.anchor_top = 0.0
	p.anchor_bottom = 0.0
	p.offset_left = 30.0
	p.offset_top = 100.0
	p.offset_right = 530.0
	p.offset_bottom = 100.0
	menu_root.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)
	var t := _label(title, 40, Color(0.4, 1.0, 1.0))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(t)
	return vb


func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(menu_root)

	# верхняя панель
	var top := PanelContainer.new()
	var tsb := _glass(0.7)
	tsb.set_content_margin_all(10)
	top.add_theme_stylebox_override("panel", tsb)
	menu_root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20.0
	top.offset_right = -20.0
	top.offset_top = 12.0
	top.offset_bottom = 80.0
	var th := HBoxContainer.new()
	top.add_child(th)
	var badge := _label("NEON ROAD", 30, Color(1.0, 0.3, 0.8))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(badge)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(spacer)
	coins_chip = _label("", 30, Color(1.0, 0.85, 0.2))
	coins_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(coins_chip)

	# нижняя панель вкладок
	var nav := PanelContainer.new()
	var nsb := _glass(0.9)
	nsb.set_content_margin_all(8)
	nav.add_theme_stylebox_override("panel", nsb)
	menu_root.add_child(nav)
	nav.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	nav.offset_left = 20.0
	nav.offset_right = -20.0
	nav.offset_top = -100.0
	nav.offset_bottom = -12.0
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	nav.add_child(nh)
	var tabs := [["home", "ГЛАВНАЯ"], ["garage", "ГАРАЖ"], ["turbo", "ТУРБО"], ["tracks", "ДОРОГИ"], ["settings", "НАСТРОЙКИ"]]
	for tb in tabs:
		var nb := _btn(str(tb[1]), 26, Vector2(0, 68))
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.pressed.connect(_set_tab.bind(str(tb[0])))
		nh.add_child(nb)
		nav_buttons[str(tb[0])] = nb

	menu_msg = _label("", 26, Color(1.0, 0.85, 0.3))
	menu_root.add_child(menu_msg)
	menu_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	menu_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	menu_msg.offset_top = -150.0
	menu_msg.offset_bottom = -112.0

	# --- главная ---
	var home := Control.new()
	home.set_anchors_preset(Control.PRESET_FULL_RECT)
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(home)
	tab_panels["home"] = home
	var hv := VBoxContainer.new()
	hv.position = Vector2(40, 100)
	hv.add_theme_constant_override("separation", 6)
	home.add_child(hv)
	title_lbl = _label("НЕОНОВАЯ\nТРАССА", 64, Color(0.4, 1.0, 1.0))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hv.add_child(title_lbl)
	result_lbl = _label("", 28, Color(1.0, 0.9, 0.3))
	result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hv.add_child(result_lbl)
	home_stats = _label("", 28)
	home_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hv.add_child(home_stats)

	var play := _btn("ИГРАТЬ", 56, Vector2(380, 110), Color(0.0, 0.62, 0.32, 1.0))
	play.pressed.connect(_start)
	home.add_child(play)
	_place_br(play, 40.0, 126.0, 380.0, 110.0)

	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	home.add_child(trow)
	_place_br(trow, 40.0, 250.0, 380.0, 64.0)
	var pt := _btn("<", 30, Vector2(70, 60))
	pt.pressed.connect(_cycle_theme.bind(-1))
	track_lbl = _label("", 24)
	track_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nt := _btn(">", 30, Vector2(70, 60))
	nt.pressed.connect(_cycle_theme.bind(1))
	trow.add_child(pt)
	trow.add_child(track_lbl)
	trow.add_child(nt)

	diff_btn = _btn("", 26, Vector2(380, 64), Color(0.5, 0.25, 0.1, 0.98))
	diff_btn.pressed.connect(_cycle_diff)
	home.add_child(diff_btn)
	_place_br(diff_btn, 40.0, 324.0, 380.0, 64.0)

	mode_btn = _btn("", 26, Vector2(380, 64), Color(0.45, 0.2, 0.6, 0.98))
	mode_btn.pressed.connect(_toggle_mode)
	home.add_child(mode_btn)
	_place_br(mode_btn, 40.0, 398.0, 380.0, 64.0)

	# --- гараж ---
	var gv := _side_panel("ГАРАЖ")
	tab_panels["garage"] = gv.get_parent()
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 8)
	var pc := _btn("<", 30, Vector2(80, 64))
	pc.pressed.connect(_cycle_car.bind(-1))
	garage_name = _label("", 30)
	garage_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nc := _btn(">", 30, Vector2(80, 64))
	nc.pressed.connect(_cycle_car.bind(1))
	grow.add_child(pc)
	grow.add_child(garage_name)
	grow.add_child(nc)
	gv.add_child(grow)
	var bar_defs := [["Скорость", Color(0.0, 0.9, 1.0)], ["Управление", Color(1.0, 0.3, 0.8)], ["Разгон", Color(1.0, 0.85, 0.2)]]
	garage_bars = []
	for bd in bar_defs:
		var row := HBoxContainer.new()
		var nl := _label(str(bd[0]), 24)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nl.custom_minimum_size = Vector2(170, 0)
		row.add_child(nl)
		var pb := _bar(bd[1])
		row.add_child(pb)
		garage_bars.append(pb)
		gv.add_child(row)
	car_btn = _btn("", 30, Vector2(0, 70), Color(0.35, 0.2, 0.55, 0.98))
	car_btn.pressed.connect(_car_action)
	gv.add_child(car_btn)

	# --- турбо ---
	var uv := _side_panel("ТУРБО")
	tab_panels["turbo"] = uv.get_parent()
	up_lvl_lbl = _label("", 34, Color(1.0, 0.85, 0.2))
	up_lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	uv.add_child(up_lvl_lbl)
	up_bar = _bar(Color(0.2, 0.7, 1.0))
	uv.add_child(up_bar)
	up_info = _label("", 24)
	up_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	uv.add_child(up_info)
	turbo_btn = _btn("", 28, Vector2(0, 70), Color(0.1, 0.3, 0.5, 0.98))
	turbo_btn.pressed.connect(_upgrade_turbo)
	uv.add_child(turbo_btn)

	# --- дороги ---
	var rv := _side_panel("ДОРОГИ")
	tab_panels["tracks"] = rv.get_parent()
	track_btns = []
	for i in THEMES.size():
		var tbn := _btn(str(THEMES[i].name), 26, Vector2(0, 66))
		tbn.pressed.connect(_select_theme.bind(i))
		rv.add_child(tbn)
		track_btns.append(tbn)

	# --- настройки ---
	var sv := _side_panel("НАСТРОЙКИ")
	tab_panels["settings"] = sv.get_parent()
	snd_btn = _btn("", 28, Vector2(0, 68))
	snd_btn.pressed.connect(_toggle_sound)
	sv.add_child(snd_btn)
	gfx_btn = _btn("", 28, Vector2(0, 68))
	gfx_btn.pressed.connect(_toggle_gfx)
	sv.add_child(gfx_btn)
	var credit := _label("Модели машин: Kenney (CC0)", 22, Color(0.7, 0.8, 1.0))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sv.add_child(credit)


func _set_tab(key: String) -> void:
	cur_tab = key
	if key != "garage" and view_car != int(save.car):
		view_car = int(save.car)
		_build_player(view_car)
	for k in tab_panels:
		tab_panels[k].visible = (k == key)
	for k in nav_buttons:
		var col := Color(0.0, 0.5, 0.7, 0.98) if k == key else Color(0.06, 0.08, 0.18, 0.92)
		_style_btn(nav_buttons[k], col)
	menu_msg.text = ""
	_sfx("click")
	_refresh_menu()


func _select_theme(i: int) -> void:
	save["theme"] = i
	_apply_theme(i)
	_sfx("click")
	_save()
	_refresh_menu()


func _refresh_menu() -> void:
	var t: Dictionary = THEMES[int(save.theme)]
	coins_chip.text = "Монеты: %d" % int(save.coins)
	var cur: Dictionary = CARS[int(save.car)]
	var is_career := str(save.mode) == "career"
	mode_btn.text = "Режим: Карьера" if is_career else "Режим: Бесконечный"
	diff_btn.text = "Сложность: %s" % DIFF_NAMES[int(save.diff)]
	var extra := ""
	if is_career:
		var bt: float = float(save.best.get(str(int(save.theme)), 0.0))
		extra = "Лучшее время: %s" % (_fmt_time(bt) if bt > 0.0 else "нет")
	else:
		extra = "Миссия №%d" % (int(save.mission) + 1)
	home_stats.text = "Рекорд: %d\n%s\nМашина: %s" % [int(save.record), extra, str(cur.name)]
	track_lbl.text = str(t.name)
	var c: Dictionary = CARS[view_car]
	garage_name.text = str(c.name)
	garage_bars[0].value = (38.0 + float(c.top)) / 50.0 * 100.0
	garage_bars[1].value = float(c.steer) / 15.0 * 100.0
	garage_bars[2].value = float(c.acc) / 34.0 * 100.0
	if save.owned[view_car]:
		car_btn.text = "ВЫБРАНА" if int(save.car) == view_car else "ВЫБРАТЬ"
	else:
		car_btn.text = "КУПИТЬ  %d" % int(c.price)
	var lvl := int(save.turbo)
	up_lvl_lbl.text = "Уровень %d из 5" % lvl
	up_bar.value = lvl / 5.0 * 100.0
	var tank := 100.0 + 10.0 * (lvl - 1)
	var use := 30.0 - 3.0 * (lvl - 1)
	var reg := 6.0 + 1.5 * (lvl - 1)
	up_info.text = "Бак: %d\nРасход: %.1f в секунду\nЗаряд: %.1f в секунду" % [int(tank), use, reg]
	if lvl >= 5:
		turbo_btn.text = "МАКСИМАЛЬНЫЙ УРОВЕНЬ"
	else:
		turbo_btn.text = "УЛУЧШИТЬ  %d монет" % (150 * lvl)
	for i in track_btns.size():
		_style_btn(track_btns[i], Color(0.0, 0.5, 0.7, 0.98) if i == int(save.theme) else Color(0.08, 0.1, 0.22, 0.95))
	snd_btn.text = "Звук: вкл" if bool(save.sound) else "Звук: выкл"
	gfx_btn.text = "Графика: высокая" if bool(save.hq) else "Графика: экономная"


func _cycle_theme(dir: int) -> void:
	save["theme"] = posmod(int(save.theme) + dir, THEMES.size())
	_apply_theme(int(save.theme))
	_sfx("click")
	_save()
	_refresh_menu()


func _cycle_car(dir: int) -> void:
	view_car = posmod(view_car + dir, CARS.size())
	_build_player(view_car)
	_sfx("click")
	menu_msg.text = ""
	_refresh_menu()


func _car_action() -> void:
	var c: Dictionary = CARS[view_car]
	if save.owned[view_car]:
		save["car"] = view_car
		menu_msg.text = "Машина выбрана"
		_sfx("click")
	elif int(save.coins) >= int(c.price):
		save["coins"] = int(save.coins) - int(c.price)
		save.owned[view_car] = true
		save["car"] = view_car
		menu_msg.text = "Куплено!"
		_sfx("mission")
	else:
		menu_msg.text = "Не хватает монет"
	_save()
	_refresh_menu()


func _upgrade_turbo() -> void:
	var lvl := int(save.turbo)
	if lvl >= 5:
		return
	var cost := 150 * lvl
	if int(save.coins) >= cost:
		save["coins"] = int(save.coins) - cost
		save["turbo"] = lvl + 1
		_recalc_turbo()
		menu_msg.text = "ТУРБО улучшено до уровня %d" % (lvl + 1)
		_sfx("mission")
		_save()
	else:
		menu_msg.text = "Не хватает монет"
	_refresh_menu()


func _toggle_sound() -> void:
	save["sound"] = not bool(save.sound)
	AudioServer.set_bus_mute(0, not bool(save.sound))
	_save()
	_refresh_menu()


func _toggle_gfx() -> void:
	save["hq"] = not bool(save.hq)
	_apply_quality()
	_save()
	_refresh_menu()


func _show_menu(result: String, title := "") -> void:
	running = false
	crash_t = 0.0
	fin_t = 0.0
	for o in opps:
		o.node.queue_free()
	opps = []
	_set_world_mode(false)
	camera.position = Vector3(0, 2.3, 6.5)
	showroom = true
	menu_root.visible = true
	hud.visible = false
	for it in traffic:
		it.node.visible = false
	for it in pickups:
		it.node.visible = false
	for s in streaks:
		s.visible = false
	player.position = Vector3(0, 0, 0)
	player.rotation = Vector3.ZERO
	shield_mi.visible = false
	speed = 0.0
	result_lbl.text = result
	result_lbl.visible = result != ""
	if title != "":
		title_lbl.text = title
	elif result != "":
		title_lbl.text = "АВАРИЯ!"
	else:
		title_lbl.text = "НЕОНОВАЯ\nТРАССА"
	_set_tab("home")


# ---------------------------------------------------------------- старт и финиш

func _start_endless() -> void:
	_sfx("click")
	showroom = false
	view_car = int(save.car)
	_build_player(view_car)
	menu_root.visible = false
	showroom = false
	camera.position = Vector3(0, 4.2, 8.5)
	camera.rotation_degrees = Vector3(-17.0, 0.0, 0.0)
	hud.visible = true
	menu_msg.text = ""
	running = true
	speed = 25.0
	nitro = nitro_max
	score = 0.0
	coins_run = 0
	shield_t = 0.0
	x2_t = 0.0
	mega_t = 0.0
	invuln_t = 1.5
	crash_t = 0.0
	shake = 0.0
	_new_mission()
	for i in traffic.size():
		var it: Dictionary = traffic[i]
		it.node.visible = true
		_spawn_traffic(it, -40.0 - i * 28.0)
	for i in pickups.size():
		var pk: Dictionary = pickups[i]
		pk.node.visible = true
		_place_pickup(pk, -50.0 - i * 45.0)
	_toast("ВПЕРЁД!", Color(0.4, 1, 0.6), 1.0)


func _crash() -> void:
	running = false
	crash_t = 1.1
	shake = 1.0
	flash.color = Color(1, 0.1, 0.05, 0.6)
	_sfx("crash")
	Input.vibrate_handheld(300)
	burst.global_position = player.global_position + Vector3(0, 1.0, 0)
	burst.restart()
	burst.emitting = true
	var bonus := int(score / 200.0 * float(DIFF_REWARD[int(save.diff)]))
	save["coins"] = int(save.coins) + bonus
	coins_run += bonus
	if int(score) > int(save.record):
		save["record"] = int(score)
	_save()


func _crash_anim(delta: float) -> void:
	crash_t -= delta
	speed = move_toward(speed, 0.0, 45.0 * delta)
	player.rotation.y += 9.0 * delta
	player.rotation.z += 4.0 * delta
	player.position.y = maxf(0.0, sin((1.1 - crash_t) * PI / 1.1) * 1.6)
	_scroll(delta)
	if crash_t <= 0.0:
		var res := "Очки: %d   •   Рекорд: %d   •   Монет за заезд: %d" % [int(score), int(save.record), coins_run]
		_show_menu(res)


# ---------------------------------------------------------------- миссии

func _new_mission() -> void:
	var lvl := int(save.mission)
	var cyc := floori(lvl / 7.0)
	m_type = ["overtake", "near", "dist", "speed", "coins", "nitro", "pickup"][lvl % 7]
	m_prog = 0.0
	match m_type:
		"overtake":
			m_target = 8.0 + cyc * 4.0
			m_text = "Обгони %d машин" % int(m_target)
		"near":
			m_target = 4.0 + cyc * 2.0
			m_text = "Сделай %d опасных обгонов" % int(m_target)
		"dist":
			m_target = 1500.0 + cyc * 700.0
			m_text = "Проедь %d м" % int(m_target)
		"speed":
			m_target = minf(150.0 + cyc * 20.0, 300.0)
			m_text = "Разгонись до %d км/ч" % int(m_target)
		"coins":
			m_target = 6.0 + cyc * 3.0
			m_text = "Собери %d монет" % int(m_target)
		"nitro":
			m_target = 5.0 + cyc * 2.0
			m_text = "Ехай на турбо %d сек" % int(m_target)
		"pickup":
			m_target = 4.0 + cyc * 2.0
			m_text = "Собери %d бонусов" % int(m_target)
	m_reward = 60 + lvl * 20


func _mission_add(kind: String, amount: float) -> void:
	if not running or career_on or kind != m_type:
		return
	m_prog += amount
	_mission_check()


func _mission_max(kind: String, value: float) -> void:
	if not running or career_on or kind != m_type:
		return
	if value > m_prog:
		m_prog = value
		_mission_check()


func _mission_check() -> void:
	if m_prog < m_target:
		return
	save["coins"] = int(save.coins) + m_reward
	save["mission"] = int(save.mission) + 1
	coins_run += m_reward
	nitro = minf(nitro_max, nitro + 50.0)
	_toast("МИССИЯ ВЫПОЛНЕНА!  +%d монет" % m_reward, Color(1, 0.9, 0.2), 2.6)
	_sfx("mission")
	_save()
	_new_mission()


func _mission_text() -> String:
	var shown := minf(m_prog, m_target)
	var unit := ""
	match m_type:
		"dist":
			unit = " м"
		"speed":
			unit = " км/ч"
		"nitro":
			unit = " с"
	return "МИССИЯ %d: %s   [%d/%d%s]" % [int(save.mission) + 1, m_text, int(shown), int(m_target), unit]


# ---------------------------------------------------------------- трафик и бонусы

func _far_z() -> float:
	var z := 0.0
	for it in traffic:
		z = minf(z, it.node.position.z)
	return z


func _far_pz() -> float:
	var z := 0.0
	for it in pickups:
		z = minf(z, it.node.position.z)
	return z


func _spawn_traffic(item: Dictionary, z: float) -> void:
	for c in item.node.get_children():
		c.queue_free()
	var kind := _pick_kind()
	var d: Dictionary = VEHICLES[kind]
	var color := Color.from_hsv(randf(), randf_range(0.5, 0.9), randf_range(0.55, 0.9))
	if kind == "truck":
		color = Color.from_hsv(randf(), 0.3, 0.55)
	var tex := 0
	if kind in RECOLOR_KINDS:
		tex = randi() % TEX_FILES.size()
	var mv: Node3D = _model_vehicle(str(d.model), tex)
	if mv != null:
		item.node.add_child(mv)
	else:
		item.node.add_child(_make_vehicle(kind, color))
	item.kind = kind
	item.w = d.w
	item.l = d.l
	var lane: float = LANES.pick_random()
	item.base_x = lane
	item.node.position = Vector3(lane, 0, z)
	item.phase = randf() * 6.28
	item.passed = false


func _traffic_gap() -> float:
	return (lerpf(34.0, 22.0, clampf(score / 6000.0, 0.0, 1.0)) + randf_range(0.0, 6.0)) * float(DIFF_GAP[int(save.diff)])


func _place_pickup(item: Dictionary, z: float) -> void:
	for c in item.node.get_children():
		c.queue_free()
	var kind: String = PICK_KINDS.pick_random()
	item.kind = kind
	var model := _build_pickup_model(kind)
	item.node.add_child(model)
	item.model = model
	var lane: float = LANES.pick_random()
	item.node.position = Vector3(lane, 0, z)


func _build_pickup_model(kind: String) -> Node3D:
	var m := Node3D.new()
	match kind:
		"coin":
			var c := _cyl(m, 0.55, 0.55, 0.12, Vector3(0, 1.0, 0), _mat(Color(1.0, 0.8, 0.1), 2.5, 0.8, 0.3))
			c.rotation_degrees.z = 90.0
		"nitro":
			_cyl(m, 0.35, 0.35, 0.9, Vector3(0, 1.0, 0), _mat(Color(0.1, 0.5, 1.0), 2.5))
			_cyl(m, 0.15, 0.15, 0.25, Vector3(0, 1.55, 0), _mat(Color(1, 1, 1), 2.0))
		"shield":
			_sphere(m, 0.6, Vector3(0, 1.0, 0), _mat(Color(0.2, 1.0, 0.7), 2.2))
		"x2":
			var b := _box(m, Vector3(0.8, 0.8, 0.8), Vector3(0, 1.0, 0), _mat(Color(1.0, 0.3, 0.9), 2.5))
			b.rotation_degrees = Vector3(45, 0, 45)
		"mega":
			_cyl(m, 0.5, 0.0, 1.1, Vector3(0, 1.0, 0), _mat(Color(1.0, 0.35, 0.1), 3.0))
			_cyl(m, 0.5, 0.0, 1.1, Vector3(0, 0.4, 0), _mat(Color(1.0, 0.8, 0.2), 3.0))
	return m


func _collect(kind: String) -> void:
	_mission_add("pickup", 1.0)
	match kind:
		"coin":
			save["coins"] = int(save.coins) + 1
			coins_run += 1
			score += 50.0 * (2.0 if x2_t > 0.0 else 1.0)
			_mission_add("coins", 1.0)
			_sfx("coin")
		"nitro":
			nitro = minf(nitro_max, nitro + 40.0)
			_toast("+ТУРБО", Color(0.3, 0.7, 1.0))
			_sfx("power")
		"shield":
			shield_t = 12.0
			_toast("ЩИТ!", Color(0.3, 1, 0.8))
			_sfx("power")
		"x2":
			x2_t = 10.0
			_toast("ОЧКИ x2!", Color(1, 0.4, 0.9))
			_sfx("power")
		"mega":
			mega_t = 5.0
			_toast("ТУРБО-БУСТ!", Color(1, 0.5, 0.15))
			_sfx("power")


# ---------------------------------------------------------------- игровой цикл

func _scroll(delta: float) -> void:
	for row in scenery:
		row.position.z += speed * delta
		if row.position.z > 20.0:
			row.position.z -= ROWS * SEGMENT
			_clear_row(row)
			_fill_row(row)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if running:
		if career_on:
			_race(delta)
		else:
			_drive(delta)
	elif crash_t > 0.0:
		_crash_anim(delta)
	elif fin_t > 0.0:
		_fin_anim(delta)
	_update_hud(delta)
	_update_audio(delta)
	_update_camera(delta)
	for f in flames:
		f.emitting = running and boosting
	sun_disc.position = camera.position + disc_off
	stars_mi.position = camera.position


func _drive(delta: float) -> void:
	var car: Dictionary = CARS[int(save.car)]
	boosting = mega_t > 0.0 or (_held("nitro", KEY_UP) and nitro > 0.0)
	var braking := _held("brake", KEY_DOWN)
	var target := 38.0 + float(car.top) + minf(score / 250.0, 18.0)
	if boosting:
		target += 20.0 + 4.0 * float(save.turbo)
		if mega_t <= 0.0:
			nitro = maxf(nitro - nitro_use * delta, 0.0)
		_mission_add("nitro", delta)
	else:
		nitro = minf(nitro + nitro_regen * delta, nitro_max)
	if braking:
		target = MIN_SPEED
		boosting = false
	var rate: float = 45.0 if braking else float(car.acc)
	speed = move_toward(speed, target, rate * delta)

	steer_vis = float(_held("right", KEY_RIGHT)) - float(_held("left", KEY_LEFT))
	player.position.x = clampf(player.position.x + steer_vis * float(car.steer) * delta, -5.4, 5.4)
	player.rotation.y = lerpf(player.rotation.y, -steer_vis * 0.14, 10.0 * delta)
	for w in player_wheels:
		w.rotation.x -= speed * delta / 0.36

	var adv := speed * delta
	score += adv * (2.0 if x2_t > 0.0 else 1.0)
	_mission_add("dist", adv)
	_mission_max("speed", speed * 3.6)

	shield_t = maxf(shield_t - delta, 0.0)
	x2_t = maxf(x2_t - delta, 0.0)
	mega_t = maxf(mega_t - delta, 0.0)
	invuln_t = maxf(invuln_t - delta, 0.0)
	shield_mi.visible = shield_t > 0.0

	_scroll(delta)
	_update_streaks(delta)

	for item in traffic:
		var node: Node3D = item.node
		node.position.z += (speed - TRAFFIC_SPEED) * delta
		if item.kind == "sport":
			item.phase += delta
			node.position.x = clampf(float(item.base_x) + sin(float(item.phase) * 1.6) * 1.1, -5.4, 5.4)
		var dx := absf(node.position.x - player.position.x)
		var dz := absf(node.position.z)
		if invuln_t <= 0.0 and dx < (float(item.w) + player_w) * 0.5 - 0.1 and dz < (float(item.l) + player_l) * 0.5 - 0.3:
			if shield_t > 0.0:
				shield_t = 0.0
				invuln_t = 1.2
				shake = 0.6
				flash.color = Color(0.2, 0.9, 1.0, 0.4)
				_sfx("crash")
				_toast("ЩИТ СПАС!", Color(0.3, 1, 0.8))
				_spawn_traffic(item, _far_z() - _traffic_gap())
				continue
			_crash()
			return
		if not item.passed and node.position.z > 0.0:
			item.passed = true
			_mission_add("overtake", 1.0)
			if dx < 3.2:
				score += 100.0 * (2.0 if x2_t > 0.0 else 1.0)
				nitro = minf(nitro_max, nitro + 15.0)
				_mission_add("near", 1.0)
				_sfx("swish")
				_toast("Опасный обгон! +100", Color(1, 0.9, 0.3), 0.9)
		if node.position.z > 16.0:
			_spawn_traffic(item, _far_z() - _traffic_gap())

	for pk in pickups:
		var pn: Node3D = pk.node
		pn.position.z += speed * delta
		var model: Node3D = pk.model
		model.rotation.y += 3.5 * delta
		if absf(pn.position.x - player.position.x) < 1.5 and absf(pn.position.z) < 2.4:
			_collect(str(pk.kind))
			_place_pickup(pk, _far_pz() - randf_range(28.0, 55.0))
		elif pn.position.z > 16.0:
			_place_pickup(pk, _far_pz() - randf_range(28.0, 55.0))


func _update_streaks(delta: float) -> void:
	var fast := speed > 48.0
	for s in streaks:
		s.visible = fast
		if not fast:
			continue
		s.position.z += speed * delta
		s.scale.z = speed / 40.0
		if s.position.z > 12.0:
			s.position = Vector3(randf_range(-9.0, 9.0), randf_range(0.4, 5.0), -randf_range(60.0, 170.0))


func _update_hud(delta: float) -> void:
	if not hud.visible:
		return
	race_lbl.visible = career_on
	time_lbl.visible = career_on
	mini.visible = career_on
	mission_lbl.visible = not career_on
	nitro_bar.max_value = nitro_max
	if career_on:
		var rank := 1
		for o in opps:
			if float(o.s) > p_s:
				rank += 1
		var lap := clampi(floori(p_s / tr_len) + 1, 1, LAPS)
		info.text = "Скорость: %d км/ч" % int(speed * 3.6)
		nitro_bar.value = nitro
		bonus_lbl.text = ""
		race_lbl.text = "ПОЗ. %d/%d      КРУГ %d/%d" % [rank, opps.size() + 1, lap, LAPS]
		time_lbl.text = "ВРЕМЯ %s" % _fmt_time(race_t)
		var dots: Array = []
		for o in opps:
			dots.append([_to_mini(_track_xform(float(o.s)).origin), Color(1.0, 0.3, 0.3)])
		dots.append([_to_mini(_track_xform(p_s).origin), Color(0.2, 1.0, 1.0)])
		mini.dots = dots
		mini.queue_redraw()
	else:
		info.text = "Скорость: %d км/ч\nОчки: %d" % [int(speed * 3.6), int(score)]
		nitro_bar.value = nitro_max if mega_t > 0.0 else nitro
		var b := ""
		if shield_t > 0.0:
			b += "ЩИТ %d   " % int(ceil(shield_t))
		if x2_t > 0.0:
			b += "ОЧКИ x2 %d   " % int(ceil(x2_t))
		if mega_t > 0.0:
			b += "ТУРБО-БУСТ %d" % int(ceil(mega_t))
		bonus_lbl.text = b
		mission_lbl.text = _mission_text()
	coins_lbl.text = "Монеты: %d" % int(save.coins)
	if toast_t > 0.0:
		toast_t -= delta
		toast.modulate.a = clampf(toast_t / 0.5, 0.0, 1.0)
	flash.color.a = move_toward(flash.color.a, 0.0, 2.0 * delta)


func _update_camera(delta: float) -> void:
	if showroom:
		showroom_t += delta
		var a := sin(showroom_t * 0.45)
		var goal := Vector3(sin(a) * 6.5, 2.3, cos(a) * 6.5)
		camera.position = camera.position.lerp(goal, 3.0 * delta)
		camera.look_at(Vector3(0, 0.8, 0))
		camera.fov = lerpf(camera.fov, 55.0, 3.0 * delta)
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	if career_on:
		_race_camera(delta)
		return
	camera.position.x = lerpf(camera.position.x, player.position.x * 0.6, 6.0 * delta)
	var spd_fov := 66.0 + clampf(speed / 90.0, 0.0, 1.0) * 10.0
	camera.fov = lerpf(camera.fov, spd_fov + (10.0 if boosting else 0.0), 4.0 * delta)
	shake = maxf(shake - delta * 1.5, 0.0)
	var amp := shake * 0.25 + (0.04 if boosting else 0.0)
	camera.h_offset = randf_range(-amp, amp)
	camera.v_offset = randf_range(-amp, amp)
	camera.rotation.z = lerpf(camera.rotation.z, -steer_vis * 0.02, 5.0 * delta)
	if not running:
		boosting = false


# ---------------------------------------------------------------- карьера

func _fmt_time(t: float) -> String:
	return "%02d:%02d.%d" % [int(t / 60.0), int(t) % 60, int(fmod(t, 1.0) * 10.0)]


func _toggle_mode() -> void:
	save["mode"] = "endless" if str(save.mode) == "career" else "career"
	_sfx("click")
	_save()
	_refresh_menu()


func _cycle_diff() -> void:
	save["diff"] = (int(save.diff) + 1) % 4
	_sfx("click")
	_save()
	_refresh_menu()


func _start() -> void:
	if str(save.mode) == "career":
		_start_career()
	else:
		_start_endless()


func _quit_race() -> void:
	_sfx("click")
	_save()
	_show_menu("")


func _set_world_mode(on: bool) -> void:
	career_on = on
	for row in scenery:
		row.visible = not on
	road_mi.visible = not on
	edge_l.visible = not on
	edge_r.visible = not on
	bg_root.visible = not on
	track_root.visible = on
	var t: Dictionary = THEMES[int(save.theme)]
	water_mi.visible = bool(t.water) and not on


func _track_xform(s: float) -> Transform3D:
	var u := fposmod(s, tr_len) / tr_ds
	var i0 := int(u) % tr_n
	var i1 := (i0 + 1) % tr_n
	var fr := u - floorf(u)
	var pos := tr_pts[i0].lerp(tr_pts[i1], fr)
	var t := tr_tan[i0].lerp(tr_tan[i1], fr).normalized()
	var right := t.cross(Vector3.UP)
	return Transform3D(Basis(right, Vector3.UP, -t), pos)


func _curv_at(s: float) -> float:
	return tr_curv[int(fposmod(s, tr_len) / tr_ds) % tr_n]


func _to_mini(p: Vector3) -> Vector2:
	return Vector2((p.x - mini_min.x) * mini_sc + 12.0, (p.z - mini_min.y) * mini_sc + 12.0)


func _dmat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := _mat(color, glow, 0.0, 0.6)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)


func _strip_mesh(st: SurfaceTool, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track_root.add_child(mi)


func _build_track() -> void:
	for c in track_root.get_children():
		c.queue_free()
	var th_i := int(save.theme)
	var t: Dictionary = THEMES[th_i]
	var prm: Array = TRACK_PARAMS[th_i]
	var a: float = prm[0]
	var b: float = prm[1]
	var k3: float = prm[2]
	var k2: float = prm[3]
	var ph: float = prm[4]
	var m := 6000
	var raw := PackedVector3Array()
	raw.resize(m)
	for i in m:
		var ang := TAU * float(i) / float(m)
		var f := 1.0 + k3 * sin(3.0 * ang + ph) + k2 * cos(2.0 * ang)
		raw[i] = Vector3(a * cos(ang) * f, 0.0, b * sin(ang) * f)
	var cum := PackedFloat32Array()
	cum.resize(m + 1)
	cum[0] = 0.0
	for i in m:
		cum[i + 1] = cum[i] + raw[i].distance_to(raw[(i + 1) % m])
	var total: float = cum[m]
	tr_n = int(total / 4.0)
	tr_ds = total / float(tr_n)
	tr_len = total
	tr_pts.resize(tr_n)
	tr_tan.resize(tr_n)
	tr_curv.resize(tr_n)
	var j := 0
	for k in tr_n:
		var target := float(k) * tr_ds
		while j < m - 1 and cum[j + 1] < target:
			j += 1
		var seg: float = cum[j + 1] - cum[j]
		var fr := 0.0
		if seg > 0.0:
			fr = (target - cum[j]) / seg
		tr_pts[k] = raw[j].lerp(raw[(j + 1) % m], fr)
	for k in tr_n:
		tr_tan[k] = (tr_pts[(k + 1) % tr_n] - tr_pts[(k - 1 + tr_n) % tr_n]).normalized()
	for k in tr_n:
		tr_curv[k] = tr_tan[k].cross(tr_tan[(k + 1) % tr_n]).y / tr_ds

	# геометрия дороги
	var road := SurfaceTool.new()
	var edge_a := SurfaceTool.new()
	var edge_b := SurfaceTool.new()
	var wall := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	edge_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	edge_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	var hy := Vector3(0, 0.03, 0)
	var wh := Vector3(0, 1.0, 0)
	for k in tr_n:
		var kn := (k + 1) % tr_n
		var p1 := tr_pts[k]
		var p2 := tr_pts[kn]
		var r1 := tr_tan[k].cross(up)
		var r2 := tr_tan[kn].cross(up)
		_quad(road, p1 - r1 * TRACK_W, p1 + r1 * TRACK_W, p2 + r2 * TRACK_W, p2 - r2 * TRACK_W, up)
		_quad(edge_a, p1 - r1 * (TRACK_W + 0.5) + hy, p1 - r1 * TRACK_W + hy, p2 - r2 * TRACK_W + hy, p2 - r2 * (TRACK_W + 0.5) + hy, up)
		_quad(edge_b, p1 + r1 * TRACK_W + hy, p1 + r1 * (TRACK_W + 0.5) + hy, p2 + r2 * (TRACK_W + 0.5) + hy, p2 + r2 * TRACK_W + hy, up)
		_quad(wall, p1 - r1 * (TRACK_W + 0.9), p1 - r1 * (TRACK_W + 0.9) + wh, p2 - r2 * (TRACK_W + 0.9) + wh, p2 - r2 * (TRACK_W + 0.9), r1)
		_quad(wall, p1 + r1 * (TRACK_W + 0.9), p1 + r1 * (TRACK_W + 0.9) + wh, p2 + r2 * (TRACK_W + 0.9) + wh, p2 + r2 * (TRACK_W + 0.9), -r1)
	_strip_mesh(road, _dmat(t.road))
	_strip_mesh(edge_a, _dmat(t.edge_a, float(t.edge_e)))
	_strip_mesh(edge_b, _dmat(t.edge_b, float(t.edge_e)))
	_strip_mesh(wall, _dmat(Color(0.15, 0.15, 0.2)))

	# старт и финиш
	var gate := Node3D.new()
	gate.transform = _track_xform(0.0)
	track_root.add_child(gate)
	var white := _mat(Color(0.95, 0.95, 0.95), 0.6)
	var black := _mat(Color(0.05, 0.05, 0.05))
	for i in 8:
		for rw in 2:
			var cm: Material = white if (i + rw) % 2 == 0 else black
			_box(gate, Vector3(1.625, 0.05, 0.6), Vector3(-5.6875 + i * 1.625, 0.04, -0.3 + rw * 0.6), cm)
	var pole := _mat(Color(0.2, 0.2, 0.28))
	_box(gate, Vector3(0.4, 8.0, 0.4), Vector3(-TRACK_W - 1.4, 4.0, 0), pole)
	_box(gate, Vector3(0.4, 8.0, 0.4), Vector3(TRACK_W + 1.4, 4.0, 0), pole)
	_box(gate, Vector3(2.0 * TRACK_W + 3.2, 0.9, 0.5), Vector3(0, 8.0, 0), _mat(t.edge_a, 2.5))

	# окружение вдоль трассы
	for k in range(0, tr_n, 5):
		var row := Node3D.new()
		row.transform = _track_xform(float(k) * tr_ds)
		row.set_meta("i", k / 5)
		track_root.add_child(row)
		_fill_row(row)

	# карта
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for k in tr_n:
		mn.x = minf(mn.x, tr_pts[k].x)
		mn.y = minf(mn.y, tr_pts[k].z)
		mx.x = maxf(mx.x, tr_pts[k].x)
		mx.y = maxf(mx.y, tr_pts[k].z)
	mini_min = mn
	mini_sc = minf((230.0 - 24.0) / (mx.x - mn.x), (170.0 - 24.0) / (mx.y - mn.y))
	var pts := PackedVector2Array()
	for k in range(0, tr_n, 6):
		pts.append(_to_mini(tr_pts[k]))
	pts.append(pts[0])
	mini.pts = pts
	tr_theme = th_i


func _spawn_opps() -> void:
	for o in opps:
		o.node.queue_free()
	opps = []
	fin_count = 0
	for i in OPP_COUNT:
		var tex := randi() % TEX_FILES.size()
		var mv: Node3D = _model_vehicle(str(GRID_MODELS[i % GRID_MODELS.size()]), tex)
		if mv == null:
			mv = _make_vehicle("sport", Color.from_hsv(randf(), 0.8, 0.9))
		add_child(mv)
		var row := floori(i / 2.0)
		var slot_d := -2.2 if i % 2 == 0 else 2.2
		opps.append({
			"node": mv, "s": -2.0 - 7.0 * row, "d": slot_d, "v": 0.0,
			"skill": randf_range(0.95, 1.04), "lane": slot_d + randf_range(-1.0, 1.0),
			"target_d": slot_d, "avoid_t": 0.0, "fin": false,
		})


func _start_career() -> void:
	_sfx("click")
	showroom = false
	view_car = int(save.car)
	_build_player(view_car)
	if tr_theme != int(save.theme) or tr_n == 0:
		_build_track()
	_set_world_mode(true)
	menu_root.visible = false
	hud.visible = true
	menu_msg.text = ""
	_spawn_opps()
	running = true
	speed = 0.0
	nitro = nitro_max
	boosting = false
	shake = 0.0
	crash_t = 0.0
	fin_t = 0.0
	p_s = -16.0
	p_d = 2.2
	race_t = 0.0
	lap_best = 0.0
	lap_start_t = 0.0
	last_lap = 1
	cd_t = 3.0
	bump_t = 0.0
	wall_t = 0.0
	shield_mi.visible = false
	camera.position = _track_xform(p_s - 9.0).origin + Vector3(0, 4.0, 0)
	_place_all(0.0)
	_toast("3", Color(1, 1, 0.4), 0.9)


func _place_all(delta: float) -> void:
	var tx := _track_xform(p_s)
	player.transform = Transform3D(tx.basis * Basis(Vector3.UP, -steer_vis * 0.1), tx.origin + tx.basis.x * p_d)
	for w in player_wheels:
		w.rotation.x -= speed * delta / 0.36
	for o in opps:
		var ox := _track_xform(float(o.s))
		o.node.transform = Transform3D(ox.basis, ox.origin + ox.basis.x * float(o.d))


func _update_opps(delta: float) -> void:
	var di := int(save.diff)
	for o in opps:
		var lap_now := clampi(floori(float(o.s) / tr_len) + 1, 1, LAPS)
		var base: float = float(DIFF_OPP[di]) * float(o.skill) * (1.0 + 0.035 * (lap_now - 1))
		var kap := _curv_at(float(o.s))
		var vt := base * (1.0 - minf(absf(kap) * 10.0, 0.22))
		var gap := float(o.s) - p_s
		if gap < -120.0:
			vt *= 1.04
		elif gap > 200.0 and di < 2:
			vt *= 0.95
		var blocked := false
		for q in opps:
			if q == o:
				continue
			var dz := float(q.s) - float(o.s)
			if dz > 0.0 and dz < 14.0 and absf(float(q.d) - float(o.d)) < 2.2:
				vt = minf(vt, float(q.v) * 0.99 + 0.5)
				blocked = true
		var pdz := p_s - float(o.s)
		if pdz > 0.0 and pdz < 14.0 and absf(p_d - float(o.d)) < 2.2:
			blocked = true
			if pdz < 6.0:
				vt = minf(vt, speed * 0.99 + 0.5)
		o.avoid_t = float(o.avoid_t) - delta
		if blocked and float(o.avoid_t) <= 0.0:
			o.target_d = clampf(float(o.d) + (3.2 if float(o.d) < 0.0 else -3.2), -4.8, 4.8)
			o.avoid_t = 1.5
		elif not blocked and float(o.avoid_t) <= 0.0:
			o.target_d = clampf(float(o.lane) + sin(race_t * 0.6 + float(o.skill) * 20.0) * 0.8, -4.8, 4.8)
		o.d = move_toward(float(o.d), float(o.target_d), 5.0 * delta)
		if cd_t > 0.0:
			vt = 0.0
		o.v = move_toward(float(o.v), vt, 20.0 * delta)
		o.s = float(o.s) + float(o.v) * delta
		if not o.fin and float(o.s) >= LAPS * tr_len:
			o.fin = true
			fin_count += 1


func _race(delta: float) -> void:
	var car: Dictionary = CARS[int(save.car)]
	if cd_t > 0.0:
		var before := int(ceil(cd_t))
		cd_t -= delta
		var after := int(ceil(maxf(cd_t, 0.0)))
		if after != before:
			if after > 0:
				_toast(str(after), Color(1, 1, 0.4), 0.9)
			else:
				_toast("ПОЕХАЛИ!", Color(0.4, 1, 0.6), 1.0)
				_sfx("mission")
		_update_opps(delta)
		_place_all(delta)
		return

	race_t += delta
	boosting = _held("nitro", KEY_UP) and nitro > 0.0
	var braking := _held("brake", KEY_DOWN)
	var target := 54.0 + float(car.top)
	if boosting:
		target += 18.0 + 4.0 * float(save.turbo)
		nitro = maxf(nitro - nitro_use * delta, 0.0)
	else:
		nitro = minf(nitro + nitro_regen * delta, nitro_max)
	if braking:
		target = 20.0
		boosting = false
	speed = move_toward(speed, target, (45.0 if braking else float(car.acc) * 1.2) * delta)

	steer_vis = float(_held("right", KEY_RIGHT)) - float(_held("left", KEY_LEFT))
	p_d += steer_vis * float(car.steer) * delta + _curv_at(p_s) * speed * speed * 0.08 * delta
	wall_t -= delta
	if absf(p_d) > 5.5:
		p_d = clampf(p_d, -5.5, 5.5)
		speed = maxf(speed - 25.0 * delta, 15.0)
		shake = maxf(shake, 0.2)
		if wall_t <= 0.0:
			_sfx("swish")
			wall_t = 0.4
	p_s += speed * delta

	_update_opps(delta)

	bump_t -= delta
	for o in opps:
		var dz := float(o.s) - p_s
		var dd := p_d - float(o.d)
		if absf(dz) < 3.6 and absf(dd) < 1.7:
			if dz > 0.0:
				p_s = float(o.s) - 3.6
				speed = minf(speed, float(o.v) * 0.97)
			p_d += signf(dd) * 6.0 * delta
			shake = maxf(shake, 0.3)
			if bump_t <= 0.0:
				_sfx("crash")
				bump_t = 0.5

	var lap := clampi(floori(p_s / tr_len) + 1, 1, LAPS)
	if lap > last_lap:
		var lt := race_t - lap_start_t
		if lap_best <= 0.0 or lt < lap_best:
			lap_best = lt
		lap_start_t = race_t
		last_lap = lap
		_toast("КРУГ %d — соперники быстрее!" % lap, Color(1, 0.7, 0.2), 1.8)
		_sfx("power")

	_place_all(delta)
	if p_s >= LAPS * tr_len:
		_finish_race()


func _finish_race() -> void:
	running = false
	boosting = false
	fin_t = 2.0
	var lt := race_t - lap_start_t
	if lap_best <= 0.0 or lt < lap_best:
		lap_best = lt
	var rank := 1 + fin_count
	var prize := int(float(PRIZES[clampi(rank - 1, 0, PRIZES.size() - 1)]) * float(DIFF_REWARD[int(save.diff)]))
	save["coins"] = int(save.coins) + prize
	var key := str(int(save.theme))
	var best: float = float(save.best.get(key, 0.0))
	var record_txt := ""
	if best <= 0.0 or race_t < best:
		save.best[key] = race_t
		record_txt = "   НОВЫЙ РЕКОРД!"
	_save()
	fin_title = "ФИНИШ! %d-е место" % rank
	fin_result = "Время: %s   •   Лучший круг: %s   •   +%d монет%s" % [_fmt_time(race_t), _fmt_time(lap_best), prize, record_txt]
	_sfx("mission")
	_toast(fin_title, Color(1, 0.9, 0.2), 2.0)


func _fin_anim(delta: float) -> void:
	fin_t -= delta
	speed = move_toward(speed, 0.0, 25.0 * delta)
	p_s += speed * delta
	_update_opps(delta)
	_place_all(delta)
	if fin_t <= 0.0:
		_show_menu(fin_result, fin_title)


func _race_camera(delta: float) -> void:
	var back := _track_xform(p_s - 9.0)
	var goal := back.origin + back.basis.x * (p_d * 0.75) + Vector3(0, 4.0, 0)
	camera.position = camera.position.lerp(goal, minf(8.0 * delta, 1.0))
	var ahead := _track_xform(p_s + 8.0)
	camera.look_at(ahead.origin + ahead.basis.x * p_d * 0.9 + Vector3(0, 1.0, 0))
	camera.fov = lerpf(camera.fov, 66.0 + clampf(speed / 90.0, 0.0, 1.0) * 10.0 + (10.0 if boosting else 0.0), 4.0 * delta)
	shake = maxf(shake - delta * 1.5, 0.0)
	var amp := shake * 0.25 + (0.04 if boosting else 0.0)
	camera.h_offset = randf_range(-amp, amp)
	camera.v_offset = randf_range(-amp, amp)


# ---------------------------------------------------------------- звук

func _stream(rate: int, buf: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s


func _notes(freqs: Array, nl: float, rate: int, decay: float, square := false) -> PackedFloat32Array:
	var per := int(nl * rate)
	var tail := int(0.18 * rate)
	var total := per * freqs.size() + tail
	var buf := PackedFloat32Array()
	buf.resize(total)
	for k in freqs.size():
		var f: float = freqs[k]
		for i in per + tail:
			var idx := k * per + i
			if idx >= total:
				break
			var t := float(i) / rate
			var s := sin(TAU * f * t)
			if square:
				s = 1.0 if s >= 0.0 else -1.0
			buf[idx] += s * exp(-t * decay) * 0.45
	return buf


func _setup_audio() -> void:
	var rate := 22050

	# мотор: целое число периодов в секунде, чтобы петля была без щелчка
	var eng := PackedFloat32Array()
	eng.resize(rate)
	var f0 := 55.0
	for i in rate:
		var t := float(i) / rate
		var ph := TAU * f0 * t
		var v := sin(ph) * 0.55 + sin(ph * 2.0) * 0.35 + sin(ph * 3.0) * 0.28 + sin(ph * 4.0) * 0.18 + sin(ph * 6.0) * 0.12 + sin(ph * 8.0) * 0.07
		v *= 0.85 + 0.15 * sin(TAU * 11.0 * t)
		eng[i] = tanh(v * 1.3) * 0.6
	engine_p = AudioStreamPlayer.new()
	engine_p.stream = _stream(rate, eng, true)
	engine_p.volume_db = -30.0
	add_child(engine_p)

	# ветер
	var wind := PackedFloat32Array()
	wind.resize(11025)
	var y := 0.0
	for i in 11025:
		y += 0.3 * (randf_range(-1.0, 1.0) - y)
		wind[i] = y * 0.9
	wind_p = AudioStreamPlayer.new()
	wind_p.stream = _stream(11025, wind, true)
	wind_p.volume_db = -40.0
	add_child(wind_p)

	# нитро
	var n := int(0.9 * rate)
	var nit := PackedFloat32Array()
	nit.resize(n)
	y = 0.0
	for i in n:
		var t2 := float(i) / rate
		var k := t2 / 0.9
		y += (0.05 + 0.5 * k) * (randf_range(-1.0, 1.0) - y)
		nit[i] = (y * 1.6 + sin(TAU * (180.0 + 500.0 * k) * t2) * 0.15) * sin(PI * k) * 0.8
	sounds["nitro"] = _stream(rate, nit)

	# авария
	n = int(1.0 * rate)
	var cr := PackedFloat32Array()
	cr.resize(n)
	y = 0.0
	for i in n:
		var t3 := float(i) / rate
		y += 0.3 * (randf_range(-1.0, 1.0) - y)
		cr[i] = y * exp(-t3 * 4.0) * 1.2 + sin(TAU * 55.0 * t3) * exp(-t3 * 5.0) * 0.9
	sounds["crash"] = _stream(rate, cr)

	# проезд рядом
	n = int(0.25 * rate)
	var sw := PackedFloat32Array()
	sw.resize(n)
	y = 0.0
	for i in n:
		var k2 := float(i) / n
		y += 0.15 * (randf_range(-1.0, 1.0) - y)
		sw[i] = y * sin(PI * k2) * 1.4
	sounds["swish"] = _stream(rate, sw)

	sounds["coin"] = _stream(rate, _notes([1319.0, 1760.0], 0.07, rate, 12.0))
	sounds["power"] = _stream(rate, _notes([523.0, 659.0, 784.0, 1047.0], 0.07, rate, 8.0))
	sounds["mission"] = _stream(rate, _notes([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.1, rate, 5.0))
	sounds["click"] = _stream(rate, _notes([880.0], 0.05, rate, 30.0, true))

	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		sfx_pool.append(p)

	music_p = AudioStreamPlayer.new()
	music_p.stream = _make_music()
	music_p.volume_db = -9.0
	add_child(music_p)

	AudioServer.set_bus_mute(0, not bool(save.sound))
	engine_p.play()
	wind_p.play()
	music_p.play()
	audio_ready = true


func _make_music() -> AudioStreamWAV:
	var rate := 11025
	var beat := 0.5
	var n := int(rate * beat * 16.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots := [55.0, 43.65, 65.41, 49.0]
	var arps := [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66]]
	var pat := [0, 1, 2, 1]
	for i in n:
		var t := float(i) / rate
		var bar := int(t / (beat * 4.0)) % 4
		var tb := fmod(t, beat)
		var t8 := fmod(t, beat * 0.5)
		var e8 := clampf(t8 / 0.005, 0.0, 1.0) * (1.0 - t8 / (beat * 0.5))
		var fb: float = roots[bar]
		var bass := (2.0 * fmod(t * fb, 1.0) - 1.0) * e8 * e8
		var t16 := fmod(t, beat * 0.25)
		var e16 := clampf(t16 / 0.003, 0.0, 1.0) * (1.0 - t16 / (beat * 0.25))
		var step := int(t / (beat * 0.25)) % 4
		var chord: Array = arps[bar]
		var fa: float = chord[pat[step]]
		var arp := (1.0 if fmod(t * fa, 1.0) < 0.5 else -1.0) * e16 * e16
		var kf := 50.0 + 150.0 * exp(-tb * 40.0)
		var kick := sin(TAU * kf * tb) * exp(-tb * 14.0)
		var hat := 0.0
		if tb >= beat * 0.5:
			hat = randf_range(-1.0, 1.0) * exp(-(tb - beat * 0.5) * 60.0)
		var v := bass * 0.35 + arp * 0.10 + kick * 0.55 + hat * 0.08
		buf[i] = tanh(v) * 0.6
	return _stream(rate, buf, true)


func _sfx(key: String) -> void:
	if not audio_ready or not sounds.has(key):
		return
	var p: AudioStreamPlayer = sfx_pool[sfx_idx % sfx_pool.size()]
	sfx_idx += 1
	p.stream = sounds[key]
	p.play()


func _update_audio(delta: float) -> void:
	if not audio_ready:
		return
	var active := running or crash_t > 0.0
	var s := clampf(speed / 80.0, 0.0, 1.2)
	engine_p.pitch_scale = 0.75 + s * 2.6 + (0.25 if boosting else 0.0)
	engine_p.volume_db = lerpf(engine_p.volume_db, -7.0 if active else -40.0, 4.0 * delta)
	wind_p.volume_db = lerpf(wind_p.volume_db, lerpf(-40.0, -10.0, clampf(s, 0.0, 1.0)) if active else -60.0, 4.0 * delta)
	music_p.volume_db = lerpf(music_p.volume_db, -15.0 if active else -9.0, 2.0 * delta)
	if boosting and not nitro_sound_on:
		nitro_sound_on = true
		_sfx("nitro")
	elif not boosting:
		nitro_sound_on = false


var nitro_sound_on := false

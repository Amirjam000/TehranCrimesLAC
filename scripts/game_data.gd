extends Node

# ==============================================================================
# TEHRAN CRIMES LAC — Global Game Data, Catalogs & Persistent Tuning Save
# ==============================================================================

const SAVE_PATH := "user://tehran_crimes_lac_v1.json"
const GAME_PORT := 7000
const WORLD_HALF := 1500.0
const ROAD_W := 36.0
const ROAD_X: Array[float] = [-1040.0, -520.0, 0.0, 520.0, 1040.0]
const ROAD_Z: Array[float] = [-1040.0, -520.0, 0.0, 520.0, 1040.0]

const AZADI_POS := Vector3(0.0, 0.0, 0.0)
const MILAD_POS := Vector3(-520.0, 0.0, -760.0)
const AIRPORT_POS := Vector3(-980.0, 0.0, 520.0)
const STADIUM_POS := Vector3(520.0, 0.0, 260.0)

const GARAGES := [
	{"id": "garage_azadi", "name": "گاراژ تیونینگ آزادی", "pos": Vector3(235.0, 0.0, 55.0)},
	{"id": "garage_milad", "name": "گاراژ تیونینگ میلاد", "pos": Vector3(-280.0, 0.0, -560.0)}
]

# Two Primary Selectable Spawn Points (+ extra fast-travel landmarks)
const SPAWN_POINTS := [
	{
		"id": "azadi", "primary": true,
		"name": "اسپاون ۱: میدان آزادی", "short": "میدان آزادی",
		"desc": "مرکز تهران، ماشین‌های ایرانی، گاراژ تیونینگ و استادیوم",
		"pos": Vector3(0.0, 1.2, 128.0), "yaw": PI
	},
	{
		"id": "milad", "primary": true,
		"name": "اسپاون ۲: برج میلاد", "short": "برج میلاد",
		"desc": "شمال تهران، پای برج میلاد، هلی‌پد و ماشین‌های اسپرت",
		"pos": Vector3(-520.0, 1.2, -642.0), "yaw": PI
	},
	{
		"id": "airport", "primary": false,
		"name": "فرودگاه مهرآباد (هواپیما و هلیکوپتر)", "short": "فرودگاه مهرآباد",
		"desc": "باند پرواز هواپیمای کوچک سسنا و هلی‌پد",
		"pos": Vector3(-930.0, 1.2, 620.0), "yaw": PI
	},
	{
		"id": "stadium", "primary": false,
		"name": "استادیوم فوتبال LAC", "short": "استادیوم آزادی",
		"desc": "زمین فوتبال پیاده و ماشینی",
		"pos": Vector3(520.0, 1.2, 368.0), "yaw": PI
	},
	{
		"id": "garage", "primary": false,
		"name": "گاراژ تیونینگ تهران", "short": "گاراژ تیونینگ",
		"desc": "تقویت قطعات موتور، توربو، زره و رنگ",
		"pos": Vector3(235.0, 1.2, 84.0), "yaw": PI
	}
]

const CHARACTERS := [
	{"id": "arash", "name": "آرش (راننده)", "role": "Street Racer", "jacket": Color("#d90429"), "pants": Color("#1e293b"), "skin": Color("#e7b999"), "hair": Color("#111111"), "accent": Color("#ffffff"), "visor": false, "speed": 1.06, "hp": 0},
	{"id": "sara", "name": "سارا (مامور ویژه)", "role": "Tactical Agent", "jacket": Color("#18181b"), "pants": Color("#27272a"), "skin": Color("#f1c7a6"), "hair": Color("#3b1f14"), "accent": Color("#00e5ff"), "visor": true, "speed": 1.09, "hp": 15},
	{"id": "mamad", "name": "ممد شوتی", "role": "Tehran Mechanic", "jacket": Color("#1d4ed8"), "pants": Color("#1e3a8a"), "skin": Color("#dca580"), "hair": Color("#1f1f1f"), "accent": Color("#facc15"), "visor": false, "speed": 1.02, "hp": 25},
	{"id": "kazemi", "name": "سروان کاظمی", "role": "Tehran Police", "jacket": Color("#0f766e"), "pants": Color("#134e4a"), "skin": Color("#e2b08d"), "hair": Color("#1e293b"), "accent": Color("#fbbf24"), "visor": true, "speed": 1.04, "hp": 30},
	{"id": "rad", "name": "کاپیتان راد", "role": "Ace Pilot", "jacket": Color("#7c2d12"), "pants": Color("#334155"), "skin": Color("#e7bc98"), "hair": Color("#0f172a"), "accent": Color("#f97316"), "visor": true, "speed": 1.05, "hp": 20},
	{"id": "cyber", "name": "شبح سایبری", "role": "Cyber Ghost", "jacket": Color("#111827"), "pants": Color("#0f172a"), "skin": Color("#d6b4a1"), "hair": Color("#00f5d4"), "accent": Color("#ff2e93"), "visor": true, "speed": 1.12, "hp": 25}
]

const VEHICLES := [
	{"id": "pride131", "name": "پراید ۱۳۱", "category": "car", "model": "res://assets/models/car_pride131.glb", "color": "#f8fafc", "engine_force": 380.0, "max_speed": 42.0, "hp": 140.0, "wheel_x": 0.86, "wheel_f": 1.28, "wheel_r": -1.26},
	{"id": "peykan", "name": "پیکان جوانان", "category": "car", "model": "res://assets/models/car_peykan.glb", "color": "#f59e0b", "engine_force": 370.0, "max_speed": 41.0, "hp": 175.0, "wheel_x": 0.88, "wheel_f": 1.34, "wheel_r": -1.32},
	{"id": "samand", "name": "سمند LX", "category": "car", "model": "res://assets/models/car_samand.glb", "color": "#cbd5e1", "engine_force": 440.0, "max_speed": 48.0, "hp": 205.0, "wheel_x": 0.92, "wheel_f": 1.40, "wheel_r": -1.38},
	{"id": "pars_elx", "name": "پژو پارس ELX شوتی", "category": "car", "model": "res://assets/models/car_pars_elx.glb", "color": "#ffffff", "engine_force": 580.0, "max_speed": 62.0, "hp": 195.0, "wheel_x": 0.92, "wheel_f": 1.42, "wheel_r": -1.40},
	{"id": "dena_turbo", "name": "دنا پلاس توربو", "category": "car", "model": "res://assets/models/car_dena_turbo.glb", "color": "#dc2626", "engine_force": 620.0, "max_speed": 66.0, "hp": 220.0, "wheel_x": 0.94, "wheel_f": 1.44, "wheel_r": -1.40},
	{"id": "nissan_blue", "name": "نیسان آبی زامیاد", "category": "car", "model": "res://assets/models/car_nissan_blue.glb", "color": "#1d4ed8", "engine_force": 520.0, "max_speed": 50.0, "hp": 380.0, "wheel_x": 0.98, "wheel_f": 1.46, "wheel_r": -1.45},
	{"id": "taxi", "name": "تاکسی زرد تهران", "category": "car", "model": "res://assets/models/car_taxi.glb", "color": "#facc15", "engine_force": 450.0, "max_speed": 50.0, "hp": 185.0, "wheel_x": 0.92, "wheel_f": 1.40, "wheel_r": -1.38},
	{"id": "police", "name": "پلیس تهران ۱۱۰", "category": "car", "model": "res://assets/models/car_police.glb", "color": "#f8fafc", "engine_force": 610.0, "max_speed": 64.0, "hp": 260.0, "wheel_x": 0.92, "wheel_f": 1.42, "wheel_r": -1.40, "police": true},
	{"id": "honda125", "name": "موتور هوندا CG 125", "category": "bike", "model": "res://assets/models/bike_honda125.glb", "color": "#e11d48", "engine_force": 40.0, "max_speed": 48.0, "hp": 110.0},
	{"id": "superbike", "name": "موتور سنگین ریس ۱۰۰۰", "category": "bike", "model": "res://assets/models/bike_superbike.glb", "color": "#06b6d4", "engine_force": 58.0, "max_speed": 72.0, "hp": 125.0},
	{"id": "dirtbike", "name": "موتور کراس ۲۵۰", "category": "bike", "model": "res://assets/models/bike_dirtbike.glb", "color": "#22c55e", "engine_force": 46.0, "max_speed": 54.0, "hp": 130.0},
	{"id": "helicopter", "name": "هلیکوپتر تهران Bell-412", "category": "helicopter", "model": "res://assets/models/helicopter_bell412.glb", "color": "#1e293b", "engine_force": 36.0, "max_speed": 62.0, "hp": 340.0},
	{"id": "airplane", "name": "هواپیمای کوچک سسنا", "category": "plane", "model": "res://assets/models/plane_cessna.glb", "color": "#f8fafc", "engine_force": 44.0, "max_speed": 86.0, "hp": 300.0}
]

const WEAPONS := [
	{"id": "fist", "name": "مشت و لگد", "icon": "👊", "melee": true, "rate": 0.30, "damage": 30.0, "range": 4.2, "kb": 16.0, "ammo": -1, "auto": false},
	{"id": "bat", "name": "چوب بیسبال", "icon": "🏏", "melee": true, "rate": 0.44, "damage": 48.0, "range": 5.0, "kb": 26.0, "ammo": -1, "auto": false},
	{"id": "pistol", "name": "کلت ۹ میلیمتری", "icon": "🔫", "melee": false, "rate": 0.24, "damage": 32.0, "range": 140.0, "pellets": 1, "spread": 0.018, "ammo": 96, "auto": false},
	{"id": "smg", "name": "یوزی SMG", "icon": "⚡", "melee": false, "rate": 0.085, "damage": 20.0, "range": 120.0, "pellets": 1, "spread": 0.045, "ammo": 200, "auto": true},
	{"id": "ak47", "name": "کلاشینکف AK-47", "icon": "🪖", "melee": false, "rate": 0.115, "damage": 34.0, "range": 180.0, "pellets": 1, "spread": 0.025, "ammo": 180, "auto": true},
	{"id": "shotgun", "name": "شاتگان شکاری", "icon": "💥", "melee": false, "rate": 0.65, "damage": 22.0, "range": 75.0, "pellets": 6, "spread": 0.095, "ammo": 40, "auto": false},
	{"id": "sniper", "name": "اسنایپر دراگونوف", "icon": "🎯", "melee": false, "rate": 0.90, "damage": 120.0, "range": 360.0, "pellets": 1, "spread": 0.002, "ammo": 28, "auto": false, "zoom": true},
	{"id": "rpg", "name": "آرپی‌جی RPG-7", "icon": "🚀", "melee": false, "rate": 1.20, "damage": 220.0, "range": 240.0, "explosive": true, "blast": 20.0, "ammo": 10, "auto": false},
	{"id": "grenade", "name": "نارنجک دستی", "icon": "💣", "melee": false, "rate": 0.85, "damage": 185.0, "range": 70.0, "grenade": true, "blast": 18.0, "ammo": 12, "auto": false}
]

const GAME_MODES := [
	{"id": "freeroam", "name": "آزاد (Free Roam)", "icon": "🌆", "desc": "سندباکس آزاد در تهران بزرگ، پلیس، تیونینگ و پرواز"},
	{"id": "tdm", "name": "تیم دث‌مچ (TDM)", "icon": "⚔️", "desc": "تیم میدان آزادی در برابر تیم برج میلاد"},
	{"id": "zombie", "name": "بقای زامبی", "icon": "🧟", "desc": "موج‌های زامبی در شب نئونی تهران"},
	{"id": "race", "name": "مسابقه تهران", "icon": "🏁", "desc": "مسابقه چک‌پوینت بین میدان آزادی و برج میلاد"},
	{"id": "soccer", "name": "فوتبال LAC", "icon": "⚽", "desc": "فوتبال ماشینی و پیاده در استادیوم آزادی"}
]

const PAINT_COLORS := [
	"#f8fafc", "#18181b", "#dc2626", "#1d4ed8", "#f59e0b",
	"#16a34a", "#06b6d4", "#7c3aed", "#ec4899", "#94a3b8"
]

const NEON_COLORS := [
	"none", "#00f5d4", "#ff2244", "#a855f7", "#facc15", "#22ff66"
]

const RACE_CHECKPOINTS: Array[Vector3] = [
	Vector3(0, 4, 155), Vector3(0, 4, 520), Vector3(520, 4, 520),
	Vector3(520, 4, 0), Vector3(520, 4, -520), Vector3(0, 4, -520),
	Vector3(-520, 4, -520), Vector3(-1040, 4, -520), Vector3(-1040, 4, 0),
	Vector3(-520, 4, 0), Vector3(-210, 4, 0), Vector3(0, 4, 155)
]

var save_data: Dictionary = {
	"player_name": "بازیکن تهران",
	"cash": 300000,
	"character_id": "arash",
	"spawn_id": "azadi",
	"quality": "high",
	"tuning": {}
}

func _ready() -> void:
	load_save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed.keys():
			save_data[k] = parsed[k]

func persist_save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(save_data))

func get_vehicle_spec(veh_id: String) -> Dictionary:
	for v in VEHICLES:
		if v["id"] == veh_id:
			return v
	return VEHICLES[0]

func get_character_spec(char_id: String) -> Dictionary:
	for c in CHARACTERS:
		if c["id"] == char_id:
			return c
	return CHARACTERS[0]

func get_spawn_spec(spawn_id: String) -> Dictionary:
	for s in SPAWN_POINTS:
		if s["id"] == spawn_id:
			return s
	return SPAWN_POINTS[0]

func get_tuning(veh_id: String) -> Dictionary:
	var tun_map: Dictionary = save_data["tuning"]
	if not tun_map.has(veh_id):
		var spec := get_vehicle_spec(veh_id)
		tun_map[veh_id] = {
			"engine": 1,
			"turbo": 1,
			"brakes": 1,
			"armor": 1,
			"suspension": 2,
			"color": spec["color"],
			"neon": "none",
			"spoiler": false
		}
	return tun_map[veh_id]

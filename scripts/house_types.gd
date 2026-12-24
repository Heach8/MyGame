extends RefCounted
## Satın alınabilen ev çeşitleri: boyutları, kat ve oda düzeni, fiyatları.
## Kurallar (fiyat, yükseltme) game_save.gd'de; çizim house.gd'de. Ölçüler metre.
##
## "ic": her katın iç yarı genişliği (x) ve yarı derinliği (z); kapı ön duvarda (+z), ortada.
## "bolme": her kat için oda ayıran duvarlar [x konumu, kapı boşluğunun z ortası].
##   Duvarlar ön duvardan arka duvara uzanır; kapı boşluğu DOOR_W genişliğinde.
## "merdiven": iki katlı evlerde merdivenin yeri (yerel x, z); üst katta aynı yerde boşluk vardır.
## "dis": evin dışarıdan görünen gövdesi (genişlik, kat yüksekliği, derinlik).

const DOOR_W := 1.6
const FLOOR_H := 3.0
const STAIR_SIZE := Vector2(1.6, 3.2)  # merdivenin kapladığı yer (x, z)
const UPPER_OFFSET := Vector3(0, 0, -40)  # üst kat, alt katın 40 m kuzeyinde ayrı oda

const ORDER := ["sirin", "genis", "iki_katli", "villa"]

const TYPES := {
	"sirin": {
		"ad": "Şirin Ev", "fiyat": 0, "kat": 1, "oda": 1,
		"aciklama": "Tek odalı küçük ev",
		"ic": Vector2(5.0, 4.0), "bolme": [[]],
		"dis": Vector3(5.4, 3.0, 4.4),
	},
	"genis": {
		"ad": "Geniş Ev", "fiyat": 250, "kat": 1, "oda": 2,
		"aciklama": "Salon ve yatak odası",
		"ic": Vector2(8.0, 5.0), "bolme": [[[2.0, 1.5]]],
		"dis": Vector3(8.4, 3.0, 5.4),
	},
	"iki_katli": {
		"ad": "İki Katlı Ev", "fiyat": 450, "kat": 2, "oda": 4,
		"aciklama": "Merdivenli, 2 kat, 4 oda",
		"ic": Vector2(7.0, 5.0), "bolme": [[[1.0, 1.5]], [[0.0, 1.5]]],
		"merdiven": Vector2(-5.6, -2.6),
		"dis": Vector3(7.4, 3.0, 5.4),
	},
	"villa": {
		"ad": "Büyük Villa", "fiyat": 700, "kat": 2, "oda": 6,
		"aciklama": "2 kat, 6 oda, balkonlu",
		"ic": Vector2(9.0, 6.0), "bolme": [[[-3.0, 2.0], [3.0, 2.0]], [[-3.0, 2.0], [3.0, 2.0]]],
		"merdiven": Vector2(-7.6, -3.6),
		"dis": Vector3(9.6, 3.0, 6.6),
	},
}


static func valid(tip: String) -> bool:
	return TYPES.has(tip)


static func info(tip: String) -> Dictionary:
	return TYPES.get(tip, TYPES["sirin"])


static func floors(tip: String) -> int:
	return int(info(tip)["kat"])


## Katın alan adı: 0 -> "ic", 1 -> "ic2".
static func area_of(floor_index: int) -> String:
	return "ic" if floor_index == 0 else "ic2"


static func floor_of(area: String) -> int:
	return 1 if area == "ic2" else 0


static func is_inside(area: String) -> bool:
	return area == "ic" or area == "ic2"


static func half(tip: String) -> Vector2:
	return info(tip)["ic"]


## Kattaki oda ayıran duvarlar: [x, kapı z ortası].
static func partitions(tip: String, floor_index: int) -> Array:
	var all: Array = info(tip)["bolme"]
	return all[floor_index] if floor_index < all.size() else []


static func has_stairs(tip: String) -> bool:
	return floors(tip) > 1


## Merdivenin kapladığı yer (yerel x/z), merdiveni yoksa boş dikdörtgen.
static func stair_rect(tip: String) -> Rect2:
	if not has_stairs(tip):
		return Rect2()
	var c: Vector2 = info(tip)["merdiven"]
	return Rect2(c - STAIR_SIZE / 2.0, STAIR_SIZE)


## Merdivenin başı (alt kat) ve üst kattaki varış yeri (yerel x/z).
## Merdiven arkaya (-z) doğru çıkar: başı ön ucunda, üst katta boşluğun yanına varılır.
static func stair_bottom(tip: String) -> Vector2:
	var r := stair_rect(tip)
	return Vector2(r.get_center().x, r.end.y + 0.9)


static func stair_top(tip: String) -> Vector2:
	var r := stair_rect(tip)
	return Vector2(r.end.x + 1.0, r.get_center().y)


## Bahçede evin gövdesinin merkezi (yerel z). Evin arkası denize bakar, hep aynı çizgide durur.
const BACK_Z := 8.6


static func exterior_center_z(tip: String) -> float:
	var d: Vector3 = info(tip)["dis"]
	return BACK_Z - d.z / 2.0


## Evin ön yüzü (kapının olduğu duvar), bahçenin yerel z'si.
static func front_z(tip: String) -> float:
	var d: Vector3 = info(tip)["dis"]
	return BACK_Z - d.z


## Bahçede evin kapladığı yer: buraya eşya konamaz (biraz pay ile).
static func footprint(tip: String) -> Rect2:
	var d: Vector3 = info(tip)["dis"]
	var w := d.x + 0.6
	return Rect2(-w / 2.0, front_z(tip) - 0.5, w, d.z + 0.8)


## Bir evden ötekine geçince ödenecek altın (yalnızca daha büyük eve geçilebilir).
static func upgrade_cost(from_tip: String, to_tip: String) -> int:
	return maxi(0, int(info(to_tip)["fiyat"]) - int(info(from_tip)["fiyat"]))


static func is_upgrade(from_tip: String, to_tip: String) -> bool:
	return ORDER.find(to_tip) > ORDER.find(from_tip)

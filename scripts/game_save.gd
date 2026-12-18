extends RefCounted
## Oyuncunun ilerlemesi: altın, satın alınan eşyalar (çanta) ve evi.
## Bütün kurallar (satın alma, yerleştirme, kaldırma) burada; böylece testlerle denenebilir
## ve çok oyunculu aşamada aynı kurallar sunucuda da çalıştırılabilir.

const Catalog = preload("res://scripts/catalog.gd")
const AvatarData = preload("res://scripts/avatar_data.gd")
const Rewards = preload("res://scripts/rewards.gd")

const SAVE_PATH := "user://oyun.json"
const START_COINS := 150
const MAX_COINS := 999999
const MAX_ITEMS := 40  # bir alanda en fazla eşya (telefonda akıcı kalsın)

## Eşya koyulabilen iki alan. "ic": evin içi (adadan uzakta ayrı bir oda),
## "dis": evin bahçesi (adada, arsanın ortası origin). rect yerel x/z sınırları.
const AREAS := {
	"ic": {"origin": Vector3(150, 0, 0), "rect": Rect2(-4.4, -3.4, 8.8, 6.8)},
	"dis": {"origin": Vector3(0, 0, 20), "rect": Rect2(-6.0, -6.0, 12.0, 12.0)},
}
## Bahçede evin kapladığı yer (yerel); buraya eşya konamaz.
const HOUSE_FOOTPRINT := Rect2(-3.0, 0.4, 6.0, 5.2)

const WALL_COLORS := ["#fff1d6", "#ffe0e6", "#dff0ff", "#e6ffde", "#f4e1ff", "#ffffff", "#ffd9b8", "#c9e7e0"]
const ROOF_COLORS := ["#e35d5b", "#4f7cd6", "#f29e4c", "#8c6bd1", "#3f9a4e", "#ff7aa8", "#5a3825", "#34426b"]
const INNER_COLORS := ["#fff4e0", "#ffe3ec", "#e3f1ff", "#e9ffe3", "#efe3ff", "#fff9c4", "#d9f2f2", "#f5f5f5"]
const FLOOR_COLORS := ["#c98b52", "#a0612f", "#e8c79a", "#8fa1b3", "#f1e8d6", "#b48cff", "#6ad08a", "#5bb3ff"]


static func defaults() -> Dictionary:
	var out := {
		"coins": START_COINS,
		"bag": {},  # eşya -> adet (satın alınmış, henüz yerleştirilmemiş)
		"house": {
			"built": false,
			"wall": WALL_COLORS[0],
			"roof": ROOF_COLORS[0],
			"inner": INNER_COLORS[0],
			"floor": FLOOR_COLORS[0],
			"ic": [],  # [{"id", "x", "z", "rot"}] yerel konumlar
			"dis": [],
		},
	}
	out.merge(Rewards.defaults())
	return out


static func load_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return defaults()
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return defaults()
	return sanitize(data)


static func save(data: Dictionary) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Oyun kaydedilemedi")
		return
	file.store_string(JSON.stringify(sanitize(data)))


## Bozuk ya da elle değiştirilmiş kayıtları güvenli hale getirir.
static func sanitize(raw: Dictionary) -> Dictionary:
	var out := defaults()
	out["coins"] = clampi(int(raw.get("coins", START_COINS)), 0, MAX_COINS)
	var bag = raw.get("bag", {})
	if typeof(bag) == TYPE_DICTIONARY:
		for id in bag:
			if Catalog.ITEMS.has(str(id)):
				var n := clampi(int(bag[id]), 0, 99)
				if n > 0:
					out["bag"][str(id)] = n
	Rewards.sanitize(raw, out)
	var house = raw.get("house", {})
	if typeof(house) == TYPE_DICTIONARY:
		var h: Dictionary = out["house"]
		h["built"] = bool(house.get("built", false))
		for key in ["wall", "roof", "inner", "floor"]:
			var c := str(house.get(key, "")).to_lower()
			if AvatarData.is_hex_color(c):
				h[key] = c
		for area in AREAS:
			var list = house.get(area, [])
			if typeof(list) != TYPE_ARRAY:
				continue
			for item in list:
				if typeof(item) != TYPE_DICTIONARY or h[area].size() >= MAX_ITEMS:
					continue
				var id := str(item.get("id", ""))
				if not Catalog.ITEMS.has(id) or Catalog.ITEMS[id]["yer"] != area:
					continue
				var p := clamp_point(area, Vector2(float(item.get("x", 0)), float(item.get("z", 0))))
				h[area].append({"id": id, "x": p.x, "z": p.y, "rot": wrapf(float(item.get("rot", 0)), 0.0, TAU)})
	return out


static func can_afford(data: Dictionary, id: String) -> bool:
	return Catalog.ITEMS.has(id) and int(data["coins"]) >= int(Catalog.ITEMS[id]["fiyat"])


## Satın alır: altını düşer, eşyayı çantaya koyar. Parası yetmezse false.
static func buy(data: Dictionary, id: String) -> bool:
	if not can_afford(data, id):
		return false
	data["coins"] = int(data["coins"]) - int(Catalog.ITEMS[id]["fiyat"])
	data["bag"][id] = int(data["bag"].get(id, 0)) + 1
	return true


static func add_coins(data: Dictionary, amount: int) -> void:
	data["coins"] = clampi(int(data["coins"]) + amount, 0, MAX_COINS)


static func bag_count(data: Dictionary, id: String) -> int:
	return int(data["bag"].get(id, 0))


## Bu alana konabilecek, çantadaki eşyalar: [[id, adet], ...]
static func bag_for(data: Dictionary, area: String) -> Array:
	var out := []
	for id in Catalog.ITEMS:
		if Catalog.ITEMS[id]["yer"] == area and bag_count(data, id) > 0:
			out.append([id, bag_count(data, id)])
	return out


## Noktayı alanın sınırları içine çeker ve yarım metrelik ızgaraya oturtur.
static func clamp_point(area: String, p: Vector2) -> Vector2:
	var r: Rect2 = AREAS[area]["rect"]
	var x := clampf(snappedf(p.x, 0.5), r.position.x, r.end.x)
	var z := clampf(snappedf(p.y, 0.5), r.position.y, r.end.y)
	return Vector2(x, z)


## Bu noktaya eşya konabilir mi? (bahçede evin üstüne konamaz)
static func is_free_spot(area: String, p: Vector2) -> bool:
	if area == "dis" and HOUSE_FOOTPRINT.has_point(p):
		return false
	return true


## Çantadaki bir eşyayı alana koyar. Başarılıysa eşyanın listedeki sırası, değilse -1.
static func place(data: Dictionary, area: String, id: String, p: Vector2, rot: float = 0.0) -> int:
	if bag_count(data, id) <= 0 or Catalog.ITEMS[id]["yer"] != area:
		return -1
	var list: Array = data["house"][area]
	if list.size() >= MAX_ITEMS:
		return -1
	var q := clamp_point(area, p)
	if not is_free_spot(area, q):
		return -1
	data["bag"][id] = bag_count(data, id) - 1
	if data["bag"][id] <= 0:
		data["bag"].erase(id)
	list.append({"id": id, "x": q.x, "z": q.y, "rot": wrapf(rot, 0.0, TAU)})
	return list.size() - 1


## Yerleştirilmiş eşyayı başka yere taşır.
static func move(data: Dictionary, area: String, index: int, p: Vector2) -> bool:
	var list: Array = data["house"][area]
	if index < 0 or index >= list.size():
		return false
	var q := clamp_point(area, p)
	if not is_free_spot(area, q):
		return false
	list[index]["x"] = q.x
	list[index]["z"] = q.y
	return true


static func rotate_item(data: Dictionary, area: String, index: int) -> void:
	var list: Array = data["house"][area]
	if index >= 0 and index < list.size():
		list[index]["rot"] = wrapf(float(list[index]["rot"]) + PI / 2.0, 0.0, TAU)


## Yerleştirilmiş eşyayı kaldırıp çantaya geri koyar.
static func pick_up(data: Dictionary, area: String, index: int) -> bool:
	var list: Array = data["house"][area]
	if index < 0 or index >= list.size():
		return false
	var id: String = list[index]["id"]
	list.remove_at(index)
	data["bag"][id] = bag_count(data, id) + 1
	return true


## Verilen noktaya en yakın eşyanın sırası (en fazla max_dist uzaklıkta), yoksa -1.
static func nearest(data: Dictionary, area: String, p: Vector2, max_dist: float = 1.2) -> int:
	var best := -1
	var best_d := max_dist
	var list: Array = data["house"][area]
	for i in list.size():
		var d := p.distance_to(Vector2(float(list[i]["x"]), float(list[i]["z"])))
		if d <= best_d:
			best_d = d
			best = i
	return best

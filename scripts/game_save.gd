extends RefCounted
## Oyuncunun ilerlemesi: altın, satın alınan eşyalar (çanta), arsaları ve evleri.
## Bütün kurallar (satın alma, yerleştirme, kaldırma) burada; böylece testlerle denenebilir
## ve çok oyunculu aşamada aynı kurallar sunucuda da çalıştırılabilir.

const Catalog = preload("res://scripts/catalog.gd")
const AvatarData = preload("res://scripts/avatar_data.gd")
const Rewards = preload("res://scripts/rewards.gd")
const Plots = preload("res://scripts/plots.gd")
const Seasons = preload("res://scripts/seasons.gd")
const Pets = preload("res://scripts/pets.gd")
const Garden = preload("res://scripts/garden.gd")
const HouseTypes = preload("res://scripts/house_types.gd")

const SAVE_PATH := "user://oyun.json"
const START_COINS := 150
const MAX_COINS := 999999
const MAX_ITEMS := 40  # bir alanda en fazla eşya (telefonda akıcı kalsın)

## Her arsada eşya koyulabilen alanlar. "ic": evin alt katı, "ic2": üst katı (iki katlı evlerde;
## ikisi de adadan uzakta ayrı odalar), "dis": evin bahçesi (arsanın ortası origin).
## Sınırlar yerel x/z; evin içi ev çeşidine göre değişir (house_types.gd), dünyadaki yeri plots.gd'de.
const AREA_NAMES := ["ic", "ic2", "dis"]
const GARDEN_RECT := Rect2(-Plots.HALF, -Plots.HALF, Plots.HALF * 2.0, Plots.HALF * 2.0)

const WALL_COLORS := ["#fff1d6", "#ffe0e6", "#dff0ff", "#e6ffde", "#f4e1ff", "#ffffff", "#ffd9b8", "#c9e7e0"]
const ROOF_COLORS := ["#e35d5b", "#4f7cd6", "#f29e4c", "#8c6bd1", "#3f9a4e", "#ff7aa8", "#5a3825", "#34426b"]
const INNER_COLORS := ["#fff4e0", "#ffe3ec", "#e3f1ff", "#e9ffe3", "#efe3ff", "#fff9c4", "#d9f2f2", "#f5f5f5"]
const FLOOR_COLORS := ["#c98b52", "#a0612f", "#e8c79a", "#8fa1b3", "#f1e8d6", "#b48cff", "#6ad08a", "#5bb3ff"]


static func defaults() -> Dictionary:
	var out := {
		"coins": START_COINS,
		"bag": {},  # eşya -> adet (satın alınmış, henüz yerleştirilmemiş)
		"plots": {},  # sahip olunan arsalar: arsa -> ev (house_defaults biçiminde)
		"dolap": [],  # Giyim ve Kuaför'den alınan aksesuar, saç modeli ve desenler
		"ambar": {},  # bahçeden toplanan ürünler: ürün -> adet
	}
	out.merge(Rewards.defaults())
	out.merge(Seasons.defaults())
	out.merge(Pets.defaults())
	return out


## Yeni alınan bir arsanın evi (henüz kurulmamış).
static func house_defaults() -> Dictionary:
	return {
		"built": false,
		"tip": "sirin",  # ev çeşidi (house_types.gd)
		"wall": WALL_COLORS[0],
		"roof": ROOF_COLORS[0],
		"inner": INNER_COLORS[0],
		"floor": FLOOR_COLORS[0],
		"ic": [],  # [{"id", "x", "z", "rot"}] yerel konumlar
		"ic2": [],  # üst kat
		"dis": [],
	}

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
			if Catalog.valid_key(str(id)):
				var n := clampi(int(bag[id]), 0, 99)
				if n > 0:
					out["bag"][str(id)] = n
	Rewards.sanitize(raw, out)
	Seasons.sanitize(raw, out)
	Pets.sanitize(raw, out)
	Garden.sanitize_stock(raw, out)
	var closet = raw.get("dolap", [])
	if typeof(closet) == TYPE_ARRAY:
		for id in closet:
			if AvatarData.STYLE_ITEMS.has(str(id)) and not out["dolap"].has(str(id)):
				out["dolap"].append(str(id))
	var plots = raw.get("plots", {})
	if typeof(plots) == TYPE_DICTIONARY:
		for pid in plots:
			if Plots.index_of(str(pid)) >= 0 and typeof(plots[pid]) == TYPE_DICTIONARY:
				out["plots"][str(pid)] = sanitize_house(plots[pid])
	# v0.6/v0.7 kayıtları: tek ev vardı ve ilk arsadaydı (aynı yer, aynı yön)
	var old = raw.get("house", {})
	if typeof(old) == TYPE_DICTIONARY and not out["plots"].has("a1"):
		var h := sanitize_house(old)
		if h["built"] or not h["ic"].is_empty() or not h["dis"].is_empty():
			out["plots"]["a1"] = h
	return out


static func sanitize_house(house: Dictionary) -> Dictionary:
	var h := house_defaults()
	h["built"] = bool(house.get("built", false))
	var tip := str(house.get("tip", "sirin"))
	h["tip"] = tip if HouseTypes.valid(tip) else "sirin"
	for key in ["wall", "roof", "inner", "floor"]:
		var c := str(house.get(key, "")).to_lower()
		if AvatarData.is_hex_color(c):
			h[key] = c
	for area in AREA_NAMES:
		var list = house.get(area, [])
		if typeof(list) != TYPE_ARRAY or not has_area(h["tip"], area):
			continue
		for item in list:
			if typeof(item) != TYPE_DICTIONARY or h[area].size() >= MAX_ITEMS:
				continue
			var id := str(item.get("id", ""))
			if not Catalog.ITEMS.has(id) or Catalog.ITEMS[id]["yer"] != shop_area(area):
				continue
			var rot := wrapf(snappedf(float(item.get("rot", 0)), PI / 2.0), 0.0, TAU)
			var p := clamp_point(area, Vector2(float(item.get("x", 0)), float(item.get("z", 0))), h["tip"], id, rot)
			var entry := {"id": id, "x": p.x, "z": p.y, "rot": rot}
			var renk := str(item.get("renk", "")).to_lower()
			if not renk.is_empty() and Catalog.colors_of(id).has(renk.trim_prefix("#")):
				entry["renk"] = renk
			if id == "tarla":
				Garden.sanitize_tarla(item, entry)
			h[area].append(entry)
	return h


# ---------- arsalar ----------

static func owns(data: Dictionary, pid: String) -> bool:
	return data["plots"].has(pid)


## Arsayı satın alır. Parası yetmezse ya da zaten alınmışsa false.
static func buy_plot(data: Dictionary, pid: String) -> bool:
	var p := Plots.find(pid)
	if p.is_empty() or owns(data, pid) or int(data["coins"]) < int(p["fiyat"]):
		return false
	data["coins"] = int(data["coins"]) - int(p["fiyat"])
	data["plots"][pid] = house_defaults()
	return true


# ---------- ev çeşitleri ----------

static func house_tip(data: Dictionary, pid: String) -> String:
	return str(data["plots"][pid].get("tip", "sirin")) if owns(data, pid) else "sirin"


## Arsaya seçilen çeşit evi kurar ve fiyatını öder. Ev zaten kuruluysa ya da altın yetmezse false.
static func build_house(data: Dictionary, pid: String, tip: String) -> bool:
	if not owns(data, pid) or not HouseTypes.valid(tip) or data["plots"][pid]["built"]:
		return false
	var price := int(HouseTypes.info(tip)["fiyat"])
	if int(data["coins"]) < price:
		return false
	data["coins"] = int(data["coins"]) - price
	data["plots"][pid]["tip"] = tip
	data["plots"][pid]["built"] = true
	return true


## Kurulu evi daha büyük bir eve çevirir; aradaki fark ödenir, eşyalar yerinde kalır.
static func upgrade_house(data: Dictionary, pid: String, tip: String) -> bool:
	if not owns(data, pid) or not HouseTypes.valid(tip) or not data["plots"][pid]["built"]:
		return false
	var old := house_tip(data, pid)
	if not HouseTypes.is_upgrade(old, tip):
		return false
	var cost := HouseTypes.upgrade_cost(old, tip)
	if int(data["coins"]) < cost:
		return false
	data["coins"] = int(data["coins"]) - cost
	data["plots"][pid]["tip"] = tip
	return true


static func any_built(data: Dictionary) -> bool:
	for pid in data["plots"]:
		if data["plots"][pid]["built"]:
			return true
	return false


# ---------- eşyalar ----------

static func can_afford(data: Dictionary, id: String) -> bool:
	id = Catalog.base_id(id)
	return Catalog.ITEMS.has(id) and int(data["coins"]) >= int(Catalog.ITEMS[id]["fiyat"])


## Satın alır: altını düşer, eşyayı (seçilen renkte) çantaya koyar. Parası yetmezse false.
static func buy(data: Dictionary, id: String, color: String = "") -> bool:
	if not can_afford(data, id):
		return false
	var key := Catalog.make_key(id, color)
	data["coins"] = int(data["coins"]) - int(Catalog.ITEMS[Catalog.base_id(id)]["fiyat"])
	data["bag"][key] = int(data["bag"].get(key, 0)) + 1
	return true


# ---------- giyim ve kuaför ----------

static func owns_style(data: Dictionary, id: String) -> bool:
	return data["dolap"].has(id)


## Dükkândan aksesuar, saç modeli ya da desen alır. Zaten varsa ya da altın yetmezse false.
static func buy_style(data: Dictionary, id: String) -> bool:
	if not AvatarData.STYLE_ITEMS.has(id) or owns_style(data, id):
		return false
	var price := int(AvatarData.STYLE_ITEMS[id]["fiyat"])
	if int(data["coins"]) < price:
		return false
	data["coins"] = int(data["coins"]) - price
	data["dolap"].append(id)
	return true


static func add_coins(data: Dictionary, amount: int) -> void:
	data["coins"] = clampi(int(data["coins"]) + amount, 0, MAX_COINS)


static func bag_count(data: Dictionary, id: String) -> int:
	return int(data["bag"].get(id, 0))


## Bu alana konabilecek, çantadaki eşyalar: [[id, adet], ...]
static func bag_for(data: Dictionary, area: String) -> Array:
	var out := []
	var order := Catalog.ITEMS.keys()
	for key in data["bag"]:
		var id := Catalog.base_id(str(key))
		if Catalog.ITEMS.has(id) and Catalog.ITEMS[id]["yer"] == shop_area(area) and bag_count(data, key) > 0:
			out.append([str(key), bag_count(data, key)])
	out.sort_custom(func(a, b):
		var ia := order.find(Catalog.base_id(a[0]))
		var ib := order.find(Catalog.base_id(b[0]))
		return ia < ib if ia != ib else str(a[0]) < str(b[0]))
	return out


## Eşyanın hangi mağazadan geldiği alan: evin iki katı da "ic" (mobilya).
static func shop_area(area: String) -> String:
	return "ic" if HouseTypes.is_inside(area) else "dis"


## Bu ev çeşidinde bu alan var mı? (üst kat yalnızca iki katlı evlerde)
static func has_area(tip: String, area: String) -> bool:
	return area != "ic2" or HouseTypes.floors(tip) > 1


## Alanın yerel x/z sınırı. Evin içinde duvarların iç yüzü.
static func area_rect(area: String, tip: String = "sirin") -> Rect2:
	if area == "dis":
		return GARDEN_RECT
	var h := HouseTypes.half(tip)
	return Rect2(-h, h * 2.0)


## Döndürülmüş eşyanın yarı genişliği (x) ve yarı derinliği (z).
static func half_extents(id: String, rot: float) -> Vector2:
	id = Catalog.base_id(id)
	if id.is_empty() or not Catalog.ITEMS.has(id):
		return Vector2(0.25, 0.25)
	var f := Catalog.footprint(id) / 2.0
	var quarter := int(round(wrapf(rot, 0.0, TAU) / (PI / 2.0))) % 2
	return Vector2(f.y, f.x) if quarter == 1 else f


## Eşyanın yerde kapladığı dikdörtgen (yerel).
static func item_rect(id: String, p: Vector2, rot: float) -> Rect2:
	var e := half_extents(id, rot)
	return Rect2(p - e, e * 2.0)


## Noktayı yarım metrelik ızgaraya oturtur ve alanın içine çeker. Evin içinde eşyanın
## kenarı duvara dayanabilir ama duvarın içine giremez (televizyon arkasını duvara verebilsin).
static func clamp_point(area: String, p: Vector2, tip: String = "sirin", id: String = "", rot: float = 0.0) -> Vector2:
	var r := area_rect(area, tip)
	var x := snappedf(p.x, 0.5)
	var z := snappedf(p.y, 0.5)
	if area == "dis":
		return Vector2(clampf(x, r.position.x, r.end.x), clampf(z, r.position.y, r.end.y))
	var e := half_extents(id, rot) + Vector2(0.03, 0.03)
	return Vector2(_clamp_in(x, r.position.x + e.x, r.end.x - e.x), _clamp_in(z, r.position.y + e.y, r.end.y - e.y))


static func _clamp_in(v: float, lo: float, hi: float) -> float:
	return (lo + hi) / 2.0 if lo > hi else clampf(v, lo, hi)


## Bu noktaya eşya konabilir mi? Bahçede evin üstüne; evin içinde oda duvarlarına,
## merdivene ve giriş kapısının önüne konamaz.
static func is_free_spot(area: String, p: Vector2, tip: String = "sirin", id: String = "", rot: float = 0.0) -> bool:
	if area == "dis":
		return not HouseTypes.footprint(tip).has_point(p)
	var rect := item_rect(id, p, rot).grow(-0.05)
	for b in blocked_rects(area, tip):
		if rect.intersects(b):
			return false
	return true


## Evin içinde eşya konamayan yerler: oda duvarları, merdiven ve önü, giriş kapısının önü.
static func blocked_rects(area: String, tip: String) -> Array:
	var out := []
	var h := HouseTypes.half(tip)
	var fl := HouseTypes.floor_of(area)
	for w in HouseTypes.partitions(tip, fl):
		out.append(Rect2(float(w[0]) - 0.12, -h.y, 0.24, h.y * 2.0))
	if HouseTypes.has_stairs(tip):
		out.append(HouseTypes.stair_rect(tip).grow(0.1))
		var spot := HouseTypes.stair_bottom(tip) if fl == 0 else HouseTypes.stair_top(tip)
		out.append(Rect2(spot - Vector2(0.6, 0.6), Vector2(1.2, 1.2)))
	if fl == 0:
		out.append(Rect2(-0.9, h.y - 1.4, 1.8, 1.4))
	return out


## Çantadaki bir eşyayı alana koyar. Başarılıysa eşyanın listedeki sırası, değilse -1.
static func place(data: Dictionary, pid: String, area: String, key: String, p: Vector2, rot: float = 0.0) -> int:
	var id := Catalog.base_id(key)
	if not owns(data, pid) or bag_count(data, key) <= 0 or Catalog.ITEMS[id]["yer"] != shop_area(area):
		return -1
	var tip := house_tip(data, pid)
	if not has_area(tip, area):
		return -1
	var list: Array = data["plots"][pid][area]
	if list.size() >= MAX_ITEMS:
		return -1
	rot = wrapf(snappedf(rot, PI / 2.0), 0.0, TAU)
	var q := clamp_point(area, p, tip, id, rot)
	if not is_free_spot(area, q, tip, id, rot):
		return -1
	data["bag"][key] = bag_count(data, key) - 1
	if data["bag"][key] <= 0:
		data["bag"].erase(key)
	var entry := {"id": id, "x": q.x, "z": q.y, "rot": rot}
	if key.contains("@"):
		entry["renk"] = Catalog.key_color_of(key)
	list.append(entry)
	return list.size() - 1


## Yerleştirilmiş eşyayı başka yere taşır.
static func move(data: Dictionary, pid: String, area: String, index: int, p: Vector2) -> bool:
	var list: Array = data["plots"][pid][area]
	if index < 0 or index >= list.size():
		return false
	var it: Dictionary = list[index]
	var tip := house_tip(data, pid)
	var q := clamp_point(area, p, tip, it["id"], float(it["rot"]))
	if not is_free_spot(area, q, tip, it["id"], float(it["rot"])):
		return false
	it["x"] = q.x
	it["z"] = q.y
	return true


## Eşyayı çeyrek tur döndürür; dönünce duvara taşarsa içeri çekilir, sığmazsa dönmez.
static func rotate_item(data: Dictionary, pid: String, area: String, index: int) -> bool:
	var list: Array = data["plots"][pid][area]
	if index < 0 or index >= list.size():
		return false
	var it: Dictionary = list[index]
	var tip := house_tip(data, pid)
	var rot := wrapf(float(it["rot"]) + PI / 2.0, 0.0, TAU)
	var q := clamp_point(area, Vector2(float(it["x"]), float(it["z"])), tip, it["id"], rot)
	if not is_free_spot(area, q, tip, it["id"], rot):
		return false
	it["rot"] = rot
	it["x"] = q.x
	it["z"] = q.y
	return true


## Yerleştirilmiş eşyayı kaldırıp çantaya geri koyar.
static func pick_up(data: Dictionary, pid: String, area: String, index: int) -> bool:
	var list: Array = data["plots"][pid][area]
	if index < 0 or index >= list.size():
		return false
	var key := Catalog.make_key(list[index]["id"], str(list[index].get("renk", "")))
	list.remove_at(index)
	data["bag"][key] = bag_count(data, key) + 1
	return true


## Dokunulan noktadaki eşyanın sırası, yoksa -1. Önce üstüne dokunulan eşyalar (küçük olan
## önce: halının üstündeki sandalye seçilsin), sonra en fazla max_dist uzaktaki en yakın eşya.
## skip: seçili eşya (taşırken kendisine yakın bir yere dokunulabilsin).
static func nearest(data: Dictionary, pid: String, area: String, p: Vector2, max_dist: float = 0.9, skip: int = -1) -> int:
	var list: Array = data["plots"][pid][area]
	var best := -1
	var best_area := INF
	for i in list.size():
		if i == skip:
			continue
		var it: Dictionary = list[i]
		var r := item_rect(it["id"], Vector2(float(it["x"]), float(it["z"])), float(it["rot"])).grow(0.2)
		if r.has_point(p) and r.get_area() < best_area:
			best_area = r.get_area()
			best = i
	if best >= 0:
		return best
	var best_d := max_dist
	for i in list.size():
		if i == skip:
			continue
		var d := p.distance_to(Vector2(float(list[i]["x"]), float(list[i]["z"])))
		if d <= best_d:
			best_d = d
			best = i
	return best

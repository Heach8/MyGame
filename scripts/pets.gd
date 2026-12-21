extends RefCounted
## Evcil hayvan kuralları: sahiplenme, mama, besleme, sevme ve evde kalma.
## Tokluk gerçek saate göre yavaşça azalır (12 saatte doludan boşa); hayvan hiç ölmez ya da
## kaçmaz, yalnızca acıkınca "Acıktım!" der ve yavaşlar. Görüntü pet.gd'de.

const AvatarData = preload("res://scripts/avatar_data.gd")

const KINDS := {
	"kedi": {"ad": "Kedi", "renkler": ["#f29e4c", "#9a9aa6", "#34343d", "#fff8ee", "#e8c79a"]},
	"kopek": {"ad": "Köpek", "renkler": ["#a0612f", "#e8c79a", "#34343d", "#fff8ee", "#d48a4e"]},
	"tavsan": {"ad": "Tavşan", "renkler": ["#fff8ee", "#b9b4ad", "#8a5a3b", "#e8c79a", "#34343d"]},
}
const NAMES := ["Pamuk", "Boncuk", "Fıstık", "Zeytin", "Tarçın", "Minnoş", "Karamel", "Bulut", "Şeker", "Duman", "Limon", "Cimcime"]
const ADOPT_PRICE := 50
const FOOD_PRICE := 5
const MAX_PETS := 3
const MAX_FOOD := 99
const HUNGER_HOURS := 12.0  # tokluk 100'den 0'a bu kadar saatte iner
const FOOD_FILL := 40.0
const CARROT_FILL := 50.0  # tavşan bahçedeki havucu çok sever
const HUNGRY := 30.0


static func defaults() -> Dictionary:
	return {"pets": [], "mama": 0}


static func now_unix() -> int:
	return int(Time.get_unix_time_from_system())


static func can_adopt(data: Dictionary) -> bool:
	return data["pets"].size() < MAX_PETS and int(data["coins"]) >= ADOPT_PRICE


## Hayvanı sahiplenir (altını düşer). Başarılıysa true.
static func adopt(data: Dictionary, kind: String, color: String, pet_name: String, now: int) -> bool:
	if not KINDS.has(kind) or not can_adopt(data):
		return false
	data["coins"] = int(data["coins"]) - ADOPT_PRICE
	data["pets"].append({
		"tur": kind,
		"renk": color if AvatarData.is_hex_color(color) else KINDS[kind]["renkler"][0],
		"ad": clean_name(pet_name, data["pets"].size()),
		"tok": 100.0,
		"zaman": now,
		"sevgi": 0,
		"evde": false,
	})
	return true


static func clean_name(text: String, n: int = 0) -> String:
	if AvatarData.clean_name(text) == "Oyuncu" and text.strip_edges() != "Oyuncu":
		return NAMES[n % NAMES.size()]
	return AvatarData.clean_name(text)


## Şu anki tokluk (0..100).
static func fullness(pet: Dictionary, now: int) -> float:
	var hours := maxf(0.0, float(now - int(pet["zaman"]))) / 3600.0
	return clampf(float(pet["tok"]) - hours * 100.0 / HUNGER_HOURS, 0.0, 100.0)


static func is_hungry(pet: Dictionary, now: int) -> bool:
	return fullness(pet, now) < HUNGRY


static func buy_food(data: Dictionary, count: int = 1) -> bool:
	if count <= 0 or int(data["coins"]) < FOOD_PRICE * count or int(data["mama"]) + count > MAX_FOOD:
		return false
	data["coins"] = int(data["coins"]) - FOOD_PRICE * count
	data["mama"] = int(data["mama"]) + count
	return true


## Hayvanı besler: önce mama, mama yoksa tavşana bahçeden havuç. Neyle beslendiyse onu döndürür
## ("mama", "havuc"); yiyecek yoksa ya da hayvan zaten tokken boş yazı.
static func feed(data: Dictionary, i: int, now: int) -> String:
	if i < 0 or i >= data["pets"].size():
		return ""
	var pet: Dictionary = data["pets"][i]
	var full := fullness(pet, now)
	if full >= 95.0:
		return ""
	var food := ""
	var fill := FOOD_FILL
	if int(data["mama"]) > 0:
		food = "mama"
		data["mama"] = int(data["mama"]) - 1
	elif pet["tur"] == "tavsan" and int(data.get("ambar", {}).get("havuc", 0)) > 0:
		food = "havuc"
		fill = CARROT_FILL
		data["ambar"]["havuc"] = int(data["ambar"]["havuc"]) - 1
		if data["ambar"]["havuc"] <= 0:
			data["ambar"].erase("havuc")
	else:
		return ""
	pet["tok"] = minf(100.0, full + fill)
	pet["zaman"] = now
	pet["sevgi"] = mini(int(pet["sevgi"]) + 1, 9999)
	return food


static func love(data: Dictionary, i: int) -> void:
	if i >= 0 and i < data["pets"].size():
		data["pets"][i]["sevgi"] = mini(int(data["pets"][i]["sevgi"]) + 1, 9999)


static func set_home(data: Dictionary, i: int, home: bool) -> void:
	if i >= 0 and i < data["pets"].size():
		data["pets"][i]["evde"] = home


static func sanitize(raw: Dictionary, out: Dictionary) -> void:
	out["mama"] = clampi(int(raw.get("mama", 0)), 0, MAX_FOOD)
	var list = raw.get("pets", [])
	if typeof(list) != TYPE_ARRAY:
		return
	for p in list:
		if typeof(p) != TYPE_DICTIONARY or out["pets"].size() >= MAX_PETS:
			continue
		var kind := str(p.get("tur", ""))
		if not KINDS.has(kind):
			continue
		var color := str(p.get("renk", "")).to_lower()
		out["pets"].append({
			"tur": kind,
			"renk": color if AvatarData.is_hex_color(color) else KINDS[kind]["renkler"][0],
			"ad": clean_name(str(p.get("ad", "")), out["pets"].size()),
			"tok": clampf(float(p.get("tok", 100.0)), 0.0, 100.0),
			"zaman": maxi(0, int(p.get("zaman", 0))),
			"sevgi": clampi(int(p.get("sevgi", 0)), 0, 9999),
			"evde": bool(p.get("evde", false)),
		})

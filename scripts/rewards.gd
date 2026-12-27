extends RefCounted
## Altın kazanma kuralları: günlük hediye ve günlük görevler.
## Tarihler "YYYY-AA-GG" yazısıdır; testlerde istenen gün verilebilsin diye hep dışarıdan gelir.

const Seasons = preload("res://scripts/seasons.gd")

## Art arda gelinen günlere göre hediye (7. günden sonra hep en büyüğü).
const DAILY := [20, 30, 40, 50, 60, 80, 100]
const TASKS_PER_DAY := 3  # adadaki görevler
const LUNA_PER_DAY := 3  # lunapark görevleri

## Görevler: ad, hangi olayla ilerlediği, hedef sayı, ödül. "ev": true olanlar ev kurulunca çıkar.
## "luna": true olanlar lunapark görevleridir; her gün bunlardan ayrıca 3 tane seçilir.
const TASKS := {
	"altin_10": {"ad": "10 altın topla", "olay": "altin", "hedef": 10, "odul": 20},
	"altin_25": {"ad": "25 altın topla", "olay": "altin", "hedef": 25, "odul": 40},
	"satin_al": {"ad": "Mağazadan bir eşya al", "olay": "satin_al", "hedef": 1, "odul": 20},
	"zipla_20": {"ad": "20 kere zıpla", "olay": "zipla", "hedef": 20, "odul": 15},
	"magaza_gez": {"ad": "Bir mağazaya gir", "olay": "magaza", "hedef": 1, "odul": 10},
	"arsa_al": {"ad": "Haritadan bir arsa satın al", "olay": "arsa_al", "hedef": 1, "odul": 30, "evsiz": true},
	"ev_kur": {"ad": "Arsana evini kur", "olay": "ev_kur", "hedef": 1, "odul": 30, "evsiz": true},
	"yerlestir_2": {"ad": "Evine 2 eşya yerleştir", "olay": "yerlestir", "hedef": 2, "odul": 25, "ev": true},
	"eve_gir": {"ad": "Evine gir", "olay": "eve_gir", "hedef": 1, "odul": 10, "ev": true},
	"boya": {"ad": "Evini boya", "olay": "boya", "hedef": 1, "odul": 15, "ev": true},
	"kardan_adam": {"ad": "Meydanda kardan adam yap", "olay": "kardan_adam", "hedef": 1, "odul": 20, "kis": true},
	"agac_sus": {"ad": "Yılbaşı ağacına 3 süs tak", "olay": "agac_sus", "hedef": 3, "odul": 15, "kis": true},
	"kiyafet_al": {"ad": "Giyim ve Kuaför'den bir şey al", "olay": "kiyafet_al", "hedef": 1, "odul": 20},
	"hayvan_al": {"ad": "Hayvan Dostları'ndan bir dost sahiplen", "olay": "hayvan_al", "hedef": 1, "odul": 30, "hayvansiz": true},
	"besle": {"ad": "Dostunu besle", "olay": "besle", "hedef": 1, "odul": 15, "hayvan": true},
	"sev_5": {"ad": "Dostunu 5 kere sev", "olay": "sev", "hedef": 5, "odul": 15, "hayvan": true},
	"tohum_ek": {"ad": "Bahçendeki tarlaya tohum ek", "olay": "ek", "hedef": 1, "odul": 15, "ev": true},
	"hasat": {"ad": "Bahçenden ürün topla", "olay": "hasat", "hedef": 1, "odul": 25, "ev": true},
	"pazar_sat": {"ad": "Manav Pazarı'nda ürün sat", "olay": "pazar_sat", "hedef": 1, "odul": 15, "ev": true},
	"balon_oyna": {"ad": "Balon Patlat oyna", "olay": "balon_oyna", "hedef": 1, "odul": 20, "luna": true},
	"balon_30": {"ad": "30 balon patlat", "olay": "balon", "hedef": 30, "odul": 30, "luna": true},
	"kostebek_oyna": {"ad": "Köstebek Vur oyna", "olay": "kostebek_oyna", "hedef": 1, "odul": 20, "luna": true},
	"kostebek_20": {"ad": "20 köstebek vur", "olay": "kostebek", "hedef": 20, "odul": 30, "luna": true},
	"ordek_oyna": {"ad": "Ördek Avı oyna", "olay": "ordek_oyna", "hedef": 1, "odul": 20, "luna": true},
	"ordek_15": {"ad": "15 ördek vur", "olay": "ordek", "hedef": 15, "odul": 30, "luna": true},
	"araba_oyna": {"ad": "Araba Yarışı yap", "olay": "araba_oyna", "hedef": 1, "odul": 20, "luna": true},
	"araba_birinci": {"ad": "Araba yarışında birinci ol", "olay": "araba", "hedef": 1, "odul": 30, "luna": true},
	"dolap": {"ad": "Dönme dolaba bin", "olay": "dolap", "hedef": 1, "odul": 15, "luna": true},
	"karinca": {"ad": "Atlıkarıncaya bin", "olay": "karinca", "hedef": 1, "odul": 15, "luna": true},
	"lunapark": {"ad": "Köprüden lunaparka git", "olay": "lunapark", "hedef": 1, "odul": 10, "luna": true},
}


static func defaults() -> Dictionary:
	return {
		"daily": {"last": "", "streak": 0},
		"tasks": {"date": "", "list": []},
	}


static func today() -> String:
	return Time.get_date_string_from_system()


static func yesterday_of(day: String) -> String:
	var t := Time.get_unix_time_from_datetime_string(day + "T12:00:00")
	return Time.get_date_string_from_unix_time(t - 86400)


static func is_date(s: String) -> bool:
	return s.length() == 10 and s[4] == "-" and s[7] == "-" and s.replace("-", "").is_valid_int()


# ---------- günlük hediye ----------

## Bugün hediye alınmadıysa: {"gun": kaçıncı gün (1..), "altin": miktar}; alındıysa boş sözlük.
static func daily_pending(data: Dictionary, day: String) -> Dictionary:
	var d: Dictionary = data["daily"]
	if d["last"] == day:
		return {}
	var streak := int(d["streak"]) + 1 if d["last"] == yesterday_of(day) else 1
	return {"gun": streak, "altin": DAILY[mini(streak, DAILY.size()) - 1]}


## Hediyeyi verir, verilen altını döndürür (bugün zaten alındıysa 0).
static func claim_daily(data: Dictionary, day: String) -> int:
	var p := daily_pending(data, day)
	if p.is_empty():
		return 0
	data["daily"] = {"last": day, "streak": p["gun"]}
	data["coins"] = int(data["coins"]) + int(p["altin"])
	return int(p["altin"])


# ---------- günlük görevler ----------

## Bugünün görevleri yoksa seçer (her gün aynı gün için hep aynı görevler):
## 3 ada görevi ve 3 lunapark görevi. Eski sürümden kalan listede lunapark görevi yoksa eklenir.
static func ensure_tasks(data: Dictionary, day: String) -> void:
	var t: Dictionary = data["tasks"]
	if t["date"] == day and not t["list"].is_empty():
		if not t["list"].any(func(x): return is_luna(x["id"])):
			t["list"].append_array(_pick(_pool(data, true, day), LUNA_PER_DAY, hash(day + "luna")))
		return
	var list := _pick(_pool(data, false, day), TASKS_PER_DAY, hash(day))
	list.append_array(_pick(_pool(data, true, day), LUNA_PER_DAY, hash(day + "luna")))
	data["tasks"] = {"date": day, "list": list}


static func is_luna(id: String) -> bool:
	return TASKS.has(id) and TASKS[id].get("luna", false)


static func _pool(data: Dictionary, luna: bool, day: String = "") -> Array:
	var built := false
	for pid in data["plots"]:
		built = built or bool(data["plots"][pid]["built"])
	var pets: bool = not data.get("pets", []).is_empty()
	var winter := Seasons.is_winter(Seasons.from_day(day))
	var pool := []
	for id in TASKS:
		if is_luna(id) != luna:
			continue
		if TASKS[id].get("kis", false) and not winter:
			continue
		if TASKS[id].get("hayvan", false) and not pets:
			continue
		if TASKS[id].get("hayvansiz", false) and pets:
			continue
		if TASKS[id].get("ev", false) and not built:
			continue
		if TASKS[id].get("evsiz", false) and built:
			continue
		pool.append(id)
	pool.sort()
	return pool


static func _pick(pool: Array, count: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var list := []
	while list.size() < count and not pool.is_empty():
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		# aynı olaydan iki görev olmasın (ör. iki "altın topla")
		if list.any(func(x): return TASKS[x["id"]]["olay"] == TASKS[id]["olay"]):
			continue
		list.append({"id": id, "ilerleme": 0, "bitti": false})
	return list


## Bir şey olduğunda çağrılır (altın toplandı, zıplandı...). Biten görevlerin ödülünü verir,
## bitenleri [[görev adı, ödül], ...] olarak döndürür.
static func task_event(data: Dictionary, event: String, amount: int, day: String) -> Array:
	ensure_tasks(data, day)
	var done := []
	for t in data["tasks"]["list"]:
		var def: Dictionary = TASKS[t["id"]]
		if t["bitti"] or def["olay"] != event:
			continue
		t["ilerleme"] = mini(int(t["ilerleme"]) + amount, int(def["hedef"]))
		if t["ilerleme"] >= int(def["hedef"]):
			t["bitti"] = true
			data["coins"] = int(data["coins"]) + int(def["odul"])
			done.append([def["ad"], int(def["odul"])])
	return done


static func tasks_done_count(data: Dictionary) -> int:
	var n := 0
	for t in data["tasks"]["list"]:
		if t["bitti"]:
			n += 1
	return n


static func sanitize(raw: Dictionary, out: Dictionary) -> void:
	var d = raw.get("daily", {})
	if typeof(d) == TYPE_DICTIONARY and is_date(str(d.get("last", ""))):
		out["daily"] = {"last": str(d["last"]), "streak": clampi(int(d.get("streak", 0)), 0, 9999)}
	var t = raw.get("tasks", {})
	if typeof(t) == TYPE_DICTIONARY and is_date(str(t.get("date", ""))) and typeof(t.get("list")) == TYPE_ARRAY:
		var list := []
		for item in t["list"]:
			if typeof(item) == TYPE_DICTIONARY and TASKS.has(str(item.get("id", ""))) and list.size() < TASKS_PER_DAY + LUNA_PER_DAY:
				var id := str(item["id"])
				list.append({"id": id, "ilerleme": clampi(int(item.get("ilerleme", 0)), 0, int(TASKS[id]["hedef"])), "bitti": bool(item.get("bitti", false))})
		out["tasks"] = {"date": str(t["date"]), "list": list}

extends RefCounted
## Altın kazanma kuralları: günlük hediye ve günlük görevler.
## Tarihler "YYYY-AA-GG" yazısıdır; testlerde istenen gün verilebilsin diye hep dışarıdan gelir.

## Art arda gelinen günlere göre hediye (7. günden sonra hep en büyüğü).
const DAILY := [20, 30, 40, 50, 60, 80, 100]
const TASKS_PER_DAY := 3

## Görevler: ad, hangi olayla ilerlediği, hedef sayı, ödül. "ev": true olanlar ev kurulunca çıkar.
const TASKS := {
	"altin_10": {"ad": "10 altın topla", "olay": "altin", "hedef": 10, "odul": 20},
	"altin_25": {"ad": "25 altın topla", "olay": "altin", "hedef": 25, "odul": 40},
	"satin_al": {"ad": "Mağazadan bir eşya al", "olay": "satin_al", "hedef": 1, "odul": 20},
	"balon_oyna": {"ad": "Balon oyununu oyna", "olay": "balon_oyna", "hedef": 1, "odul": 20},
	"balon_30": {"ad": "30 balon patlat", "olay": "balon", "hedef": 30, "odul": 30},
	"zipla_20": {"ad": "20 kere zıpla", "olay": "zipla", "hedef": 20, "odul": 15},
	"magaza_gez": {"ad": "Bir mağazaya gir", "olay": "magaza", "hedef": 1, "odul": 10},
	"arsa_al": {"ad": "Haritadan bir arsa satın al", "olay": "arsa_al", "hedef": 1, "odul": 30, "evsiz": true},
	"ev_kur": {"ad": "Arsana evini kur", "olay": "ev_kur", "hedef": 1, "odul": 30, "evsiz": true},
	"yerlestir_2": {"ad": "Evine 2 eşya yerleştir", "olay": "yerlestir", "hedef": 2, "odul": 25, "ev": true},
	"eve_gir": {"ad": "Evine gir", "olay": "eve_gir", "hedef": 1, "odul": 10, "ev": true},
	"boya": {"ad": "Evini boya", "olay": "boya", "hedef": 1, "odul": 15, "ev": true},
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

## Bugünün görevleri yoksa seçer (her gün aynı gün için hep aynı görevler).
static func ensure_tasks(data: Dictionary, day: String) -> void:
	var t: Dictionary = data["tasks"]
	if t["date"] == day and not t["list"].is_empty():
		return
	var built := false
	for pid in data["plots"]:
		built = built or bool(data["plots"][pid]["built"])
	var pool := []
	for id in TASKS:
		if TASKS[id].get("ev", false) and not built:
			continue
		if TASKS[id].get("evsiz", false) and built:
			continue
		pool.append(id)
	pool.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day)
	var list := []
	while list.size() < TASKS_PER_DAY and not pool.is_empty():
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		# aynı olaydan iki görev olmasın (ör. iki "altın topla")
		if list.any(func(x): return TASKS[x["id"]]["olay"] == TASKS[id]["olay"]):
			continue
		list.append({"id": id, "ilerleme": 0, "bitti": false})
	data["tasks"] = {"date": day, "list": list}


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
			if typeof(item) == TYPE_DICTIONARY and TASKS.has(str(item.get("id", ""))) and list.size() < TASKS_PER_DAY:
				var id := str(item["id"])
				list.append({"id": id, "ilerleme": clampi(int(item.get("ilerleme", 0)), 0, int(TASKS[id]["hedef"])), "bitti": bool(item.get("bitti", false))})
		out["tasks"] = {"date": str(t["date"]), "list": list}

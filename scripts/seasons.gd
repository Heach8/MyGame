extends RefCounted
## Kış ve yılbaşı kuralları: hangi günler kış, yılbaşı gecesi ne zaman, ağaç süsleme ve
## kardan adam yapma ilerlemesi. Tarih hep dışarıdan verilir ({"year", "month", "day", "hour"}),
## böylece testlerde istenen gün denenebilir. Görüntü tarafı winter.gd'de.

const ORNAMENTS := 12  # ağaca takılan süs sayısı; sonuncusu tepedeki yıldız
const SNOWMAN_STEPS := 5  # alt top, orta top, kafa, yüz, şapka ve atkı
const SNOWMAN_COUNT := 3  # meydandaki kardan adam yeri
const TREE_REWARD := 30
const SNOWMAN_REWARD := 15


static func now() -> Dictionary:
	return Time.get_datetime_dict_from_system()


## Aralık, Ocak ve Şubat kıştır: adaya kar yağar.
static func is_winter(dt: Dictionary) -> bool:
	return [12, 1, 2].has(int(dt.get("month", 0)))


## Kış sezonunun adı: Aralık'ın yılı (2027 Ocak'ı hâlâ "2026" kışıdır).
static func season(dt: Dictionary) -> String:
	var y := int(dt.get("year", 0))
	return str(y if int(dt.get("month", 0)) == 12 else y - 1)


## 31 Aralık 18.00'den 1 Ocak sabah 6.00'ya kadar yılbaşı gecesi: gökyüzü kararır, havai fişekler patlar.
static func is_new_year_night(dt: Dictionary) -> bool:
	var m := int(dt.get("month", 0))
	var d := int(dt.get("day", 0))
	var h := int(dt.get("hour", 0))
	return (m == 12 and d == 31 and h >= 18) or (m == 1 and d == 1 and h < 6)


## Kutlanan yeni yıl (31 Aralık 2026 gecesi -> 2027).
static func new_year(dt: Dictionary) -> int:
	return int(dt.get("year", 0)) + (1 if int(dt.get("month", 0)) == 12 else 0)


## "YYYY-AA-GG" yazısından tarih sözlüğü (görevler bu biçimi kullanır).
static func from_day(day: String) -> Dictionary:
	if day.length() < 10:
		return {}
	return {"year": int(day.substr(0, 4)), "month": int(day.substr(5, 2)), "day": int(day.substr(8, 2)), "hour": 12}


static func defaults() -> Dictionary:
	return {"kis": {"sezon": "", "agac": 0, "kardan": _zeros()}}


static func _zeros() -> Array:
	var out := []
	for i in SNOWMAN_COUNT:
		out.append(0)
	return out


## Yeni kış geldiyse ağaç ve kardan adamlar baştan başlar.
static func ensure(data: Dictionary, dt: Dictionary) -> void:
	if str(data["kis"]["sezon"]) != season(dt):
		data["kis"] = {"sezon": season(dt), "agac": 0, "kardan": _zeros()}


static func tree_done(data: Dictionary) -> bool:
	return int(data["kis"]["agac"]) >= ORNAMENTS


## Ağaca bir süs takar. Ağaç bu süsle bittiyse verilen altını döndürür, yoksa 0.
static func decorate(data: Dictionary, dt: Dictionary) -> int:
	ensure(data, dt)
	if tree_done(data):
		return 0
	data["kis"]["agac"] = int(data["kis"]["agac"]) + 1
	if tree_done(data):
		data["coins"] = int(data["coins"]) + TREE_REWARD
		return TREE_REWARD
	return 0


static func snowman_stage(data: Dictionary, i: int) -> int:
	var list: Array = data["kis"]["kardan"]
	return int(list[i]) if i >= 0 and i < list.size() else 0


## Kardan adama bir parça ekler. Bu parçayla bittiyse verilen altını döndürür, yoksa 0.
static func build_snowman(data: Dictionary, dt: Dictionary, i: int) -> int:
	ensure(data, dt)
	if i < 0 or i >= SNOWMAN_COUNT or snowman_stage(data, i) >= SNOWMAN_STEPS:
		return 0
	data["kis"]["kardan"][i] = snowman_stage(data, i) + 1
	if snowman_stage(data, i) >= SNOWMAN_STEPS:
		data["coins"] = int(data["coins"]) + SNOWMAN_REWARD
		return SNOWMAN_REWARD
	return 0


static func sanitize(raw: Dictionary, out: Dictionary) -> void:
	var k = raw.get("kis", {})
	if typeof(k) != TYPE_DICTIONARY:
		return
	var s := str(k.get("sezon", ""))
	if not (s.length() == 4 and s.is_valid_int()):
		return
	var list := _zeros()
	var raw_list = k.get("kardan", [])
	if typeof(raw_list) == TYPE_ARRAY:
		for i in mini(raw_list.size(), SNOWMAN_COUNT):
			list[i] = clampi(int(raw_list[i]), 0, SNOWMAN_STEPS)
	out["kis"] = {"sezon": s, "agac": clampi(int(k.get("agac", 0)), 0, ORNAMENTS), "kardan": list}

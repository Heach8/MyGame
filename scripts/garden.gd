extends RefCounted
## Bahçe kuralları ve bitki görüntüleri: bahçeye konan "Ekim tarlası"na tohum ekilir,
## gerçek saatle büyür (sulanırsa daha hızlı), olunca toplanır ve ürünler ambara gider.
## Ambardaki ürünler Manav Pazarı'nda altına satılır.
## Ekilen tohum tarlanın kendi kaydında durur: {"id": "tarla", ..., "ekin", "ekim", "sulandi"}.

const MapBuilder = preload("res://scripts/map_builder.gd")

## tohum: tohumun fiyatı, sure: saniye, urun: kaç tane çıkar, fiyat: pazarda bir tanesi.
const PLANTS := {
	"havuc": {"ad": "Havuç", "tohum": 5, "sure": 120, "urun": 3, "fiyat": 4},
	"lale": {"ad": "Lale", "tohum": 6, "sure": 180, "urun": 2, "fiyat": 7},
	"domates": {"ad": "Domates", "tohum": 8, "sure": 240, "urun": 3, "fiyat": 6},
	"aycicegi": {"ad": "Ayçiçeği", "tohum": 10, "sure": 300, "urun": 2, "fiyat": 10},
	"cilek": {"ad": "Çilek", "tohum": 12, "sure": 360, "urun": 4, "fiyat": 6},
	"karpuz": {"ad": "Karpuz", "tohum": 20, "sure": 600, "urun": 1, "fiyat": 45},
}
const WATER_FACTOR := 0.6  # sulanan tarla bu kadar sürede olur
const MAX_STOCK := 999
const STAGE_NAMES := ["Tohum", "Filiz", "Büyüyor", "Hazır!"]


static func now_unix() -> int:
	return int(Time.get_unix_time_from_system())


static func is_planted(item: Dictionary) -> bool:
	return PLANTS.has(str(item.get("ekin", "")))


static func grow_time(item: Dictionary) -> float:
	var t := float(PLANTS[item["ekin"]]["sure"])
	return t * WATER_FACTOR if bool(item.get("sulandi", false)) else t


## 0..1 arası büyüme (1 = toplanmaya hazır).
static func growth(item: Dictionary, now: int) -> float:
	if not is_planted(item):
		return 0.0
	return clampf(float(now - int(item["ekim"])) / grow_time(item), 0.0, 1.0)


## -1 boş, 0 tohum, 1 filiz, 2 büyüyor, 3 hazır.
static func stage(item: Dictionary, now: int) -> int:
	if not is_planted(item):
		return -1
	var g := growth(item, now)
	if g >= 1.0:
		return 3
	if g >= 0.55:
		return 2
	if g >= 0.2:
		return 1
	return 0


static func remaining(item: Dictionary, now: int) -> int:
	if not is_planted(item):
		return 0
	return maxi(0, int(ceil(grow_time(item) - float(now - int(item["ekim"])))))


static func time_text(seconds: int) -> String:
	if seconds >= 60:
		return "%d dk" % int(ceil(seconds / 60.0))
	return "%d sn" % seconds


static func _tarla(data: Dictionary, pid: String, index: int) -> Dictionary:
	if not data["plots"].has(pid):
		return {}
	var list: Array = data["plots"][pid]["dis"]
	if index < 0 or index >= list.size() or list[index]["id"] != "tarla":
		return {}
	return list[index]


## Tohumu satın alıp boş tarlaya eker.
static func plant(data: Dictionary, pid: String, index: int, seed_id: String, now: int) -> bool:
	var t := _tarla(data, pid, index)
	if t.is_empty() or is_planted(t) or not PLANTS.has(seed_id):
		return false
	var cost := int(PLANTS[seed_id]["tohum"])
	if int(data["coins"]) < cost:
		return false
	data["coins"] = int(data["coins"]) - cost
	t["ekin"] = seed_id
	t["ekim"] = now
	t["sulandi"] = false
	return true


## Büyüyen tarlayı sular (bir kere): kalan süre kısalır.
static func water(data: Dictionary, pid: String, index: int, now: int) -> bool:
	var t := _tarla(data, pid, index)
	if t.is_empty() or not is_planted(t) or bool(t.get("sulandi", false)) or stage(t, now) >= 3:
		return false
	t["sulandi"] = true
	return true


## Olan ürünü toplayıp ambara koyar; kaç tane toplandığını döndürür.
static func harvest(data: Dictionary, pid: String, index: int, now: int) -> int:
	var t := _tarla(data, pid, index)
	if t.is_empty() or stage(t, now) < 3:
		return 0
	var id := str(t["ekin"])
	var n := int(PLANTS[id]["urun"])
	data["ambar"][id] = mini(int(data["ambar"].get(id, 0)) + n, MAX_STOCK)
	t.erase("ekin")
	t.erase("ekim")
	t.erase("sulandi")
	return n


## Ambardan ürün satar; kazanılan altını döndürür.
static func sell(data: Dictionary, id: String, count: int) -> int:
	var have := int(data["ambar"].get(id, 0))
	count = mini(count, have)
	if count <= 0 or not PLANTS.has(id):
		return 0
	var gold := count * int(PLANTS[id]["fiyat"])
	data["ambar"][id] = have - count
	if data["ambar"][id] <= 0:
		data["ambar"].erase(id)
	data["coins"] = int(data["coins"]) + gold
	return gold


static func sell_all(data: Dictionary) -> int:
	var total := 0
	for id in data["ambar"].keys():
		total += sell(data, id, int(data["ambar"][id]))
	return total


## Tarla kaydındaki ekin bilgisini temizler (bozuk kayıtlarda ekin silinir).
static func sanitize_tarla(raw: Dictionary, out: Dictionary) -> void:
	var id := str(raw.get("ekin", ""))
	if not PLANTS.has(id):
		return
	out["ekin"] = id
	out["ekim"] = clampi(int(raw.get("ekim", 0)), 0, now_unix() + 60)
	out["sulandi"] = bool(raw.get("sulandi", false))


static func sanitize_stock(raw: Dictionary, out: Dictionary) -> void:
	out["ambar"] = {}
	var a = raw.get("ambar", {})
	if typeof(a) != TYPE_DICTIONARY:
		return
	for id in a:
		if PLANTS.has(str(id)):
			var n := clampi(int(a[id]), 0, MAX_STOCK)
			if n > 0:
				out["ambar"][str(id)] = n


# ---------- görüntü ----------

## Tarlanın üstündeki bitkiler (3 x 3 sıra). Tarla 1.8 m kare, toprağın üstü y = 0.22.
static func make_crops(seed_id: String, st: int) -> Node3D:
	var node := Node3D.new()
	node.name = "Ekin"
	if st < 0:
		return node
	var leaf := MapBuilder.mat(Color("4caf50"))
	var leaf2 := MapBuilder.mat(Color("6ccf5f"))
	var soil := MapBuilder.mat(Color("6b4226"))
	var y0 := 0.22
	var spots := []
	for gx in [-0.5, 0.0, 0.5]:
		for gz in [-0.5, 0.0, 0.5]:
			spots.append(Vector3(gx, y0, gz))
	if seed_id == "karpuz" or seed_id == "aycicegi":
		spots = [Vector3(-0.35, y0, -0.35), Vector3(0.35, y0, 0.35)] if seed_id == "karpuz" else [Vector3(-0.4, y0, -0.3), Vector3(0.4, y0, -0.3), Vector3(-0.4, y0, 0.4), Vector3(0.4, y0, 0.4)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var h := MapBuilder.hash01(p.x * 7.0, p.z * 5.0, 3)
		if st == 0:
			var mound := _add(node, MapBuilder.sphere(0.12, 8, 5), soil, p)
			mound.scale = Vector3(1.0, 0.45, 1.0)
			continue
		if st == 1:
			for k in 2:
				var sp := _add(node, MapBuilder.sphere(0.06, 6, 4), leaf2, p + Vector3((k - 0.5) * 0.08, 0.07, 0))
				sp.scale = Vector3(1.0, 0.5, 1.8)
				sp.rotation.y = h * TAU + k * PI / 2.0
			continue
		var ripe := st >= 3
		match seed_id:
			"havuc":
				for k in 3:
					var l := _add(node, MapBuilder.cyl(0.0, 0.035, 0.34 if ripe else 0.24, 5), leaf, p + Vector3(0, 0.15, 0))
					l.rotation = Vector3(0.35, k * TAU / 3.0 + h, 0)
				if ripe:
					_add(node, MapBuilder.cyl(0.075, 0.02, 0.12, 10), MapBuilder.mat(Color("ff8c42")), p + Vector3(0, 0.03, 0))
			"domates":
				var bush := _add(node, MapBuilder.sphere(0.2 if ripe else 0.15, 10, 7), leaf, p + Vector3(0, 0.2, 0))
				bush.scale = Vector3(1, 1.2, 1)
				if ripe:
					for k in 3:
						var a := k * TAU / 3.0 + h * 3.0
						_add(node, MapBuilder.sphere(0.075, 10, 7), MapBuilder.mat(Color("e53935"), 0.3), p + Vector3(cos(a) * 0.17, 0.2 + (k % 2) * 0.1, sin(a) * 0.17))
			"cilek":
				for k in 3:
					var l := _add(node, MapBuilder.sphere(0.09, 8, 5), leaf2, p + Vector3(cos(k * 2.1 + h) * 0.08, 0.06, sin(k * 2.1 + h) * 0.08))
					l.scale = Vector3(1.2, 0.45, 1.2)
				if ripe:
					for k in 2:
						var b := _add(node, MapBuilder.cyl(0.0, 0.055, 0.1, 8), MapBuilder.mat(Color("ff2e4d"), 0.35), p + Vector3((k - 0.5) * 0.18, 0.05, 0.1))
						b.rotation.x = PI
			"lale":
				var stem_h := 0.42 if ripe else 0.28
				_add(node, MapBuilder.cyl(0.015, 0.015, stem_h, 5), leaf, p + Vector3(0, stem_h / 2.0, 0))
				var lf := _add(node, MapBuilder.sphere(0.06, 6, 4), leaf2, p + Vector3(0.04, 0.12, 0))
				lf.scale = Vector3(0.5, 2.2, 0.8)
				if ripe:
					var colors := ["ff5c7a", "ffcf33", "b48cff", "ff8c42"]
					var cup := _add(node, MapBuilder.cyl(0.08, 0.04, 0.13, 10), MapBuilder.mat(Color(colors[i % colors.size()]), 0.5), p + Vector3(0, stem_h + 0.05, 0))
					cup.scale = Vector3(1, 1, 1)
			"aycicegi":
				var hh := 1.15 if ripe else 0.6
				_add(node, MapBuilder.cyl(0.03, 0.04, hh, 6), leaf, p + Vector3(0, hh / 2.0, 0))
				for k in 2:
					var l := _add(node, MapBuilder.sphere(0.1, 8, 5), leaf2, p + Vector3((k - 0.5) * 0.2, hh * 0.45, 0))
					l.scale = Vector3(1.3, 0.35, 0.8)
				if ripe:
					var head := Node3D.new()
					head.position = p + Vector3(0, hh, 0.05)
					head.rotation.x = 1.2
					node.add_child(head)
					_add(head, MapBuilder.cyl(0.22, 0.22, 0.03, 16), MapBuilder.mat(Color("ffcf33")), Vector3.ZERO)
					_add(head, MapBuilder.cyl(0.11, 0.11, 0.05, 14), MapBuilder.mat(Color("6b4226")), Vector3(0, 0.01, 0))
			"karpuz":
				for k in 4:
					var l := _add(node, MapBuilder.sphere(0.13, 8, 5), leaf, p + Vector3(cos(k * 1.6) * 0.3, 0.05, sin(k * 1.6) * 0.3))
					l.scale = Vector3(1.2, 0.35, 1.2)
				var s := 0.3 if ripe else 0.15
				var melon := _add(node, MapBuilder.sphere(s, 16, 10), MapBuilder.mat(Color("3f9a4e"), 0.4), p + Vector3(0, s * 0.7, 0))
				melon.scale = Vector3(1.0, 0.8, 1.35)
				if ripe:
					for k in 3:
						var stripe := _add(node, MapBuilder.sphere(s * 1.01, 16, 10), MapBuilder.mat(Color("23733a"), 0.4), p + Vector3(0, s * 0.7, 0))
						stripe.scale = Vector3(0.18, 0.81, 1.36)
						stripe.rotation.z = (k - 1) * 0.6
	return node


static func _add(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

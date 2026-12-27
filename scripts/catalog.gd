extends RefCounted
## Mağazalarda satılan eşyalar ve bunların 3B modelleri (kodla üretilir, dış dosya yok).
## "yer": "ic" evin içine, "dis" bahçeye konur. "r": çarpışma yarıçapı (0 = içinden geçilir).

const MapBuilder = preload("res://scripts/map_builder.gd")
const Islands = preload("res://scripts/islands.gd")
const Visuals = preload("res://scripts/visuals.gd")

const ITEMS := {
	# --- Mobilya Mağazası (evin içi) ---
	"sandalye": {"ad": "Sandalye", "fiyat": 20, "yer": "ic", "r": 0.35, "renkler": ["c98b52", "ff7aa8", "5bb3ff", "6ad08a", "ffc23d"]},
	"saksi": {"ad": "Saksı çiçeği", "fiyat": 15, "yer": "ic", "r": 0.3, "renkler": ["c96f4a", "5bb3ff", "fffaf0", "ff7aa8", "b48cff"]},
	"abajur": {"ad": "Abajur", "fiyat": 25, "yer": "ic", "r": 0.25, "renkler": ["fff3b0", "ffc2dc", "bfe3ff", "dccbff", "c8f2c8"]},
	"hali": {"ad": "Halı", "fiyat": 30, "yer": "ic", "r": 0.0, "renkler": ["ff7aa8", "5bb3ff", "6ad08a", "ffc23d", "b48cff"]},
	"ayi": {"ad": "Oyuncak ayı", "fiyat": 35, "yer": "ic", "r": 0.3, "renkler": ["a0612f", "ff9ec4", "f5efe6", "8fa1b3", "ffc23d"]},
	"masa": {"ad": "Masa", "fiyat": 40, "yer": "ic", "r": 0.8, "renkler": ["c98b52", "fffaf0", "8a5a3b", "ff9ec4"]},
	"kitaplik": {"ad": "Kitaplık", "fiyat": 50, "yer": "ic", "r": 0.6, "renkler": ["8a5a3b", "fffaf0", "5bb3ff", "ff9ec4"]},
	"dolap": {"ad": "Gardırop", "fiyat": 55, "yer": "ic", "r": 0.6, "renkler": ["fff1d6", "ffd9e6", "d6ebff", "dff5d6", "e6dcff"]},
	"yatak": {"ad": "Yatak", "fiyat": 60, "yer": "ic", "r": 1.0, "renkler": ["ff7aa8", "5bb3ff", "6ad08a", "b48cff", "ffc23d"]},
	"kanepe": {"ad": "Kanepe", "fiyat": 80, "yer": "ic", "r": 1.0, "renkler": ["5bb3ff", "ff7aa8", "6ad08a", "ffc23d", "b48cff", "8a5a3b"]},
	"tv": {"ad": "Televizyon", "fiyat": 90, "yer": "ic", "r": 0.7, "renkler": ["2a2a35", "f5f5f5", "ff7aa8", "5bb3ff"]},
	"akvaryum": {"ad": "Akvaryum", "fiyat": 120, "yer": "ic", "r": 0.55},
	"hayvan_yatagi": {"ad": "Hayvan yatağı", "fiyat": 30, "yer": "ic", "r": 0.0, "renkler": ["b48cff", "ff7aa8", "5bb3ff", "6ad08a"]},
	# --- Bahçe Mağazası (dışarısı) ---
	"cicek": {"ad": "Çiçekler", "fiyat": 10, "yer": "dis", "r": 0.0},
	"tarla": {"ad": "Ekim tarlası", "fiyat": 20, "yer": "dis", "r": 0.0},
	"cit": {"ad": "Çit", "fiyat": 10, "yer": "dis", "r": 0.0, "renkler": ["ffffff", "ff9ec4", "8fd1ff", "8a5a3b"]},
	"kaya": {"ad": "Kaya", "fiyat": 15, "yer": "dis", "r": 0.85},
	"lamba": {"ad": "Sokak lambası", "fiyat": 25, "yer": "dis", "r": 0.3},
	"bank": {"ad": "Bank", "fiyat": 30, "yer": "dis", "r": 0.9},
	"cam": {"ad": "Çam ağacı", "fiyat": 35, "yer": "dis", "r": 0.7},
	"agac": {"ad": "Ağaç", "fiyat": 40, "yer": "dis", "r": 0.8},
	"salincak": {"ad": "Salıncak", "fiyat": 80, "yer": "dis", "r": 0.0, "renkler": ["e35d5b", "5bb3ff", "6ad08a", "b48cff"]},
	"kaydirak": {"ad": "Kaydırak", "fiyat": 90, "yer": "dis", "r": 0.9, "renkler": ["ff7aa8", "5bb3ff", "ffc23d", "6ad08a"]},
	"havuz": {"ad": "Havuz", "fiyat": 100, "yer": "dis", "r": 1.6},
}

## Renkli eşyalar çantada "kanepe@ff7aa8" gibi tutulur: eşya + seçilen renk (varsayılan renkte yalnız ad).
static func base_id(key: String) -> String:
	return key.get_slice("@", 0)


static func key_color_of(key: String) -> String:
	return "#" + key.get_slice("@", 1) if key.contains("@") else ""


static func colors_of(id: String) -> Array:
	id = base_id(id)
	return ITEMS[id].get("renkler", []) if ITEMS.has(id) else []


static func default_color(id: String) -> String:
	var c := colors_of(id)
	return "#" + str(c[0]) if not c.is_empty() else ""


## Çanta anahtarı: varsayılan renk ya da renk seçeneği yoksa yalnız eşyanın adı.
static func make_key(id: String, color: String) -> String:
	id = base_id(id)
	var hex := color.trim_prefix("#").to_lower()
	if hex.is_empty() or not colors_of(id).has(hex) or "#" + hex == default_color(id):
		return id
	return id + "@" + hex


static func valid_key(key: String) -> bool:
	if not ITEMS.has(base_id(key)):
		return false
	return not key.contains("@") or colors_of(key).has(key.get_slice("@", 1))


## Çarşı Adası'ndaki dükkânlar: ne sattıkları ve meydanın çevresinde nerede durdukları.
## "aci": Çarşı Adası'nın merkezinden bakınca yönü (derece, 0 = güney, 90 = doğu); ön yüzleri
## meydana bakar. "tur" eşya mağazası değilse (giyim, büyücü, hayvan, pazar) kendi ekranı açılır.
## Köprüler 316 (ana ada) ve 20 (lunapark) derecede, aralarında dükkân yok.
const SHOPS := {
	"mobilya": {"ad": "Mobilya Mağazası", "yer": "ic", "tur": "esya", "aci": 58.0, "duvar": "#f4e1ff", "tente": "#8c6bd1"},
	"bahce": {"ad": "Bahçe Mağazası", "yer": "dis", "tur": "esya", "aci": 102.0, "duvar": "#e6ffde", "tente": "#3f9a4e"},
	"pazar": {"ad": "Manav Pazarı", "yer": "", "tur": "pazar", "aci": 146.0, "duvar": "#fff9c4", "tente": "#e35d5b"},
	"hayvan": {"ad": "Hayvan Dostları", "yer": "", "tur": "hayvan", "aci": 190.0, "duvar": "#fff1d6", "tente": "#f29e4c"},
	"giyim": {"ad": "Giyim ve Kuaför", "yer": "", "tur": "giyim", "aci": 234.0, "duvar": "#ffe3ec", "tente": "#ff5fa2"},
	"buyucu": {"ad": "Büyücü Dükkânı", "yer": "", "tur": "buyucu", "aci": 278.0, "duvar": "#ece3ff", "tente": "#5b3fa8"},
}

## Dükkân binalarının merkezi Çarşı meydanının ortasından bu kadar uzakta; binalar bu kadar büyütülür.
const SHOP_RING := 21.0
const SHOP_SCALE := 1.3

## Adadaki ilk haritadan gelen ve MapBuilder'ın zaten çizebildiği türler.
## Eşyanın ana rengi hangi yüzeyle çizilir.
const FABRIC_ITEMS := {"yatak": "kumas", "kanepe": "kadife", "hali": "kumas", "hayvan_yatagi": "kadife", "ayi": "kadife"}
const WOOD_ITEMS := ["masa", "sandalye", "kitaplik", "dolap", "cit"]
const GLOSSY_ITEMS := ["kaydirak", "salincak", "tv", "abajur"]
const MAP_KINDS := ["cicek", "kaya", "lamba", "bank", "cam", "agac", "havuz"]


## Mağazanın sattığı eşyalar, ucuzdan pahalıya.
static func shop_items(shop: String) -> Array:
	var out := []
	if str(SHOPS[shop]["yer"]).is_empty():
		return out
	for id in ITEMS:
		if ITEMS[id]["yer"] == SHOPS[shop]["yer"]:
			out.append(id)
	out.sort_custom(func(a, b): return int(ITEMS[a]["fiyat"]) < int(ITEMS[b]["fiyat"]))
	return out


## Dükkân binasının ortası (dünya konumu).
static func shop_pos(shop: String) -> Vector3:
	var a := deg_to_rad(float(SHOPS[shop]["aci"]))
	var c := Islands.avm_center()
	return Vector3(c.x + sin(a) * SHOP_RING, 0, c.y + cos(a) * SHOP_RING)


## Binanın döndürülmesi: ön yüzü (yerel +z) meydanın ortasına bakar.
static func shop_yaw(shop: String) -> float:
	return deg_to_rad(float(SHOPS[shop]["aci"])) + PI


## Mağazanın kapısının önü (dünya konumu).
static func shop_door(shop: String) -> Vector3:
	var y := shop_yaw(shop)
	return shop_pos(shop) + Vector3(sin(y), 0, cos(y)) * (2.5 * SHOP_SCALE + 1.3)


static var _feet := {}


## Eşyanın yerde kapladığı yer (genişlik x, derinlik z), döndürülmeden. Modelden bir kez ölçülür.
static func footprint(id: String) -> Vector2:
	id = base_id(id)
	if _feet.has(id):
		return _feet[id]
	var n := make(id, false)
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var p: Node = m
		while p != null and p != n:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var b := xf * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	n.free()
	var out := Vector2(maxf(box.size.x, 0.3), maxf(box.size.z, 0.3))
	_feet[id] = out
	return out


## Eşyanın modeli. with_body: çarpışma eklensin mi (önizlemede gerekmez).
static func make(id: String, with_body: bool = true, color: String = "") -> Node3D:
	if MAP_KINDS.has(base_id(id)):
		id = base_id(id)
		var n := MapBuilder.make(id, 0, 0)
		if not with_body:
			for c in n.get_children():
				if c is StaticBody3D:
					c.free()
		n.position = Vector3.ZERO
		return n
	var key_color := key_color_of(id)
	id = base_id(id)
	if color.is_empty():
		color = key_color
	var node := Node3D.new()
	node.name = id
	var wood := _m("c98b52", 0.7)
	var dark_wood := _m("8a5a3b", 0.7)
	var white := _m("fffaf0", 0.9)
	var main := Color(color) if not color.is_empty() else Color(default_color(id) if not default_color(id).is_empty() else "ffffff")
	var acc := MapBuilder.mat(main, 0.85)
	var acc_light := MapBuilder.mat(main.lightened(0.22), 0.9)
	var acc_dark := MapBuilder.mat(main.darkened(0.25), 0.8)
	# gerçekçi yüzey: ahşap damarı, kumaş dokusu, cilalı plastik (renkler aynı kalır)
	Visuals.textured(wood, "mese", 1.6)
	Visuals.textured(dark_wood, "mese", 1.6)
	if FABRIC_ITEMS.has(id):
		Visuals.textured(white, "kumas", 3.0)
		for m in [acc, acc_light, acc_dark]:
			Visuals.textured(m, FABRIC_ITEMS[id], 2.5)
	elif WOOD_ITEMS.has(id):
		for m in [acc, acc_light, acc_dark]:
			Visuals.textured(m, "mese", 1.6)
	elif GLOSSY_ITEMS.has(id):
		for m in [acc, acc_light, acc_dark]:
			Visuals.glossy(m)
	match id:
		"yatak":
			_add(node, MapBuilder.rbox(Vector3(1.24, 0.3, 2.04), 0.05), wood, Vector3(0, 0.2, 0))
			for p in [Vector2(-0.55, -0.95), Vector2(0.55, -0.95), Vector2(-0.55, 0.95), Vector2(0.55, 0.95)]:
				_add(node, MapBuilder.cyl(0.04, 0.035, 0.1, 10), dark_wood, Vector3(p.x, 0.05, p.y))
			_add(node, MapBuilder.rbox(Vector3(1.12, 0.22, 1.94), 0.08), white, Vector3(0, 0.44, 0))
			_add(node, MapBuilder.rbox(Vector3(1.18, 0.1, 1.32), 0.045), acc, Vector3(0, 0.54, 0.3))
			_add(node, MapBuilder.rbox(Vector3(1.19, 0.11, 0.16), 0.05), white, Vector3(0, 0.545, -0.32))
			var pillow := _add(node, MapBuilder.rbox(Vector3(0.74, 0.16, 0.38), 0.075), white, Vector3(0, 0.62, -0.68))
			pillow.rotation.x = -0.12
			_add(node, MapBuilder.rbox(Vector3(1.26, 1.0, 0.1), 0.05), wood, Vector3(0, 0.55, -0.99))
			_add(node, MapBuilder.rbox(Vector3(1.0, 0.42, 0.04), 0.02), acc_light, Vector3(0, 0.75, -0.935))
		"kanepe":
			for p in [Vector2(-0.9, -0.35), Vector2(0.9, -0.35), Vector2(-0.9, 0.35), Vector2(0.9, 0.35)]:
				_add(node, MapBuilder.cyl(0.04, 0.03, 0.1, 10), dark_wood, Vector3(p.x, 0.05, p.y))
			_add(node, MapBuilder.rbox(Vector3(2.0, 0.3, 0.9), 0.08), acc, Vector3(0, 0.24, 0))
			for x in [-0.46, 0.46]:
				_add(node, MapBuilder.rbox(Vector3(0.9, 0.17, 0.72), 0.08), acc_light, Vector3(x, 0.47, 0.06))
				_add(node, MapBuilder.rbox(Vector3(0.88, 0.44, 0.18), 0.08), acc_light, Vector3(x, 0.72, -0.2))
			_add(node, MapBuilder.rbox(Vector3(2.0, 0.66, 0.24), 0.1), acc, Vector3(0, 0.66, -0.33))
			for x in [-0.99, 0.99]:
				_add(node, MapBuilder.rbox(Vector3(0.24, 0.56, 0.9), 0.11), acc, Vector3(x, 0.4, 0))
			var cushion := _add(node, MapBuilder.rbox(Vector3(0.36, 0.34, 0.12), 0.06), _m("ffc23d", 0.95), Vector3(-0.6, 0.72, -0.08))
			cushion.rotation = Vector3(-0.25, 0.2, 0.15)
		"masa":
			_add(node, MapBuilder.rbox(Vector3(1.4, 0.07, 0.9), 0.03), acc, Vector3(0, 0.76, 0))
			_add(node, MapBuilder.rbox(Vector3(1.26, 0.08, 0.76), 0.02), acc_dark, Vector3(0, 0.69, 0))
			for p in [Vector2(-0.6, -0.36), Vector2(0.6, -0.36), Vector2(-0.6, 0.36), Vector2(0.6, 0.36)]:
				_add(node, MapBuilder.cyl(0.04, 0.03, 0.72, 10), acc_dark, Vector3(p.x, 0.36, p.y))
			_add(node, MapBuilder.cyl(0.07, 0.1, 0.16, 16), _m("5bb3ff", 0.3), Vector3(0.3, 0.88, 0.1))
			for i in 3:
				var a := i * TAU / 3.0
				_add(node, MapBuilder.sphere(0.045, 10, 7), _m(["ff7aa8", "ffd23f", "ffffff"][i], 0.7), Vector3(0.3 + cos(a) * 0.04, 1.0, 0.1 + sin(a) * 0.04))
		"sandalye":
			for p in [Vector2(-0.19, -0.19), Vector2(0.19, -0.19), Vector2(-0.19, 0.19), Vector2(0.19, 0.19)]:
				_add(node, MapBuilder.cyl(0.025, 0.02, 0.44, 8), dark_wood, Vector3(p.x, 0.22, p.y))
			_add(node, MapBuilder.rbox(Vector3(0.46, 0.05, 0.46), 0.02), wood, Vector3(0, 0.45, 0))
			_add(node, MapBuilder.rbox(Vector3(0.42, 0.06, 0.42), 0.03), acc, Vector3(0, 0.5, 0.01))
			for x in [-0.19, 0.19]:
				_add(node, MapBuilder.cyl(0.022, 0.022, 0.52, 8), dark_wood, Vector3(x, 0.72, -0.2))
			_add(node, MapBuilder.rbox(Vector3(0.44, 0.3, 0.05), 0.025), acc, Vector3(0, 0.82, -0.2))
		"kitaplik":
			for x in [-0.58, 0.58]:
				_add(node, MapBuilder.rbox(Vector3(0.05, 1.8, 0.4), 0.015), acc, Vector3(x, 0.9, 0))
			for y in [0.03, 0.62, 1.21, 1.78]:
				_add(node, MapBuilder.rbox(Vector3(1.2, 0.05, 0.4), 0.015), acc, Vector3(0, y, 0))
			_add(node, MapBuilder.box(Vector3(1.16, 1.76, 0.02)), acc_dark, Vector3(0, 0.9, -0.19))
			var colors := ["e35d5b", "4f7cd6", "ffc23d", "6ad08a", "b48cff", "ff8c42", "3fa7d6"]
			for shelf in 3:
				var x := -0.5
				for b in 7:
					var h := 0.3 + MapBuilder.hash01(shelf, b, 1) * 0.18
					var w := 0.08 + MapBuilder.hash01(b, shelf, 2) * 0.05
					var book := _add(node, MapBuilder.rbox(Vector3(w, h, 0.28), 0.012), _m(colors[(b + shelf * 3) % colors.size()], 0.6), Vector3(x + w / 2.0, 0.06 + shelf * 0.59 + h / 2.0, 0.02))
					if b == 6:
						book.rotation.z = -0.25
						book.position.x += 0.04
					x += w + 0.02
			_add(node, MapBuilder.sphere(0.07, 12, 8), _m("ffd23f", 0.3), Vector3(0.38, 1.88, 0))
		"hali":
			_add(node, MapBuilder.cyl(1.3, 1.3, 0.02, 48), acc, Vector3(0, 0.01, 0))
			_add(node, MapBuilder.cyl(1.12, 1.12, 0.022, 48), white, Vector3(0, 0.012, 0))
			_add(node, MapBuilder.cyl(1.0, 1.0, 0.024, 48), acc_light, Vector3(0, 0.014, 0))
			_add(node, MapBuilder.cyl(0.55, 0.55, 0.026, 40), white, Vector3(0, 0.016, 0))
			_add(node, MapBuilder.cyl(0.42, 0.42, 0.028, 40), acc, Vector3(0, 0.018, 0))
			for i in 12:
				var a := TAU * i / 12.0
				_add(node, MapBuilder.cyl(0.07, 0.07, 0.03, 12), acc_dark, Vector3(cos(a) * 0.78, 0.019, sin(a) * 0.78))
		"abajur":
			_add(node, MapBuilder.cyl(0.16, 0.2, 0.05, 24), _m("34405e", 0.4), Vector3(0, 0.025, 0))
			_add(node, MapBuilder.cyl(0.02, 0.025, 1.4, 10), _m("34405e", 0.4), Vector3(0, 0.72, 0))
			var shade := MapBuilder.mat(main, 0.9)
			shade.emission_enabled = true
			shade.emission = main.lerp(Color("ffd36b"), 0.5)
			shade.emission_energy_multiplier = 0.8
			_add(node, MapBuilder.cyl(0.2, 0.32, 0.36, 28), shade, Vector3(0, 1.5, 0))
			_add(node, MapBuilder.cyl(0.325, 0.325, 0.025, 28), acc_dark, Vector3(0, 1.32, 0))
			var light := OmniLight3D.new()
			light.light_color = Color("ffd9a0")
			light.light_energy = 0.9
			light.omni_range = 4.5
			light.position = Vector3(0, 1.35, 0)
			node.add_child(light)
		"saksi":
			_add(node, MapBuilder.cyl(0.22, 0.16, 0.38, 20), acc, Vector3(0, 0.19, 0))
			_add(node, MapBuilder.cyl(0.245, 0.245, 0.07, 20), acc_dark, Vector3(0, 0.38, 0))
			_add(node, MapBuilder.cyl(0.21, 0.21, 0.02, 20), _m("5a3825", 1.0), Vector3(0, 0.4, 0))
			var leaf := _m("45a85a", 0.8)
			var leaf2 := _m("5cbf6e", 0.8)
			for i in 7:
				var a := TAU * i / 7.0
				var l := _add(node, MapBuilder.sphere(0.13, 12, 8), leaf if i % 2 == 0 else leaf2, Vector3(cos(a) * 0.15, 0.62 + (i % 3) * 0.1, sin(a) * 0.15))
				l.scale = Vector3(0.7, 1.4, 0.45)
				l.rotation = Vector3(sin(a) * 0.5, -a, cos(a) * 0.5)
			for i in 3:
				var a := TAU * i / 3.0 + 0.4
				_add(node, MapBuilder.sphere(0.06, 10, 7), _m("ff6fa5", 0.6), Vector3(cos(a) * 0.12, 0.92 + i * 0.03, sin(a) * 0.12))
				_add(node, MapBuilder.sphere(0.025, 8, 6), _m("ffd23f", 0.5), Vector3(cos(a) * 0.12, 0.95 + i * 0.03, sin(a) * 0.12 + 0.03))
		"tv":
			_add(node, MapBuilder.rbox(Vector3(1.5, 0.42, 0.45), 0.04), wood, Vector3(0, 0.25, 0))
			for x in [-0.37, 0.37]:
				_add(node, MapBuilder.rbox(Vector3(0.7, 0.32, 0.02), 0.01), dark_wood, Vector3(x, 0.25, 0.226))
				_add(node, MapBuilder.sphere(0.025, 8, 6), _m("ffc23d", 0.3), Vector3(x * 0.3, 0.25, 0.24))
			for x in [-0.65, 0.65]:
				_add(node, MapBuilder.cyl(0.03, 0.025, 0.06, 8), dark_wood, Vector3(x, 0.02, 0))
			_add(node, MapBuilder.rbox(Vector3(0.36, 0.03, 0.2), 0.012), acc_dark, Vector3(0, 0.475, 0))
			_add(node, MapBuilder.rbox(Vector3(0.06, 0.12, 0.04), 0.015), acc_dark, Vector3(0, 0.54, -0.02))
			_add(node, MapBuilder.rbox(Vector3(1.38, 0.8, 0.05), 0.025), MapBuilder.mat(main, 0.4), Vector3(0, 0.98, 0))
			var screen := _m("5bb3ff", 0.15)
			screen.emission_enabled = true
			screen.emission = Color("3f8fd6")
			screen.emission_energy_multiplier = 0.8
			_add(node, MapBuilder.box(Vector3(1.28, 0.7, 0.01)), screen, Vector3(0, 0.98, 0.026))
			# ekranda gülen güneş ve tepeler (çocuk kanalı)
			var hill := _m("6ad08a", 0.5)
			hill.emission_enabled = true
			hill.emission = Color("3f9a4e")
			hill.emission_energy_multiplier = 0.6
			var h1 := _add(node, MapBuilder.cyl(0.32, 0.32, 0.005, 24), hill, Vector3(-0.3, 0.68, 0.032))
			h1.rotation.x = PI / 2.0
			h1.scale = Vector3(1.0, 1.0, 0.8)
			var sunm := _m("ffd23f", 0.5)
			sunm.emission_enabled = true
			sunm.emission = Color("ffb300")
			sunm.emission_energy_multiplier = 0.8
			var sun := _add(node, MapBuilder.cyl(0.09, 0.09, 0.005, 20), sunm, Vector3(0.38, 1.17, 0.032))
			sun.rotation.x = PI / 2.0
		"ayi":
			var fur := MapBuilder.mat(main, 1.0)
			var light_fur := MapBuilder.mat(main.lightened(0.45), 1.0)
			var b := _add(node, MapBuilder.sphere(0.28, 20, 14), fur, Vector3(0, 0.3, 0))
			b.scale = Vector3(1.0, 1.1, 0.9)
			var belly := _add(node, MapBuilder.sphere(0.17, 16, 10), light_fur, Vector3(0, 0.3, 0.15))
			belly.scale = Vector3(1.0, 1.1, 0.6)
			_add(node, MapBuilder.sphere(0.2, 20, 14), fur, Vector3(0, 0.7, 0))
			var snout := _add(node, MapBuilder.sphere(0.09, 14, 8), light_fur, Vector3(0, 0.66, 0.16))
			snout.scale = Vector3(1.1, 0.85, 0.9)
			_add(node, MapBuilder.sphere(0.03, 10, 6), _m("2a1d18", 0.3), Vector3(0, 0.69, 0.24))
			for x in [-0.14, 0.14]:
				_add(node, MapBuilder.sphere(0.07, 12, 8), fur, Vector3(x, 0.86, -0.02))
				_add(node, MapBuilder.sphere(0.04, 10, 6), light_fur, Vector3(x, 0.86, 0.02))
				_add(node, MapBuilder.sphere(0.025, 10, 6), _m("1a1a22", 0.2), Vector3(x * 0.55, 0.76, 0.17))
				var arm := _add(node, MapBuilder.sphere(0.1, 12, 8), fur, Vector3(x * 1.9, 0.38, 0.05))
				arm.scale = Vector3(0.8, 1.2, 0.8)
				_add(node, MapBuilder.sphere(0.1, 12, 8), fur, Vector3(x * 1.2, 0.08, 0.15))
				_add(node, MapBuilder.sphere(0.06, 10, 6), light_fur, Vector3(x * 1.2, 0.08, 0.22))
			var bow_m := _m("e35d5b", 0.6)
			for x in [-0.06, 0.06]:
				var lobe := _add(node, MapBuilder.sphere(0.05, 10, 6), bow_m, Vector3(x, 0.53, 0.17))
				lobe.scale = Vector3(1.0, 0.7, 0.5)
			_add(node, MapBuilder.sphere(0.025, 8, 6), bow_m, Vector3(0, 0.53, 0.19))
		"akvaryum":
			_add(node, MapBuilder.rbox(Vector3(1.0, 0.7, 0.45), 0.03), dark_wood, Vector3(0, 0.35, 0))
			_add(node, MapBuilder.box(Vector3(0.94, 0.06, 0.4)), _m("f3dca4"), Vector3(0, 0.73, 0))
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.55, 0.85, 1.0, 0.35)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.05
			glass.emission_enabled = true
			glass.emission = Color("1b78b0")
			glass.emission_energy_multiplier = 0.3
			_add(node, MapBuilder.box(Vector3(0.96, 0.55, 0.42)), glass, Vector3(0, 0.98, 0))
			_add(node, MapBuilder.rbox(Vector3(1.0, 0.04, 0.45), 0.015), dark_wood, Vector3(0, 1.27, 0))
			var fish_colors := ["ff8c42", "ffd23f", "ff6fa5"]
			for i in 3:
				var f := _add(node, MapBuilder.sphere(0.06, 12, 8), _m(fish_colors[i], 0.3), Vector3(-0.25 + i * 0.25, 0.9 + (i % 2) * 0.15, 0.02))
				f.scale = Vector3(1.6, 1.0, 0.6)
				var tail := _add(node, MapBuilder.cyl(0.0, 0.05, 0.06, 4), _m(fish_colors[i], 0.3), Vector3(-0.25 + i * 0.25 - 0.11, 0.9 + (i % 2) * 0.15, 0.02))
				tail.rotation.z = PI / 2.0
				tail.scale = Vector3(1.0, 1.0, 0.3)
			for x in [0.3, 0.38]:
				_add(node, MapBuilder.cyl(0.0, 0.04, 0.3, 6), _m("3f9a4e"), Vector3(x, 0.9, -0.1))
			for i in 4:
				_add(node, MapBuilder.sphere(0.03, 8, 6), _m("e8e2d4", 0.9), Vector3(-0.35 + i * 0.07, 0.78, -0.08))
		"dolap":
			_add(node, MapBuilder.rbox(Vector3(1.0, 1.86, 0.55), 0.04), acc, Vector3(0, 0.99, 0))
			for x in [-0.245, 0.245]:
				_add(node, MapBuilder.rbox(Vector3(0.46, 1.6, 0.03), 0.015), acc_light, Vector3(x, 1.02, 0.28))
				_add(node, MapBuilder.cyl(0.015, 0.015, 0.22, 8), _m("ffc23d", 0.3), Vector3(x * 0.25, 1.02, 0.31))
			_add(node, MapBuilder.rbox(Vector3(1.06, 0.07, 0.6), 0.03), acc_dark, Vector3(0, 1.94, 0))
			_add(node, MapBuilder.rbox(Vector3(1.02, 0.08, 0.56), 0.02), acc_dark, Vector3(0, 0.1, 0))
			for p in [Vector2(-0.42, -0.2), Vector2(0.42, -0.2), Vector2(-0.42, 0.2), Vector2(0.42, 0.2)]:
				_add(node, MapBuilder.cyl(0.03, 0.025, 0.06, 8), dark_wood, Vector3(p.x, 0.03, p.y))
		"tarla":
			_add(node, MapBuilder.box(Vector3(1.8, 0.2, 1.8)), _m("6b4226", 1.0), Vector3(0, 0.1, 0))
			_add(node, MapBuilder.box(Vector3(1.62, 0.04, 1.62)), _m("4f2f1a", 1.0), Vector3(0, 0.2, 0))
			for z in [-0.92, 0.92]:
				_add(node, MapBuilder.rbox(Vector3(1.96, 0.28, 0.14), 0.03), wood, Vector3(0, 0.14, z))
			for x in [-0.92, 0.92]:
				_add(node, MapBuilder.rbox(Vector3(0.14, 0.28, 1.7), 0.03), wood, Vector3(x, 0.14, 0))
		"hayvan_yatagi":
			var bed := _add(node, MapBuilder.cyl(0.6, 0.62, 0.22, 32), acc, Vector3(0, 0.11, 0))
			bed.scale = Vector3(1.0, 1.0, 0.85)
			var rim := TorusMesh.new()
			rim.inner_radius = 0.48
			rim.outer_radius = 0.64
			rim.rings = 32
			rim.ring_segments = 12
			var r := _add(node, rim, acc, Vector3(0, 0.22, 0))
			r.scale = Vector3(1.0, 1.0, 0.85)
			var inner := _add(node, MapBuilder.cyl(0.47, 0.47, 0.1, 32), acc_light, Vector3(0, 0.2, 0))
			inner.scale = Vector3(1.0, 1.0, 0.85)
			var bone := _add(node, MapBuilder.rbox(Vector3(0.22, 0.04, 0.05), 0.02), white, Vector3(0.25, 0.27, 0.1))
			bone.rotation.y = 0.6
			for e in [-1.0, 1.0]:
				for s in [-1.0, 1.0]:
					_add(node, MapBuilder.sphere(0.028, 8, 6), white, bone.position + Vector3(cos(0.6) * 0.11 * e, 0, -sin(0.6) * 0.11 * e) + Vector3(sin(0.6) * 0.02 * s, 0, cos(0.6) * 0.02 * s))
		"cit":
			var paint := MapBuilder.mat(main, 0.7)
			for x in [-0.95, 0.0, 0.95]:
				_add(node, MapBuilder.rbox(Vector3(0.1, 0.85, 0.1), 0.02), paint, Vector3(x, 0.42, 0))
				var cap := _add(node, MapBuilder.cyl(0.0, 0.075, 0.13, 4), paint, Vector3(x, 0.91, 0))
				cap.rotation.y = PI / 4.0
			for y in [0.35, 0.65]:
				_add(node, MapBuilder.rbox(Vector3(2.0, 0.08, 0.05), 0.015), paint, Vector3(0, y, 0.06))
		"salincak":
			var frame := MapBuilder.mat(main, 0.5)
			for x in [-1.1, 1.1]:
				for z in [-0.45, 0.45]:
					var leg := _add(node, MapBuilder.cyl(0.05, 0.05, 2.35, 10), frame, Vector3(x, 1.1, z * 0.5))
					leg.rotation.x = z * 0.42
			var bar := _add(node, MapBuilder.cyl(0.06, 0.06, 2.4, 10), frame, Vector3(0, 2.2, 0))
			bar.rotation.z = PI / 2.0
			for x in [-1.22, 1.22]:
				var capm := _add(node, MapBuilder.sphere(0.08, 10, 8), frame, Vector3(x, 2.2, 0))
				capm.scale = Vector3(0.7, 1.0, 1.0)
			for sx in [-0.45, 0.45]:
				for rx in [-0.25, 0.25]:
					_add(node, MapBuilder.cyl(0.012, 0.012, 1.6, 6), _m("d9d9d9", 0.4), Vector3(sx + rx, 1.4, 0))
				_add(node, MapBuilder.rbox(Vector3(0.6, 0.06, 0.3), 0.025), _m("ffc23d", 0.6), Vector3(sx, 0.6, 0))
		"kaydirak":
			var metal := _m("4f7cd6", 0.4)
			var slide_m := MapBuilder.mat(main, 0.3)
			_add(node, MapBuilder.rbox(Vector3(0.8, 0.08, 0.8), 0.03), _m("ffc23d", 0.5), Vector3(0, 1.5, -0.6))
			for p in [Vector2(-0.37, -0.97), Vector2(0.37, -0.97), Vector2(-0.37, -0.23), Vector2(0.37, -0.23)]:
				_add(node, MapBuilder.cyl(0.035, 0.035, 1.5, 10), metal, Vector3(p.x, 0.75, p.y))
			for x in [-0.37, 0.37]:
				_add(node, MapBuilder.cyl(0.03, 0.03, 0.5, 8), metal, Vector3(x, 1.8, -0.97))
				_add(node, MapBuilder.cyl(0.03, 0.03, 0.5, 8), metal, Vector3(x, 1.8, -0.23))
				var rail := _add(node, MapBuilder.cyl(0.03, 0.03, 0.74, 8), metal, Vector3(x, 2.05, -0.6))
				rail.rotation.x = PI / 2.0
			for i in 5:
				var rung := _add(node, MapBuilder.cyl(0.025, 0.025, 0.74, 8), metal, Vector3(0, 0.25 + i * 0.27, -1.0))
				rung.rotation.z = PI / 2.0
			var slide := _add(node, MapBuilder.rbox(Vector3(0.6, 0.05, 2.1), 0.02), slide_m, Vector3(0, 0.78, 0.6))
			slide.rotation.x = 0.68
			for x in [-0.31, 0.31]:
				var side := _add(node, MapBuilder.rbox(Vector3(0.05, 0.16, 2.1), 0.02), slide_m, Vector3(x, 0.86, 0.6))
				side.rotation.x = 0.68
	var r: float = ITEMS[id]["r"] if ITEMS.has(id) else 0.0
	if with_body and r > 0.0:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl_shape := CylinderShape3D.new()
		cyl_shape.radius = r
		cyl_shape.height = 2.0
		shape.shape = cyl_shape
		shape.position.y = 1.0
		body.add_child(shape)
		node.add_child(body)
	return node


## Adadaki mağaza binası. Ön yüzü (kapı) +z yönündedir; çağıran döndürür.
static func make_shop_building(shop: String) -> Node3D:
	var s: Dictionary = SHOPS[shop]
	var node := Node3D.new()
	node.name = "Magaza_" + shop
	var wall := Visuals.textured(_m(str(s["duvar"]).substr(1), 0.9), "siva", 0.8, true)
	var awning_a := Visuals.textured(_m(str(s["tente"]).substr(1), 0.95), "kumas", 2.5)
	var awning_b := Visuals.textured(_m("fffaf0", 0.95), "kumas", 2.5)
	var cornice := Visuals.textured(_m("fffaf0", 0.7), "siva", 1.0, true)
	_add(node, MapBuilder.box(Vector3(6.0, 3.4, 5.0)), wall, Vector3(0, 1.7, 0))
	# tuğla kaide, köşe pilastırları ve beyaz silme: düz kutu yerine bina gibi dursun
	_add(node, MapBuilder.box(Vector3(6.12, 0.55, 5.12)), Visuals.textured(_m("b8664c", 0.9), "tugla", 1.4, true), Vector3(0, 0.275, 0))
	for cx in [-3.0, 3.0]:
		_add(node, MapBuilder.box(Vector3(0.3, 3.4, 0.3)), cornice, Vector3(cx, 1.7, 2.5))
	_add(node, MapBuilder.box(Vector3(6.3, 0.18, 5.3)), cornice, Vector3(0, 3.36, 0))
	_add(node, MapBuilder.box(Vector3(6.4, 0.3, 5.4)), Visuals.textured(_m(str(s["tente"]).substr(1), 0.8), "siva", 1.0, true), Vector3(0, 3.55, 0))
	# çizgili tente
	for i in 8:
		var stripe := _add(node, MapBuilder.box(Vector3(0.75, 0.06, 1.3)), awning_a if i % 2 == 0 else awning_b, Vector3(-2.625 + i * 0.75, 2.75, 3.0))
		stripe.rotation.x = 0.35
	# kapı ve vitrinler
	var glass := _m("9fd3f0", 0.04)
	glass.metallic = 0.35
	glass.metallic_specular = 0.9
	glass.emission_enabled = true
	glass.emission = Color("ffe6b8")
	glass.emission_energy_multiplier = 0.25
	# kapı ve vitrin çerçeveleri koyu ahşap
	var frame := Visuals.textured(_m("5a3d2b", 0.6), "mese", 1.6)
	_add(node, MapBuilder.box(Vector3(1.5, 2.28, 0.06)), frame, Vector3(0, 1.14, 2.5))
	for fx in [-2.0, 2.0]:
		_add(node, MapBuilder.box(Vector3(1.56, 1.36, 0.06)), frame, Vector3(fx, 1.4, 2.5))
	_add(node, MapBuilder.box(Vector3(1.3, 2.1, 0.08)), glass, Vector3(0, 1.05, 2.52))
	_add(node, MapBuilder.box(Vector3(1.5, 0.12, 0.12)), _m("ffffff"), Vector3(0, 2.16, 2.54))
	for x in [-2.0, 2.0]:
		_add(node, MapBuilder.box(Vector3(1.4, 1.2, 0.08)), glass, Vector3(x, 1.4, 2.52))
		_add(node, MapBuilder.box(Vector3(1.55, 0.12, 0.14)), _m("ffffff"), Vector3(x, 0.75, 2.56))
	# vitrinde iki örnek eşya
	var items := shop_items(shop)
	for k in 2:
		if items.is_empty():
			break
		var sample := make(items[(k * 5 + 3) % items.size()], false)
		sample.scale = Vector3.ONE * 0.45
		sample.position = Vector3(-2.0 + k * 4.0, 0.82, 2.2)
		node.add_child(sample)
	match str(s.get("tur", "")):
		"giyim":
			for k in 2:
				_mannequin(node, Vector3(-2.0 + k * 4.0, 0.8, 2.15), ["ff7aa8", "5bb3ff"][k])
		"pazar":
			_market_stall(node)
		"buyucu":
			_wizard_window(node)
	# tabela
	var sign_bg := _add(node, MapBuilder.box(Vector3(4.6, 0.75, 0.12)), Visuals.textured(_m("f3e3c3", 0.6), "mese", 1.2), Vector3(0, 3.0, 2.62))
	_add(node, MapBuilder.box(Vector3(4.75, 0.9, 0.08)), Visuals.textured(_m("5a3d2b", 0.6), "mese", 1.6), Vector3(0, 3.15, 2.57))
	sign_bg.position.y = 3.15
	var label := Label3D.new()
	label.text = str(s["ad"])
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = 0.0035
	label.modulate = Color("1f2a44")
	label.position = Vector3(0, 3.15, 2.7)
	node.add_child(label)
	# çarpışma
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(6.0, 3.4, 5.0)
	shape.shape = box_shape
	shape.position.y = 1.7
	body.add_child(shape)
	node.add_child(body)
	return node


## Giyim dükkânının vitrinindeki elbiseli manken.
static func _mannequin(parent: Node3D, pos: Vector3, dress: String) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	_add(n, MapBuilder.cyl(0.18, 0.2, 0.04, 16), _m("34405e"), Vector3(0, 0.02, 0))
	_add(n, MapBuilder.cyl(0.02, 0.02, 0.3, 8), _m("34405e"), Vector3(0, 0.17, 0))
	_add(n, MapBuilder.cyl(0.12, 0.3, 0.42, 18), _m(dress), Vector3(0, 0.5, 0))
	_add(n, MapBuilder.cyl(0.1, 0.12, 0.26, 16), _m(dress), Vector3(0, 0.84, 0))
	_add(n, MapBuilder.sphere(0.09, 12, 8), _m("f1e8d6"), Vector3(0, 1.08, 0))
	_add(n, MapBuilder.cyl(0.13, 0.13, 0.03, 14), _m("ffcf33", 0.3), Vector3(0, 1.17, 0))


## Büyücü dükkânının vitrini: sivri şapkalı manken, kazan ve parıltılar, kapının üstünde yıldızlar.
static func _wizard_window(parent: Node3D) -> void:
	var towers := ["ff7a2f", "22b2c9", "43a85a", "8e5cd9"]
	for k in 2:
		var x := -2.0 + k * 4.0
		_mannequin(parent, Vector3(x - 0.3, 0.8, 2.15), "262335")
		var hat := _add(parent, MapBuilder.cyl(0.0, 0.16, 0.42, 14), _m("262335"), Vector3(x - 0.3, 2.18, 2.15))
		hat.rotation.z = 0.15
		_add(parent, MapBuilder.cyl(0.07, 0.07, 0.5, 8), _m(towers[k * 2]), Vector3(x - 0.3, 1.7, 2.15))
		var pot := _add(parent, MapBuilder.sphere(0.2, 12, 8), _m("34405e", 0.4), Vector3(x + 0.35, 1.0, 2.2))
		pot.scale = Vector3(1, 0.8, 1)
		var brew := MapBuilder.mat(Color("8dff9a"), 0.3)
		brew.emission_enabled = true
		brew.emission = Color("4fe36a")
		brew.emission_energy_multiplier = 1.2
		_add(parent, MapBuilder.cyl(0.15, 0.15, 0.03, 12), brew, Vector3(x + 0.35, 1.13, 2.2))
	var star := MapBuilder.mat(Color("ffe27a"), 0.3)
	star.emission_enabled = true
	star.emission = Color("ffd23f")
	star.emission_energy_multiplier = 1.0
	for i in 7:
		var st := _add(parent, MapBuilder.sphere(0.09, 8, 6), star, Vector3(-1.6 + i * 0.53, 2.45 + 0.12 * sin(i * 1.7), 2.6))
		st.scale = Vector3(1, 1, 0.4)


## Pazarın önündeki meyve sebze kasaları.
static func _market_stall(parent: Node3D) -> void:
	var produce := [["havuc", "ff8c42"], ["domates", "e53935"], ["aycicegi", "ffcf33"], ["karpuz", "3f9a4e"]]
	for k in 4:
		var stand := Node3D.new()
		stand.position = Vector3(-2.3 + k * 1.55, 0, 3.3)
		parent.add_child(stand)
		for x in [-0.55, 0.55]:
			_add(stand, MapBuilder.box(Vector3(0.08, 0.2, 0.08)), Visuals.wood(Color("8a5a3b")), Vector3(x, 0.1, 0))
		Visuals.produce_crate(stand, Vector3(0, 0.2, 0), Vector3(1.2, 0.45, 0.8), Color(produce[k][1]), produce[k][0], 4 if produce[k][0] == "karpuz" else 8)


static func _m(hex: String, roughness: float = 0.8) -> StandardMaterial3D:
	return MapBuilder.mat(Color(hex), roughness)


static func _add(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

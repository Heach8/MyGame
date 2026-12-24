extends RefCounted
## Mağazalarda satılan eşyalar ve bunların 3B modelleri (kodla üretilir, dış dosya yok).
## "yer": "ic" evin içine, "dis" bahçeye konur. "r": çarpışma yarıçapı (0 = içinden geçilir).

const MapBuilder = preload("res://scripts/map_builder.gd")

const ITEMS := {
	# --- Mobilya Mağazası (evin içi) ---
	"sandalye": {"ad": "Sandalye", "fiyat": 20, "yer": "ic", "r": 0.35},
	"saksi": {"ad": "Saksı çiçeği", "fiyat": 15, "yer": "ic", "r": 0.3},
	"abajur": {"ad": "Abajur", "fiyat": 25, "yer": "ic", "r": 0.25},
	"hali": {"ad": "Halı", "fiyat": 30, "yer": "ic", "r": 0.0},
	"ayi": {"ad": "Oyuncak ayı", "fiyat": 35, "yer": "ic", "r": 0.3},
	"masa": {"ad": "Masa", "fiyat": 40, "yer": "ic", "r": 0.8},
	"kitaplik": {"ad": "Kitaplık", "fiyat": 50, "yer": "ic", "r": 0.6},
	"dolap": {"ad": "Gardırop", "fiyat": 55, "yer": "ic", "r": 0.6},
	"yatak": {"ad": "Yatak", "fiyat": 60, "yer": "ic", "r": 1.0},
	"kanepe": {"ad": "Kanepe", "fiyat": 80, "yer": "ic", "r": 1.0},
	"tv": {"ad": "Televizyon", "fiyat": 90, "yer": "ic", "r": 0.7},
	"akvaryum": {"ad": "Akvaryum", "fiyat": 120, "yer": "ic", "r": 0.55},
	"hayvan_yatagi": {"ad": "Hayvan yatağı", "fiyat": 30, "yer": "ic", "r": 0.0},
	# --- Bahçe Mağazası (dışarısı) ---
	"cicek": {"ad": "Çiçekler", "fiyat": 10, "yer": "dis", "r": 0.0},
	"tarla": {"ad": "Ekim tarlası", "fiyat": 20, "yer": "dis", "r": 0.0},
	"cit": {"ad": "Çit", "fiyat": 10, "yer": "dis", "r": 0.0},
	"kaya": {"ad": "Kaya", "fiyat": 15, "yer": "dis", "r": 0.85},
	"lamba": {"ad": "Sokak lambası", "fiyat": 25, "yer": "dis", "r": 0.3},
	"bank": {"ad": "Bank", "fiyat": 30, "yer": "dis", "r": 0.9},
	"cam": {"ad": "Çam ağacı", "fiyat": 35, "yer": "dis", "r": 0.7},
	"agac": {"ad": "Ağaç", "fiyat": 40, "yer": "dis", "r": 0.8},
	"salincak": {"ad": "Salıncak", "fiyat": 80, "yer": "dis", "r": 0.0},
	"kaydirak": {"ad": "Kaydırak", "fiyat": 90, "yer": "dis", "r": 0.9},
	"havuz": {"ad": "Havuz", "fiyat": 100, "yer": "dis", "r": 1.6},
}

## Adadaki mağazalar: nerede durdukları ve ne sattıkları. "tur" eşya mağazası değilse
## (giyim, hayvan, pazar) kendi ekranı açılır.
const SHOPS := {
	"mobilya": {"ad": "Mobilya Mağazası", "yer": "ic", "tur": "esya", "x": -19.0, "z": -3.0, "duvar": "#f4e1ff", "tente": "#8c6bd1"},
	"bahce": {"ad": "Bahçe Mağazası", "yer": "dis", "tur": "esya", "x": 19.0, "z": 3.0, "duvar": "#e6ffde", "tente": "#3f9a4e"},
	"giyim": {"ad": "Giyim ve Kuaför", "yer": "", "tur": "giyim", "x": -14.0, "z": -22.0, "duvar": "#ffe3ec", "tente": "#ff5fa2"},
	"hayvan": {"ad": "Hayvan Dostları", "yer": "", "tur": "hayvan", "x": 14.0, "z": -22.0, "duvar": "#fff1d6", "tente": "#f29e4c"},
	"pazar": {"ad": "Manav Pazarı", "yer": "", "tur": "pazar", "x": 25.0, "z": -9.0, "duvar": "#fff9c4", "tente": "#e35d5b"},
}

## Adadaki ilk haritadan gelen ve MapBuilder'ın zaten çizebildiği türler.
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


## Mağazanın kapısının önü (dünya konumu) ve kapının baktığı yön.
static func shop_door(shop: String) -> Vector3:
	var s: Dictionary = SHOPS[shop]
	var pos := Vector3(s["x"], 0, s["z"])
	var dir := (-pos).normalized()
	return pos + dir * 3.4


static var _feet := {}


## Eşyanın yerde kapladığı yer (genişlik x, derinlik z), döndürülmeden. Modelden bir kez ölçülür.
static func footprint(id: String) -> Vector2:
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
static func make(id: String, with_body: bool = true) -> Node3D:
	if MAP_KINDS.has(id):
		var n := MapBuilder.make(id, 0, 0)
		if not with_body:
			for c in n.get_children():
				if c is StaticBody3D:
					c.free()
		n.position = Vector3.ZERO
		return n
	var node := Node3D.new()
	node.name = id
	var wood := _m("c98b52")
	var dark_wood := _m("8a5a3b")
	var white := _m("fffaf0")
	match id:
		"yatak":
			_add(node, MapBuilder.box(Vector3(1.2, 0.35, 2.0)), wood, Vector3(0, 0.175, 0))
			_add(node, MapBuilder.box(Vector3(1.1, 0.2, 1.9)), white, Vector3(0, 0.45, 0))
			_add(node, MapBuilder.box(Vector3(1.14, 0.1, 1.25)), _m("ff7aa8"), Vector3(0, 0.57, 0.33))
			_add(node, MapBuilder.box(Vector3(0.75, 0.15, 0.36)), white, Vector3(0, 0.62, -0.68))
			_add(node, MapBuilder.box(Vector3(1.2, 1.0, 0.1)), wood, Vector3(0, 0.5, -0.98))
		"kanepe":
			var cloth := _m("5bb3ff", 0.95)
			_add(node, MapBuilder.box(Vector3(2.0, 0.4, 0.9)), cloth, Vector3(0, 0.2, 0))
			for x in [-0.47, 0.47]:
				_add(node, MapBuilder.box(Vector3(0.9, 0.16, 0.72)), _m("7dc4ff", 0.95), Vector3(x, 0.48, 0.06))
			_add(node, MapBuilder.box(Vector3(2.0, 0.65, 0.25)), cloth, Vector3(0, 0.62, -0.33))
			for x in [-1.0, 1.0]:
				_add(node, MapBuilder.box(Vector3(0.22, 0.6, 0.9)), cloth, Vector3(x, 0.4, 0))
			_add(node, MapBuilder.box(Vector3(0.4, 0.35, 0.12)), _m("ffc23d"), Vector3(-0.6, 0.72, -0.15))
		"masa":
			_add(node, MapBuilder.box(Vector3(1.4, 0.08, 0.9)), wood, Vector3(0, 0.76, 0))
			for p in [Vector2(-0.62, -0.38), Vector2(0.62, -0.38), Vector2(-0.62, 0.38), Vector2(0.62, 0.38)]:
				_add(node, MapBuilder.box(Vector3(0.08, 0.72, 0.08)), dark_wood, Vector3(p.x, 0.36, p.y))
			_add(node, MapBuilder.cyl(0.12, 0.09, 0.14, 12), _m("ff8c42"), Vector3(0.3, 0.87, 0.1))
		"sandalye":
			_add(node, MapBuilder.box(Vector3(0.46, 0.06, 0.46)), wood, Vector3(0, 0.46, 0))
			for p in [Vector2(-0.19, -0.19), Vector2(0.19, -0.19), Vector2(-0.19, 0.19), Vector2(0.19, 0.19)]:
				_add(node, MapBuilder.box(Vector3(0.05, 0.46, 0.05)), dark_wood, Vector3(p.x, 0.23, p.y))
			_add(node, MapBuilder.box(Vector3(0.46, 0.5, 0.05)), wood, Vector3(0, 0.74, -0.21))
		"kitaplik":
			for x in [-0.58, 0.58]:
				_add(node, MapBuilder.box(Vector3(0.05, 1.8, 0.4)), dark_wood, Vector3(x, 0.9, 0))
			for y in [0.03, 0.62, 1.21, 1.78]:
				_add(node, MapBuilder.box(Vector3(1.2, 0.05, 0.4)), dark_wood, Vector3(0, y, 0))
			_add(node, MapBuilder.box(Vector3(1.2, 1.8, 0.03)), wood, Vector3(0, 0.9, -0.19))
			var colors := ["e35d5b", "4f7cd6", "ffc23d", "6ad08a", "b48cff", "ff8c42", "3fa7d6"]
			for shelf in 3:
				var x := -0.5
				for b in 7:
					var h := 0.3 + MapBuilder.hash01(shelf, b, 1) * 0.18
					var w := 0.08 + MapBuilder.hash01(b, shelf, 2) * 0.05
					_add(node, MapBuilder.box(Vector3(w, h, 0.28)), _m(colors[(b + shelf * 3) % colors.size()]), Vector3(x + w / 2.0, 0.06 + shelf * 0.59 + h / 2.0, 0.02))
					x += w + 0.02
		"hali":
			_add(node, MapBuilder.cyl(1.3, 1.3, 0.02, 40), _m("ff7aa8", 1.0), Vector3(0, 0.01, 0))
			_add(node, MapBuilder.cyl(0.95, 0.95, 0.02, 40), _m("fff1d6", 1.0), Vector3(0, 0.02, 0))
			_add(node, MapBuilder.cyl(0.55, 0.55, 0.02, 40), _m("b48cff", 1.0), Vector3(0, 0.03, 0))
		"abajur":
			_add(node, MapBuilder.cyl(0.18, 0.2, 0.05, 16), _m("34405e"), Vector3(0, 0.025, 0))
			_add(node, MapBuilder.cyl(0.025, 0.025, 1.4, 8), _m("34405e"), Vector3(0, 0.72, 0))
			var shade := _m("fff3b0")
			shade.emission_enabled = true
			shade.emission = Color("ffd36b")
			shade.emission_energy_multiplier = 0.9
			_add(node, MapBuilder.cyl(0.2, 0.32, 0.36, 20), shade, Vector3(0, 1.5, 0))
			var light := OmniLight3D.new()
			light.light_color = Color("ffd9a0")
			light.light_energy = 0.9
			light.omni_range = 4.5
			light.position = Vector3(0, 1.35, 0)
			node.add_child(light)
		"saksi":
			_add(node, MapBuilder.cyl(0.22, 0.16, 0.4, 16), _m("c96f4a"), Vector3(0, 0.2, 0))
			var leaf := _m("45a85a")
			_add(node, MapBuilder.sphere(0.3, 12, 8), leaf, Vector3(0, 0.6, 0))
			_add(node, MapBuilder.sphere(0.22, 12, 8), _m("5cbf6e"), Vector3(0.18, 0.78, 0.05))
			_add(node, MapBuilder.sphere(0.2, 12, 8), leaf, Vector3(-0.15, 0.85, -0.05))
			_add(node, MapBuilder.sphere(0.08, 8, 6), _m("ff6fa5"), Vector3(0.05, 0.98, 0.15))
		"tv":
			_add(node, MapBuilder.box(Vector3(1.5, 0.45, 0.45)), wood, Vector3(0, 0.225, 0))
			_add(node, MapBuilder.box(Vector3(0.3, 0.12, 0.2)), _m("2a2a35"), Vector3(0, 0.51, 0))
			_add(node, MapBuilder.box(Vector3(1.35, 0.78, 0.06)), _m("2a2a35", 0.4), Vector3(0, 0.98, 0))
			var screen := _m("5bb3ff", 0.2)
			screen.emission_enabled = true
			screen.emission = Color("3f8fd6")
			screen.emission_energy_multiplier = 0.8
			_add(node, MapBuilder.box(Vector3(1.24, 0.68, 0.01)), screen, Vector3(0, 0.98, 0.035))
		"ayi":
			var fur := _m("a0612f", 1.0)
			var light_fur := _m("e8c79a", 1.0)
			var b := _add(node, MapBuilder.sphere(0.28, 16, 10), fur, Vector3(0, 0.3, 0))
			b.scale = Vector3(1.0, 1.1, 0.9)
			_add(node, MapBuilder.sphere(0.17, 12, 8), light_fur, Vector3(0, 0.3, 0.17))
			_add(node, MapBuilder.sphere(0.2, 16, 10), fur, Vector3(0, 0.7, 0))
			_add(node, MapBuilder.sphere(0.09, 10, 6), light_fur, Vector3(0, 0.66, 0.17))
			_add(node, MapBuilder.sphere(0.03, 8, 6), _m("2a1d18"), Vector3(0, 0.69, 0.255))
			for x in [-0.14, 0.14]:
				_add(node, MapBuilder.sphere(0.07, 10, 6), fur, Vector3(x, 0.86, -0.02))
				_add(node, MapBuilder.sphere(0.025, 8, 6), _m("1a1a22", 0.3), Vector3(x * 0.55, 0.76, 0.17))
				_add(node, MapBuilder.sphere(0.1, 10, 6), fur, Vector3(x * 1.9, 0.38, 0.05))
				_add(node, MapBuilder.sphere(0.1, 10, 6), fur, Vector3(x * 1.2, 0.08, 0.15))
			_add(node, MapBuilder.box(Vector3(0.22, 0.06, 0.05)), _m("e35d5b"), Vector3(0, 0.53, 0.16))
		"akvaryum":
			_add(node, MapBuilder.box(Vector3(1.0, 0.7, 0.45)), dark_wood, Vector3(0, 0.35, 0))
			_add(node, MapBuilder.box(Vector3(0.94, 0.06, 0.4)), _m("f3dca4"), Vector3(0, 0.73, 0))
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.55, 0.85, 1.0, 0.35)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.05
			glass.emission_enabled = true
			glass.emission = Color("1b78b0")
			glass.emission_energy_multiplier = 0.3
			_add(node, MapBuilder.box(Vector3(0.96, 0.55, 0.42)), glass, Vector3(0, 0.98, 0))
			var fish_colors := ["ff8c42", "ffd23f", "ff6fa5"]
			for i in 3:
				var f := _add(node, MapBuilder.sphere(0.06, 10, 6), _m(fish_colors[i], 0.3), Vector3(-0.25 + i * 0.25, 0.9 + (i % 2) * 0.15, 0.02))
				f.scale = Vector3(1.6, 1.0, 0.6)
			_add(node, MapBuilder.cyl(0.0, 0.05, 0.25, 6), _m("3f9a4e"), Vector3(0.35, 0.88, -0.1))
		"dolap":
			var c := _m("fff1d6")
			_add(node, MapBuilder.box(Vector3(1.0, 1.9, 0.55)), c, Vector3(0, 0.95, 0))
			_add(node, MapBuilder.box(Vector3(0.02, 1.7, 0.02)), _m("c9b8a0"), Vector3(0, 0.95, 0.28))
			for x in [-0.08, 0.08]:
				_add(node, MapBuilder.sphere(0.035, 8, 6), _m("ffc23d", 0.3), Vector3(x, 1.0, 0.29))
			_add(node, MapBuilder.box(Vector3(1.04, 0.06, 0.58)), _m("b48cff"), Vector3(0, 1.92, 0))
		"tarla":
			_add(node, MapBuilder.box(Vector3(1.8, 0.2, 1.8)), _m("6b4226", 1.0), Vector3(0, 0.1, 0))
			_add(node, MapBuilder.box(Vector3(1.62, 0.04, 1.62)), _m("4f2f1a", 1.0), Vector3(0, 0.2, 0))
			for z in [-0.92, 0.92]:
				_add(node, MapBuilder.box(Vector3(1.96, 0.28, 0.14)), wood, Vector3(0, 0.14, z))
			for x in [-0.92, 0.92]:
				_add(node, MapBuilder.box(Vector3(0.14, 0.28, 1.7)), wood, Vector3(x, 0.14, 0))
		"hayvan_yatagi":
			var cushion := _m("ff9ec4", 1.0)
			var bed := _add(node, MapBuilder.cyl(0.6, 0.62, 0.22, 24), _m("b48cff", 1.0), Vector3(0, 0.11, 0))
			bed.scale = Vector3(1.0, 1.0, 0.85)
			var inner := _add(node, MapBuilder.cyl(0.46, 0.46, 0.1, 24), cushion, Vector3(0, 0.2, 0))
			inner.scale = Vector3(1.0, 1.0, 0.85)
			var bone := _add(node, MapBuilder.box(Vector3(0.22, 0.04, 0.06)), white, Vector3(0.3, 0.26, 0.1))
			bone.rotation.y = 0.6
		"cit":
			var paint := _m("ffffff")
			for x in [-0.95, 0.0, 0.95]:
				_add(node, MapBuilder.box(Vector3(0.1, 0.85, 0.1)), paint, Vector3(x, 0.42, 0))
				_add(node, MapBuilder.cyl(0.0, 0.08, 0.14, 4), paint, Vector3(x, 0.92, 0))
			for y in [0.35, 0.65]:
				_add(node, MapBuilder.box(Vector3(2.0, 0.08, 0.05)), paint, Vector3(0, y, 0.06))
		"salincak":
			var frame := _m("e35d5b")
			for x in [-1.1, 1.1]:
				for z in [-0.45, 0.45]:
					var leg := _add(node, MapBuilder.cyl(0.05, 0.05, 2.35, 8), frame, Vector3(x, 1.1, z * 0.5))
					leg.rotation.x = z * 0.42
			var bar := _add(node, MapBuilder.cyl(0.06, 0.06, 2.4, 8), frame, Vector3(0, 2.2, 0))
			bar.rotation.z = PI / 2.0
			for sx in [-0.45, 0.45]:
				for rx in [-0.25, 0.25]:
					_add(node, MapBuilder.box(Vector3(0.025, 1.6, 0.025)), _m("d9d9d9"), Vector3(sx + rx, 1.4, 0))
				_add(node, MapBuilder.box(Vector3(0.6, 0.06, 0.3)), _m("ffc23d"), Vector3(sx, 0.6, 0))
		"kaydirak":
			var metal := _m("4f7cd6")
			_add(node, MapBuilder.box(Vector3(0.8, 0.08, 0.8)), _m("ffc23d"), Vector3(0, 1.5, -0.6))
			for p in [Vector2(-0.37, -0.97), Vector2(0.37, -0.97), Vector2(-0.37, -0.23), Vector2(0.37, -0.23)]:
				_add(node, MapBuilder.box(Vector3(0.06, 1.5, 0.06)), metal, Vector3(p.x, 0.75, p.y))
			for i in 5:
				_add(node, MapBuilder.box(Vector3(0.74, 0.04, 0.06)), metal, Vector3(0, 0.25 + i * 0.27, -1.0))
			var slide := _add(node, MapBuilder.box(Vector3(0.6, 0.05, 2.1)), _m("ff7aa8", 0.3), Vector3(0, 0.78, 0.6))
			slide.rotation.x = 0.68
			for x in [-0.31, 0.31]:
				var rail := _add(node, MapBuilder.box(Vector3(0.04, 0.16, 2.1)), _m("ff7aa8", 0.3), Vector3(x, 0.86, 0.6))
				rail.rotation.x = 0.68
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
	var wall := _m(str(s["duvar"]).substr(1))
	var awning_a := _m(str(s["tente"]).substr(1))
	var awning_b := _m("ffffff")
	_add(node, MapBuilder.box(Vector3(6.0, 3.4, 5.0)), wall, Vector3(0, 1.7, 0))
	_add(node, MapBuilder.box(Vector3(6.4, 0.3, 5.4)), awning_a, Vector3(0, 3.55, 0))
	# çizgili tente
	for i in 8:
		var stripe := _add(node, MapBuilder.box(Vector3(0.75, 0.06, 1.3)), awning_a if i % 2 == 0 else awning_b, Vector3(-2.625 + i * 0.75, 2.75, 3.0))
		stripe.rotation.x = 0.35
	# kapı ve vitrinler
	var glass := _m("aee0ff", 0.15)
	glass.emission_enabled = true
	glass.emission = Color("6fbfff")
	glass.emission_energy_multiplier = 0.35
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
	# tabela
	var sign_bg := _add(node, MapBuilder.box(Vector3(4.6, 0.75, 0.12)), _m("fffaf0"), Vector3(0, 3.0, 2.62))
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


## Pazarın önündeki meyve sebze kasaları.
static func _market_stall(parent: Node3D) -> void:
	var produce := ["ff8c42", "e53935", "ffcf33", "3f9a4e", "ff2e4d"]
	for k in 4:
		var crate := Node3D.new()
		crate.position = Vector3(-2.3 + k * 1.55, 0, 3.3)
		parent.add_child(crate)
		_add(crate, MapBuilder.box(Vector3(1.2, 0.5, 0.8)), _m("c98b52"), Vector3(0, 0.45, 0))
		for i in 6:
			var r := 0.13 if k != 3 else 0.2
			_add(crate, MapBuilder.sphere(r, 10, 7), _m(produce[k], 0.4), Vector3(-0.38 + (i % 3) * 0.38, 0.72 + (r - 0.13), -0.18 + (i / 3) * 0.36))
		for x in [-0.55, 0.55]:
			_add(crate, MapBuilder.box(Vector3(0.08, 0.2, 0.08)), _m("8a5a3b"), Vector3(x, 0.1, 0))


static func _m(hex: String, roughness: float = 0.8) -> StandardMaterial3D:
	return MapBuilder.mat(Color(hex), roughness)


static func _add(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

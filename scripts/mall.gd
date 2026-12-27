extends Node3D
## Çarşı Adası: açık hava alışveriş merkezi. Ortada fıskiyeli bir meydan, çevresinde meydana bakan
## dükkânlar, köprü girişlerinde "ÇARŞI" kemerleri. Her dükkânın içine girilir: iç mekân adalardan
## uzakta (evlerin içi gibi) ayrı bir odadır; raflarda, mankenlerde, ağıllarda satılanlar görünür.
## Oyuncu bir rafa yaklaşınca o ürünün düğmesi çıkar (spots()).
## Bu düğüm dünyanın merkezine konur, içindekiler dünya konumlarıyla kurulur.

const MapBuilder = preload("res://scripts/map_builder.gd")
const Islands = preload("res://scripts/islands.gd")
const Visuals = preload("res://scripts/visuals.gd")
const Catalog = preload("res://scripts/catalog.gd")
const AvatarData = preload("res://scripts/avatar_data.gd")
const AvatarScript = preload("res://scripts/avatar.gd")
const Costumes = preload("res://scripts/costumes.gd")
const Pets = preload("res://scripts/pets.gd")
const PetScript = preload("res://scripts/pet.gd")
const Garden = preload("res://scripts/garden.gd")

## Dükkân içleri: evlerin odalarından da uzakta, her dükkân için ayrı oda.
const ROOM_ORIGIN := Vector3(0, 0, -1200)
const ROOM_SPACING := 40.0
const ROOM_HALF := Vector2(9.0, 7.0)
const WALL_H := 3.6
const PLAZA_R := 25.5
const SPOT_R := 1.6  # rafa bu kadar yaklaşınca düğmesi çıkar

## Giyim ve Kuaför'ün mankenlerinde duran kostümler (büyücü kostümleri Büyücü Dükkânı'nda).
const GIYIM_COSTUMES := ["pop_ceket", "grup_tisort", "super_kahraman", "sovalye", "balo_elbise", "astronot"]
const WIZARD_COSTUMES := ["buyucu_alev", "buyucu_dalga", "buyucu_yaprak", "buyucu_yildiz"]

var _spots := {}  # dükkân -> [[yerel konum, tür, değer, düğme yazısı]]
var _walls := []  # [MeshInstance3D, dış normal]: kamera dışarıdaysa gizlenir (bebek evi görünümü)
var _spin := []  # yavaşça dönen/süzülen süsler: [düğüm, tür]
var _time := 0.0


func _ready() -> void:
	name = "Carsi"
	_build_plaza()
	for id in Catalog.SHOPS:
		var b := Catalog.make_shop_building(id)
		b.position = Catalog.shop_pos(id)
		b.rotation.y = Catalog.shop_yaw(id)
		b.scale = Vector3.ONE * Catalog.SHOP_SCALE
		add_child(b)
	var i := 0
	for id in Catalog.SHOPS:
		_build_room(id, i)
		i += 1


static func shop_index(id: String) -> int:
	return Catalog.SHOPS.keys().find(id)


## Dükkânın içinin yerel -> dünya dönüşümü.
static func room_xform(id: String) -> Transform3D:
	return Transform3D(Basis.IDENTITY, ROOM_ORIGIN + Vector3(ROOM_SPACING * shop_index(id), 0, 0))


## İçeri girince durulan yer (kapının hemen içi).
static func door_inside(id: String) -> Vector3:
	return room_xform(id) * Vector3(0, 0.2, ROOM_HALF.y - 1.2)


## Dükkânın içinde yürünebilen yer (dünya x/z).
static func floor_limit(id: String) -> Rect2:
	var o := room_xform(id).origin
	var hh := ROOM_HALF - Vector2(0.45, 0.45)
	return Rect2(o.x - hh.x, o.z - hh.y, hh.x * 2.0, hh.y * 2.0)


## Dükkânın içindeki düğmeli yerler: [dünya konumu, tür, değer, düğme yazısı].
## tür: "esya" (eşya kimliği), "kostum" (kostüm), "sekme" (giyim sekmesi), "hayvan" (tür),
## "mama", "pazar", "kasa", "cik".
func spots(id: String) -> Array:
	var xf := room_xform(id)
	var out := []
	for s in _spots.get(id, []):
		out.append([xf * (s[0] as Vector3), s[1], s[2], s[3]])
	return out


## Oyuncu dükkânın içinde mi? Hangi dükkân? ("" = değil)
static func shop_at(world: Vector3) -> String:
	for id in Catalog.SHOPS:
		var r := floor_limit(id).grow(1.0)
		if r.has_point(Vector2(world.x, world.z)):
			return id
	return ""


## Altınların çıkmayacağı yerler (dünya x/z, yarıçap): dükkânlar, fıskiye, süsler.
func blocked_areas() -> Array:
	var c := Islands.avm_center()
	var out := [[c, 6.5]]
	for id in Catalog.SHOPS:
		var p := Catalog.shop_pos(id)
		out.append([Vector2(p.x, p.z), 6.0])
	for a in _planter_angles():
		out.append([c + Vector2(sin(a), cos(a)) * Catalog.SHOP_RING, 2.2])
	return out


func _process(delta: float) -> void:
	_time += delta
	for s in _spin:
		var n: Node3D = s[0]
		match s[1]:
			"don":
				n.rotation.y += delta * 0.6
			"suzul":
				n.position.y = float(n.get_meta("y0")) + 0.12 * sin(_time * 1.6 + n.position.x)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	if p.z > ROOM_ORIGIN.z + 200.0:
		return  # kamera adalarda: içerideki duvarlarla uğraşma
	for w in _walls:
		var mi: MeshInstance3D = w[0]
		mi.visible = (p - mi.global_position).dot(w[1]) < 0.0


# ---------- meydan ----------

func _build_plaza() -> void:
	var c := Islands.avm_center()
	var c3 := Vector3(c.x, 0, c.y)
	var stone := Visuals.path_material(Color("e3d6bd"))
	var light := Visuals.path_material(Color("f3e9d2"))
	_add(MapBuilder.cyl(PLAZA_R, PLAZA_R, 0.05, 72), stone, c3 + Vector3(0, 0.025, 0))
	_add(MapBuilder.cyl(12.0, 12.0, 0.06, 56), light, c3 + Vector3(0, 0.03, 0))
	# renkli taş halka
	for i in 36:
		var a := TAU * i / 36.0
		var t := _add(MapBuilder.box(Vector3(1.6, 0.07, 0.7)), MapBuilder.mat(Color(["ff7aa8", "ffcf33", "5bb3ff", "6ad08a"][i % 4]), 0.9), c3 + Vector3(sin(a), 0, cos(a)) * 12.4 + Vector3(0, 0.035, 0))
		t.rotation.y = a
	# köprülerden meydana yollar ve giriş kemerleri
	for k in [1, 2]:
		var br: Dictionary = Islands.bridges()[k]
		var head: Vector2 = br["b"]
		var dir := (c - head).normalized()
		var from := head - dir * 1.0
		var to := c - dir * (PLAZA_R - 1.0)
		var length := from.distance_to(to)
		var mid := (from + to) / 2.0
		var road := _add(MapBuilder.box(Vector3(3.8, 0.045, length)), stone, Vector3(mid.x, 0.022, mid.y))
		road.rotation.y = atan2(dir.x, dir.y)
		var gate_at := head + dir * 3.0
		_arch(Vector3(gate_at.x, 0, gate_at.y), atan2(dir.x, dir.y))
	# fıskiye
	_fountain(c3)
	# fıskiyenin çevresinde banklar ve çiçekler
	for i in 6:
		var a := TAU * i / 6.0 + 0.5
		var p := c3 + Vector3(sin(a), 0, cos(a)) * 8.6
		var bench := MapBuilder.make("bank", p.x, p.z)
		bench.position = p
		bench.rotation.y = a + PI
		add_child(bench)
		var f := MapBuilder.make("cicek", 0, 0)
		var q := c3 + Vector3(sin(a + 0.52), 0, cos(a + 0.52)) * 9.2
		f.position = q
		add_child(f)
	# meydanın çevresinde lambalar ve aralarında bayrak ipleri
	var lamps := []
	for i in 10:
		var a := TAU * i / 10.0 + 0.12
		var p := c3 + Vector3(sin(a), 0, cos(a)) * 15.0
		var lamp := MapBuilder.make("lamba", 0, 0)
		lamp.position = p
		add_child(lamp)
		lamps.append(p)
	for i in lamps.size():
		_bunting(lamps[i] + Vector3(0, 3.1, 0), lamps[(i + 1) % lamps.size()] + Vector3(0, 3.1, 0), i)
	# dükkânların arasında ağaçlı saksılar
	for a in _planter_angles():
		var p := c3 + Vector3(sin(a), 0, cos(a)) * Catalog.SHOP_RING
		_add(MapBuilder.cyl(1.5, 1.3, 0.7, 20), MapBuilder.mat(Color("c96f4a")), p + Vector3(0, 0.35, 0))
		_add(MapBuilder.cyl(1.35, 1.35, 0.05, 20), MapBuilder.mat(Color("6b4a32")), p + Vector3(0, 0.71, 0))
		var tree := MapBuilder.make("agac" if int(rad_to_deg(a)) % 2 == 0 else "cam", 0, 0)
		tree.position = p + Vector3(0, 0.7, 0)
		tree.scale = Vector3.ONE * 0.8
		add_child(tree)
		_solid(self, Vector3(2.6, 1.4, 2.6), p + Vector3(0, 0.7, 0))
	# iki köprü yolunun arasında dondurma arabası ve çiçek tarhları
	var gap_a := _between_bridges()
	var kiosk := c3 + Vector3(sin(gap_a), 0, cos(gap_a)) * 19.0
	_ice_cream(kiosk, gap_a + PI)
	for off in [-0.3, 0.3]:
		var fp := c3 + Vector3(sin(gap_a + off), 0, cos(gap_a + off)) * 21.5
		_add(MapBuilder.cyl(1.6, 1.7, 0.35, 20), MapBuilder.mat(Color("fffaf0")), fp + Vector3(0, 0.17, 0))
		for k in 7:
			var fl := MapBuilder.make("cicek", 0, 0)
			fl.position = fp + Vector3(sin(k * 0.9) * 0.9, 0.3, cos(k * 0.9) * 0.9) * (0.4 + 0.6 * float(k % 2))
			add_child(fl)
	# kıyıda ağaçlar (köprü ağızları ve dükkân arkaları boş)
	for i in 34:
		var a := TAU * i / 34.0
		var near_bridge := false
		for k in [1, 2]:
			var hb: Vector2 = Islands.bridges()[k]["b"] - c
			if absf(wrapf(a - atan2(hb.x, hb.y), -PI, PI)) < 0.32:
				near_bridge = true
		if near_bridge:
			continue
		var r := Islands.avm_radius(a) - 3.0 - fmod(i * 1.3, 1.5)
		var p := c + Vector2(sin(a), cos(a)) * r
		var blocked := false
		for id in Catalog.SHOPS:
			var sp := Catalog.shop_pos(id)
			if p.distance_to(Vector2(sp.x, sp.z)) < 6.5:
				blocked = true
		if blocked:
			continue
		var t := MapBuilder.make(["agac", "cam", "agac", "kaya"][i % 4], p.x, p.y)
		add_child(t)


## İki köprü yolunun ortasının yönü (radyan, Çarşı merkezine göre).
static func _between_bridges() -> float:
	var c := Islands.avm_center()
	var a: Vector2 = (Islands.bridges()[1]["b"] - c).normalized()
	var b: Vector2 = (Islands.bridges()[2]["b"] - c).normalized()
	var m := (a + b).normalized()
	return atan2(m.x, m.y)


## Pembe dondurma arabası; yaw: önü (tezgâhı) bu yöne bakar.
func _ice_cream(p: Vector3, yaw: float) -> void:
	var cart := Node3D.new()
	cart.position = p
	cart.rotation.y = yaw
	add_child(cart)
	_add(MapBuilder.rbox(Vector3(2.2, 1.0, 1.1), 0.1), MapBuilder.mat(Color("ff9ec4")), Vector3(0, 0.8, 0), cart)
	_add(MapBuilder.box(Vector3(2.24, 0.12, 1.14)), MapBuilder.mat(Color("fffaf0")), Vector3(0, 1.32, 0), cart)
	for x in [-0.8, 0.8]:
		var w := _add(MapBuilder.cyl(0.32, 0.32, 0.12, 14), MapBuilder.mat(Color("1f2a44")), Vector3(x, 0.32, 0.56), cart)
		w.rotation.x = PI / 2.0
	_add(MapBuilder.box(Vector3(0.08, 1.5, 0.08)), MapBuilder.mat(Color("fffaf0")), Vector3(0, 2.05, 0), cart)
	var top := Node3D.new()
	top.position = Vector3(0, 2.9, 0)
	cart.add_child(top)
	_add(MapBuilder.cyl(0.0, 1.5, 0.55, 16), MapBuilder.mat(Color("ff5fa2")), Vector3.ZERO, top)
	_add(MapBuilder.cyl(0.0, 0.75, 0.28, 16), MapBuilder.mat(Color("ffffff")), Vector3(0, 0.15, 0), top)
	for i in 3:
		var scoop_at := Vector3(-0.6 + i * 0.6, 1.5, 0.2)
		_add(MapBuilder.cyl(0.13, 0.03, 0.3, 10), MapBuilder.mat(Color("e8b36a")), scoop_at, cart)
		_add(MapBuilder.sphere(0.16, 10, 8), MapBuilder.mat(Color(["ffd6e8", "8a5a3b", "c8f2c8"][i])), scoop_at + Vector3(0, 0.22, 0), cart)
	var l := Label3D.new()
	l.text = "Dondurma"
	l.font_size = 64
	l.outline_size = 12
	l.outline_modulate = Color("1f2a44")
	l.pixel_size = 0.005
	l.position = Vector3(0, 0.85, 0.57)
	cart.add_child(l)
	_solid(cart, Vector3(2.4, 1.6, 1.3), Vector3(0, 0.8, 0))


## Dükkânların arasındaki saksıların yönleri (radyan, Çarşı merkezine göre).
static func _planter_angles() -> Array:
	var angles := []
	var keys := Catalog.SHOPS.keys()
	for i in keys.size() - 1:
		angles.append(deg_to_rad((float(Catalog.SHOPS[keys[i]]["aci"]) + float(Catalog.SHOPS[keys[i + 1]]["aci"])) / 2.0))
	return angles


func _fountain(c3: Vector3) -> void:
	var rim := Visuals.surface(Color("f1e8d6"), "tas_yol", 0.6, 0.6, 0.8)
	_add(MapBuilder.cyl(4.2, 4.4, 0.7, 40), rim, c3 + Vector3(0, 0.35, 0))
	var water := MapBuilder.mat(Color("6fcff0"), 0.1)
	water.emission_enabled = true
	water.emission = Color("3fa9d6")
	water.emission_energy_multiplier = 0.25
	_add(MapBuilder.cyl(3.8, 3.8, 0.05, 40), water, c3 + Vector3(0, 0.66, 0))
	_add(MapBuilder.cyl(0.5, 0.7, 2.2, 16), rim, c3 + Vector3(0, 1.4, 0))
	_add(MapBuilder.cyl(1.8, 1.4, 0.3, 24), rim, c3 + Vector3(0, 2.5, 0))
	_add(MapBuilder.cyl(1.6, 1.6, 0.04, 24), water, c3 + Vector3(0, 2.66, 0))
	for i in 8:
		var a := TAU * i / 8.0
		var jet := _add(MapBuilder.cyl(0.05, 0.12, 1.0, 8), water, c3 + Vector3(sin(a) * 2.6, 1.1, cos(a) * 2.6))
		jet.rotation = Vector3(cos(a) * -0.5, 0, sin(a) * 0.5)
	var top := _add(MapBuilder.sphere(0.35, 14, 10), water, c3 + Vector3(0, 3.05, 0))
	top.scale = Vector3(1, 1.6, 1)
	_solid(self, Vector3(8.4, 1.2, 8.4), c3 + Vector3(0, 0.6, 0))
	var sign := Label3D.new()
	sign.text = "ÇARŞI"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 160
	sign.outline_size = 26
	sign.modulate = Color("ffcf33")
	sign.outline_modulate = Color("1f2a44")
	sign.pixel_size = 0.01
	sign.position = c3 + Vector3(0, 5.2, 0)
	add_child(sign)


## Köprüden gelince karşılayan renkli kemer; yaw: yürüyüş yönü.
func _arch(p: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = yaw
	add_child(g)
	for side in [-1, 1]:
		for i in 5:
			_add(MapBuilder.cyl(0.42, 0.46, 1.0, 14), MapBuilder.mat(Color(["ff7aa8", "fffaf0"][(i + (1 if side > 0 else 0)) % 2])), Vector3(2.7 * side, 0.5 + i, 0), g)
		_add(MapBuilder.sphere(0.45, 12, 8), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3(2.7 * side, 5.3, 0), g)
	_add(MapBuilder.rbox(Vector3(6.2, 1.1, 0.4), 0.15), MapBuilder.mat(Color("5bb3ff")), Vector3(0, 4.6, 0), g)
	for back in [false, true]:
		var l := Label3D.new()
		l.text = "ÇARŞI"
		l.font_size = 120
		l.outline_size = 18
		l.modulate = Color.WHITE
		l.outline_modulate = Color("1f2a44")
		l.pixel_size = 0.0075
		l.position = Vector3(0, 4.6, 0.22 if back else -0.22)
		l.rotation.y = 0.0 if back else PI
		g.add_child(l)
	var body := StaticBody3D.new()
	for side in [-1, 1]:
		var shape := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.5
		cs.height = 5.0
		shape.shape = cs
		shape.position = Vector3(2.7 * side, 2.5, 0)
		body.add_child(shape)
	g.add_child(body)


func _bunting(from: Vector3, to: Vector3, shift: int) -> void:
	var colors := ["ff5c5c", "ffcf33", "5bb3ff", "6ad08a", "b48cff", "ff8c42", "ff7aa8"]
	var n := int(from.distance_to(to) / 0.8)
	var yaw := atan2(-(to.z - from.z), to.x - from.x)
	for i in n:
		var t := (i + 0.5) / n
		var p := from.lerp(to, t) - Vector3(0, 0.6 * sin(PI * t), 0)
		var f := _add(MapBuilder.cyl(0.24, 0.0, 0.42, 3), MapBuilder.mat(Color(colors[(i + shift) % colors.size()])), p - Vector3(0, 0.2, 0))
		f.rotation.y = yaw
		f.scale = Vector3(1, 1, 0.25)


# ---------- dükkânların içi ----------

func _build_room(id: String, index: int) -> void:
	var s: Dictionary = Catalog.SHOPS[id]
	var room := Node3D.new()
	room.name = "DukkanIci_" + id
	room.transform = room_xform(id)
	add_child(room)
	_spots[id] = []
	var hx := ROOM_HALF.x
	var hz := ROOM_HALF.y
	var tur := str(s["tur"])
	var floor_col := {"esya": Color("e8d3b4"), "giyim": Color("f6e7ee"), "buyucu": Color("3a3150"), "hayvan": Color("d9c49a"), "pazar": Color("cfae7e")}
	var floor_kind := {"esya": "parke", "giyim": "mermer", "hayvan": "tahta", "pazar": "tahta", "buyucu": "tas_yol"}
	var fm := Visuals.surface(floor_col.get(tur, Color("e8d3b4")), floor_kind.get(tur, "parke"), 0.45 if tur != "buyucu" else 0.8, 0.8, 0.5 if tur == "giyim" else 0.8)
	if id == "bahce":
		fm = Visuals.grass_material(Color("74c56b"))
	var floor_mi := _add(MapBuilder.box(Vector3(hx * 2 + 0.4, 0.2, hz * 2 + 0.4)), fm, Vector3(0, -0.1, 0), room)
	_solid(floor_mi, Vector3(hx * 2 + 0.4, 0.2, hz * 2 + 0.4), Vector3.ZERO)
	var wall_col := Color(str(s["duvar"]))
	if tur == "buyucu":
		wall_col = Color("4a3a72")
	var wm := Visuals.textured(MapBuilder.mat(wall_col, 0.95), "siva", 0.7, true)
	# duvarın alt kısmı ahşap lambri
	var band := Visuals.textured(MapBuilder.mat(Color(str(s["tente"])).lerp(Color.WHITE, 0.25), 0.7), "mese", 1.4, true)
	var th := 0.25
	var specs := [
		[Vector3(hx * 2 + 2 * th, WALL_H, th), Vector3(0, WALL_H / 2, -hz - th / 2), Vector3(0, 0, -1)],
		[Vector3(hx * 2 + 2 * th, WALL_H, th), Vector3(0, WALL_H / 2, hz + th / 2), Vector3(0, 0, 1)],
		[Vector3(th, WALL_H, hz * 2), Vector3(-hx - th / 2, WALL_H / 2, 0), Vector3(-1, 0, 0)],
		[Vector3(th, WALL_H, hz * 2), Vector3(hx + th / 2, WALL_H / 2, 0), Vector3(1, 0, 0)],
	]
	for sp in specs:
		var w := _add(MapBuilder.box(sp[0]), wm, sp[1], room)
		_add(MapBuilder.box(sp[0] + Vector3(0.02, -WALL_H + 0.9, 0.02)), band, Vector3(0, -WALL_H / 2 + 0.45, 0), w)
		_add(MapBuilder.box(sp[0] + Vector3(0.04, -WALL_H + 0.08, 0.04)), Visuals.textured(MapBuilder.mat(Color("fffaf0"), 0.6), "mese", 1.4, true), Vector3(0, -WALL_H / 2 + 0.92, 0), w)
		_walls.append([w, sp[2]])
		_solid(w, sp[0], Vector3.ZERO)
	# kapı (ön duvarda) ve paspas, arka duvarda dükkânın adı
	var front: MeshInstance3D = _walls[_walls.size() - 3][0]
	_add(MapBuilder.box(Vector3(1.6, 2.4, 0.05)), MapBuilder.mat(Color("aee0ff"), 0.15), Vector3(0, -WALL_H / 2 + 1.2, -0.14), front)
	_add(MapBuilder.box(Vector3(1.8, 0.02, 0.9)), MapBuilder.mat(Color(str(s["tente"])), 1.0), Vector3(0, 0.01, hz - 0.6), room)
	var title := Label3D.new()
	title.text = str(s["ad"])
	title.font_size = 120
	title.outline_size = 18
	title.modulate = Color("ffcf33") if tur == "buyucu" else Color(str(s["tente"]))
	title.outline_modulate = Color.WHITE if tur != "buyucu" else Color("1f2a44")
	title.pixel_size = 0.0065
	title.position = Vector3(0, WALL_H - 0.55, -hz + 0.16)
	room.add_child(title)
	_spots[id].append([Vector3(0, 0, hz - 0.9), "cik", "", "Dışarı çık"])
	# ışık
	for x in [-hx * 0.5, hx * 0.5]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("fff0d8") if tur != "buyucu" else Color("d9c4ff")
		lamp.light_energy = 0.9
		lamp.omni_range = 13.0
		lamp.position = Vector3(x, WALL_H - 0.2, 0)
		room.add_child(lamp)
	match tur:
		"esya":
			_room_items(room, id)
		"giyim":
			_room_clothes(room, id)
		"buyucu":
			_room_wizard(room, id)
		"hayvan":
			_room_pets(room, id)
		"pazar":
			_room_market(room, id)


## Eşya dükkânı: her eşya kendi kaidesinde, önünde fiyat etiketi.
func _room_items(room: Node3D, id: String) -> void:
	var items := Catalog.shop_items(id)
	var cols := 5
	var xs := [-6.6, -3.3, 0.0, 3.3, 6.6]
	var zs := [-4.6, -1.4, 1.8]
	# sergi kaidesi: açık meşe üst, dükkân renginde boyalı kenar
	var pedestal := Visuals.textured(MapBuilder.mat(Color("f0dcbc"), 0.55), "mese", 1.4)
	var edge := Visuals.glossy(MapBuilder.mat(Color(str(Catalog.SHOPS[id]["tente"])), 0.5), 0.4)
	for k in items.size():
		var item: String = items[k]
		var pos := Vector3(xs[k % cols], 0, zs[mini(k / cols, zs.size() - 1)])
		if k >= cols * zs.size():
			break
		_add(MapBuilder.rbox(Vector3(2.0, 0.2, 2.0), 0.06), pedestal, pos + Vector3(0, 0.1, 0), room)
		_add(MapBuilder.box(Vector3(2.04, 0.06, 2.04)), edge, pos + Vector3(0, 0.03, 0), room)
		var model := Catalog.make(item, false)
		var fp := Catalog.footprint(item)
		var fit := minf(1.0, 1.7 / maxf(fp.x, fp.y))
		model.scale = Vector3.ONE * fit
		model.position = pos + Vector3(0, 0.2, 0)
		model.rotation.y = 0.35
		room.add_child(model)
		_solid(room, Vector3(2.0, 1.2, 2.0), pos + Vector3(0, 0.6, 0))
		_tag(room, "%s\n%d altın" % [Catalog.ITEMS[item]["ad"], int(Catalog.ITEMS[item]["fiyat"])], pos + Vector3(0, 0.55, 1.03))
		_spots[id].append([pos + Vector3(0, 0, 1.75), "esya", item, "Bak: " + str(Catalog.ITEMS[item]["ad"])])
	_counter(room, id, Vector3(-6.4, 0, 4.6))


## Giyim ve Kuaför: kostümlü mankenler, kuaför koltuğu ve ayna, aksesuar ve desen rafları.
func _room_clothes(room: Node3D, id: String) -> void:
	var xs := [-6.5, -3.9, -1.3, 1.3, 3.9, 6.5]
	for k in GIYIM_COSTUMES.size():
		var cid: String = GIYIM_COSTUMES[k]
		var pos := Vector3(xs[k], 0, -5.0)
		_mannequin(room, pos, cid, Color("ffb3cf"))
		_spots[id].append([pos + Vector3(0, 0, 1.9), "kostum", cid, "Dene: " + AvatarData.label_of(cid)])
	# kuaför köşesi (solda): koltuk, ayna, saç kurutma
	var chair_at := Vector3(-7.4, 0, 0.6)
	_add(MapBuilder.box(Vector3(0.12, 2.0, 1.4)), MapBuilder.mat(Color("ffffff")), chair_at + Vector3(-1.0, 1.4, 0), room)
	var mirror := MapBuilder.mat(Color("cfe9ff"), 0.05)
	mirror.metallic = 0.6
	_add(MapBuilder.box(Vector3(0.06, 1.6, 1.15)), mirror, chair_at + Vector3(-0.92, 1.45, 0), room)
	_add(MapBuilder.cyl(0.35, 0.45, 0.5, 16), MapBuilder.mat(Color("8c8c96"), 0.3), chair_at + Vector3(0, 0.25, 0), room)
	_add(MapBuilder.rbox(Vector3(0.9, 0.25, 0.9), 0.1), MapBuilder.mat(Color("ff5fa2")), chair_at + Vector3(0, 0.6, 0), room)
	_add(MapBuilder.rbox(Vector3(0.25, 0.9, 0.9), 0.1), MapBuilder.mat(Color("ff5fa2")), chair_at + Vector3(-0.35, 1.1, 0), room)
	_tag(room, "Kuaför\nSaç modelleri", chair_at + Vector3(0.2, 2.6, 0), true)
	_spots[id].append([chair_at + Vector3(1.6, 0, 0), "sekme", "hair_style", "Kuaför: saç modeli"])
	# aksesuar rafı (sağ arka): şapkalar, taçlar, gözlükler
	var shelf_at := Vector3(7.6, 0, -1.2)
	_shelf(room, shelf_at, Vector3(0.8, 2.2, 2.6), Color("fffaf0"))
	for k in 3:
		var y := 0.75 + k * 0.6
		var hat := _add(MapBuilder.cyl(0.12, 0.2, 0.22, 14), MapBuilder.mat(Color(["ffcf33", "5bb3ff", "ff7aa8"][k]), 0.5), shelf_at + Vector3(-0.1, y + 0.13, -0.6), room)
		hat.name = "Sapka"
		_add(MapBuilder.cyl(0.14, 0.14, 0.08, 10), MapBuilder.mat(Color("ffd23f"), 0.25), shelf_at + Vector3(-0.1, y + 0.06, 0.1), room)
		_add(MapBuilder.box(Vector3(0.05, 0.08, 0.36)), MapBuilder.mat(Color("1f2a44")), shelf_at + Vector3(-0.15, y + 0.06, 0.75), room)
	_tag(room, "Aksesuarlar", shelf_at + Vector3(-0.2, 2.55, 0), true)
	_spots[id].append([shelf_at + Vector3(-1.6, 0, 0), "sekme", "accessory", "Aksesuarlara bak"])
	# desen rafı (sağ ön): kumaş topları
	var fab_at := Vector3(7.6, 0, 3.0)
	_shelf(room, fab_at, Vector3(0.8, 1.6, 2.4), Color("fffaf0"))
	var fabric := ["ff7aa8", "5bb3ff", "6ad08a", "ffc23d", "b48cff", "ff8c42"]
	for k in 6:
		var roll := _add(MapBuilder.cyl(0.16, 0.16, 0.7, 14), MapBuilder.mat(Color(fabric[k]), 0.9), fab_at + Vector3(-0.1, 0.8 + (k / 3) * 0.55, -0.75 + (k % 3) * 0.75), room)
		roll.rotation.x = PI / 2.0
	_tag(room, "Desenler", fab_at + Vector3(-0.2, 2.0, 0), true)
	_spots[id].append([fab_at + Vector3(-1.6, 0, 0), "sekme", "desen", "Desenlere bak"])
	_counter(room, id, Vector3(-6.4, 0, 4.6))


## Büyücü Dükkânı: dört kulenin cüppeleri sancakların altında, kitap rafları, kaynayan kazan,
## havada süzülen mumlar.
func _room_wizard(room: Node3D, id: String) -> void:
	var xs := [-5.4, -1.8, 1.8, 5.4]
	for k in WIZARD_COSTUMES.size():
		var cid: String = WIZARD_COSTUMES[k]
		var d := Costumes.info(cid)
		var pos := Vector3(xs[k], 0, -4.4)
		_mannequin(room, pos, cid, Color(str(d["renk1"])).lerp(Color.WHITE, 0.3))
		# sancak
		var banner := _add(MapBuilder.box(Vector3(1.5, 2.0, 0.05)), MapBuilder.mat(Color(str(d["renk1"])), 0.9), Vector3(pos.x, 2.35, -ROOM_HALF.y + 0.2), room)
		_add(MapBuilder.box(Vector3(1.5, 0.12, 0.07)), MapBuilder.mat(Color(str(d["renk2"])), 0.5), Vector3(0, 0.6, 0.0), banner)
		var tip := _add(MapBuilder.cyl(0.0, 0.75, 0.5, 3), MapBuilder.mat(Color(str(d["renk1"])), 0.9), Vector3(pos.x, 1.1, -ROOM_HALF.y + 0.2), room)
		tip.rotation = Vector3(PI / 2.0, 0, PI)
		var l := Label3D.new()
		l.text = AvatarData.label_of(cid)
		l.font_size = 64
		l.outline_size = 10
		l.modulate = Color(str(d["renk2"]))
		l.outline_modulate = Color("1f2a44")
		l.pixel_size = 0.005
		l.position = Vector3(pos.x, 2.1, -ROOM_HALF.y + 0.25)
		room.add_child(l)
		_spots[id].append([pos + Vector3(0, 0, 1.9), "kostum", cid, "Dene: " + AvatarData.label_of(cid)])
	# kitap rafları (iki yan duvar)
	var book_cols := ["8e2f3f", "2f5e8e", "3f7f4a", "8e6a2f", "5b3fa8", "1f2a44"]
	for side in [-1, 1]:
		var at := Vector3(side * (ROOM_HALF.x - 0.45), 0, -0.6)
		_shelf(room, at, Vector3(0.7, 2.8, 4.0), Color("5a3825"), side)
		for row in 4:
			for b in 12:
				var hgt := 0.32 + fmod(b * 0.37 + row * 0.21, 0.16)
				var book := _add(MapBuilder.box(Vector3(0.36, hgt, 0.22)), MapBuilder.mat(Color(book_cols[(b + row * 2) % book_cols.size()]), 0.8), at + Vector3(-side * 0.05, 0.42 + row * 0.62 + hgt / 2.0, -1.7 + b * 0.29), room)
				book.rotation.x = 0.06 * sin(b * 2.3)
	# kazan
	var pot_at := Vector3(0, 0, 0.4)
	var pot := _add(MapBuilder.sphere(0.85, 18, 12), MapBuilder.mat(Color("2a2a35"), 0.35), pot_at + Vector3(0, 0.75, 0), room)
	pot.scale = Vector3(1, 0.8, 1)
	var brew := MapBuilder.mat(Color("8dff9a"), 0.2)
	brew.emission_enabled = true
	brew.emission = Color("4fe36a")
	brew.emission_energy_multiplier = 1.6
	_add(MapBuilder.cyl(0.72, 0.72, 0.04, 20), brew, pot_at + Vector3(0, 1.22, 0), room)
	for i in 5:
		var bub := _add(MapBuilder.sphere(0.12, 8, 6), brew, pot_at + Vector3(-0.4 + i * 0.2, 1.3, 0.15 * sin(i * 1.9)), room)
		bub.set_meta("y0", 1.3)
		_spin.append([bub, "suzul"])
	var glow := OmniLight3D.new()
	glow.light_color = Color("7dff8a")
	glow.light_energy = 1.2
	glow.omni_range = 5.0
	glow.position = pot_at + Vector3(0, 1.6, 0)
	room.add_child(glow)
	_solid(room, Vector3(1.8, 1.4, 1.8), pot_at + Vector3(0, 0.7, 0))
	_tag(room, "Sihirli kazan", pot_at + Vector3(0, 2.2, 0), true)
	# havada süzülen mumlar
	var flame := MapBuilder.mat(Color("ffe27a"), 0.3)
	flame.emission_enabled = true
	flame.emission = Color("ffb23f")
	flame.emission_energy_multiplier = 2.0
	for i in 10:
		var c := Node3D.new()
		c.position = Vector3(-6.0 + i * 1.35, 2.7 + 0.25 * sin(i * 2.1), -1.5 + 2.4 * sin(i * 1.3))
		c.set_meta("y0", c.position.y)
		room.add_child(c)
		_add(MapBuilder.cyl(0.07, 0.07, 0.4, 8), MapBuilder.mat(Color("fff6e0")), Vector3.ZERO, c)
		var fl := _add(MapBuilder.sphere(0.06, 8, 6), flame, Vector3(0, 0.25, 0), c)
		fl.scale = Vector3(1, 1.7, 1)
		_spin.append([c, "suzul"])
	# asa kutuları olan tezgâh
	_counter(room, id, Vector3(-6.4, 0, 4.6))
	for i in 5:
		var box := _add(MapBuilder.box(Vector3(0.5, 0.1, 0.14)), MapBuilder.mat(Color(book_cols[i]), 0.6), Vector3(-7.4 + i * 0.5, 1.12, 4.45), room)
		box.rotation.y = 0.1 * i
	_spots[id].append([Vector3(3.6, 0, 3.2), "kostum", "", "Bütün cüppeler"])


## Hayvan Dostları: üç çitli bölmede kedi, köpek ve tavşan; mama rafı.
func _room_pets(room: Node3D, id: String) -> void:
	var kinds := Pets.KINDS.keys()
	var xs := [-5.2, 0.0, 5.2]
	for k in kinds.size():
		var kind: String = kinds[k]
		var pos := Vector3(xs[k], 0, -3.6)
		# çitli bölme
		var fence := MapBuilder.mat(Color("fffaf0"), 0.7)
		_add(MapBuilder.box(Vector3(4.0, 0.05, 3.4)), MapBuilder.mat(Color("8fd48a"), 1.0), pos + Vector3(0, 0.03, 0), room)
		for i in 9:
			var x := -1.9 + i * 0.475
			_add(MapBuilder.box(Vector3(0.1, 0.8, 0.1)), fence, pos + Vector3(x, 0.4, 1.7), room)
		_add(MapBuilder.box(Vector3(4.0, 0.1, 0.08)), fence, pos + Vector3(0, 0.7, 1.7), room)
		for side in [-2.0, 2.0]:
			_add(MapBuilder.box(Vector3(0.1, 0.8, 3.4)), fence, pos + Vector3(side, 0.4, 0), room)
		_solid(room, Vector3(4.0, 1.0, 3.4), pos + Vector3(0, 0.5, 0))
		var colors: Array = Pets.KINDS[kind]["renkler"]
		for j in 2:
			var pet := PetScript.make_model(kind, Color(str(colors[j])))
			pet.position = pos + Vector3(-0.8 + j * 1.6, 0.05, -0.2 + j * 0.3)
			pet.rotation.y = 0.4 - j * 0.8
			room.add_child(pet)
		# yastık
		_add(MapBuilder.cyl(0.5, 0.55, 0.15, 16), MapBuilder.mat(Color(["ff7aa8", "5bb3ff", "b48cff"][k]), 1.0), pos + Vector3(1.1, 0.08, -1.0), room)
		_tag(room, "%s\n%d altın" % [Pets.KINDS[kind]["ad"], Pets.ADOPT_PRICE], pos + Vector3(0, 1.5, 1.75), true)
		_spots[id].append([pos + Vector3(0, 0, 2.6), "hayvan", kind, "Sahiplen: " + str(Pets.KINDS[kind]["ad"])])
	# mama rafı
	var shelf_at := Vector3(7.6, 0, 2.2)
	_shelf(room, shelf_at, Vector3(0.8, 1.8, 2.6), Color("fffaf0"))
	for row in 3:
		for b in 3:
			_add(MapBuilder.rbox(Vector3(0.35, 0.45, 0.6), 0.06), MapBuilder.mat(Color(["f29e4c", "5bb3ff", "6ad08a"][b]), 0.8), shelf_at + Vector3(-0.1, 0.55 + row * 0.55, -0.8 + b * 0.8), room)
	_tag(room, "Mama\n%d altın" % Pets.FOOD_PRICE, shelf_at + Vector3(-0.2, 2.2, 0), true)
	_spots[id].append([shelf_at + Vector3(-1.6, 0, 0), "mama", "", "Mama al"])
	_counter(room, id, Vector3(-6.4, 0, 4.6))


## Manav Pazarı: meyve sebze kasaları ve tezgâh (bahçeden toplanan ürünler burada satılır).
func _room_market(room: Node3D, id: String) -> void:
	var plants := Garden.PLANTS.keys()
	var colors := {"havuc": "ff8c42", "lale": "ff5c7a", "domates": "e53935", "aycicegi": "ffcf33", "cilek": "ff2e4d", "karpuz": "3f9a4e"}
	for k in plants.size():
		var plant: String = plants[k]
		var pos := Vector3(-4.6 + (k % 3) * 4.6, 0, -4.4 if k < 3 else -0.4)
		# tahta sehpa üstünde çıtalı kasa, içinde tepeleme ürün
		var table := Visuals.wood(Color("a0703f"))
		for lx in [-1.2, 1.2]:
			for lz in [-0.6, 0.6]:
				_add(MapBuilder.box(Vector3(0.1, 0.32, 0.1)), table, pos + Vector3(lx, 0.16, lz), room)
		_add(MapBuilder.box(Vector3(2.7, 0.06, 1.5)), table, pos + Vector3(0, 0.35, 0), room)
		Visuals.produce_crate(room, pos + Vector3(0, 0.38, 0), Vector3(2.5, 0.38, 1.3), Color(colors.get(plant, "ffcf33")), plant, 5 if plant == "karpuz" else 18)
		_solid(room, Vector3(2.6, 1.0, 1.4), pos + Vector3(0, 0.5, 0))
		var p: Dictionary = Garden.PLANTS[plant]
		_tag(room, "%s\ntanesi %d altın" % [p["ad"], int(p["fiyat"])], pos + Vector3(0, 0.2, 0.82))
		_spots[id].append([pos + Vector3(0, 0, 1.55), "pazar", plant, "Sat: " + str(p["ad"])])
	# tente
	for i in 10:
		var stripe := _add(MapBuilder.box(Vector3(1.8, 0.05, 1.2)), Visuals.textured(MapBuilder.mat(Color("e35d5b" if i % 2 == 0 else "fffaf0"), 0.95), "kumas", 2.5), Vector3(-8.1 + i * 1.8, 3.0, -ROOM_HALF.y + 0.7), room)
		stripe.rotation.x = -0.35
	var counter_at := Vector3(4.6, 0, 2.6)
	_counter(room, id, counter_at)
	_add(MapBuilder.cyl(0.3, 0.3, 0.06, 16), MapBuilder.mat(Color("c0c4cc"), 0.3), counter_at + Vector3(0.4, 1.15, 0), room)
	_tag(room, "Ürünlerini sat", counter_at + Vector3(0, 2.0, 0), true)
	_spots[id].append([counter_at + Vector3(0, 0, 1.5), "pazar", "", "Ürünlerini sat"])


## Kostüm giymiş manken (gerçek karakter modeli, adı yok, kıpırdamaz) ve kaidesi.
func _mannequin(room: Node3D, pos: Vector3, costume: String, base: Color) -> void:
	_add(MapBuilder.cyl(0.75, 0.8, 0.25, 24), MapBuilder.mat(base, 0.6), pos + Vector3(0, 0.125, 0), room)
	_solid(room, Vector3(1.4, 1.6, 1.4), pos + Vector3(0, 0.8, 0))
	var look := AvatarData.defaults()
	look["name"] = ""
	look["skin"] = "#f1e8d6"
	look["hair_style"] = ["kisa", "atkuyrugu", "uzun", "ikitopuz"][absi(costume.hash()) % 4]
	look["hair"] = ["#5a3825", "#2a1d18", "#e8c06a", "#d8483c"][absi(costume.hash() / 7) % 4]
	look["kostum"] = costume
	var av = AvatarScript.new()
	av.position = pos + Vector3(0, 0.25, 0)
	room.add_child(av)
	av.setup(look)
	av.animate(0.0, 0.016, false)
	if av.label != null:
		av.label.visible = false
	var price := "%s\n%d altın" % [AvatarData.label_of(costume), int(AvatarData.STYLE_ITEMS[costume]["fiyat"])]
	_tag(room, price, pos + Vector3(0, 0.45, 0.82))


## Kasa: tezgâh ve üstünde kasa makinesi.
func _counter(room: Node3D, id: String, at: Vector3) -> void:
	var col := Color(str(Catalog.SHOPS[id]["tente"]))
	_add(MapBuilder.rbox(Vector3(3.2, 1.05, 1.0), 0.08), Visuals.textured(MapBuilder.mat(Color("d9b48a"), 0.55), "mese", 1.4), at + Vector3(0, 0.52, 0), room)
	_add(MapBuilder.box(Vector3(3.24, 0.12, 1.04)), Visuals.textured(MapBuilder.mat(Color("f2efe9"), 0.3), "mermer", 1.0), at + Vector3(0, 1.0, 0), room)
	_add(MapBuilder.box(Vector3(3.22, 0.1, 1.02)), Visuals.glossy(MapBuilder.mat(col, 0.5)), at + Vector3(0, 0.12, 0), room)
	_add(MapBuilder.rbox(Vector3(0.5, 0.35, 0.4), 0.05), MapBuilder.mat(Color("34405e"), 0.4), at + Vector3(-0.8, 1.24, 0), room)
	_add(MapBuilder.box(Vector3(0.4, 0.18, 0.04)), MapBuilder.mat(Color("8fe0ff"), 0.2), at + Vector3(-0.8, 1.48, 0.12), room)
	_solid(room, Vector3(3.2, 1.2, 1.0), at + Vector3(0, 0.6, 0))
	if str(Catalog.SHOPS[id]["tur"]) != "pazar":
		_spots[id].append([at + Vector3(0, 0, -1.3) if at.z > 0 else at + Vector3(0, 0, 1.3), "kasa", "", "Hepsini gör"])


## Raf; arkası duvara dayanır (back: +1 sağ duvar, -1 sol duvar).
func _shelf(room: Node3D, at: Vector3, size: Vector3, col: Color, back: float = 1.0) -> void:
	var m := Visuals.textured(MapBuilder.mat(col, 0.6), "mese", 1.4)
	_add(MapBuilder.box(Vector3(0.08, size.y, size.z)), m, at + Vector3(back * (size.x / 2.0 - 0.04), size.y / 2.0, 0), room)
	var rows := int(size.y / 0.6)
	for r in rows + 1:
		_add(MapBuilder.box(Vector3(size.x, 0.06, size.z)), m, at + Vector3(0, 0.4 + r * 0.6, 0), room)
	for z in [-size.z / 2.0, size.z / 2.0]:
		_add(MapBuilder.box(Vector3(size.x, size.y, 0.06)), m, at + Vector3(0, size.y / 2.0, z), room)
	_solid(room, size, at + Vector3(0, size.y / 2.0, 0))


## Fiyat etiketi / tabela yazısı. billboard: hep kameraya döner.
func _tag(room: Node3D, text: String, at: Vector3, billboard: bool = false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 52
	l.outline_size = 12
	l.modulate = Color("1f2a44")
	l.outline_modulate = Color.WHITE
	l.pixel_size = 0.0045
	l.position = at
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	room.add_child(l)


func _solid(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)


func _add(m: Mesh, material: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi

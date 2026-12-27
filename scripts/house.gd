extends Node3D
## Bir arsa ve üstündeki ev: adadaki arsa (satılıkken tabelası), kurulunca dışarıdan görünen ev
## ve ayrı bir yerde duran evin içi (iki katlı evlerde iki ayrı kat). Her arsa için bir tane.
## Konum ve yön plots.gd'den, evin boyu ve oda düzeni house_types.gd'den gelir.
## Eşyalar GameSave verisinden çizilir; veri değişince rebuild() çağrılır.

const Catalog = preload("res://scripts/catalog.gd")
const GameSave = preload("res://scripts/game_save.gd")
const Visuals = preload("res://scripts/visuals.gd")
const MapBuilder = preload("res://scripts/map_builder.gd")
const Plots = preload("res://scripts/plots.gd")
const Garden = preload("res://scripts/garden.gd")
const HouseTypes = preload("res://scripts/house_types.gd")

const WALL_H := HouseTypes.FLOOR_H

var data: Dictionary
var pid := "a1"  # arsanın kimliği (plots.gd)
var owner_name := "Beren"
var preview := false  # ev tasarlanırken, kurulmadan önce de göster
var preview_tip := ""  # tasarım ekranında denenen ev çeşidi (boşsa kayıttaki)
var viewer: Node3D  # oyuncu: odalar arası duvarlar, oyuncu öbür taraftayken gizlenir

var _exterior: Node3D
var _plot_sign: Node3D
var _sign_text: Label3D
var _rooms := []  # her kat için bir oda düğümü
var _room_tip := ""  # odalar hangi ev çeşidine göre kuruldu
var _items := {"ic": null, "ic2": null, "dis": null}
var _walls := []  # [MeshInstance3D, dış normal]
var _parts := []  # odalar arası duvar parçaları: [MeshInstance3D, oda düğümü, yerel x]
var _floor_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _band_mat: StandardMaterial3D  # duvarın alt kısmındaki koyu şerit
var _ring: MeshInstance3D
var _ghost: Node3D
var _ghost_id := ""
var _fields := []  # bahçedeki tarlalar: [sıra, ekin düğümü tutucu, yazı, son evre]
var _field_clock := 0.0


func _ready() -> void:
	name = "Arsa_" + pid
	_build_plot()
	for area in _items:
		var holder := Node3D.new()
		holder.name = "Esyalar_" + area
		holder.transform = xform(area)
		add_child(holder)
		_items[area] = holder
	_ring = MeshInstance3D.new()
	_ring.mesh = MapBuilder.cyl(0.9, 0.9, 0.03, 32)
	var ring_mat := MapBuilder.mat(Color(1.0, 0.81, 0.2, 0.55))
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = ring_mat
	_ring.visible = false
	add_child(_ring)
	rebuild()


## Evin çeşidi (tasarım ekranında denenen ya da kayıttaki).
func tip() -> String:
	if preview and not preview_tip.is_empty():
		return preview_tip
	return str(h().get("tip", "sirin"))


## Alanın (bahçe "dis", alt kat "ic", üst kat "ic2") yerel -> dünya dönüşümü.
func xform(area: String) -> Transform3D:
	return Plots.area_xform(pid, area)


## Dünyadaki bir noktanın alandaki yerel x/z konumu.
func to_local_xz(area: String, world: Vector3) -> Vector2:
	var l := xform(area).affine_inverse() * world
	return Vector2(l.x, l.z)


## Evin kapısının önü (dışarıda, dünya konumu).
func door_outside() -> Vector3:
	return xform("dis") * Vector3(0, 0, HouseTypes.front_z(tip()) - 0.6)


## Evin içinde giriş noktası (dünya konumu).
func door_inside() -> Vector3:
	return xform("ic") * Vector3(0, 0.2, HouseTypes.half(tip()).y - 1.0)


func has_upstairs() -> bool:
	return HouseTypes.has_stairs(tip())


## Merdivenin önü (alt kat) ve üst kattaki varış yeri (dünya konumu).
func stair_bottom() -> Vector3:
	var p := HouseTypes.stair_bottom(tip())
	return xform("ic") * Vector3(p.x, 0.2, p.y)


func stair_top() -> Vector3:
	var p := HouseTypes.stair_top(tip())
	return xform("ic2") * Vector3(p.x, 0.2, p.y)


## Oyuncunun katta yürüyebileceği yer (dünya x/z).
func floor_limit(area: String) -> Rect2:
	var o := xform(area).origin
	var hh := HouseTypes.half(tip()) - Vector2(0.4, 0.4)
	return Rect2(o.x - hh.x, o.z - hh.y, hh.x * 2.0, hh.y * 2.0)


## Kapıdan dışarı çıkınca bakılan yön (adanın ortasına doğru) için kamera açısı.
func outside_yaw() -> float:
	return float(Plots.find(pid)["yaw"]) + PI


func owned() -> bool:
	return GameSave.owns(data, pid)


func h() -> Dictionary:
	return data["plots"].get(pid, {})


func is_built() -> bool:
	return owned() and bool(h()["built"])


## Arsanın içinde mi? (satın almak, ev kurmak ve bahçeyi düzenlemek için)
func in_plot(world: Vector3) -> bool:
	return GameSave.GARDEN_RECT.grow(0.5).has_point(to_local_xz("dis", world))


## Bütün görünümü veriden yeniden kurar (tabela, renkler, ev, eşyalar).
func rebuild() -> void:
	if _exterior != null:
		_exterior.queue_free()
		_exterior = null
	var plot := Plots.find(pid)
	_plot_sign.visible = not (is_built() or preview)
	if owned():
		_sign_text.text = "Senin arsan!\nBuraya ev kur"
	else:
		_sign_text.text = "SATILIK\n%d altın\n%s" % [int(plot["fiyat"]), ", ".join(plot["ozellik"])]
	for area in _items:
		for c in _items[area].get_children():
			c.queue_free()
	_fields.clear()
	if not owned():
		return
	var hd := h()
	if is_built() or preview:
		_exterior = _make_exterior(tip(), Color(hd["wall"]), Color(hd["roof"]))
		add_child(_exterior)
	if _room_tip != tip():
		_build_rooms()
	_floor_mat.albedo_color = Color(hd["floor"])
	_wall_mat.albedo_color = Color(hd["inner"])
	_band_mat.albedo_color = Color(hd["inner"]).darkened(0.18)
	for area in _items:
		var holder: Node3D = _items[area]
		var list: Array = hd.get(area, [])
		for i in list.size():
			var it: Dictionary = list[i]
			var n := Catalog.make(it["id"], true, str(it.get("renk", "")))
			n.position = Vector3(float(it["x"]), 0, float(it["z"]))
			n.rotation.y = float(it["rot"])
			n.set_meta("index", i)
			holder.add_child(n)
			if it["id"] == "tarla":
				_add_field(n, i)


## Tarlanın üstündeki ekin ve kalan süre yazısı.
func _add_field(n: Node3D, i: int) -> void:
	var crops := Node3D.new()
	n.add_child(crops)
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44
	label.pixel_size = 0.004
	label.outline_size = 12
	label.outline_modulate = Color("1f2a44")
	label.position = Vector3(0, 1.3, 0)
	n.add_child(label)
	_fields.append([i, crops, label, -2])
	_update_fields()


## Bitkiler büyüdükçe görüntüyü ve yazıyı günceller.
func _update_fields() -> void:
	var list: Array = h().get("dis", [])
	var now := Garden.now_unix()
	for f in _fields:
		var i: int = f[0]
		if i >= list.size():
			continue
		var it: Dictionary = list[i]
		var st := Garden.stage(it, now)
		var label: Label3D = f[2]
		if st < 0:
			label.text = "Boş tarla"
			label.modulate = Color("ffffff")
		elif st >= 3:
			label.text = "%s hazır!" % Garden.PLANTS[it["ekin"]]["ad"]
			label.modulate = Color("ffcf33")
		else:
			label.text = "%s  %s%s" % [Garden.PLANTS[it["ekin"]]["ad"], Garden.time_text(Garden.remaining(it, now)), "  (sulandı)" if it.get("sulandi", false) else ""]
			label.modulate = Color("ffffff")
		if st != int(f[3]):
			f[3] = st
			var holder: Node3D = f[1]
			for c in holder.get_children():
				c.queue_free()
			if st >= 0:
				holder.add_child(Garden.make_crops(str(it["ekin"]), st))


## Seçili eşyanın etrafındaki sarı halka. index < 0 ise gizler.
func show_ring(area: String, index: int) -> void:
	var list: Array = h().get(area, [])
	if index < 0 or index >= list.size():
		_ring.visible = false
		return
	var it: Dictionary = list[index]
	var f := Catalog.footprint(it["id"])
	var r := maxf(maxf(f.x, f.y) / 2.0, 0.5) + 0.25
	_ring.scale = Vector3(r / 0.9, 1, r / 0.9)
	_ring.global_position = xform(area) * Vector3(float(it["x"]), 0.03, float(it["z"]))
	_ring.visible = true


## Yerleştirmeden önce eşyanın yarı saydam hayaleti (parmak/fare nerede ise orada).
func show_ghost(area: String, id: String, local: Vector2, rot: float) -> void:
	if id.is_empty():
		if _ghost != null:
			_ghost.queue_free()
			_ghost = null
			_ghost_id = ""
		return
	if _ghost == null or _ghost_id != id:
		if _ghost != null:
			_ghost.queue_free()
		_ghost = Catalog.make(id, false)
		_ghost_id = id
		var ok := MapBuilder.mat(Color(1, 1, 1, 0.45))
		ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = ok
		for l in _ghost.find_children("*", "Light3D", true, false):
			l.queue_free()
		add_child(_ghost)
	var q := GameSave.clamp_point(area, local, tip(), id, rot)
	_ghost.global_transform = xform(area) * Transform3D(Basis(Vector3.UP, rot), Vector3(q.x, 0.02, q.y))
	var spot_ok := GameSave.is_free_spot(area, q, tip(), id, rot)
	var m := (_ghost.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override as StandardMaterial3D
	m.albedo_color = Color(1, 1, 1, 0.45) if spot_ok else Color(1, 0.3, 0.3, 0.45)


func _process(delta: float) -> void:
	if not _fields.is_empty():
		_field_clock -= delta
		if _field_clock <= 0.0:
			_field_clock = 0.5
			_update_fields()
	# Oyuncu içerideyken kameranın önüne gelen duvarları gizle (bebek evi görünümü).
	var cam := get_viewport().get_camera_3d()
	if cam == null or _rooms.is_empty():
		return
	var p := cam.global_position
	for w in _walls:
		var mi: MeshInstance3D = w[0]
		var n: Vector3 = w[1]
		mi.visible = (p - mi.global_position).dot(n) < 0.0
	# Odalar arası duvar: kamera ile oyuncu duvarın iki ayrı yanındaysa gizle (oyuncu görünsün).
	if viewer == null:
		return
	for w in _parts:
		var room: Node3D = w[1]
		var inv := room.global_transform.affine_inverse()
		var cx: float = (inv * p).x - float(w[2])
		var vx: float = (inv * viewer.global_position).x - float(w[2])
		var vl: Vector3 = inv * viewer.global_position
		var near_room := absf(vl.x) < 15.0 and absf(vl.z) < 15.0
		(w[0] as MeshInstance3D).visible = not near_room or signf(cx) == signf(vx)


# ---------- arsa ve evin dışı ----------

func _build_plot() -> void:
	var plot := Node3D.new()
	plot.name = "Arsa"
	plot.transform = xform("dis")
	add_child(plot)
	var r: Rect2 = GameSave.GARDEN_RECT
	var grass := MeshInstance3D.new()
	grass.mesh = MapBuilder.box(Vector3(r.size.x + 1.0, 0.04, r.size.y + 1.0))
	grass.material_override = Visuals.grass_material(Color("6cc265"))
	grass.position = Vector3(r.get_center().x, 0.02, r.get_center().y)
	grass.add_to_group("cimen")
	plot.add_child(grass)
	# köşe taşları
	var stone := MapBuilder.mat(Color("f1e8d6"))
	for cx in [r.position.x - 0.5, r.end.x + 0.5]:
		for cz in [r.position.y - 0.5, r.end.y + 0.5]:
			var post := MeshInstance3D.new()
			post.mesh = MapBuilder.box(Vector3(0.35, 0.5, 0.35))
			post.material_override = stone
			post.position = Vector3(cx, 0.25, cz)
			plot.add_child(post)
	# ev kurulmadan önce duran tabela
	_plot_sign = Node3D.new()
	plot.add_child(_plot_sign)
	_plot_sign.position = Vector3(0, 0, -1.0)
	for px in [-1.3, 1.3]:
		var pole := MeshInstance3D.new()
		pole.mesh = MapBuilder.box(Vector3(0.14, 2.0, 0.14))
		pole.material_override = MapBuilder.mat(Color("8a5a3b"))
		pole.position = Vector3(px, 1.0, 0)
		_plot_sign.add_child(pole)
	var board := MeshInstance3D.new()
	board.mesh = MapBuilder.box(Vector3(3.2, 1.5, 0.1))
	board.material_override = MapBuilder.mat(Color("fffaf0"))
	board.position = Vector3(0, 2.0, 0)
	_plot_sign.add_child(board)
	var text := Label3D.new()
	text.text = ""
	_sign_text = text
	text.font_size = 56
	text.outline_size = 0
	text.pixel_size = 0.005
	text.width = 600
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.modulate = Color("1f2a44")
	text.position = Vector3(0, 2.0, -0.07)
	text.rotation.y = PI
	_plot_sign.add_child(text)


func _make_exterior(t: String, wall_color: Color, roof_color: Color) -> Node3D:
	var info := HouseTypes.info(t)
	var size: Vector3 = info["dis"]
	var floors := HouseTypes.floors(t)
	var height := size.y * floors
	var node := Node3D.new()
	node.name = "EvDis"
	node.transform = xform("dis") * Transform3D(Basis.IDENTITY, Vector3(0, 0, HouseTypes.exterior_center_z(t)))
	var wall := Visuals.textured(MapBuilder.mat(wall_color, 0.9), "siva", 0.8, true)
	var trim := Visuals.textured(MapBuilder.mat(Color("fffaf0"), 0.7), "siva", 1.0, true)
	_box(node, Vector3(size.x, height, size.z), wall, Vector3(0, height / 2.0, 0))
	# taş kaide: ev zemine oturmuş görünsün
	_box(node, Vector3(size.x + 0.1, 0.45, size.z + 0.1), Visuals.textured(MapBuilder.mat(Color("c9bfae"), 0.9), "tugla", 1.6, true), Vector3(0, 0.225, 0))
	# katlar arası beyaz kuşak
	for k in range(1, floors):
		_box(node, Vector3(size.x + 0.12, 0.18, size.z + 0.12), trim, Vector3(0, size.y * k, 0))
	# çatı: dört yüzlü piramit, evin boyuna göre
	var roof := MeshInstance3D.new()
	var rr := (size.x / 2.0 + 0.6) * sqrt(2.0)
	var roof_h := 1.6 + size.x * 0.08
	roof.mesh = MapBuilder.cyl(0.0, rr, roof_h, 4)
	roof.material_override = Visuals.textured(MapBuilder.mat(roof_color, 0.8), "kiremit", 1.1, true)
	roof.rotation.y = PI / 4.0
	roof.scale = Vector3(1.0, 1.0, (size.z + 1.2) / (size.x + 1.2))
	roof.position.y = height + roof_h / 2.0
	node.add_child(roof)
	_box(node, Vector3(0.45, 1.1, 0.45), Visuals.textured(MapBuilder.mat(Color("b5655a"), 0.9), "tugla", 2.0, true), Vector3(size.x * 0.26, height + 1.0, size.z * 0.14))
	# ön yüz adanın ortasına (-z) bakar
	var front := -size.z / 2.0 - 0.02
	_box(node, Vector3(1.1, 2.0, 0.1), Visuals.textured(MapBuilder.mat(Color("8a5a3b"), 0.6), "mese", 1.6), Vector3(0, 1.0, front))
	_box(node, Vector3(1.3, 0.12, 0.14), trim, Vector3(0, 2.06, front))
	var knob := MeshInstance3D.new()
	knob.mesh = MapBuilder.sphere(0.06, 8, 6)
	var brass := MapBuilder.mat(Color("e0b040"), 0.25)
	brass.metallic = 0.9
	knob.material_override = brass
	knob.position = Vector3(0.35, 1.0, front - 0.08)
	node.add_child(knob)
	var glass := MapBuilder.mat(Color("aee0ff"), 0.2)
	glass.emission_enabled = true
	glass.emission = Color("ffd36b")
	glass.emission_energy_multiplier = 0.45
	# pencereler: her katta, kapının iki yanında ve yan duvarlarda
	var cols := maxi(1, int((size.x / 2.0 - 1.0) / 1.9))
	for k in floors:
		var y := size.y * k + 1.6
		var xs := []
		for c in cols:
			var x := 1.7 + c * 1.9
			xs.append(x)
			xs.append(-x)
		if k > 0:
			xs.append(0.0)
		for x in xs:
			_window(node, glass, trim, Vector3(x, y, front), 0.0)
		for sx in [-1.0, 1.0]:
			_window(node, glass, trim, Vector3(sx * (size.x / 2.0 + 0.02), y, 0), sx * PI / 2.0)
	# kapı önü basamağı ve kapıya giden taş yol
	var stone := MapBuilder.mat(Color("f1e8d6"))
	_box(node, Vector3(1.8, 0.16, 0.7), stone, Vector3(0, 0.08, front - 0.35))
	var path_len := HouseTypes.front_z(t) + Plots.HALF - 1.0
	for i in int(path_len / 1.3):
		var step := MeshInstance3D.new()
		step.mesh = MapBuilder.cyl(0.42, 0.42, 0.05, 14)
		step.material_override = stone
		step.position = Vector3(0, 0.04, front - 1.1 - i * 1.3)
		node.add_child(step)
	if t == "villa":
		# sütunlu giriş ve üst katta balkon
		_box(node, Vector3(3.4, 0.2, 1.6), trim, Vector3(0, size.y - 0.1, front - 0.8))
		for x in [-1.55, 1.55]:
			_box(node, Vector3(0.22, size.y - 0.2, 0.22), trim, Vector3(x, (size.y - 0.2) / 2.0, front - 1.45))
		var rail := MapBuilder.mat(Color("ffffff"))
		_box(node, Vector3(3.4, 0.08, 0.08), rail, Vector3(0, size.y + 0.9, front - 1.55))
		for i in 9:
			_box(node, Vector3(0.06, 0.9, 0.06), rail, Vector3(-1.6 + i * 0.4, size.y + 0.45, front - 1.55))
		for i in 2:
			var flower := MeshInstance3D.new()
			flower.mesh = MapBuilder.sphere(0.3, 10, 8)
			flower.material_override = MapBuilder.mat(Color("ff7aa8"))
			flower.position = Vector3(-2.2 + i * 4.4, 0.35, front - 0.4)
			node.add_child(flower)
	var plate := Label3D.new()
	plate.text = genitive(owner_name) + " Evi" if not owner_name.is_empty() else "Benim Evim"
	plate.font_size = 72
	plate.outline_size = 10
	plate.outline_modulate = Color("1f2a44")
	plate.pixel_size = 0.005
	plate.position = Vector3(0, 2.55, front - 0.06)
	plate.rotation.y = PI
	node.add_child(plate)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, height, size.z)
	shape.shape = bs
	shape.position.y = height / 2.0
	body.add_child(shape)
	node.add_child(body)
	return node


func _window(parent: Node3D, glass: Material, trim: Material, pos: Vector3, yaw: float) -> void:
	var w := Node3D.new()
	w.position = pos
	w.rotation.y = yaw
	parent.add_child(w)
	_box(w, Vector3(0.9, 0.9, 0.08), glass, Vector3.ZERO)
	_box(w, Vector3(1.05, 0.1, 0.14), trim, Vector3(0, -0.5, -0.02))
	_box(w, Vector3(0.06, 0.9, 0.1), trim, Vector3(0, 0, -0.02))


# ---------- evin içi (adadan uzakta ayrı odalar, her kat ayrı) ----------

func _build_rooms() -> void:
	for r in _rooms:
		r.queue_free()
	_rooms.clear()
	_walls.clear()
	_parts.clear()
	_room_tip = tip()
	if _floor_mat == null:
		_floor_mat = Visuals.textured(MapBuilder.mat(Color("c98b52"), 0.6), "parke", 0.5, true)
		_wall_mat = Visuals.textured(MapBuilder.mat(Color("fff4e0"), 0.95), "siva", 0.7, true)
		_band_mat = Visuals.textured(MapBuilder.mat(Color("e0d0b8"), 0.7), "mese", 1.4, true)
	for k in HouseTypes.floors(_room_tip):
		_rooms.append(_build_floor(k))


func _build_floor(k: int) -> Node3D:
	var t := _room_tip
	var half := HouseTypes.half(t)
	var room := Node3D.new()
	room.name = "EvIci" if k == 0 else "UstKat"
	room.transform = xform(HouseTypes.area_of(k))
	add_child(room)
	var floor_mi := _box(room, Vector3(half.x * 2 + 0.4, 0.2, half.y * 2 + 0.4), _floor_mat, Vector3(0, -0.1, 0))
	# zemin çizgileri (parke)
	var line := MapBuilder.mat(Color(0, 0, 0, 0.08))
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(-int(half.y / 0.9), int(half.y / 0.9) + 1):
		_box(room, Vector3(half.x * 2, 0.005, 0.03), line, Vector3(0, 0.003, i * 0.9))
	_solid(floor_mi, Vector3(half.x * 2 + 0.4, 0.2, half.y * 2 + 0.4), Vector3.ZERO)
	var th := 0.2
	var specs := [
		[Vector3(half.x * 2 + 2 * th, WALL_H, th), Vector3(0, WALL_H / 2, -half.y - th / 2), Vector3(0, 0, -1)],
		[Vector3(half.x * 2 + 2 * th, WALL_H, th), Vector3(0, WALL_H / 2, half.y + th / 2), Vector3(0, 0, 1)],
		[Vector3(th, WALL_H, half.y * 2), Vector3(-half.x - th / 2, WALL_H / 2, 0), Vector3(-1, 0, 0)],
		[Vector3(th, WALL_H, half.y * 2), Vector3(half.x + th / 2, WALL_H / 2, 0), Vector3(1, 0, 0)],
	]
	var first := _walls.size()
	for s in specs:
		var w := _box(room, s[0], _wall_mat, s[1])
		_walls.append([w, s[2]])
		_solid(w, s[0], Vector3.ZERO)
		_wall_trim(w, s[0])
	# arka duvarda pencereler, alt katın ön duvarında kapı
	var back: MeshInstance3D = _walls[first][0]
	var sky := MapBuilder.mat(Color("5bb3ff"), 0.2)
	sky.emission_enabled = true
	sky.emission = Color("3f8fd6")
	sky.emission_energy_multiplier = 0.5
	var n_win := maxi(2, int(half.x * 2 / 4.6))
	for i in n_win:
		var x := -half.x + (i + 0.5) * half.x * 2 / n_win
		_box(back, Vector3(1.4, 1.1, 0.04), sky, Vector3(x, 0.2, 0.12))
		_box(back, Vector3(1.55, 0.1, 0.1), MapBuilder.mat(Color.WHITE), Vector3(x, -0.4, 0.14))
		_box(back, Vector3(0.06, 1.1, 0.06), MapBuilder.mat(Color.WHITE), Vector3(x, 0.2, 0.14))
	if k == 0:
		var front: MeshInstance3D = _walls[first + 1][0]
		_box(front, Vector3(1.1, 2.0, 0.04), MapBuilder.mat(Color("8a5a3b")), Vector3(0, -0.5, -0.12))
		_box(room, Vector3(1.4, 0.02, 0.8), MapBuilder.mat(Color("e35d5b"), 1.0), Vector3(0, 0.01, half.y - 0.5))
	else:
		# üst katın ön duvarında da pencereler
		var front: MeshInstance3D = _walls[first + 1][0]
		for i in n_win:
			var x := -half.x + (i + 0.5) * half.x * 2 / n_win
			_box(front, Vector3(1.4, 1.1, 0.04), sky, Vector3(x, 0.2, -0.12))
	# odalar arası duvarlar (kapı boşluklu)
	var walls: Array = HouseTypes.partitions(t, k)
	for wdef in walls:
		_partition(room, float(wdef[0]), float(wdef[1]), half)
	# merdiven
	if HouseTypes.has_stairs(t):
		if k == 0:
			_stairs_up(room, HouseTypes.stair_rect(t))
		else:
			_stairs_hole(room, HouseTypes.stair_rect(t))
	# her odaya bir lamba
	var edges := [-half.x]
	for wdef in walls:
		edges.append(float(wdef[0]))
	edges.append(half.x)
	edges.sort()
	for i in edges.size() - 1:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("fff0d8")
		lamp.light_energy = 0.7
		lamp.omni_range = maxf(9.0, (edges[i + 1] - edges[i]) * 1.1)
		lamp.position = Vector3((edges[i] + edges[i + 1]) / 2.0, 2.7, 0)
		room.add_child(lamp)
	return room


## Duvarın alt şeridi, beyaz çıtası ve süpürgeliği (duvar düz beyaz görünmesin).
func _wall_trim(w: MeshInstance3D, size: Vector3) -> void:
	var hh := size.y / 2.0
	_box(w, Vector3(size.x + 0.01, 1.0, size.z + 0.01), _band_mat, Vector3(0, -hh + 0.5, 0))
	_box(w, Vector3(size.x + 0.03, 0.08, size.z + 0.03), MapBuilder.mat(Color.WHITE), Vector3(0, -hh + 1.0, 0))
	var skirt := _box(w, Vector3(size.x + 0.02, 0.16, size.z + 0.02), MapBuilder.mat(Color.WHITE), Vector3(0, -hh + 0.08, 0))
	skirt.name = "Supurgelik"


## x'te önden arkaya uzanan oda duvarı; door_z çevresinde kapı boşluğu bırakır.
func _partition(room: Node3D, x: float, door_z: float, half: Vector2) -> void:
	var th := 0.2
	var d0 := door_z - HouseTypes.DOOR_W / 2.0
	var d1 := door_z + HouseTypes.DOOR_W / 2.0
	for seg in [[-half.y, d0], [d1, half.y]]:
		var len: float = seg[1] - seg[0]
		if len <= 0.05:
			continue
		var size := Vector3(th, WALL_H, len)
		var w := _box(room, size, _wall_mat, Vector3(x, WALL_H / 2.0, (seg[0] + seg[1]) / 2.0))
		_solid(w, size, Vector3.ZERO)
		_wall_trim(w, size)
		_parts.append([w, room, x])
	# kapının üstü
	var top := _box(room, Vector3(th, WALL_H - 2.3, d1 - d0), _wall_mat, Vector3(x, (WALL_H + 2.3) / 2.0, door_z))
	_parts.append([top, room, x])
	var frame := MapBuilder.mat(Color("c98b52"))
	var fr := _box(room, Vector3(th + 0.06, 0.1, d1 - d0 + 0.1), frame, Vector3(x, 2.3, door_z))
	_parts.append([fr, room, x])


## Alt katta yukarı çıkan merdiven: basamaklar arkaya (-z) doğru yükselir.
func _stairs_up(room: Node3D, r: Rect2) -> void:
	var wood := MapBuilder.mat(Color("a0612f"), 0.7)
	var light_wood := MapBuilder.mat(Color("e8c79a"), 0.7)
	var steps := 10
	var depth := r.size.y / steps
	for i in steps:
		var hgt := (i + 1) * WALL_H / steps
		var z := r.end.y - (i + 0.5) * depth
		_box(room, Vector3(r.size.x, hgt, depth), wood if i % 2 == 0 else light_wood, Vector3(r.get_center().x, hgt / 2.0, z))
	var rail := MapBuilder.mat(Color.WHITE)
	var bar := _box(room, Vector3(0.08, 0.08, r.size.y * 1.05), rail, Vector3(r.end.x + 0.05, WALL_H / 2.0 + 0.9, r.get_center().y))
	bar.rotation.x = -atan2(WALL_H, r.size.y)
	for i in 5:
		var z := r.end.y - (i + 0.5) * r.size.y / 5.0
		var hgt := (r.end.y - z) / r.size.y * WALL_H + 0.9
		_box(room, Vector3(0.05, hgt, 0.05), rail, Vector3(r.end.x + 0.05, hgt / 2.0, z))
	_solid(room, Vector3(r.size.x, WALL_H, r.size.y), Vector3(r.get_center().x, WALL_H / 2.0, r.get_center().y))
	var sign := Label3D.new()
	sign.text = "Üst kat"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 56
	sign.outline_size = 10
	sign.outline_modulate = Color("1f2a44")
	sign.pixel_size = 0.005
	sign.position = Vector3(r.get_center().x, 1.4, r.end.y + 0.2)
	room.add_child(sign)


## Üst katta merdiven boşluğu: korkuluk ve aşağı inen basamakların üstü.
func _stairs_hole(room: Node3D, r: Rect2) -> void:
	var dark := MapBuilder.mat(Color("5a3825"), 0.9)
	_box(room, Vector3(r.size.x, 0.03, r.size.y), dark, Vector3(r.get_center().x, 0.02, r.get_center().y))
	var wood := MapBuilder.mat(Color("a0612f"), 0.7)
	for i in 3:
		_box(room, Vector3(r.size.x - 0.1, 0.04, 0.3), wood, Vector3(r.get_center().x, 0.05, r.position.y + 0.3 + i * 0.32))
	var rail := MapBuilder.mat(Color.WHITE)
	for side in [[Vector3(r.size.x, 0.08, 0.08), Vector3(r.get_center().x, 0.9, r.end.y)], [Vector3(0.08, 0.08, r.size.y), Vector3(r.end.x, 0.9, r.get_center().y)]]:
		_box(room, side[0], rail, side[1])
	for i in 5:
		_box(room, Vector3(0.05, 0.9, 0.05), rail, Vector3(r.end.x, 0.45, r.position.y + i * r.size.y / 4.0))
		_box(room, Vector3(0.05, 0.9, 0.05), rail, Vector3(r.position.x + i * r.size.x / 4.0, 0.45, r.end.y))
	_solid(room, Vector3(r.size.x, 1.0, r.size.y), Vector3(r.get_center().x, 0.5, r.get_center().y))
	var sign := Label3D.new()
	sign.text = "Aşağı"
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 56
	sign.outline_size = 10
	sign.outline_modulate = Color("1f2a44")
	sign.pixel_size = 0.005
	sign.position = Vector3(r.get_center().x, 1.4, r.get_center().y)
	room.add_child(sign)


## Görünmez çarpışma kutusu (oyuncu içinden geçemesin).
func _solid(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)


func _box(parent: Node3D, size: Vector3, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MapBuilder.box(size)
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


## Türkçe iyelik eki: Beren -> Beren'in, Ela -> Ela'nın, Oyuncu -> Oyuncu'nun.
static func genitive(word: String) -> String:
	var vowels := "aeıioöuüAEIİOÖUÜ"
	var last := ""
	for i in range(word.length() - 1, -1, -1):
		if vowels.contains(word[i]):
			last = word[i].to_lower()
			break
	var v := "i"
	match last:
		"a", "ı", "I":
			v = "ı"
		"o", "u":
			v = "u"
		"ö", "ü":
			v = "ü"
	var ends_vowel := not word.is_empty() and vowels.contains(word[word.length() - 1])
	return word + "'" + ("n" if ends_vowel else "") + v + "n"

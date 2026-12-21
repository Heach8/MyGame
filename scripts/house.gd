extends Node3D
## Bir arsa ve üstündeki ev: adadaki arsa (satılıkken tabelası), kurulunca dışarıdan görünen ev
## ve ayrı bir yerde duran evin içi. Her arsa için bir tane. Konum ve yön plots.gd'den gelir.
## Eşyalar GameSave verisinden çizilir; veri değişince rebuild() çağrılır.

const Catalog = preload("res://scripts/catalog.gd")
const GameSave = preload("res://scripts/game_save.gd")
const MapBuilder = preload("res://scripts/map_builder.gd")
const Plots = preload("res://scripts/plots.gd")
const Garden = preload("res://scripts/garden.gd")

const ROOM_HALF := Vector2(5.0, 4.0)  # odanın iç yarı genişliği (x) ve yarı derinliği (z)
const WALL_H := 3.0

var data: Dictionary
var pid := "a1"  # arsanın kimliği (plots.gd)
var owner_name := "Beren"
var preview := false  # ev tasarlanırken, kurulmadan önce de göster

var _exterior: Node3D
var _plot_sign: Node3D
var _sign_text: Label3D
var _room: Node3D
var _items := {"ic": null, "dis": null}
var _walls := []  # [MeshInstance3D, dış normal]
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


## Alanın (bahçe "dis" ya da evin içi "ic") yerel -> dünya dönüşümü.
func xform(area: String) -> Transform3D:
	return Plots.area_xform(pid, area)


## Dünyadaki bir noktanın alandaki yerel x/z konumu.
func to_local_xz(area: String, world: Vector3) -> Vector2:
	var l := xform(area).affine_inverse() * world
	return Vector2(l.x, l.z)


## Evin kapısının önü (dışarıda, dünya konumu).
func door_outside() -> Vector3:
	return xform("dis") * Vector3(0, 0, -0.2)


## Evin içinde giriş noktası (dünya konumu).
func door_inside() -> Vector3:
	return xform("ic") * Vector3(0, 0.2, ROOM_HALF.y - 1.2)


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
	var r: Rect2 = GameSave.AREAS["dis"]["rect"]
	return r.grow(0.5).has_point(to_local_xz("dis", world))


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
		_exterior = _make_exterior(Color(hd["wall"]), Color(hd["roof"]))
		add_child(_exterior)
	if _room == null:
		_build_room()
	_floor_mat.albedo_color = Color(hd["floor"])
	_wall_mat.albedo_color = Color(hd["inner"])
	_band_mat.albedo_color = Color(hd["inner"]).darkened(0.18)
	for area in _items:
		var holder: Node3D = _items[area]
		var list: Array = hd[area]
		for i in list.size():
			var it: Dictionary = list[i]
			var n := Catalog.make(it["id"])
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
	var r := maxf(float(Catalog.ITEMS[it["id"]]["r"]), 0.6) + 0.25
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
	var q := GameSave.clamp_point(area, local)
	_ghost.global_transform = xform(area) * Transform3D(Basis(Vector3.UP, rot), Vector3(q.x, 0.02, q.y))
	var spot_ok := GameSave.is_free_spot(area, q)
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
	if cam == null or _room == null:
		return
	var p := cam.global_position
	for w in _walls:
		var mi: MeshInstance3D = w[0]
		var n: Vector3 = w[1]
		mi.visible = (p - mi.global_position).dot(n) < 0.0


# ---------- arsa ve evin dışı ----------

func _build_plot() -> void:
	var plot := Node3D.new()
	plot.name = "Arsa"
	plot.transform = xform("dis")
	add_child(plot)
	var r: Rect2 = GameSave.AREAS["dis"]["rect"]
	var grass := MeshInstance3D.new()
	grass.mesh = MapBuilder.box(Vector3(r.size.x + 1.0, 0.04, r.size.y + 1.0))
	grass.material_override = MapBuilder.mat(Color("7dd47c"), 0.95)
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
	# kapıya giden yol
	for i in 4:
		var step := MeshInstance3D.new()
		step.mesh = MapBuilder.cyl(0.42, 0.42, 0.05, 14)
		step.material_override = stone
		step.position = Vector3(0, 0.04, -0.9 - i * 1.3)
		plot.add_child(step)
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


func _make_exterior(wall_color: Color, roof_color: Color) -> Node3D:
	var node := Node3D.new()
	node.name = "EvDis"
	node.transform = xform("dis") * Transform3D(Basis.IDENTITY, Vector3(0, 0, 3.0))
	var wall := MapBuilder.mat(wall_color)
	var trim := MapBuilder.mat(Color.WHITE)
	_box(node, Vector3(5.4, 3.0, 4.4), wall, Vector3(0, 1.5, 0))
	var roof := MeshInstance3D.new()
	roof.mesh = MapBuilder.cyl(0.0, 4.1, 2.0, 4)
	roof.material_override = MapBuilder.mat(roof_color)
	roof.rotation.y = PI / 4.0
	roof.scale = Vector3(1.0, 1.0, 0.82)
	roof.position.y = 4.0
	node.add_child(roof)
	_box(node, Vector3(0.45, 1.1, 0.45), MapBuilder.mat(Color("b5655a")), Vector3(1.4, 4.2, 0.6))
	# ön yüz adanın ortasına (-z) bakar
	var front := -2.22
	_box(node, Vector3(1.1, 2.0, 0.1), MapBuilder.mat(Color("8a5a3b")), Vector3(0, 1.0, front))
	_box(node, Vector3(1.3, 0.12, 0.14), trim, Vector3(0, 2.06, front))
	var knob := MeshInstance3D.new()
	knob.mesh = MapBuilder.sphere(0.06, 8, 6)
	knob.material_override = MapBuilder.mat(Color("ffd23f"), 0.3)
	knob.position = Vector3(0.35, 1.0, front - 0.08)
	node.add_child(knob)
	var glass := MapBuilder.mat(Color("aee0ff"), 0.2)
	glass.emission_enabled = true
	glass.emission = Color("ffd36b")
	glass.emission_energy_multiplier = 0.45
	for x in [-1.7, 1.7]:
		_box(node, Vector3(0.9, 0.9, 0.08), glass, Vector3(x, 1.6, front))
		_box(node, Vector3(1.05, 0.1, 0.14), trim, Vector3(x, 1.1, front - 0.02))
		_box(node, Vector3(0.06, 0.9, 0.1), trim, Vector3(x, 1.6, front - 0.02))
	# kapı önü basamağı ve isim tabelası
	_box(node, Vector3(1.8, 0.16, 0.7), MapBuilder.mat(Color("f1e8d6")), Vector3(0, 0.08, front - 0.35))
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
	bs.size = Vector3(5.4, 3.0, 4.4)
	shape.shape = bs
	shape.position.y = 1.5
	body.add_child(shape)
	node.add_child(body)
	return node


# ---------- evin içi (adadan uzakta ayrı oda) ----------

func _build_room() -> void:
	var room := Node3D.new()
	room.name = "EvIci"
	room.transform = xform("ic")
	_room = room
	add_child(room)
	_floor_mat = MapBuilder.mat(Color("c98b52"), 0.7)
	_wall_mat = MapBuilder.mat(Color("fff4e0"), 0.95)
	_band_mat = MapBuilder.mat(Color("e0d0b8"), 0.95)
	var floor_mi := _box(room, Vector3(ROOM_HALF.x * 2 + 0.4, 0.2, ROOM_HALF.y * 2 + 0.4), _floor_mat, Vector3(0, -0.1, 0))
	# zemin çizgileri (parke)
	var line := MapBuilder.mat(Color(0, 0, 0, 0.08))
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(-4, 5):
		_box(room, Vector3(ROOM_HALF.x * 2, 0.005, 0.03), line, Vector3(0, 0.003, i * 0.9))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(ROOM_HALF.x * 2 + 0.4, 0.2, ROOM_HALF.y * 2 + 0.4)
	shape.shape = bs
	shape.position.y = -0.1
	body.add_child(shape)
	floor_mi.add_child(body)
	body.position = Vector3(0, 0.1, 0)
	var t := 0.2
	var specs := [
		[Vector3(ROOM_HALF.x * 2 + 2 * t, WALL_H, t), Vector3(0, WALL_H / 2, -ROOM_HALF.y - t / 2), Vector3(0, 0, -1)],
		[Vector3(ROOM_HALF.x * 2 + 2 * t, WALL_H, t), Vector3(0, WALL_H / 2, ROOM_HALF.y + t / 2), Vector3(0, 0, 1)],
		[Vector3(t, WALL_H, ROOM_HALF.y * 2), Vector3(-ROOM_HALF.x - t / 2, WALL_H / 2, 0), Vector3(-1, 0, 0)],
		[Vector3(t, WALL_H, ROOM_HALF.y * 2), Vector3(ROOM_HALF.x + t / 2, WALL_H / 2, 0), Vector3(1, 0, 0)],
	]
	for s in specs:
		var w := _box(room, s[0], _wall_mat, s[1])
		_walls.append([w, s[2]])
		var wb := StaticBody3D.new()
		var ws := CollisionShape3D.new()
		var wbs := BoxShape3D.new()
		wbs.size = s[0]
		ws.shape = wbs
		wb.add_child(ws)
		w.add_child(wb)
		# alt şerit ve süpürgelik (duvar düz beyaz görünmesin)
		_box(w, Vector3(s[0].x + 0.01, 1.0, s[0].z + 0.01), _band_mat, Vector3(0, -WALL_H / 2 + 0.5, 0))
		_box(w, Vector3(s[0].x + 0.03, 0.08, s[0].z + 0.03), MapBuilder.mat(Color.WHITE), Vector3(0, -WALL_H / 2 + 1.0, 0))
		var skirt := _box(w, Vector3(s[0].x + 0.02, 0.16, s[0].z + 0.02), MapBuilder.mat(Color.WHITE), Vector3(0, -WALL_H / 2 + 0.08, 0))
		skirt.name = "Supurgelik"
	# arka duvarda pencereler, ön duvarda kapı
	var back: MeshInstance3D = _walls[0][0]
	var sky := MapBuilder.mat(Color("5bb3ff"), 0.2)
	sky.emission_enabled = true
	sky.emission = Color("3f8fd6")
	sky.emission_energy_multiplier = 0.5
	for x in [-2.4, 2.4]:
		_box(back, Vector3(1.4, 1.1, 0.04), sky, Vector3(x, 0.2, 0.12))
		_box(back, Vector3(1.55, 0.1, 0.1), MapBuilder.mat(Color.WHITE), Vector3(x, -0.4, 0.14))
		_box(back, Vector3(0.06, 1.1, 0.06), MapBuilder.mat(Color.WHITE), Vector3(x, 0.2, 0.14))
	var front: MeshInstance3D = _walls[1][0]
	_box(front, Vector3(1.1, 2.0, 0.04), MapBuilder.mat(Color("8a5a3b")), Vector3(0, -0.5, -0.12))
	_box(room, Vector3(1.4, 0.02, 0.8), MapBuilder.mat(Color("e35d5b"), 1.0), Vector3(0, 0.01, ROOM_HALF.y - 0.5))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("fff0d8")
	lamp.light_energy = 0.7
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, 2.7, 0)
	room.add_child(lamp)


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

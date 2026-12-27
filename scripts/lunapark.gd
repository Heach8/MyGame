extends Node3D
## Lunapark adası: giriş kapısı, yol, dönme dolap, atlıkarınca, üç oyun standı ve görev panosu.
## Bu düğüm lunapark adasının merkezine konur; içindekiler yerel konumlarla kurulur.
## Dönme dolaba ve atlıkarıncaya binilebilir: kamera binilen yere geçer, "İn" ile inilir.

signal ride_finished(kind: String)

const MapBuilder = preload("res://scripts/map_builder.gd")
const Islands = preload("res://scripts/islands.gd")
const Visuals = preload("res://scripts/visuals.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const BalloonGameScript = preload("res://scripts/balloon_game.gd")
const MoleGameScript = preload("res://scripts/mole_game.gd")
const DuckGameScript = preload("res://scripts/duck_game.gd")
const RaceGameScript = preload("res://scripts/race_game.gd")

const WHEEL_POS := Vector3(8, 0, -18)
const WHEEL_R := 8.0
const WHEEL_HUB := 10.2
const WHEEL_CABINS := 8
const CABIN_X := -1.4  # kabinler tekerleğin önünde asılı
const LEG_X := 2.6
const CAROUSEL_POS := Vector3(8, 0, 17)
const CAROUSEL_R := 5.6
const RACE_POS := Vector3(-1, 0, 30.5)  # çarpışan araba pisti (güney kıyısı)
const RIDE_TIME := {"dolap": 26.0, "karinca": 20.0}
const RIDE_NAMES := {"dolap": "Dönme dolap", "karinca": "Atlıkarınca"}
const BRIGHT := ["ff5c5c", "ffcf33", "5bb3ff", "6ad08a", "b48cff", "ff8c42", "ff7aa8"]

var games := {}  # "balon" | "kostebek" | "ordek" -> minigame.gd
var riding := ""  # binilen araç ("" = yok)

var gate_x := -30.0  # giriş kapısının yerel x'i (köprü tarafı)
var _wheel_root: Node3D
var _wheel: Node3D  # dönen kısım
var _cabins := []
var _carousel: Node3D  # dönen kısım
var _horses := []
const CAROUSEL_CAM_Y := 2.25
var _ride_cam: Camera3D
var _prev_cam: Camera3D
var _ride_left := 0.0
var _ride_ui: Control
var _ride_label: Label
var _board_label: Label3D
var _time := 0.0
var _wheel_speed := 0.16
var _carousel_speed := 0.55


func _ready() -> void:
	name = "Lunapark"
	gate_x = -Islands.luna_radius(PI * 1.5) + 6.0
	_build_paths()
	_build_gate()
	_build_wheel()
	_build_carousel()
	_build_board()
	_build_decor()
	var defs := [
		[BalloonGameScript, Vector3(-14, 0, -13), 0.0],
		[MoleGameScript, Vector3(-14, 0, 13), PI],
		[DuckGameScript, Vector3(25, 0, 0), -PI / 2.0],
		[RaceGameScript, RACE_POS, PI],  # girişi kuzeye, meydana bakar
	]
	for d in defs:
		var g = d[0].new()
		g.position = d[1]
		g.rotation.y = d[2]
		add_child(g)
		games[g.game_id] = g
	_ride_cam = Camera3D.new()
	_ride_cam.name = "BinisKamerasi"
	_ride_cam.fov = 70.0
	add_child(_ride_cam)


## Çarşı Adası köprüsünün lunapark tarafındaki başı (lunaparkın yerel x/z'si).
static func carsi_bridge_local() -> Vector2:
	return Islands.bridges()[2]["a"] - Islands.luna_center()


## Oyuncunun düğme göreceği yerler: [dünya konumu, tür, kimlik, düğme yazısı]
func spots() -> Array:
	var out := []
	for id in games:
		out.append([games[id].front(), "oyun", id, games[id].title.trim_suffix("!")])
	out.append([_wheel_root.to_global(Vector3(-LEG_X - 2.6, 0, 0)), "bin", "dolap", "Dönme dolaba bin"])
	out.append([to_global(CAROUSEL_POS + Vector3(0, 0, -CAROUSEL_R - 1.8)), "bin", "karinca", "Atlıkarıncaya bin"])
	out.append([to_global(Vector3(gate_x + 6.0, 0, -3.0)), "pano", "pano", "Lunapark görevleri"])
	return out


## Altınların çıkmayacağı yerler (dünya x/z, yarıçap).
func blocked_areas() -> Array:
	var out := []
	var local := [
		[WHEEL_POS, 8.0], [CAROUSEL_POS, CAROUSEL_R + 1.5], [Vector3.ZERO, 3.0],
		[Vector3(gate_x, 0, -3.6), 1.6], [Vector3(gate_x, 0, 3.6), 1.6], [Vector3(gate_x + 6.0, 0, -5.0), 2.2],
		[Vector3(5, 0, 6), 1.6],
	]
	for l in local:
		var g := to_global(l[0])
		out.append([Vector2(g.x, g.z), l[1]])
	for id in games:
		var g: Node3D = games[id]
		if g.has_method("area_circles"):
			for c in g.area_circles():
				var p := g.to_global(c[0])
				out.append([Vector2(p.x, p.z), c[1]])
			continue
		for z in [0.0, -2.5, -5.5]:
			var p := g.to_global(Vector3(0, 0, z))
			out.append([Vector2(p.x, p.z), 4.0])
	return out


func _process(delta: float) -> void:
	_time += delta
	# dönme dolap: dönen kısım ve hep dik duran kabinler
	_wheel.rotation.x += _wheel_speed * delta
	var th := _wheel.rotation.x
	for i in _cabins.size():
		var a := TAU * i / _cabins.size()
		_cabins[i].position = Vector3(CABIN_X, WHEEL_HUB + WHEEL_R * sin(a - th), WHEEL_R * cos(a - th))
	_carousel.rotation.y += _carousel_speed * delta
	for i in _horses.size():
		_horses[i].position.y = 0.95 + 0.28 * sin(_time * 2.4 + i * 1.3)
	if riding == "karinca":
		# kamera bindiğimiz atla birlikte iner çıkar, at gibi hafifçe öne arkaya sallanır
		var h: Node3D = _horses[0]
		var up := h.position.y - 0.95
		_ride_cam.position.y = CAROUSEL_CAM_Y + up
		_ride_cam.rotation.x = -0.18 + cos(_time * 2.4) * 0.05
		_ride_cam.rotation.z = sin(_time * 2.4) * 0.025
	if riding != "":
		_ride_left -= delta
		_fit_ride_ui()
		if _ride_left <= 0.0:
			stop_ride()


# ---------- binme ----------

func build_ui(parent: Node) -> void:
	for id in games:
		games[id].build_ui(parent)
	_ride_ui = Control.new()
	_ride_ui.name = "BinisEkrani"
	_ride_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_ride_ui)
	_ride_ui.hide()
	var row := HBoxContainer.new()
	row.name = "Ust"
	row.add_theme_constant_override("separation", 12)
	_ride_ui.add_child(row)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SUN))
	_ride_label = UiKit.label("", 30)
	chip.add_child(_ride_label)
	row.add_child(chip)
	var out := UiKit.button("İn", UiKit.SOFT, 28, 60)
	out.custom_minimum_size.x = 130
	out.pressed.connect(stop_ride)
	row.add_child(out)


func start_ride(kind: String) -> void:
	if riding != "":
		return
	riding = kind
	_prev_cam = get_viewport().get_camera_3d()
	_ride_left = RIDE_TIME[kind]
	if _ride_cam.get_parent() != null:
		_ride_cam.get_parent().remove_child(_ride_cam)
	if kind == "dolap":
		# en alttaki kabine bin
		var best = _cabins[0]
		for c in _cabins:
			if c.position.y < best.position.y:
				best = c
		best.add_child(_ride_cam)
		_ride_cam.position = Vector3(-0.95, -1.0, 0)
		_ride_cam.rotation = Vector3(-0.12, PI / 2.0, 0)
		_wheel_speed = 0.24
	else:
		# atın arkasından, dönüş yönüne ve biraz ortaya doğru bakar
		var horse: Node3D = _horses[0]
		var tangent := Vector3(cos(horse.rotation.y), 0, -sin(horse.rotation.y))
		_carousel.add_child(_ride_cam)
		_ride_cam.position = Vector3(horse.position.x, CAROUSEL_CAM_Y, horse.position.z) - tangent * 0.9
		_ride_cam.rotation = Vector3(-0.18, horse.rotation.y - PI / 2.0 + 0.45, 0)
	_ride_cam.make_current()
	_ride_label.text = RIDE_NAMES[kind] + "  Keyfini çıkar!"
	_ride_ui.show()
	_fit_ride_ui()


func stop_ride() -> void:
	if riding == "":
		return
	var kind := riding
	riding = ""
	_wheel_speed = 0.16
	_ride_ui.hide()
	if _prev_cam != null:
		_prev_cam.make_current()
	ride_finished.emit(kind)


func ride_camera() -> Camera3D:
	return _ride_cam


func _fit_ride_ui() -> void:
	var s := get_viewport().get_visible_rect().size
	_ride_ui.position = Vector2.ZERO
	_ride_ui.size = s
	var row: Control = _ride_ui.get_node("Ust")
	row.size = Vector2.ZERO
	row.position = Vector2(s.x - row.size.x - 20.0, 18.0)


## Görev panosundaki yazılar (main.gd her görev değişince çağırır).
func update_board(lines: Array) -> void:
	if _board_label != null:
		_board_label.text = "\n".join(lines) if not lines.is_empty() else "Bugünün görevleri bitti!"


# ---------- kurulum ----------

func _build_paths() -> void:
	var stone := Visuals.path_material(Color("d9ccb0"))
	var path_len := -gate_x + 8.0
	_add(MapBuilder.box(Vector3(path_len, 0.04, 4.0)), stone, Vector3(gate_x - 8.0 + path_len / 2.0, 0.02, 0))
	_add(MapBuilder.cyl(9.0, 9.0, 0.05, 40), stone, Vector3(0, 0.025, 0))
	_add(MapBuilder.cyl(7.0, 7.0, 0.06, 40), Visuals.path_material(Color("eadcbf")), Vector3(0, 0.03, 0))
	# meydandan oyunlara giden yollar
	for target in [Vector3(-14, 0, -10), Vector3(-14, 0, 10), Vector3(22, 0, 0), WHEEL_POS, CAROUSEL_POS, RACE_POS + Vector3(-4.6, 0, -6.6)]:
		var flat := Vector2(target.x, target.z)
		var length := flat.length()
		var p := _add(MapBuilder.box(Vector3(3.0, 0.045, length)), stone, Vector3(target.x / 2.0, 0.022, target.z / 2.0))
		p.rotation.y = atan2(flat.x, flat.y)
	# meydandan Çarşı Adası köprüsüne giden yol
	var head := carsi_bridge_local()
	var hl := head.length()
	var hp := _add(MapBuilder.box(Vector3(3.4, 0.045, hl - 7.0)), stone, Vector3(head.x, 0, head.y).normalized() * (7.0 + (hl - 7.0) / 2.0) + Vector3(0, 0.022, 0))
	hp.rotation.y = atan2(head.x, head.y)
	var fountain := MapBuilder.make("havuz", 0, 0)
	add_child(fountain)


func _build_gate() -> void:
	var gate := Node3D.new()
	gate.name = "Kapi"
	gate.position = Vector3(gate_x, 0, 0)
	gate.rotation.y = -PI / 2.0  # önü köprüye (batıya) bakar
	add_child(gate)
	for side in [-1, 1]:
		var x: float = 3.6 * side
		for i in 6:
			var ring := _add(MapBuilder.cyl(0.75, 0.8, 1.0, 16), MapBuilder.mat(Color(BRIGHT[(i + (1 if side > 0 else 0)) % 2 * 4])), Vector3(x, 0.5 + i, 0), gate)
			ring.name = "Kule"
		_add(MapBuilder.cyl(0.0, 1.1, 1.6, 16), MapBuilder.mat(Color("b48cff")), Vector3(x, 6.8, 0), gate)
		_add(MapBuilder.sphere(0.25, 10, 8), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3(x, 7.75, 0), gate)
	_add(MapBuilder.box(Vector3(7.4, 1.3, 0.5)), MapBuilder.mat(Color("e35d5b")), Vector3(0, 5.4, 0), gate)
	var bulb := MapBuilder.mat(Color("fff3b0"), 0.2)
	bulb.emission_enabled = true
	bulb.emission = Color("ffd23f")
	bulb.emission_energy_multiplier = 0.8
	for i in 13:
		for z in [-0.28, 0.28]:
			_add(MapBuilder.sphere(0.08, 8, 6), bulb, Vector3(-3.3 + i * 0.55, 6.1, z), gate)
	for back in [false, true]:
		var l := Label3D.new()
		l.text = "LUNAPARK"
		l.font_size = 150
		l.outline_size = 22
		l.modulate = Color("ffcf33")
		l.outline_modulate = Color("1f2a44")
		l.pixel_size = 0.0075
		l.position = Vector3(0, 5.4, -0.27 if back else 0.27)
		l.rotation.y = PI if back else 0.0
		gate.add_child(l)
	var body := StaticBody3D.new()
	for side in [-1, 1]:
		var shape := CollisionShape3D.new()
		var cs := CylinderShape3D.new()
		cs.radius = 0.85
		cs.height = 6.0
		shape.shape = cs
		shape.position = Vector3(3.6 * side, 3.0, 0)
		body.add_child(shape)
	gate.add_child(body)


func _build_wheel() -> void:
	_wheel_root = Node3D.new()
	_wheel_root.name = "DonmeDolap"
	_wheel_root.position = WHEEL_POS
	# yüzü giriş kapısına dönük: dönme ekseni (yerel x) kapıdan dolaba doğru
	var d := Vector2(WHEEL_POS.x - gate_x, WHEEL_POS.z)
	_wheel_root.rotation.y = atan2(-d.y, d.x)
	add_child(_wheel_root)
	var steel := MapBuilder.mat(Color("f4f4f8"), 0.4)
	var leg_len := sqrt(WHEEL_HUB * WHEEL_HUB + 25.0)
	for side in [-LEG_X, LEG_X]:
		for zs in [-1, 1]:
			var leg := _add(MapBuilder.box(Vector3(0.32, leg_len, 0.32)), MapBuilder.mat(Color("e35d5b")), Vector3(side, WHEEL_HUB / 2.0, 2.5 * zs), _wheel_root)
			leg.rotation.x = atan2(5.0, WHEEL_HUB) * -zs
		_add(MapBuilder.box(Vector3(0.6, 0.4, 11.0)), MapBuilder.mat(Color("8c94a6")), Vector3(side, 0.2, 0), _wheel_root)
	var axle := _add(MapBuilder.cyl(0.35, 0.35, LEG_X * 2.0 + 0.6, 16), steel, Vector3(0, WHEEL_HUB, 0), _wheel_root)
	axle.rotation.z = PI / 2.0
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, WHEEL_HUB, 0)
	_wheel_root.add_child(_wheel)
	for x in [-0.5, 0.5]:
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = WHEEL_R - 0.15
		torus.outer_radius = WHEEL_R + 0.15
		torus.rings = 64
		torus.ring_segments = 8
		rim.mesh = torus
		rim.material_override = steel
		rim.rotation.z = PI / 2.0
		rim.position.x = x
		_wheel.add_child(rim)
	var spokes := 16
	for i in spokes:
		var a := TAU * i / spokes
		for x in [-0.5, 0.5]:
			var s := _add(MapBuilder.box(Vector3(0.1, WHEEL_R, 0.1)), steel, Vector3(x, sin(a) * WHEEL_R / 2.0, cos(a) * WHEEL_R / 2.0), _wheel)
			s.rotation.x = PI / 2.0 - a
	var bulb := MapBuilder.mat(Color("fff3b0"), 0.2)
	bulb.emission_enabled = true
	bulb.emission = Color("ffd23f")
	bulb.emission_energy_multiplier = 1.0
	for i in 32:
		var a := TAU * i / 32
		_add(MapBuilder.sphere(0.13, 8, 6), bulb, Vector3(-0.62, sin(a) * WHEEL_R, cos(a) * WHEEL_R), _wheel)
	_add(MapBuilder.sphere(0.8, 16, 12), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3.ZERO, _wheel)
	for i in WHEEL_CABINS:
		var cabin := Node3D.new()
		cabin.name = "Kabin%d" % i
		_wheel_root.add_child(cabin)
		_cabins.append(cabin)
		var col := MapBuilder.mat(Color(BRIGHT[i % BRIGHT.size()]))
		_add(MapBuilder.box(Vector3(0.08, 0.6, 0.08)), steel, Vector3(0, -0.3, 0), cabin)
		_add(MapBuilder.box(Vector3(-CABIN_X - 0.4, 0.1, 0.1)), steel, Vector3((-CABIN_X - 0.4) / 2.0, 0, 0), cabin)
		_add(MapBuilder.cyl(0.75, 0.75, 0.55, 16), col, Vector3(0, -1.45, 0), cabin)
		_add(MapBuilder.cyl(0.1, 0.85, 0.4, 16), col, Vector3(0, -0.55, 0), cabin)
		for j in 4:
			var a := TAU * j / 4 + PI / 4.0
			_add(MapBuilder.box(Vector3(0.07, 0.5, 0.07)), steel, Vector3(cos(a) * 0.68, -0.95, sin(a) * 0.68), cabin)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(LEG_X * 2.0 + 0.8, 2.6, 11.5)
	shape.shape = bs
	shape.position = Vector3(0, 1.3, 0)
	body.add_child(shape)
	_wheel_root.add_child(body)


func _build_carousel() -> void:
	var root := Node3D.new()
	root.name = "Atlikarinca"
	root.position = CAROUSEL_POS
	add_child(root)
	_add(MapBuilder.cyl(CAROUSEL_R + 0.3, CAROUSEL_R + 0.5, 0.35, 40), Visuals.painted(Color("b48cff")), Vector3(0, 0.175, 0), root)
	_carousel = Node3D.new()
	_carousel.position = Vector3(0, 0.35, 0)
	root.add_child(_carousel)
	_add(MapBuilder.cyl(CAROUSEL_R, CAROUSEL_R, 0.14, 40), Visuals.wood(Color("e8c89a")), Vector3(0, 0.07, 0), _carousel)
	_add(MapBuilder.cyl(0.85, 0.85, 4.0, 20), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3(0, 2.0, 0), _carousel)
	var gold := MapBuilder.mat(Color("ffd23f"), 0.25)
	gold.metallic = 0.6
	var count := 8
	for i in count:
		var a := TAU * i / count
		var r := 3.9
		_add(MapBuilder.cyl(0.05, 0.05, 4.0, 8), gold, Vector3(sin(a) * r, 2.0, cos(a) * r), _carousel)
		var horse := _make_horse(Color(["ffffff", "ff7aa8", "5bb3ff", "ffcf33"][i % 4]))
		horse.position = Vector3(sin(a) * r, 0.95, cos(a) * r)
		horse.rotation.y = a
		_carousel.add_child(horse)
		_horses.append(horse)
	_add(MapBuilder.cyl(CAROUSEL_R + 0.2, CAROUSEL_R + 0.2, 0.2, 40), MapBuilder.mat(Color("e35d5b")), Vector3(0, 4.05, 0), _carousel)
	_add(MapBuilder.cyl(0.25, CAROUSEL_R + 0.7, 2.8, 24), MapBuilder.mat(Color("e35d5b")), Vector3(0, 5.55, 0), _carousel)
	for i in 24:
		var a := TAU * i / 24
		var flap := _add(MapBuilder.box(Vector3(1.5, 0.5, 0.06)), MapBuilder.mat(Color("ffffff") if i % 2 == 0 else Color("ffcf33")), Vector3(sin(a) * (CAROUSEL_R + 0.25), 3.75, cos(a) * (CAROUSEL_R + 0.25)), _carousel)
		flap.rotation.y = a
	_add(MapBuilder.sphere(0.4, 12, 8), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3(0, 7.0, 0), _carousel)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = CAROUSEL_R + 0.4
	cs.height = 3.0
	shape.shape = cs
	shape.position = Vector3(0, 1.5, 0)
	body.add_child(shape)
	root.add_child(body)


## Atlıkarınca atı: gövdesi yerel x boyunca (dönüş yönüne bakar).
func _make_horse(color: Color) -> Node3D:
	var n := Node3D.new()
	var m := Visuals.plastic(color, 0.25)
	var body := _add(MapBuilder.sphere(0.36, 20, 14), m, Vector3.ZERO, n)
	body.scale = Vector3(1.6, 0.85, 0.75)
	var neck := _add(MapBuilder.rbox(Vector3(0.22, 0.55, 0.22), 0.08), m, Vector3(0.45, 0.32, 0), n)
	neck.rotation.z = -0.5
	var head := _add(MapBuilder.rbox(Vector3(0.46, 0.22, 0.22), 0.08), m, Vector3(0.7, 0.55, 0), n)
	head.rotation.z = -0.3
	_add(MapBuilder.box(Vector3(0.1, 0.28, 0.24)), MapBuilder.mat(Color("8a5a3b")), Vector3(0.48, 0.55, 0), n)
	for lx in [-0.35, 0.35]:
		for lz in [-0.12, 0.12]:
			var leg := _add(MapBuilder.rbox(Vector3(0.09, 0.5, 0.09), 0.035), m, Vector3(lx, -0.38, lz), n)
			leg.rotation.z = 0.35 if lx > 0 else -0.35
	_add(MapBuilder.rbox(Vector3(0.38, 0.08, 0.5), 0.03), Visuals.plastic(Color("e35d5b")), Vector3(-0.02, 0.3, 0), n)
	var tail := _add(MapBuilder.box(Vector3(0.08, 0.42, 0.08)), MapBuilder.mat(Color("8a5a3b")), Vector3(-0.6, -0.05, 0), n)
	tail.rotation.z = 0.5
	return n


func _build_board() -> void:
	var board := Node3D.new()
	board.name = "GorevPanosu"
	board.position = Vector3(gate_x + 6.0, 0, -5.0)
	add_child(board)
	var wood := Visuals.wood(Color("8a5a3b"))
	for x in [-1.3, 1.3]:
		_add(MapBuilder.box(Vector3(0.18, 3.0, 0.18)), wood, Vector3(x, 1.5, 0), board)
	_add(MapBuilder.box(Vector3(3.0, 2.0, 0.16)), MapBuilder.mat(Color("fff1d6")), Vector3(0, 2.0, 0), board)
	_add(MapBuilder.box(Vector3(3.2, 0.3, 0.3)), MapBuilder.mat(Color("b48cff")), Vector3(0, 3.1, 0), board)
	var title := Label3D.new()
	title.text = "Lunapark Görevleri"
	title.font_size = 64
	title.outline_size = 10
	title.modulate = Color("b48cff")
	title.outline_modulate = Color("ffffff")
	title.pixel_size = 0.005
	title.position = Vector3(0, 2.7, 0.1)
	board.add_child(title)
	_board_label = Label3D.new()
	_board_label.font_size = 40
	_board_label.modulate = Color("1f2a44")
	_board_label.outline_size = 0
	_board_label.pixel_size = 0.005
	_board_label.width = 520
	_board_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_label.position = Vector3(0, 1.85, 0.1)
	board.add_child(_board_label)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 3.0, 0.4)
	shape.shape = bs
	shape.position = Vector3(0, 1.5, 0)
	body.add_child(shape)
	board.add_child(body)


func _build_decor() -> void:
	# yolun iki yanında bayraklı direkler
	var poles := []
	var x := gate_x + 3.0
	while x < -9.0:
		poles.append(x)
		x += 7.0
	for side in [-3.2, 3.2]:
		for i in poles.size():
			var lamp := MapBuilder.make("lamba", 0, 0)
			lamp.position = Vector3(poles[i], 0, side)
			add_child(lamp)
			if i + 1 < poles.size():
				_flags(Vector3(poles[i], 2.9, side), Vector3(poles[i + 1], 2.9, side))
	# meydanın çevresinde bayrak ipleri
	for i in 8:
		var a0 := TAU * i / 8
		var a1 := TAU * (i + 1) / 8
		_flags(Vector3(sin(a0) * 9.5, 3.4, cos(a0) * 9.5), Vector3(sin(a1) * 9.5, 3.4, cos(a1) * 9.5))
		var lamp := MapBuilder.make("lamba", sin(a0) * 9.5, cos(a0) * 9.5)
		lamp.position = Vector3(sin(a0) * 9.5, 0, cos(a0) * 9.5)
		add_child(lamp)
	# pamuk şeker arabası ve balon satıcısı
	_candy_cart(Vector3(5, 0, 6))
	for i in 5:
		var b := _add(MapBuilder.sphere(0.32, 12, 8), MapBuilder.mat(Color(BRIGHT[i])), Vector3(-5.0 + (i - 2) * 0.35, 3.0 + (i % 2) * 0.4, -6.0), self)
		b.scale = Vector3(1, 1.2, 1)
		_add(MapBuilder.box(Vector3(0.015, 2.4, 0.015)), MapBuilder.mat(Color("f1f1f1")), Vector3(-5.0, 1.5, -6.0))
	for p in [Vector3(-4, 0, 7.5), Vector3(4, 0, -7.5)]:
		var bench := MapBuilder.make("bank", p.x, p.z)
		bench.position = p
		bench.rotation.y = atan2(-p.x, -p.z)
		add_child(bench)
	# kıyı boyunca ağaçlar (kapı ve yollar boş kalır)
	for i in 40:
		var a := TAU * i / 40.0
		if absf(wrapf(a - PI * 1.5, -PI, PI)) < 0.35 or absf(wrapf(a, -PI, PI)) < 0.42:
			continue  # kapı ve çarpışan araba pisti
		var hd := carsi_bridge_local()
		if absf(wrapf(a - atan2(hd.x, hd.y), -PI, PI)) < 0.3:
			continue  # Çarşı Adası köprüsü
		var r := Islands.luna_radius(a) - 4.0 - fmod(i * 1.7, 2.5)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		var kind := "agac" if i % 3 != 0 else "cam"
		var t := MapBuilder.make(kind, p.x + 136.0, p.z)
		t.position = p
		add_child(t)


func _flags(from: Vector3, to: Vector3) -> void:
	var n := int(from.distance_to(to) / 0.7)
	var string := _add(MapBuilder.box(Vector3(from.distance_to(to), 0.03, 0.03)), MapBuilder.mat(Color("ffffff")), (from + to) / 2.0 - Vector3(0, 0.25, 0))
	string.rotation.y = atan2(-(to.z - from.z), to.x - from.x)
	for i in n:
		var t := (i + 0.5) / n
		var p := from.lerp(to, t) - Vector3(0, 0.5 * sin(PI * t) * 0.5 + 0.25, 0)
		var f := _add(MapBuilder.cyl(0.24, 0.0, 0.45, 3), MapBuilder.mat(Color(BRIGHT[i % BRIGHT.size()])), p - Vector3(0, 0.22, 0))
		f.rotation.y = atan2(-(to.z - from.z), to.x - from.x)
		f.scale = Vector3(1, 1, 0.25)


func _candy_cart(p: Vector3) -> void:
	var cart := Node3D.new()
	cart.position = p
	cart.rotation.y = 0.6
	add_child(cart)
	_add(MapBuilder.box(Vector3(1.6, 0.9, 0.9)), MapBuilder.mat(Color("ff7aa8")), Vector3(0, 0.75, 0), cart)
	for x in [-0.6, 0.6]:
		var w := _add(MapBuilder.cyl(0.3, 0.3, 0.1, 14), MapBuilder.mat(Color("1f2a44")), Vector3(x, 0.3, 0.5), cart)
		w.rotation.x = PI / 2.0
	_add(MapBuilder.box(Vector3(0.08, 1.4, 0.08)), MapBuilder.mat(Color("ffffff")), Vector3(0, 1.9, 0), cart)
	_add(MapBuilder.cyl(0.0, 1.0, 0.5, 12), MapBuilder.mat(Color("5bb3ff")), Vector3(0, 2.75, 0), cart)
	for i in 3:
		var cotton := _add(MapBuilder.sphere(0.22, 10, 8), MapBuilder.mat(Color("ffc4de")), Vector3(-0.5 + i * 0.5, 1.55, 0), cart)
		cotton.scale = Vector3(1, 1.3, 1)
	var l := Label3D.new()
	l.text = "Pamuk Şeker"
	l.font_size = 56
	l.outline_size = 10
	l.outline_modulate = Color("1f2a44")
	l.pixel_size = 0.005
	l.position = Vector3(0, 0.8, 0.47)
	cart.add_child(l)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.4, 1.2)
	shape.shape = bs
	shape.position = Vector3(0, 0.7, 0)
	body.add_child(shape)
	cart.add_child(body)


func _add(m: Mesh, material: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi

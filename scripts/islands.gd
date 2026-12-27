extends RefCounted
## Dünyanın şekli: büyük ana ada, doğusunda lunapark adası ve aralarındaki köprü.
## Kıyılar girintili çıkıntılıdır: her yöndeki kıyı uzaklığı birkaç dalganın toplamıdır.
## Açı 0 = +z (güney), 90 derece = +x (doğu). Nokta = merkez + (sin a, cos a) * yarıçap.

const MapBuilder = preload("res://scripts/map_builder.gd")
const Visuals = preload("res://scripts/visuals.gd")

const MAIN_CENTER := Vector2.ZERO
const MAIN_BASE := 74.0
const LUNA_BASE := 40.0
const BRIDGE_GAP := 22.0  # iki kıyı arasındaki deniz
const BRIDGE_HALF := 2.0  # köprünün yarı genişliği
const BRIDGE_RISE := 1.4  # köprünün ortası ne kadar yüksek
const BEACH := 4.0  # kumsalın genişliği
const WALK_MARGIN := 1.8  # kıyıdan sonra kumsalda yürünebilen kısım
const SEGMENTS := 180


## Ana adanın merkezden kıyıya uzaklığı (açı radyan).
static func main_radius(a: float) -> float:
	return MAIN_BASE + 6.0 * sin(3.0 * a + 1.0) + 4.0 * sin(5.0 * a + 2.0) + 2.5 * sin(9.0 * a + 0.5) + 1.2 * sin(14.0 * a)


static func luna_radius(a: float) -> float:
	return LUNA_BASE + 3.0 * sin(2.0 * a + 0.3) + 2.5 * sin(4.0 * a + 1.7) + 1.5 * sin(7.0 * a)


## Lunapark adasının merkezi: ana adanın doğu kıyısından köprü boyu kadar ötede.
static func luna_center() -> Vector2:
	return Vector2(main_radius(PI / 2.0) + BRIDGE_GAP + luna_radius(PI * 1.5), 0.0)


static func angle_of(p: Vector2, center: Vector2) -> float:
	var d := p - center
	return atan2(d.x, d.y)


## Kıyıya uzaklık: içerideyse artı, denizdeyse eksi.
static func coast_distance(p: Vector2) -> float:
	return main_radius(angle_of(p, MAIN_CENTER)) - p.distance_to(MAIN_CENTER)


static func luna_coast_distance(p: Vector2) -> float:
	var c := luna_center()
	return luna_radius(angle_of(p, c)) - p.distance_to(c)


## Köprünün başı ve sonu (x), köprü z = 0 üzerinde doğu-batı uzanır.
static func bridge_start() -> float:
	return main_radius(PI / 2.0) - 1.5


static func bridge_end() -> float:
	return luna_center().x - luna_radius(PI * 1.5) + 1.5


static func on_bridge(p: Vector2) -> bool:
	return p.x >= bridge_start() - 0.5 and p.x <= bridge_end() + 0.5 and absf(p.y) <= BRIDGE_HALF - 0.3


## Oyuncu burada durabilir mi (karada, kumsalın kuru kısmında ya da köprüde)?
static func is_on_land(p: Vector2) -> bool:
	return coast_distance(p) > -WALK_MARGIN or luna_coast_distance(p) > -WALK_MARGIN or on_bridge(p)


static func on_luna(p: Vector2) -> bool:
	return luna_coast_distance(p) > -WALK_MARGIN


## Köprünün üstünün yüksekliği (x'e göre hafif kemer).
static func bridge_height(x: float) -> float:
	var t := clampf((x - bridge_start()) / (bridge_end() - bridge_start()), 0.0, 1.0)
	return 0.02 + BRIDGE_RISE * sin(PI * t)


## Kıyı çizgisi noktaları (harita ekranı için).
static func outline(main: bool, grow: float = 0.0, count: int = 120) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := MAIN_CENTER if main else luna_center()
	for i in count:
		var a := TAU * i / count
		var r := (main_radius(a) if main else luna_radius(a)) + grow
		out.append(c + Vector2(sin(a), cos(a)) * r)
	return out


# ---------- 3B kurulum ----------

## İki adayı, kumsallarını, denizi ve köprüyü kurar.
static func build(parent: Node3D) -> void:
	var water := MeshInstance3D.new()
	water.name = "Deniz"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400, 2400)
	water.mesh = plane
	water.material_override = Visuals.water_material(MAIN_CENTER, MAIN_BASE + BEACH, luna_center(), LUNA_BASE + BEACH)
	water.position = Vector3(60, -0.45, 0)
	parent.add_child(water)
	_build_island(parent, "AnaAda", MAIN_CENTER, true)
	_build_island(parent, "LunaparkAdasi", luna_center(), false)
	_build_bridge(parent)


static func _build_island(parent: Node3D, island_name: String, c: Vector2, main: bool) -> void:
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sand := SurfaceTool.new()
	sand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := SurfaceTool.new()
	foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(c.x, 0.0, c.y)
	for i in SEGMENTS:
		var a0 := TAU * i / SEGMENTS
		var a1 := TAU * (i + 1) / SEGMENTS
		var r0 := main_radius(a0) if main else luna_radius(a0)
		var r1 := main_radius(a1) if main else luna_radius(a1)
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		# çimen: ortadan kıyıya yelpaze, kıyıda küçük bir basamak
		var g0 := center + d0 * r0
		var g1 := center + d1 * r1
		_tri(grass, center, g1, g0)
		var e0 := center + d0 * (r0 + 0.35) + Vector3(0, -0.14, 0)
		var e1 := center + d1 * (r1 + 0.35) + Vector3(0, -0.14, 0)
		_quad(grass, g1, g0, e0, e1)
		# kumsal: kıyıdan denize doğru eğim
		var s0 := center + d0 * (r0 + BEACH) + Vector3(0, -0.75, 0)
		var s1 := center + d1 * (r1 + BEACH) + Vector3(0, -0.75, 0)
		var i0 := center + d0 * (r0 - 0.4) + Vector3(0, -0.02, 0)
		var i1 := center + d1 * (r1 - 0.4) + Vector3(0, -0.02, 0)
		_quad(sand, i1, i0, s0, s1)
		# kıyı köpüğü: kumun denize girdiği çizginin iki yanında ince şerit
		var wet := BEACH * 0.55
		var f0a := center + d0 * (r0 + wet - 1.2) + Vector3(0, -0.41, 0)
		var f1a := center + d1 * (r1 + wet - 1.2) + Vector3(0, -0.41, 0)
		var f0b := center + d0 * (r0 + wet + 1.6) + Vector3(0, -0.41, 0)
		var f1b := center + d1 * (r1 + wet + 1.6) + Vector3(0, -0.41, 0)
		foam.set_uv(Vector2(0, 0))
		foam.add_vertex(f1a)
		foam.set_uv(Vector2(0, 0))
		foam.add_vertex(f0a)
		foam.set_uv(Vector2(0, 1))
		foam.add_vertex(f0b)
		foam.set_uv(Vector2(0, 0))
		foam.add_vertex(f1a)
		foam.set_uv(Vector2(0, 1))
		foam.add_vertex(f0b)
		foam.set_uv(Vector2(0, 1))
		foam.add_vertex(f1b)
	grass.generate_normals()
	sand.generate_normals()
	var grass_mesh := grass.commit()
	var sand_mesh := sand.commit()
	var gm := Visuals.grass_material(Color("5fb35a") if main else Color("6fc062"))
	var sm := Visuals.sand_material()
	var root := Node3D.new()
	root.name = island_name
	parent.add_child(root)
	var gi := MeshInstance3D.new()
	gi.mesh = grass_mesh
	gi.material_override = gm
	gi.add_to_group("cimen")
	root.add_child(gi)
	var si := MeshInstance3D.new()
	si.mesh = sand_mesh
	si.material_override = sm
	root.add_child(si)
	var fi := MeshInstance3D.new()
	fi.name = "Kopuk"
	fi.mesh = foam.commit()
	fi.material_override = Visuals.foam_material()
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fi)
	var body := StaticBody3D.new()
	body.name = "Zemin"
	for m in [grass_mesh, sand_mesh]:
		var shape := CollisionShape3D.new()
		var concave: ConcavePolygonShape3D = m.create_trimesh_shape()
		concave.backface_collision = true
		shape.shape = concave
		body.add_child(shape)
	root.add_child(body)


static func _build_bridge(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Kopru"
	parent.add_child(root)
	var x0 := bridge_start() - 1.0
	var x1 := bridge_end() + 1.0
	var n := 28
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := BRIDGE_HALF
	for i in n:
		var xa := lerpf(x0, x1, float(i) / n)
		var xb := lerpf(x0, x1, float(i + 1) / n)
		var ya := bridge_height(xa)
		var yb := bridge_height(xb)
		_quad(deck, Vector3(xa, ya, -w), Vector3(xb, yb, -w), Vector3(xb, yb, w), Vector3(xa, ya, w))
		for side in [-w, w]:
			_quad(deck, Vector3(xa, ya, side), Vector3(xb, yb, side), Vector3(xb, yb - 0.45, side), Vector3(xa, ya - 0.45, side))
	deck.generate_normals()
	var deck_mesh := deck.commit()
	var wood := MapBuilder.mat(Color("c98b52"))
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = deck_mesh
	mi.material_override = wood
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "KopruZemin"
	var shape := CollisionShape3D.new()
	var concave: ConcavePolygonShape3D = deck_mesh.create_trimesh_shape()
	concave.backface_collision = true
	shape.shape = concave
	body.add_child(shape)
	root.add_child(body)
	# korkuluklar: direkler ve üst tırabzan
	var white := MapBuilder.mat(Color("fffaf0"))
	var red := MapBuilder.mat(Color("e35d5b"))
	var post := MapBuilder.box(Vector3(0.16, 1.0, 0.16))
	var steps := int((x1 - x0) / 2.0)
	for i in steps + 1:
		var x := lerpf(x0 + 0.5, x1 - 0.5, float(i) / steps)
		for side in [-w + 0.1, w - 0.1]:
			_add(root, post, red if i % 2 == 0 else white, Vector3(x, bridge_height(x) + 0.5, side))
	for i in n:
		var xa := lerpf(x0 + 0.5, x1 - 0.5, float(i) / n)
		var xb := lerpf(x0 + 0.5, x1 - 0.5, float(i + 1) / n)
		var pa := Vector3(xa, bridge_height(xa) + 1.0, 0)
		var pb := Vector3(xb, bridge_height(xb) + 1.0, 0)
		var mid := (pa + pb) / 2.0
		var length := pa.distance_to(pb)
		for side in [-w + 0.1, w - 0.1]:
			var rail := _add(root, MapBuilder.box(Vector3(length + 0.05, 0.12, 0.14)), white, mid + Vector3(0, 0, side))
			rail.rotation.z = atan2(pb.y - pa.y, pb.x - pa.x)
	# denizdeki ayaklar
	for t in [0.25, 0.5, 0.75]:
		var x := lerpf(bridge_start(), bridge_end(), t)
		for side in [-w + 0.4, w - 0.4]:
			var h := bridge_height(x) + 1.2
			_add(root, MapBuilder.cyl(0.35, 0.45, h, 12), MapBuilder.mat(Color("b9a58c")), Vector3(x, bridge_height(x) - 0.45 - h / 2.0 + 0.05, side))
	# köprü fenerleri
	for t in [0.12, 0.5, 0.88]:
		var x := lerpf(bridge_start(), bridge_end(), t)
		for side in [-w - 0.1, w + 0.1]:
			var lamp := MapBuilder.make("lamba", 0, 0)
			lamp.position = Vector3(x, bridge_height(x), side)
			root.add_child(lamp)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


static func _add(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

extends Node3D
## Adalarda parlayan altınlar: oyuncu üstünden geçince toplanır, biraz sonra başka yerde yeniden çıkar.
## Mağazalarda harcanan altın buradan kazanılır.

signal collected(amount: int)

const MapBuilder = preload("res://scripts/map_builder.gd")
const Islands = preload("res://scripts/islands.gd")

const COUNT := 22
const VALUE := 5
const PICK_RADIUS := 1.3
const RESPAWN_TIME := 12.0

var player: Node3D
## Altın çıkmayacak yerler: [Vector2 merkez, yarıçap]
var blocked: Array = []

var _coins := []  # {node, timer}
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _mat: StandardMaterial3D
var _mesh: CylinderMesh


func _ready() -> void:
	name = "Altinlar"
	_rng.randomize()
	_mat = MapBuilder.mat(Color("ffcf33"), 0.25)
	_mat.metallic = 0.6
	_mat.emission_enabled = true
	_mat.emission = Color("ffb300")
	_mat.emission_energy_multiplier = 0.35
	_mesh = MapBuilder.cyl(0.34, 0.34, 0.08, 24)
	for i in COUNT:
		var n := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		mi.material_override = _mat
		mi.rotation.x = PI / 2.0
		n.add_child(mi)
		var star := MeshInstance3D.new()
		star.mesh = MapBuilder.cyl(0.18, 0.18, 0.1, 5)
		star.material_override = MapBuilder.mat(Color("fff3b0"), 0.3)
		star.rotation.x = PI / 2.0
		n.add_child(star)
		add_child(n)
		_coins.append({"node": n, "timer": 0.0})
		_place(n)


func _place(n: Node3D) -> void:
	for attempt in 30:
		# çoğu ana adada, birazı lunaparkta ve Çarşı Adası'nda
		var roll := _rng.randf()
		var k := "luna" if roll < 0.22 else ("avm" if roll < 0.38 else "ana")
		var c := Islands.center_of(k)
		var a := _rng.randf() * TAU
		var edge: float = Islands.radius_of(k, a) - 4.0
		var d := sqrt(_rng.randf()) * edge
		var p := c + Vector2(sin(a), cos(a)) * d
		var ok := true
		for b in blocked:
			if p.distance_to(b[0]) < b[1]:
				ok = false
				break
		if ok:
			n.position = Vector3(p.x, 1.0, p.y)
			n.visible = true
			return
	n.position = Vector3(0, 1.0, 3)
	n.visible = true


func _process(delta: float) -> void:
	_time += delta
	var pp := player.global_position if player != null else Vector3(1e6, 0, 0)
	for c in _coins:
		var n: Node3D = c["node"]
		if not n.visible:
			c["timer"] -= delta
			if c["timer"] <= 0.0:
				_place(n)
			continue
		n.rotation.y = _time * 2.2 + n.position.x
		n.position.y = 1.0 + sin(_time * 3.0 + n.position.z) * 0.12
		var flat := Vector2(pp.x - n.position.x, pp.z - n.position.z)
		if flat.length() < PICK_RADIUS and absf(pp.y + 1.0 - n.position.y) < 1.6:
			n.visible = false
			c["timer"] = RESPAWN_TIME
			_popup(n.position)
			collected.emit(VALUE)


func _popup(at: Vector3) -> void:
	var l := Label3D.new()
	l.text = "+%d" % VALUE
	l.font_size = 72
	l.outline_size = 12
	l.modulate = Color("ffcf33")
	l.outline_modulate = Color("1f2a44")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	l.position = at + Vector3(0, 0.5, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y + 2.0, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

extends "res://scripts/minigame.gd"
## Lunapark oyunu: Köstebek Vur. Masadaki deliklerden köstebekler çıkar; dokunan vurur.
## Köstebek yukarıdayken vurulabilir. Altın köstebek 3 puan. Bazen delikten tavşan çıkar:
## tavşana dokunan 3 puan kaybeder. Oyun ilerledikçe köstebekler daha kısa kalır.

const HOLES := [
	Vector2(-1.1, -0.75), Vector2(0, -0.75), Vector2(1.1, -0.75),
	Vector2(-1.1, 0.05), Vector2(0, 0.05), Vector2(1.1, 0.05),
	Vector2(-1.1, 0.85), Vector2(0, 0.85), Vector2(1.1, 0.85),
]
const DOWN_Y := 0.35
const UP_Y := 1.0
const TABLE_TOP := 0.95

var _body_mat: StandardMaterial3D
var _gold_mat: StandardMaterial3D


func _init() -> void:
	name = "KostebekOyunu"
	game_id = "kostebek"
	title = "Köstebek Vur!"
	hint = "Köstebeğe dokun, tavşana dokunma! Altın köstebek 3 puan"
	end_text = "%d köstebek vurdun"
	duration = 40.0
	cam_pos = Vector3(0, 3.1, 2.7)
	cam_target = Vector3(0, 0.8, -0.2)
	_body_mat = MapBuilder.mat(Color("8a5a3b"), 0.8)
	_gold_mat = MapBuilder.mat(Color("ffcf33"), 0.25)
	_gold_mat.metallic = 0.5
	_gold_mat.emission_enabled = true
	_gold_mat.emission = Color("ffb300")
	_gold_mat.emission_energy_multiplier = 0.4


func _spawn_interval(p: float) -> float:
	return lerpf(0.8, 0.38, p)


func _spawn() -> void:
	var free := []
	for i in HOLES.size():
		if not _targets.any(func(t): return t["hole"] == i):
			free.append(i)
	if free.is_empty():
		return
	var hole: int = free[_rng.randi() % free.size()]
	var p := progress()
	var bad := _rng.randf() < lerpf(0.15, 0.28, p)
	var gold := not bad and _rng.randf() < 0.1
	var n := _make_bunny() if bad else _make_mole(gold)
	add_child(n)
	n.position = Vector3(HOLES[hole].x, DOWN_Y, HOLES[hole].y)
	var stay := _rng.randf_range(0.7, 1.15) * lerpf(1.0, 0.55, p) * (0.75 if gold else 1.0)
	if bad:
		stay *= 1.3
	_targets.append({"node": n, "gold": gold, "bad": bad, "hole": hole, "t": 0.0, "stay": stay, "r": 0.42, "aim": Vector3(0, 0.25, 0)})


func _update_targets(delta: float) -> void:
	for m in _targets.duplicate():
		m["t"] += delta
		var n: Node3D = m["node"]
		var t: float = m["t"]
		var up := clampf(t / 0.15, 0.0, 1.0)
		var down := clampf((t - 0.15 - m["stay"]) / 0.15, 0.0, 1.0)
		n.position.y = lerpf(DOWN_Y, UP_Y, up - down)
		if down >= 1.0:
			_targets.erase(m)
			n.queue_free()


func _hittable(t: Dictionary) -> bool:
	return t["node"].position.y > TABLE_TOP - 0.15


## Vurulan köstebek yassılaşıp deliğine iner.
func _on_hit(m: Dictionary) -> void:
	var n: Node3D = m["node"]
	var tw := create_tween()
	tw.tween_property(n, "scale", Vector3(1.3, 0.35, 1.3), 0.08)
	tw.tween_property(n, "position:y", DOWN_Y, 0.2)
	tw.tween_callback(n.queue_free)
	# yıldızlar
	for i in 5:
		var star := _add(MapBuilder.sphere(0.06, 6, 4), MapBuilder.mat(Color("ffcf33")), n.position + Vector3(0, 0.6, 0))
		var a := TAU * i / 5.0
		var tw2 := create_tween()
		tw2.tween_property(star, "position", star.position + Vector3(cos(a) * 0.5, 0.3, sin(a) * 0.5), 0.35)
		tw2.tween_callback(star.queue_free)


## Tavşan: beyaz, uzun kulaklı. Dokunulmamalı.
func _make_bunny() -> Node3D:
	var n := Node3D.new()
	n.name = "Tavsan"
	var white := MapBuilder.mat(Color("f7f7f7"), 0.8)
	var pink := MapBuilder.mat(Color("ff9ec4"), 0.6)
	var dark := MapBuilder.mat(Color("1f2a44"), 0.3)
	var body := MeshInstance3D.new()
	body.mesh = MapBuilder.sphere(0.3, 16, 12)
	body.material_override = white
	body.scale = Vector3(1.0, 1.2, 1.0)
	n.add_child(body)
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = MapBuilder.sphere(0.08, 10, 8)
		ear.material_override = white
		ear.scale = Vector3(0.8, 3.2, 0.5)
		ear.position = Vector3(0.12 * side, 0.55, 0)
		ear.rotation.z = -0.18 * side
		n.add_child(ear)
		var inner := MeshInstance3D.new()
		inner.mesh = MapBuilder.sphere(0.05, 8, 6)
		inner.material_override = pink
		inner.scale = Vector3(0.7, 3.4, 0.4)
		inner.position = Vector3(0.12 * side, 0.55, 0.03)
		inner.rotation.z = -0.18 * side
		n.add_child(inner)
		var eye := MeshInstance3D.new()
		eye.mesh = MapBuilder.sphere(0.04, 8, 6)
		eye.material_override = dark
		eye.position = Vector3(0.1 * side, 0.12, 0.26)
		n.add_child(eye)
	var nose := MeshInstance3D.new()
	nose.mesh = MapBuilder.sphere(0.035, 8, 6)
	nose.material_override = pink
	nose.position = Vector3(0, 0.03, 0.3)
	n.add_child(nose)
	return n


func _make_mole(gold: bool) -> Node3D:
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = MapBuilder.sphere(0.3, 16, 12)
	body.material_override = _gold_mat if gold else _body_mat
	body.scale = Vector3(1.0, 1.25, 1.0)
	n.add_child(body)
	var belly := MeshInstance3D.new()
	belly.mesh = MapBuilder.sphere(0.2, 12, 8)
	belly.material_override = MapBuilder.mat(Color("f1d3b0"))
	belly.position = Vector3(0, -0.02, 0.16)
	belly.scale = Vector3(1.0, 1.1, 0.6)
	n.add_child(belly)
	var black := MapBuilder.mat(Color("1f2a44"), 0.3)
	for x in [-0.1, 0.1]:
		var eye := MeshInstance3D.new()
		eye.mesh = MapBuilder.sphere(0.05, 8, 6)
		eye.material_override = black
		eye.position = Vector3(x, 0.18, 0.25)
		n.add_child(eye)
	var nose := MeshInstance3D.new()
	nose.mesh = MapBuilder.sphere(0.07, 8, 6)
	nose.material_override = MapBuilder.mat(Color("ff7aa8"))
	nose.position = Vector3(0, 0.08, 0.31)
	n.add_child(nose)
	if gold:
		var hat := MeshInstance3D.new()
		hat.mesh = MapBuilder.cyl(0.14, 0.2, 0.16, 12)
		hat.material_override = MapBuilder.mat(Color("e35d5b"))
		hat.position = Vector3(0, 0.4, 0)
		n.add_child(hat)
	return n


func _build_stand() -> void:
	var wood := MapBuilder.mat(Color("6fbf5a"))
	_add(MapBuilder.box(Vector3(3.8, TABLE_TOP, 2.6)), wood, Vector3(0, TABLE_TOP / 2.0, 0.05))
	_add(MapBuilder.box(Vector3(3.9, 0.08, 2.7)), MapBuilder.mat(Color("c98b52")), Vector3(0, TABLE_TOP + 0.01, 0.05))
	var dirt := MapBuilder.mat(Color("3b2a20"))
	for h in HOLES:
		_add(MapBuilder.cyl(0.36, 0.36, 0.02, 20), dirt, Vector3(h.x, TABLE_TOP + 0.06, h.y))
		var ring := _add(MapBuilder.cyl(0.42, 0.42, 0.03, 20), MapBuilder.mat(Color("8a5a3b")), Vector3(h.x, TABLE_TOP + 0.045, h.y))
		ring.scale = Vector3(1, 1, 1)
	# ön yüzde renkli şerit
	for i in 7:
		_add(MapBuilder.box(Vector3(0.54, 0.7, 0.04)), MapBuilder.mat(Color("ffcf33") if i % 2 == 0 else Color("5bb3ff")), Vector3(-1.62 + i * 0.54, 0.45, 1.37))
	_awning(3.6, Color("6ad08a"), Color("ffffff"))
	_sign("Köstebek Vur!", Color("ffcf33"), Vector3(0, 3.3, 0.2))
	# süs: tokmak
	var mallet := Node3D.new()
	mallet.position = Vector3(1.9, TABLE_TOP + 0.15, 1.0)
	mallet.rotation = Vector3(0, 0.4, PI / 2.0)
	add_child(mallet)
	var handle := MeshInstance3D.new()
	handle.mesh = MapBuilder.cyl(0.04, 0.04, 0.8, 8)
	handle.material_override = MapBuilder.mat(Color("c98b52"))
	mallet.add_child(handle)
	var head := MeshInstance3D.new()
	head.mesh = MapBuilder.cyl(0.14, 0.14, 0.36, 14)
	head.material_override = MapBuilder.mat(Color("e35d5b"))
	head.position = Vector3(0, 0.4, 0)
	head.rotation.x = PI / 2.0
	mallet.add_child(head)
	_collider(Vector3(3.9, 1.2, 2.8), Vector3(0, 0.6, 0.05))

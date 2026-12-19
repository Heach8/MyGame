extends "res://scripts/minigame.gd"
## Lunapark oyunu: Ördek Avı. İki sıra ördek suda yüzerek geçer; dokunan vurur.
## Ön sıra sağa, arka sıra sola gider. Altın ördek 3 puan.

const ROWS := [
	{"z": -1.5, "y": 1.05, "dir": 1.0},
	{"z": -2.6, "y": 1.75, "dir": -1.0},
]
const EDGE := 3.0

var _yellow: StandardMaterial3D
var _gold: StandardMaterial3D
var _orange: StandardMaterial3D
var _black: StandardMaterial3D


func _init() -> void:
	name = "OrdekOyunu"
	game_id = "ordek"
	title = "Ördek Avı!"
	hint = "Yüzen ördeklere dokun! Altın ördek 3 puan"
	end_text = "%d ördek vurdun"
	duration = 40.0
	cam_pos = Vector3(0, 2.35, 1.9)
	cam_target = Vector3(0, 1.25, -2.4)
	_yellow = MapBuilder.mat(Color("ffd23f"), 0.4)
	_gold = MapBuilder.mat(Color("ffcf33"), 0.2)
	_gold.metallic = 0.6
	_gold.emission_enabled = true
	_gold.emission = Color("ffb300")
	_gold.emission_energy_multiplier = 0.45
	_orange = MapBuilder.mat(Color("ff8c42"))
	_black = MapBuilder.mat(Color("1f2a44"), 0.3)


func _spawn_interval(progress: float) -> float:
	return lerpf(0.8, 0.42, progress)


func _spawn() -> void:
	var row: int = _rng.randi() % ROWS.size()
	var r: Dictionary = ROWS[row]
	var gold := _rng.randf() < 0.12
	var n := _make_duck(gold, r["dir"])
	add_child(n)
	n.position = Vector3(-EDGE * r["dir"], r["y"], r["z"])
	var speed := _rng.randf_range(1.3, 2.1) * (1.3 if gold else 1.0)
	_targets.append({"node": n, "gold": gold, "dir": r["dir"], "speed": speed, "r": 0.4, "aim": Vector3(0, 0.25, 0)})


func _update_targets(delta: float) -> void:
	for d in _targets.duplicate():
		var n: Node3D = d["node"]
		n.position.x += d["dir"] * d["speed"] * delta
		n.rotation.z = sin(Time.get_ticks_msec() / 200.0 + n.position.x) * 0.08
		if absf(n.position.x) > EDGE + 0.1:
			_targets.erase(d)
			n.queue_free()


## Vurulan ördek arkaya devrilir.
func _on_hit(d: Dictionary) -> void:
	var n: Node3D = d["node"]
	var tw := create_tween()
	tw.tween_property(n, "rotation:x", -PI / 2.0, 0.2)
	tw.tween_property(n, "position:y", n.position.y - 0.5, 0.2)
	tw.tween_callback(n.queue_free)


func _make_duck(gold: bool, dir: float) -> Node3D:
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = MapBuilder.sphere(0.28, 16, 12)
	body.material_override = _gold if gold else _yellow
	body.scale = Vector3(1.35, 0.85, 1.0)
	body.position = Vector3(0, 0.1, 0)
	n.add_child(body)
	var head := MeshInstance3D.new()
	head.mesh = MapBuilder.sphere(0.17, 14, 10)
	head.material_override = _gold if gold else _yellow
	head.position = Vector3(0.24 * dir, 0.4, 0)
	n.add_child(head)
	var beak := MeshInstance3D.new()
	beak.mesh = MapBuilder.box(Vector3(0.16, 0.06, 0.12))
	beak.material_override = _orange
	beak.position = Vector3(0.42 * dir, 0.38, 0)
	n.add_child(beak)
	var eye := MeshInstance3D.new()
	eye.mesh = MapBuilder.sphere(0.035, 8, 6)
	eye.material_override = _black
	eye.position = Vector3(0.3 * dir, 0.46, 0.12)
	n.add_child(eye)
	var tail := MeshInstance3D.new()
	tail.mesh = MapBuilder.cyl(0.0, 0.1, 0.2, 6)
	tail.material_override = _gold if gold else _yellow
	tail.position = Vector3(-0.36 * dir, 0.24, 0)
	tail.rotation.z = -1.0 * dir
	n.add_child(tail)
	return n


func _build_stand() -> void:
	var blue := MapBuilder.mat(Color("4f7cd6"))
	var water := MapBuilder.mat(Color("5bc8f0"), 0.1)
	var wood := MapBuilder.mat(Color("c98b52"))
	# arka duvar ve yan paneller
	_add(MapBuilder.box(Vector3(6.2, 3.0, 0.2)), blue, Vector3(0, 1.5, -3.3))
	for x in [-EDGE - 0.15, EDGE + 0.15]:
		_add(MapBuilder.box(Vector3(0.3, 2.8, 3.6)), MapBuilder.mat(Color("e35d5b")), Vector3(x, 1.4, -1.5))
	# ön tezgah
	_add(MapBuilder.box(Vector3(6.0, 1.0, 0.6)), MapBuilder.mat(Color("fff1d6")), Vector3(0, 0.5, 0))
	_add(MapBuilder.box(Vector3(6.1, 0.08, 0.7)), wood, Vector3(0, 1.02, 0))
	for i in 11:
		_add(MapBuilder.box(Vector3(0.54, 0.9, 0.04)), MapBuilder.mat(Color("5bb3ff") if i % 2 == 0 else Color("ffffff")), Vector3(-2.7 + i * 0.54, 0.5, 0.31))
	# iki su kanalı: ördekler bunun üstünde yüzer
	for r in ROWS:
		_add(MapBuilder.box(Vector3(6.0, r["y"] - 0.05, 0.7)), MapBuilder.mat(Color("2f5fa8")), Vector3(0, (r["y"] - 0.05) / 2.0, r["z"]))
		_add(MapBuilder.box(Vector3(6.0, 0.08, 0.6)), water, Vector3(0, r["y"] - 0.02, r["z"]))
		# dalgalar
		for i in 10:
			var wave := _add(MapBuilder.cyl(0.18, 0.18, 0.08, 10), water, Vector3(-2.7 + i * 0.6, r["y"] + 0.04, r["z"] + 0.28))
			wave.rotation.x = PI / 2.0
	# arka duvarda yıldızlar
	for i in 6:
		var star := _add(MapBuilder.cyl(0.22, 0.22, 0.05, 5), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3(-2.5 + i, 2.6 + (i % 2) * 0.2, -3.18))
		star.rotation.x = PI / 2.0
	# tente sadece ön kısmı örter (oyun sırasında gizlenir)
	_awning(6.0, Color("ffcf33"), Color("e35d5b"))
	_sign("Ördek Avı!", Color("ffffff"), Vector3(0, 3.3, 0.2))
	_collider(Vector3(6.6, 3.0, 4.0), Vector3(0, 1.5, -1.6))

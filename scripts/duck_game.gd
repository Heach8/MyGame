extends "res://scripts/minigame.gd"
## Lunapark oyunu: Ördek Avı. İki sıra ördek suda yüzerek geçer; dokunan vurur.
## Ördekler iki yandan da gelebilir, hızları oyun ilerledikçe artar ve ara sıra suya dalar
## (dalınca vurulamaz). Aralarında kurbağalar da yüzer: kurbağaya dokunan 3 puan kaybeder.
## Altın ördek 3 puan.

const ROWS := [
	{"z": -1.5, "y": 1.05, "dir": 1.0},
	{"z": -2.6, "y": 1.75, "dir": -1.0},
]
const EDGE := 3.0

var _yellow: StandardMaterial3D
var _gold: StandardMaterial3D
var _orange: StandardMaterial3D
var _black: StandardMaterial3D
var _frog: StandardMaterial3D
var _frog_belly: StandardMaterial3D


func _init() -> void:
	name = "OrdekOyunu"
	game_id = "ordek"
	title = "Ördek Avı!"
	hint = "Ördeklere dokun, kurbağalara dokunma! Altın ördek 3 puan"
	end_text = "%d ördek vurdun"
	duration = 40.0
	cam_pos = Vector3(0, 2.35, 1.9)
	cam_target = Vector3(0, 1.25, -2.4)
	_yellow = Visuals.plastic(Color("ffd23f"), 0.25)
	_gold = MapBuilder.mat(Color("ffcf33"), 0.2)
	_gold.metallic = 0.6
	_gold.emission_enabled = true
	_gold.emission = Color("ffb300")
	_gold.emission_energy_multiplier = 0.45
	_orange = Visuals.plastic(Color("ff8c42"))
	_black = MapBuilder.mat(Color("1f2a44"), 0.3)
	_frog = Visuals.plastic(Color("4caf50"), 0.3)
	_frog_belly = MapBuilder.mat(Color("c5e1a5"), 0.6)


func _spawn_interval(p: float) -> float:
	return lerpf(0.75, 0.32, p)


func _spawn() -> void:
	var row: int = _rng.randi() % ROWS.size()
	var r: Dictionary = ROWS[row]
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	var p := progress()
	var bad := _rng.randf() < lerpf(0.12, 0.25, p)
	var gold := not bad and _rng.randf() < 0.1
	var n := _make_frog(dir) if bad else _make_duck(gold, dir)
	add_child(n)
	n.position = Vector3(-EDGE * dir, r["y"], r["z"])
	# hız: başta yavaş, sona doğru neredeyse iki katı; altın ördek daha da hızlı
	var speed := _rng.randf_range(1.5, 2.4) * lerpf(1.0, 1.9, p) * (1.35 if gold else 1.0)
	_targets.append({
		"node": n, "gold": gold, "bad": bad, "dir": dir, "speed": speed, "y": r["y"],
		"r": 0.4, "aim": Vector3(0, 0.25, 0),
		# dalış: ördek yolda 0, 1 ya da 2 kez kısa süre suya dalar (vurulamaz)
		"dive_at": _rng.randf_range(0.6, 2.6) if _rng.randf() < lerpf(0.3, 0.75, p) else INF,
		"dive": 0.0, "t": 0.0,
	})


func _update_targets(delta: float) -> void:
	for d in _targets.duplicate():
		var n: Node3D = d["node"]
		d["t"] += delta
		n.position.x += d["dir"] * d["speed"] * delta
		n.rotation.z = sin(Time.get_ticks_msec() / 200.0 + n.position.x) * 0.08
		# dalış: 0.7 saniye suyun altında kalır, sonra yeniden çıkar
		if d["t"] >= d["dive_at"]:
			d["dive"] = d["t"] - d["dive_at"]
			if d["dive"] > 1.1:
				d["dive"] = 0.0
				d["dive_at"] = d["t"] + _rng.randf_range(0.8, 2.0)
		var under := 0.0
		if d["dive"] > 0.0:
			under = clampf(minf(d["dive"], 1.1 - d["dive"]) / 0.2, 0.0, 1.0)
		n.position.y = d["y"] - under * 0.62 + sin(d["t"] * 6.0) * 0.03
		if absf(n.position.x) > EDGE + 0.1:
			_targets.erase(d)
			n.queue_free()


## Suyun altına dalmış ördek vurulamaz.
func _hittable(d: Dictionary) -> bool:
	return d["node"].position.y > d["y"] - 0.3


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


## Kurbağa: yeşil, iri gözlü; ördeklerle birlikte yüzer. Dokunulmamalı.
func _make_frog(dir: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Kurbaga"
	var body := MeshInstance3D.new()
	body.mesh = MapBuilder.sphere(0.27, 16, 12)
	body.material_override = _frog
	body.scale = Vector3(1.25, 0.75, 1.1)
	body.position = Vector3(0, 0.12, 0)
	n.add_child(body)
	var belly := MeshInstance3D.new()
	belly.mesh = MapBuilder.sphere(0.2, 12, 8)
	belly.material_override = _frog_belly
	belly.scale = Vector3(1.2, 0.6, 1.0)
	belly.position = Vector3(0.06 * dir, 0.1, 0.1)
	n.add_child(belly)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = MapBuilder.sphere(0.09, 12, 8)
		eye.material_override = _frog
		eye.position = Vector3(0.15 * dir, 0.34, 0.11 * side)
		n.add_child(eye)
		var white := MeshInstance3D.new()
		white.mesh = MapBuilder.sphere(0.06, 10, 8)
		white.material_override = MapBuilder.mat(Color.WHITE, 0.3)
		white.position = Vector3(0.18 * dir, 0.36, 0.11 * side + 0.05)
		n.add_child(white)
		var pupil := MeshInstance3D.new()
		pupil.mesh = MapBuilder.sphere(0.03, 8, 6)
		pupil.material_override = _black
		pupil.position = Vector3(0.2 * dir, 0.37, 0.11 * side + 0.09)
		n.add_child(pupil)
	var mouth := MeshInstance3D.new()
	mouth.mesh = MapBuilder.box(Vector3(0.03, 0.02, 0.22))
	mouth.material_override = _black
	mouth.position = Vector3(0.33 * dir, 0.15, 0.0)
	n.add_child(mouth)
	return n


func _build_stand() -> void:
	var blue := Visuals.painted(Color("4f7cd6"))
	var water := Visuals.plastic(Color("3fb2e0"), 0.05)
	var wood := Visuals.wood(Color("c98b52"))
	# arka duvar ve yan paneller
	_add(MapBuilder.box(Vector3(6.2, 3.0, 0.2)), blue, Vector3(0, 1.5, -3.3))
	for x in [-EDGE - 0.15, EDGE + 0.15]:
		_add(MapBuilder.box(Vector3(0.3, 2.8, 3.6)), Visuals.painted(Color("e35d5b")), Vector3(x, 1.4, -1.5))
	# ön tezgah
	_add(MapBuilder.box(Vector3(6.0, 1.0, 0.6)), Visuals.painted(Color("fff1d6")), Vector3(0, 0.5, 0))
	_add(MapBuilder.box(Vector3(6.1, 0.08, 0.7)), wood, Vector3(0, 1.02, 0))
	for i in 11:
		_add(MapBuilder.box(Vector3(0.54, 0.9, 0.04)), Visuals.painted(Color("5bb3ff") if i % 2 == 0 else Color("ffffff")), Vector3(-2.7 + i * 0.54, 0.5, 0.31))
	# iki su kanalı: ördekler bunun üstünde yüzer
	for r in ROWS:
		_add(MapBuilder.box(Vector3(6.0, r["y"] - 0.05, 0.7)), Visuals.painted(Color("2f5fa8")), Vector3(0, (r["y"] - 0.05) / 2.0, r["z"]))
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

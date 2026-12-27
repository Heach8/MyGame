extends "res://scripts/minigame.gd"
## Lunapark oyunu: Balon Patlat. Standın arkasından balonlar yükselir, dokunan patlatır.
## 45 saniye sürer. Her balon 1, altın balon 3 puan; puan kadar altın kazanılır.
## Gri bulut balonlara dokunan 3 puan kaybeder. Balonlar oyun ilerledikçe hızlanır ve sallanır.

var _sphere: SphereMesh


func _init() -> void:
	name = "BalonOyunu"
	game_id = "balon"
	title = "Balon Patlat!"
	hint = "Balonlara dokun, gri bulutlara dokunma! Altın balon 3 puan"
	end_text = "%d balon patlattın"
	duration = 45.0
	cam_pos = Vector3(0, 1.9, 3.2)
	cam_target = Vector3(0, 2.7, -5.0)
	_sphere = MapBuilder.sphere(0.42, 18, 12)


func _spawn_interval(p: float) -> float:
	return lerpf(0.7, 0.3, p)


func _spawn() -> void:
	var p := progress()
	var bad := _rng.randf() < lerpf(0.12, 0.25, p)
	var gold := not bad and _rng.randf() < 0.1
	if bad:
		_spawn_cloud(p)
		return
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere
	var m: StandardMaterial3D = Visuals.plastic(Color("ffcf33") if gold else Color(COLORS[_rng.randi() % COLORS.size()]), 0.2).duplicate()
	if gold:
		m.metallic = 0.5
		m.emission_enabled = true
		m.emission = Color("ffb300")
		m.emission_energy_multiplier = 0.4
	mi.material_override = m
	mi.scale = Vector3(1.0, 1.18, 1.0)
	n.add_child(mi)
	var knot := MeshInstance3D.new()
	knot.mesh = MapBuilder.cyl(0.0, 0.07, 0.1, 6)
	knot.material_override = m
	knot.position.y = -0.52
	n.add_child(knot)
	var string := MeshInstance3D.new()
	string.mesh = MapBuilder.box(Vector3(0.015, 0.8, 0.015))
	string.material_override = MapBuilder.mat(Color("f1f1f1"))
	string.position.y = -0.97
	n.add_child(string)
	add_child(n)
	n.position = Vector3(_rng.randf_range(-3.6, 3.6), -0.6, _rng.randf_range(-6.5, -4.5))
	_targets.append({"node": n, "speed": _rng.randf_range(1.2, 2.1) * lerpf(1.0, 1.8, p) * (1.3 if gold else 1.0), "phase": _rng.randf() * TAU, "sway": lerpf(0.3, 1.4, p), "gold": gold, "r": 0.5})


## Gri bulut balon: dokunulmamalı (3 puan gider). Yüzü asık.
func _spawn_cloud(p: float) -> void:
	var n := Node3D.new()
	n.name = "Bulut"
	var grey := MapBuilder.mat(Color("6b7280"), 0.7)
	for c in [Vector3(0, 0, 0), Vector3(-0.3, -0.08, 0.02), Vector3(0.3, -0.06, 0.02), Vector3(0.1, 0.2, -0.02)]:
		var puff := MeshInstance3D.new()
		puff.mesh = MapBuilder.sphere(0.3, 14, 10)
		puff.material_override = grey
		puff.position = c
		n.add_child(puff)
	var dark := MapBuilder.mat(Color("1f2a44"), 0.4)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = MapBuilder.sphere(0.045, 8, 6)
		eye.material_override = dark
		eye.position = Vector3(0.11 * side, 0.06, 0.29)
		n.add_child(eye)
	var mouth := MeshInstance3D.new()
	mouth.mesh = MapBuilder.box(Vector3(0.16, 0.025, 0.02))
	mouth.material_override = dark
	mouth.position = Vector3(0, -0.08, 0.3)
	n.add_child(mouth)
	add_child(n)
	n.position = Vector3(_rng.randf_range(-3.6, 3.6), -0.6, _rng.randf_range(-6.5, -4.5))
	_targets.append({"node": n, "speed": _rng.randf_range(1.2, 2.0) * lerpf(1.0, 1.6, p), "phase": _rng.randf() * TAU, "sway": lerpf(0.3, 1.0, p), "gold": false, "bad": true, "r": 0.55})


func _update_targets(delta: float) -> void:
	for b in _targets.duplicate():
		var n: Node3D = b["node"]
		n.position.y += b["speed"] * delta
		n.position.x += sin(Time.get_ticks_msec() / 450.0 + b["phase"]) * b.get("sway", 0.3) * delta
		if n.position.y > 7.5:
			_targets.erase(b)
			n.queue_free()


## Balon patlar: renkli parçalar dağılır.
func _on_hit(b: Dictionary) -> void:
	var n: Node3D = b["node"]
	var at := n.position
	var color: Color = (n.get_child(0) as MeshInstance3D).material_override.albedo_color
	n.queue_free()
	for i in 7:
		var bit := MeshInstance3D.new()
		bit.mesh = MapBuilder.sphere(0.08, 6, 4)
		bit.material_override = MapBuilder.mat(color)
		bit.position = at
		add_child(bit)
		var a := TAU * i / 7.0
		var tw := create_tween()
		tw.tween_property(bit, "position", at + Vector3(cos(a), sin(a), 0.3) * 0.8, 0.3)
		tw.parallel().tween_property(bit, "scale", Vector3.ONE * 0.1, 0.3)
		tw.tween_callback(bit.queue_free)


func _build_stand() -> void:
	var wood := Visuals.wood(Color("c98b52"))
	var red := Visuals.painted(Color("e35d5b"))
	var white := Visuals.painted(Color("ffffff"))
	_add(MapBuilder.box(Vector3(3.4, 1.1, 1.0)), Visuals.painted(Color("fff1d6")), Vector3(0, 0.55, 0))
	_add(MapBuilder.box(Vector3(3.5, 0.1, 1.1)), wood, Vector3(0, 1.15, 0))
	for i in 6:
		_add(MapBuilder.box(Vector3(0.56, 1.0, 0.04)), red if i % 2 == 0 else white, Vector3(-1.4 + i * 0.56, 0.55, 0.52))
	_awning(3.2, Color("e35d5b"), Color("ffffff"))
	_sign("Balon Patlat!", Color("ffcf33"), Vector3(0, 3.3, 0.2))
	# süs balonları
	for i in 4:
		var x := -1.6 if i < 2 else 1.6
		var bal := _add(MapBuilder.sphere(0.3, 14, 10), Visuals.plastic(Color(COLORS[i * 2 % COLORS.size()]), 0.2), Vector3(x + (i % 2 - 0.5) * 0.5, 3.3 + (i % 2) * 0.35, -0.4), _roof)
		bal.scale = Vector3(1, 1.18, 1)
	_collider(Vector3(3.6, 2.6, 1.4), Vector3(0, 1.3, -0.1))

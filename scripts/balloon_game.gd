extends "res://scripts/minigame.gd"
## Lunapark oyunu: Balon Patlat. Standın arkasından balonlar yükselir, dokunan patlatır.
## 45 saniye sürer. Her balon 1, altın balon 3 puan; puan kadar altın kazanılır.

var _sphere: SphereMesh


func _init() -> void:
	name = "BalonOyunu"
	game_id = "balon"
	title = "Balon Patlat!"
	hint = "Balonlara dokun! Altın balon 3 puan"
	end_text = "%d balon patlattın"
	duration = 45.0
	cam_pos = Vector3(0, 1.9, 3.2)
	cam_target = Vector3(0, 2.7, -5.0)
	_sphere = MapBuilder.sphere(0.42, 18, 12)


func _spawn_interval(progress: float) -> float:
	return lerpf(0.75, 0.35, progress)


func _spawn() -> void:
	var gold := _rng.randf() < 0.12
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere
	var m := MapBuilder.mat(Color("ffcf33") if gold else Color(COLORS[_rng.randi() % COLORS.size()]), 0.25)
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
	_targets.append({"node": n, "speed": _rng.randf_range(1.1, 2.0) * (1.25 if gold else 1.0), "phase": _rng.randf() * TAU, "gold": gold, "r": 0.5})


func _update_targets(delta: float) -> void:
	for b in _targets.duplicate():
		var n: Node3D = b["node"]
		n.position.y += b["speed"] * delta
		n.position.x += sin(Time.get_ticks_msec() / 600.0 + b["phase"]) * 0.25 * delta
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
	var wood := MapBuilder.mat(Color("c98b52"))
	var red := MapBuilder.mat(Color("e35d5b"))
	var white := MapBuilder.mat(Color("ffffff"))
	_add(MapBuilder.box(Vector3(3.4, 1.1, 1.0)), MapBuilder.mat(Color("fff1d6")), Vector3(0, 0.55, 0))
	_add(MapBuilder.box(Vector3(3.5, 0.1, 1.1)), wood, Vector3(0, 1.15, 0))
	for i in 6:
		_add(MapBuilder.box(Vector3(0.56, 1.0, 0.04)), red if i % 2 == 0 else white, Vector3(-1.4 + i * 0.56, 0.55, 0.52))
	_awning(3.2, Color("e35d5b"), Color("ffffff"))
	_sign("Balon Patlat!", Color("ffcf33"), Vector3(0, 3.3, 0.2))
	# süs balonları
	for i in 4:
		var x := -1.6 if i < 2 else 1.6
		var bal := _add(MapBuilder.sphere(0.3, 14, 10), MapBuilder.mat(Color(COLORS[i * 2 % COLORS.size()]), 0.3), Vector3(x + (i % 2 - 0.5) * 0.5, 3.3 + (i % 2) * 0.35, -0.4), _roof)
		bal.scale = Vector3(1, 1.18, 1)
	_collider(Vector3(3.6, 2.6, 1.4), Vector3(0, 1.3, -0.1))

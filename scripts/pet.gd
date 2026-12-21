extends Node3D
## Evcil hayvanın görüntüsü ve hareketi: kedi, köpek ya da tavşan (kodla üretilir).
## "takip" kipinde oyuncunun arkasından gelir, durunca yanında oturur; "ev" kipinde evin
## içinde dolaşır (hayvan yatağı varsa arada onun üstünde yatar). Kurallar pets.gd'de.

const MapBuilder = preload("res://scripts/map_builder.gd")
const Pets = preload("res://scripts/pets.gd")

var info: Dictionary  # pets.gd kaydı (data["pets"][i])
var index := 0
var follow: Node3D  # takip edilen oyuncu
var home_rect := Rect2()  # ev kipinde dolaşılan alan (dünya x/z); boşsa takip eder
var home_y := 0.0
var bed := Vector3.INF  # evdeki hayvan yatağı

var model: Node3D
var _parts := {}
var _kind := ""
var _speed := 0.0
var _phase := 0.0
var _time := 0.0
var _sit := 0.0
var _target := Vector3.ZERO
var _wait := 0.0
var _name_label: Label3D
var _bubble: Label3D
var _hop := 0.0
var _hungry := false
var _check := 0.0


func _ready() -> void:
	_kind = str(info.get("tur", "kedi"))
	model = make_model(_kind, Color(str(info.get("renk", "#f29e4c"))), _parts)
	add_child(model)
	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 40
	_name_label.pixel_size = 0.004
	_name_label.outline_size = 10
	_name_label.outline_modulate = Color("1f2a44")
	_name_label.text = str(info.get("ad", ""))
	_name_label.position.y = 0.95
	add_child(_name_label)
	_bubble = Label3D.new()
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 44
	_bubble.pixel_size = 0.004
	_bubble.outline_size = 12
	_bubble.modulate = Color("1f2a44")
	_bubble.outline_modulate = Color("ffffff")
	_bubble.text = "Acıktım!"
	_bubble.position.y = 1.4
	_bubble.visible = false
	add_child(_bubble)
	_time = randf() * 5.0
	_update_hunger()


func set_name_text(t: String) -> void:
	_name_label.text = t


func _process(delta: float) -> void:
	_time += delta
	_check -= delta
	if _check <= 0.0:
		_check = 2.0
		_update_hunger()
	var to := Vector3.ZERO
	var want_speed := 0.0
	if home_rect.has_area():
		_wander(delta)
		to = _target - global_position
		to.y = 0.0
		if to.length() > 0.2 and _wait <= 0.0:
			want_speed = 1.4
	elif follow != null:
		# oyuncunun arkasında, sırasına göre biraz yanda dur
		var yaw: float = follow.avatar.rotation.y
		var facing := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(facing.z, 0, -facing.x)
		var spot: Vector3 = follow.global_position - facing * 1.5 + side * (float(index) - 1.0) * 0.9
		to = spot - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 25.0:
			global_position = spot  # oyuncu ışınlandı (eve girdi, haritadan gitti)
			to = Vector3.ZERO
			dist = 0.0
		if dist > 0.4:
			want_speed = clampf(dist * 2.2, 1.0, 9.5) * (0.75 if _hungry else 1.0)
		global_position.y = lerpf(global_position.y, follow.global_position.y, minf(1.0, delta * 8.0))
	_speed = lerpf(_speed, want_speed, minf(1.0, delta * 6.0))
	if _speed > 0.05 and to.length() > 0.05:
		var step := minf(_speed * delta, to.length())
		global_position += to.normalized() * step
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 8.0))
	elif follow != null and not home_rect.has_area():
		# durunca oyuncuya doğru döner
		var f := follow.global_position - global_position
		if f.length() > 0.3:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(f.x, f.z), minf(1.0, delta * 3.0))
	_animate(delta)


func _wander(delta: float) -> void:
	global_position.y = home_y
	if _wait > 0.0:
		_wait -= delta
		return
	var to := _target - global_position
	to.y = 0.0
	if to.length() < 0.3 or not home_rect.grow(0.5).has_point(Vector2(global_position.x, global_position.z)):
		if not home_rect.has_point(Vector2(global_position.x, global_position.z)):
			global_position = Vector3(home_rect.get_center().x, home_y, home_rect.get_center().y)
		_wait = randf_range(2.0, 6.0)
		if bed != Vector3.INF and randf() < 0.4:
			_target = bed
			_wait = 0.5
		else:
			_target = Vector3(randf_range(home_rect.position.x, home_rect.end.x), home_y, randf_range(home_rect.position.y, home_rect.end.y))


func _update_hunger() -> void:
	_hungry = Pets.is_hungry(info, Pets.now_unix())
	if _bubble != null:
		_bubble.visible = _hungry


## Sevilince zıplar ve kalpler çıkar.
func cheer() -> void:
	_hop = 1.0
	for i in 3:
		var heart := make_heart(Color("ff5f8f"))
		add_child(heart)
		heart.position = Vector3(randf_range(-0.25, 0.25), 0.7, randf_range(-0.25, 0.25))
		heart.scale = Vector3.ONE * 0.6
		var tw := create_tween()
		tw.tween_interval(i * 0.15)
		tw.tween_property(heart, "position:y", 1.6, 1.0)
		tw.parallel().tween_property(heart, "scale", Vector3.ONE * 1.1, 1.0)
		tw.tween_callback(heart.queue_free)
	_update_hunger()


## Hayvanın yürüme, oturma, kuyruk sallama ve zıplama hareketi.
func _animate(delta: float) -> void:
	var moving := clampf(_speed / 3.0, 0.0, 1.0)
	_phase += delta * (4.0 + _speed * 3.0)
	_sit = lerpf(_sit, 0.0 if _speed > 0.3 else 1.0, minf(1.0, delta * 4.0))
	_hop = maxf(0.0, _hop - delta * 1.6)
	var body: Node3D = _parts["govde"]
	var legs: Array = _parts["bacaklar"]
	var s := sin(_phase)
	var hop_y := sin((1.0 - _hop) * PI) * 0.35 if _hop > 0.0 else 0.0
	if _kind == "tavsan":
		# tavşan seker: bütün gövde zıplar
		model.position.y = absf(s) * 0.18 * moving + hop_y
		for i in legs.size():
			legs[i].rotation.x = (-0.6 if i >= 2 else 0.4) * absf(s) * moving
	else:
		model.position.y = absf(s) * 0.03 * moving + hop_y
		for i in legs.size():
			var dir_sign := 1.0 if i == 0 or i == 3 else -1.0
			legs[i].rotation.x = s * 0.7 * moving * dir_sign
	# oturunca arka kısım alçalır
	body.rotation.x = -0.32 * _sit * (1.0 - moving)
	if legs.size() >= 4:
		for i in [2, 3]:
			legs[i].rotation.x += 0.9 * _sit * (1.0 - moving)
	var tail: Node3D = _parts.get("kuyruk")
	if tail != null:
		var wag := 3.0 if _kind == "kopek" else 1.2
		tail.rotation.y = sin(_time * wag * (2.0 if _hop > 0.0 else 1.0)) * (0.6 if _kind == "kopek" else 0.35)
	var head: Node3D = _parts["kafa"]
	head.rotation.y = sin(_time * 0.5) * 0.25 * (1.0 - moving)
	head.rotation.z = sin(_time * 0.8) * 0.08 * (1.0 - moving)


# ---------- model ----------

## Hayvan modelini kurar. parts sözlüğüne hareket eden parçaları yazar.
## Hayvan +Z yönüne bakar; ayaklar y = 0'da.
static func make_model(kind: String, color: Color, parts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Hayvan_" + kind
	var fur := _fur(color)
	var light := _fur(color.lerp(Color("fff8ee"), 0.55))
	var dark := MapBuilder.mat(Color("1d1a22"), 0.25)
	var pink := _fur(Color("ff9eb5"))
	var body := Node3D.new()
	body.name = "Govde"
	root.add_child(body)
	parts["govde"] = body
	var legs := []
	match kind:
		"kedi":
			body.position.y = 0.3
			var torso := _add(body, MapBuilder.sphere(0.2, 16, 10), fur, Vector3(0, 0, 0))
			torso.scale = Vector3(0.85, 0.8, 1.45)
			var belly := _add(body, MapBuilder.sphere(0.15, 12, 8), light, Vector3(0, -0.06, 0.06))
			belly.scale = Vector3(0.8, 0.7, 1.4)
			var head := _head(body, Vector3(0, 0.17, 0.27), 0.16, fur)
			parts["kafa"] = head
			var muzzle := _add(head, MapBuilder.sphere(0.07, 10, 6), light, Vector3(0, -0.04, 0.12))
			muzzle.scale = Vector3(1.3, 0.8, 0.8)
			_add(head, MapBuilder.sphere(0.022, 8, 6), pink, Vector3(0, -0.005, 0.175))
			_eyes(head, 0.06, 0.03, 0.13, 0.034, Color("8fd14f"))
			for side in [-1.0, 1.0]:
				var ear := _add(head, MapBuilder.cyl(0.0, 0.075, 0.13, 4), fur, Vector3(side * 0.09, 0.14, -0.01))
				ear.rotation = Vector3(0, PI / 4.0, side * -0.25)
				var inner := _add(head, MapBuilder.cyl(0.0, 0.045, 0.09, 4), pink, Vector3(side * 0.09, 0.135, 0.015))
				inner.rotation = Vector3(0, PI / 4.0, side * -0.25)
				for k in 2:
					var w := _add(head, MapBuilder.box(Vector3(0.14, 0.006, 0.006)), _fur(Color("ffffff")), Vector3(side * 0.1, -0.03 - k * 0.02, 0.13))
					w.rotation.z = side * (0.15 - k * 0.3)
			var tail := Node3D.new()
			tail.position = Vector3(0, 0.05, -0.27)
			body.add_child(tail)
			parts["kuyruk"] = tail
			for k in 5:
				var seg := _add(tail, MapBuilder.sphere(0.045 - k * 0.003, 8, 6), fur, Vector3(0, 0.07 * k + 0.02, -0.05 * k - 0.02 + 0.012 * k * k))
				seg.scale = Vector3(1, 1.3, 1)
			legs = _legs(root, 0.3, 0.05, Vector2(0.09, 0.17), fur, light)
		"kopek":
			body.position.y = 0.36
			var torso := _add(body, MapBuilder.sphere(0.24, 16, 10), fur, Vector3(0, 0, 0))
			torso.scale = Vector3(0.9, 0.85, 1.45)
			var chest := _add(body, MapBuilder.sphere(0.17, 12, 8), light, Vector3(0, -0.02, 0.2))
			chest.scale = Vector3(0.9, 1.0, 0.8)
			var head := _head(body, Vector3(0, 0.22, 0.33), 0.18, fur)
			parts["kafa"] = head
			var snout := _add(head, MapBuilder.sphere(0.09, 12, 8), light, Vector3(0, -0.05, 0.15))
			snout.scale = Vector3(1.0, 0.8, 1.3)
			_add(head, MapBuilder.sphere(0.035, 8, 6), dark, Vector3(0, -0.02, 0.27))
			var tongue := _add(head, MapBuilder.sphere(0.03, 8, 6), pink, Vector3(0, -0.11, 0.2))
			tongue.scale = Vector3(1.0, 0.4, 1.4)
			_eyes(head, 0.07, 0.04, 0.14, 0.036, Color("5a3825"))
			for side in [-1.0, 1.0]:
				var ear := _add(head, MapBuilder.sphere(0.08, 10, 6), _fur(color.darkened(0.25)), Vector3(side * 0.16, 0.02, -0.02))
				ear.scale = Vector3(0.45, 1.3, 0.8)
				ear.rotation.z = side * 0.3
			var collar := _add(body, MapBuilder.cyl(0.13, 0.13, 0.05, 16), MapBuilder.mat(Color("e35d5b")), Vector3(0, 0.15, 0.28))
			collar.rotation.x = 0.9
			_add(body, MapBuilder.sphere(0.03, 8, 6), MapBuilder.mat(Color("ffcf33"), 0.3), Vector3(0, 0.08, 0.36))
			var tail := Node3D.new()
			tail.position = Vector3(0, 0.1, -0.32)
			body.add_child(tail)
			parts["kuyruk"] = tail
			var t := _add(tail, MapBuilder.cyl(0.02, 0.045, 0.26, 8), fur, Vector3(0, 0.1, -0.05))
			t.rotation.x = -0.6
			legs = _legs(root, 0.36, 0.06, Vector2(0.11, 0.2), fur, light)
		_:
			body.position.y = 0.24
			var torso := _add(body, MapBuilder.sphere(0.22, 16, 10), fur, Vector3(0, 0, -0.02))
			torso.scale = Vector3(0.95, 0.9, 1.15)
			var head := _head(body, Vector3(0, 0.2, 0.2), 0.14, fur)
			parts["kafa"] = head
			var cheeks := _add(head, MapBuilder.sphere(0.07, 10, 6), light, Vector3(0, -0.05, 0.09))
			cheeks.scale = Vector3(1.4, 0.8, 0.8)
			_add(head, MapBuilder.sphere(0.022, 8, 6), pink, Vector3(0, -0.02, 0.14))
			_eyes(head, 0.06, 0.03, 0.1, 0.03, Color("2b1d24"))
			for side in [-1.0, 1.0]:
				var ear := _add(head, MapBuilder.sphere(0.06, 10, 6), fur, Vector3(side * 0.05, 0.2, -0.02))
				ear.scale = Vector3(0.6, 2.6, 0.35)
				ear.rotation.z = side * -0.2
				var inner := _add(head, MapBuilder.sphere(0.04, 8, 6), pink, Vector3(side * 0.05, 0.2, 0.0))
				inner.scale = Vector3(0.5, 2.6, 0.2)
				inner.rotation.z = side * -0.2
			var tail := Node3D.new()
			tail.position = Vector3(0, 0.02, -0.26)
			body.add_child(tail)
			parts["kuyruk"] = tail
			_add(tail, MapBuilder.sphere(0.07, 10, 6), _fur(Color("fff8ee")), Vector3.ZERO)
			legs = _legs(root, 0.2, 0.05, Vector2(0.09, 0.12), fur, light)
			# arka bacaklar iri
			for i in [2, 3]:
				legs[i].get_child(0).scale = Vector3(1.4, 1.0, 1.8)
	parts["bacaklar"] = legs
	return root


## Ekranda uçuşan küçük kalp.
static func make_heart(color: Color) -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.5
	for side in [-1.0, 1.0]:
		_add(n, MapBuilder.sphere(0.06, 10, 6), m, Vector3(side * 0.045, 0.03, 0))
	var tip := _add(n, MapBuilder.cyl(0.0, 0.085, 0.12, 4), m, Vector3(0, -0.04, 0))
	tip.rotation = Vector3(PI, PI / 4.0, 0)
	tip.scale = Vector3(1.0, 1.0, 0.55)
	return n


static func _head(body: Node3D, pos: Vector3, r: float, fur: Material) -> Node3D:
	var head := Node3D.new()
	head.name = "Kafa"
	head.position = pos
	body.add_child(head)
	var skull := _add(head, MapBuilder.sphere(r, 16, 10), fur, Vector3.ZERO)
	skull.scale = Vector3(1.05, 0.95, 0.95)
	return head


static func _eyes(head: Node3D, x: float, y: float, z: float, r: float, iris: Color) -> void:
	var white := MapBuilder.mat(Color("ffffff"), 0.2)
	var dark := MapBuilder.mat(Color("16131a"), 0.1)
	for side in [-1.0, 1.0]:
		var e := _add(head, MapBuilder.sphere(r, 12, 8), white, Vector3(side * x, y, z))
		e.scale = Vector3(1.0, 1.1, 0.6)
		_add(head, MapBuilder.sphere(r * 0.72, 10, 6), MapBuilder.mat(iris, 0.2), Vector3(side * x, y, z + r * 0.35))
		_add(head, MapBuilder.sphere(r * 0.42, 8, 6), dark, Vector3(side * x, y, z + r * 0.55))
		_add(head, MapBuilder.sphere(r * 0.18, 6, 4), white, Vector3(side * x + r * 0.25, y + r * 0.3, z + r * 0.7))


## Dört bacak: [ön sol, ön sağ, arka sol, arka sağ]; her biri omuzdan dönen bir düğüm.
static func _legs(root: Node3D, hip_y: float, r: float, spread: Vector2, fur: Material, paw: Material) -> Array:
	var out := []
	for p in [Vector2(-spread.x, spread.y), Vector2(spread.x, spread.y), Vector2(-spread.x, -spread.y), Vector2(spread.x, -spread.y)]:
		var pivot := Node3D.new()
		pivot.position = Vector3(p.x, hip_y, p.y)
		root.add_child(pivot)
		var leg := _add(pivot, MapBuilder.cyl(r, r * 0.9, hip_y, 8), fur, Vector3(0, -hip_y / 2.0, 0))
		leg.name = "Bacak"
		var foot := _add(pivot, MapBuilder.sphere(r * 1.15, 8, 6), paw, Vector3(0, -hip_y + r * 0.6, r * 0.3))
		foot.scale = Vector3(1.0, 0.7, 1.3)
		out.append(pivot)
	return out


static func _fur(c: Color) -> StandardMaterial3D:
	var m := MapBuilder.mat(c, 0.95)
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.6
	return m


static func _add(parent: Node3D, m: Mesh, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

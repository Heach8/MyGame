extends Node3D
## Mini oyun: Balon Patlat. Standın arkasından balonlar yükselir, dokunan patlatır.
## 45 saniye sürer. Her balon 1, altın balon 3 puan; puan kadar altın kazanılır.

signal finished(popped: int, earned: int)  # oyun bitince (ödül main.gd'de verilir)
signal exited

const MapBuilder = preload("res://scripts/map_builder.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const DURATION := 45.0
const MAX_EARN := 80  # bir oyunda en fazla altın
const COLORS := ["ff5c5c", "5bb3ff", "6ad08a", "b48cff", "ff8c42", "ff7aa8", "3fa7d6"]

var playing := false
var score := 0
var popped := 0

var _cam: Camera3D
var _prev_cam: Camera3D
var _balloons := []  # {node, speed, phase, gold}
var _spawn_t := 0.0
var _time_left := 0.0
var _rng := RandomNumberGenerator.new()
var _ui: Control
var _score_label: Label
var _time_label: Label
var _end: PanelContainer
var _end_label: Label
var _sphere: SphereMesh
var _roof: Node3D  # tente, direkler, tabela: oyun sırasında görüşü kapatmasın diye gizlenir
var _top: HBoxContainer


func _ready() -> void:
	name = "BalonOyunu"
	_rng.randomize()
	_sphere = MapBuilder.sphere(0.42, 18, 12)
	_build_stand()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.position = Vector3(0, 1.9, 3.2)
	_cam.look_at(global_position + Vector3(0, 2.7, -5.0) if is_inside_tree() else Vector3(0, 2.7, -5.0), Vector3.UP)


## Oyuncunun "Balon oyunu" düğmesinin çıkacağı yer (dünya konumu).
func front() -> Vector3:
	return global_position + global_transform.basis.z * 2.0


func build_ui(parent: Node) -> void:
	_ui = Control.new()
	_ui.name = "BalonEkrani"
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_ui)
	_ui.hide()
	var top := HBoxContainer.new()
	_top = top
	top.add_theme_constant_override("separation", 12)
	_ui.add_child(top)
	var score_chip := PanelContainer.new()
	score_chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.PAPER))
	_score_label = UiKit.label("Puan: 0", 30)
	score_chip.add_child(_score_label)
	top.add_child(score_chip)
	var time_chip := PanelContainer.new()
	time_chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SUN))
	_time_label = UiKit.label("45", 30)
	time_chip.add_child(_time_label)
	top.add_child(time_chip)
	var quit := UiKit.button("Çık", UiKit.SOFT, 24)
	quit.custom_minimum_size.x = 110
	quit.pressed.connect(stop)
	top.add_child(quit)
	var hint := UiKit.label("Balonlara dokun! Altın balon 3 puan", 22, Color.WHITE)
	hint.add_theme_color_override("font_outline_color", UiKit.INK)
	hint.add_theme_constant_override("outline_size", 6)
	hint.position = Vector2(24, 86)
	_ui.add_child(hint)

	var center := CenterContainer.new()
	center.name = "Orta"
	_ui.add_child(center)
	_end = PanelContainer.new()
	_end.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PAPER, 26, 26))
	_end.custom_minimum_size = Vector2(520, 0)
	center.add_child(_end)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_end.add_child(box)
	var title := UiKit.label("Süre bitti!", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_end_label = UiKit.label("", 26)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_end_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var again := UiKit.button("Tekrar oyna", UiKit.GREEN, 26, 64)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.pressed.connect(start)
	row.add_child(again)
	var out := UiKit.button("Çık", UiKit.SOFT, 26, 64)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.pressed.connect(stop)
	row.add_child(out)
	_end.hide()


func start() -> void:
	_clear_balloons()
	if not playing:
		_prev_cam = get_viewport().get_camera_3d()
	playing = true
	score = 0
	popped = 0
	_time_left = DURATION
	_spawn_t = 0.0
	_cam.make_current()
	_roof.hide()
	_ui.show()
	_fit_ui()
	_end.hide()
	_update_labels()


func stop() -> void:
	playing = false
	_time_left = 0.0
	_clear_balloons()
	_ui.hide()
	_roof.show()
	if _prev_cam != null:
		_prev_cam.make_current()
	exited.emit()


func _process(delta: float) -> void:
	if not playing:
		return
	_fit_ui()
	if _time_left > 0.0:
		_time_left -= delta
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			# oyun ilerledikçe balonlar sıklaşır
			_spawn_t = lerpf(0.75, 0.35, 1.0 - _time_left / DURATION)
			_spawn()
		if _time_left <= 0.0:
			_finish()
	for b in _balloons.duplicate():
		var n: Node3D = b["node"]
		n.position.y += b["speed"] * delta
		n.position.x += sin(Time.get_ticks_msec() / 600.0 + b["phase"]) * 0.25 * delta
		if n.position.y > 7.5:
			_balloons.erase(b)
			n.queue_free()
	_update_labels()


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
	_balloons.append({"node": n, "speed": _rng.randf_range(1.1, 2.0) * (1.25 if gold else 1.0), "phase": _rng.randf() * TAU, "gold": gold})


func _unhandled_input(event: InputEvent) -> void:
	if not playing or _time_left <= 0.0:
		return
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed:
		if try_pop(touch.position):
			get_viewport().set_input_as_handled()


## Ekrandaki noktadaki balonu patlatır (en öndeki). Patladıysa true.
func try_pop(screen: Vector2) -> bool:
	var best = null
	var best_depth := INF
	for b in _balloons:
		var n: Node3D = b["node"]
		var p := n.global_position
		if _cam.is_position_behind(p):
			continue
		var sp := _cam.unproject_position(p)
		var edge := _cam.unproject_position(p + _cam.global_transform.basis.x * 0.5)
		var r := maxf(sp.distance_to(edge) * 1.25, 28.0)
		var depth := _cam.global_position.distance_to(p)
		if screen.distance_to(sp) <= r and depth < best_depth:
			best = b
			best_depth = depth
	if best == null:
		return false
	_pop(best)
	return true


func _pop(b: Dictionary) -> void:
	_balloons.erase(b)
	var n: Node3D = b["node"]
	var at := n.position
	var color: Color = (n.get_child(0) as MeshInstance3D).material_override.albedo_color
	n.queue_free()
	popped += 1
	score += 3 if b["gold"] else 1
	# parçalar dağılır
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
	var l := Label3D.new()
	l.text = "+3" if b["gold"] else "+1"
	l.font_size = 80
	l.outline_size = 12
	l.modulate = Color("ffcf33") if b["gold"] else Color.WHITE
	l.outline_modulate = Color("1f2a44")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	l.position = at
	add_child(l)
	var tw2 := create_tween()
	tw2.tween_property(l, "position:y", at.y + 1.0, 0.6)
	tw2.tween_callback(l.queue_free)
	_update_labels()


func _finish() -> void:
	_time_left = 0.0
	var earned := mini(score, MAX_EARN)
	_end_label.text = "%d balon patlattın\n%d altın kazandın!" % [popped, earned]
	_end.show()
	finished.emit(popped, earned)


func _update_labels() -> void:
	_score_label.text = "Puan: %d" % score
	_time_label.text = "%d sn" % ceili(maxf(_time_left, 0.0))


func _clear_balloons() -> void:
	for b in _balloons:
		b["node"].queue_free()
	_balloons.clear()


func _fit_ui() -> void:
	var s := get_viewport().get_visible_rect().size
	_ui.position = Vector2.ZERO
	_ui.size = s
	_top.size = Vector2.ZERO
	_top.position = Vector2(s.x - _top.size.x - 20.0, 18.0)
	var c: Control = _ui.get_node("Orta")
	c.position = Vector2.ZERO
	c.size = s


# ---------- stand ----------

func _build_stand() -> void:
	var wood := MapBuilder.mat(Color("c98b52"))
	var red := MapBuilder.mat(Color("e35d5b"))
	var white := MapBuilder.mat(Color("ffffff"))
	_add(MapBuilder.box(Vector3(3.4, 1.1, 1.0)), MapBuilder.mat(Color("fff1d6")), Vector3(0, 0.55, 0))
	_add(MapBuilder.box(Vector3(3.5, 0.1, 1.1)), wood, Vector3(0, 1.15, 0))
	for i in 6:
		_add(MapBuilder.box(Vector3(0.56, 1.0, 0.04)), red if i % 2 == 0 else white, Vector3(-1.4 + i * 0.56, 0.55, 0.52))
	_roof = Node3D.new()
	add_child(_roof)
	for x in [-1.6, 1.6]:
		_add(MapBuilder.box(Vector3(0.1, 2.6, 0.1)), wood, Vector3(x, 1.3, -0.4), _roof)
	for i in 7:
		var stripe := _add(MapBuilder.box(Vector3(0.5, 0.06, 1.6)), red if i % 2 == 0 else white, Vector3(-1.5 + i * 0.5, 2.7, 0.1), _roof)
		stripe.rotation.x = 0.25
	var sign_label := Label3D.new()
	sign_label.text = "Balon Patlat!"
	sign_label.font_size = 96
	sign_label.outline_size = 14
	sign_label.outline_modulate = Color("1f2a44")
	sign_label.modulate = Color("ffcf33")
	sign_label.pixel_size = 0.005
	sign_label.position = Vector3(0, 3.3, 0.2)
	_roof.add_child(sign_label)
	# süs balonları
	for i in 4:
		var x := -1.6 if i < 2 else 1.6
		var bal := _add(MapBuilder.sphere(0.3, 14, 10), MapBuilder.mat(Color(COLORS[i * 2 % COLORS.size()]), 0.3), Vector3(x + (i % 2 - 0.5) * 0.5, 3.3 + (i % 2) * 0.35, -0.4), _roof)
		bal.scale = Vector3(1, 1.18, 1)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.6, 2.6, 1.4)
	shape.shape = bs
	shape.position = Vector3(0, 1.3, -0.1)
	body.add_child(shape)
	add_child(body)


func _add(m: Mesh, material: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi

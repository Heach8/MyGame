extends Node3D
## Lunapark oyunlarının ortak kısmı: stand, oyun kamerası, süre, puan, ekran ve "dokun-vur".
## Her oyun (balon, köstebek, ördek) bu betiği genişletir; standını, hedeflerini ve hareketlerini kendisi kurar.
## Hedef: {"node": Node3D, "gold": bool, "bad": bool, "r": dokunma yarıçapı (metre), "aim": hedefin ortası (yerel)}.
## Normal hedef 1, altın hedef 3 puan; puan kadar altın kazanılır (en çok max_earn).
## "Yasak" hedef (bad) vurulursa 3 puan gider. Boşa dokunmak "Iska!" der ve kısa bir süre
## yeni atış yapılamaz: ekrana rastgele hızlı dokunarak puan toplanamaz.

signal finished(hits: int, earned: int)  # oyun bitince (ödül main.gd'de verilir)
signal exited

const MapBuilder = preload("res://scripts/map_builder.gd")
const Visuals = preload("res://scripts/visuals.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const COLORS := ["ff5c5c", "5bb3ff", "6ad08a", "b48cff", "ff8c42", "ff7aa8", "3fa7d6"]
const BAD_POINTS := 3
const MISS_COOLDOWN := 0.45

## Oyunun kimliği ("balon", "kostebek", "ordek"): görev olayları ve düğmeler için.
var game_id := ""
var title := ""
var hint := ""
var end_text := "%d hedef vurdun"
var duration := 45.0
var max_earn := 80
var cam_pos := Vector3(0, 1.9, 3.2)
var cam_target := Vector3(0, 2.7, -5.0)

var playing := false
var score := 0
var hits := 0

var _cam: Camera3D
var _prev_cam: Camera3D
var _targets := []
var _spawn_t := 0.0
var _time_left := 0.0
var _rng := RandomNumberGenerator.new()
var _ui: Control
var _score_label: Label
var _time_label: Label
var _end: PanelContainer
var _end_label: Label
var _roof: Node3D  # oyun sırasında görüşü kapatmasın diye gizlenen kısımlar
var _top: HBoxContainer
var _miss_label: Label
var _cooldown := 0.0


func _ready() -> void:
	_rng.randomize()
	_roof = Node3D.new()
	_roof.name = "Tente"
	add_child(_roof)
	_build_stand()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.position = cam_pos
	_cam.look_at(to_global(cam_target), Vector3.UP)


## Oyuncunun oyun düğmesinin çıkacağı yer (dünya konumu): standın önü.
func front() -> Vector3:
	return global_position + global_transform.basis.z * 2.2


func build_ui(parent: Node) -> void:
	_ui = Control.new()
	_ui.name = "OyunEkrani_" + game_id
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
	var hint_label := UiKit.label(title + "  " + hint, 22, Color.WHITE)
	hint_label.add_theme_color_override("font_outline_color", UiKit.INK)
	hint_label.add_theme_constant_override("outline_size", 6)
	hint_label.position = Vector2(24, 86)
	_ui.add_child(hint_label)

	_miss_label = UiKit.label("Iska!", 40, Color("ffd23f"))
	_miss_label.add_theme_color_override("font_outline_color", UiKit.INK)
	_miss_label.add_theme_constant_override("outline_size", 10)
	_miss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miss_label.hide()
	_ui.add_child(_miss_label)

	# Ekranı kaplayan bu kutu dokunuşu almamalı: yoksa üstteki "Çık" düğmesine dokunuş ulaşmaz.
	var center := CenterContainer.new()
	center.name = "Orta"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(center)
	_end = PanelContainer.new()
	_end.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PAPER, 26, 26))
	_end.custom_minimum_size = Vector2(520, 0)
	center.add_child(_end)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_end.add_child(box)
	var t := UiKit.label("Süre bitti!", 36)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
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
	_clear_targets()
	if not playing:
		_prev_cam = get_viewport().get_camera_3d()
	playing = true
	score = 0
	hits = 0
	_time_left = duration
	_spawn_t = 0.0
	_cooldown = 0.0
	_miss_label.hide()
	_cam.make_current()
	_roof.hide()
	_ui.show()
	_fit_ui()
	_end.hide()
	_update_labels()
	_on_start()


func stop() -> void:
	playing = false
	_time_left = 0.0
	_clear_targets()
	_ui.hide()
	_roof.show()
	if _prev_cam != null:
		_prev_cam.make_current()
	exited.emit()


func _process(delta: float) -> void:
	_idle(delta)
	if not playing:
		return
	_fit_ui()
	if _cooldown > 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_miss_label.hide()
	if _time_left > 0.0:
		_time_left -= delta
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			# oyun ilerledikçe hedefler sıklaşır
			_spawn_t = _spawn_interval(1.0 - _time_left / duration)
			_spawn()
		if _time_left <= 0.0:
			_finish()
	_update_targets(delta)
	_update_labels()


func _unhandled_input(event: InputEvent) -> void:
	if not playing or _time_left <= 0.0:
		return
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed:
		tap(touch.position)
		get_viewport().set_input_as_handled()


## Oyuncunun dokunuşu: hedefe denk gelirse vurur, gelmezse "Iska!" ve kısa bekleme.
## Bekleme sırasında dokunuş sayılmaz. Vurduysa true.
func tap(screen: Vector2) -> bool:
	if _cooldown > 0.0:
		return false
	if try_hit(screen):
		return true
	_cooldown = MISS_COOLDOWN
	_miss_label.text = "Iska!"
	_miss_label.position = screen + Vector2(-40, -70)
	_miss_label.show()
	return false


## Ekrandaki noktadaki hedefi vurur (en öndeki). Vurduysa true.
func try_hit(screen: Vector2) -> bool:
	var best = null
	var best_depth := INF
	for t in _targets:
		if not _hittable(t):
			continue
		var n: Node3D = t["node"]
		var p: Vector3 = n.to_global(t.get("aim", Vector3.ZERO))
		if _cam.is_position_behind(p):
			continue
		var sp := _cam.unproject_position(p)
		var edge := _cam.unproject_position(p + _cam.global_transform.basis.x * float(t.get("r", 0.5)))
		var r := maxf(sp.distance_to(edge) * 1.25, 28.0)
		var depth := _cam.global_position.distance_to(p)
		if screen.distance_to(sp) <= r and depth < best_depth:
			best = t
			best_depth = depth
	if best == null:
		return false
	_targets.erase(best)
	var n: Node3D = best["node"]
	if best.get("bad", false):
		score = maxi(0, score - BAD_POINTS)
		_popup(n.position + best.get("aim", Vector3.ZERO), false, "-%d" % BAD_POINTS, Color("ff5c5c"))
		_on_bad_hit(best)
		_update_labels()
		return true
	hits += 1
	score += 3 if best["gold"] else 1
	_popup(n.position + best.get("aim", Vector3.ZERO), best["gold"])
	_on_hit(best)
	_update_labels()
	return true


func _finish() -> void:
	_time_left = 0.0
	var earned := mini(score, max_earn)
	_end_label.text = (end_text % hits) + "\n%d altın kazandın!" % earned
	_end.show()
	finished.emit(hits, earned)


func _popup(at: Vector3, gold: bool, text := "", color := Color.WHITE) -> void:
	var l := Label3D.new()
	l.text = text if text != "" else ("+3" if gold else "+1")
	l.font_size = 80
	l.outline_size = 12
	l.modulate = Color("ffcf33") if gold else color
	l.outline_modulate = Color("1f2a44")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	l.position = at
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y + 1.0, 0.6)
	tw.tween_callback(l.queue_free)


func _update_labels() -> void:
	if _score_label == null:
		return
	_score_label.text = "Puan: %d" % score
	_time_label.text = "%d sn" % ceili(maxf(_time_left, 0.0))


func _clear_targets() -> void:
	for t in _targets:
		t["node"].queue_free()
	_targets.clear()


func _fit_ui() -> void:
	var s := get_viewport().get_visible_rect().size
	_ui.position = Vector2.ZERO
	_ui.size = s
	_top.size = Vector2.ZERO
	_top.position = Vector2(s.x - _top.size.x - 20.0, 18.0)
	var c: Control = _ui.get_node("Orta")
	c.position = Vector2.ZERO
	c.size = s


## Oyunun adı yazan tabela (tentenin üstünde).
func _sign(text: String, color: Color, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.outline_size = 14
	l.outline_modulate = Color("1f2a44")
	l.modulate = color
	l.pixel_size = 0.005
	l.position = pos
	_roof.add_child(l)
	return l


## Çizgili tente ve iki direk (bütün standlarda aynı biçim).
func _awning(width: float, c1: Color, c2: Color) -> void:
	var wood := Visuals.wood(Color("c98b52"))
	for x in [-width / 2.0, width / 2.0]:
		_add(MapBuilder.box(Vector3(0.1, 2.6, 0.1)), wood, Vector3(x, 1.3, -0.4), _roof)
	var n := int(width / 0.5) + 1
	for i in n:
		var stripe := _add(MapBuilder.box(Vector3(0.5, 0.06, 1.6)), Visuals.painted(c1 if i % 2 == 0 else c2), Vector3(-width / 2.0 + 0.1 + i * 0.5, 2.7, 0.1), _roof)
		stripe.rotation.x = 0.25


func _collider(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position = pos
	body.add_child(shape)
	add_child(body)


func _add(m: Mesh, material: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi


# ---------- oyunların kendi kısımları ----------

func _build_stand() -> void:
	pass


func _spawn() -> void:
	pass


func _spawn_interval(_progress: float) -> float:
	return 0.6


func _update_targets(_delta: float) -> void:
	pass


## Oyun yokken de çalışan küçük hareketler (süs).
func _idle(_delta: float) -> void:
	pass


func _hittable(_t: Dictionary) -> bool:
	return true


func _on_start() -> void:
	pass


## Vurulan hedef listeden çıkarıldıktan sonra çağrılır; düğümü kaldırmak oyunun işidir.
func _on_hit(t: Dictionary) -> void:
	t["node"].queue_free()


## Yasak hedef vurulunca (puan zaten düşüldü): sallanıp kaybolur.
func _on_bad_hit(t: Dictionary) -> void:
	var n: Node3D = t["node"]
	var tw := create_tween()
	tw.tween_property(n, "rotation:z", 0.4, 0.06)
	tw.tween_property(n, "rotation:z", -0.4, 0.08)
	tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.18)
	tw.tween_callback(n.queue_free)


## Oyunun ne kadar ilerlediği (0 başta, 1 sonda): hız ve sıklık buna göre artar.
func progress() -> float:
	return clampf(1.0 - _time_left / duration, 0.0, 1.0)

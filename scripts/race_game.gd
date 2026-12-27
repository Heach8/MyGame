extends Node3D
## Lunapark: Çarpışan Arabalar alanı ve Araba Yarışı oyunu (Beren'in fikri).
## Alan: çitle çevrili oval bir pist; oyun yokken arabalar kendi kendine tur atıp birbirine tosluyor.
## Oyun: oyuncu 3 arabaya karşı 3 tur yarışır. Araba kendisi gider, oyuncu sola/sağa döner.
## Arabalar birbirine çarpınca seker (çarpışan araba), duvara sürtünce yavaşlar.
## Pistteki altınlar toplanır. Ödül: sıraya göre altın + toplanan altın (en çok MAX_EARN).
## Lunapark oyunlarıyla aynı arayüz: game_id, title, front(), build_ui(), start(), stop(),
## finished(hits, earned) ve exited sinyalleri. hits = birinci olunduysa 1, yoksa 0.
## Pist yerel koordinatlarda: iki düzlük (z = ±R) ve iki yarım daire (merkezleri x = ±SX).

signal finished(hits: int, earned: int)
signal exited

const MapBuilder = preload("res://scripts/map_builder.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const SX := 4.2  # düzlüğün yarı boyu
const R := 3.6  # virajın orta çizgi yarıçapı
const HW := 1.65  # yolun yarı genişliği
const LAPS := 3
const CAR_R := 0.62  # araba çarpışma yarıçapı
const MAX_SPEED := 6.6
const ACCEL := 5.0
const TURN := 2.7  # en hızlı dönüş (radyan/sn)
const TIME_LIMIT := 90.0
const PRIZES := [30, 20, 14, 10]  # 1., 2., 3., 4. olana
const COIN_VALUE := 2
const MAX_EARN := 80
const CAR_COLORS := ["ff5c5c", "5bb3ff", "6ad08a", "ffcf33"]
const CAR_NAMES := ["Sen", "Mavi", "Yeşil", "Sarı"]
const AI_SPEED := [0.0, 0.88, 0.84, 0.8]  # en hızın oranı
const ENTRANCE := Vector3(4.6, 0, R + HW + 1.0)  # giriş kapısı (yerel)

var game_id := "araba"
var title := "Araba Yarışı!"
var hint := "Araba kendisi gider: ◀ ▶ ile dön, çarpış, altınları topla!"

var playing := false
var place := 0  # bitirince kaçıncı olundu
var collected := 0  # toplanan altın sayısı
var steer_input := 0.0  # -1 sol, 1 sağ (düğmeler ve klavye)

var cars := []  # {node, pos: Vector2, yaw, speed, push: Vector2, dist, done, wobble, ai, lane}
var _coins := []  # {node, s, lane}
var _cam: Camera3D
var _prev_cam: Camera3D
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _race_time := 0.0
var _countdown := 0.0
var _finished_order := []
var _left_down := false
var _right_down := false
var _ui: Control
var _top: HBoxContainer
var _lap_label: Label
var _place_label: Label
var _coin_label: Label
var _big_label: Label
var _pads: HBoxContainer
var _end: PanelContainer
var _end_title: Label
var _end_label: Label
var _bump_cool := 0.0
var _flags := []  # kapıdaki dalgalanan bayraklar
var _poles := []  # araba direklerinin ucundaki ışıklar


func _init() -> void:
	name = "CarpisanArabalar"


func _ready() -> void:
	_rng.randomize()
	_build_floor()
	_build_barrier()
	_build_entrance()
	_build_infield()
	for i in 4:
		var n := _make_car(Color(CAR_COLORS[i]), i)
		add_child(n)
		cars.append({"node": n, "ai": i != 0})
	_place_on_grid()
	_cam = Camera3D.new()
	_cam.name = "YarisKamerasi"
	_cam.fov = 62.0
	add_child(_cam)


## Pistin uzunluğu (orta çizgi).
static func lap_length() -> float:
	return 4.0 * SX + TAU * R


## Orta çizgide s uzaklığındaki nokta ve gidiş yönü: [nokta, yön] (yerel x/z).
static func center_at(s: float) -> Array:
	var L := lap_length()
	s = fposmod(s, L)
	var a := 2.0 * SX
	var b := a + PI * R
	var c := b + 2.0 * SX
	if s < a:
		return [Vector2(-SX + s, R), Vector2(1, 0)]
	if s < b:
		var t := (s - a) / R
		return [Vector2(SX + R * sin(t), R * cos(t)), Vector2(cos(t), -sin(t))]
	if s < c:
		return [Vector2(SX - (s - b), -R), Vector2(-1, 0)]
	var t2 := (s - c) / R
	return [Vector2(-SX - R * sin(t2), -R * cos(t2)), Vector2(-cos(t2), sin(t2))]


## Bir noktanın pistteki yeri: [s, yanal uzaklık (dışa doğru artı), dış yön].
static func project(p: Vector2) -> Array:
	var a := 2.0 * SX
	var b := a + PI * R
	var c := b + 2.0 * SX
	if absf(p.x) <= SX:
		if p.y >= 0.0:
			return [p.x + SX, p.y - R, Vector2(0, 1)]
		return [b + (SX - p.x), -p.y - R, Vector2(0, -1)]
	if p.x > SX:
		var v := p - Vector2(SX, 0)
		var t := atan2(v.x, v.y)
		return [a + R * t, v.length() - R, v.normalized()]
	var w := p - Vector2(-SX, 0)
	var t2 := atan2(-w.x, -w.y)
	return [c + R * t2, w.length() - R, w.normalized()]


## Oyuncunun düğme göreceği yer (dünya konumu): giriş kapısının önü.
func front() -> Vector3:
	return to_global(ENTRANCE + Vector3(0, 0, 1.4))


## Altınların ve başka şeylerin çıkmayacağı yerler (yerel x/z, yarıçap).
func area_circles() -> Array:
	var out := []
	for x in [-SX, -SX / 2.0, 0.0, SX / 2.0, SX]:
		out.append([Vector3(x, 0, 0), R + HW + 1.3])
	out.append([ENTRANCE, 2.2])
	return out


# ---------- oyun ----------

func build_ui(parent: Node) -> void:
	_ui = Control.new()
	_ui.name = "OyunEkrani_" + game_id
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_ui)
	_ui.hide()
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 12)
	_ui.add_child(_top)
	_lap_label = _chip(UiKit.PAPER, "Tur 1/3")
	_place_label = _chip(UiKit.SUN, "1.")
	_coin_label = _chip(UiKit.PAPER, "Altın: 0")
	var quit := UiKit.button("Çık", UiKit.SOFT, 24)
	quit.custom_minimum_size.x = 110
	quit.pressed.connect(stop)
	_top.add_child(quit)
	var hint_label := UiKit.label(title + "  " + hint, 22, Color.WHITE)
	hint_label.add_theme_color_override("font_outline_color", UiKit.INK)
	hint_label.add_theme_constant_override("outline_size", 6)
	hint_label.position = Vector2(24, 86)
	_ui.add_child(hint_label)

	_big_label = UiKit.label("3", 120, Color("ffd23f"))
	_big_label.add_theme_color_override("font_outline_color", UiKit.INK)
	_big_label.add_theme_constant_override("outline_size", 22)
	_big_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_big_label)

	# sola / sağa dönüş düğmeleri: ekranın iki alt köşesinde, parmakla basılı tutulur
	_pads = HBoxContainer.new()
	_pads.name = "Direksiyon"
	_pads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_pads)
	for side in [-1, 1]:
		var b := UiKit.button("◀" if side < 0 else "▶", Color(1, 1, 1, 0.78), 64, 150)
		b.name = "Sol" if side < 0 else "Sag"
		b.custom_minimum_size.x = 190
		b.button_down.connect(_pad.bind(side, true))
		b.button_up.connect(_pad.bind(side, false))
		_pads.add_child(b)
		if side < 0:
			var gap := Control.new()
			gap.name = "Bosluk"
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_pads.add_child(gap)

	var center := CenterContainer.new()
	center.name = "Orta"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(center)
	_end = PanelContainer.new()
	_end.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PAPER, 26, 26))
	_end.custom_minimum_size = Vector2(540, 0)
	center.add_child(_end)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_end.add_child(box)
	_end_title = UiKit.label("", 40)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_end_title)
	_end_label = UiKit.label("", 26)
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_end_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var again := UiKit.button("Tekrar yarış", UiKit.GREEN, 26, 64)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again.pressed.connect(start)
	row.add_child(again)
	var out := UiKit.button("Çık", UiKit.SOFT, 26, 64)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.pressed.connect(stop)
	row.add_child(out)
	_end.hide()


func start() -> void:
	if not playing:
		_prev_cam = get_viewport().get_camera_3d()
	playing = true
	place = 0
	collected = 0
	_race_time = 0.0
	_countdown = 3.0
	_finished_order.clear()
	_left_down = false
	_right_down = false
	steer_input = 0.0
	_place_on_grid()
	_spawn_coins()
	_snap_camera()
	_cam.make_current()
	_ui.show()
	_end.hide()
	_big_label.show()
	_fit_ui()
	_update_labels()


func stop() -> void:
	if not playing:
		return
	playing = false
	_clear_coins()
	_ui.hide()
	if _prev_cam != null:
		_prev_cam.make_current()
	exited.emit()


## Yarışta mıyız (geri sayım bitti, oyuncu daha bitirmedi)?
func racing() -> bool:
	return playing and _countdown <= 0.0 and place == 0


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta
	_bump_cool = maxf(_bump_cool - delta, 0.0)
	for i in _flags.size():
		_flags[i].rotation.y = sin(_time * 3.0 + i) * 0.35
	if playing and _countdown > 0.0:
		_countdown -= delta
		_big_label.text = str(ceili(_countdown)) if _countdown > 0.0 else "Başla!"
		if _countdown <= 0.0:
			var tw := create_tween()
			tw.tween_interval(0.7)
			tw.tween_callback(_big_label.hide)
	var frozen := playing and _countdown > 0.0
	if not frozen:
		if racing():
			_race_time += delta
		for i in cars.size():
			var c: Dictionary = cars[i]
			var steer := 0.0
			var throttle := 1.0
			if i == 0 and playing:
				steer = _player_steer(c, delta)
				if place != 0:
					steer = _ai_steer(c)
					throttle = 0.5
			else:
				steer = _ai_steer(c)
				throttle = _ai_throttle(c, i)
			_drive(c, steer, throttle, delta)
		_collide_cars()
		_track_progress()
		if racing():
			_collect_coins()
	_animate_cars(delta)
	for coin in _coins:
		coin["node"].rotation.y += delta * 3.0
	if playing:
		_follow_camera(delta)
		_fit_ui()
		_update_labels()
		if racing() and _race_time >= TIME_LIMIT:
			_finish()


func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return
	var key := event as InputEventKey
	if key != null and not key.echo:
		if key.keycode in [KEY_LEFT, KEY_A]:
			_left_down = key.pressed
		elif key.keycode in [KEY_RIGHT, KEY_D]:
			_right_down = key.pressed


func _pad(side: int, down: bool) -> void:
	if side < 0:
		_left_down = down
	else:
		_right_down = down


func _player_steer(c: Dictionary, _delta: float) -> float:
	var s := steer_input
	if _left_down:
		s += 1.0
	if _right_down:
		s -= 1.0
	s = clampf(s, -1.0, 1.0)
	if absf(s) < 0.01:
		# küçük çocuklar için hafif yardım: düğmeye basılmazken araba yola doğru biraz döner
		s = clampf(_aim_steer(c, 2.2, 0.0) * 0.5, -0.4, 0.4)
	return s


## Yapay zekâ: orta çizginin biraz önündeki noktaya (kendi şeridiyle) yönelir.
func _ai_steer(c: Dictionary) -> float:
	var lane: float = c.get("lane", 0.0) + sin(_time * 0.4 + float(c.get("seed", 0.0))) * 0.35
	return _aim_steer(c, 2.6, lane)


func _aim_steer(c: Dictionary, ahead: float, lane: float) -> float:
	var info := project(c["pos"])
	var at := center_at(float(info[0]) + ahead)
	var tangent: Vector2 = at[1]
	var target: Vector2 = at[0] + Vector2(-tangent.y, tangent.x) * -lane
	var to: Vector2 = target - c["pos"]
	var want := atan2(to.x, to.y)
	var diff := wrapf(want - float(c["yaw"]), -PI, PI)
	return clampf(diff * 2.4, -1.0, 1.0)


## Rakipler hızlarını oyuncuya göre biraz ayarlar: çok öndeyse yavaşlar, geride kalınca açar.
func _ai_throttle(c: Dictionary, i: int) -> float:
	if not playing:
		return 0.5
	if c["done"]:
		return 0.45
	var base: float = AI_SPEED[i]
	var gap: float = float(c["dist"]) - float(cars[0]["dist"])
	if gap > 6.0:
		base *= 0.86
	elif gap < -8.0:
		base *= 1.1
	return base


func _drive(c: Dictionary, steer: float, throttle: float, delta: float) -> void:
	var grip := clampf(float(c["speed"]) / 2.5, 0.35, 1.0)
	c["yaw"] = float(c["yaw"]) + steer * TURN * grip * delta
	c["speed"] = move_toward(float(c["speed"]), MAX_SPEED * throttle, ACCEL * delta)
	var fwd := Vector2(sin(c["yaw"]), cos(c["yaw"]))
	var push: Vector2 = c["push"]
	c["pos"] = c["pos"] + fwd * float(c["speed"]) * delta + push * delta
	c["push"] = push.lerp(Vector2.ZERO, clampf(5.0 * delta, 0.0, 1.0))
	# duvarlar: yolun dış ve iç kenarı
	var info := project(c["pos"])
	var lat: float = info[1]
	var out_dir: Vector2 = info[2]
	var lim := HW - CAR_R * 0.8
	if absf(lat) > lim:
		var side := signf(lat)
		c["pos"] = c["pos"] - out_dir * (absf(lat) - lim) * side
		# yön duvara doğruysa sekip yola döner, biraz yavaşlar
		var into := fwd.dot(out_dir * side)
		if into > 0.0:
			c["speed"] = float(c["speed"]) * (1.0 - 0.9 * into * delta * 6.0)
			var tangent: Vector2 = center_at(float(info[0]))[1]
			var t_yaw := atan2(tangent.x, tangent.y)
			c["yaw"] = lerp_angle(float(c["yaw"]), t_yaw, clampf(into * 6.0 * delta, 0.0, 1.0))
			c["push"] = c["push"] - out_dir * side * into * 1.2


## Arabalar birbirine değince iki yana seker (çarpışan araba).
func _collide_cars() -> void:
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			var a: Dictionary = cars[i]
			var b: Dictionary = cars[j]
			var d: Vector2 = b["pos"] - a["pos"]
			var dist := d.length()
			if dist >= CAR_R * 2.0 or dist < 0.0001:
				continue
			var n := d / dist
			var overlap := CAR_R * 2.0 - dist
			a["pos"] = a["pos"] - n * overlap * 0.5
			b["pos"] = b["pos"] + n * overlap * 0.5
			var va := Vector2(sin(a["yaw"]), cos(a["yaw"])) * float(a["speed"])
			var vb := Vector2(sin(b["yaw"]), cos(b["yaw"])) * float(b["speed"])
			var closing := (va - vb).dot(n)
			if closing <= 0.2:
				continue
			var kick := clampf(closing * 0.9, 1.2, 4.5)
			a["push"] = a["push"] - n * kick
			b["push"] = b["push"] + n * kick
			# arkadan vurulan biraz hızlanır, vuran biraz yavaşlar
			a["speed"] = float(a["speed"]) * 0.8
			a["wobble"] = 1.0
			b["wobble"] = 1.0
			if (i == 0 or j == 0) and playing and _bump_cool <= 0.0:
				_bump_cool = 0.5
				_bump_fx((a["pos"] + b["pos"]) / 2.0)


func _track_progress() -> void:
	var L := lap_length()
	for i in cars.size():
		var c: Dictionary = cars[i]
		var s: float = project(c["pos"])[0]
		var ds := s - float(c["s"])
		if ds < -L / 2.0:
			ds += L
		elif ds > L / 2.0:
			ds -= L
		c["s"] = s
		c["dist"] = float(c["dist"]) + ds
		if playing and _countdown <= 0.0 and not c["done"] and float(c["dist"]) >= LAPS * L:
			c["done"] = true
			_finished_order.append(i)
			if i == 0:
				_finish()


## Oyuncunun sırası (1-4): bitirenler bitirme sırasıyla, ötekiler gittikleri yola göre.
func current_place() -> int:
	if place != 0:
		return place
	var mine: float = cars[0]["dist"]
	var p := 1
	for i in range(1, cars.size()):
		if cars[i]["done"] or float(cars[i]["dist"]) > mine:
			p += 1
	return p


func lap() -> int:
	return clampi(int(floor(float(cars[0]["dist"]) / lap_length())) + 1, 1, LAPS)


## Yarışı bitirir (oyuncu son turu tamamlayınca ya da süre dolunca): ödül verilir.
func _finish() -> void:
	if place != 0:
		return
	place = current_place()
	var earned := mini(PRIZES[place - 1] + collected * COIN_VALUE, MAX_EARN)
	_end_title.text = "Birinci oldun!" if place == 1 else "%d. oldun!" % place
	_end_label.text = "%d altın topladın\n%d altın kazandın!" % [collected, earned]
	_end.show()
	_left_down = false
	_right_down = false
	finished.emit(1 if place == 1 else 0, earned)


func _place_on_grid() -> void:
	var L := lap_length()
	for i in cars.size():
		var c: Dictionary = cars[i]
		# başlangıç çizgisi kapı tarafındaki düzlüğün ortası (s = SX); arabalar ikişerli arkasında
		var row := int(i / 2.0)
		var col := (i % 2) * 2 - 1
		var s0 := SX - 1.4 - row * 1.9
		var at := center_at(s0)
		var tangent: Vector2 = at[1]
		var normal := Vector2(-tangent.y, tangent.x)
		c["pos"] = at[0] + normal * col * 0.72
		c["yaw"] = atan2(tangent.x, tangent.y)
		c["speed"] = 0.0
		c["push"] = Vector2.ZERO
		c["s"] = fposmod(s0, L)
		c["dist"] = s0 - SX
		c["done"] = false
		c["wobble"] = 0.0
		c["lane"] = col * 0.45 if c["ai"] else 0.0
		c["seed"] = i * 1.7
	_animate_cars(0.0)


func _animate_cars(delta: float) -> void:
	for c in cars:
		var n: Node3D = c["node"]
		n.position = Vector3(c["pos"].x, 0, c["pos"].y)
		n.rotation.y = c["yaw"]
		c["wobble"] = maxf(float(c["wobble"]) - delta * 2.2, 0.0)
		var w: float = c["wobble"]
		n.rotation.z = sin(_time * 30.0) * 0.08 * w
		n.rotation.x = -0.04 * clampf(float(c["speed"]) / MAX_SPEED, 0.0, 1.0) + sin(_time * 24.0) * 0.05 * w


func _snap_camera() -> void:
	var c: Dictionary = cars[0]
	var n: Node3D = c["node"]
	n.position = Vector3(c["pos"].x, 0, c["pos"].y)
	n.rotation.y = c["yaw"]
	_cam.global_transform = _cam_goal()


func _cam_goal() -> Transform3D:
	var n: Node3D = cars[0]["node"]
	var fwd := n.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var eye := n.global_position - fwd * 3.8 + Vector3(0, 2.7, 0)
	# kamera çitin dışına taşmasın: pistin içine çekilir
	var local := to_local(eye)
	var info := project(Vector2(local.x, local.z))
	var over: float = absf(float(info[1])) - (HW + 0.1)
	if over > 0.0:
		var push: Vector2 = info[2] * over * signf(float(info[1]))
		local -= Vector3(push.x, 0, push.y)
		eye = to_global(local)
	var look := n.global_position + fwd * 2.4 + Vector3(0, 0.6, 0)
	return Transform3D.IDENTITY.translated(eye).looking_at(look, Vector3.UP)


func _follow_camera(delta: float) -> void:
	var goal := _cam_goal()
	var t := clampf(delta * 6.0, 0.0, 1.0)
	_cam.global_transform = Transform3D(_cam.global_transform.basis.slerp(goal.basis, t).orthonormalized(), _cam.global_position.lerp(goal.origin, t))


func _update_labels() -> void:
	if _lap_label == null:
		return
	_lap_label.text = "Tur %d/%d" % [lap(), LAPS]
	_place_label.text = "Sıra %d/4" % current_place()
	_coin_label.text = "Altın: %d" % collected


func _fit_ui() -> void:
	var s := get_viewport().get_visible_rect().size
	_ui.position = Vector2.ZERO
	_ui.size = s
	_top.size = Vector2.ZERO
	_top.position = Vector2(s.x - _top.size.x - 20.0, 18.0)
	_big_label.size = Vector2(s.x, 160)
	_big_label.position = Vector2(0, s.y * 0.28)
	_pads.position = Vector2(24, s.y - 174.0)
	_pads.size = Vector2(s.x - 48.0, 150)
	_pads.visible = place == 0
	var c: Control = _ui.get_node("Orta")
	c.position = Vector2.ZERO
	c.size = s


func _chip(bg: Color, text: String) -> Label:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.chip_style(bg))
	var l := UiKit.label(text, 30)
	chip.add_child(l)
	_top.add_child(chip)
	return l


# ---------- pistteki altınlar ----------

func _spawn_coins() -> void:
	_clear_coins()
	var gold := MapBuilder.mat(Color("ffcf33"), 0.25)
	gold.metallic = 0.7
	gold.emission_enabled = true
	gold.emission = Color("ffb300")
	gold.emission_energy_multiplier = 0.5
	var L := lap_length()
	for k in 8:
		var s := L * (k + 0.6) / 8.0
		var at := center_at(s)
		var tangent: Vector2 = at[1]
		var lane := _rng.randf_range(-0.9, 0.9)
		var p: Vector2 = at[0] + Vector2(-tangent.y, tangent.x) * lane
		var coin := MeshInstance3D.new()
		var m := MapBuilder.cyl(0.32, 0.32, 0.07, 20)
		coin.mesh = m
		coin.material_override = gold
		var holder := Node3D.new()
		holder.position = Vector3(p.x, 0.75, p.y)
		coin.rotation.x = PI / 2.0
		holder.add_child(coin)
		add_child(holder)
		_coins.append({"node": holder, "pos": p})


func _collect_coins() -> void:
	for coin in _coins.duplicate():
		if cars[0]["pos"].distance_to(coin["pos"]) < 0.9:
			_coins.erase(coin)
			collected += 1
			var n: Node3D = coin["node"]
			_popup(n.position, "+%d" % COIN_VALUE)
			var tw := create_tween()
			tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.2)
			tw.tween_callback(n.queue_free)


func _clear_coins() -> void:
	for coin in _coins:
		coin["node"].queue_free()
	_coins.clear()


func _popup(at: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 80
	l.outline_size = 12
	l.modulate = Color("ffcf33")
	l.outline_modulate = Color("1f2a44")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	l.position = at
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y + 1.0, 0.6)
	tw.tween_callback(l.queue_free)


## Çarpışmada küçük yıldızlar ve "Bam!" yazısı.
func _bump_fx(at2: Vector2) -> void:
	var at := Vector3(at2.x, 0.9, at2.y)
	var l := Label3D.new()
	l.text = ["Bam!", "Bum!", "Tos!"][_rng.randi() % 3]
	l.font_size = 90
	l.outline_size = 14
	l.modulate = Color("ff7aa8")
	l.outline_modulate = Color("1f2a44")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.006
	l.position = at + Vector3(0, 0.5, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.4, 0.15)
	tw.tween_property(l, "scale", Vector3.ONE * 0.01, 0.35)
	tw.tween_callback(l.queue_free)
	var star_mat := MapBuilder.mat(Color("fff3b0"), 0.3)
	star_mat.emission_enabled = true
	star_mat.emission = Color("ffd23f")
	for i in 6:
		var a := TAU * i / 6.0
		var star := _add(MapBuilder.sphere(0.07, 6, 4), star_mat, at)
		var tw2 := create_tween()
		tw2.tween_property(star, "position", at + Vector3(cos(a) * 0.7, 0.4, sin(a) * 0.7), 0.35)
		tw2.tween_callback(star.queue_free)


# ---------- kurulum ----------

## Asfalt: oyunda üretilen gürültü dokusuyla hafif pürüzlü, ışığı yumuşak yansıtır.
func _asphalt() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.35
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color("3b4150"))
	ramp.set_color(1, Color("5a6172"))
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.roughness = 0.62
	m.metallic_specular = 0.4
	return m


## Pistin şeridi: orta çizgi boyunca ince dilimlerden bir halka (y yüksekliğinde, iç/dış kenar arası).
func _ring_mesh(inner: float, outer: float, y: float, steps: int = 96) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := lap_length()
	for k in steps:
		var s0 := L * k / steps
		var s1 := L * (k + 1) / steps
		var q := []
		for s in [s0, s1]:
			var at := center_at(s)
			var t: Vector2 = at[1]
			var out := Vector2(t.y, -t.x)  # dışa doğru (sola dönen pistte sağ taraf)
			if project(at[0] + out * 0.1)[1] < 0.0:
				out = -out
			q.append(at[0] + out * inner)
			q.append(at[0] + out * outer)
		var v := [Vector3(q[0].x, y, q[0].y), Vector3(q[1].x, y, q[1].y), Vector3(q[2].x, y, q[2].y), Vector3(q[3].x, y, q[3].y)]
		st.set_normal(Vector3.UP)
		for idx in [0, 1, 2, 2, 1, 3]:
			st.set_uv(Vector2(v[idx].x, v[idx].z))
			st.add_vertex(v[idx])
	st.generate_tangents()
	var m := st.commit()
	return m  # sarma yönü ters çıkabilir: malzeme iki yüzlü çizilir (_double)


func _build_floor() -> void:
	# alt tabla (çevresi biraz yüksek beton kenar)
	var base := _add(_ring_mesh(-HW - 1.1, HW + 1.1, 0.03), MapBuilder.mat(Color("d9d2c3"), 0.9), Vector3.ZERO)
	base.name = "Taban"
	_double(base)
	var road := _add(_ring_mesh(-HW, HW, 0.06), _asphalt(), Vector3.ZERO)
	road.name = "Pist"
	_double(road)
	# kenar bordürleri: kırmızı-beyaz dilimler
	var red := MapBuilder.mat(Color("e35d5b"), 0.6)
	var white := MapBuilder.mat(Color("f6f3ec"), 0.6)
	var L := lap_length()
	var n := 64
	for k in n:
		var s := L * (k + 0.5) / n
		var at := center_at(s)
		var t: Vector2 = at[1]
		for side in [-1.0, 1.0]:
			var p: Vector2 = at[0] + Vector2(-t.y, t.x) * side * (HW - 0.12)
			var curb := _add(MapBuilder.box(Vector3(0.26, 0.05, L / n)), red if k % 2 == 0 else white, Vector3(p.x, 0.08, p.y))
			curb.rotation.y = atan2(t.x, t.y)
	# başlangıç çizgisi: dama desenli
	var start := center_at(SX)
	var sp: Vector2 = start[0]
	var black := MapBuilder.mat(Color("1f2a44"), 0.6)
	var cells := 8
	for row in 2:
		for k in cells:
			var x := sp.x + (row - 0.5) * 0.36
			var z := sp.y - HW + (k + 0.5) * (2.0 * HW / cells)
			_add(MapBuilder.box(Vector3(0.36, 0.02, 2.0 * HW / cells)), black if (k + row) % 2 == 0 else white, Vector3(x, 0.075, z))
	# yarış çizgisinin üstünde kemer ve "BAŞLA" yazısı
	var arch_mat := MapBuilder.mat(Color("b48cff"), 0.5)
	for side in [-1.0, 1.0]:
		_add(MapBuilder.rbox(Vector3(0.3, 3.4, 0.3), 0.08), arch_mat, Vector3(sp.x, 1.7, sp.y + side * (HW + 0.55)))
	_add(MapBuilder.rbox(Vector3(0.4, 0.6, HW * 2.0 + 1.5), 0.1), arch_mat, Vector3(sp.x, 3.4, sp.y))
	for back in [false, true]:
		var l := Label3D.new()
		l.text = "BİTİŞ" if back else "BAŞLA"
		l.font_size = 72
		l.outline_size = 12
		l.modulate = Color.WHITE
		l.outline_modulate = Color("1f2a44")
		l.pixel_size = 0.006
		l.position = Vector3(sp.x + (0.21 if back else -0.21), 3.4, sp.y)
		l.rotation.y = PI / 2.0 if back else -PI / 2.0
		add_child(l)


func _double(mi: MeshInstance3D) -> void:
	var m: BaseMaterial3D = mi.material_override
	m.cull_mode = BaseMaterial3D.CULL_DISABLED


## Dış çevre: yumuşak lastik yastıklı duvar, ışıklı direkler; oyuncu içeri yürüyemez.
func _build_barrier() -> void:
	var pad_a := MapBuilder.mat(Color("5bb3ff"), 0.7)
	var pad_b := MapBuilder.mat(Color("ffcf33"), 0.7)
	var post := MapBuilder.mat(Color("f4f4f8"), 0.35)
	post.metallic = 0.5
	var bulb := MapBuilder.mat(Color("fff3b0"), 0.2)
	bulb.emission_enabled = true
	bulb.emission = Color("ffd23f")
	bulb.emission_energy_multiplier = 1.2
	var inner_pad := MapBuilder.mat(Color("ff7aa8"), 0.7)
	var body := StaticBody3D.new()
	body.name = "Cit"
	add_child(body)
	var L := lap_length()
	var n := 48
	for k in n:
		var s := L * (k + 0.5) / n
		var at := center_at(s)
		var t: Vector2 = at[1]
		var normal := Vector2(-t.y, t.x)
		var outward := normal if project(at[0] + normal * 0.1)[1] > 0.0 else -normal
		var yaw := atan2(t.x, t.y)
		var seg := _offset_len(L * k / n, L * (k + 1) / n, HW + 0.3)
		var seg_f := _offset_len(L * k / n, L * (k + 1) / n, HW + 0.75)
		# dış yastık
		var p: Vector2 = at[0] + outward * (HW + 0.3)
		var pad := _add(MapBuilder.rbox(Vector3(0.5, 0.55, seg + 0.02), 0.2), pad_a if k % 2 == 0 else pad_b, Vector3(p.x, 0.32, p.y))
		pad.rotation.y = yaw
		# iç yastık (ortadaki çimen adanın kenarı)
		var q: Vector2 = at[0] - outward * (HW + 0.25)
		var ipad := _add(MapBuilder.rbox(Vector3(0.4, 0.4, L / n * 0.7), 0.15), inner_pad if k % 2 == 0 else pad_b, Vector3(q.x, 0.26, q.y))
		ipad.rotation.y = yaw
		# çit (yastığın dışında) ve her üç parçada bir ışıklı direk
		var f: Vector2 = at[0] + outward * (HW + 0.75)
		var rail := _add(MapBuilder.box(Vector3(0.06, 0.06, seg_f + 0.06)), post, Vector3(f.x, 1.1, f.y))
		rail.rotation.y = yaw
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.9, 2.0, seg + 0.2)
		shape.shape = bs
		shape.position = Vector3(p.x + outward.x * 0.2, 1.0, p.y + outward.y * 0.2)
		shape.rotation.y = yaw
		body.add_child(shape)
		if k % 3 == 0:
			_add(MapBuilder.cyl(0.06, 0.07, 2.2, 10), post, Vector3(f.x, 1.1, f.y))
			_add(MapBuilder.sphere(0.13, 10, 8), bulb, Vector3(f.x, 2.3, f.y))
	# direklerin arasında renkli bayrak ipleri
	var flag_cols := ["ff5c5c", "ffcf33", "5bb3ff", "6ad08a", "b48cff"]
	for k in range(0, n, 3):
		var a := center_at(L * (k + 0.5) / n)
		var b := center_at(L * (k + 3.5) / n)
		var pa: Vector2 = a[0] + _outward(a) * (HW + 0.75)
		var pb: Vector2 = b[0] + _outward(b) * (HW + 0.75)
		for j in 4:
			var t := (j + 0.5) / 4.0
			var p := pa.lerp(pb, t)
			var f := _add(MapBuilder.cyl(0.16, 0.0, 0.3, 3), MapBuilder.mat(Color(flag_cols[(k + j) % flag_cols.size()])), Vector3(p.x, 2.05 - sin(PI * t) * 0.18, p.y))
			f.scale = Vector3(1, 1, 0.25)
			f.rotation.y = atan2(pb.x - pa.x, pb.y - pa.y) + PI / 2.0


## Orta çizgiden off kadar dışarıdaki çizginin s0..s1 arasındaki uzunluğu.
func _offset_len(s0: float, s1: float, off: float) -> float:
	var a := center_at(s0)
	var b := center_at(s1)
	var pa: Vector2 = a[0] + _outward(a) * off
	var pb: Vector2 = b[0] + _outward(b) * off
	return pa.distance_to(pb)


func _outward(at: Array) -> Vector2:
	var t: Vector2 = at[1]
	var normal := Vector2(-t.y, t.x)
	return normal if project(at[0] + normal * 0.1)[1] > 0.0 else -normal


## Giriş kapısı: ışıklı tabela "ÇARPIŞAN ARABALAR".
func _build_entrance() -> void:
	var gate := Node3D.new()
	gate.name = "Giris"
	gate.position = ENTRANCE + Vector3(0, 0, 0.2)
	add_child(gate)
	var red := MapBuilder.mat(Color("e35d5b"), 0.5)
	var yellow := MapBuilder.mat(Color("ffcf33"), 0.4)
	for side in [-1.0, 1.0]:
		for i in 4:
			_add(MapBuilder.rbox(Vector3(0.5, 0.95, 0.5), 0.12), red if i % 2 == 0 else yellow, Vector3(side * 2.0, 0.5 + i, 0), gate)
		_add(MapBuilder.sphere(0.32, 14, 10), yellow, Vector3(side * 2.0, 4.25, 0), gate)
	_add(MapBuilder.rbox(Vector3(4.6, 1.0, 0.35), 0.12), MapBuilder.mat(Color("5bb3ff"), 0.5), Vector3(0, 3.6, 0), gate)
	var bulb := MapBuilder.mat(Color("fff3b0"), 0.2)
	bulb.emission_enabled = true
	bulb.emission = Color("ffd23f")
	bulb.emission_energy_multiplier = 0.9
	for i in 11:
		for z in [-0.2, 0.2]:
			_add(MapBuilder.sphere(0.07, 8, 6), bulb, Vector3(-2.0 + i * 0.4, 4.15, z), gate)
	for back in [false, true]:
		var l := Label3D.new()
		l.text = "ÇARPIŞAN ARABALAR"
		l.font_size = 64
		l.outline_size = 12
		l.modulate = Color("fff6d8")
		l.outline_modulate = Color("1f2a44")
		l.pixel_size = 0.0055
		l.position = Vector3(0, 3.6, -0.19 if back else 0.19)
		l.rotation.y = PI if back else 0.0
		gate.add_child(l)
	# tabelanın üstünde dalgalanan bayraklar
	for side in [-1.0, 1.0]:
		var pole := _add(MapBuilder.cyl(0.03, 0.03, 0.9, 6), MapBuilder.mat(Color("f4f4f8")), Vector3(side * 2.0, 4.85, 0), gate)
		pole.name = "Direk"
		var flag := Node3D.new()
		flag.position = Vector3(side * 2.0, 5.15, 0)
		gate.add_child(flag)
		_add(MapBuilder.box(Vector3(0.55, 0.32, 0.03)), MapBuilder.mat(Color("6ad08a")), Vector3(0.3, 0, 0), flag)
		_flags.append(flag)
	# kapının içi kapalı (alçak kapı kanatları)
	for side in [-1.0, 1.0]:
		var door := _add(MapBuilder.rbox(Vector3(1.6, 0.9, 0.12), 0.05), MapBuilder.mat(Color("fff1d6"), 0.6), Vector3(side * 0.95, 0.6, 0), gate)
		door.name = "Kanat"


## Ortadaki çimenli ada: büyük kupa ve yarış bayrağı.
func _build_infield() -> void:
	var grass := MapBuilder.mat(Color("6fbf5a"), 0.95)
	_add(MapBuilder.box(Vector3(2.0 * SX, 0.04, 2.0 * (R - HW - 0.2))), grass, Vector3(0, 0.05, 0))
	for x in [-SX, SX]:
		_add(MapBuilder.cyl(R - HW - 0.2, R - HW - 0.2, 0.04, 32), grass, Vector3(x, 0.05, 0))
	# kupa
	var gold := MapBuilder.mat(Color("ffcf33"), 0.22)
	gold.metallic = 0.75
	var stand := MapBuilder.mat(Color("f4f4f8"), 0.5)
	_add(MapBuilder.rbox(Vector3(1.6, 0.6, 1.6), 0.15), stand, Vector3(0, 0.35, 0))
	_add(MapBuilder.cyl(0.25, 0.4, 0.3, 20), gold, Vector3(0, 0.8, 0))
	_add(MapBuilder.cyl(0.08, 0.1, 0.6, 12), gold, Vector3(0, 1.2, 0))
	_add(MapBuilder.cyl(0.55, 0.2, 0.8, 24), gold, Vector3(0, 1.85, 0))
	for side in [-1.0, 1.0]:
		var handle := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.2
		torus.outer_radius = 0.28
		handle.mesh = torus
		handle.material_override = gold
		handle.position = Vector3(side * 0.6, 1.9, 0)
		handle.rotation.x = PI / 2.0
		add_child(handle)
	_add(MapBuilder.sphere(0.12, 12, 8), gold, Vector3(0, 2.35, 0))
	# iki yanda çiçekli saksılar
	for x in [-SX, SX]:
		var flowers := MapBuilder.make("cicek", 0, 0)
		flowers.position = Vector3(x, 0.05, 0)
		add_child(flowers)


## Çarpışan araba: yuvarlak gövde, kalın siyah tampon, koltuk, direksiyon, sürücü ve arkada ışıklı direk.
## Önü +z'ye bakar.
func _make_car(color: Color, idx: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Araba%d" % idx
	var paint := MapBuilder.mat(color, 0.25)
	paint.metallic = 0.35
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.6
	var rubber := MapBuilder.mat(Color("23262e"), 0.75)
	var chrome := MapBuilder.mat(Color("e9edf3"), 0.2)
	chrome.metallic = 0.85
	# tampon: yassı simit
	var bumper := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.5
	torus.outer_radius = 0.7
	torus.rings = 32
	torus.ring_segments = 12
	bumper.mesh = torus
	bumper.material_override = rubber
	bumper.scale = Vector3(0.92, 1.2, 1.18)
	bumper.position.y = 0.2
	n.add_child(bumper)
	# gövde
	var body := _add(MapBuilder.rbox(Vector3(1.05, 0.42, 1.45), 0.2), paint, Vector3(0, 0.38, 0), n)
	body.name = "Govde"
	_add(MapBuilder.rbox(Vector3(0.95, 0.3, 0.5), 0.14), paint, Vector3(0, 0.66, 0.42), n)  # ön kaput
	_add(MapBuilder.rbox(Vector3(0.95, 0.55, 0.22), 0.1), paint, Vector3(0, 0.82, -0.52), n)  # koltuk sırtı
	_add(MapBuilder.rbox(Vector3(0.7, 0.14, 0.5), 0.06), MapBuilder.mat(Color("2c3242"), 0.7), Vector3(0, 0.62, -0.18), n)  # oturak
	# ön farlar
	var lamp := MapBuilder.mat(Color("fffbe6"), 0.2)
	lamp.emission_enabled = true
	lamp.emission = Color("fff3b0")
	lamp.emission_energy_multiplier = 0.6
	for x in [-0.3, 0.3]:
		_add(MapBuilder.sphere(0.08, 10, 8), lamp, Vector3(x, 0.62, 0.68), n)
	# numara
	var num := Label3D.new()
	num.text = str(idx + 1)
	num.font_size = 72
	num.outline_size = 12
	num.outline_modulate = Color("1f2a44")
	num.pixel_size = 0.005
	num.position = Vector3(0, 0.45, 0.735)
	n.add_child(num)
	# direksiyon
	var wheel := MeshInstance3D.new()
	var wt := TorusMesh.new()
	wt.inner_radius = 0.1
	wt.outer_radius = 0.14
	wheel.mesh = wt
	wheel.material_override = rubber
	wheel.position = Vector3(0, 0.88, 0.14)
	wheel.rotation.x = -1.0
	n.add_child(wheel)
	var column := _add(MapBuilder.cyl(0.025, 0.025, 0.3, 6), chrome, Vector3(0, 0.78, 0.22), n)
	column.rotation.x = -0.55
	# sürücü: yuvarlak gövde, baş ve arabayla aynı renk kask
	var shirt := MapBuilder.mat(Color(CAR_COLORS[(idx + 2) % CAR_COLORS.size()]).lightened(0.2), 0.8)
	var skin := MapBuilder.mat(Color(["f1c7a5", "c98d64", "e8b48f", "8d5a3b"][idx % 4]), 0.7)
	var torso := _add(MapBuilder.sphere(0.2, 14, 10), shirt, Vector3(0, 0.88, -0.2), n)
	torso.scale = Vector3(1.0, 1.25, 0.85)
	_add(MapBuilder.sphere(0.15, 16, 12), skin, Vector3(0, 1.22, -0.17), n)
	var helmet := _add(MapBuilder.sphere(0.17, 16, 12), paint, Vector3(0, 1.27, -0.19), n)
	helmet.scale = Vector3(1.0, 0.78, 1.05)
	var visor := _add(MapBuilder.rbox(Vector3(0.22, 0.06, 0.08), 0.025), MapBuilder.mat(Color("1f2a44"), 0.15), Vector3(0, 1.23, -0.03), n)
	visor.name = "Vizor"
	# arkada ışıklı direk (çarpışan arabaların simgesi)
	_add(MapBuilder.cyl(0.025, 0.03, 1.3, 8), chrome, Vector3(0, 1.25, -0.62), n)
	var spark := MapBuilder.mat(Color("fff3b0"), 0.2)
	spark.emission_enabled = true
	spark.emission = color.lightened(0.3)
	spark.emission_energy_multiplier = 1.4
	var top := _add(MapBuilder.sphere(0.09, 10, 8), spark, Vector3(0, 1.92, -0.62), n)
	_poles.append(top)
	var flag := _add(MapBuilder.box(Vector3(0.02, 0.2, 0.3)), paint, Vector3(0, 1.72, -0.78), n)
	flag.name = "Bayrak"
	return n


func _add(m: Mesh, material: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi

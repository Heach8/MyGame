extends Control
## Dünya haritası: iki ada, köprü ve lunapark yukarıdan. Arsalar fiyatlarıyla görünür; birine dokununca
## bilgisi çıkar, "Satın al" ile alınır, "Oraya git" ile oyuncu arsanın önüne ışınlanır.
## "Lunaparka git" oyuncuyu lunaparkın kapısına götürür.

signal bought(pid: String)
signal go_to(pid: String)
signal closed

const Plots = preload("res://scripts/plots.gd")
const HouseTypes = preload("res://scripts/house_types.gd")
const GameSave = preload("res://scripts/game_save.gd")
const Catalog = preload("res://scripts/catalog.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const Islands = preload("res://scripts/islands.gd")

var data: Dictionary
var player_pos := Vector3.ZERO
var luna_marks := []  # [dünya konumu, yazı, renk]: lunaparktaki oyunlar ve araçlar
var selected := ""

var _map: MapView
var _title: Label
var _info: Label
var _coins: Label
var _buy: Button
var _go: Button


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.16, 0.27, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 30
	panel.offset_right = -30
	panel.offset_top = 20
	panel.offset_bottom = -20
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	_map = MapView.new()
	_map.owner_panel = self
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.size_flags_stretch_ratio = 1.5
	row.add_child(_map)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 12)
	row.add_child(side)
	var top := HBoxContainer.new()
	side.add_child(top)
	var t := UiKit.label("Ada haritası", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SOFT))
	var cr := UiKit.coin_row(0, 24)
	_coins = cr.get_node("Sayi")
	chip.add_child(cr)
	top.add_child(chip)
	var legend := UiKit.label("Beyaz arsalar satılık, yeşiller senin. Fiyat yere göre değişir: deniz kenarı, çarşıya ve lunaparka yakın arsalar daha pahalı. Dükkânlar köprünün öbür yanındaki Çarşı Adası'nda.", 18, UiKit.INK.lerp(Color.WHITE, 0.3))
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(legend)
	_title = UiKit.label("", 28)
	side.add_child(_title)
	_info = UiKit.label("Haritada bir arsaya dokun", 22)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_info)
	_buy = UiKit.button("Satın al", UiKit.GREEN, 28, 64)
	_buy.pressed.connect(_on_buy)
	side.add_child(_buy)
	_go = UiKit.button("Oraya git", UiKit.SUN, 24, 56)
	_go.pressed.connect(func():
		hide()
		go_to.emit(selected))
	side.add_child(_go)
	var trips := HBoxContainer.new()
	trips.add_theme_constant_override("separation", 10)
	side.add_child(trips)
	var luna := UiKit.button("Lunapark", Color("b48cff"), 24, 56)
	luna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	luna.pressed.connect(func():
		hide()
		go_to.emit("lunapark"))
	trips.add_child(luna)
	var carsi := UiKit.button("Çarşı", Color("ff7aa8"), 24, 56)
	carsi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carsi.pressed.connect(func():
		hide()
		go_to.emit("carsi"))
	trips.add_child(carsi)
	var close := UiKit.button("Kapat", UiKit.SOFT, 24, 56)
	close.pressed.connect(func():
		hide()
		closed.emit())
	side.add_child(close)


func open(pid: String = "") -> void:
	selected = pid
	show()
	_refresh()


func select(pid: String) -> void:
	selected = pid
	_refresh()


func _on_buy() -> void:
	if GameSave.buy_plot(data, selected):
		bought.emit(selected)
		_refresh()
		_info.text = "Artık senin! \"Oraya git\" deyip arsanda \"Ev kur\" düğmesine bas."
	else:
		_info.text = "Altının yetmiyor. Altın topla, görevleri yap, lunaparkta oyna!"


func _refresh() -> void:
	_coins.text = str(data["coins"])
	_map.queue_redraw()
	var p := Plots.find(selected)
	_buy.visible = not p.is_empty() and not GameSave.owns(data, selected)
	_go.visible = not p.is_empty()
	if p.is_empty():
		_title.text = ""
		_info.text = "Haritada bir arsaya dokun"
		return
	_title.text = p["ad"]
	var lines := [", ".join(p["ozellik"])]
	if GameSave.owns(data, selected):
		lines.append("Bu arsa senin." + ("" if data["plots"][selected]["built"] else " Henüz ev kurulmadı."))
	else:
		lines.append("Fiyatı: %d altın" % int(p["fiyat"]))
		if int(data["coins"]) < int(p["fiyat"]):
			lines.append("%d altın daha lazım" % (int(p["fiyat"]) - int(data["coins"])))
	_info.text = "\n".join(lines)
	_buy.text = "Satın al (%d)" % int(p["fiyat"])
	_buy.disabled = int(data["coins"]) < int(p["fiyat"])


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


## Haritanın kendisi: adayı, mağazaları, oyuncuyu ve arsaları çizer.
class MapView:
	extends Control

	var owner_panel

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	## Haritada görünen dünya parçası (x, z): iki ada ve çevresindeki deniz.
	func _bounds() -> Rect2:
		var lc := Islands.luna_center()
		var ac := Islands.avm_center()
		var top := ac.y - Islands.AVM_BASE - 10.0
		var r := Rect2(-92, top, lc.x + 50.0 + 92.0, 92.0 - top)
		return r

	func _scale() -> float:
		var b := _bounds()
		return minf(size.x / b.size.x, size.y / b.size.y)

	func _to_screen(w: Vector3) -> Vector2:
		# kuzey (-z) yukarıda
		var b := _bounds()
		var s := _scale()
		var off := (size - b.size * s) / 2.0
		return off + (Vector2(w.x, w.z) - b.position) * s

	func _poly(points: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in points:
			out.append(_to_screen(Vector3(p.x, 0, p.y)))
		return out

	func _gui_input(event: InputEvent) -> void:
		var pos := Vector2.INF
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pos = event.position
		elif event is InputEventScreenTouch and event.pressed:
			pos = event.position
		if pos == Vector2.INF:
			return
		var best := ""
		var best_d := Plots.HALF * 1.4 * _scale()
		for p in Plots.all():
			var d := pos.distance_to(_to_screen(p["pos"]))
			if d < best_d:
				best_d = d
				best = p["id"]
		if best != "":
			owner_panel.select(best)

	func _draw() -> void:
		var s := _scale()
		draw_rect(Rect2(Vector2.ZERO, size), Color("4cb3e0"))
		for k in ["ana", "luna", "avm"]:
			draw_colored_polygon(_poly(Islands.outline(k, Islands.BEACH)), Color("f3dca4"))
			draw_colored_polygon(_poly(Islands.outline(k)), {"ana": Color("8fd48a"), "luna": Color("a6dc8c"), "avm": Color("9ed98a")}[k])
		# köprüler
		for br in Islands.bridges():
			var a2: Vector2 = br["a"]
			var b2: Vector2 = br["b"]
			draw_line(_to_screen(Vector3(a2.x, 0, a2.y)), _to_screen(Vector3(b2.x, 0, b2.y)), Color("c98b52"), Islands.BRIDGE_HALF * 2.0 * s)
		var ac := Islands.avm_center()
		draw_circle(_to_screen(Vector3(ac.x, 0, ac.y)), 28.0 * s, Color("e8e2d4"))
		draw_circle(_to_screen(Vector3(ac.x, 0, ac.y)), 4.2 * s, Color("6fcff0"))
		draw_circle(_to_screen(Vector3.ZERO), 6.0 * s, Color("e8e2d4"))
		var font := ThemeDB.fallback_font
		var data: Dictionary = owner_panel.data
		for id in Catalog.SHOPS:
			var sp := _to_screen(Catalog.shop_pos(id))
			draw_rect(Rect2(sp - Vector2(4, 4) * s, Vector2(8, 8) * s), Color(Catalog.SHOPS[id]["tente"]))
			_text(font, sp + Vector2(0, 4 * s + 14), str(Catalog.SHOPS[id]["ad"]).get_slice(" ", 0), 14)
		_text(font, _to_screen(Vector3(ac.x, 0, ac.y - Islands.AVM_BASE - 3.0)), "ÇARŞI", 22)
		var lc := Islands.luna_center()
		_text(font, _to_screen(Vector3(lc.x, 0, lc.y - Islands.LUNA_BASE - 2.0)), "LUNAPARK", 22)
		for m in owner_panel.luna_marks:
			var mp := _to_screen(m[0])
			draw_circle(mp, 2.6 * s, m[2])
			draw_arc(mp, 2.6 * s, 0, TAU, 20, Color("1f2a44"), 1.5)
			_text(font, mp + Vector2(0, 2.6 * s + 14), m[1], 14)
		for p in Plots.all():
			var pid: String = p["id"]
			var owned: bool = data["plots"].has(pid)
			var col := Color("6ad08a") if owned else Color("ffffff")
			var xf := Transform2D(-float(p["yaw"]), _to_screen(p["pos"]))
			draw_set_transform_matrix(xf)
			var half := Plots.HALF * s
			draw_rect(Rect2(-half, -half, half * 2, half * 2), col)
			var border := UiKit.SUN if pid == owner_panel.selected else Color("1f2a44")
			draw_rect(Rect2(-half, -half, half * 2, half * 2), border, false, 4.0 if pid == owner_panel.selected else 2.0)
			if owned and data["plots"][pid]["built"]:
				var fp := HouseTypes.footprint(str(data["plots"][pid].get("tip", "sirin")))
				draw_rect(Rect2(fp.position * s, fp.size * s), Color(data["plots"][pid]["roof"]))
			draw_set_transform_matrix(Transform2D())
			var label := "Senin" if owned else str(p["fiyat"])
			_text(font, _to_screen(p["pos"]) + Vector2(0, 7), label, 20)
		var pp: Vector2 = _to_screen(owner_panel.player_pos)
		draw_circle(pp, 9, Color("1f2a44"))
		draw_circle(pp, 6, Color("ff7aa8"))
		_text(font, pp + Vector2(0, -14), "Sen", 16)

	func _text(font: Font, at: Vector2, text: String, px: int) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string_outline(font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color.WHITE)
		draw_string(font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("1f2a44"))

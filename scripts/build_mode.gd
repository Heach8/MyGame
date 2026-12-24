extends Control
## Düzenleme ekranı: çantadaki eşyayı seç, yere dokun ya da parmağını sürükleyip bırak,
## eşya oraya konur. Konmuş bir eşyaya dokununca seçilir (sarı halka): boş bir yere dokunursan
## ya da eşyayı parmakla sürüklersen taşınır. "Döndür" çevirir, "Çantaya koy" kaldırır.
## Eşya sürüklenirken kamera dönmez; boş yerde sürüklemek kamerayı döndürür.

signal done
signal paint_requested
signal placed  # çantadan bir eşya yerleştirildi (görevler için)

const Catalog = preload("res://scripts/catalog.gd")
const GameSave = preload("res://scripts/game_save.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const TAP_MOVE := 16.0  # bundan az kayarsa dokunuş sayılır (çok kayarsa kamera döner)

var data: Dictionary
var house  # house.gd (düzenlenen arsa; main.gd açarken verir)
var rig  # camera_rig.gd: eşya sürüklenirken dönmesin
var area := "ic"

var _bar: PanelContainer
var _items_row: HBoxContainer
var _side: VBoxContainer
var _hint: Label
var _rotate: Button
var _remove: Button
var _paint: Button
var _bag_sel := ""
var _selected := -1
var _new_rot := 0.0
var _press_pos := Vector2.ZERO
var _press_index := -1
var _drag := ""  # "yeni": çantadaki eşya sürükleniyor, "tasi": konmuş eşya sürükleniyor
var _drag_point = null  # sürüklenen eşyanın son yerel noktası


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hint_panel := PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.PAPER, 18))
	var hint_row := CenterContainer.new()
	hint_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hint_row.offset_top = 84
	hint_row.offset_right = -230
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_row)
	hint_row.add_child(hint_panel)
	_hint = UiKit.label("", 22)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_panel.add_child(_hint)

	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 10)
	_side.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_side.offset_left = -206
	_side.offset_right = -16
	_side.offset_top = 16
	add_child(_side)
	var finish := UiKit.button("Bitti", UiKit.GREEN, 26, 60)
	finish.pressed.connect(_on_done)
	_side.add_child(finish)
	_rotate = UiKit.button("Döndür", UiKit.SUN, 22)
	_rotate.pressed.connect(_on_rotate)
	_side.add_child(_rotate)
	_remove = UiKit.button("Çantaya koy", UiKit.SOFT, 22)
	_remove.pressed.connect(_on_remove)
	_side.add_child(_remove)
	_paint = UiKit.button("Evi boya", Color("b48cff"), 22)
	_paint.pressed.connect(func(): paint_requested.emit())
	_side.add_child(_paint)

	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PAPER, 20, 14))
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_left = 16
	_bar.offset_right = -16
	_bar.offset_top = -132
	_bar.offset_bottom = -12
	add_child(_bar)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bar.add_child(scroll)
	_items_row = HBoxContainer.new()
	_items_row.add_theme_constant_override("separation", 10)
	scroll.add_child(_items_row)


func open(which: String) -> void:
	area = which
	_bag_sel = ""
	_selected = -1
	_new_rot = 0.0
	_paint.visible = true
	show()
	_refresh()


func close() -> void:
	_end_drag()
	house.show_ring(area, -1)
	house.show_ghost(area, "", Vector2.ZERO, 0.0)
	hide()


func _refresh() -> void:
	for c in _items_row.get_children():
		c.queue_free()
	var bag := GameSave.bag_for(data, area)
	if bag.is_empty():
		var shop := "Mobilya" if GameSave.shop_area(area) == "ic" else "Bahçe"
		_items_row.add_child(UiKit.label("Çantan boş. %s Mağazası'ndan eşya al!" % shop, 22))
	for entry in bag:
		var id: String = entry[0]
		var b := UiKit.button("%s  x%d" % [Catalog.ITEMS[Catalog.base_id(id)]["ad"], entry[1]], UiKit.SOFT, 22, 72)
		b.custom_minimum_size.x = 150
		# renkli eşyanın düğmesi kendi renginde (aynı eşyanın renkleri ayırt edilsin)
		var tint := Catalog.key_color_of(id)
		if tint.is_empty():
			tint = Catalog.default_color(id)
		var bg := Color.WHITE if tint.is_empty() else Color(tint).lerp(Color.WHITE, 0.55)
		UiKit.style_button(b, bg, UiKit.SUN if id == _bag_sel else UiKit.SOFT)
		b.pressed.connect(_on_bag_pick.bind(id))
		_items_row.add_child(b)
	house.show_ring(area, _selected)
	_rotate.disabled = _selected < 0 and _bag_sel.is_empty()
	_remove.disabled = _selected < 0
	if not _bag_sel.is_empty():
		_hint.text = "%s nereye gitsin? Yere dokun ya da sürükle." % Catalog.ITEMS[Catalog.base_id(_bag_sel)]["ad"]
	elif _selected >= 0:
		_hint.text = "Sürükle ya da gideceği yere dokun"
	else:
		_hint.text = "Aşağıdan bir eşya seç ya da konmuş bir eşyaya dokun"


func _on_bag_pick(id: String) -> void:
	_bag_sel = "" if _bag_sel == id else id
	_selected = -1
	if _bag_sel.is_empty():
		house.show_ghost(area, "", Vector2.ZERO, 0.0)
	_refresh()


func _on_rotate() -> void:
	if not _bag_sel.is_empty():
		_new_rot = wrapf(_new_rot + PI / 2.0, 0.0, TAU)
		return
	if _selected >= 0:
		if GameSave.rotate_item(data, house.pid, area, _selected):
			_changed()
		else:
			_hint.text = "Burada dönemiyor, biraz kaydır"


func _on_remove() -> void:
	if _selected >= 0 and GameSave.pick_up(data, house.pid, area, _selected):
		_selected = -1
		_changed()


func _on_done() -> void:
	close()
	done.emit()


func _changed() -> void:
	GameSave.save(data)
	house.rebuild()
	_refresh()


## Ekranda dokunulan nokta -> alanın zeminindeki yerel nokta (x, z).
func _floor_point(screen: Vector2) -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var origin := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return null
	var t := -origin.y / dir.y
	if t < 0.0:
		return null
	var hit := origin + dir * t
	var local: Vector2 = house.to_local_xz(area, hit)
	var r: Rect2 = GameSave.area_rect(area, house.tip())
	if not r.grow(1.0).has_point(local):
		return null
	return local


func _over_ui(pos: Vector2) -> bool:
	return _bar.get_global_rect().has_point(pos) or _side.get_global_rect().has_point(pos)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	var motion := event as InputEventMouseMotion
	# fareyle (bilgisayarda) basmadan gezinirken hayalet imleci izler
	if motion != null and motion.button_mask == 0 and not _bag_sel.is_empty() and _drag.is_empty():
		var p = _floor_point(motion.position)
		if p != null:
			house.show_ghost(area, _bag_sel, p, _new_rot)
	if drag != null and drag.index == _press_index and not _drag.is_empty():
		_drag_to(drag.position)
		return
	if touch == null:
		return
	if touch.pressed:
		if _press_index != -1 or _over_ui(touch.position):
			return
		_press_pos = touch.position
		_press_index = touch.index
		_start_drag(touch.position)
	elif touch.index == _press_index:
		_press_index = -1
		var tapped := touch.position.distance_to(_press_pos) <= TAP_MOVE
		var was := _drag
		_end_drag()
		if was == "tasi":
			if tapped:
				_refresh()
			else:
				drop_moved(touch.position)
		elif was == "yeni" and not tapped:
			tap(touch.position)
		elif tapped:
			tap(touch.position)


## Parmak bir eşyanın üstüne ya da çantadan eşya seçiliyken yere basınca sürükleme başlar.
func _start_drag(screen: Vector2) -> void:
	var p = _floor_point(screen)
	if p == null:
		return
	if not _bag_sel.is_empty():
		_drag = "yeni"
		house.show_ghost(area, _bag_sel, p, _new_rot)
	else:
		var hit := GameSave.nearest(data, house.pid, area, p, 0.0)
		if hit < 0:
			return
		_drag = "tasi"
		_selected = hit
		house.show_ring(area, _selected)
	_drag_point = p
	if rig != null:
		rig.hold = true


func _drag_to(screen: Vector2) -> void:
	var p = _floor_point(screen)
	if p == null:
		return
	_drag_point = p
	if _drag == "yeni":
		house.show_ghost(area, _bag_sel, p, _new_rot)
	elif _drag == "tasi" and _selected >= 0:
		var it: Dictionary = house.h()[area][_selected]
		house.show_ghost(area, it["id"], p, float(it["rot"]))


func _end_drag() -> void:
	if _drag == "tasi":
		house.show_ghost(area, "", Vector2.ZERO, 0.0)
	_drag = ""
	if rig != null:
		rig.hold = false


## Sürüklenen eşyayı parmağın kalktığı yere bırakır.
func drop_moved(screen: Vector2) -> void:
	var p = _floor_point(screen)
	if p == null:
		p = _drag_point
	if p == null or _selected < 0:
		return
	if GameSave.move(data, house.pid, area, _selected, p):
		_changed()
	else:
		_hint.text = "Oraya sığmıyor, başka yere dokun"


## Ekrandaki bir noktaya dokunma (testlerde de kullanılır).
func tap(screen: Vector2) -> void:
	var p = _floor_point(screen)
	if p == null:
		return
	tap_local(p)


func tap_local(p: Vector2) -> void:
	if not _bag_sel.is_empty():
		var idx := GameSave.place(data, house.pid, area, _bag_sel, p, _new_rot)
		if idx < 0:
			_hint.text = "Oraya sığmıyor, başka yere dokun"
			return
		placed.emit()
		if GameSave.bag_count(data, _bag_sel) <= 0:
			_bag_sel = ""
			house.show_ghost(area, "", Vector2.ZERO, 0.0)
		_selected = -1
		_changed()
		return
	# seçili eşya varken: başka bir eşyanın üstüne dokunduysan o seçilir, yoksa seçili eşya oraya gider
	var near := GameSave.nearest(data, house.pid, area, p, 0.0 if _selected >= 0 else 0.9, _selected)
	if near >= 0:
		_selected = near
		_refresh()
	elif _selected >= 0:
		if GameSave.move(data, house.pid, area, _selected, p):
			_changed()
		else:
			_hint.text = "Oraya sığmıyor, başka yere dokun"
	else:
		_refresh()


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size

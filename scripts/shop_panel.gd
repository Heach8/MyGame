extends Control
## Mağaza ekranı: eşyalar kartlar halinde, her kartta dönen 3B önizleme, adı ve fiyatı.
## Karta dokununca seçilir; renk seçeneği olan eşyada alttan renk seçilir, "Satın al" ile çantaya gider.

signal bought(id: String)
signal closed

const Catalog = preload("res://scripts/catalog.gd")
const GameSave = preload("res://scripts/game_save.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const CARD_SIZE := Vector2(170, 196)

var data: Dictionary  # GameSave verisi (main.gd ile paylaşılır)
var shop := ""

var _title: Label
var _coins: Label
var _grid: GridContainer
var _info: Label
var _buy: Button
var _selected := ""
var _color := ""  # seçili eşyanın seçilen rengi (#rrggbb), renksiz eşyada boş
var _swatch_row: HBoxContainer
var _cards := {}  # id -> {panel, viewport, pivot}


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_STOP  # arkadaki oyuna dokunulmasın

	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.16, 0.27, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_top = 24
	panel.offset_bottom = -24
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	box.add_child(top)
	_title = UiKit.label("Mağaza", 32)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var coin_chip := PanelContainer.new()
	coin_chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SOFT))
	var coin_row := UiKit.coin_row(0, 28)
	_coins = coin_row.get_node("Sayi")
	coin_chip.add_child(coin_row)
	top.add_child(coin_chip)
	var close := UiKit.button("Kapat", UiKit.SOFT, 24)
	close.custom_minimum_size.x = 120
	close.pressed.connect(_on_close)
	top.add_child(close)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	box.add_child(bottom)
	_info = UiKit.label("Bir eşyaya dokun", 22)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(_info)
	_swatch_row = HBoxContainer.new()
	_swatch_row.add_theme_constant_override("separation", 8)
	_swatch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(_swatch_row)
	_buy = UiKit.button("Satın al", UiKit.GREEN, 28, 64)
	_buy.custom_minimum_size.x = 220
	_buy.pressed.connect(_on_buy)
	bottom.add_child(_buy)


func open(shop_id: String) -> void:
	shop = shop_id
	_title.text = Catalog.SHOPS[shop]["ad"]
	for c in _grid.get_children():
		c.queue_free()
	_cards.clear()
	_selected = ""
	_color = ""
	_build_swatches()
	for id in Catalog.shop_items(shop):
		_grid.add_child(_make_card(id))
	_fit_columns()
	show()
	_refresh()


func _make_card(id: String) -> Control:
	var item: Dictionary = Catalog.ITEMS[id]
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_input.bind(id))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	# 3B önizleme: her kartın kendi küçük dünyası var.
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(CARD_SIZE.x - 24, 110)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	holder.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff4e6")
	env.environment.ambient_light_energy = 0.8
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var radius := _show_model(pivot, id, "")
	pivot.rotation.y = -0.6
	var cam := Camera3D.new()
	cam.fov = 35.0
	cam.transform = Transform3D.IDENTITY.looking_at(-Vector3(0, radius * 0.9, radius * 3.0), Vector3.UP)
	cam.position = Vector3(0, radius * 0.9, radius * 3.0)
	vp.add_child(cam)

	var name_label := UiKit.label(str(item["ad"]), 20)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_label)
	var price := UiKit.coin_row(int(item["fiyat"]), 22)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(price)
	_cards[id] = {"panel": card, "viewport": vp, "pivot": pivot, "price": price.get_node("Sayi")}
	return card


## Kartın önizlemesindeki modeli (verilen renkte) koyar; modelin yarıçapını döndürür.
func _show_model(pivot: Node3D, id: String, color: String) -> float:
	for c in pivot.get_children():
		c.queue_free()
	var model := Catalog.make(id, false, color)
	pivot.add_child(model)
	var aabb := _bounds(model)
	model.position = -aabb.get_center()
	return maxf(aabb.size.length() * 0.5, 0.3)


## Seçili eşyanın renk düğmeleri (renk seçeneği yoksa boş).
func _build_swatches() -> void:
	for c in _swatch_row.get_children():
		c.queue_free()
	if _selected.is_empty():
		return
	for hex in Catalog.colors_of(_selected):
		var c := "#" + str(hex)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(52, 52)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.tooltip_text = c
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var st := UiKit.chip_style(Color(c), 26)
			st.set_border_width_all(5 if c == _color else 2)
			st.border_color = UiKit.INK if c == _color else Color(0, 0, 0, 0.18)
			b.add_theme_stylebox_override(state, st)
		b.pressed.connect(pick_color.bind(c))
		_swatch_row.add_child(b)


## Renk seçer ve kartın önizlemesini o renge boyar.
func pick_color(c: String) -> void:
	_color = c
	if _cards.has(_selected):
		_show_model(_cards[_selected]["pivot"], _selected, c)
	_build_swatches()
	_refresh()


func _process(delta: float) -> void:
	if not visible or _selected.is_empty() or not _cards.has(_selected):
		return
	_cards[_selected]["pivot"].rotation.y += delta * 1.2


func _on_card_input(event: InputEvent, id: String) -> void:
	var press: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var touch: bool = event is InputEventScreenTouch and event.pressed
	if press or touch:
		_select(id)


func _select(id: String) -> void:
	if _selected != "" and _cards.has(_selected):
		_cards[_selected]["viewport"].render_target_update_mode = SubViewport.UPDATE_ONCE
	if _selected != id and _cards.has(_selected) and not _color.is_empty():
		_show_model(_cards[_selected]["pivot"], _selected, "")
	_selected = id
	_color = Catalog.default_color(id)
	_cards[id]["viewport"].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_build_swatches()
	_refresh()


func _on_buy() -> void:
	if _selected.is_empty():
		return
	if GameSave.buy(data, _selected, _color):
		bought.emit(_selected)
		var item: Dictionary = Catalog.ITEMS[_selected]
		var where := "Evine girip \"Evi düzenle\" ile koyabilirsin." if item["yer"] == "ic" else "Arsanda \"Bahçeyi düzenle\" ile koyabilirsin."
		_info.text = "%s çantanda! %s" % [item["ad"], where]
		_refresh(false)
	else:
		_info.text = "Altının yetmiyor. Adada parlayan altınları topla!"


func _on_close() -> void:
	hide()
	closed.emit()


func _refresh(update_info: bool = true) -> void:
	_coins.text = str(data.get("coins", 0))
	for id in _cards:
		var card: PanelContainer = _cards[id]["panel"]
		var bg := Color("ffffff") if GameSave.can_afford(data, id) else Color("ece6da")
		var st := UiKit.chip_style(bg, 18)
		st.content_margin_left = 8
		st.content_margin_right = 8
		if id == _selected:
			st.set_border_width_all(5)
			st.border_color = UiKit.SUN
		card.add_theme_stylebox_override("panel", st)
		var price: Label = _cards[id]["price"]
		price.add_theme_color_override("font_color", UiKit.INK if GameSave.can_afford(data, id) else UiKit.RED)
	_buy.disabled = _selected.is_empty() or not GameSave.can_afford(data, _selected)
	if update_info and not _selected.is_empty():
		var item: Dictionary = Catalog.ITEMS[_selected]
		var have := GameSave.bag_count(data, Catalog.make_key(_selected, _color))
		_info.text = "%s  •  %d altın%s%s" % [item["ad"], int(item["fiyat"]), "  •  rengini seç" if not _color.is_empty() else "", ("  •  çantanda %d tane" % have) if have > 0 else ""]
		if not GameSave.can_afford(data, _selected):
			_info.text += "  •  altının yetmiyor"


func _fit_columns() -> void:
	var w := size.x - 80 - 40
	_grid.columns = clampi(int(w / (CARD_SIZE.x + 12)), 2, 8)


func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := _local_xform(node, m)
		var box := t * m.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out


func _local_xform(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	if _grid != null:
		_fit_columns()

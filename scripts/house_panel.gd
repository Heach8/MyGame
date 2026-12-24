extends Control
## Ev tasarım ekranı: önce ev çeşidi (Şirin Ev bedava; büyük evler altınla), sonra dış duvar,
## çatı, iç duvar ve zemin rengi seçilir. İlk açılışta "Evimi kur!" düğmesi evi kurar;
## sonra aynı ekran evi boyamak ve daha büyük eve geçmek için kullanılır.

signal finished

const GameSave = preload("res://scripts/game_save.gd")
const UiKit = preload("res://scripts/ui_kit.gd")
const HouseTypes = preload("res://scripts/house_types.gd")

const ROWS := [
	["wall", "Duvar", GameSave.WALL_COLORS],
	["roof", "Çatı", GameSave.ROOF_COLORS],
	["inner", "İç duvar", GameSave.INNER_COLORS],
	["floor", "Zemin", GameSave.FLOOR_COLORS],
]

var data: Dictionary
var house  # house.gd
var just_built := false  # son "Tamam" evi ilk kez mi kurdu

var _title: Label
var _ok: Button
var _coins: Label
var _swatches := []  # [anahtar, renk, Button]
var _type_buttons := {}  # ev çeşidi -> Button
var _sel_tip := "sirin"


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_right = -16
	panel.offset_top = 16
	panel.offset_bottom = -16
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title = UiKit.label("Evini tasarla", 30)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_coins = UiKit.label("", 22)
	head.add_child(_coins)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	rows.add_child(UiKit.label("Ev seç", 20, UiKit.INK.lerp(Color.WHITE, 0.3)))
	var types := GridContainer.new()
	types.columns = 2
	types.add_theme_constant_override("h_separation", 8)
	types.add_theme_constant_override("v_separation", 8)
	rows.add_child(types)
	for t in HouseTypes.ORDER:
		var tb := UiKit.button("", UiKit.SOFT, 19, 86)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size.x = 150
		tb.pressed.connect(_on_type.bind(t))
		types.add_child(tb)
		_type_buttons[t] = tb
	for row in ROWS:
		rows.add_child(UiKit.label(row[1], 20, UiKit.INK.lerp(Color.WHITE, 0.3)))
		var grid := GridContainer.new()
		grid.columns = 8
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		rows.add_child(grid)
		for c in row[2]:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(52, 52)
			b.pressed.connect(_on_pick.bind(row[0], c))
			grid.add_child(b)
			_swatches.append([row[0], c, b])
	_ok = UiKit.button("Evimi kur!", UiKit.GREEN, 28, 64)
	_ok.pressed.connect(_on_ok)
	box.add_child(_ok)


func open() -> void:
	var built: bool = house.h()["built"]
	_title.text = "Evini boya" if built else "Evini tasarla"
	_sel_tip = str(house.h().get("tip", "sirin"))
	house.preview_tip = _sel_tip
	house.preview = true
	house.rebuild()
	show()
	_refresh()


func _current_tip() -> String:
	return str(house.h().get("tip", "sirin"))


## Seçili evin bedeli: kurulmamışsa fiyatı, kuruluysa büyük eve geçiş farkı.
func _cost() -> int:
	if not house.h()["built"]:
		return int(HouseTypes.info(_sel_tip)["fiyat"])
	return HouseTypes.upgrade_cost(_current_tip(), _sel_tip)


func _on_type(t: String) -> void:
	if house.h()["built"] and t != _current_tip() and not HouseTypes.is_upgrade(_current_tip(), t):
		return
	_sel_tip = t
	house.preview_tip = t
	house.rebuild()
	_refresh()


func _on_pick(key: String, color: String) -> void:
	house.h()[key] = color
	house.rebuild()
	_refresh()


func _on_ok() -> void:
	just_built = not house.h()["built"]
	if just_built:
		if not GameSave.build_house(data, house.pid, _sel_tip):
			return
	elif _sel_tip != _current_tip():
		if not GameSave.upgrade_house(data, house.pid, _sel_tip):
			return
	house.preview = false
	house.preview_tip = ""
	GameSave.save(data)
	house.rebuild()
	hide()
	finished.emit()


func _refresh() -> void:
	var built: bool = house.h()["built"]
	var coins := int(data["coins"])
	_coins.text = "Altının: %d" % coins
	for t in _type_buttons:
		var info := HouseTypes.info(t)
		var b: Button = _type_buttons[t]
		var price := ""
		if built and t == _current_tip():
			price = "Senin evin"
		elif built and not HouseTypes.is_upgrade(_current_tip(), t):
			price = "-"
		elif built:
			price = "+%d altın" % HouseTypes.upgrade_cost(_current_tip(), t)
		else:
			price = "Bedava" if int(info["fiyat"]) == 0 else "%d altın" % int(info["fiyat"])
		b.text = "%s\n%s\n%s" % [info["ad"], info["aciklama"], price]
		b.disabled = built and t != _current_tip() and not HouseTypes.is_upgrade(_current_tip(), t)
		UiKit.style_button(b, Color.WHITE if t != _sel_tip else Color("fff3c4"), UiKit.SUN if t == _sel_tip else UiKit.SOFT)
	var cost := _cost()
	if not built:
		_ok.text = "Evimi kur!" if cost == 0 else "Evimi kur! (%d altın)" % cost
	elif _sel_tip != _current_tip():
		_ok.text = "Evi büyüt (%d altın)" % cost
	else:
		_ok.text = "Tamam"
	if cost > coins:
		_ok.text = "Altının yetmiyor (%d gerekli)" % cost
	_ok.disabled = cost > coins
	for s in _swatches:
		var b: Button = s[2]
		var selected: bool = house.h()[s[0]] == s[1]
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var st := UiKit.chip_style(Color(s[1]), 26)
			st.set_border_width_all(5 if selected else 2)
			st.border_color = UiKit.INK if selected else Color(0, 0, 0, 0.15)
			b.add_theme_stylebox_override(state, st)


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size

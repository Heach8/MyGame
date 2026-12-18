extends Control
## Ev tasarım ekranı: dış duvar, çatı, iç duvar ve zemin rengi seçilir.
## İlk açılışta "Evimi kur!" düğmesi evi kurar; sonra aynı ekran evi boyamak için kullanılır.

signal finished

const GameSave = preload("res://scripts/game_save.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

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
var _swatches := []  # [anahtar, renk, Button]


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
	_title = UiKit.label("Evini tasarla", 30)
	box.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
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
	var built: bool = data["house"]["built"]
	_title.text = "Evini boya" if built else "Evini tasarla"
	_ok.text = "Tamam" if built else "Evimi kur!"
	house.preview = true
	house.rebuild()
	show()
	_refresh()


func _on_pick(key: String, color: String) -> void:
	data["house"][key] = color
	house.rebuild()
	_refresh()


func _on_ok() -> void:
	just_built = not data["house"]["built"]
	data["house"]["built"] = true
	house.preview = false
	GameSave.save(data)
	house.rebuild()
	hide()
	finished.emit()


func _refresh() -> void:
	for s in _swatches:
		var b: Button = s[2]
		var selected: bool = data["house"][s[0]] == s[1]
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var st := UiKit.chip_style(Color(s[1]), 26)
			st.set_border_width_all(5 if selected else 2)
			st.border_color = UiKit.INK if selected else Color(0, 0, 0, 0.15)
			b.add_theme_stylebox_override(state, st)


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size

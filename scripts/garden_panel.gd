extends Control
## Bahçe ekranı iki türlü açılır: "ek" (boş tarlaya hangi tohum ekilecek) ve "pazar"
## (Manav Pazarı'nda ambardaki ürünleri altına satmak).

signal planted(seed_id: String)
signal sold(gold: int)
signal closed

const Garden = preload("res://scripts/garden.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

const PLANT_COLORS := {"havuc": "ff8c42", "lale": "ff5c7a", "domates": "e53935", "aycicegi": "ffcf33", "cilek": "ff2e4d", "karpuz": "3f9a4e"}

var data: Dictionary
var mode := "ek"

var _panel: PanelContainer
var _title: Label
var _coins: Label
var _list: VBoxContainer
var _info: Label
var _sell_all: Button


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.16, 0.27, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	box.add_child(top)
	_title = UiKit.label("", 30)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.chip_style(UiKit.SOFT))
	var coin_row := UiKit.coin_row(0, 26)
	_coins = coin_row.get_node("Sayi")
	chip.add_child(coin_row)
	top.add_child(chip)
	var close := UiKit.button("Kapat", UiKit.SOFT, 24)
	close.custom_minimum_size.x = 120
	close.pressed.connect(_on_close)
	top.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	box.add_child(bottom)
	_info = UiKit.label("", 20)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(_info)
	_sell_all = UiKit.button("Hepsini sat", UiKit.GREEN, 24, 60)
	_sell_all.custom_minimum_size.x = 220
	_sell_all.pressed.connect(_on_sell_all)
	bottom.add_child(_sell_all)
	_fit_screen()


func open(which: String) -> void:
	mode = which
	_title.text = "Ne ekelim?" if mode == "ek" else "Manav Pazarı"
	_info.text = "Tohumu seç, tarlana ekilsin. Sularsan daha çabuk büyür!" if mode == "ek" else "Bahçende yetiştirdiklerini burada satabilirsin."
	_sell_all.visible = mode == "pazar"
	show()
	_refresh()


func _refresh() -> void:
	_coins.text = str(data.get("coins", 0))
	for c in _list.get_children():
		c.queue_free()
	if mode == "ek":
		for id in Garden.PLANTS:
			var p: Dictionary = Garden.PLANTS[id]
			var text := "%s   •   %s   •   %d tane çıkar, tanesi %d altın" % [p["ad"], Garden.time_text(int(p["sure"])), int(p["urun"]), int(p["fiyat"])]
			var b := UiKit.button("Ek (%d altın)" % int(p["tohum"]), UiKit.GREEN, 22, 56)
			b.disabled = int(data["coins"]) < int(p["tohum"])
			b.pressed.connect(func(): planted.emit(id))
			_list.add_child(_row(id, text, b))
		return
	var any := false
	for id in Garden.PLANTS:
		var n := int(data["ambar"].get(id, 0))
		if n <= 0:
			continue
		any = true
		var price := int(Garden.PLANTS[id]["fiyat"])
		var text := "%s  x%d   •   tanesi %d altın" % [Garden.PLANTS[id]["ad"], n, price]
		var b := UiKit.button("Sat (%d altın)" % (n * price), UiKit.SUN, 22, 56)
		b.pressed.connect(_on_sell.bind(id))
		_list.add_child(_row(id, text, b))
	_sell_all.disabled = not any
	if not any:
		var empty := UiKit.label("Ambarın boş. Bahçe Mağazası'ndan \"Ekim tarlası\" al, bahçene koy ve tohum ek. Olunca topla, buraya getir!", 22)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)


func _row(id: String, text: String, b: Button) -> Control:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiKit.chip_style(Color("ffffff"), 16))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var dot := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(PLANT_COLORS.get(id, "6ad08a"))
	st.set_corner_radius_all(18)
	dot.add_theme_stylebox_override("panel", st)
	dot.custom_minimum_size = Vector2(36, 36)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	var l := UiKit.label(text, 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	b.custom_minimum_size.x = 200
	h.add_child(b)
	return row


func _on_sell(id: String) -> void:
	var gold := Garden.sell(data, id, int(data["ambar"].get(id, 0)))
	if gold > 0:
		_info.text = "+%d altın kazandın!" % gold
		sold.emit(gold)
	_refresh()


func _on_sell_all() -> void:
	var gold := Garden.sell_all(data)
	if gold > 0:
		_info.text = "Hepsini sattın: +%d altın!" % gold
		sold.emit(gold)
	_refresh()


func _on_close() -> void:
	hide()
	closed.emit()


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	if _panel != null:
		var w := minf(size.x - 80, 980)
		var h := minf(size.y - 60, 600)
		_panel.position = Vector2((size.x - w) / 2.0, (size.y - h) / 2.0)
		_panel.size = Vector2(w, h)

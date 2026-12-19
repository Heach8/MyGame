extends Control
## Ortada açılan küçük pencere: günlük hediye ya da günün görevleri.
## Hediye: 7 günlük şerit ve "Aç!" düğmesi. Görevler: ada ve lunapark görevleri, iki sütunda.

signal closed

const Rewards = preload("res://scripts/rewards.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

var data: Dictionary
var day := ""
var claimed_amount := 0  # hediye açılınca verilen altın

var _box: VBoxContainer
var _panel: PanelContainer


func _ready() -> void:
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.16, 0.27, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PAPER, 26, 26))
	_panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_box)


func open_gift() -> void:
	_clear()
	var p := Rewards.daily_pending(data, day)
	if p.is_empty():
		return
	_box.add_child(_center(UiKit.label("Günlük hediye!", 36)))
	_box.add_child(_center(UiKit.label("Her gün gel, hediyen büyüsün", 20, UiKit.INK.lerp(Color.WHITE, 0.35))))
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 8)
	var today_i := mini(int(p["gun"]), Rewards.DAILY.size())
	for i in Rewards.DAILY.size():
		var cell := PanelContainer.new()
		var bg := UiKit.SOFT
		if i + 1 < today_i:
			bg = UiKit.GREEN.lerp(Color.WHITE, 0.4)
		var st := UiKit.chip_style(bg, 14)
		st.content_margin_left = 8
		st.content_margin_right = 8
		if i + 1 == today_i:
			st.bg_color = UiKit.SUN
			st.set_border_width_all(4)
			st.border_color = UiKit.INK
		cell.add_theme_stylebox_override("panel", st)
		var v := VBoxContainer.new()
		v.add_child(_center(UiKit.label("%d. gün" % (i + 1), 16)))
		var r := UiKit.coin_row(Rewards.DAILY[i], 18)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(r)
		cell.add_child(v)
		strip.add_child(cell)
	_box.add_child(strip)
	var gift := GiftBox.new()
	gift.custom_minimum_size = Vector2(0, 130)
	_box.add_child(gift)
	var open := UiKit.button("Aç!", UiKit.GREEN, 30, 68)
	open.pressed.connect(func():
		claimed_amount = Rewards.claim_daily(data, day)
		_close())
	_box.add_child(open)
	show()


func open_tasks() -> void:
	_clear()
	Rewards.ensure_tasks(data, day)
	_box.add_child(_center(UiKit.label("Bugünün görevleri", 34)))
	_box.add_child(_center(UiKit.label("Her gün yeni görevler gelir: 3 adada, 3 lunaparkta", 20, UiKit.INK.lerp(Color.WHITE, 0.35))))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	_box.add_child(cols)
	for luna in [false, true]:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 470
		col.add_theme_constant_override("separation", 10)
		cols.add_child(col)
		col.add_child(UiKit.label("Lunapark görevleri" if luna else "Ada görevleri", 26, Color("8c6bd1") if luna else Color("2f8f5b")))
		for t in data["tasks"]["list"]:
			if Rewards.is_luna(t["id"]) == luna:
				col.add_child(_task_card(t))
	var close := UiKit.button("Kapat", UiKit.SUN, 26, 60)
	close.pressed.connect(_close)
	_box.add_child(close)
	show()


func _task_card(t: Dictionary) -> Control:
	var def: Dictionary = Rewards.TASKS[t["id"]]
	var card := PanelContainer.new()
	var st := UiKit.chip_style(UiKit.GREEN.lerp(Color.WHITE, 0.55) if t["bitti"] else Color.WHITE, 18)
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(UiKit.label(def["ad"], 24))
	var bar := ProgressBar.new()
	bar.max_value = int(def["hedef"])
	bar.value = int(t["ilerleme"])
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = UiKit.SOFT
	bg.set_corner_radius_all(8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiKit.GREEN
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	left.add_child(bar)
	row.add_child(left)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_child(UiKit.label("Bitti!" if t["bitti"] else "%d/%d" % [int(t["ilerleme"]), int(def["hedef"])], 22, Color("2f8f5b") if t["bitti"] else UiKit.INK))
	right.add_child(UiKit.coin_row(int(def["odul"]), 22))
	row.add_child(right)
	return card


func _close() -> void:
	hide()
	closed.emit()


func _clear() -> void:
	claimed_amount = 0
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _center(c: Control) -> Control:
	if c is Label:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return c


func _fit_screen() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


## Kurdeleli hediye kutusu çizimi.
class GiftBox:
	extends Control

	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y / 2.0 + 10.0)
		var wob := sin(_t * 6.0) * 0.05
		draw_set_transform(c, wob, Vector2.ONE)
		var body := Rect2(-55, -30, 110, 75)
		draw_rect(body, Color("ff7aa8"))
		draw_rect(Rect2(-63, -50, 126, 24), Color("ff5c93"))
		draw_rect(Rect2(-9, -50, 18, 95), Color("ffcf33"))
		draw_circle(Vector2(-16, -56), 14, Color("ffcf33"))
		draw_circle(Vector2(16, -56), 14, Color("ffcf33"))
		draw_circle(Vector2(0, -52), 8, Color("e0a400"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

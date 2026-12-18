extends RefCounted
## Arayüzde ortak kullanılan renkler, kutu stilleri, düğmeler ve yazılar.
## Düğmeler parmakla rahat basılacak büyüklükte (en az 52 piksel yüksek).

const INK := Color("1f2a44")
const PAPER := Color("fffaf0")
const SUN := Color("ffc23d")
const SOFT := Color("f1e8d6")
const GREEN := Color("6ad08a")
const RED := Color("e35d5b")
const GOLD := Color("ffcf33")


static func panel_style(bg: Color = PAPER, radius: int = 22, pad: int = 20) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad - 4
	style.content_margin_bottom = pad - 4
	style.shadow_color = Color(0.12, 0.16, 0.27, 0.25)
	style.shadow_size = 8
	return style


static func chip_style(bg: Color, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


static func label(text: String, font_px: int, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, bg: Color = SUN, font_px: int = 24, min_h: int = 56) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_px)
	style_button(b, bg)
	return b


static func style_button(b: Button, bg: Color, border: Color = Color(0, 0, 0, 0)) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var st := chip_style(bg.darkened(0.08) if state.contains("pressed") else bg)
		if state == "disabled":
			st.bg_color = bg.lerp(Color(0.85, 0.85, 0.85), 0.6)
		if border.a > 0.0:
			st.set_border_width_all(4)
			st.border_color = border
		b.add_theme_stylebox_override(state, st)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
	b.add_theme_color_override("font_disabled_color", INK.lerp(Color.WHITE, 0.45))


## Altın simgesi + sayı ("● 150" gibi, simge altın renginde bir daire).
static func coin_row(amount: int, font_px: int = 24) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(coin_icon(font_px))
	var l := label(str(amount), font_px)
	l.name = "Sayi"
	row.add_child(l)
	return row


static func coin_icon(font_px: int = 24) -> Control:
	var c := CoinIcon.new()
	c.custom_minimum_size = Vector2(font_px, font_px)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


class CoinIcon:
	extends Control

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		var c := size / 2.0
		draw_circle(c, r, Color("e0a400"))
		draw_circle(c, r * 0.78, Color("ffcf33"))
		draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.22, Color(1, 1, 1, 0.6))

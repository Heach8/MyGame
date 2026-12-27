extends RefCounted
## Avatarın ayarları: seçenek listeleri, varsayılanlar, tablete kaydetme ve okuma.
## Sunucuya ve arkadaşlara giden şey yalnızca bu sözlüktür; fotoğraf asla bunun içinde olmaz.

const SAVE_PATH := "user://avatar.json"
const NAME_MAX := 14

const OPTIONS := {
	"beden": ["kiz", "erkek"],
	"skin": ["#ffe0c4", "#f2c9a5", "#d9a27a", "#a86f4c", "#6f4430"],
	"hair_style": ["kisa", "uzun", "atkuyrugu", "topuz", "ikitopuz", "orgu", "kivircik"],
	"hair": ["#2a1d18", "#5a3825", "#a0612f", "#e8c06a", "#d8483c", "#7b5cd6", "#3fa7d6", "#ff8fc7"],
	"eyes": ["#2b2233", "#6b4226", "#3f8f5a", "#3f73c4"],
	"body": ["#ff7aa8", "#5bb3ff", "#ffc23d", "#6ad08a", "#b48cff", "#ff8c42", "#ffffff", "#2f3b5c"],
	"pants": ["#34426b", "#2a2a35", "#8a5a3b", "#e35d5b", "#6ad08a"],
	"accessory": ["yok", "gozluk", "sapka", "fiyonk", "tac", "kedi_kulak", "cicek_tac", "bere", "kulaklik", "gunes_gozluk"],
	"ust": ["tisort", "uzunkol", "kolsuz"],
	"alt": ["pantolon", "sort", "etek", "elbise"],
	"desen": ["duz", "cizgili", "puantiye", "yildiz", "kalp", "kareli", "kar"],
	"kostum": ["yok", "buyucu_alev", "buyucu_dalga", "buyucu_yaprak", "buyucu_yildiz", "pop_ceket", "grup_tisort", "super_kahraman", "sovalye", "balo_elbise", "astronot"],
}

## Giyim ve Kuaför dükkânında altınla alınan seçenekler. Alınmadıkça avatar ekranında görünmez.
## "tur": hangi ayara ait olduğu.
const STYLE_ITEMS := {
	"tac": {"ad": "Prenses tacı", "tur": "accessory", "fiyat": 80},
	"kedi_kulak": {"ad": "Kedi kulakları", "tur": "accessory", "fiyat": 50},
	"cicek_tac": {"ad": "Çiçek tacı", "tur": "accessory", "fiyat": 45},
	"bere": {"ad": "Ponponlu bere", "tur": "accessory", "fiyat": 40},
	"kulaklik": {"ad": "Kulaklık", "tur": "accessory", "fiyat": 55},
	"gunes_gozluk": {"ad": "Güneş gözlüğü", "tur": "accessory", "fiyat": 35},
	"ikitopuz": {"ad": "İki topuz", "tur": "hair_style", "fiyat": 60},
	"orgu": {"ad": "Uzun örgü", "tur": "hair_style", "fiyat": 70},
	"kivircik": {"ad": "Kıvırcık", "tur": "hair_style", "fiyat": 60},
	"cizgili": {"ad": "Çizgili", "tur": "desen", "fiyat": 30},
	"puantiye": {"ad": "Puantiyeli", "tur": "desen", "fiyat": 30},
	"yildiz": {"ad": "Yıldızlı", "tur": "desen", "fiyat": 40},
	"kalp": {"ad": "Kalpli", "tur": "desen", "fiyat": 40},
	"kareli": {"ad": "Kareli", "tur": "desen", "fiyat": 35},
	"kar": {"ad": "Kar taneli", "tur": "desen", "fiyat": 45},
	# Kostümler (scripts/costumes.gd): hepsi oyuna özgü tasarım, gerçek marka/grup yok.
	# Büyücü okulunun dört kulesi: cüppe, kule armalı atkı, sivri şapka ve asa.
	"buyucu_alev": {"ad": "Alev Kulesi", "tur": "kostum", "fiyat": 120},
	"buyucu_dalga": {"ad": "Dalga Kulesi", "tur": "kostum", "fiyat": 120},
	"buyucu_yaprak": {"ad": "Yaprak Kulesi", "tur": "kostum", "fiyat": 120},
	"buyucu_yildiz": {"ad": "Yıldız Kulesi", "tur": "kostum", "fiyat": 120},
	"pop_ceket": {"ad": "Pop yıldızı", "tur": "kostum", "fiyat": 110},
	"grup_tisort": {"ad": "Parıltı tişörtü", "tur": "kostum", "fiyat": 70},
	"super_kahraman": {"ad": "Kahraman", "tur": "kostum", "fiyat": 120},
	"sovalye": {"ad": "Şövalye", "tur": "kostum", "fiyat": 130},
	"balo_elbise": {"ad": "Balo elbisesi", "tur": "kostum", "fiyat": 130},
	"astronot": {"ad": "Astronot", "tur": "kostum", "fiyat": 150},
}

## Bu alanlarda listedeki renklerin yanında paletten seçilen her renk de geçerlidir.
const COLOR_KEYS := ["skin", "hair", "eyes", "body", "pants"]

const LABELS := {
	"kiz": "Kız",
	"erkek": "Erkek",
	"kisa": "Kısa",
	"uzun": "Uzun",
	"atkuyrugu": "At kuyruğu",
	"topuz": "Topuz",
	"yok": "Yok",
	"gozluk": "Gözlük",
	"sapka": "Şapka",
	"fiyonk": "Fiyonk",
	"tisort": "Tişört",
	"uzunkol": "Uzun kollu",
	"kolsuz": "Kolsuz",
	"pantolon": "Pantolon",
	"sort": "Şort",
	"etek": "Etek",
	"elbise": "Elbise",
	"duz": "Düz",
}


static func defaults() -> Dictionary:
	return {
		"name": "Beren",
		"beden": "kiz",
		"skin": "#f2c9a5",
		"hair_style": "uzun",
		"hair": "#5a3825",
		"eyes": "#2b2233",
		"body": "#ff7aa8",
		"pants": "#34426b",
		"accessory": "yok",
		"ust": "tisort",
		"alt": "pantolon",
		"desen": "duz",
		"kostum": "yok",
	}


## Bir seçenek herkese açık mı (dükkândan alınması gerekmiyor mu)?
static func is_free(value: String) -> bool:
	return not STYLE_ITEMS.has(value)


## Bu ayarda oyuncunun seçebileceği değerler: ücretsizler ve dükkândan alınanlar.
static func available(key: String, owned: Array) -> Array:
	return OPTIONS[key].filter(func(v): return is_free(v) or owned.has(v))


static func label_of(value: String) -> String:
	if STYLE_ITEMS.has(value):
		return str(STYLE_ITEMS[value]["ad"])
	return str(LABELS.get(value, value))


## Kayıtlı avatarı okur. Kayıt yoksa boş sözlük döner (ilk açılış).
static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return sanitize(data)


static func save(look: Dictionary) -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Avatar kaydedilemedi")
		return
	file.store_string(JSON.stringify(sanitize(look)))


## Sadece listedeki değerlere izin verir; bilinmeyen ya da bozuk değerler varsayılana döner.
static func sanitize(raw: Dictionary) -> Dictionary:
	var out := defaults()
	for key in OPTIONS:
		var value := str(raw.get(key, "")).to_lower()
		if OPTIONS[key].has(value) or (COLOR_KEYS.has(key) and is_hex_color(value)):
			out[key] = value
	out["name"] = clean_name(str(raw.get("name", "")))
	return out


## Adı temizler: harf, rakam ve boşluk kalır, en fazla 14 karakter.
## Çok oyunculu aşamada sunucu ayrıca uygunsuz kelime filtresi uygulayacak.
static func clean_name(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text.substr(i, 1)
		if c.to_upper() != c.to_lower() or "0123456789 ".contains(c):
			out += c
	out = out.strip_edges()
	while out.contains("  "):
		out = out.replace("  ", " ")
	if out.length() > NAME_MAX:
		out = out.substr(0, NAME_MAX).strip_edges()
	return out if not out.is_empty() else "Oyuncu"


## "#rrggbb" biçiminde geçerli bir renk mi?
static func is_hex_color(value: String) -> bool:
	if value.length() != 7 or not value.begins_with("#"):
		return false
	for i in range(1, 7):
		if not "0123456789abcdef".contains(value[i]):
			return false
	return true

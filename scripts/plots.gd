extends RefCounted
## Adadaki satılık arsalar: yerleri, yönleri ve konuma göre fiyatları.
## Her arsanın yerel ekseni: -z adanın ortasına bakar (evin kapısı o yöne), +z denize.
## Fiyat konumdan hesaplanır: deniz manzarası, meydana yakınlık, mağazaya/oyuna yakınlık.

const ISLAND_RADIUS := 58.0
const BASE_PRICE := 80

## Fiyatı etkileyen yerler (mağazalar ve balon standı).
const ATTRACTIONS := [Vector2(-19, -3), Vector2(19, 3), Vector2(0, -15)]

## Evlerin içi adadan uzakta, her arsa için ayrı oda.
const ROOM_ORIGIN := Vector3(150, 0, 0)
const ROOM_SPACING := 30.0

## Kıyı halkası: [açı (derece), merkeze uzaklık]. Açı 0 = +z (güney), saat yönünün tersi.
const RING := [
	[30, 48], [60, 38], [90, 48], [120, 38], [150, 48],
	[210, 48], [240, 38], [270, 48], [300, 38], [330, 48],
]


## Bütün arsalar, her zaman aynı sırada: ilk arsa meydana yakın olan küçük arsa.
static func all() -> Array:
	var out := [_make("a1", Vector2(0, 20))]
	for i in RING.size():
		var a := deg_to_rad(float(RING[i][0]))
		var r := float(RING[i][1])
		out.append(_make("a%d" % (i + 2), Vector2(sin(a), cos(a)) * r))
	return out


static func ids() -> Array:
	return all().map(func(p): return p["id"])


static func find(id: String) -> Dictionary:
	for p in all():
		if p["id"] == id:
			return p
	return {}


static func index_of(id: String) -> int:
	return ids().find(id)


## Konuma göre fiyat ve arsanın özellikleri (tabelada yazanlar).
static func price_info(pos: Vector2) -> Dictionary:
	var r := pos.length()
	var tags := []
	var sea := clampf((r - 30.0) / 18.0, 0.0, 1.0)
	var center := clampf(1.0 - r / 50.0, 0.0, 1.0)
	var near := INF
	for a in ATTRACTIONS:
		near = minf(near, pos.distance_to(a))
	var fun := clampf(1.0 - near / 32.0, 0.0, 1.0)
	var price := BASE_PRICE + sea * 250.0 + center * 100.0 + fun * 150.0
	if sea > 0.75:
		tags.append("Deniz kenarı")
	elif sea > 0.3:
		tags.append("Deniz manzaralı")
	if center > 0.5:
		tags.append("Meydana yakın")
	if fun > 0.2:
		tags.append("Mağazaya yakın")
	if tags.is_empty():
		tags.append("Sakin köşe")
	return {"fiyat": int(snappedf(price, 10.0)), "ozellik": tags}


static func _make(id: String, pos: Vector2) -> Dictionary:
	var info := price_info(pos)
	return {
		"id": id,
		"ad": "Arsa %s" % id.substr(1),
		"pos": Vector3(pos.x, 0, pos.y),
		"yaw": atan2(pos.x, pos.y),  # yerel +z dışarı (denize) bakar
		"fiyat": info["fiyat"],
		"ozellik": info["ozellik"],
	}


## Bahçenin (arsanın) yerel -> dünya dönüşümü.
static func garden_xform(id: String) -> Transform3D:
	var p := find(id)
	return Transform3D(Basis(Vector3.UP, float(p["yaw"])), p["pos"])


## Evin içinin yerel -> dünya dönüşümü (her arsanın ayrı odası).
static func room_xform(id: String) -> Transform3D:
	return Transform3D(Basis.IDENTITY, ROOM_ORIGIN + Vector3(ROOM_SPACING * index_of(id), 0, 0))


static func area_xform(id: String, area: String) -> Transform3D:
	return room_xform(id) if area == "ic" else garden_xform(id)

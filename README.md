# Berenin Adası

Beren ve arkadaşlarının birlikte oynayacağı, haritasını ve avatarını çocukların kendisinin yaptığı 3D ada oyunu. Telefon ve tablet için (Android ve iOS), Godot 4.6 ile yapılıyor.

- Ürün planı: https://claude.ai/artifact/MdZZj8uL1YwtcFfgAgTY5N
- İlk web prototipi: `prototype/web/berenin-adasi.html` (tarayıcıda açılır)

## Şu an oyunda neler var

Ekran görüntüleri her derlemede otomatik alınır: GitHub'da `ekran/main` dalı.

**Aşama 2: avatar**

- Gerçekçi karakterler (v0.5.0): MakeHuman'ın CC0 insan modelinden üretilmiş, iskeletli 11-12 yaş çocuk modeli; kız/erkek seçimi, gerçek göz modeli, kirpik, kaş ve dudak, dört saç modeli, tişört, pantolon ve ayakkabı katmanları; doğal yürüyüş, göz kırpma, nefes alma, etrafa bakınma (`scripts/avatar.gd`, model `assets/karakter/`, üretici `tools/karakter/build_character.py`)
- Oyun ilk açıldığında avatar ekranı gelir; sonra sol üstteki **Avatarım** düğmesiyle tekrar açılır
- Renklerde hazır seçeneklerin yanındaki **+** düğmesi renk çemberini açar; ten, saç, göz, tişört ve pantolon için her renk seçilebilir
- Seçenekler: ad, ten rengi, saç modeli (kısa, uzun, at kuyruğu, topuz), saç rengi, göz rengi, tişört, pantolon, aksesuar (gözlük, şapka, fiyonk)
- Karakter seçtikçe canlı değişir; avatar tablette `user://avatar.json` olarak saklanır
- Avatar sadece bu ayarlardan oluşur, fotoğraf içermez (`scripts/avatar_data.gd`)

**Aşama 1: temel oyun**

- Altın (v0.6.0): adada parlayan altınlar toplanır (5 altın), biraz sonra başka yerde yeniden çıkar; yeni oyuncu 150 altınla başlar (`scripts/coins.gd`)
- Mağazalar: **Mobilya Mağazası** (12 eşya: yatak, kanepe, televizyon, akvaryum...) ve **Bahçe Mağazası** (10 eşya: ağaç, salıncak, kaydırak, havuz, çit...). Kapının önüne gelince **Mağazaya gir** düğmesi çıkar; kartlarda dönen 3B önizleme (`scripts/shop_panel.gd`, eşyalar `scripts/catalog.gd`)
- Arsalar ve harita (v0.8.0): 12 satılık arsa var; fiyatı yerine göre değişir (deniz kenarı, meydana, mağazalara ve lunaparka yakınlık; 180–300 altın). Arsada fiyat düğmesi ve tabela çıkar; sol üstteki **Harita** düğmesi adayı yukarıdan gösterir, arsaya dokununca bilgisi, **Satın al** ve **Oraya git** çıkar. Birden çok arsa alınabilir, her arsanın kendi evi, bahçesi ve içi olur (`scripts/plots.gd`, `scripts/map_panel.gd`)
- Ev kurma: satın alınan arsada **Ev kur** ile duvar, çatı, iç duvar ve zemin rengi seçilip ev kurulur. **Evine gir** ile içeri girilir, **Evi düzenle** / **Bahçeyi düzenle** ile çantadaki eşya seçilip yere dokunarak konur; konmuş eşyaya dokunup başka yere taşınır, döndürülür ya da çantaya geri konur (`scripts/house.gd`, `scripts/build_mode.gd`, `scripts/house_panel.gd`)
- Altın kazanma (v0.7.0): **günlük hediye** (art arda gelinen her gün büyür: 20, 30 ... 100 altın), **günlük görevler** (her gün 3 görev: "20 kere zıpla", "Mağazadan bir eşya al" gibi; sol üstte **Görevler** düğmesi) ve lunaparktaki oyunlar (`scripts/rewards.gd`, `scripts/rewards_panel.gd`, `scripts/balloon_game.gd`)
- İki ada ve lunapark (v0.9.0): ana ada çok büyüdü ve kıyısı girintili çıkıntılı oldu. Doğusundaki kemerli köprü lunapark adasına gider. Lunaparkta giriş kapısı, **dönme dolap** ve **atlıkarınca** (binilir, kamera kabine/ata geçer, **İn** ile inilir) ve üç oyun var: **Balon Patlat**, **Köstebek Vur**, **Ördek Avı** (her biri 40–45 saniye, normal hedef 1, altın hedef 3 altın, en çok 80). Her gün 3 ada görevine ek 3 lunapark görevi gelir; kapının yanındaki panoda da yazar. Haritada iki ada, köprü ve **Lunaparka git** düğmesi var (`scripts/islands.gd`, `scripts/lunapark.gd`, `scripts/minigame.gd`, `scripts/balloon_game.gd`, `scripts/mole_game.gd`, `scripts/duck_game.gd`)
- Beren'in ilk geri bildirimleri (v0.10.0): mini oyunlardaki **Çık** düğmesi artık çalışıyor. Oyunlar zorlaştı: aralarda **yasak hedefler** var (Ördek Avı'nda kurbağa, Köstebek Vur'da tavşan, Balon Patlat'ta gri bulut; dokunan 3 puan kaybeder), boşa dokunmak "Iska!" deyip kısa süre atışı durdurur, hedefler zamanla hızlanır, ördekler iki yandan gelir ve ara sıra suya dalar. Atlıkarıncada görüntü atla birlikte iner çıkar. Yürüyüş düzeldi (ayaklar kalçanın altında, diz doğru anda bükülür, basan ayak yere paralel). Yeni kıyafetler: **uzun kollu**, **kolsuz**, **şort**, **etek**, **elbise**; tişörtle pantolon arasında ten görünmesi giderildi. Kıyafetler `tools/karakter/build_character.py` ile üretilir; görsel kontrol için `tests/kiyafet_onizleme.gd` ve `tests/yuruyus_onizleme.gd`.
- Kış ve yeni dükkânlar (v0.11.0): Aralık-Şubat arası adaya **kar** yağar; meydandaki **yılbaşı ağacı** süslenir, üç yerde **kardan adam** yapılır, 31 Aralık akşamından 1 Ocak sabahına gökyüzü kararıp **havai fişekler** patlar. **Hayvan Dostları** dükkânından kedi, köpek ya da tavşan sahiplenilir; mamayla beslenir, Beren'in peşinden gelir ya da evde kalır (hayvan yatağı alınabilir). **Giyim ve Kuaför** dükkânında yeni aksesuarlar (taç, kedi kulağı, çiçek taç, bere, kulaklık, güneş gözlüğü), saç modelleri (iki topuz, örgü, kıvırcık) ve tişört desenleri satılır. Bahçeye **ekim tarlası** konur, tohum ekilir, sulanır, toplanan ürün **Pazar**'da satılır. Kurallar `scripts/seasons.gd`, `pets.gd`, `garden.gd` içinde; görsel kontrol için `tests/yeni_ozellikler.gd` ve `tests/aksesuar_onizleme.gd`.
- Büyük arsalar ve evler (v0.12.0): arsalar **20 x 20 metre** (eskiden 12 x 12). Ev kurarken çeşit seçilir: **Şirin Ev** (tek oda, bedava), **Geniş Ev** (salon + yatak odası, 250 altın), **İki Katlı Ev** (merdivenli, 4 oda, 450 altın), **Büyük Villa** (2 kat, 6 oda, balkonlu, 700 altın). Kurulu ev daha büyüğüne çevrilebilir, yalnız fiyat farkı ödenir, eşyalar yerinde kalır. Merdivenin önünde "Üst kata çık" düğmesi çıkar. Eşya yerleştirme: eşya parmakla sürüklenip bırakılabilir (kamera dönmez), eşyalar duvara tam dayanır (televizyon arkasını duvara verir). Kurallar `scripts/house_types.gd` ve `game_save.gd`; görsel kontrol `tests/ev_onizleme.gd`.
- Görsel iyileştirme ve renkler (v0.13.0): gözlük ve güneş gözlüğü yeniden yapıldı (saplar çerçeveye bağlı, kulağın arkasında kıvrılıyor); şapka, bere, fiyonk, çiçek taç, kedi kulağı ve kulaklık düzeltildi. Mobilya ve bahçe eşyaları yuvarlak kenarlı yeni modellerle (`MapBuilder.rbox`). Mağazada 15 eşyada renk seçeneği var; renk çantada `kanepe@ff7aa8` gibi, konan eşyada `renk` olarak saklanır. Görsel kontrol `tests/gorsel_onizleme.gd`.
- Çarpışan arabalar (v0.15.0, Beren'in fikri): lunapark adasının güneyinde çitle çevrili oval pist. Oyun yokken arabalar kendi kendine tur atıp birbirine tosluyor. Kapıdaki **Araba Yarışı** düğmesiyle oyuncu 3 arabaya karşı 3 tur yarışır: araba kendisi gider, ekranın iki alt köşesindeki ◀ ▶ ile döner; arabalar çarpışınca seker, pistte altınlar toplanır. Ödül: 1. 30, 2. 20, 3. 14, 4. 10 altın + her toplanan altın 2 (en çok 80). Yeni lunapark görevleri: "Araba Yarışı yap", "Araba yarışında birinci ol" (`scripts/race_game.gd`, görsel kontrol `tests/araba_onizleme.gd`)
- Gerçekçi görünüm (v0.16.0): `scripts/visuals.gd` ortak görsel ayarları tutar. AgX ton eşleme, hafif parlama, renk ayarı, hava perspektifli sis, yumuşak iki bölmeli gölge, 4x MSAA. Zemin gölgelendiricisi (çimen/kum/yol/kar) dünya koordinatında iki ölçekli gürültüyle renk ve kabartma verir; deniz dalga normalleri, Fresnel yansıması ve kıyıya yakın turkuaz renkle; adaların çevresinde kıyı köpüğü şeridi var. Ağaç tepeleri yumrulu, rüzgârda sallanan, içi gölgeli yaprak gölgelendiricisiyle; gövdeler kabuk dokulu. Gürültü desenleri oyunda `NoiseTexture2D` ile üretilir; gerçek ayrıntı için `assets/doku/` içinde Poly Haven (CC0) fotoğraf dokuları var (çimen, kum, taş yol, kar, sıva, kiremit, tahta, kabuk; gri ayrıntı + normal, 512 px). `Visuals.surface/wood/painted/plastic/fur` evlere, banklara, köprüye ve lunapark oyunlarına (köstebek, ördek, balon, atlıkarınca) uygulanır.
- Gerçekçi dükkânlar, ürünler ve evler (v0.19.0): 6 yeni Poly Haven dokusu (kumaş, kadife, parke, mermer, tuğla, meşe). `Visuals.textured()` düz renkli `StandardMaterial3D`ye rengi bozmadan doku ve kabartma ekler. Dükkân binaları sıvalı, tuğla kaideli, silmeli, ahşap çerçeveli vitrinli, kumaş tenteli. İçeride parke/mermer zemin, ahşap lambri, meşe kaideler, mermer tezgâh. Eşyalar: ahşap olanlar meşe damarlı, kanepe/yatak/halı kumaş, kaydırak/TV cilalı. Manavda çıtalı tahta kasalar ve tepeleme ürünler (`Visuals.produce_crate`). Evler: sıva, kiremit, taş kaide, tuğla baca, meşe kapı; içeride parke ve lambri.
- Altın, çanta ve ev tablette `user://oyun.json` olarak saklanır; kurallar (satın alma, yerleştirme) `scripts/game_save.gd` içinde, testli
- Ada: çimen, kum, deniz, gökyüzü, güneş ışığı ve gölgeler
- Haritadan yüklenen evler, ağaçlar, çiçekler, banklar, lambalar, havuz (`data/maps/baslangic.json`)
- Beren'in karakteri: yürüme, koşma, zıplama
- Adada dolaşan üç arkadaş (çok oyunculu aşamaya kadar bilgisayar yönetiyor)
- Tablet kontrolleri: sol altta joystick, sağ altta Zıpla düğmesi, ekranı sürükleyince kamera döner, iki parmakla yakınlaşır
- Bilgisayarda: W A S D veya oklar, Boşluk (zıpla), Shift (koş), fare tekerleği (yakınlaş)

## Tablete nasıl yüklenir (Android)

1. GitHub'da bu deponun **Actions** sekmesine girin, en son başarılı **Derleme** çalışmasını açın.
2. Sayfanın altındaki **Artifacts** bölümünden `berenin-adasi-android` dosyasını indirin ve zipten çıkarın.
3. `berenin-adasi.apk` dosyasını tablete gönderin (e-posta, Drive, USB) ve açın. Tablet "bilinmeyen kaynaklardan yüklemeye" izin isteyebilir.
4. Yeni bir sürüm eskisinin üstüne kurulur. Sürüm 0.2.0 öncesi bir APK kuruluysa onu bir kez silin, sonra yenisini kurun (eski sürümler farklı bir anahtarla imzalanıyordu). Kurulu sürüm ekranın sol üstünde yazar.

## Bilgisayarda açmak

1. [Godot 4.6.3](https://godotengine.org/download/archive/4.6.3-stable/) indirin.
2. Godot'da **İçe aktar** deyip bu klasördeki `project.godot` dosyasını seçin.
3. Sağ üstteki ▶ düğmesiyle oyunu başlatın.

## Klasörler

| Klasör | İçinde ne var |
| --- | --- |
| `scenes/` | Oyun sahnesi |
| `scripts/` | Oyunun kodu (GDScript) |
| `data/maps/` | Harita dosyaları; harita kurucu bunları yazacak |
| `prototype/web/` | İlk tarayıcı prototipi |
| `tests/` | Hızlı testler (`godot --headless --path . --script res://tests/test_runner.gd`) |
| `.github/workflows/` | Her değişiklikte otomatik kontrol ve Android derlemesi |

## Haritayı elle değiştirmek

`data/maps/baslangic.json` içindeki her satır bir nesne: `t` türü, `x` ve `z` konumu (metre, ada merkezi 0,0), `rot` dönüş (radyan). Türler: `agac`, `cam`, `ev`, `cicek`, `kaya`, `bank`, `lamba`, `havuz`. Ada yarıçapı 36 metre.

## Google Play

- `export_presets.cfg` içindeki **Google Play** ayarı, Play'e yüklenecek imzalı paketi (AAB, paket adı `com.oyun.adasi`, hedef Android 16 / API 36) üretir. Test APK'sı (`com.berenin.adasi`) ayrı kalır.
- Derleme bu paketi, GitHub'a şu 3 gizli ayar eklendiyse üretir: `PLAY_KEYSTORE_BASE64`, `PLAY_KEYSTORE_PASSWORD`, `PLAY_KEY_ALIAS`. Paket, derlemenin Artifacts bölümünde `berenin-adasi-google-play` adıyla çıkar.
- Gizlilik politikası: [docs/gizlilik-politikasi.md](docs/gizlilik-politikasi.md)

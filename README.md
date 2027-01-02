# Offichat Client

Offichat, nerede durduğunun seni kimin duyduğunu belirlediği sanal bir ofistir. Yanındakilerle konuş,
toplantı odasına girince konuşulanlar odada kalsın. Bu depo Godot 4.4 ile yazılmış istemcidir; sunucu
[Offichat-Server](https://github.com/erkmangelis/Offichat-Server) deposundadır.

## Çalıştırma

1. Sunucuyu başlat (`http://localhost:9000`).
2. Projeyi Godot 4.4 ile aç ve F5'e bas.

Başka bir sunucu için Proje Ayarları'ndaki `offichat/server_url` değerini değiştir ya da komut satırından ver:

```bash
godot --path . -- --server=https://ofis.example.com
```

| Tuş | İş |
| --- | --- |
| WASD, ok tuşları veya fareyle tıklama | Yürü |
| E | En olası iş: otur, kalk, oyunu aç, kapıyı çal, selam ver, kahve al, ofisten çık |
| E basılı | Diğer seçenekler bir çarkta; 1-6 ya da fareyle seç, Esc ile kapat |
| Enter | Sohbete yaz |
| Esc | Açık olanı kapat; açık bir şey yoksa menü |
| 1-6 | Tepki ver |
| M | Seste mikrofonu aç / kapat; bas konuş açıksa konuşmak için basılı tut |
| F3 veya sol üstteki ping | Bağlantı istatistiklerini aç / kapat |
| `/w isim mesaj` veya listede birine tıklama | Fısılda |

## Ofisler

Girişten sonra sokağın açılır (`scenes/street`): üyesi olduğun her ofisin bir kapısı vardır, kapıya tıklayınca karakterin
içeri yürür. Buradan kendi ofisini açar (hazır bir şablondan ya da boş), ofis arar, içeri alınmayı ister ya da davet
kodunu yazarsın. Davet bağlantısı (`/i/KOD`) doğrudan o ofisin davetini açar.

İçerideyken sol üstteki ofis adı menüyü açar: davet et, ofisi yönet (kişiler, istekler, roller, davetler, ofisin ayarları;
`scenes/ui/manage_page.gd`), ofisi düzenle, sokağa çık. Herkes yalnızca rolünün izin verdiğini görür; asıl denetimi sunucu yapar.

Ofis düzenleyicisi (`scenes/editor`) eşyaları, duvarları, zemini ve odaları değiştirir. Kuralları `layout_draft.gd`
içindedir ve sunucudaki `LayoutCheck.cs` ile aynı olmalıdır. Kapı, dış duvar ve sokak değişmez. Kaydedince içeridekiler
ofisten çıkmadan yeni düzeni görür. R seçili eşyayı döndürür, Delete siler, Ctrl+Z geri alır.

Google ile giriş, sunucuda ayarlandıysa görünür (sunucu deposunda `docs/google.md`).

## İki arayüz

Giriş ekranında seçilir, sonra sağ üstteki düğmelerle istediğin an değişir:

- **Oyun içi:** ofiste kendin yürürsün; tek etkileşim tuşu E'dir (`scenes/office/interaction.gd`). Altta tek sıra düğme,
  solda sohbet, sağ üstte canlı harita vardır; haritaya tıklayınca büyür, bir odaya ya da kişiye tıklayınca karakterin
  oraya yürür (`scenes/ui/game_view.gd`, piksel çerçeveler `scenes/ui/game_theme.gd`).
- **Hızlı kullanım:** solda yazı kanalları, odalar (liste ya da kat planı) ve ses düğmeleri, ortada paylaşılan ekran ve
  sohbet, köşede canlı oyun. Bir odaya tıklayınca karakterin yürüyüp oturur, sesli sohbete bağlanırsın; oda kilitliyse
  kapıyı çalar (`scenes/ui/quick_view.gd`, `scenes/office/guide.gd`). Dik tutulan telefonda bunlar sekme olur.

Gelen herkes kapıdan girer. Çıkan kişi kapıya yürüyüp öyle kaybolur; bağlantısı kopan önce birkaç saniye soluk hâlde
bekler ve o sırada dönerse yerinde kalır.

Ekranını paylaşan kişi haritada ve listelerde görünür; oradan izlemeye başlar ya da ayrılırsın. Uzaklaşınca görüntü durur, yaklaşınca kendiliğinden geri gelir.

Oyunun içinde paylaşılan ekran toplantı odasının panosunda asılıdır (`scenes/ui/screen_boards.gd`): tıklayınca büyür, Esc
ile panoya döner. Pano olmayan yerde haritanın altında küçük durur.

Hızlı kullanımda ekran ortada açılır (`scenes/ui/screen_stage.gd`): kimlerin izlediği, ekranın kendi ses düzeyi, büyütme,
ayrı pencere ve tam ekran oradadır. Görüntüyü sayfa çizer, yerini oyun söyler (`web/screen_view.js`). Paylaşan kişi
önizlemesini görür; paylaşırken ekranı, sesi ve görüntü kalitesini değiştirebilir (`scenes/ui/share_dialog.gd`).

### Masalar

Boş bir masanın yanında kart açılır: masa alınır, süslenir, başkasınınkine not bırakılır (`scenes/ui/desk_card.gd`).
Görünüş `model/desk_look.gd`, çizimi `scenes/office/desk_art.gd`, süsleme ekranı ve üç hazır görünüş
`scenes/editor/desk_editor.gd` içindedir. Masaları kimin aldığı ofis ayarlarındaki *Masalar* sekmesindedir
(`scenes/ui/desks_tab.gd`). Yeni bir eşya için adını sunucudaki `Desks.cs`, `DeskLook.THINGS`, `strings.csv` ve
`tools/world_art/desks.py` dosyalarına ekle, sonra `python3 tools/world_art/make.py desks` çalıştır.

### Ofis hayvanı

Ofisin bir kedisi, köpeği ya da tilkisi olabilir. Ne yapacağına sunucu karar verir (`Pet.cs`); istemci onu gösterir
(`model/pet.gd`, `scenes/office/pet_view.gd`), sevdirir ve peşine takar (`scenes/ui/pet_card.gd`). Ofisi düzenleyebilenler
onu ofis ayarlarındaki *Hayvan* sekmesinden seçer (`scenes/ui/pet_tab.gd`). Resimlerini
`python3 tools/world_art/make.py pets` çizer.

## Testler

```bash
godot --headless --import
godot --headless --script res://tests/run_tests.gd
node --test tests/voice.test.js
```

Yeni kopyalanan projede ilk içe aktarma, çeviri dosyaları henüz oluşmadığı için bir kez hata yazar; sorun değildir.

## Yapı

| Klasör | İçinde |
| --- | --- |
| `autoload` | `Settings` (sunucu adresi, oturum), `Session` (giriş), `Offices` (sokak, davetler, ofis ayarları), `Net` (WebSocket), `Office` (ofisin durumu), `Voice` (ses), `Talk` (denenen konuşma biçimleri), `Hands` (taş kağıt makas), `Sounds` (ses efektleri), `PhoneKeyboard` (telefon klavyesi) |
| `model` | Kişi, görünüm, sohbet mesajı, harita ve bağlantı ölçümleri |
| `scenes` | Giriş ekranı, sokak, ofis, düzenleyici ve paneller |
| `web/shell.html` | Tarayıcı sayfası ve telefon klavyesi desteği |
| `web/voice.js`, `web/screen_view.js`, `web/camera_view.js`, `web/vendor` | Tarayıcıda ses, ekran paylaşımı, kamera ve kullandığı LiveKit kütüphanesi (Apache 2.0) |
| `scenes/games`, `autoload/games.gd` | Oyun masaları; kuralları sunucu uygular |
| `web/web_game.js`, `web/games/2048` | Oyun salonundaki hazır oyun: Gabriele Cirulli'nin 2048'i (MIT) |
| `addons/web_page_files` | Web çıktısına `voice.js`, `vendor` ve `games` dosyalarını kopyalayan eklenti |
| `locale/strings.csv` | Türkçe ve İngilizce metinler |
| `assets/fonts` | Figtree ve Jersey 15 (SIL Open Font License) |
| `assets`, `tools/make_art.py` | Küçük görseller (simge, tepki) ve onları çizen betik (Pillow gerekir) |
| `assets/people`, `assets/portraits`, `assets/furniture`, `assets/desks`, `assets/pets`, `assets/shadows`, `assets/room`, `tools/world_art` | Kişiler, portreleri, eşyalar, hayvanlar, gölgeler, zemin ve duvarlar; hepsini çizen betik (NumPy, Pillow ve gcc gerekir) |
| `assets/sounds`, `tools/make_sounds.py` | Ses efektleri ve onları hesaplayan betik (NumPy gerekir); hazır kayıt yoktur |

Sahneler sunucuyla doğrudan konuşmaz: `Net` mesajları alır, `Office` durumu günceller ve sinyal gönderir.

## Ses

Ses, sunucuda açıksa tarayıcıda ve aşağıdaki masaüstü uygulamasında vardır (Godot'nun Windows ve Linux
çıktılarında yoktur); nasıl açıldığı ve çalıştığı sunucu deposundaki
`docs/voice.md` dosyasında. Tarayıcılar gizli sekmede oyunun döngüsünü durdurduğu için ses Godot'un içinde
değil, sayfadaki `web/voice.js` içinde çalışır; böylece başka sekmedeyken de konuşabilirsin. Mikrofon için
sayfa `https` ya da `localhost` olmalıdır. Ekran paylaşımı ve kamera da aynı yoldan gider; telefon tarayıcıları ekran
paylaşamaz ama izleyebilir. Sürüm numarası değişince `web/shell.html` içindeki `?v=` de değişir.

*Seni kim duyar?* düğmesi denenen konuşma biçimlerini açar: fısıltı, bağırma, bütün alan, herkes, kanallar, konuşma
balonu, el kaldırma, oda kilidi. Yöneticiler aynı panelde her birini herkes için açıp kapatır. Kod `autoload/talk.gd`,
`scenes/ui/talk_panel.gd`, `scenes/ui/door_panel.gd` ve `scenes/office/reach_view.gd` içindedir.

## Ses efektleri

Adımlar, kapı, mesajlar, aramalar, tepkiler, oyunlar ve düğmeler ses çıkarır. Hoparlör düğmesi (oyunda Esc
menüsünde, hızlı görünümde sohbetin üstünde) ses düzeyini ve adım, mesaj, düğme seslerini ayarlar. Başkalarının sesleri uzaklaştıkça
kısılır ve özel odanın dışına çıkmaz; *Meşgul* iken mesaj ve giriş çıkış sesleri çalmaz. Ayak sesleri başta
kapalıdır. Hızlı görünümde yalnızca arayüz sesleri (mesaj, arama, mikrofon, kapı çalma, düğme) çalar; oyunun içindeki
sesler (`Sounds.IN_GAME`) susar.

Neyin ne zaman çaldığı `scenes/office/office_sounds.gd` içindedir, çalan ve kısan `autoload/sounds.gd`. Yeni bir ses için
`tools/make_sounds.py` içine bir `save(...)` ekle, betiği çalıştır ve `Sounds.play("ad")` de. Tarayıcı sekmesi arka
plandayken oyun durduğu için efektler de çalmaz; konuşma sürer. Efektler, seste seçtiğin hoparlörden değil
bilgisayarın varsayılan hoparlöründen çıkar.

## Görünüm ve ışık

Haritanın bir karesi 16 birim, görsellerde 32 pikseldir; `scenes/office/pixels.gdshader` pikselleri her büyütmede
keskin tutar. Kişiler ve eşyalar basit katı şekillerden hesaplanır: yeni bir kıyafet, saç ya da hareket için
`tools/world_art/people.py`, yeni bir eşya için `furniture.py` dosyasına birkaç satır ekle ve
`python3 tools/world_art/make.py` çalıştır. Kişi görsellerinde renk yerine malzeme ve ton numarası vardır; renkleri
`model/look.gd` içindeki palet verir. Profil resimleri aynı saç ve eşyalarla yakından çizilir (`portraits.py`);
`model/portrait.gd` parçaları birleştirip boyar.

Gündüz gölgeler en yakın pencereden uzağa düşer; pencerenin yanında belirgin, odanın içinde yumuşaktır
(`window_light.gd`). Bilgisayarın saati boylarını ve hangi yandaki pencerenin daha parlak olduğunu belirler; dışarıda
gölgeler doğrudan güneşe göre döner, yazın günler uzundur (`scenes/office/daylight.gd`). Eşyaların gölgesi `assets/shadows` içindeki şekillerinden (`floor_shadows.gd`), kişilerinki
kendi görüntülerinden çıkar. Pencereler dış duvarlardaki boş yerlere kendiliğinden gelir (`office_windows.gd`). Akşam
lambalar yanar, özel odaların ışığı içeride biri varken açılır (`room_light.gd`). Yanan her lamba ve tavan ışığı da
kendinden uzağa doğru gölge düşürür (`indoor_light.gd`). Başka bir saate bakmak için adresin
sonuna `?hour=18.5` ekle; masaüstünde komut satırına `-- --hour=18.5` yaz.

## Masaüstü uygulaması

`desktop` klasörü, tarayıcıdaki sayfayı kendi penceresinde açan küçük bir Electron uygulamasıdır. Farkı, başka bir
program öndeyken de çalışan bas-konuş tuşudur: tuş ilk açılıştaki pencerede ya da *Offichat > Ayarlar* menüsünde
seçilir, *Bas-konuş* ses ayarlarından açılır. Tuş seçilmediyse uygulama klavyeyi hiç dinlemez.

```
cd desktop
npm install
npm start          # dener
npm test
npm run build      # bu bilgisayar için kurulum dosyası, desktop/dist içine
```

GitHub'da *Actions > Desktop app > Run workflow* Windows, macOS ve Linux dosyalarını birlikte üretir. Bilinmesi gerekenler:

- Uygulama imzalı değildir; Windows ve macOS ilk açılışta uyarır.
- macOS, bas-konuş tuşu için *Erişilebilirlik* izni ister. Linux'ta tuş yalnızca X11'de çalışır, Wayland'de çalışmaz.
- Ekran paylaşırken bilgisayarın sesi gitmez ve alt yazı yoktur; ikisi için tarayıcıyı kullan.
- Sayfa sunucudan geldiği için uygulamayı yalnızca `desktop` değişince yeniden dağıtman gerekir.

## Dışa aktarma

`export_presets.cfg` içinde Web, Windows ve Linux hazırdır. Web çıktısının tamamını (`build/web`,
`vendor` ve `games` klasörleri dahil) sunucunun `Offichat.Api/wwwroot` klasörüne kopyalarsan Offichat tarayıcıdan da açılır.

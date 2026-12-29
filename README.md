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
| E veya koltuğa tıklama | Otur / kalk |
| Enter / Esc | Sohbete yaz / bırak |
| 1-6 | Tepki ver |
| F3 veya sol üstteki ping | Bağlantı istatistiklerini aç / kapat |
| `/w isim mesaj` veya listede birine tıklama | Fısılda |

## Testler

```bash
godot --headless --import
godot --headless --script res://tests/run_tests.gd
```

Yeni kopyalanan projede ilk içe aktarma, çeviri dosyaları henüz oluşmadığı için bir kez hata yazar; sorun değildir.

## Yapı

| Klasör | İçinde |
| --- | --- |
| `autoload` | `Settings` (sunucu adresi, oturum), `Session` (giriş), `Net` (WebSocket), `Office` (ofisin durumu), `PhoneKeyboard` (telefon klavyesi) |
| `model` | Kişi, görünüm, sohbet mesajı, harita ve bağlantı ölçümleri |
| `scenes` | Giriş ekranı, ofis ve paneller |
| `web/shell.html` | Tarayıcı sayfası ve telefon klavyesi desteği |
| `locale/strings.csv` | Türkçe ve İngilizce metinler |
| `assets`, `tools/make_art.py` | Görseller ve onları çizen betik (Pillow gerekir) |

Sahneler sunucuyla doğrudan konuşmaz: `Net` mesajları alır, `Office` durumu günceller ve sinyal gönderir.

## Dışa aktarma

`export_presets.cfg` içinde Web, Windows ve Linux hazırdır. Web çıktısını (`build/web`) sunucunun
`Offichat.Api/wwwroot` klasörüne kopyalarsan Offichat tarayıcıdan da açılır.

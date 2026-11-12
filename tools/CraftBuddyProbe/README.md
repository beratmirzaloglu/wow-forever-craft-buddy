# CraftBuddyProbe (sadece geliştirme)

WoW Forever istemcisinin gerçekte neyi desteklediğini kaydeden küçük bir addon. **Görev P0-2.** Sonuçlar `docs/01-TARGET-CLIENT.md` doğrulama tablosunu doldurmak için kullanılır.

## Kurulum

`tools/CraftBuddyProbe` klasörünü oyunun AddOns klasörüne kopyala:

```
World of Warcraft\_classic_beta_\Interface\AddOns\CraftBuddyProbe\
```

(Çıkıştan sonra klasör adı farklı olabilir.)

veya repo'dan junction ile bağla (kopyalamaya gerek kalmaz):

```powershell
powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1 -Addon CraftBuddyProbe
```

Doğru yapı: `AddOns\CraftBuddyProbe\CraftBuddyProbe.toc`. İç içe klasör (`AddOns\CraftBuddyProbe\CraftBuddyProbe\...`) veya farklı klasör adı (`CraftBuddyProbe-main`) **çalışmaz**.

## `/nprobe` çalışmıyorsa

Girişte sohbette `CraftBuddyProbe loaded. Type /nprobe ...` satırı yoksa addon yüklenmemiştir. Oyunda şunları yaz:

| Komut | Ne söyler |
|---|---|
| `/dump select(4, GetBuildInfo())` | İstemcinin gerçek Interface numarası. 16001 değilse TOC güncellenmeli |
| `/dump C_AddOns.GetAddOnInfo("CraftBuddyProbe")` | 4. değer `loadable`, 5. değer sebep: `MISSING` = klasör yanlış yerde / adı yanlış · `INTERFACE_VERSION` = "out of date" · `DISABLED` = AddOns listesinde kapalı |

- `INTERFACE_VERSION` ise: karakter seçim ekranı → AddOns → **Load out of date AddOns** kutusunu işaretle (ve numarayı Claude oturumuna ilet, TOC'lar güncellensin).
- `MISSING` ise: oyunun gerçekten çalıştırdığı istemci klasörünü kontrol et (`_classic_beta_` dışında bir ad olabilir; Battle.net → oyun ayarları → "Show in Explorer").
- Addon yüklü ama `/nprobe` hata veriyorsa: `/console scriptErrors 1`, `/reload`, çıkan ilk hatayı ilet.

## Adımlar (yaklaşık 10 dakika)

1. Bir başkentte (Stormwind veya Orgrimmar), savaş dışında: `/nprobe`
2. Minimap'teki **dürbün** ikonuna tıkla, menü açıkken: `/run Menu.PrintOpenMenuTags()`. Çıkan tag'i not et.
3. `/nprobe axis` yaz, haritada **yukarı (kuzey)** doğru ~30 yard yürü (koşarak 4–5 saniye; sadece yön önemli), tekrar `/nprobe axis`.
4. `/nprobe font`: açılan pencerede Türkçe karakterler (ğ ş ı İ) kutucuk veya `?` olarak görünüyor mu? Ekran görüntüsü al.
4b. `/nprobe menu`, sonra dürbün menüsünü aç: en alttaki **A** ve **B** satırlarının ekran görüntüsünü al. Tekrar `/nprobe menu` ve `/reload`.
5. Bir **tamirci/satıcı** ile, bir **silah eğitmeni** (Woo Ping, Archibald vb.) ile ve bir **class eğitmeni** ile konuş. Etkileşimler otomatik kaydedilir.
6. Mümkünse farklı class'larla (Warrior, Shaman, Mage) adım 1'i tekrarla.
7. `/reload` yap (dosya diske yazılır).
8. Şu dosyayı repo'ya `tools/probe-results/` altına kopyala:
   ```
   World of Warcraft\_classic_beta_\WTF\Account\<HESAP>\SavedVariables\CraftBuddyProbe.lua
   ```

Sonra Claude oturumunda: "P0-2 sonuçları `tools/probe-results/` altında, doğrulama tablosunu doldur" demen yeterli.

## 2. tur: kalan tek adım (yaklaşık 2 dakika, isteğe bağlı)

2. tur 1. turla birlikte yapıldı (`tools/probe-results/README.md`). Satıcı ve eğitmen olayları çalışıyor, ama eğitmen penceresi açıldığı anda hizmet listesi boş geldi (`TRAINER_SHOW` anında `GetNumTrainerServices()` = 0). Probe artık listeyi 0,5 saniye sonra tekrar okuyor. Bu adım V25'i ve Hanashi'nin hangi silahları öğrettiğini (V31) kapatır; yapılmazsa ADR-015'e göre P9-1'de kapanır. Junction kuruluysa `/reload` yeterli.

1. Orgrimmar'da **Hanashi** (silah ustası) ve **Mirket** (Warlock eğitmeni) ile konuş, eğitmen penceresini **en az 1 saniye açık tut**.
2. `/reload`. Dosyayı kopyalamana gerek yok; Claude okuyabilir (izin verdin).

## Komutlar

| Komut | Ne yapar |
|---|---|
| `/nprobe` | Tam rapor (API varlığı, konum, silah spell'leri, meslekler, yerleşik takip türleri, ilgili C_ fonksiyonları) |
| `/nprobe <etiket>` | Raporu verilen etiketle kaydeder (örn. `/nprobe shaman-orgrimmar`) |
| `/nprobe axis` | Dünya koordinat eksenlerinin yönü (iki aşamalı) |
| `/nprobe font` | Türkçe glif testi penceresi |
| `/nprobe menu` | Dürbün menüsüne iki test satırı ekler/kaldırır: A Blizzard'ın menü fontuyla, B ARIALN ile. Türkçe harfler menüde çiziliyor mu? (ADR-014) |
| `/nprobe clear` | Kayıtlı raporları siler |

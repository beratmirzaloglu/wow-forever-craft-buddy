# 08 · Yol Haritası ve Görevler

> **Nasıl kullanılır:** Sıradaki `[ ]` görevi al. "Bağımlı" sütunundaki görevler bitmiş olmalı. Görev bitince `[x]` yap ve commit'e görev ID'sini yaz (`feat(core): P1-3 event bus`).
> Her görev tek bir oturumda bitirilebilecek büyüklükte tasarlandı.
>
> **Durumlar:** `[ ]` yapılmadı · `[~]` kod ve offline testler tamam, **oyun içi doğrulama bekliyor** (bkz. `09-TESTING.md` §0) · `[x]` bitti. `[~]` bir görev bağımlılık olarak kullanılabilir; oyunda doğrulanınca `[x]` yapılır.
>
> **2026-10-25 (kullanıcı kararı, ADR-036):** bütün oyun içi doğrulamalar (`[~]` satırlar, P12-15, P13-5, P14-9, P15-5, P15b-8, P16-11, P17-7, P18-4 ve P10-1 … P10-3b geçişleri) oyun çıkınca kalabalık bir grupla yapılacak toplu teste bırakıldı ve `[x]` işaretlendi. Kontrol listeleri `09-TESTING.md` §0 ve §3'te duruyor; o testte bulunan hatalar yeni görev olarak buraya girer.

## Strateji: önce dikey dilim

Kullanıcının en çok kullanacağı yüzey dürbün menüsü ve minimap pin'leri. Bu yüzden sıra şöyle:

1. **Çekirdek + veri + konum** (görünmez altyapı)
2. **Tracking + pin'ler + iki modülün mantığı**: ana pencere olmadan bile özellik **çalışır** → **M2 kilometre taşı**
3. **UI kiti + ana pencere + sayfalar**: cila ve derinlik → **M3 = MVP**
4. **Collector + yayın**
5. **Kolaylıklar + kendi yön oku (P11):** 1.0'a sonradan eklendi (2026-10-19, kullanıcı kararı). P10'dan önce yapılır; böylece P10'daki yerelleştirme, performans, taint ve uyumluluk geçişleri bunları da kapsar
6. **Beş yeni özellik (P12):** hızlı yağma, otomatik görev, bilgi çubuğu, eksik bufflar, nameplate görev işareti. 1.0'a eklendi (2026-10-20, kullanıcı kararı), P10'dan önce, küçükten büyüğe

```
P0 ─▶ P1 ─▶ P2 ─▶ P3 ─▶ P4 ─▶ P5 ══▶ M2 (dürbün menüsü çalışıyor)
                                │
                                └─▶ P6 ─▶ P7 ─▶ P8 ══▶ M3 (MVP) ─▶ P11 (Kolaylıklar, yön oku) ─▶ P12 (beş özellik) ─┐
                                                 └─▶ P9 ──────────────────────────────────────────────────────────┴─▶ P10 ══▶ 1.0
```

---

## P0 · Keşif ve iskelet

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P0-1 | Repo kurulumu: `git init`, `.gitignore` (`tools/out/`, `*.bak`), `.editorconfig` (2 boşluk, LF), `LICENSE` (GPL-3.0) | kök | `git status` temiz | — |
| [x] | P0-2 | **CraftBuddyProbe'u Forever'da çalıştır.** `tools/CraftBuddyProbe`'u AddOns'a kopyala, Stormwind/Orgrimmar'da `/nprobe` ve `/nprobe font` çalıştır, SavedVariables dosyasını repo'ya `tools/probe-results/` altına koy. *İki tur işlendi (2026-10-15). Açık kalanlar (V15, V25, V28, V29, V31, V32) ADR-015 ile devredildi* | `docs/01-TARGET-CLIENT.md` | V01–V30 durum sütunu dolu. Kritik maddeler (V02, V07, V09, V13) net | — (**kullanıcı oyunda çalıştırır**) |
| [x] | P0-3 | Addon iskeleti: `CraftBuddy.toc`, `Core/Init.lua`, `Core/Bootstrap.lua` (girişte tek satır "CraftBuddy v0.0.1 yüklendi"), junction kurulumu | `CraftBuddy/` | Oyunda AddOns listesinde CraftBuddy görünür, "out of date" değil, mesaj basılır | P0-1 |
| [x] | P0-4 | Offline test koşucusu: `tests/run.lua` (bağımlılıksız, `describe/it/expect` mini API), `tests/stubs/wow.lua` | `tests/` | `lua5.1 tests/run.lua` örnek testi geçirir | P0-1 |
| [x] | P0-5 | P0-2 sonuçlarına göre dokümanları güncelle: Forever farklı uiMapID, spell ID, menü tag'i kullanıyorsa ilgili tabloları düzelt. *Açık maddeler ADR-015* | `docs/*` | Belirsiz madde kalmadı veya ADR ile kayıt altına alındı | P0-2 |

## P1 · Çekirdek

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P1-1 | `Util`: `SafeCall`, `Upper`/`UpperTR`, `Compare` (Türkçe harf sırası), `FormatNumber` (dile göre ayırıcılar), `FormatCoords`, tablo yardımcıları (`Merge`, `CopyDefaults`) | `Core/Util.lua`, `tests/util_spec.lua` | `UpperTR("silah eğitmeni") == "SİLAH EĞİTMENİ"`; TR `1.234` / EN `1,234`; `Compare("çanta","dağ")` Türkçe'de doğru sıra | P0-4 |
| [x] | P1-2 | `Compat`: `has.*` yoklamaları, sarmalayıcılar, `/craftbuddy debug compat`. *P0-2 1. tur sonuçlarıyla gözden geçirildi: değişiklik gerekmedi* | `Core/Compat.lua` | Eksik API'de Lua hatası yok; debug çıktısı tüm bayrakları listeler | P0-3, P0-5 |
| [x] | P1-3 | `Events` (tek frame) + `Bus` (dahili mesajlar), sahip bazlı abonelik ve toplu iptal | `Core/Events.lua`, `Core/Bus.lua` | Aynı olaya iki dinleyici; biri iptal edilince diğeri çalışmaya devam eder | P1-1 |
| [x] | P1-4 | `DB`: varsayılan birleştirme, `schema` + migration, `Reset()`, `CRAFTBUDDY_SETTINGS_CHANGED` | `Core/DB.lua` | Yeni kurulumda varsayılanlar; olan değerler ezilmez; migration bir kez çalışır | P1-3 |
| [x] | P1-5 | `Locale` (bkz. 11 §5): proxy `L`, `Register`, `L:F` (isimli yer tutucu), `L:P` (çoğul), `L:Term` / `L:Original` (oyun terimleri), `Set` (anında, `CRAFTBUDDY_LANGUAGE_CHANGED`), kısayol isimleri, eksik anahtar uyarısı, `/craftbuddy lang tr\|en` | `Core/Locale.lua`, `Locales/enUS.lua`, `Locales/trTR.lua` | Dil değişince `L.KEY` yeni dili döner; eksik trTR anahtarı enUS gösterir | P1-4 |
| [x] | P1-5b | Sözlüğün tamamını (11 §4) iki dil dosyasına gir + **parite testi** (`tests/locale_spec.lua`: anahtar kümesi ve yer tutucu isimleri aynı, çoğulda `other` zorunlu) | `Locales/*`, `tests/locale_spec.lua` | Test geçer; tek bir eksik anahtar testi kırar | P1-5 |
| [x] | P1-6 | `ModuleManager`: kayıt, yaşam döngüsü, db dilimleri, otomatik abonelik temizliği, etkin/kapalı | `Core/ModuleManager.lua` | Boş bir test modülü açılıp kapatılabilir; kapalıyken olay almaz | P1-4 |
| [x] | P1-7 | `Slash`: `/craftbuddy`, `/craftbuddy debug <compat\|pos\|track\|errors\|perf\|addons\|locale>`, `/craftbuddy lang <tr\|en>`, `/craftbuddy track` (takip menüsünü açar), `/craftbuddy safe [off]`, `/craftbuddy reset`, `/craftbuddy export` (iskelet). `/cbuddy` takma adı sadece boşsa | `Core/Slash.lua` | `/craftbuddy help` tüm komutları seçili dilde listeler; başka addonun slash komutu ezilmez | P1-6 |
| [x] | P1-8 | `Integrations` kaydı (12 §3): `Register`, `PLAYER_LOGIN` + `ADDON_LOADED` ile tespit, ayardan kapatma, `/craftbuddy debug addons`, **güvenli mod** (`/craftbuddy safe`) | `Core/Integrations.lua` | Sahte bir entegrasyon testte tespit edilip kapatılabiliyor; güvenli modda hiçbir kanca kurulmuyor | P1-6 |

## P2 · Veri

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P2-1 | Elle tutulan veri: `Enums`, `WeaponSkills`, `WeaponRules`, `WeaponMasters`, `Professions`. *`tests/data_spec.lua` veriyi 03 tablolarıyla karşılaştırır. V31 (diğer silah eğitmenleri) ve V32 (diğer class'lar) oyunda doğrulanınca `[x]` (ADR-015)* | `Data/*.lua` | `03-DATA.md` tablolarıyla birebir; P0-2 düzeltmeleri uygulanmış | P0-5 |
| [x] | P2-2 | Veri hattı: `questie_loader`, `classify` (+ testler), `patterns`, `manual`, `emit` | `tools/build-data/*` | `classify` testleri: "Warrior Trainer" → `class:WARRIOR`, "Pet Trainer" → yok, "Artisan Alchemist" → `prof:ALCHEMY` + rank | P0-4 |
| [x] | P2-3 | İlk `Generated.lua` üretimi + rapor incelemesi + `manual.lua` düzeltmeleri | `Data/NPCs/Generated.lua` | Build kabul kontrolleri geçer (bkz. 03 §5) | P2-1, P2-2 |
| [x] | P2-4 | `NpcIndex`: üç kaynağı birleştir, indeksleri kur, `removals` uygula | `Services/NpcIndex.lua`, `tests/npcindex_spec.lua` | `byCat["weapon"]` 8 kayıt; override bir generated kaydını genişletir | P2-3 |

## P3 · Konum servisleri

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P3-1 | `Geo`: `Pure.Distance`, `Pure.Bearing`, `Pure.MinimapOffset` (döndürme dahil) + `ToWorld` önbelleği | `Services/Geo.lua`, `tests/geo_spec.lua` | Döndürme formülü testleri (07 §3) geçer | P1-2 |
| [x] | P3-2 | `Position`: ticker, hareket algılama, son bilinen konum, zindan durumu, mesajlar | `Services/Position.lua` | `/craftbuddy debug pos` canlı konum basar; zindanda `live=false` | P3-1, P1-3 |
| [x] | P3-3 | `Player`: class, seviye, fraksiyon (nötr dahil), para, `KnowsSpell`, meslekler | `Services/Player.lua` | Olaylarla güncellenir, `CRAFTBUDDY_PLAYER_CHANGED` yayınlar | P1-2 |
| [x] | P3-4 | `Locator`: sorgu, fraksiyon filtresi, meta exclude, kıta gruplaması, limit. *Oyunda `/craftbuddy debug near` ile kontrol (09 §0 9d); V33 doğrulanınca `[x]`* | `Services/Locator.lua`, `tests/locator_spec.lua` | Testler: Horde Alliance'ı görmez; başka kıta sona | P2-4, P3-1 |
| [x] | P3-5 | `Waypoints`: TomTom / Blizzard / yok, varışta temizleme. *Oyunda `/craftbuddy debug waypoint` ile kontrol (09 §0 9e); V34 doğrulanınca `[x]`* | `Services/Waypoints.lua`, `tests/waypoints_spec.lua` | TomTom'lu ve TomTom'suz kurulumda waypoint kurulur | P3-2 |
| [x] | P3-6 | `Display`: `Subtitle` (kategoriden türetilmiş unvan, 11 §3), `Distance`, `Direction`, terim yardımcıları + testler | `Services/Display.lua`, `tests/display_spec.lua` | TR/EN × terim modu matrisinde doğru metin; "Leather Armor Merchant" gibi açıklayıcı olmayan unvanlar orijinal kalır | P1-5, P2-4 |

## P4 · Tracking ve pin'ler

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P4-1 | `Tracking` servisi: kayıt, durum, birleştirilmiş çözüm planlama, pin tekilleştirme | `Services/Tracking.lua`, `tests/tracking_spec.lua` | Test: aynı NPC iki kaynaktan tek pin | P3-4 |
| [x] | P4-2 | Dürbün menüsü entegrasyonu (yöntem A/B, fallback D). `Build` fonksiyonu P7-4'teki minimap butonu tarafından da kullanılacak şekilde dışa açık. *Oyunda 09 §0 9f; tik → pin kısmı P4-4 ve P5 ile M2'de (P5-4)* | `UI/Integrations/TrackingMenu.lua` | 07 §2 kabul kriterleri | P4-1 |
| [x] | P4-3 | Pin texture'ları (geçici: düz daire + chevron). Kalıcı set P6-1'de. *Oyunda `/craftbuddy debug textures` (09 §0 9g)* | `Media/Textures/`, `tools/textures/` | Oyun texture'ları yükler (yeşil kare yok) | P0-3 |
| [x] | P4-4 | `MinimapPins`: isimsiz katman frame'i, havuz, ofset, kenar oku, döndürme, kare minimap (`GetMinimapShape`), `CraftBuddyTooltip`, tıklama. *Pin üretecek öğeler P5-2/P5-3 ile gelir; oyunda M2 senaryolarıyla (P5-4)* | `UI/Pins/PinPool.lua`, `UI/Pins/MinimapPins.lua` | 07 §3 kabul kriterleri; Questie/GatherMate2 pin'leri yanında sorunsuz | P4-1, P4-3, P3-5 |
| [x] | P4-5 | `WorldMapPins`: data provider + XML template. *Oyunda 09 §0 9j; V35 doğrulanınca `[x]`* | `UI/Pins/WorldMapPins.lua/.xml` | Dünya haritasında doğru konumda pin, tıklama waypoint | P4-4 |

## P5 · Modül mantıkları (pencere olmadan)

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P5-1 | Silah `Logic.lua` (saf) + testler | `Modules/WeaponTrainers/Logic.lua`, `tests/weapons_spec.lua` | 05'teki durum tablosu testleri (Mage, Shaman, Warrior lvl 1/20) | P2-1 |
| [x] | P5-2 | Silah `Module.lua`: olaylar, tracking kaydı, tooltip verisi. *Oyunda 09 §0 9i* | `Modules/WeaponTrainers/Module.lua` | Dürbün menüsünde "Silah eğitmenleri (n)" çalışır | P5-1, P4-2 |
| [x] | P5-3 | Hizmetler `Categories.lua` + `Module.lua`: 4 kategori, meslek çocukları, "senin mesleklerin". *Oyunda 09 §0 9h* | `Modules/Services/*` | Dürbün menüsünde tüm hizmetler ve meslek alt menüsü çalışır | P4-2, P3-3 |
| [x] | P5-4 | **M2 doğrulaması:** 09'daki "Dürbün menüsü" test senaryolarını 2 karakterle (A + H), Türkçe ve İngilizce uygula | — | Tüm senaryolar geçer, BugSack temiz | P5-2, P5-3, P4-4 |

## P6 · UI kiti

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P6-1 | Medya: Inter fontları (OFL lisans dosyasıyla) + texture üretici (`tools/textures/gen.lua`; P4-3'te pin, ring, chevron ile başladı): rounded-8, lock, check, close, gear, logo → 32-bit TGA. *Oyunda 09 §0 9g (V18, V28)* | `Media/`, `tools/textures/` | Tüm texture'lar oyunda keskin, 2'nin kuvveti boyutlarda | P0-3 |
| [x] | P6-2 | `Theme`: token'lar, font objeleri, `Theme.color()`, `Theme.classColor()` + `UI.Text.Set` (dil değişince kayıtlı metinleri yeniden uygular). *Token'lar ve fallback offline testli (`tests/theme_spec.lua`); galeri kısmı P6-6'da, Inter'in oyunda yüklenmesi V28 (09 §0 9g)* | `UI/Theme.lua`, `UI/Text.lua` | 04 §2 ile birebir; fallback font çalışır; `/craftbuddy lang en` sonrası galerideki tüm metinler İngilizce | P6-1, P1-5 |
| [x] | P6-3 | Widget seti 1: Panel, Button, IconButton, Toggle, Badge, SectionHeader. *Durumlar offline testli (`tests/widgets_spec.lua`); görsel kontrol galeride (P6-6)* | `UI/Widgets/*` | Tüm durumlar (hover/pressed/disabled) | P6-2 |
| [x] | P6-4 | Widget seti 2: ListRow, List (ScrollBox + fallback), Card, EmptyState, DirectionArrow. *Satırlar, akordeon ve 500 öğe kendi kaydırıcıyla offline testli (`tests/lists_spec.lua`); ScrollBox yolu, akıcılık ve ikon maskesi oyunda galeride (P6-6, V36)* | `UI/Widgets/*` | 500 satırda akıcı kaydırma; satırlar havuzdan | P6-3 |
| [x] | P6-5 | Widget seti 3: Flyout, Segmented, Dropdown, Slider, Tooltip yardımcısı. *ESC, dışarı tıklama, savaşta klavye ve sürükleyince kaydetme offline testli (`tests/controls_spec.lua`); oyunda galeride (P6-6, V37)* | `UI/Widgets/*` | Flyout ESC ve dışarı tıklama ile kapanır | P6-3 |
| [x] | P6-6 | Widget galerisi: `/craftbuddy debug gallery` (diğer geliştirici araçlarıyla aynı yerde), tüm bileşenleri tüm durumlarıyla gösterir; `/craftbuddy debug textures` artık galerinin Medya bölümünü açar. *Bölümler, donmuş durumlar, dil değişimi ve 500 satır offline testli (`tests/gallery_spec.lua`); mockup karşılaştırması ve `docs/screens/` görüntüleri oyunda (09 §0 9k)* | `UI/Dev/Gallery.lua` (sadece debug) | Mockup ile görsel karşılaştırma yapıldı, ekran görüntüsü `docs/screens/` | P6-4, P6-5 |

## P7 · Ana pencere

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P7-1 | `MainFrame`: header, içerik alanı, footer; sürükle, boyutlandır, ekran içinde tut, ESC, konum/boyut kalıcılığı, açılış animasyonu. *Ayrıca canlı konum çipi, sayfa barındırma (`RegisterPage`, modül `CreatePage`), `settings.hideInCombat`; offline testli (`tests/mainframe_spec.lua`); sürükleme, boyutlandırma ve animasyon oyunda (09 §0 9l, V38)* | `UI/Shell/MainFrame.lua` | 04 §4.5 | P6-4 |
| [x] | P7-2 | `Sidebar`: ModuleManager'dan grup ve öğeler, seçili durum, Ayarlar. *Modül alanları `navKey`, `navIcon`; `CRAFTBUDDY_MODULE_CHANGED`; offline testli (`tests/sidebar_spec.lua`); görünüm oyunda (09 §0 9l)* | `UI/Shell/Sidebar.lua` | Modül kapatılınca sidebar'dan kalkar | P7-1, P1-6 |
| [x] | P7-3 | `SettingsPage`: çekirdek ayarlar + modül şemalarının otomatik çizimi. *Yedi grup + modül kartları, bağlı satırlar, iki tıkla sıfırlama offline testli (`tests/settings_spec.lua`); oyunda 09 §0 9m* | `UI/Shell/SettingsPage.lua` | 04 §4.7 tüm gruplar | P7-2, P6-5 |
| [x] | P7-4 | `MinimapButton` (LibDBIcon varsa onunla, yoksa kendi sürüklenebilir butonu), `DataBroker` başlatıcısı, `AddonCompartment`, `Bindings.xml` (varsayılan tuş **atanmaz**). *Offline testli, sahte LibStub ile (`tests/launchers_spec.lua`); oyunda 09 §0 9n, V20, V39* | `UI/Integrations/*`, `Bindings.xml` | Sol tık aç/kapat, sağ tık hızlı menü, kısayollar çalışır; kısayol isimleri seçili dilde; buton toplayıcı CraftBuddy butonunu topluyor | P7-1, P4-2, P1-8 |
| [x] | P7-5 | `WelcomeDialog`: ilk girişte iki dilli dil seçimi (04 §4.8, 11 §2). *İki gösterim kuralı, ✕, başka yoldan seçim ve ipucu offline testli (`tests/welcome_spec.lua`); oyunda 09 §0 9o* | `UI/Shell/WelcomeDialog.lua` | Yeni kurulumda görünür; seçim kaydedilir ve anında uygulanır; seçilmeden kapatılırsa 11 §2 kuralı | P7-3 |

## P8 · Sayfalar

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P8-1 | Silah sayfası: başlık, akıllı kart, bölümler, akordeon, boş durumlar, toggle senkronu. *`PickBestStop` önce oyuncunun kıtası (Woo Ping kabul kriteri); sayfa modeli ve pencere offline testli (`tests/weaponspage_spec.lua`); oyunda 09 §0 9p* | `Modules/WeaponTrainers/Page.lua` | 05 kabul kriterleri + mockup | P7-2, P5-2 |
| [x] | P8-2 | Hizmetler sayfası: kutucuklar (canlı önizleme), meslek flyout'u, sonuç listesi. *Model ve pencere offline testli, gerçek veriyle (`tests/servicespage_spec.lua`); satırın kısa vurgusu yok; oyunda 09 §0 9q* | `Modules/Services/Page.lua` | 06 kabul kriterleri + mockup | P7-2, P5-3 |
| [x] | P8-3 | **M3 doğrulaması (MVP):** 09'daki tam manuel test listesi, 3 karakter (A Warrior, H Shaman, A Mage), her biri Türkçe ve İngilizce | — | Tüm maddeler geçer | P8-1, P8-2, P7-3, P7-4 |

## P9 · Collector

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P9-1 | Collector servisi: etkileşim olayları, sınıflandırma, secret korumaları, kayıt. *Unvan kalıpları veri hattıyla ortak (`Data/NpcPatterns.lua`, ADR-017); sadece yeniyi kaydeder; offline testli (`tests/collector_spec.lua`); oyunda `/craftbuddy debug collector` ile 09 §0 9r* | `Services/Collector.lua` | Yeni bir tamirciyle konuşunca `learned` kaydı oluşur | P2-4 |
| [x] | P9-2 | NpcIndex'e canlı birleştirme + `CRAFTBUDDY_DATA_UPDATED`. *Tek NPC yeniden birleştirilir (`NpcIndex:Update`, ~0,03 ms), listeler yerinde değişir; Ayarlar → Veri sayısı da dinler. Offline testli (`tests/npcindex_spec.lua`, `tests/collector_spec.lua`: öğrenilen tamirci reload'suz takip sonucunda ve pin'de); oyunda 09 §0 9s* | `Services/NpcIndex.lua` | Öğrenilen NPC reload'suz listede ve pin'de görünür | P9-1 |
| [x] | P9-3 | Dışa aktarma kutusu (`/craftbuddy export`) + Ayarlar → Veri bölümü. *Satırlar birleşik kayıt, sadece veride olmayanlar; satır yazıcısı veri hattıyla ortak (`Data/NpcRows.lua`, ADR-018); yeni `TextArea` widget'ı; yapıştırma offline testli (`tests/export_spec.lua`); oyunda 09 §0 9t* | `UI/Shell/ExportDialog.lua` | Çıktı `ForeverOverrides.lua`'ya yapıştırılıp çalışır | P9-2, P7-3 |

## P11 · Kolaylıklar ve kendi yön oku

> Spesifikasyonlar: `13-FEATURE-CONVENIENCES.md` (otomatik tamir, çöp satışı, Kolaylıklar sayfası) ve `14-FEATURE-NAVIGATION.md` (Nav Pill, CraftBuddy sağlayıcısı). Kararlar: ADR-019, ADR-020. İki kol birbirinden bağımsız: P11-1…P11-6 ve P11-7…P11-8 ayrı oturumlarda paralel yürüyebilir.
> **1.0'ın parçası** (2026-10-19, kullanıcı kararı): P10-1, P10-2, P10-3 ve P10-3b, P11-9'a da bağlıdır.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P11-1 | Compat sarmalayıcıları: tamir (`GetRepairAllCost`, `RepairAllItems`), lonca (`IsInGuild`, `CanGuildBankRepair`, `GetGuildBankWithdrawMoney`, `GetGuildBankMoney`), çanta (`C_Container.*`, satış fiyatı), imleç (`GetCursorInfo`, `ClearCursor`) + modül iskeleti ve `/craftbuddy debug merchant`. *Satış `Compat.SellBagItem` üzerinden: savaşta ve istemci "satıcı açık değil" derken (`C_PlayerInteractionManager.IsInteractingWithNpcOfType`) reddeder. Offline testli (`tests/compat_spec.lua`, `tests/conveniences_spec.lua`); sidebar'da `ARAÇLAR` → `Helpers`/`Kolaylıklar` şimdilik yer tutucu sayfa (P11-6). Oyunda V40–V43, V45 (09 §0 9u, 9v)* | `Core/Compat.lua`, `Modules/Conveniences/Module.lua` | Eksik API'de Lua hatası yok; debug komutu açık satıcıda tamir maliyeti, lonca değerleri ve çöp sayısını yazar | P1-2, P1-6 |
| [x] | P11-2 | Saf mantık: `RepairPlan`, `JunkPlan`, `Summary` + testler. *Ek: `GuildFunds`, `guildTried` (lonca denendi, maliyet kaldı), sebep `no_right`; `JunkPlan` `{ sell, value, unknown, held }` döner; `/craftbuddy debug merchant` artık bu kurallarla plan ve çöp sayısı yazar* | `Modules/Conveniences/Logic.lua`, `tests/conveniences_spec.lua` | 13 §Saf mantık kurallarının hepsi testli (üç kaynak × lonca durumu × para, `-1` sınırsız çekim, listeler, 12 sınırı, bilinmeyen fiyat) | P0-4 |
| [x] | P11-3 | Satıcı akışı: tamir → satış → özet, lonca yetmezse kendi parası, 0,2 sn'lik satış ticker'ı, `MERCHANT_CLOSED`'da durma, Shift ile atlama, tek seferlik ipucu, `/craftbuddy junk …`. *Tamir maliyet düşünce ya da 2 sn sonra onaylanır; kapanışta bekleyen tamir ödenmiş sayılır. Taşınan slot satılmaz, kilitli slot 5 adım beklenir. Liste API'si `M:GetListed` / `M:SetListed` sayfa için hazır. Offline testli, sahte satıcıyla (`tests/conveniences_visit_spec.lua`); oyunda 09 §0 9u, 9v* | `Modules/Conveniences/Module.lua`, `tests/conveniences_visit_spec.lua` | Offline: sahte satıcı + çanta ile tam ziyaret; satıcı kapanınca `UseContainerItem` çağrılmıyor; savaşta ve güvenli modda hiçbir şey yapılmıyor | P11-1, P11-2 |
| [x] | P11-4 | Ortak ayar satırları: `SettingsPage` satır ve kart kurucusunu `UI/Shell/SettingRows.lua`'ya çıkar (kart başlığında anahtar desteğiyle). *`CreateCard` / `LayoutCard` / `CreateRow` / `RefreshRow`; grup `switch = { get, set }` başlığa Toggle koyar, kapalıyken satırlar soluk ve kilitli. Başlık yeri genel: `Card:SetHeaderControl`. `tests/settings_spec.lua` değişmeden geçer, yeni `tests/settingrows_spec.lua`; galeride Kartlar → anahtarlı ayar kartı (oyunda 09 §0 9k)* | `UI/Shell/SettingRows.lua`, `UI/Shell/SettingsPage.lua` | Davranış değişmez; `tests/settings_spec.lua` olduğu gibi geçer | P7-3 |
| [x] | P11-5 | `ItemDropList` widget'ı: bırakma kutusu (`GetCursorInfo` → ekle), eşya satırları (ikon, kalite rengi, ✕), boş durum, eşya önbelleği yüklenince güncelleme; galeriye ekle. *Liste veriyi tutmaz: `onDrop` / `onRemove` sonrası çağıran `SetItems` yapar. Önbellekte olmayan eşya `item 4242`, `ITEM_DATA_LOAD_RESULT` gelince dolar (olay sadece bekleyen varken dinlenir). Kalite rengi oyundan: `Theme.qualityColor`, `Widgets.TextColorRGB`. Offline testli (`tests/itemdroplist_spec.lua`); galeride Listeler → eşya listesi, oyunda V45 (09 §0 9k, 9v)* | `UI/Widgets/ItemDropList.lua`, `UI/Dev/Gallery.lua`, `tests/itemdroplist_spec.lua` | Offline testli; galeride tüm durumlar | P6-4 |
| [x] | P11-6 | Kolaylıklar sayfası: üç kart (Otomatik tamir, Çöpleri otomatik sat, Genel), bağlı satırlar, lonca seçeneklerinin kilidi ve tooltip'i, çakışan addon uyarısı; mockup'a sayfa ekle; 11 §4.4 sözlüğü. *Kart anahtarları özellikleri açar; listeler SettingRows'un yeni `custom` satırında (başlık + `ItemDropList`, kart kapalıyken kilitli). Lonca durumu `PLAYER_GUILD_UPDATE` / `GUILD_ROSTER_UPDATE`, sonradan yüklenen addon `ADDON_LOADED` ile, sadece sayfa görünürken. Güvenli modda Genel kartında satır. Modülün kendi glifi `bolt` (şimşek). Offline testli (`tests/conveniencespage_spec.lua`); mockup 3b; oyunda 09 §0 9u, 9v* | `Modules/Conveniences/Page.lua`, `docs/ui-mockup.html`, `Locales/*` | 13 §Sayfa + mockup; sidebar'da `ARAÇLAR` → `Kolaylıklar`; modül kapatılınca sayfa kalkar | P11-3, P11-4, P11-5, P7-2 |
| [x] | P11-7 | Waypoints: `CRAFTBUDDY_WAYPOINT_CHANGED`, CraftBuddy sağlayıcısı (`TomTom → Blizzard → CraftBuddy → sohbet`), `waypointProvider = "craftbuddy"`, minimap waypoint pin'i (V44 sonucuna göre). *Offline testli (`tests/waypoints_spec.lua`, `tests/minimappins_spec.lua`, `tests/settings_spec.lua`). Mesaja üçüncü argüman `previous` eklendi; CraftBuddy sağlayıcısı sadece dünya koordinatı veren istemcide sırada. Sağlayıcı satırı beş seçenekle segmented'a sığmadığı için dropdown oldu. Minimap pin'i şimdilik sadece CraftBuddy sağlayıcısında; V44 "görünmüyor" derse `MinimapPins.DRAW_FOR_BLIZZARD_WAYPOINT = true`. Oyun testinde (2026-10-20) Blizzard waypoint'i yürüyünce CraftBuddy'den düşüyordu (Nav Pill kayboluyor, işaret minimap'te kalıyordu): sahiplik artık dünya konumuyla ve sadece `USER_WAYPOINT_UPDATED`'de kontrol ediliyor (07 §5, V34)* | `Services/Waypoints.lua`, `UI/Pins/MinimapPins.lua`, `UI/Shell/SettingsPage.lua`, `tests/waypoints_spec.lua` | 14 §Waypoints; yeni sıra kuralları ve mesaj nedenleri testli. *Oyunda V44 (09 §0 9w)* | P3-5, P4-4 |
| [x] | P11-8 | Nav Pill: kapsül, `DirectionArrow` `"hud"` boyutu, varış, sürükleme ve kilit, sağ tık menüsü, `settings.navPill` (Ayarlar → Waypoint). *Offline testli (`tests/navpill_spec.lua`); mockup'ta 3c. Genişlik 260 px (200'de ikinci satır sığmıyordu); güvenli modda gizli; hover'da unvan yok (`Waypoints:Set` NPC taşımıyor). Varış sesi `IG_QUEST_LIST_COMPLETE`, oyunda dinlenecek. Oyunda 09 §0 9w bekliyor* | `UI/Nav/NavPill.lua`, `UI/Widgets/DirectionArrow.lua`, `tests/navpill_spec.lua`, `docs/ui-mockup.html` | 14 kabul kriterlerinin offline kısmı; gizliyken abonelik ve OnUpdate yok | P11-7, P6-4 |
| [x] | P11-9 | **P11 doğrulaması (oyunda):** 09 §0 9u–9w; A + H karakter, loncalı ve loncasız, TR ve EN, TomTom'lu ve TomTom'suz, Scrap veya Leatrix Plus ile bir tur. Sonuçları 01 (V40–V45) ve 12 §4'e işle | — | 13 ve 14 kabul kriterlerinin tamamı; BugSack temiz | P11-6, P11-8 |

## P12 · Beş yeni özellik

> Spesifikasyonlar: `13-FEATURE-CONVENIENCES.md` §Hızlı yağma, `15-FEATURE-QUESTS.md`, `16-FEATURE-INFOBAR.md`, `17-FEATURE-SKILLS.md`. Kararlar: ADR-021, ADR-022, ADR-023. Doğrulanacak: `01-TARGET-CLIENT.md` V46–V53.
> **1.0'ın parçası** (2026-10-20, kullanıcı kararı): P10-1, P10-2, P10-3 ve P10-3b, P12-15'e de bağlıdır. Sıra küçükten büyüğe (kullanıcı kararı); her özellik bitince oyunda denenebilir. Her görev dil dosyalarına dokunduğu için görevler sırayla yapılır.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P12-1 | Dokümanlar: 15, 16, 17 spesifikasyonları, 13'e hızlı yağma, ADR-021…023, V46–V53, 12 §4 satırları, 11 §4.4 terimleri, CLAUDE.md haritası | `docs/*` | Her özelliğin akışı, ayarları, sayfası ve kabul kriterleri yazılı | P11-9 |
| [x] | P12-2 | `UI/Shell/Movable.lua`: sürükleme, kalıcı yer (`CraftBuddyDB.<key>`), kilit, yeri sıfırlama, düzenleme modu (boşken örnek içerik). NavPill'in sürüklemesi buna taşınır. *Kilit `DB:Set` ile yazılır (`CRAFTBUDDY_SETTINGS_CHANGED`); kayıtlı tabloda yer yoksa varsayılan kullanılır; düzenleme savaş başlayınca biter; `mouse = "editing"` iken kilitliyken tıklamalar dünyaya geçer. Örnek içeriği sahibi `onEditing` ile gösterir. Offline testli (`tests/movable_spec.lua`); oyunda Nav Pill sürüklemesi 09 §0 9w ile tekrar* | `UI/Shell/Movable.lua`, `UI/Nav/NavPill.lua`, `tests/movable_spec.lua` | `tests/navpill_spec.lua` değişmeden geçer; Movable offline testli | P11-8 |
| [x] | P12-3 | Hızlı yağma: Compat (yağma, CVar okuma), `Logic.LootPlan`, `LOOT_READY` akışı, Kolaylıklar'a kart, `/craftbuddy debug loot`, mockup 3b. *`LOOT_READY` yoksa `LOOT_OPENED`; boş slotlar (`LootSlotHasItem`) listeye girmez; sayfa `CVAR_UPDATE` ile Auto Loot satırını yeniler; alt başlık artık yağmayı da söyler. Offline testli (`tests/conveniences_spec.lua`, `tests/conveniencespage_spec.lua`); oyunda 09 §0 9u1, V46* | `Modules/Conveniences/*`, `Core/Compat.lua` | 13 §Hızlı yağma kabul kriterlerinin offline kısmı | P11-6 |
| [x] | P12-4 | Görevler modülü ve otomasyon: Compat (gossip, görev penceresi, günlük), `Logic.PickTurnIn/PickAccept/AcceptAction/CompleteAction/RewardAction`, akış, `/craftbuddy debug quests`. *Döngü koruması görev veren başına 30 sn (`M.PICK_MEMORY`), çünkü gossip her görevden sonra kapanıp açılıyor. İstemcinin kendi kabul ettiği görev ayarlardan bağımsız onaylanır. Escort onayında Blizzard'ın `QUEST_ACCEPT` penceresi `StaticPopup_Hide` ile kapanır. Sayfa P12-5'te; şimdilik yer tutucu. Offline testli (`tests/quests_spec.lua`); oyunda 09 §0 9x, V47, V48* | `Modules/Quests/{Logic,Module}.lua`, `tests/quests_spec.lua` | 15 §Otomasyon akışı testli (sahte görev veren, 0/1/3 ödül) | P1-6 |
| [x] | P12-5 | Görevler sayfası: Otomatik kabul, Otomatik teslim, Genel kartları; `quest` glifi; mockup 3d. *Sayfa iskeleti ortak oldu: `UI/Shell/CardPage.lua` (başlık, alt başlık, kartlar, tekerlek, `Listen`/`Unlisten`); Kolaylıklar da buna taşındı, testleri değişmeden geçer. Offline testli (`tests/questspage_spec.lua`); oyunda 09 §0 9x* | `Modules/Quests/Page.lua`, `docs/ui-mockup.html` | 15 §Sayfa (nameplate kartı hariç) | P12-4, P11-4 |
| [x] | P12-6 | Bilgi çubuğu mantık ve frame: `Logic.Durability`, biçimlendiriciler, `NormalizeOrder`, yedi öğe, olaylar, ticker, tooltip, tıklama, sağ tık menüsü. *Öğe glifleri (`coin`, `armor`, `bag`, `signal`, `gauge`, `clock`) burada geldi, sayfanın `bars` glifi P12-8'de. Yer `modules.InfoBar.place`; her öğe sürükleme tutamağı (`Movable:AddDragHandle`). Ek: `Logic.Visible`, `Logic.Move`, `Logic.ClampScale`; `M:SetShown`, `M:MoveElement`; `/craftbuddy debug infobar`. Sayfa P12-8'de; o zamana kadar çubuk açılamaz. Offline testli (`tests/infobar_spec.lua`)* | `Modules/InfoBar/{Logic,Module,Bar}.lua`, `tests/infobar_spec.lua` | 16 §Öğeler ve §Çubuk offline testli | P12-2 |
| [x] | P12-7 | `SortableList` widget'ı (anahtar + ikon + ad + ▲▼), galeri. *▲▼ `edge-arrow` glifi (▼ döndürülmüş); widget veri tutmaz, çağıran `SetEntries` yapar. Offline testli (`tests/sortablelist_spec.lua`); galeride Listeler → sıralanabilir liste (09 §0 9k)* | `UI/Widgets/SortableList.lua` | Offline testli; galeride tüm durumlar | P6-4 |
| [x] | P12-8 | Bilgi çubuğu sayfası: Çubuk, Öğeler, Öğe seçenekleri; `bars` ve öğe glifleri; mockup 3e. *SettingRows kartlarına `locked()` eklendi: Öğeler ve Öğe seçenekleri kartları çubuk kapalıyken soluk. Mockup'ta çubuğun iki hali (normal; düşük dayanıklılık ve yüksek ping). Offline testli (`tests/infobarpage_spec.lua`); oyunda 09 §0 9z, V51* | `Modules/InfoBar/Page.lua` | 16 §Sayfa | P12-6, P12-7 |
| [x] | P12-9 | `Data/Buffs.lua`: 9 class, kendi/grup/silah grupları, tüm rank ID'leri. *Classic ID'leri; `off = true` duruma bağlı bufflar (Thorns, Righteous Fury, Battle Shout …) varsayılan kapalı. Rogue poison'ı Poisons becerisiyle (2842) "bilinir". Offline testli (`tests/buffs_data_spec.lua`); oyunda V52* | `Data/Buffs.lua`, `tests/buffs_data_spec.lua` | 17 §Veri testleri | P2-1 |
| [x] | P12-10 | Eksik buff mantığı, modül ve gösterim: `Logic.Missing`, aura/grup/silah taraması, savaş ve gizleme kuralları, ikon sırası (Movable), `/craftbuddy debug buffs`, `/craftbuddy buffs`. *Seçimler karakter başına `choices["self:ID"]`; ikonlar `IconTile`, bitmek üzere olanın kenarı `warning`. Gizli (secret) auralarda son liste kalır. Yer `modules.Skills.place`. Sayfa P12-11'de; o zamana kadar açılamaz. Offline testli (`tests/skills_spec.lua`)* | `Modules/Skills/{Logic,Module,Display}.lua`, `tests/skills_spec.lua` | 17 §Mantık, §Modül, §Gösterim offline testli | P12-2, P12-9 |
| [x] | P12-11 | Yetenekler sayfası: `ItemDropList`'e büyü desteği, SettingRows satır ikonu, beş kart; `spark` glifi; mockup 3f. *SettingRows satırlarına `icon()` ve çevrilmeyen `label()`; buff satırının adı oyuncunun bildiği büyülerin adları ("Frost Armor / Ice Armor"), ikonu son öğrenilenin. Genel kartında "sadece hatırlatır" satırı. Galerideki eşya listesi de büyü alır (V53). Offline testli (`tests/skillspage_spec.lua`); oyunda 09 §0 9z2, V52, V53* | `Modules/Skills/Page.lua`, `UI/Widgets/ItemDropList.lua` | 17 §Sayfa | P12-10 |
| [x] | P12-12 | Görev verisi: veri hattına QuestieDB görev tablosu (öldürme, kill credit, eşya → `npcDrops`), `Data/Quests/Generated.lua`, boyut raporu. *Ayrı giriş noktası `build-quests.lua`, saf kısmı `questtargets.lua`. NPC başına paketli string ("783a 7A"). 40'tan fazla NPC'den düşen eşya hedefi atlanır (122 eşya). İlk derleme: 1926 görev, 3487 NPC, 160 KB, ~2 ms. Offline testli (`tests/questtargets_spec.lua`, gerçek QuestieDB satırlarıyla); hedef sırası oyunda V49* | `tools/build-data/*`, `Data/Quests/Generated.lua` | Dosya < 300 KB, yükleme < 20 ms; gerçek QuestieDB satırıyla test | P2-2 |
| [x] | P12-13 | Nameplate işaretleri: `Services/QuestLog.lua`, `Logic.MarkerFor`, `UI/Nameplates/Markers.lua`, modül bağlantısı. *Modül tarafı `Modules/Quests/Marks.lua`; nameplate'ler `nameplate1…40` unit'lerinden taranır (Blizzard frame'i sadece çapa için okunur). Renk token'ları `quest.kill` (altın), `quest.loot` (yeşil). `/craftbuddy debug quests <npcID>` verideki hedefleri ve şu anki işareti yazar. Offline testli (`tests/questmarks_spec.lua`); sayfa kartı P12-14'te, oyunda V49, V50* | `Services/QuestLog.lua`, `UI/Nameplates/Markers.lua`, `Modules/Quests/*` | 15 §Nameplate offline testli (sahte nameplate, secret GUID) | P12-4, P12-12 |
| [x] | P12-14 | Görevler sayfasına nameplate kartı; `bag` glifi; mockup'a nameplate görünümü. *`bag` glifi P12-6'da geldi. Kart: öldürme, yağma, kalan sayı, konum (sol/sağ/üst), boyut (12–24), Questie uyarısı. Mockup 3d'de üç nameplate örneği. Offline testli (`tests/questspage_spec.lua`); oyunda 09 §0 9y, V49, V50* | `Modules/Quests/Page.lua`, `docs/ui-mockup.html` | 15 §Sayfa tamamı | P12-5, P12-13 |
| [x] | P12-15 | **P12 doğrulaması (oyunda):** 09 §0'daki P12 maddeleri; A + H karakter, TR ve EN, Questie ve Leatrix Plus ile bir tur. Sonuçları 01 (V46–V53) ve 12 §4'e işle | — | 13 §Hızlı yağma, 15, 16, 17 kabul kriterlerinin tamamı; BugSack temiz | P12-3, P12-5, P12-8, P12-11, P12-14 |

## P13 · Oyun içi geri bildirim (2026-10-23)

> Kullanıcının oyunda gördükleri ve istedikleri. Kararlar: ADR-024, ADR-025. Doğrulanacak: `01-TARGET-CLIENT.md` V54–V56. Hepsi hafif kalır: olay tabanlı, kapalı özellik hiçbir şey dinlemez (kullanıcı: "performansı sakın atlama").

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P13-1 | Para metni: Forever'da `GetCoinTextureString` yok, Bilgi çubuğu 1g 32b'yi `132 bakır` gösterdi. `Compat.CoinText` önce istemciyi, sonra `C_CurrencyInfo`'yu dener, yoksa `Util.FormatMoney` ile coin ikonlu metni kendisi yazar; `MONEY_COPPER` kalktı. *Offline testli (`tests/util_spec.lua`, `tests/compat_spec.lua`); oyunda V54* | `Core/{Util,Compat}.lua` | Bilgi çubuğu, Kolaylıklar özeti, Silahlar sayfası ve `/craftbuddy debug player` altın/gümüş/bakır ikonlu | P12-8 |
| [x] | P13-2 | Nameplate işaret mesafesi: varsayılan 8 px (eskiden 4), Görevler kartında `Mesafe` 0–24 px. *EllesmereUI'nin barı plate'ten 6 px geniş; kılıç bara yapışıyordu. Offline testli (`tests/questmarks_spec.lua`, `tests/questspage_spec.lua`); oyunda 09 §0 9y2* | `UI/Nameplates/Markers.lua`, `Modules/Quests/*` | Kılıç barın kenarına değmez; ayar anında uygulanır | P12-14 |
| [x] | P13-3 | Turuncu can barı (ADR-024): görev hedefinin Blizzard can barı `quest.tint`; tek `hooksecurefunc`, tagged yaratık gri kalır, işaret kalkınca renk geri; başka addon nameplate çiziyorsa sayfada satır. *Offline testli (`tests/questmarks_spec.lua`, `tests/questspage_spec.lua`); oyunda 09 §0 9y2, V55* | `UI/Nameplates/Markers.lua`, `UI/Theme.lua`, `Modules/Quests/*` | 15 §Turuncu can barı; taint kaydı temiz | P13-2 |
| [x] | P13-4 | Arayüz modülü (ADR-025): çanta çubuğu ve mikro menü `Görünür` / `Fare üstünde` / `Gizli`; sadece alpha ve fare, fare `OnEnter` kancası ve imleç üstündeyken 0,2 sn ticker; Edit Mode'da hepsi görünür; `layout` glifi; `/craftbuddy debug interface`. *Mikro menüde önce `MicroMenu` (konteyner LFG gözünü de taşır). Offline testli (`tests/interface_spec.lua`); oyunda 09 §0 9z3, V56* | `Modules/Interface/*`, `Core/Compat.lua`, `tools/textures/textures.lua` | 18 §Kabul kriterleri | P12-8 |
| [x] | P13-5 | **P13 doğrulaması (oyunda):** 09 §0 9y2, 9z3 ve P13 maddeleri; düz Blizzard arayüzüyle (kurulu UI addonları kapalı; uyumluluk turu P10-3b'de). Sonuçları 01 (V54–V56) ve 12 §4'e işle | — | P13 kabul kriterleri; BugSack ve taint kaydı temiz | P13-1 … P13-4 |

## P14 · On addon yerine tek addon (2026-10-23)

> Kullanıcı kararları: hasar sayacı yok, tehdit sayacı oyundaki hasar sayacının görünümünde; önerilerden eğitmen hatırlatıcısı, "git" bildirimi, yeni hizmet kategorileri, Bilgi çubuğu öğeleri, Arayüz parçaları, görev ödülü vurgusu ve posta "hepsini al"; her şey ayarlardan açılıp kapanır. Hepsi hafif (olay tabanlı). Kararlar: ADR-026, ADR-027. Doğrulanacak: V57–V62. Mockup: §3g, §3h. Sıradaki büyük iş (kullanıcıyla konuşulacak): gear advisor (P15).

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P14-1 | Tehdit modülü (ADR-026): oyundaki hasar sayacının atlas'larıyla sayaç, sınıf renkli barlar, oyuncunun satırı hep görünür, aggro uyarısı (renk + bir kez ses), hedefin hedefi, önizleme, `target` glifi, `/craftbuddy debug threat`. *Offline testli (`tests/threat_spec.lua`); oyunda 09 §0 9z4, V57* | `Modules/Threat/*`, `Core/Compat.lua`, `UI/Theme.lua` | 19 §Kabul kriterleri | P12-2 |
| [x] | P14-2 | Hatırlatmalar ve `Toast` widget'ı: seviye atlayınca sınıf eğitmeninin yeni büyüleri (son ziyaretteki liste, yoksa çift seviyeler), meslek rütbe adımı, düşük dayanıklılık, dolu çanta; en yakın NPC ve Yön düğmesi; savaşta bekler, zindanda dayanıklılık/çanta yok; her biri Ayarlar → Hizmetler'de. *Offline testli (`tests/reminders_spec.lua`); galeride "Bildirim göster"; oyunda 09 §0 9z5, V59* | `UI/Widgets/Toast.lua`, `Modules/Services/{Logic,Reminders}.lua`, `Data/Professions.lua` | 06 §Hatırlatmalar | P14-3 |
| [x] | P14-3 | Yeni hizmet kategorileri: uçuş ustası, bankacı, hancı, ahır ustası (npcFlags), mühimmat, reagent, zehir satıcısı (satılan eşya, yoksa unvan). Sınıf filtresi ve kategori başına anahtar (Ayarlar → Hizmetler), uzun menü etiketleri, kayan kutucuk sütunu. *Veri: QuestieDB 1.0.6'dan yeniden üretildi (1361 NPC, 135 KB). Offline testli (`tests/classify_spec.lua`, `tests/services_spec.lua`, `tests/servicespage_spec.lua`); oyunda V58* | `tools/build-data/*`, `Data/NpcPatterns.lua`, `Data/NPCs/Generated.lua`, `Modules/Services/*` | 06 §Kategori tanımları; veri hattı kabul kontrolleri geçer | P2-2 |
| [x] | P14-4 | Bilgi çubuğuna üç öğe: tecrübe (yüzde + dinlenmiş, saatte XP, seviyeye kalan süre), sınıf malzemesi (avcıda ok/kurşun, diğerlerinde reagent), Hearthstone bekleme süresi ve bağlı yer; `star`, `flask`, `home` glifleri; `Tecrübe gösterimi` ayarı. *Offline testli (`tests/infobar_spec.lua`, `tests/infobarpage_spec.lua`); oyunda 09 §0 9z6, V60* | `Modules/InfoBar/*`, `Core/Compat.lua` | 16 §Öğeler | P12-8 |
| [x] | P14-5 | Arayüz sayfasına XP/itibar çubuğu, görev takipçisi, Minimap kartında yakınlaştırma, saat ve takvim düğmeleri; yeni mod `Savaşta gizli`; parçalar birden çok frame olabilir; mod seçimi açılır listeyle. *Offline testli (`tests/interface_spec.lua`); oyunda 09 §0 9z7, V56* | `Modules/Interface/*` | 18 §Parçalar, §Modlar | P13-4 |
| [x] | P14-6 | Görev ödülü işareti (ADR-027): seçmeli ödüllerde en değerlisine altın para; görev penceresi ve günlüğü; önbellek bekleme; Görevler sayfasında `Görev ödülleri` kartı, Pawn ve EllesmereUI satırları. *Offline testli (`tests/questrewards_spec.lua`); oyunda 09 §0 9z8, V61* | `Modules/Quests/{Logic,Rewards,Page}.lua` | 15 §Ödül işareti | P12-5 |
| [x] | P14-7 | Posta kutusu "Hepsini al": gelen kutusunda CraftBuddy düğmesi (Durdur), altın ve eşya ya da sadece altın, kapıda ödeme hiç açılmaz, dolu çantada durur, isteğe bağlı otomatik alma (Shift atlar), sohbet özeti; Kolaylıklar'da kart. *Oyunun kendi `Open All` düğmesi de var (V62'de bakılır); CraftBuddy'ninki sadece altın seçeneği ve özetle ayrışır. Offline testli (`tests/mail_spec.lua`); oyunda 09 §0 9z9* | `Modules/Conveniences/{Logic,Mail,Page}.lua`, `Core/Compat.lua` | 13 §Posta | P11-6 |
| [x] | P14-9 | **P14 doğrulaması (oyunda):** 09 §0 9z4–9z9; A + H, TR ve EN, düz Blizzard arayüzüyle (kurulu UI addonları kapalı; uyumluluk turu P10-3b'de). Sonuçları 01 (V57–V62) ve 12 §4'e işle | — | P14 kabul kriterleri; BugSack ve taint kaydı temiz | P14-1 … P14-7 |

## P15 · Gear advisor (2026-10-23)

> Kullanıcı kararı: CraftBuddy kendi seviye atlama ve uzmanlık ağırlıklarını taşır, Pawn ölçek metinleri içe aktarılır. Spesifikasyon: `20-FEATURE-GEAR.md`. Karar: ADR-028. Doğrulanacak: V63.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P15-1 | Ağırlıklar ve saf hesap: `Data/StatWeights.lua` (9 sınıf × 4 ölçek), `Logic` (stat eşleme, puan, neyin yerine, kullanılabilirlik, aktif ölçek, Pawn metni okuma/yazma), Compat okuyucuları. *Offline testli (`tests/gear_spec.lua`)* | `Data/StatWeights.lua`, `Modules/Gear/Logic.lua`, `Core/Compat.lua` | 20 §Ağırlıklar, §Hesap | P2-1 |
| [x] | P15-2 | Modül ve tooltip: ölçek listesi, önbellek ve sürüm, `Evaluate`/`IsUpgrade`, tooltip satırları (`TooltipDataProcessor`), `/craftbuddy debug gear`. *Offline testli (`tests/gearmodule_spec.lua`); oyunda 09 §0 9z10, V63* | `Modules/Gear/{Module,Tooltip}.lua` | 20 §Modül, §Tooltip | P15-1 |
| [x] | P15-3 | Yükseltme okları: Blizzard çantası, satıcı, görev ödülleri; `upgrade` glifi, `gear.up`/`gear.down` token'ları. *Offline testli (`tests/gearmodule_spec.lua`)* | `Modules/Gear/Arrows.lua`, `UI/Theme.lua`, `tools/textures/textures.lua` | 20 §Oklar | P15-2 |
| [x] | P15-4 | Ekipman sayfası: ölçek seçimi, tooltip ve ok ayarları, Pawn metni gösterme/içe aktarma/silme. *Offline testli (`tests/gearmodule_spec.lua`)* | `Modules/Gear/Page.lua` | 20 §Sayfa | P15-2 |
| [x] | P15-5 | **P15 doğrulaması (oyunda):** 09 §0 9z10; her sınıftan bir karakterle tooltip yüzdeleri mantıklı mı (ağırlıklar oyunda ayarlanır); Pawn'a gidip gelen metin; taint kaydı temiz. Sonuçları 01 (V63) ve 12 §4'e işle | — | 20 §Kabul kriterleri | P15-1 … P15-4 |

## P15b · Oyun testi geri bildirimi (2026-10-23)

> Kullanıcının oyunda bulduğu yedi nokta. Kararlar: ADR-029 (diğer yaratıklar), ADR-030 (Oyun Seçenekleri girişi). Doğrulanacak: V34, V56, V63, V64, V65.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P15b-1 | Pencere kısalınca `Settings` ve çizgisi menü öğelerinin üstüne biniyordu: pencerenin en küçük yüksekliği artık kenar çubuğunun listesinden (`Sidebar:NeededHeight`, `MainFrame:FitSidebar`). *Offline testli (`tests/sidebar_spec.lua`, `tests/mainframe_spec.lua`)* | `UI/Shell/{Sidebar,MainFrame}.lua` | 09 §0 9z13 | — |
| [x] | P15b-2 | Görev takipçisi "üzerine gelince" modunda hiç geri gelmiyordu: girişten sonra eklenen modüller ve görev blokları `AddModule`/`AddBlock` ile izlenip kancalanıyor; gizli modda faresi alınıyor. *Offline testli (`tests/interface_spec.lua`)* | `Modules/Interface/Bars.lua` | 09 §0 9z3, V56 | — |
| [x] | P15b-3 | Sadece zırh veren eşya yükseltme sayılmıyordu: her ölçekte zırh ağırlığı; zırh satırı tooltip'ten de okunuyor. Silah DPS deseni hiç eşleşmiyordu (`Compat.TemplatePattern`). *Offline testli (`tests/gear_spec.lua`, `tests/gearmodule_spec.lua`)* | `Data/StatWeights.lua`, `Core/Compat.lua`, `Modules/Gear/{Logic,Module}.lua` | 09 §0 9z10, V63 | — |
| [x] | P15b-4 | Nav Pill'de ✕ Blizzard pin'ini haritada bırakıyordu: kurulduğu anda istemcinin geri verdiği nokta saklanıp karşılaştırılıyor. *Offline testli (`tests/waypoints_spec.lua`)* | `Services/Waypoints.lua` | 09 §0 9e, V34 | — |
| [x] | P15b-5 | ESC → Options → AddOns'ta CraftBuddy: seçilince CraftBuddy'nin Ayarlar sayfası; Options o sayfayla yeniden açılırsa düğmeyle kalır. `options` entegrasyonu. *Offline testli (`tests/gameoptions_spec.lua`)* | `UI/Integrations/GameOptions.lua` | 09 §0 9z12, V65, ADR-030 | — |
| [x] | P15b-6 | Tehdit sayacında **Diğer yaratıklar**: nameplate'i görünen, gruba vuran yaratıklar, kime vurduğu ve oyuncunun tehdidi; gevşek olan sarı, oyuncuya dönen kırmızı ve sesli. *Offline testli (`tests/threat_spec.lua`)* | `Modules/Threat/{Logic,Meter,Page,Module}.lua`, `Core/Compat.lua` | 19 §Diğer yaratıklar, 09 §0 9z11, V64, ADR-029 | P14-1 |
| [x] | P15b-7 | "Classes: Priest" yazan eşya başka sınıfa yükseltme görünüyordu: sınıf kısıtı tooltip'ten okunuyor, sebep `class`, ok yok. *Offline testli (`tests/gear_spec.lua`, `tests/gearmodule_spec.lua`)* | `Core/Compat.lua`, `Modules/Gear/{Logic,Module,Tooltip}.lua` | 09 §0 9z10 | — |
| [x] | P15b-8 | **P15b doğrulaması (oyunda):** 09 §0 9e, 9z3, 9z10–9z13; sonuçları 01'e (V34, V56, V63–V65) işle | — | Yukarıdaki kabul satırları | P15b-1 … P15b-7 |

## P16 · Zindan Rehberi (2026-10-24)

> Kullanıcının isteği: DungeonJournal, Lootified ve AtlasLoot benzeri, resimli, ayrı pencerede bir zindan rehberi. Spesifikasyon `21-FEATURE-DUNGEONS.md`, karar ADR-032, görsel hedef mockup §3j, doğrulama V66–V72. 1.1.0 ile yayınlandı (P10-6).

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P16-1 | Dokümanlar: 21 spesifikasyonu, ADR-032, V66–V72, 09 §0 9z14, mockup §3j (`tools/mockup-art/fetch.js` istemci resimlerini PNG'ye çevirir, git'e girmez), CLAUDE.md haritası | `docs/*`, `tools/mockup-art/` | Ekranlar, veri kaynakları ve kabul kriterleri yazılı | — |
| [x] | P16-2 | Veri hattı: Forever DB2 dökümü (`tools/build-data/forever/`), dosya kontrolü (`forever-art.js` → `art.lua`), `dungeons.lua` (saf), `build-dungeons.lua`, elle düzeltmeler, rapor, `Data/Dungeons/Generated.lua` (tembel fonksiyon) | `tools/build-data/*`, `CraftBuddy/Data/Dungeons/`, `tests/dungeondata_spec.lua` | The Deadmines 8 boss sırasıyla, Edwin VanCleef'in ganimeti, The Defias Brotherhood zinciri; dosya < 220 KB | P16-1 |
| [x] | P16-3 | `Services/Upgrades.lua`: Ekipman'ın değerlendiricisi kaydolur; Ekipman kapalıyken `nil` | `Services/Upgrades.lua`, `Modules/Gear/Module.lua`, `tests/upgrades_spec.lua` | Modüller birbirini çağırmıyor; kapalı Ekipman işaret vermiyor | — |
| [x] | P16-4 | `Modules/Dungeons/Logic.lua` (saf): seviye grubu, zorluk rengi, görev durumu, zincir, ganimet filtresi, arama, kırpma | `Modules/Dungeons/Logic.lua`, `tests/dungeons_spec.lua` | 21 §Saf mantık | P16-2 |
| [x] | P16-5 | Widget'lar: `Tabs` (sayaçlı, accent alt çizgi), `SearchBox`; token'lar `diff.*`, `journal.scrim`, `font.display`; galeri | `UI/Widgets/*`, `UI/Theme.lua`, `UI/Dev/Gallery.lua` | Durumlar galeride | — |
| [x] | P16-6 | Pencere ve ızgara: `CraftBuddyJournalFrame`, header, footer, kartlar (resim, çipler, FOREVER), gruplar, Zindanlar/Raidler, arama | `Modules/Dungeons/Journal.lua`, `Cards.lua` | 21 §Ana görünüm | P16-4, P16-5 |
| [x] | P16-7 | Zindan sayfası: hero (büyük/ince), sekmeler, Bosslar (liste, portre, model, ganimet satırları, filtreler), Ganimet sekmesi | `Modules/Dungeons/DungeonPage.lua`, `Loot.lua` | 21 §Bosslar, §Ganimet | P16-3, P16-6 |
| [x] | P16-8 | Görevler sekmesi: durum bölümleri, zincir, ödüller, waypoint | `Modules/Dungeons/Quests.lua` | 21 §Görevler | P16-7 |
| [x] | P16-9 | Harita sekmesi: katlar, büyüt, boss listesi, giriş satırı; haritasız zindan | `Modules/Dungeons/Map.lua` | 21 §Harita | P16-7 |
| [x] | P16-10 | Açma yolları: sidebar sayfası, `/craftbuddy dungeons`, kısayol, dürbün/minimap menüsü, zindanda otomatik seçim; ayarlar | `Modules/Dungeons/Module.lua`, `Page.lua`, `Bindings.xml` | 21 §Açma yolları | P16-6 |
| [x] | P16-12 | Eksik ganimet: CMaNGOS classic-db (GPL-3.0) ganimet tablolarıyla QuestieDB'nin boş bıraktığı bossları doldur (MC, BWL, ST ejderhaları, Scholomance). *2026-10-25, ADR-037: 27 boss dolduruldu, 55 bossun eksik listesi tamamlandı (sandıklar dahil); kurulu veritabanından `build-cmangos-loot.lua` → `cmangos/loot.lua`, `fill-dungeon-loot.lua`. Düşme oranları 21 §Sonra'da kalır* | `tools/build-data/*` | Raporda ganimetsiz boss yok (Forever'ın yenileri hariç) | P16-2 |
| [x] | P16-13 | Düşme oranları: boss ganimetinin her eşyasına CMaNGOS'un zar kuralıyla oran (`Cmangos.Chances`, `Dungeons.AttachChances`), eşya satırında ve tooltip'te. *2026-10-25, ADR-038: 2.283 boss eşyası; Diğer ganimet'te oran yok* | `tools/build-data/{cmangos,build-cmangos-loot,dungeons,fill-dungeon-loot}.lua`, `Modules/Dungeons/{Rows,DungeonPage}.lua` | 21 §Zindan sayfası | P16-12 |
| [x] | P16-11 | **P16 doğrulaması (oyunda):** 09 §0 9z14; A + H, TR ve EN, bir klasik ve bir Forever zindanı. Sonuçları 01'e (V66–V72) işle | — | 21 §Kabul kriterleri | P16-2 … P16-10 |

## P17 · Adım adım yol tarifi (2026-10-24)

> Kullanıcının isteği: yürüyerek gidilemeyen yerlere adım adım yol (gemi, zeplin, uçuş, yürüme), en kısa süre; haritada bir kısayolla hedef. Spesifikasyon `22-FEATURE-ROUTES.md`, karar ADR-033, görsel hedef mockup §3k, doğrulama V73–V78. 1.1.0 ile yayınlandı (P10-6).

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P17-1 | Dokümanlar: 22 spesifikasyonu, ADR-033, V73–V78, 09 §0 9z15, mockup §3k | `docs/*` | Akış, veri ve kabul kriterleri yazılı | — |
| [x] | P17-2 | Veri: `TaxiNodes`, `TaxiPath`, `TaxiPathNode`, `UiMapAssignment` dökümü, `travel.lua` (saf), `travel_manual.lua`, `build-travel.lua`, `Data/Travel/Generated.lua` (tembel) | `tools/build-data/*`, `CraftBuddy/Data/Travel/`, `tests/traveldata_spec.lua` | Menethil ↔ Theramore gemisi iki duraklı; Ironforge → Menethil uçuşu var; Westfall uçuş ustası 56.6, 52.7 | P17-1 |
| [x] | P17-3 | `Services/Routing.lua`: saf Dijkstra, bacaklar, fraksiyon, birleşik uçuşlar | `Services/Routing.lua`, `tests/routing_spec.lua` | 22 §Rota arama | P17-2 |
| [x] | P17-4 | `Services/Routes.lua`: Waypoints'i devralma, bacak waypoint'leri, olayla yeniden hesap, bilinen uçuş noktaları, ayarlar | `Services/Routes.lua`, `Services/Waypoints.lua`, `tests/routes_spec.lua` | 22 §Oyunda | P17-3 |
| [x] | P17-5 | Nav Pill adımı ve rota kartı; glifler (`walk`, `flight`, `boat`, `zeppelin`) | `UI/Nav/NavPill.lua`, `UI/Nav/RouteCard.lua` | 22 §Nav Pill | P17-4 |
| [x] | P17-6 | Haritada Shift + sağ tık (kendi tıklama katmanı, taint yok); Ayarlar → Waypoint satırları; ilk rotada ipucu | `UI/Nav/MapClick.lua`, `UI/Shell/SettingsPage.lua`, `tests/mapclick_spec.lua` | 22 §Haritada kısayol | P17-4 |
| [x] | P17-7 | **P17 doğrulaması (oyunda):** 09 §0 9z15; A + H, TR ve EN. Sonuçları 01'e (V73–V78) işle | — | 22 §Kabul kriterleri | P17-2 … P17-6 |

## P18 · Destek (2026-10-25)

> Kullanıcının isteği: Buy Me a Coffee, GitHub Sponsors ve kripto ile bağış; CurseForge'da ve addon'da menü olarak. Kurallar ve karar ADR-035, ekran 04 §4.10.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P18-1 | Destek sayfası: kenar çubuğu öğesi (`heart`), kartlar, kısa kopyalama penceresi, Ayarlar → Hakkında anahtarı, `/craftbuddy support`, TR + EN | `Data/Support.lua`, `UI/Shell/SupportPage.lua`, `UI/Shell/Sidebar.lua`, `UI/Shell/ExportDialog.lua`, `tests/support_spec.lua` | 04 §4.10; offline testler | — |
| [x] | P18-2 | Linkler ve adresler: Buy Me a Coffee kullanıcı adı ve cüzdan adresleri `Data/Support.lua`, `PROJECT.md`, `FUNDING.yml`'a. *Kullanıcı kararıyla şimdilik Buy Me a Coffee (`craftbuddy`) ve USDT (Tron TRC-20, Binance yatırma adresi, checksum doğrulandı); GitHub Sponsors kapalı (repo private)* | `Data/Support.lua`, `docs/curseforge/PROJECT.md`, `.github/FUNDING.yml` | `tests/support_spec.lua` üçünün aynı olduğunu doğrular | P18-1 |
| [x] | P18-3 | CurseForge: açıklamanın en altındaki "Support / Destek" bölümü ve proje ayarlarında bağış butonu (elle, yazar paneli). *Kullanıcı yaptı (2026-10-25)* | — | Proje sayfasında bağış butonu ve iki dilde bölüm | P18-2 |
| [x] | P18-4 | **P18 doğrulaması (oyunda):** 09 §3 Ana pencere → Destek satırı; TR ve EN | — | 04 §4.10 | P18-1 |
| [x] | P18-5 | Teşekkür listesi (ADR-040): Destek sayfasının sonunda izinli destekçilerin adları, alfabetik, tutarsız; boşken gizli | `Data/Support.lua`, `UI/Shell/SupportPage.lua`, `tests/support_spec.lua` | 04 §4.10 | P18-1 |

## P19 · Savaş Yazısı (2026-10-28)

> Kullanıcının isteği: hasar sayılarının fontu ve görünümü kötü; "scrolling combat text" addonları gibi bunu güzelleştiren, ayarlardan açılıp kapanan bir özellik. Forever'da combat log kapalı olduğundan CraftBuddy oyunun kendi sayılarını stillendirir (font, boyut, hareket). Spesifikasyon `23-FEATURE-COMBATTEXT.md`, karar ADR-039, görsel hedef mockup §3l, doğrulama V79–V81.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P19-1 | Dokümanlar: 23 spesifikasyonu, ADR-039, V79–V81, 09 §0 9z16, 12 §1.6 istisnası, mockup §3l, CLAUDE.md haritası | `docs/*` | Parçalar, geri verme ve kabul kriterleri yazılı | — |
| [x] | P19-2 | Fontlar ve glif: Anton, Russo One, Bangers, Archivo Black (OFL, lisans dosyalarıyla), `burst` glifi. *Offline testli (`tests/fonts_spec.lua`, `tests/textures_spec.lua`)* | `Media/Fonts/*`, `tools/textures/textures.lua`, `Media/Textures/burst.tga` | Her font TrueType ve Türkçe harfleri çiziyor | — |
| [~] | P19-3 | Modül: `Logic` (fontlar, boyut, `Wanted`/`Plan`), `Module` (`DAMAGE_TEXT_FONT` `ADDON_LOADED`'da, `CombatTextFont`, iki CVar `_v2` ve eski adıyla, eski değerleri geri verme, savaşta bekleme, güvenli mod, `/craftbuddy debug combattext`), `Compat` yazıcıları. *Offline testli (`tests/combattext_spec.lua`); oyunda 09 §0 9z16, V79–V81* | `Modules/CombatText/{Logic,Module}.lua`, `Core/Compat.lua` | 23 §Durum ve geri verme | P19-2 |
| [~] | P19-4 | Sayfa: önizleme sahnesi, Hasar sayıları kartı (anahtar, font, "bir sonraki girişte", boyut, düz yukarı), Kendi savaş yazın kartı, diğer addonlar ve güvenli mod satırları; `sct.*` token'ları; TR + EN. *Offline testli (`tests/combattext_spec.lua`)* | `Modules/CombatText/Page.lua`, `UI/Theme.lua`, `Locales/*` | 23 §Sayfa | P19-3 |
| [ ] | P19-5 | **P19 doğrulaması (oyunda):** 09 §0 9z16; TR ve EN, düz Blizzard arayüzüyle ve ElvUI ile. Sonuçları 01'e (V79–V81) ve 12 §4'e işle | — | 23 §Kabul kriterleri; taint kaydı temiz | P19-3, P19-4 |

## P20 · Meslekler: tek tuşla balık, ses güçlendirici, toplama oturumu (2026-10-26)

> Kullanıcının isteği: tek tuşla balık tutma (F ile at, sesi duyunca F ile çek), balık sesini öne çıkaran ses güçlendirici, süre, yakalanan, geçmiş ve Auctionator değeriyle balıkçılık oturumu; oturum madencilik, bitki toplama ve deri yüzmede de. Spesifikasyon `24-FEATURE-PROFESSIONS.md`, karar ADR-041 (override binding, geçici CVar'lar), doğrulama V82–V86, oyun içi kontrol 09 §0 9z17. Öneriler 24 §Sonra'da; sırası kullanıcıyla belirlenir.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P20-1 | Dokümanlar: 24 spesifikasyonu, ADR-041, V82–V86, 09 §0 9z17, 12 §1.6 istisnası ve §4 satırları, 04 ölçüleri, CLAUDE.md haritası | `docs/*` | Akış, ayarlar, sayfa ve kabul kriterleri yazılı | — |
| [x] | P20-2 | `Services/CVarGuard.lua`: geçici CVar, ilk değer kazanır, `CraftBuddyDB.cvarGuard` ile çökme sonrası geri alma, oyuncu değiştirirse bırakma, savaşta bekleme, çıkış ve güvenli mod; `/craftbuddy debug cvars` | `Services/CVarGuard.lua`, `Core/Compat.lua`, `Core/Bootstrap.lua`, `tests/cvarguard_spec.lua` | 24 §CVarGuard offline testli | — |
| [x] | P20-3 | `Services/Prices.lua`: Auctionator yumuşak entegrasyonu (`auctionator`), satıcı fiyatına düşme | `Services/Prices.lua`, `tests/prices_spec.lua` | 24 §Değer offline testli | — |
| [x] | P20-4 | Modül iskeleti ve saf mantık: `Logic` (tuş modu, ses CVar'ları, oturum sayımı, değer, hız, saat, geçmiş), `Module` (ayarlar, `/craftbuddy session`, `/craftbuddy debug fishing`, kısayollar `CRAFTBUDDY_FISHING`, `CRAFTBUDDY_SESSION`); `fish`, `play`, `pause`, `stop` glifleri | `Modules/Professions/{Logic,Module}.lua`, `Bindings.xml`, `Core/Init.lua`, `tools/textures/textures.lua` | 24 §Komutlar; Logic offline testli | P20-2 |
| [x] | P20-5 | Tek tuşla balık ve ses güçlendirici: override binding'ler (`cast` / `reel`), savaşta bırakma, tuş atama (`SetBinding`), soft target ve ses CVar'ları CVarGuard ile | `Modules/Professions/Fishing.lua`, `UI/Widgets/IconButton.lua` | 24 §Tek tuşla balık, §Ses güçlendirici; sahte istemciyle offline testli | P20-4 |
| [x] | P20-6 | Toplama oturumu ve pencere: yağma kaynağı, slot boşaldıkça sayma, para, atış ve isabet, duraklat / durdur, geçmiş, `/reload` sonrası devam, ilk atışta başlatma; ekrandaki pencere (sürükle, kilitle, ölçek, sağ tık, eşya tooltip'i) | `Modules/Professions/{Sessions,Hud}.lua` | 24 §Toplama oturumu offline testli | P20-3, P20-4 |
| [x] | P20-7 | Meslekler sayfası: Tek tuşla balık, Ses güçlendirici, Toplama oturumu, Geçmiş kartları; TR + EN | `Modules/Professions/Page.lua`, `Locales/*` | 24 §Sayfa; `tests/professions_spec.lua` | P20-5, P20-6 |
| [ ] | P20-8 | **P20 doğrulaması (oyunda):** 09 §0 9z17; A + H, TR ve EN; Auctionator'lı ve Auctionator'suz. Sonuçları 01'e (V82–V86) işle | — | 24 §Kabul kriterleri | P20-2 … P20-7 |
| [x] | P20-9 | Mockup'a Meslekler sayfası ve oturum penceresi (§3m). *2026-10-26: sayfa (tek tuş, ses, nerede tutulur, oturum), oturum penceresi ve beceri rehberi; `fish`, `pause`, `stop` sembolleri* | `docs/ui-mockup.html` | Sayfa ve pencere mockup'ta | P20-7 |

## P21 · Meslekler: kullanıcının seçtiği öneriler (2026-10-26)

> Kullanıcı kararı: yem hatırlatıcısı, beceri ilerlemesi, "nerede tutulur" ve seviyelendirme rehberi yapılacak; toplama noktası hafızası (şimdilik), balıkçılık kıyafeti, tarif kaynağı, meslek bekleme süreleri ve Fishing Extravaganza hatırlatıcısı yapılmayacak. Ses güçlendirici kullanıcı onayıyla varsayılan açık (ADR-041). Spesifikasyon `24-FEATURE-PROFESSIONS.md` §Yem hatırlatıcısı, §Oturum penceresi, §Sonra; doğrulama V87.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P21-1 | Yem hatırlatıcısı: atışta olta var ve yem yoksa toast (çantadaki en iyi yem; 2 dk'da bir; çanta boşsa bir kez), kart ve anahtar | `Modules/Professions/{Logic,Fishing,Page}.lua`, `Core/Compat.lua` | 24 §Yem hatırlatıcısı offline testli | P20-5 |
| [x] | P21-2 | Beceri ilerlemesi: oturum penceresinde `rank/max`, oturumda kazanılan, eğitmendeki sonraki rütbe; geçmişte beceri | `Modules/Professions/{Logic,Sessions,Hud,Page}.lua` | 24 §Oturum penceresi offline testli | P20-6 |
| [x] | P21-3 | "Nerede tutulur": CMaNGOS balık ganimeti, bölge becerisi ve havuz noktaları (`build-cmangos-fishing.lua` → `cmangos/fishing.lua`, `build-fishing.lua` → `Data/Fishing/Generated.lua`), QuestieDB Forever bölgeleri (`Loader.Zones`), sayfada "Burada", arama, satırlar ve waypoint; ADR-042. *2026-10-26: 135 alan, 14 havuz türü, 1457 nokta, 41 KB; AreaTable dökümü gerekmedi (alan adları oyunda `C_Map.GetAreaInfo`, haritalar QuestieDB'den)* | `tools/build-data/*`, `CraftBuddy/Data/Fishing/`, `Modules/Professions/{Logic,Where,Page}.lua`, `tests/fishingdata_spec.lua` | 24 §Nerede tutulur | P20-7 |
| [x] | P21-4a | Canlı beceri rehberi: meslek penceresi açıkken yanında bilinen tariflerden en ucuz puan verenler (renk başına olasılık × malzeme maliyeti, Auctionator), çantadan yapım sayısı; kart ve anahtar; ADR-043 | `Modules/Professions/{Logic,Guide,Page}.lua`, `Core/Compat.lua`, `UI/Theme.lua` | 24 §Beceri rehberi offline testli | P20-3 |
| [x] | P21-4b | Seviyelendirme yol planlayıcı: sonraki rütbe sınırına adım adım en ucuz yol, eğitmen tarifleri dahil. *2026-11-02: wago.tools bu ortamdan erişilebilir oldu; `forever-art.js --recipes` (+ `TeachSpells.csv`), `cmangos-recipes.js` (CMaNGOS classic-db: eğitmen, fiyat, tarif eşyası), `build-recipes.lua` → `Data/Recipes/Generated.lua` (2.489 tarif); `Logic.RoutePlan`, rehberde Yol bölümü (ADR-053, V115)* | `tools/build-data/*`, `CraftBuddy/Data/Recipes/`, `Modules/Professions/*`, `Core/Compat.lua` | 24 §Yol planı offline testli (`skillroute_spec`) | P21-4a; tablo dökümü |
| [ ] | P21-5 | **P21 doğrulaması (oyunda):** 09 §0 9z17 yem, beceri, "nerede tutulur" ve beceri rehberi satırları; V87, V88, V89 | — | 24 §Kabul kriterleri | P21-1, P21-2 |

## P22 · Backlog'un tamamı, özellikler varsayılan kapalı (2026-10-27)

> Kullanıcı kararı (2026-10-27): backlog'daki her şey eklenir; çoğu özellik varsayılan kapalı gelir ve açılıp kapatılabilir, önceki işler dahil (ADR-044). Toplama noktası hafızası hâlâ yapılmıyor.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P22-1 | Önceki işler varsayılan kapalı: ses güçlendirici, yem hatırlatıcısı, beceri rehberi, silah ustasında not; yön okunda varış süresi için yeni anahtar `settings.navEta` (Ayarlar → Waypoint). ADR-044 | `Core/DB.lua`, `UI/Shell/SettingsPage.lua`, `UI/Nav/NavPill.lua`, `Modules/{Professions,WeaponTrainers}/*` | Yeni kurulumda hiçbiri çalışmaz; açınca çalışır (testli) | — |
| [x] | P22-2 | Meslek rütbe filtresi: sonraki rütbeyi öğretebilen eğitmen öne (`Logic.NeededRank`, `Logic.ByRank`, `M:Nearest`), ayar `rankFilter` varsayılan kapalı | `Modules/Services/{Logic,Module,Page}.lua` | 06 §Meslek rütbe filtresi offline testli | — |
| [x] | P22-3 | Silah alt menüsü: `Silaha göre silah eğitmenleri ▸` (`weapons.each`, çocuklar `weapons.weapon.<KEY>`), ayar `submenu` varsayılan kapalı | `Modules/WeaponTrainers/Module.lua` | 05 §Silaha göre silah eğitmenleri offline testli | — |
| [x] | P22-4 | Kolaylıklar: karakter başına ayar (`M:Settings`/`M:Write`/`M:SetOwn`), hızlı menüde `Otomasyon` anahtarları (`TrackingMenu:AddSwitch`), yeni kartlar: düello reddi, grup daveti, diriltme, BoP onayı (`Social.lua`); hepsi varsayılan kapalı | `Modules/Conveniences/{Logic,Module,Social,Page,Mail}.lua`, `UI/Integrations/TrackingMenu.lua`, `Core/Compat.lua` | 13 §Sosyal, §Karakter başına ayar, §Hızlı menü anahtarları offline testli (`tests/conveniences_social_spec.lua`) | — |
| [x] | P22-5 | Satıcıda en iyi yiyecek/içecek: `MERCHANT_SHOW`'da satıcının eşyaları, `Logic.FoodKind` / `Logic.BestFood`, toast; kart ve hızlı menü anahtarı, varsayılan kapalı | `Modules/Conveniences/{Logic,Food,Module,Page}.lua`, `Core/Compat.lua` | 13 §Yiyecek offline testli | P22-4 |
| [x] | P22-6 | Yeni hizmet kategorileri: müzayedeci, posta kutusu, evcil hayvan eğitmeni. `build-town.lua` (+ `Loader.Source`) → `Data/NPCs/Town.lua`, NpcIndex birleştirmesi, kategoriler varsayılan gizli; ADR-045 | `tools/build-data/{build-town,questie_loader}.lua`, `CraftBuddy/Data/{NPCs/Town,Enums,NpcPatterns}.lua`, `Services/NpcIndex.lua`, `Modules/Services/{Categories,Module}.lua` | 03 §5b kontrolleri; offline testli (`towndata_spec`, `services_spec`, `npcindex_spec`) | — |
| [x] | P22-7 | Gamepad ile gezinme: pencere açıkken D-pad odak, A basar, B kapatır, LB/RB sayfa, kaydırıcıda sol/sağ; ayar `settings.gamepad` varsayılan kapalı | `UI/Shell/{GamepadNav,MainFrame,SettingsPage}.lua`, `Core/Compat.lua`, `tests/stubs/wow.lua` (`GetChildren`) | 04 §4.5c offline testli (`tests/gamepadnav_spec.lua`) | — |
| [ ] | P22-8 | **P22 doğrulaması (oyunda):** 09 §0 9w (varış süresi), 9p2, 9p3, 9u2, 9z18, 9z19, 9z20; V90–V93 | — | Kabul kriterleri | P22-1 … P22-7 |

## P23 · Arayüz yenilemesi, 2.0.0 (2026-10-29)

> Kullanıcı kararı (2026-10-29): UI/UX incelemesinin 16 önerisinin hepsi ve 7 sorunun cevapları (`25-UI-REDESIGN.md` §1). Hepsi tek dalda, tek sürümde (ADR-049). ADR-046 … ADR-049.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P23-1 | Plan: `25-UI-REDESIGN.md`, ADR-046 … ADR-049, bu tablo | `docs/*` | Kararlar ve cevaplar yazılı | — |
| [x] | P23-2 | Özellik kartı: grup `icon` + `descKey`, anahtar kapalıyken katlanır, `section` bölüm başlıkları (B1) | `UI/Shell/{SettingRows,CardPage}.lua`, kart sayfaları, `Locales/*` | 25 §4.1 offline testli | P23-1 |
| [x] | P23-3 | Sabit başlık, bölüm çipleri, ortak kaydırma göstergesi (B2) | `UI/Shell/CardPage.lua`, `UI/Widgets/{Base,List}.lua` | 25 §4.2 offline testli | P23-2 |
| [x] | P23-4 | Ayar açıklamaları iki satır (B3) | `UI/Shell/SettingRows.lua` | 25 §4.3; uzun metin testinde taşma yok | P23-2 |
| [x] | P23-5 | `notice` ve `link` satır tipleri; çakışma satırları banda geçer (B4, S1-B) | `UI/Shell/SettingRows.lua`, kart sayfaları | 25 §4.4, §4.5 offline testli | P23-2 |
| [x] | P23-6 | Ad değişiklikleri: Bufflar, Oyun çubukları, Conveniences, Hasar sayıları (C4) | `Locales/*`, `docs/11-LOCALIZATION.md` | 25 §11; parite testi yeşil | — |
| [x] | P23-7 | Kenar çubuğu: üç grup, kayan liste, rozet; `FitSidebar` kalkar (A1) | `Core/ModuleManager.lua`, `UI/Shell/{Sidebar,MainFrame}.lua`, modüllerin `group`/`order` alanları | 25 §2, §3.1 offline testli | P23-1 |
| [x] | P23-8 | Hub sayfaları; Ekran hub'ı (A2) | `UI/Shell/{Hubs,MainFrame,Sidebar,CardPage}.lua`, `Modules/{InfoBar,Threat,CombatText,Interface}/Module.lua` | 25 §2, §6.3 offline testli | P23-7 |
| [x] | P23-9 | Hatırlatıcılar: `Services/Reminders.lua` kaydı, Bildirimler ve Bufflar sekmeleri, toast süresi göçü, toast sağ tık menüsü (A3, S1-B, S2-B) | `Services/Reminders.lua`, `UI/Shell/RemindersPage.lua`, `UI/Widgets/Toast.lua`, `Modules/{Services,WeaponTrainers,Professions,Conveniences,Skills}/*` | 25 §5.2, §6.2 offline testli | P23-5, P23-8 |
| [x] | P23-10 | `Drawer` widget'ı; modül şemaları ⚙ çekmecesinde; `Kategorileri düzenle` (A4) | `UI/Widgets/Drawer.lua`, `UI/Shell/{PageSettings,SettingsPage}.lua`, `Modules/{WeaponTrainers,Services,Dungeons}/*` | 25 §3.4 offline testli | P23-5 |
| [x] | P23-11 | Ayarlar sekmeleri (A5) | `UI/Shell/SettingsPage.lua` | 25 §3.5 offline testli | P23-10 |
| [x] | P23-12 | Footer: aktif waypoint, Destek, sürüm (C3) | `UI/Shell/MainFrame.lua`, `UI/Shell/Sidebar.lua` | 25 §3.3 offline testli | P23-7 |
| [x] | P23-13 | `Services/Features.lua`, `Services/Overview.lua`; Genel bakış sayfası; açılış kuralı (C1, S3-C) | `Services/{Features,Overview}.lua`, `UI/Shell/HomePage.lua`, modüllerin kayıtları | 25 §5.1, §5.3, §6.1 offline testli | P23-7 |
| [x] | P23-14 | İlk kurulum ikinci adım, `Data/Presets.lua` (C2, S4) | `UI/Shell/WelcomeDialog.lua`, `Data/Presets.lua` | 25 §7 offline testli | P23-13 |
| [x] | P23-15 | Yerleşim modu (B6) | `UI/Shell/{Movable,LayoutMode}.lua`, taşınabilir çerçeveler | 25 §8 offline testli | P23-8 |
| [x] | P23-16 | Canlı önizleme: bilgi çubuğu sürükle-bırak, tehdit sayacı örneği (B5) | `Modules/{InfoBar,Threat}/Page.lua` | 25 §9 offline testli | P23-8 |
| [x] | P23-17 | Arama: başlık kutusu, dizin, sonuç listesi, satıra gitme (A6) | `UI/Shell/Search.lua`, `UI/Shell/{MainFrame,CardPage,SettingsPage}.lua` | 25 §10 offline testli | P23-10, P23-13 |
| [x] | P23-18 | Dokümanlar: 04, 02, 10, 11, 09 §0 9z21, `ui-mockup.html` §7, CHANGELOG 2.0.0 | `docs/*`, `CHANGELOG.md` | Dokümanlar kodla aynı | P23-2 … P23-17 |
| [ ] | P23-19 | **P23 doğrulaması (oyunda):** 09 §0 9z21; TR ve EN, %80 ve %130 ölçek, ElvUI ile | — | 25 §13 | P23-18 |

## P24 · Dikişsiz dünya haritası (2026-10-31)

> Kullanıcı kararı (2026-10-31): OpenMap'in özellikleri CraftBuddy'de; **B**: Blizzard'ın dünya haritası dikişsiz olur. Şartlar: OpenMap ya da aynı işi yapan bir addon etkinse uyarı, özellik açılıp kapanır, **geçişler akıcı, OpenMap'i aratmayacak**. Tasarım `26-FEATURE-MAP.md`, karar ADR-050, doğrulanacak V94–V101.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P24-0 | İnceleme, karar, plan: `26-FEATURE-MAP.md`, ADR-050, bu tablo; vurgu dokularıyla iki geçişli maskelemenin oyun dışı denemesi (`tools/map-preview/spike/`) | `docs/*`, `tools/map-preview/spike/` | Kararlar yazılı | — |
| [x] | P24-1 | Modül iskeleti: `Harita` kenar öğesi (KEŞİF), anahtar (varsayılan kapalı), Overview özelliği, çakışma listesi ve bekleme, uyarı bandı, oturumda bir sohbet satırı, güvenli mod, ayar satırları (26 §4.6); motor `Map.Host:SetActive` ile haber alır | `Modules/Map/{Logic,Module,Page}.lua`, `Locales/*`, `tests/map_spec.lua` | 26 §4.1, §5 offline testli | P24-0 |
| [x] | P24-2 | Saf geometri ve hareket: dikdörtgen dönüşümleri, imlece zoom, sınırlar, zoom animasyonu (biriken hedef), atalet, LOD solma eğrileri, ayıklama | `Modules/Map/Logic.lua`, `tests/map_spec.lua` | 26 §4.2, §4.5 offline testli | P24-0 |
| [x] | P24-3 | Veri ve maskeler: `forever-map.js` (tablolar ve maskeler: vurgu şekli + keşif parçalarının çekirdeği), `build-map.lua` → `Data/Map/Generated.lua` (35 KB) ve rapor; önizleme `tools/map-preview/spike/` (`MODES=files`). *Mockup §8 P24-8'e kaldı* | `tools/build-data/*`, `Data/Map/`, `Media/Textures/MapMask/`, `tests/mapengine_spec.lua` | 26 §7 bütçeler (1,7 MB maske); önizlemede Elwynn–Duskwood ve Stranglethorn dikişsiz | P24-0 |
| [x] | P24-4 | Sanat katmanı: kökte dünya, kıtalar, bölgelerin iki geçişi (keşif parçalarıyla), şehirler; çapraz solma, önceden yükleme, tembel kurma, ayıklama | `Modules/Map/Art.lua` | 26 §4.3, §4.5; sahte kanvasla offline testli | P24-2, P24-3 |
| [x] | P24-5 | Blizzard'ın haritasına yerleşme: zoom seviyeleri, kaydırma sınırları, alttaki haritanın geçişi (savaşta yok), tekerlek zoom'u, sürükleme sonrası kayma, tıklamada kayarak geçiş, yeniden açılış; kapatınca her şey geri; `/craftbuddy debug map` | `Modules/Map/Host.lua`, `Modules/Map/Module.lua` | 26 §4.4, §4.5; sahte `WorldMapFrame` ile offline testli, aç-kapa sonrası Blizzard'ın fonksiyonları aynı | P24-4 |
| [x] | P24-6 | CraftBuddy pin'leri ve Shift + sağ tık dikişsiz görünümde (komşu bölgelerdekiler de): `Services/StitchedMap` (kim dikiyor, bir nokta alttaki haritada nerede, imlecin altında ne var); Harita modülü sağlayıcısı `Host.HostPosition` / `Host.CursorPosition` | `Services/StitchedMap.lua`, `UI/Pins/WorldMapPins.lua`, `UI/Nav/MapClick.lua`, `Modules/Map/{Host,Module}.lua` | 26 §5; offline testli (`worldmappins_spec`, `mapclick_spec`, `mapengine_spec`) | P24-5 |
| [x] | P24-7 | Ayarlar motorda (tekerlek hızı, kayma, yeniden açılış zaten okunuyor; en derin zoom değişince seviyeler ve görünüm anında); "Haritada beni bul": kısayol `CRAFTBUDDY_MAP_FINDME` (`CraftBuddy:MapFindMe()`, harita kapalıysa açar) ve orta tık | `Modules/Map/{Host,Module}.lua`, `Bindings.xml`, `Core/{Init,Locale}.lua`, `Locales/*` | 26 §4.1, §4.6; offline testli | P24-5 |
| [x] | P24-8 | Dokümanlar: 02 (ağaç, mesajlar, servis, SavedVariables), 04 §4.3b, 11 sözlük, 12 (istisna, entegrasyon), galeride harita maskeleri, `ui-mockup.html` §8 (Harita sayfası, gerçek karolarla önizleme), CHANGELOG 2.1.0, CurseForge açıklaması, README; animasyonları azalt: kayma kısalır | `docs/*`, `UI/Dev/Gallery.lua`, `Modules/Map/Host.lua`, `CHANGELOG.md`, `README.md` | Dokümanlar kodla aynı; parite testi yeşil | P24-4 … P24-7 |
| [x] | P24-9 | OpenMap etkinken CraftBuddy pin'leri ve Shift + sağ tık OpenMap'in görünümünde: `OpenMapAPI` (major 1, sürüm ≥ 3) ile `Services/StitchedMap` sağlayıcısı, `OpenMap_StitchedChanged` geri çağrısı, Ayarlar → Uyumluluk'ta kapatılabilir | `UI/Integrations/OpenMap.lua`, `Core/Integrations.lua` | 26 §5; sahte `OpenMapAPI` ile offline testli (`openmap_spec`) | P24-6 |
| [ ] | P24-10 | **P24 doğrulaması (oyunda):** V94–V101; TR ve EN; OpenMap, Questie, Leatrix Maps kurulu ve değil; savaşta; 1080p ve 4K | — | 26 §4.5 akıcılık tablosu oyunda sağlanıyor | P24-8 |

## P25 · Harita katmanları ve araçlar (2026-11-02)

> Kullanıcı kararı (2026-11-02): P25'in görevleri yazılır, zindan girişleriyle başlanır. 26 §2'deki 7–21. satırlar; tasarım 26 §9, karar ADR-052, doğrulanacak V111–V114. Katmanlar **her haritada** çalışır (Blizzard'ın kendi haritasında da, dikişsiz görünümde de); her katman kendi anahtarıyla, varsayılan kapalı (ADR-044), Harita sayfasından ve oyunun harita filtre menüsünden açılır.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P25-0 | Plan: 26 §9 (katman sistemi, zindan girişleri, kalan satırların tasarım notları), ADR-052, V111–V114, bu tablo | `docs/*` | Kararlar yazılı | P24-9 |
| [x] | P25-1 | Katman altyapısı: `Services/MapLayers` (kayıt, katman başına anahtar `settings.mapLayers`, varsayılan kapalı), `UI/Pins/MapLayerPins` (tek data provider; dikişsiz haritada `StitchedMap`'ten, Blizzard'ın haritasında dünya koordinatından; aynı yerdeki noktalar tek pin; tooltip; sol tık ve menü), oyunun harita filtre menüsünde (`MENU_WORLD_MAP_TRACKING`) CraftBuddy bölümü (`worldmapmenu` entegrasyonu, Ayarlar → Uyumluluk), Harita sayfasında **Katmanlar** kartı | `Services/MapLayers.lua`, `UI/Pins/MapLayerPins.lua`, `UI/Integrations/WorldMapMenu.lua`, `Modules/Map/Page.lua`, `Locales/*` | 26 §9.1 offline testli (`maplayers_spec`) | P24-6 |
| [x] | P25-2 | **Zindan girişleri** katmanı (satır 7): seviyene göre renkli halka (Rehberin renkleri), zindan ve raid glifi, aynı girişteki zindanlar tek pin (Blackrock Dağı, Ahn'Qiraj), tooltip'te seviye aralığı ve oyuncu sayısı; tık → Zindan Rehberi o zindanla, sağ tık → menü (Rehberde aç, waypoint) | `Modules/Dungeons/{Logic,Module}.lua`, `Locales/*` | 26 §9.2 offline testli | P25-1 |
| [x] | P25-3 | Sefer katmanları (satır 8): `map.boats` ve `map.zeppelins` (zeplin + hava gemisi); iskele başına pin (fraksiyon rengi), tooltip'te hatlar ve süreleri, durakların arasında çizgi (`MapLayers` çizgileri, ekranda sabit kalınlık); tık → dikişsiz haritada karşı uca kayar, değilse o haritayı açar. *Rota çizgisi durak durak düz; `TaxiPathNode`'un ara noktaları gönderilmedi* | `Modules/Map/*`, `Services/Routes.lua`, `UI/Pins/MapLayerPins.lua` (çizgi) | 26 §9.3 | P25-1 |
| [x] | P25-4 | Uçuş katmanı (satır 9): `map.flights`, fraksiyonun uçuş ustaları, bilinenler renkli, diğerleri gri; tık → oraya yol tarifi (Waypoints → Routes: uçuşlar ve süre). Uçuş süresi ölçümü: `TakeTaxiNode` kancası → iniş (`PLAYER_CONTROL_GAINED`), doğrudan uçuş başına ortalama `CraftBuddyDB.routes.measured`, `Routing:ApplyMeasured` istemcinin süresinin yerine | `Modules/Map/*`, `Services/{Routes,Routing}.lua` | 26 §9.3 | P25-1 |
| [x] | P25-5 | Harita araması (satır 10): araç çubuğunda arama kutusu (`Modules/Map/Tools.lua`); bölge, şehir, kıta, zindan girişi, uçuş ustası, CraftBuddy'nin NPC'leri (`Logic.Search`: önce başı tutan, sonra tür sırası); sonuç dikişsiz haritada kayar, değilse haritası açılır; nokta 8 sn parlar (`map.search`, her zaman açık gizli katman) | `Modules/Map/Search.lua` | 26 §9.3 | P25-1 |
| [x] | P25-6 | Beni bul düğmesi araç çubuğunda; yeniden açılışa `Çıkış yapana kadar` (oturum boyunca hatırla) | `Modules/Map/{Host,Page}.lua` | 26 §9.3 | P24-7 |
| [x] | P25-7 | Grup katmanı (satır 12): `map.group`, grup/raid üyeleri bütün haritada sınıf rengiyle, harita açıkken saniyede bir (`fast`: sadece kendi pin'leri). *Kendi okunu gizleme yapılmadı: Blizzard'ın grup sağlayıcısının pin'ine dokunmak gerekir (kural 10)* | `Modules/Map/Group.lua` | 26 §9.3; secret değerler `Compat.IsSecret` ile | P25-1 |
| [x] | P25-8 | Harita işaretleri (satır 13): Ctrl + tık (kendi yakalayıcısı, Ctrl tek başına basılıyken), not ve 5 renk, kısayolla durduğun yere; pin menüsü: yol tarifi, düzenle, paylaş (grup, lonca, hedef; addon mesajı `CraftBuddyMark`, alan önce onaylar), kod kopyala, kaldır; Harita sayfasında liste, kod yapıştırma | `Modules/Map/Marks.lua`, `Services/Waypoints.lua` | 26 §9.3 | P25-1 |
| [x] | P25-9 | Tüy kalem (satır 14): serbest, düz çizgi, ok, halka, raid işaretleri (8); 6 mürekkep, 3 kalınlık; silgi, geri al, temizle (iki tık); dikişsiz haritada Azeroth koordinatında (bölgeler arası), Blizzard'ın haritasında o haritanın; `map.pen` katmanı. *Bir işarete bağlı çizim yapılmadı* | `Modules/Map/Pen.lua` | 26 §9.3 | P24-5 |
| [x] | P25-10a | Yeni hizmet kategorileri (satır 15, 26 §2 "sonra"): **ruh şifacısı** (`Spirit Healer`, bütün mezarlıklar) ve **nadir yaratık** (CMaNGOS rank 2 ve 4, 300 yaratık, tooltip'te seviyesi); `build-town.lua` (QuestieDB 1.0.10 kaynağı) → `Town.lua`; varsayılan gizli (ADR-044) | `tools/build-data/{build-town,questie_loader}.lua`, `Data/NPCs/Town.lua`, `Modules/Services/*`, `Locales/*` | 06 §Ruh şifacısı ve nadir yaratık offline testli (`services_spec`, `towndata_spec`) | — |
| [x] | P25-10b | Hizmet katmanı (satır 15): `services.town`, gösterilen kategorilerin bütün NPC'leri, takip edilsin edilmesin, sadece bölge ve şehir haritalarında (`zoneOnly`) | `Modules/Services/*` | 26 §9.3 | P25-1 |
| [x] | P25-11 | Görev noktaları (satır 16): `map.quests`, dikişsiz haritada komşu bölgelerin görev noktaları (`C_QuestLog.GetQuestsOnMap`), alttaki haritanınkiler Blizzard'ın (`skipHost`); tık → görev günlüğü | `Modules/Map/Quests.lua` | 26 §9.3 | P25-1 |
| [x] | P25-12 | Üzerine gelme etiketi ve koordinatlar (satır 18): haritanın sağ altında imlecin altındaki bölge, seviye aralığı (`C_Map.GetMapLevels`), balıkçılık becerisi (`Data/Fishing`), oyuncunun ve imlecin koordinatı; varsayılan kapalı. *Bölge vurgusu Blizzard'ın* | `Modules/Map/Hover.lua` | 26 §9.3 | P24-5 |
| [x] | P25-13 | Keşfedilmemiş alanlar (satır 19): göster / karart / gizle (karakter başına), karartma miktarı; `C_MapExplorationInfo.GetExploredMapTextures` ile parça parça; istemci söyleyemezse hepsi gösterilir | `Modules/Map/Art.lua` | 26 §9.3 | P24-4 |
| [x] | P25-14 | İkonlar ve zemin (satır 20): `UI/PinStyle` (CraftBuddy'nin pin'leri: boyut %70–150, hareket ederken soluklaşma, hangi haritadan itibaren görünür); deniz zemini bölgelerin altında, bölgelerle birlikte solar | `Modules/Map/*`, `UI/Pins/MapLayerPins.lua` | 26 §9.3 | P25-1 |
| [x] | P25-15 | Kısayollar (satır 21): `CRAFTBUDDY_MAP_TOGGLE`, `CRAFTBUDDY_MAP_MARK`, `CRAFTBUDDY_MAP_PEN` (beni bul P24-7'de); varsayılan tuş yok | `Bindings.xml`, `Core/Init.lua` | 26 §9.3 | P25-8, P25-9 |
| [x] | P25-16 | Pencereyi boyutlandırma (satır 17): pencereli haritanın sağ altında tutamaç, boyut `modules.Map.window`; Blizzard'ın `Minimize`/`Maximize`'ından sonra (kanca) ve açılışta geri konur; tam ekran haritaya dokunulmaz; savaşta yok. *Taşıma ve ölçek oyunun panel yöneticisinde kaldı* | `Modules/Map/Window.lua` | 26 §9.3 | P24-5 |
| [x] | P25-17 | Dokümanlar: 02 (servis, mesajlar, SavedVariables), 04, 07 §4, 11 sözlük, 12 (yeni entegrasyon), mockup §8, CHANGELOG, CurseForge açıklaması | `docs/*`, `CHANGELOG.md` | Dokümanlar kodla aynı | P25-1 … P25-16 |
| [x] | P25-19 | Minimap karoları (26 §6 Sonra, §9.5, ADR-057): `forever-minimap.js` (WDT `MAID` → `MinimapTiles.csv`), `build-map.lua` → `Data/Map` `minimap`, `Art:UpdateGround` (en yakın zoom, havuz), `modules.Map.minimap` anahtarı | `CraftBuddy/Modules/Map/Art.lua`, `Logic.lua`, `tools/build-data/forever-minimap.js` | `tests/mapengine_spec.lua` "Map ground tiles" | P24-4 |
| [x] | P25-20 | Kavisli rotalar (26 §9.6, ADR-058): `build-travel.lua` → `Data/Travel/Paths.lua` (TaxiPathNode, ışınlanmada bölünmüş, 15 yd), gemi ve zeplinler gerçek yollarıyla, yeni `Uçuş yolları` katmanı; `MapLayerPins.DrawLines` rotaları tek dönüşümle yerleştirir (`StitchedMap:HostTransform`) | `CraftBuddy/Modules/Map/Layers.lua`, `UI/Pins/MapLayerPins.lua`, `tools/build-data/travel.lua` | `tests/maplayers_spec.lua`, `tests/traveldata_spec.lua` | P25-3, P25-4 |
| [ ] | P25-18 | **P25 doğrulaması (oyunda):** 09 §0 9z24, 9z26, 9z27, 9z28, V111–V125; TR ve EN; dikişsiz harita açık ve kapalı; OpenMap kurulu ve değil; savaşta | — | 26 §9 oyunda sağlanıyor | P25-17 |

## P26 · Müzayede (2026-11-01)

> Kullanıcı isteği: Auctionator'ın özellikleri CraftBuddy'de; müzayede açılınca önce CraftBuddy'nin ekranı (ayarlanabilir), tam ve hızlı tarama, tooltip'te fiyat, meslekte maliyet ve kâr. Spesifikasyon `27-FEATURE-AUCTION.md`, karar ADR-051.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P26-0 | Araştırma (Forever'ın `Blizzard_AuctionHouseUI` ve `Blizzard_Professions` dosyaları, `C_AuctionHouse` ve `C_TradeSkillUI` dokümantasyonu wago.tools'tan; Auctionator'ın ModernAH kaynağı), spesifikasyon, ADR-051, V103–V110, bu tablo | `docs/*` | Kararlar yazılı | — |
| [x] | P26-1 | Fiyat defteri: `Services/AuctionData` (diyar + fraksiyon, tek string kayıt, gün başına düşük/yüksek, geçmiş budama, satıcı alış fiyatları), `Services/Prices` önce CraftBuddy'nin defterini okur | `Services/AuctionData.lua`, `Services/Prices.lua`, `tests/auctiondata_spec.lua` | 27 §Veri offline testli | P26-0 |
| [x] | P26-2 | Saf mantık: eşya anahtarı, link ayrıştırma, tarama toplama, fiyat kırma ve öneri, maliyet ve kâr, ilan durumu, tarama beklemesi | `Modules/Auction/Logic.lua`, `tests/auction_spec.lua` | offline testli | P26-0 |
| [x] | P26-3 | Modül, `Compat` §Müzayede, throttle kuyruğu, tam / hızlı tarama, gezinirken kayıt, satıcı fiyatlarını öğrenme, `/craftbuddy auction`, `/craftbuddy price`, `/craftbuddy debug auction` | `Modules/Auction/{Module,Queue,Scan}.lua`, `Core/Compat.lua` | sahte `C_AuctionHouse` ile offline testli | P26-1, P26-2 |
| [x] | P26-4 | Tooltip satırları (fiyat, yaş, ortalama, Shift ile yığın, satıcı) | `Modules/Auction/Tooltip.lua` | offline testli | P26-3 |
| [x] | P26-5 | Müzayede penceresi: oyunun penceresinin üstünde, önce CraftBuddy, `Blizzard` / `◆ CraftBuddy` geçişi, sekmeler (Ara, Sat, İlanlarım, Tarama, Üretim), footer; yeni widget'lar `NumberBox`, `MoneyBox`, `ProgressBar` (galeride); `ListRow`'a `value` ve `quality` | `Modules/Auction/{Window,Search,Sell,Owned,ScanTab,Crafts}.lua`, `UI/Widgets/*` | sahte `AuctionHouseFrame` ile offline testli | P26-3 |
| [x] | P26-6 | Meslek penceresinde maliyet ve kâr şeridi, tarif önbelleği | `Modules/Auction/Crafting.lua` | sahte `ProfessionsFrame` ile offline testli | P26-2 |
| [x] | P26-7 | Ana penceredeki Müzayede sayfası (bütün ayarlar), Features, uyarı bandı, dil dosyaları, dokümanlar (02, 04, 11, 12, 09 §0 9z23), CHANGELOG | `Modules/Auction/Page.lua`, `Locales/*`, `docs/*` | parite testi yeşil | P26-3 … P26-6 |
| [ ] | P26-8 | **P26 doğrulaması (oyunda):** V103–V110, 09 §0 9z23; TR ve EN; Auctionator kurulu ve değil | — | 27 §Kabul kriterleri oyunda sağlanıyor | P26-7 |

## P27 · Dokümanlarda "sonra" kalan işler (2026-11-02)

> Kullanıcı kararı (2026-11-02): dokümanların **Sonra** bölümlerindeki işler yapılır: 06 §Gelecek (binicilik eğitmeni), 21 §Sonra (Zindan Rehberi), 27 §Sonra (Müzayede). Haritanınkiler (ruh şifacısı, nadir yaratık, pencereyi boyutlandırma) P25-10 ve P25-16'da; beceri yol planlayıcısı P21-4b'de. 14 §Sonra'daki çok duraklı rota P17'de yapılmıştı.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P27-1 | **Binicilik eğitmeni** kategorisi (06 §Gelecek, backlog): `Riding Instructor` / `Riding Trainer` / `Mechanostrider Pilot` artık kategori (`riding`, `build-town.lua` → `Town.lua`, 8 NPC), Hizmetler'de varsayılan gizli (ADR-045 gibi), binek seviyesine (40) gelmeyen karakterde menüde soluk | `Data/NpcPatterns.lua`, `Data/NPCs/Town.lua`, `tools/build-data/build-town.lua`, `Modules/Services/*`, `Locales/*` | 06 §Binicilik eğitmeni offline testli | — |
| [x] | P27-2 | Zindan Rehberi: **favoriler** (21 §Sonra): kartta ve zindan sayfasında yıldız; ızgaranın başında `Favoriler` grubu; karakter başına | `Modules/Dungeons/{Logic,Module,Page,Rows,DungeonPage}.lua` | 21 §Favoriler offline testli (`journal_spec`, `dungeons_spec`) | — |
| [x] | P27-3 | Zindan Rehberi: dürbün menüsünde **Zindan girişi** takibi (21 §Sonra): seviyene uygun ("şimdi" grubundaki) en yakın zindan girişi minimap'te pin | `Modules/Dungeons/Module.lua` | 21 §Takip offline testli (`maplayers_spec`) | P25-2 |
| [x] | P27-4 | Zindan Rehberi: **Tarifler** sekmesi (21 §Sonra): zindanda düşen tarifler (eşya sınıfı 9), meslek ve beceri, bilinen / bilinmeyen | `Modules/Dungeons/{Logic,DungeonPage}.lua` | 21 §Tarifler sekmesi offline testli (`journal_spec`) | P21-4b |
| [x] | P27-5 | Zindan Rehberi: **haritada boss pin'leri** (21 §Sonra): CMaNGOS classic-db boss konumları + WotLK Classic'in kat kutuları (`UiMapAssignment`) → kat ve 0–100 konum (`cmangos-spawns.js`, `forever-art.js --dungeon-maps`, `build-bosspins.lua` → `Data/Dungeons/BossPins.lua`, 112 boss); Harita sekmesinde numaralı pin, efsanede üstüne gelinen boss büyür (ADR-054, V116) | `tools/build-data/*`, `Data/Dungeons/*`, `Modules/Dungeons/Map.lua` | 21 §Boss pin'leri; veri hattı raporu; offline testli (`journal_spec`) | — |
| [x] | P27-6 | Müzayede: İlanlarım'da **toplu iptal** (27 §Sonra): seçili ilanları ya da hepsini iptal, iptal ücreti toplamı, iki adımlı, her iptal bir tık (kısıtlı çağrı) | `Modules/Auction/Owned.lua` | 27 §Toplu iptal offline testli (`auctionmodule_spec`) | — |
| [x] | P27-7 | Müzayede: **alışveriş listeleri** (27 §Sonra): adlandırılmış listeler, birden çok terimle sıralı arama (throttle kuyruğu), sonuçlar tek tabloda | `Modules/Auction/{Logic,Search,Lists}.lua` | 27 §Alışveriş listeleri offline testli (`auction_spec`, `auctionmodule_spec`) | — |
| [x] | P27-8 | Müzayede: Üretim'de **malzemeleri tek tıkla ara** (27 §Sonra): tarifin bütün malzemeleri bir liste araması olarak Ara'da (`Bütün malzemeleri ara`) | `Modules/Auction/Crafts.lua` | 27 §Alışveriş listeleri | P27-7 |
| [x] | P27-9 | Müzayede: **satış grupları** (27 §Sonra): adlandırılmış eşya grupları, Sat sekmesinde grubun her eşyası sırayla, her ilan bir tık | `Modules/Auction/{Logic,Sell}.lua` | 27 §Satış grupları offline testli (`auction_spec`, `auctionmodule_spec`) | — |
| [x] | P27-10 | Müzayede: **fiyat geçmişi grafiği** (27 §Sonra): defterdeki gün başına en düşük fiyat, Ara ve Sat'ta seçili eşya için | `Modules/Auction/{History,Search,Sell}.lua` | 27 §Fiyat geçmişi offline testli (`auctionmodule_spec`) | — |
| [x] | P27-11 | Dokümanlar: 06, 21, 27 (Sonra bölümleri güncel), 11 sözlük, 09 §0, CHANGELOG | `docs/*`, `CHANGELOG.md` | Parite testi yeşil | P27-1 … P27-10 |
| [ ] | P27-12 | **P27 doğrulaması (oyunda):** 09 §0 9z25; TR ve EN | — | Kabul kriterleri oyunda | P27-11 |

## P28 · Otomatik veri tazeleme (2026-11-03)

> Kullanıcı isteği: kaynaklarda (QuestieDB, CMaNGOS, Forever istemcisi) güncelleme olunca haberdar olmak ve addona otomatik yansıtmak. Bkz. 03 §9, ADR-056.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P28-1 | `tools/build-data/sources.json`, `refresh/check.js` (git ls-remote, wago.tools `wowf`), `refresh/cmangos-db.sh`, `refresh/run.sh` (bütün veri hatları sırayla), `refresh/report.js` + `npcdiff.lua` (damga geri alma, PR açıklaması); `forever-art.js`/`forever-map.js` derlemeyi `sources.json`'dan alır, `build-map.lua` `forever/map/BUILD`'den | `tools/build-data/refresh/*` | Yerel deneme: kontrol, rapor ve NPC farkı | — |
| [x] | P28-2 | `.github/workflows/data-refresh.yml`: haftalık + elle (`force`), MariaDB servisi, QuestieDB `generate.lua Forever`, PR `data-refresh/<dal>`; push'ta PR'sız deneme | `.github/workflows/` | Push'taki deneme run'ı yeşil (2026-11-03, run 41598103753: bütün adımlar ✅, 1480 test, 15 veri dosyası değişir; ilk deneme üç eski hatayı buldu, `b3a9815`) | P28-1 |
| [x] | P28-3 | **İlk tazeleme:** *2026-11-03: Run workflow (`force`) → PR #22 (classic-db 37eeeeb, Forever 1.60.1.70753; QuestieDB 31cc4af ilk kez pişirilmiş haliyle: NPC 1361 → 1364, görev 1926 → 1936, posta kutusu 56 → 124, uçuş noktası 72 → 71: Powderfuse Port'un yolları yeni derlemede yok), birleşti.* dal `master`'a girince Actions → Data refresh → Run workflow (`force`) → PR'ı incele ve birleştir; NPC verisi QuestieDB 1.0.6'dan, zindanlar 1.0.7'den güncele çıkar | — | PR birleşti, `sources.json` güncel | P28-2 |

## P29 · Eğitim listesi (2026-11-04)

> Kullanıcı isteği: "What's Training" addonunun büyü kitabına eklediği "eğitmende ne var" listesini CraftBuddy'de görmek. Veri What's Training?'in Forever listelerinden (MIT, kullanıcı kararı, ADR-059); haftalık veri tazelemesi onu da izler. Bkz. `28-FEATURE-TRAINING.md`.

| | ID | Görev | Dosyalar | Kabul | Bağımlı |
|---|---|---|---|---|---|
| [x] | P29-1 | Veri hattı: `build-training.lua` (WT'nin `Classes/Camelot` dosyaları boş ortamda veri olarak; kontroller, rapor) → `Data/Training.lua` (1410 büyü, MIT notu başta); `sources.json` → `whatstraining`, `check.js`, `run.sh` (`training` adımı), `report.js`, `data-refresh.yml` | `tools/build-data/*`, `.github/workflows/data-refresh.yml`, `CraftBuddy/Data/Training.lua` | 28 §Veri; `training_spec` (veri) | P28-1 |
| [x] | P29-2 | `Modules/Training/Logic.lua`: karakterin büyüleri (ırk, taraf), sonraki rütbeler, durumlar (`NOW`, `NEEDS`, `SKILL`, `SOON`, `LATER`, `IGNORED`, `TALENT`, `KNOWN`), özet, bölümler, arama | `Modules/Training/Logic.lua` | 28 §Mantık; `training_spec` (Logic) | P29-1 |
| [x] | P29-3 | `Module.lua` (hesap, olaylar, yok sayma, en yakın eğitmen, bağlantı, Genel bakış önerisi, kenar çubuğu sayısı, `/craftbuddy training`, `/craftbuddy debug training`), `Rows.lua` (liste modeli, tooltip), `Page.lua` (kart, arama, liste); `Compat.GetSpellSubtext/GetSpellLink/GetSpellBookFrame/IsGamepadUI`, `UI.Tooltip:ShowSpell`, ListRow `showTooltip`, `book` glifi | `Modules/Training/*`, `Core/Compat.lua`, `UI/Tooltip.lua`, `UI/Widgets/ListRow.lua`, `tools/textures/textures.lua` | 28 §Modül, §Liste, §Sayfa; `training_spec` (modül) | P29-2 |
| [x] | P29-4 | `Spellbook.lua`: `PlayerSpellsFrame.SpellBookFrame`'in üstünde panel, altında düğme (ADR-051 gibi), hatırlanan durum, ayar / güvenli mod / gamepad | `Modules/Training/Spellbook.lua` | 28 §Büyü kitabında; `training_spec` (büyü kitabı) | P29-3 |
| [x] | P29-5 | Dil anahtarları TR/EN; parite testi | `Locales/*` | `locale_spec` yeşil | P29-3 |
| [x] | P29-6 | Dokümanlar: 28, 03 §5c ve §9, 01 (V126, V127), 09 §0 9z29, 02 (mesaj), 11 §4.4, 12 §4, ADR-059, CLAUDE.md, README, CHANGELOG | `docs/*` | — | P29-5 |
| [ ] | P29-7 | **P29 doğrulaması (oyunda):** 09 §0 9z29; TR ve EN; V126, V127 | — | 28 kabul kriterleri oyunda | P29-6 |

## P30 · Hafifletme, 3.0.0 (2026-11-05)

Kullanıcı kararı (ADR-060): başka addonların daha iyi yaptığı özellikler çıkar, addon hafifler. Ayrıca eksik buff hatırlatıcısına iki iyileştirme (ADR-061). Eski aşamaların (P5, P8, P14-3, P16, P22-3, P22-6, P24–P27, P29) kaldırılan özelliklere ait satırları tarih olarak durur.

| | ID | Görev | Kabul | Bağımlı |
|---|---|---|---|---|
| [x] | P30-1 | **Müzayede kaldırılır**: `Modules/Auction`, `Services/AuctionData`, fiyat defteri; `Services/Prices` sadece Auctionator ve satıcı fiyatı | Müzayede sayfası, penceresi, tooltip fiyatı, meslek şeridi yok; toplama oturumu ve beceri rehberi Auctionator fiyatını kullanır | — |
| [x] | P30-2 | **Eğitim listesi kaldırılır**: `Modules/Training`, `Data/Training.lua`, What's Training? kaynağı (veri tazeleme) | Büyü kitabında panel yok; `sources.json`'da `whatstraining` yok | — |
| [x] | P30-3 | **Dikişsiz harita kaldırılır**: `Modules/Map`, `StitchedMap`, `MapLayers`, katman pin'leri, dünya haritası menüsü, OpenMap entegrasyonu, `Data/Map`, `MapMask` | Dünya haritası Blizzard'ın; Shift + sağ tık çalışır, OpenMap dikişsiz gösterirken bir şey kurmaz | — |
| [x] | P30-4 | **Zindan Rehberi kaldırılır**: `Modules/Dungeons`, `Data/Dungeons`, `Services/Upgrades`, kısayolu ve public API'si | Rehber penceresi ve kısayolu yok | — |
| [x] | P30-5 | **NPC bulucu, dürbün menüsü, Hizmetler ve Silahlar kaldırılır**: `Modules/Services`, `Modules/WeaponTrainers`, `NpcIndex`, `Locator`, `Tracking`, `Collector`, `Overview`, NPC pin'leri, `Data/NPCs`; başlatıcının sağ tıkı hızlı menü (`UI/Integrations/QuickMenu.lua`). Ölü widget'lar (List, ListRow, NumberBox, MoneyBox, ProgressBar, Drawer, PageSettings), 873 dil anahtarı, kullanılmayan Compat sarmalayıcıları, token'lar ve dokular gider. DB şema 2 eski veriyi siler | Dürbün menüsünde CraftBuddy bölümü yok; minimap'te sadece CraftBuddy waypoint pin'i; Genel bakış'ta sadece özellikler; testler geçer | — |
| [x] | P30-6 | **Takip yetenekleri eksik buff hatırlatıcısında**: Find Herbs, Find Minerals, Find Treasure (açık), class izleri (kapalı); takip menüsünde kapalıyken ikon; "Takip yetenekleri" kartı (17, ADR-061) | `tests/skills_spec.lua` takip testleri; oyunda V128 | — |
| [x] | P30-7 | **Savaşta atılan buff hemen düşer**: kısmi okuma (`Compat.ReadBuffs`), `Logic.CastKeys`, `Logic.Settle`; atış olayı sadece "savaşta da göster" açıkken (17, ADR-061) | Testte gizli auralarla savaşta Frost Armor atılınca ikon gider; oyunda V129 | — |
| [x] | P30-8 | Dokümanlar (CLAUDE.md, 00, 02, 03, 07, 17 …), ADR-060, ADR-061, CHANGELOG 3.0.0, README, CurseForge metni, skill'ler | Silinen özelliklere atıf sadece tarih ve ADR'lerde | P30-1 … P30-7 |
| [ ] | P30-9 | **P30 doğrulaması (oyunda):** 09 §0 9z30; temiz kurulum ve 2.4'ten yükseltme (eski ayarlar silinir, hata yok); Questie, OpenMap, Auctionator yanında; TR ve EN | 17 kabul kriterleri ve 9z30 oyunda | P30-8 |
| [x] | P30-10 | **CurseForge galerisi:** kaldırılan özelliklerin resimleri çıktı; Genel bakış ve arama önizlemeleri yenilenir (`tools/gallery/shoot.js`, mockup §7a, §7b) veya P10-8'deki oyun içi ekran görüntüleriyle değişir. *2026-11-05: mockup'tan kaldırılan özelliklerin bölümleri (1, 2, 3, 3j, 7d, 8, 9) çıktı, kenar çubukları, Genel bakış, arama, Hatırlatıcılar ve toast güncellendi; galeri 10'ar resimle yeniden üretildi (tasarım önizlemesi, CurseForge'a elle yüklenir)* | Galeride kaldırılan özellik görünmez | P30-8 |
| [x] | P30-11 | **Posta kutusunda Hepsini al kaldırılır** (kullanıcı isteği, 3.0.0 sonrası): `Conveniences/Mail.lua`, `Logic.MailStep`/`MailSummary`, `Compat` posta yardımcıları, sayfanın `Posta` bölümü, `mail` ayarı (şema 3 göçü) (13, ADR-062) | Gelen kutusunda CraftBuddy düğmesi yok; eski ayar silinir; `tests/db_spec.lua` göç testi | — |
| [x] | P30-12 | **Savaşta atılan buff, ikinci tur** (kullanıcı raporu: oyunda çalışmadı): savaştaki her okuma kısmi; aura alanları `pcall` ile; gizli spell ID'de son basılan büyü (`Compat.HookSpellPresses`, `Logic.TakePress`); silah büyüsü de atışla düşer; `/craftbuddy debug buffs` ve debug izi (17, ADR-061 eki) | `tests/skills_spec.lua`: dört gizleme biçiminde (secret, hiç yok, gizli tablo, okunamayan alan) Lightning Shield atınca ikon gider; gizli ID'de basılan büyü; oyunda P30-9 | — |
| [x] | P30-13 | **Baganator'da yükseltme ikonu** (kullanıcı raporu): CraftBuddy, Baganator'ın yükseltme kaynağı (`Modules/Gear/Baganator.lua`, `baganator` entegrasyonu; 12 §3, 20, ADR-063) | `tests/gearmodule_spec.lua`: kaynak kaydı ve cevaplar, kapalı durumlar, başka seçili kaynak; oyunda Baganator ile çantada ikon görünür | — |
| [x] | P30-14 | **Ölü yaratıkta görev işareti yok** (kullanıcı raporu): cesedin nameplate'inde sayı kalıyordu; `Compat.UnitIsDead`, `UNIT_HEALTH` (15 §Nameplate) | `tests/questmarks_spec.lua`: ölünce işaret gider, sonra açılan ceset plate'i işaretsiz, savaşta gizli ölüm savaş sonunda düşer | — |
| [x] | P30-15 | **OpenMap'in dikişsiz haritasında Shift + sağ tık geri** (kullanıcı isteği): `MapClick.OpenMapCursor`, `openmap` entegrasyonu (22, 12 §3, ADR-064) | `tests/mapclick_spec.lua`: dikişsiz haritada imlecin altındaki bölgeye waypoint; deniz, kapalı entegrasyon, eski ve bozuk API'de bir şey yok | — |

## P31 · Deri yüzülebilir ceset (2026-11-06)

Kullanıcı isteği: oyuncu Skinning biliyorsa yerdeki ceset deri yüzülebilirse parlasın, bir işaret çıksın; sade, ayarlardan açılıp kapanan (24 §Deri yüzülebilir ceset, ADR-065).

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P31-1 | **Araştırma:** cesedi işaretleyen addonlar (Forever Loot Sparkles, Lueur, There They Are, MySkinningReminder, SkinningTooltip); Forever'ın arayüz kaynağı (nameplate'in yumuşak hedef ikonu, `SetUnitCursorTexture`, `C_TooltipInfo.GetUnit`) ve GlobalStrings (`UNIT_SKINNABLE_LEATHER`), imleç dosyaları (`Skin` 131035, `UnableSkin` 131062), CMaNGOS'un beceri kuralı | 24 §Deri yüzülebilir ceset, ADR-065 | — |
| [x] | P31-2 | `CVarGuard`'da birden çok sahip: ayar hepsi bırakınca döner, biri bırakınca kalanın değeri | `tests/cvarguard_spec.lua` (iki sahip, devir, oyuncu kazanır) | — |
| [x] | P31-3 | Dokular `pelt` ve `glow` (üretici yumuşak kapsama alır), token'lar (`skin.*`, `beacon.shadow`, `beacon*` boyutları ve hareketi), `UI/Nameplates/Beacons.lua`, galeride önizleme (04 §4.2b) | `tests/textures_spec.lua`, `tests/gallery_spec.lua` | — |
| [x] | P31-4 | `Logic.SkinningRequired`, `CursorKind`, `SkinVerdict`, `InteractReach`; `Compat.UnitSkinnable`, `UnitCursorTexture`, `UnitLevel`, `UnitIsPlayer`, `UnitGUID`; `Modules/Professions/Skinning.lua`, kart, Genel bakış anahtarı, `/craftbuddy debug skinning`, TR/EN | `tests/skinning_spec.lua`: yakındaki ceset, ganimet, başkasının yağması, beceri yetmiyor, canlı/oyuncu/bitki, boss imleci, başka nameplate, savaş, öğrenme, kapatma/modül/güvenli mod, oyuncunun ayarları, balıkla birlikte, debug, kart | P31-2, P31-3 |
| [x] | P31-5 | Dokümanlar (24, 04, 01 V130–V132, 09 §0 9z31, ADR-065), CHANGELOG 3.2.0, CurseForge metni | Parite testi yeşil | P31-4 |
| [ ] | P31-6 | **Oyunda doğrulama:** 09 §0 9z31; V130–V132. *2026-11-06: kullanıcı denedi, önündeki cesette işaret nameplate'in altında çıkıyor* | 24 kabul kriterleri oyunda | P31-5 |
| [x] | P31-7 | **Aynı anda birden çok ceset** (kullanıcı isteği): `SoftTargetNameplateInteract` işaret çalıştıkça savaş dışında sürekli tutulur; nameplate'i olan her ceset parlar; oyuncu kapatırsa kartta not (24, ADR-065 eki) | `tests/skinning_spec.lua`: üç ceset aynı anda, savaşta bırakılır ve sonra yine tutulur, oyuncunun kapattığı yazılmaz; oyunda V130 | P31-4 |

## P32 · Uçuş ustasında süreler (2026-11-06)

Kullanıcı isteği: uçuş ustasında her yere tahmini kaç dakikada gidildiği görünsün (22 §Uçuş süreleri, ADR-066). Benzer addon: ForeverFlightPath (ayarda sarı bant).

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P32-1 | `Compat.GetTaxiMap`, `GetTaxiHops`, `GetTaxiCost`; `UI/Nav/FlightTimes.lua` (`Pure.Trip`, `Clock`, `Rows`, pencere), Ayarlar → Waypoint'te anahtar ve sarı bant, `settings.routes.flightTimes` (kapalı), token'lar, TR/EN | `tests/flighttimes_spec.lua`: ölçülen / yol / kaba süre, sıra, aktarma, tooltip, Türkçe, kapanma, güvenli mod, ayar | P17, P25-4 |
| [x] | P32-2 | Dokümanlar (22, 04, 01 V133, 12, 09 §0 9z32, ADR-066), CHANGELOG 3.3.0 | Parite testi yeşil | P32-1 |
| [ ] | P32-3 | **Oyunda doğrulama:** 09 §0 9z32; V133 | 22 kabul kriterleri oyunda | P32-2 |

## P33 · Yemi tuşla takma, fare tuşu, beceri rehberi düzeltmeleri (2026-11-10)

Kullanıcı isteği: balık tutarken yem otomatik takılsın (24 §Yemi tuşla takma, ADR-067). Aynı gün raporlar: balık tuşuna fare tuşu atanmıyor; "Cheapest skill-ups" penceresinin üstü kapanıyor, meslek penceresi kapanınca kapanmıyor, × yok.

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P33-1 | **Araştırma:** Forever'da yemi takan addonlar (One-Key Fishing: `SecureActionButtonTemplate`, `type = item`, `target-slot`; FishingForever: `/use item:… /use 16` makrosu); ADR-010'un gerekçesi (snippet) eylem düğmesine uymuyor | ADR-067 | — |
| [x] | P33-2 | `Logic.KeyMode` `lure` modu, `Logic.LureToApply`, `LureOutcome`; `Compat.SetOverrideClick`, `CreateItemButton`, `UsesKeyDown`, `IsUsableItem`; `Fishing.lua` tuşla yem (deneme, atlama, olaylar), kartta `Önce yemi tak` (`oneKey.lure`, kapalı), `/craftbuddy debug fishing` satırı, TR/EN | `tests/professions_spec.lua`: en güçlü kullanılabilir yem, tuş tekrar atar, süresi dolunca yeniden, savaş, takılamayan yem iki denemeden sonra atlanır, kenar, kapalı/oltasız/yemsiz/güvenli mod, düğme kurulamazsa | P20, P21-1 |
| [x] | P33-3 | Fare tuşu: yakalama ekranı kaplar, `OnMouseDown` (`Logic.MouseKey`: orta ve yan tuşlar, değiştiricilerle; sol/sağ tık vazgeçer) | `tests/professions_spec.lua`: `BUTTON4`, `SHIFT-BUTTON3`, sol/sağ tık | P20 |
| [x] | P33-4 | Beceri rehberi: `HIGH` strata, × düğmesi, meslek penceresinin `OnHide`'ı ile kapanma; `Util.Upper`/`Lower` kaçış dizilerini (para ikonu) bozmaz | `tests/professions_spec.lua` (pencere gizlenince, ×), `tests/util_spec.lua`, `tests/skillroute_spec.lua` (başlıkta ikon) | P21-4 |
| [x] | P33-5 | Dokümanlar (24, 01 V134–V135, 12, 09 §0 9z33, ADR-067, skill), CHANGELOG 3.4.0, CurseForge metni | Parite testi yeşil | P33-2 … P33-4 |
| [ ] | P33-6 | **Oyunda doğrulama:** 09 §0 9z33; V134–V135 | 24 kabul kriterleri oyunda | P33-5 |

## P34 · Beceri rehberi: taşınır, Forever'ın meslek penceresini izler (2026-11-10)

Kullanıcı isteği: "Cheapest skill-ups" penceresi taşınabilsin. Aynı gün rapor: ×'le kapatınca meslek penceresi yeniden açıldığında rehber gelmiyor. Forever'ın meslek penceresi Blizzard arayüz kaynağından okundu (01 "Meslek penceresi").

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P34-1 | Rehber pencerenin `OnShow`/`OnHide`'ını izler (`ADDON_LOADED` ile kancalar); × meslek değişince ya da pencere yeniden görününce biter; sekmelerin ötesine konur (`Guide.TabsOut`) | `tests/professions_spec.lua`: sekmelerin ötesi, kitap sayfası, × sonrası `TRADE_SKILL_SHOW` ve yeniden açılış | P33-4 |
| [x] | P34-2 | Taşıma: `UI.Movable` (`guidePlace`, satırlar da tutamak), sürüklerken yer değişmez; kartta `Yeri sıfırla`; TR/EN | `tests/professions_spec.lua`: sürükle, sakla, yeniden aç, sıfırla | P34-1 |
| [x] | P34-3 | Dokümanlar (24, 01, 09 §0 9z33), CHANGELOG 3.4.1 | Parite testi yeşil | P34-2 |
| [ ] | P34-4 | **Oyunda doğrulama:** 09 §0 9z33 (rehber kısmı) | 24 kabul kriterleri oyunda | P34-3 |
| [x] | P34-6 | **3.4.3, asıl neden** (kullanıcının `/craftbuddy debug errors` çıktısı): `ns.Events` bilinmeyen olayın (`TRADE_SKILL_UPDATE`) kaydını korumasız siliyordu, Forever bunda da hata veriyor; rehberin açılış/kapanış işleri ve Meslekler'in ayar dinleyicisi kapanıyordu. `UnregisterEvent` `pcall` ile | `tests/events_spec.lua` (bilinmeyen olay iki kez ve `OffAll`), `tests/professions_spec.lua` Forever gibi (`TRADE_SKILL_UPDATE` yok), stub `UnregisterEvent` bilinmeyen olayda hata verir | P34-5 |
| [x] | P34-5 | **3.4.2, kullanıcı raporu "ekran hiç açılmıyor":** 3.4.1'in "kitap sayfası öndeyken gizlen" kuralı kalktı (genel bakış ya da bir addonun sayfası meslek açıkken de önde kalabiliyor); `/craftbuddy debug guide` (V135), TR/EN | `tests/professions_spec.lua`: kitap sayfası öndeyken görünür, debug satırı | P34-1 |

## P35 · Beceri rehberinde sekmeler ve yükseltmeler (2026-11-11)

Kullanıcı isteği: "Cheapest skill-ups" penceresinin üstüne filtre gibi sekmeler (yeşil, sarı, "kırmızı" = turuncu); bir de yükseltmeler, ok işaretiyle: Pawn, ForeverGear yüklüyse onların yükseltme dediği meslek eşyaları; kullanılan yükseltme addonu ayarlardan seçilsin (24 §Sekmeler ve yükseltmeler, ADR-068).

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P35-1 | **Araştırma:** Pawn'ın başka addonlar için sözleşmesi (`PawnShouldItemLinkHaveUpgradeArrow`, bütçe, `PawnIsInitialized`; `PawnRegisterThirdPartyBag` Pawn'ın çanta oklarını kapatır) VgerMods/Pawn kaynağından; ForeverGear'ın `ForeverGearAPI`'si (apiVersion 2) ForeverGear 1.3.43'ün `API.lua`'sından | ADR-068, 12 §3 | — |
| [x] | P35-2 | `Services/Upgrades` (kaynak kaydı, `Otomatik` sırası, `CRAFTBUDDY_UPGRADES_CHANGED`), Pawn ve ForeverGear yumuşak entegrasyonları, Ekipman modülünün `craftbuddy` kaynağı | `tests/upgrades_spec.lua`, `tests/gearmodule_spec.lua` | P15 |
| [x] | P35-3 | `Logic.SkillUpPlan` renk süzgeci, `ColorCounts`, `UpgradeCandidates`, `UpgradePlan`; `UI.Segmented` işaretli seçenekler (`dot`, `icon`, `SetOptionTexts`), galeride | `tests/professions_spec.lua` (Logic), `tests/controls_spec.lua` | P21-4 |
| [x] | P35-4 | Rehberde sekmeler (saklanır), Yükseltmeler listesi, her sekmede yeşil ok, tooltip satırı, yeniden sorma; kartta `Yükseltmelerin kaynağı`; `/craftbuddy debug guide` satırı; TR/EN | `tests/professions_spec.lua`: renk sekmeleri ve sayıları, Pawn ile liste ve oklar, ekipman değişince yeniden, `nil` sonra yeniden, kaynak yok, sayfa satırı | P35-2, P35-3 |
| [x] | P35-5 | Dokümanlar (24, 12, 04, 01 V136, 09 §0 9z34, ADR-068, mockup), CHANGELOG 3.5.0 | Parite testi yeşil | P35-4 |
| [ ] | P35-6 | **Oyunda doğrulama:** 09 §0 9z34; V136 (Pawn ve ForeverGear kuruluyken) | 24 kabul kriterleri oyunda | P35-5 |

## P36 · Balıkçılık oturumu silah alınca biter (2026-11-11)

Kullanıcı isteği: balıkçılık oturumu oyuncu eline silah alınca kendiliğinden dursun, bir dakika beklesin, sonra oturum penceresi de kapansın (24 §Silah alınca biter, ADR-069).

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P36-1 | `Logic.WeaponEndsSession`, `SESSION_LINGER`; `Sessions` ana eli sadece balıkçılık oturumu varken dinler, silahla durdurur, `Finished`/`Dismiss`; `Hud` biten oturumu bir dakika gösterir (`… · bitti`, ×); kartta `Silah alınca bitir` (açık); TR/EN | `tests/professions_spec.lua`: silah, boş el, yan el, olta; bir dakika sonra kapanır; ×, yeni oturum, boş oturum, ayar, madencilik | P20 |
| [x] | P36-2 | Dokümanlar (24, ADR-069, 09 §0 9z35), CHANGELOG 3.6.0 | Parite testi yeşil | P36-1 |
| [ ] | P36-3 | **Oyunda doğrulama:** 09 §0 9z35 | 24 kabul kriterleri oyunda | P36-2 |

## P37 · Rehberden tarife git (2026-11-11)

Kullanıcı isteği: beceri rehberindeki bir eşyaya tıklayınca meslek penceresinin soldaki listesi o tarife gitsin (24 §Beceri rehberi).

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P37-1 | **Araştırma:** Forever'ın Blizzard_Professions'ı (`forever` dalı) `C_TradeSkillUI.OpenRecipe` → `OPEN_RECIPE_RESPONSE` → listede seçip kaydırma; API istemcide var (CraftBuddyProbe) | 24, V137 | P34 |
| [x] | P37-2 | `Compat.OpenRecipe`/`CanOpenRecipe`; rehber satırları tıklanınca tarifi açar (sürükleme ve sağ tık açmaz), üstüne gelince aydınlanır, tooltip satırı; `/craftbuddy debug guide`; TR/EN | `tests/skillroute_spec.lua`: tık, sürükleme, sağ tık, ışık, tooltip, API'siz istemci | P37-1 |
| [x] | P37-3 | Dokümanlar (24, 01 V137, 09 §0 9z36), CHANGELOG 3.7.0 | Parite testi yeşil | P37-2 |
| [ ] | P37-4 | **Oyunda doğrulama:** 09 §0 9z36; V137 | 24 kabul kriterleri oyunda | P37-3 |

## P38 · Balık tuşu yeteneği silmez (2026-11-11)

Kullanıcı raporu (kritik): CraftBuddy'de balık tuşu atayınca, tuş bir yeteneğe atalıysa o yeteneğin ataması siliniyor. Çözüm: CraftBuddy atamaları hiç yazmaz, tuş sadece olta eldeyken balık tutar (24 §Tek tuşla balık, ADR-070).

| Durum | ID | Görev | Kabul kriteri | Bağımlılık |
|---|---|---|---|---|
| [x] | P38-1 | `oneKey.key` ayarı, `Logic.FishingKeys`, `Logic.KeyMode` `pole`; override sadece olta eldeyken (`PLAYER_EQUIPMENT_CHANGED` 16); `SetKey`/`ClearKeys` atama yazmaz, `Compat.BindKey` kaldırıldı; eski `CRAFTBUDDY_FISHING` tuşu bir kez ayara alınır ve sohbette söylenir; olta yokken `CRAFTBUDDY_FISHING` tuşu "olta tak" der; `/craftbuddy debug fishing` `pole in hand`; TR/EN | `tests/professions_spec.lua`: atamalar hiç yazılmaz, olta/silah/boş el/yan el, yeteneğe yeniden atanan tuş, eski tuşun alınması ve tek mesaj, tuşu kaldır, savaş, fare tuşu | P20, P33 |
| [x] | P38-2 | Dokümanlar (24, ADR-070, ADR-041 notu, 01 V138, 09 §0 9z17 ve 9z37), CHANGELOG 3.7.1 | Parite testi yeşil | P38-1 |
| [ ] | P38-3 | **Oyunda doğrulama:** 09 §0 9z37; V138 | 24 kabul kriterleri oyunda | P38-2 |

## P10 · Cila ve yayın

| | ID | Görev | Kabul | Bağımlı |
|---|---|---|---|---|
| [x] | P10-1 | Yerelleştirme geçişi (11 §8–9): pseudo-loc (`/craftbuddy debug locale long`), tüm ekranlar TR × EN × iki terim modu, hardcode metin taraması, kesilen metinlere tooltip, sözlük tutarlılığı | 11 §9 kabul kriterlerinin tamamı | P8-3, P7-5, P11-9, P12-15 |
| [x] | P10-2 | Performans: `/craftbuddy debug perf` (`debugprofilestop`), bütçe kontrolü (02 §Performans) | Pencere açık + 4 takip aktif: < 0.1 ms/frame ortalama | P8-3, P11-9, P12-15 |
| [x] | P10-3 | Taint kontrolü: `taintLog`, savaşta menü ve pin kullanımı | Taint kaydı temiz | P8-3, P11-9, P12-15 |
| [x] | P10-3b | **Uyumluluk test geçişi** (12 §6): popüler set, UI overhaul, minimap seti, yükleme sırası. Sonuçları 12 §4 tablosunun "Forever'da" sütununa işle | 12 §7 kabul kriterlerinin tamamı | P8-3, P11-9, P12-15 |
| [x] | P10-4 | Paketleme: `.pkgmeta` (sadece `CraftBuddy/` paketlenir), `CHANGELOG.md` (TR + EN), sürüm etiketi, CurseForge Forever flavor, CurseForge açıklaması ve ekran görüntüleri **iki dilde**. *`.pkgmeta`, `CHANGELOG.md`, `.github/workflows/release.yml` (etiket → test → packager → GitHub release + CurseForge), `docs/curseforge/PROJECT.md` (alanlar, iki dilli açıklama, logo). Beta kapalıyken `1.0.0-beta.1` Beta dosyası olarak yüklendi (2026-10-24, proje `1762075`, moderasyon bekliyor); galeriye şimdilik mockup'tan iki dilde tasarım önizlemeleri (`tools/gallery/shoot.js`, `docs/curseforge/gallery/`, 2026-10-25, ADR-034); oyundan ekran görüntüleri ve temiz kurulum testi çıkışta (4 Kasım)* | Paket zip'i temiz kurulumda çalışır | P10-1 |
| [x] | P10-5 | **1.0.0 yayını**. *Kullanıcı kararıyla (2026-10-24, ADR-031) P10-1 … P10-3b'den önce, Release olarak etiketle yayınlandı; o geçişler ve oyun içi doğrulamalar çıkıştan sonra 1.0.x ile kapanır* | — | P10-2, P10-3, P10-3b, P10-4 |
| [x] | P10-6 | **1.1.0 yayını**: Zindan Rehberi (P16) ve adım adım yol tarifi (P17). *Kullanıcı kararıyla (2026-10-25, ADR-034) P16-11 ve P17-7 oyun içi doğrulamalarından önce Release olarak etiketle yayınlandı; galeri tasarım önizlemeleriyle. Doğrulamalar çıkışta, bulunan hatalar 1.1.x ile* | Paket CurseForge'da Release; değişiklik notu iki dilde | P16-2 … P16-10, P17-2 … P17-6 |
| [x] | P10-7 | **1.2.0 yayını**: Destek sayfası (P18). *2026-10-25'te Actions → Release → Run workflow ile yayınlandı (CurseForge'da Release, GitHub release `1.2.0`). CurseForge açıklaması ve bağış butonu elle (P18-3)* | Paket CurseForge'da Release; değişiklik notu iki dilde | P18-1, P18-2 |
| [x] | P10-9 | **1.4.0 yayını**: Savaş Yazısı (P19). *2026-10-28'de kullanıcı kararıyla P19-5 oyun içi doğrulamasından önce, Actions → Release → Run workflow ile (CurseForge'da Release, GitHub release `1.4.0`). CurseForge açıklaması elle (`docs/curseforge/PROJECT.md`)* | Paket CurseForge'da Release; değişiklik notu iki dilde | P19-2 … P19-4 |
| [x] | P10-10 | **1.5.0 yayını**: Meslekler (P20, P21), backlog (P22), Destek teşekkür kartı (P18-5) ve Savaş Yazısı CVar'larının CVarGuard'a geçişi. *2026-10-28'de kullanıcı kararıyla oyun içi doğrulamalardan (P20-8, P21-5, P22-8) önce, Actions → Release → Run workflow ile. İki dal (`claude/sleepy-edison-hahs4i`, `claude/vibrant-tesla-b8idyt`) 1.4.0'dan sonra birleştirildi; numaraları kaydırıldı (ADR-040…045, V82…V93, P20…P22, 9z17…9z20, doküman 24, mockup §3m)* | Paket CurseForge'da Release; değişiklik notu iki dilde | P20-2 … P22-7 |
| [x] | P10-11 | **2.0.0 yayını**: arayüz yenilemesi (P23-1 … P23-18). *2026-10-29'da kullanıcı kararıyla P23-19 oyun içi doğrulamasından önce, PR #11 merge edilip Actions → Release → Run workflow ile (CurseForge'da Release, GitHub release `2.0.0`). CurseForge açıklaması elle (`docs/curseforge/PROJECT.md`, 2.0 adlarıyla güncel)* | Paket CurseForge'da Release; değişiklik notu iki dilde | P23-18 |
| [x] | P10-12 | **2.2.0 yayını**: dikişsiz dünya haritası (P24) ve müzayede (P26); hiç yayınlanmayan 2.1.0'ın notu bu sürüme katıldı. *2026-11-01'de kullanıcı kararıyla P24-10 ve P26-8 oyun içi doğrulamalarından önce, PR merge edilip Actions → Release → Run workflow ile. Galeri 20 resim (2–5: müzayede ve harita, `tools/gallery/shoot.js`); CurseForge açıklaması, özeti, kategorisi ve resimleri elle (`docs/curseforge/PROJECT.md`)* | Paket CurseForge'da Release; değişiklik notu iki dilde | P24-9, P26-7 |
| [x] | P10-13 | **2.3.0 yayını**: harita katmanları ve araçları (P25), P27'nin "Sonra" işleri, beceri yolu (P21-4b), minimap karoları (P25-19), kavisli rotalar (P25-20), ilk veri tazelemesi (P28). *2026-11-03'te kullanıcı kararıyla P25-18 ve P27-12 oyun içi doğrulamalarından önce, Actions → Release → Run workflow ile. CurseForge açıklamasının "2.3'te yeni" bölümü `docs/curseforge/PROJECT.md`'de; açıklama ve galeri elle* | Paket CurseForge'da Release | P25-17, P27-11 |
| [x] | P10-14 | **2.4.0 yayını**: Eğitim listesi (P29-1 … P29-6), veri tazelemesinde What's Training?. *2026-11-04'te kullanıcı kararıyla P29-7 oyun içi doğrulamasından önce, PR merge edilip Actions → Release → Run workflow ile. CurseForge açıklamasının "2.4'te yeni" bölümü `docs/curseforge/PROJECT.md`'de; açıklama elle* | Paket CurseForge'da Release | P29-6 |
| [x] | P10-15 | **2.4.1 yayını**: Hasar sayıları önizlemesinde font değiştirince çıkan `SetFont` hatası (örnekler boyutlarını saklamıyordu; test stub'ı artık `SetFont` argümanlarını oyundaki gibi denetliyor). *2026-11-05'te kullanıcı kararıyla oyun içi doğrulamadan önce, PR #29 merge edilip Actions → Release → Run workflow ile* | Paket CurseForge'da Release | — |
| [x] | P10-16 | **3.0.0 yayını**: hafifletme (P30-1 … P30-5), takip yetenekleri (P30-6), savaşta atılan buff (P30-7). *2026-11-05'te kullanıcı kararıyla P30-9 oyun içi doğrulamasından önce, PR merge edilip Actions → Release → Run workflow ile. CurseForge açıklaması ("3.0'da yeni") ve 10'ar resimlik galeri `docs/curseforge/PROJECT.md`'de; ikisi de elle yüklenir* | Paket CurseForge'da Release; değişiklik notu iki dilde | P30-8 |
| [x] | P10-17 | **3.1.0 yayını**: Baganator'da yükseltme ikonu (P30-13), savaşta atılan buff ikinci tur (P30-12), ölü yaratıkta görev işareti yok (P30-14), posta kutusunda Hepsini al kaldırıldı (P30-11). *2026-11-05'te kullanıcı kararıyla oyun içi doğrulamadan önce, PR merge edilip Actions → Release → Run workflow ile. CurseForge açıklamasının "3.1'de yeni" bölümü ve `07-conveniences.png` elle* | Paket CurseForge'da Release | P30-11 … P30-14 |
| [x] | P10-18 | **3.1.1 yayını**: OpenMap'in dikişsiz haritasında Shift + sağ tık (P30-15). *2026-11-05'te kullanıcı kararıyla oyun içi doğrulamadan önce, PR merge edilip Actions → Release → Run workflow ile* | Paket CurseForge'da Release | P30-15 |
| [ ] | P10-8 | **Galeri:** tasarım önizlemelerini (ADR-034) oyundan iki dilde ekran görüntüleriyle değiştir, CurseForge → Images. *P10-4'ten ayrıldı* | Galeride "Design preview" yazan resim kalmadı | P10-4 |

---

## Backlog (1.1+)

Öncelik sırası kullanıcıyla belirlenir.

- ~~Nav Pill~~ → P11-8.
- ~~Yön oku: tahmini varış süresi (`GetUnitSpeed`)~~ → yapıldı (2026-10-26, 14 §Uygulama notları (P11-8), V90).
- ~~Kolaylıklar: karakter başına ayar, "en az X altın bırak" eşiği, minimap butonu hızlı menüsünde otomasyon anahtarları, yeni kolaylık kartları~~ → eşik 2026-10-26, kalanı P22-4.
- ~~Silah alt menüsü (tek tek silah takibi)~~ → P22-3.
- ~~Meslek rütbe filtresi~~ → P22-2.
- ~~Yiyecek satıcısında "seviyene uygun en iyi yiyecek/içecek"~~ → P22-5.
- Yeni hizmet kategorileri: ~~uçuş ustası, banka, mühimmat, zehir, reagent, stable master~~ (P14-3), ~~müzayede, posta kutusu, pet trainer~~ (P22-6), ~~binicilik eğitmeni~~ (P27-1).
- ~~Kıtalar arası ulaşım ipuçları~~ → P17 (adım adım yol tarifi).
- ~~Eğitmen penceresi açılınca "Burada öğrenebileceklerin" bildirimi~~ → silah ustasında yapıldı (2026-10-26, 05 §Silah ustasında not). Sınıf eğitmeni için zaten P14-2 hatırlatıcısı var.
- ~~Gamepad navigasyonu~~ → P22-7.
- ~~Meslekler önerileri~~ → P21 (kullanıcının seçtikleri). Toplama noktası hafızası şimdilik yapılmıyor.

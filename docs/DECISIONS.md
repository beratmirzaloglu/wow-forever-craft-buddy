# Mimari Karar Kayıtları (ADR)

Yeni bir karar alındığında en alta ekle. Format: Bağlam → Karar → Sonuçlar. Bir karar değişirse eskisini silme; "Yerine: ADR-0xx" notu düş.

---

## ADR-001 · Hedef: WoW Forever, Mainline API, özellik yoklaması
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Bağlam:** Forever, 2004 dünyasını modern (Mainline) UI mimarisiyle sunuyor. Interface 16001. `GetSpellInfo`, `GetNumSkillLines` gibi klasik API'ler yok. `WOW_PROJECT_ID` build'den build'e değişmiş (1 → 18).
**Karar:** Nestie Mainline API'sine göre yazılır. Proje kimliğiyle dallanma yapılmaz. Tüm riskli API'ler `Core/Compat.lua` içinde yoklanır.
**Sonuçlar:** Forever güncellemelerinde kırılma tek dosyada düzeltilir. Classic Era desteği hedef değildir.

## ADR-002 · Harici kütüphaneye zorunlu bağımlılık yok
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Bağlam:** HereBeDragons, LibDBIcon gibi kütüphaneler `WOW_PROJECT_ID` kontrolleri yüzünden Forever'da sessizce yüklenmeyebilir. Forever sürümleri belirsiz.
**Karar:** Geometri, minimap pin'leri, minimap butonu ve olay sistemi Nestie içinde yazılır. TomTom sadece opsiyonel entegrasyon (`OptionalDeps`).
**Sonuçlar:** Biraz daha fazla kod. Karşılığında tam kontrol ve sıfır dış kırılma riski.
**Not (ADR-012):** LibDBIcon ve LibDataBroker gömülmez ama başka bir addon yüklemişse uyumluluk için kullanılır.

## ADR-003 · Birincil yüzey: minimap dürbün menüsü
**Tarih:** 2026-10-15 · **Durum:** Kabul · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Kullanıcı, en yakın eğitmen ve satıcıların minimap'in üstündeki dürbün menüsünden tiklenip minimap'te görünmesini istedi.
**Karar:** `Services/Tracking` kayıt sistemi kurulur. Modüller takip edilebilir öğeler kaydeder. Bunlar `Menu.ModifyMenu` ile dürbün menüsüne eklenir, minimap ve dünya haritasında pin olarak çizilir. Desteklenen kanca yoksa Nestie'nin kendi butonu aynı menüyü açar.
**Sonuçlar:** Ana pencere ikincil hale gelir (detay, ayarlar, gelecekteki modüller). Yeni kategori eklemek otomatik olarak menüye ve haritaya yansır.

## ADR-004 · Statik NPC verisi Questie'den üretilir, lisans GPL-3.0
**Tarih:** 2026-10-15 · **Durum:** Kabul · **3.0'dan beri sadece görev hedefleri (ADR-060)**

**Bağlam:** Menzil dışındaki NPC'ler API ile sorgulanamaz. Questie, Forever'ı destekleyen, konum, bayrak ve satıcı verisi olan en kapsamlı açık kaynak veritabanı. Lisansı GPL-3.0.
**Karar:** `tools/build-data` Questie DB'sinden kompakt `Generated.lua` üretir. Nestie GPL-3.0 lisanslanır ve Questie'ye atıf yapar.
**Sonuçlar:** Veri güncellemesi = veri hattını yeniden çalıştırmak. Forever'a özgü içerik için ADR-005.

## ADR-005 · Kendi kendini tamamlayan veri: Collector
**Tarih:** 2026-10-15 · **Durum:** Kabul · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Forever yeni bölgeler, NPC'ler ve ırk getiriyor. Questie'nin Forever verisi eksik olabilir.
**Karar:** Oyuncunun etkileşime girdiği NPC'ler (satıcı, eğitmen penceresi) otomatik sınıflandırılıp kaydedilir ve çalışma anında birleştirilir. Dışa aktarma ile repo'ya geri beslenir.
**Sonuçlar:** Veri zamanla kendiliğinden iyileşir. Secret value korumaları zorunlu.

## ADR-006 · Arayüz dili oyun locale'inden bağımsız, varsayılan Türkçe
**Tarih:** 2026-10-15 · **Durum:** Değiştirildi. Yerine: ADR-011

**Bağlam:** WoW'un Türkçe istemcisi yok. Türk oyuncular genelde `enUS`/`enGB` istemci kullanır.
**Karar:** Dil Nestie ayarıdır (`trTR` varsayılan, `enUS` seçilebilir). NPC ve bölge isimleri oyun verisinden (İngilizce) gelir.
**Sonuçlar:** Dil değişimi `/reload` ister (basitlik için).

## ADR-007 · Inter fontu paketlenir
**Tarih:** 2026-10-15 · **Durum:** Öneri (V28 sonrası kesinleşir) · Yedek font ADR-014 ile değişti

**Bağlam:** Varsayılan WoW fontunun Türkçe karakterleri (ğ, ş, ı, İ) doğru çizip çizmediği belirsiz. Ayrıca modern, sade bir görünüm hedefleniyor.
**Karar:** Inter (SIL OFL 1.1) Regular / Medium / SemiBold paketlenir. Yüklenemezse ~~`FRIZQT__.TTF`~~ **`Fonts\ARIALN.TTF`**'ye düşülür (V27: FRIZQT Türkçe çizmiyor, bkz. ADR-014).
**Sonuçlar:** Yaklaşık 1 MB ek boyut. OFL lisans dosyası `Media/Fonts/` içinde tutulur.
**Not (P6-1):** Inter 4.1 resmi sürüm paketinden (`github.com/rsms/inter/releases`, `extras/ttf/`) sabit ağırlıklı üç TTF alındı (toplam ~1.2 MB) ve lisans `Media/Fonts/Inter-OFL.txt` olarak eklendi. Değişken font kullanılmaz: istemci ağırlık ekseni seçemez.

## ADR-008 · Saf mantık WoW API'sinden ayrılır
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Karar:** Hesap yapan kod (`Logic.lua`, `Geo.Pure`, `Locator` sıralaması, `classify`) parametre alır, global WoW API'si çağırmaz. Offline test edilir.
**Sonuçlar:** Oyunu açmadan hızlı geri bildirim. Claude oturumları testle doğrulama yapabilir.

## ADR-009 · MVP'de mesafe kuş uçuşu
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Karar:** Aynı kıtada düz çizgi mesafe. Başka kıtadaki sonuçlar mesafesiz, ayrı grupta. Rota ve ulaşım bilgisi 1.1+.
**Sonuçlar:** Nadiren "en yakın" yanıltıcı olabilir (dağ ve su engelleri). Tooltip'te "kuş uçuşu" notu.

## ADR-010 · Secure template kullanılmaz
**Tarih:** 2026-10-15 · **Durum:** Kabul · **Tek istisna: yemi takan eylem düğmesi (ADR-067)**

**Bağlam:** Forever'da secure snippet'ler derlenmiyor (bildirilmiş bug). Nestie'nin protected eyleme ihtiyacı yok.
**Karar:** Hiçbir `Secure*Template` kullanılmaz. Blizzard UI'ına sadece `Menu.ModifyMenu`, `hooksecurefunc`, `TooltipDataProcessor` ve data provider'larla dokunulur.
**Sonuçlar:** Savaşta da güvenle çalışır, taint riski en düşük.

## ADR-011 · Tam iki dilli addon: Türkçe ve İngilizce
**Tarih:** 2026-10-15 · **Durum:** Kabul · ADR-006'nın yerine

**Bağlam:** Kullanıcı, addonun baştan sona Türkçe ve İngilizce desteklemesini istedi. Addon CurseForge'da yayınlanırsa kullanıcıların çoğu Türkçe bilmeyecek; Türk oyuncular ise oyunu İngilizce istemciyle oynuyor ve oyun terimlerini çoğu zaman İngilizce kullanıyor.
**Karar:**
- Kullanıcıya görünen **her** metin (pencere, dürbün menüsü, tooltip, sohbet, ayarlar, kısayol isimleri) iki dilde bulunur. `enUS` ve `trTR` anahtar kümeleri parite testiyle birebir tutulur.
- İlk girişte iki dilli bir pencereyle dil sorulur. Seçilmezse varsayılan English.
- Dil değişimi **anında** uygulanır (proxy `L`, `UI.Text` kaydı, `NESTIE_LANGUAGE_CHANGED`). `/reload` gerekmez.
- Türkçe arayüzde "Oyun terimleri: Türkçe / Orijinal" ayarı: silah, meslek, sınıf, rütbe ve NPC unvanları için. Türkçe terimlerde tooltip "Oyundaki adı" satırını gösterir.
- Özel isimler (NPC, bölge, şehir, kıta) oyun istemcisinden gelir ve çevrilmez.
- Metinler isimli yer tutucular ve çoğul formlarıyla yazılır; özel isimlere Türkçe ek yapıştırılmaz.
**Sonuçlar:** Her yeni özellik iki dilde yazılmadan "bitti" sayılmaz. Biraz daha fazla altyapı (Locale API, Display servisi, WelcomeDialog), karşılığında tutarlı ve genişletilebilir bir yerelleştirme. Üçüncü bir dil eklemek tek bir `Locales/xxXX.lua` dosyasıdır. Ayrıntılar: `11-LOCALIZATION.md`.

## ADR-012 · Diğer addonlarla uyumluluk birinci sınıf gereksinim
**Tarih:** 2026-10-15 · **Durum:** Kabul · ADR-002'yi genişletir

**Bağlam:** Kullanıcı, Nestie'nin popüler addonlarla (Questie, TomTom, ElvUI, minimap ve buton toplayıcı addonlar vb.) birlikte hatasız çalışmasını istedi. Nestie "toplu" bir addon olduğu için çok sayıda yüzeye (minimap, dünya haritası, dürbün menüsü, tooltip, satıcı ve eğitmen olayları) dokunuyor; çakışma riski yüksek.
**Karar:**
- Nestie başka addonların veya Blizzard'ın sahip olduğu hiçbir şeyi değiştirmez; sadece ekler (`Menu.ModifyMenu`, `hooksecurefunc`, data provider).
- Pin'ler isimsiz tek bir katman frame'inde; tooltip'ler ortak `GameTooltip` yerine `NestieTooltip`.
- LibDBIcon ve LibDataBroker **gömülmez**; başka bir addon yüklemişse kullanılır (ADR-002 ile uyumlu yumuşak entegrasyon).
- Tüm entegrasyonlar `Core/Integrations.lua` kaydında, tek tek kapatılabilir; `/nestie safe` ile hepsi bir anda devre dışı kalır.
- Yayın, uyumluluk test geçişi (P10-3b) olmadan yapılmaz.
**Sonuçlar:** Biraz daha fazla dikkat ve test yükü. Karşılığında kullanıcıların mevcut addon setleriyle güvenle kurabileceği bir addon. Ayrıntılar: `12-COMPATIBILITY.md`.

## ADR-013 · Güvenli mod `/reload` sonrasında da açık kalır
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Bağlam:** 12 §5 güvenli modu "bu oturum için" tanımlıyordu. Ama `Menu.ModifyMenu` gibi kancalar kurulduktan sonra kaldırılamaz; P1-8 kabulü ise "güvenli modda hiçbir kanca kurulmuyor" diyor. Sorun girişte kurulan bir kancadan geliyorsa, sadece çalışma anında açılan bir güvenli mod onu dışarıda bırakamaz.
**Karar:** `/nestie safe` `NestieDB.safeMode = true` yazar ve `/nestie safe off` diyene kadar açık kalır. Açıkken entegrasyonlar devre dışı kalır; kancalar kurulmadan önce ve geri çağrılarında `ns.Integrations:IsSafeMode()` kontrol eder, `NESTIE_SAFE_MODE_CHANGED` mesajını dinleyip gizlenir. Her girişte sohbete tek satır hatırlatma basılır.
**Sonuçlar:** Kullanıcı `/nestie safe` + `/reload` ile Nestie'nin girişte kurduğu kancaları da devre dışı bırakıp sorunu ayırabilir. Unutulma riski girişteki hatırlatmayla karşılanır.

## ADR-014 · Türkçe metin asla FRIZQT ile çizilmez
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Bağlam:** P0-2 font testi (V27): oyunun varsayılan fontu `FRIZQT__` (ve `skurri`, `MORPHEUS`) `ğ Ğ ş Ş İ` harflerini çizmiyor, yerine kutu basıyor. "Silah eğitmeni", "İçecek" gibi temel kelimeler bozuluyor. `ARIALN` tüm Türkçe harfleri çiziyor. Blizzard'ın `GameFont*` font objeleri `enUS` istemcide FRIZQT kullanır; sohbet çerçevesi ise ARIALN kullandığı için sohbet mesajları sorunsuz.
**Karar:**
- Nestie'nin çizdiği her metin Nestie'nin kendi font objeleriyle (`NestieFont*`) çizilir; dosya sırası **Inter → `Fonts\ARIALN.TTF`**. `GameFont*` objeleri ve FRIZQT Nestie metni için kullanılmaz.
- Nestie metninin Blizzard'ın çizdiği bir yüzeyde göründüğü yerlerde Nestie, sadece **kendi öğelerinin** fontunu değiştirir: dürbün menüsünde kendi satırlarına element initializer ile (doğrulama: `/nprobe menu`), `NestieTooltip` satırlarına kendi font objesiyle. Blizzard'ın paylaşılan font objeleri değiştirilmez (12 §2).
- Font değiştirilemeyen Blizzard yüzeyleri (Key Bindings ekranı, Blizzard Ayarlar listesi) bilinen sınırlamadır; P7-4'te ele alınır (seçenekler: bu metinleri `ğ ş İ` gerektirmeyecek şekilde yazmak veya sınırlamayı kabul etmek).
**Sonuçlar:** Inter (V28) çalışmasa bile Türkçe arayüz okunur kalır. Menü satırları gibi havuzlanan Blizzard frame'lerinde font değişikliğinin başka satırlara sızmaması P4-2'de doğrulanmalı.

**Ek (2026-10-15, P0-2 1. tur):** `/nprobe menu` testinde B satırı ARIALN'e geçmedi. Sebep Blizzard_Menu'nün **Compositor**'ı: menü satırlarındaki FontString'ler `frame:AttachFontString()` ile havuzdan gelir ve compositor bunların metatable'ını değiştirir. `SetFont`, `fontStringDisallowedFunctions` listesindedir: `__index` boş bir fonksiyon döndürür, çağrı **hata vermeden hiçbir şey yapmaz**. Probe sayacı (`fontStringsChanged = 1`) bu yüzden yanıltıcıydı. `SetFontObject` engelli değildir; Blizzard'ın menü rehberi (`11_0_0_MenuImplementationGuide.lua`) font değişikliğini bu yolla gösterir. Uygulama kuralı:
- Nestie menü satırının fontu, **kendi element description'ına** eklenen initializer içinde `button.fontString:SetFontObject(NestieFontMenu)` ile değişir; ardından `fontString:SetTextToFit(text)` (menü satır genişliğini initializer'lardan sonra ölçer). Blizzard'ın öğelerine ve root description'a initializer eklenmez.
- `NestieFontMenu`, `CreateFont` ile bir kez oluşturulan Nestie font objesidir (Inter → ARIALN).
- Sızma sorunu yok: satır serbest bırakılınca havuz `SetToDefaults()` çağırır, yeniden alınınca compositor `SetFontObject("GameFontHighlight")` uygular.
- `DisableCompositor()` kullanılmaz: menünün tamamını etkileyen, Blizzard'a ait bir ayardır (12 §2).
**Ek (P6-2):** Kopya fontun dosyası artık Inter Regular (kaynak fontla aynı boyut); Inter yüklenemezse ARIALN bir punto büyük. Satırlar yine sadece kendi initializer'larıyla değişir.
**Ek (P7-4):** Key Bindings ekranı Blizzard'ın fontuyla (FRIZQT) çizilir ve değiştirilemez. Türkçe kısayol adları `ğ Ğ ş Ş İ` içermeyecek şekilde yazılır (`Nestie'yi aç veya kapat`, `En yakın tamirciye waypoint`, `En yakın class trainer'a waypoint`; sınıf eğitmeni için oyunun orijinal terimi). `tests/launchers_spec.lua` bunu denetler. Blizzard Ayarlar listesinde Nestie'nin adı ve Addon Compartment satırı TOC başlığından gelir ve zaten bu harfleri içermez.
**Oyunda doğrulandı (2. tur):** B satırı `SetFontObject` ile `Fonts\ARIALN.TTF`'e geçti, `ğ ş İ` doğru çizildi (`tools/probe-results/menu-test.png`). A satırının fontu FRIZQT değil, EllesmereUI'nin değiştirdiği `Expressway.TTF`'ti ve `İ` kutu çıktı: UI addonları Blizzard'ın font objelerini değiştirebilir ve onların fontları da Türkçe çizmeyebilir. Bu, Nestie metninin her zaman kendi font objeleriyle çizilmesi kuralını güçlendirir.

## ADR-015 · Açık doğrulamalar, onları kullanan görevde kapanır
**Tarih:** 2026-10-15 · **Durum:** Kabul

**Bağlam:** P0-2 1. turu kritik maddeleri (V02, V07, V09, V13) netleştirdi. Kalan satırların bir kısmı NPC etkileşimi, başka şehir veya başka karakter gerektiriyor (V23, V29, V31, V32), bir kısmı henüz yazılmamış koda bağlı (V28 Inter). Beta 21 Ekim'de kapanıyor, çıkış 4 Kasım; arada oyunda test yapılamayabilir. P0-5 kabulü: "belirsiz madde kalmadı veya ADR ile kayıt altına alındı".
**Karar:** P1–P4 bu maddeleri beklemez. Her açık madde aşağıdaki görevde doğrulanır; o görev, madde doğrulanmadan `[x]` olmaz. O zamana kadar kod `Compat` yoklaması ve yedek yolla yazılır:

| Madde | Kapanış | Beklerken |
|---|---|---|
| V15 First Aid | P3-3 oyun içi kontrol (09 §0 9c) | `GetProfessions` + `C_SkillInfo` yedeği (P3-3'te uygulandı): `GetProfessions` First Aid'i vermese de liste tam |
| V25 eğitmen hizmet listesi | P0-2 isteğe bağlı adım (`tools/NestieProbe/README.md`), P9-1 | Collector eğitmeni tooltip unvanından sınıflandırır, hizmet listesini gecikmeyle okur |
| V28 Inter | P6-1 oyun içi kontrol (09 §0 9g) | `Fonts\ARIALN.TTF` |
| V29 Skyborne fraksiyonu | Skyborne karakterle, P3-3 | Nötr veya bilinmeyen fraksiyon sadece `"AH"` NPC'leri görür (06) |
| V31–V32 silah eğitmenleri, class kuralları | P2-1, P5-4 | Classic verisi + `ForeverOverrides` + Collector |
| V33 kıta haritası `mapType` | P3-4 oyun içi kontrol (09 §0 9d) | Kıta adı bulunamazsa boş; diğer kıta sonuçları yine listelenir |
| V34 user waypoint okuma/silme, TomTom API'si | P3-5 oyun içi kontrol (09 §0 9e) | Kurma çalışır; silme ve sahiplik kontrolü sessizce atlanır |
| V35 dünya haritası data provider ve pin API'si | P4-5 oyun içi kontrol (09 §0 9j) | Dünya haritası pin'i çizilmez; diğer her şey çalışır |

**2. turda kapananlar (2026-10-15):** V02 (Orgrimmar 1454), V14, V17, V23, V24, V26, V27 menü testi, V30.

**Sonuçlar:** Altyapı işi beta kapanmadan ilerler. 2. tur Classic Era şemasından sapma göstermedi; sapma bulunursa P2-3 yeniden çalıştırılır. Yeni bir sapma bulunduğunda bu tablo ve `01` doğrulama tablosu birlikte güncellenir.

## ADR-016 · NPC verisi kurulu QuestieDB'nin Forever "baked" verisinden üretilir
**Tarih:** 2026-10-16 · **Durum:** Kabul · ADR-004'ü ayrıntılandırır · **3.0'dan beri sadece görev hedefleri ve balık bölgeleri (ADR-060)**

**Bağlam:** 03 §5 veri hattını Questie deposunun `[[return {...}]]` biçimindeki Classic DB dosyalarına göre tasarlamıştı. Forever'daki Questie ise verisini ayrı **QuestieDB** addon'undan alıyor (`Questie_Camelot.toc`). QuestieDB'nin Forever flavor'ı veriyi TOC metadata satırlarında base64 + CBOR olarak "baked" tutuyor ve Forever'a özgü statik düzeltmeler bu veriye işlenmiş durumda (`foreverNPCFixes.lua`: "already folded into the TOC metadata store"). Örnek kayıtlar P0-2 probe'uyla örtüşüyor (Hanashi 81.5, 19.6 / oyunda 81.3, 19.7; Morgum REPAIR bayrağı / oyunda `CanMerchantRepair` true). Forever'a özgü yeni NPC'ler (örn. 260558, 267325) de bu veride var.
**Karar:**
- Veri hattı kaynağı kurulu `AddOns\QuestieDB` klasörüdür (`--questiedb`). Depo klonlamak gerekmez.
- `QuestieDB_<flavor>.toc` metadata'sı Nestie'nin kendi saf Lua base64 + CBOR çözücüsüyle (`tools/build-data/decode.lua`) okunur. Kimlik listesi (sıkıştırılmış `IDS` başlığı) yerine `X-Npc-<id>-S` anahtarları taranır; böylece inflate gerekmez.
- Alan indeksleri, npcFlags değerleri, bölge ve zindan tabloları QuestieDB'nin kendi dosyalarından, kum havuzunda çalıştırılarak alınır (03 §5 adım 1).
- Yiyecek satıcısı, QuestieDB'de yiyeceğin `0/0` sınıfında tutulması yüzünden eşya sınıfıyla değil, bilinen satıcı yiyecek/içecek eşya listesiyle bulunur (`patterns.lua` → `foodItems`).
- `generatedMeta.source` QuestieDB sürümünü ve build commit'ini taşır (`QuestieDB 1.0.6 (Forever, 36ca1ca)`).
**Sonuçlar:** Veri Forever'a özgü ve oyunla tutarlı. QuestieDB'nin depolama biçimi (contract version 4) değişirse `questie_loader.lua` ve `decode.lua` uyarlanır; `tests/classify_spec.lua` gerçek bir QuestieDB satırını çözerek bunu erken yakalar. ~~**Açık nokta:** QuestieDB deposunda lisans dosyası bulunamadı~~ **Kapandı (2026-10-23, P10-4):** QuestieDB deposunda artık `LICENSE.md` var. Questie ekibi depodan kod ve veri kopyalanmasına GPLv3 koşullarıyla izin veriyor (eski katkılar için "emin değilsen tüm hakları saklı" uyarısıyla); Questie adı ve logosu bu izne dahil değil. Nestie GPL-3.0, Questie adını marka olarak kullanmıyor ve CurseForge açıklamasında Questie / QuestieDB'ye atıf yapıyor (`docs/curseforge/PROJECT.md`).

## ADR-017 · Collector sadece yeniyi kaydeder; unvan kalıpları addon'da tek kaynak
**Tarih:** 2026-10-16 · **Durum:** Kabul · ADR-005'i ayrıntılandırır · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** P9-1'de Collector yazılırken üç soru çıktı. (1) Oyunda NPC'yi unvanından sınıflandırmak, veri hattının `tools/build-data/patterns.lua` + `classify.lua` içindeki kalıplarını gerektiriyor; `tools/` oyuna gitmiyor, kopyalamak iki kaynağın zamanla ayrışması demek. (2) Her satıcı ve eğitmen ziyaretini kaydetmek `learned`'i, gönderilen veriyle aynı yüzlerce kayıtla büyütür ve dışa aktarmayı (P9-3) anlamsızlaştırır. (3) 03 §6 `PLAYER_INTERACTION_MANAGER_FRAME_SHOW`'u tercih ediyordu; P0-2 ise `MERCHANT_SHOW`, `TRAINER_SHOW`, `GOSSIP_SHOW`'un Forever'da tetiklendiğini doğruladı.
**Karar:**
- Unvan kalıpları, yiyecek eşya listesi ve unvan eşleme fonksiyonları `Nestie/Data/NpcPatterns.lua`'ya taşındı. `tools/build-data/patterns.lua` bu dosyayı addon gibi yükler, `classify.lua` unvan eşlemeyi ona bırakır. Taşımadan sonra veri hattı aynı QuestieDB'den bayt bayt aynı `Generated.lua`'yı üretti.
- Collector bir etkileşimi sadece indekse yeni bir şey söylüyorsa yazar (yeni NPC, kategori, öğretilen silah, `meta` değeri, fraksiyon, ad, unvan veya 30 yarddan uzak yer). Var olan bir `learned` kaydı her etkileşimde güncellenir.
- `meta.teaches` birleşim olarak yazılır (önceki + indeks + görülen), çünkü eğitmen penceresi bilinen veya öğrenilemeyen yetenekleri gizleyebilir ve NpcIndex `learned` meta değerini olduğu gibi alır.
- Olaylar: doğrulanan üç olay. `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` kullanılmaz.
- Nötr oyuncunun gördüğü yeni NPC `"AH"` kaydedilir; bilinen NPC'nin fraksiyonuna dokunulmaz.
**Sonuçlar:** `learned` gönderilen veriden fark olarak kalır; sınıflandırma kuralı değişince tek dosya düzenlenir ve `tests/classify_spec.lua` ile `tests/collector_spec.lua` ikisini birlikte korur. Yeni bir unvan kalıbı artık addon sürümüyle oyuncuya da gider.

## ADR-018 · Dışa aktarma birleşik kaydı yazar; satır yazıcısı addon'da tek kaynak
**Tarih:** 2026-10-17 · **Durum:** Kabul · ADR-005 ve ADR-017'yi tamamlar · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** P9-3'te `/nestie export` çıktısının `ForeverOverrides.lua`'ya yapıştırılınca "çalışması" isteniyordu. Ama override ve learned kayıtları farklı birleşir: override ad, unvan, fraksiyon ve spawn'ları **değiştirir**, learned fraksiyonu ve spawn'ları **birleştirir**. Öğrenilen kaydı olduğu gibi override yapmak, bilinen bir NPC'nin eski spawn'ını veya diğer fraksiyonunu siler. Ayrıca satır biçimini yazan kod sadece veri hattında (`tools/build-data/emit.lua`) vardı.
**Karar:**
- Her dışa aktarılan satır, NPC'nin oyundaki birleşik kaydıdır (generated + overrides + learned). Yapıştırınca, öğrenilen veri olmadan aynı kayıt çıkar; `tests/export_spec.lua` bunu gerçek dosyaya yapıştırarak doğrular.
- Gönderilen veriyle (generated + overrides) aynı satırı veren NPC'ler dışa aktarılmaz.
- Satır yazıcısı `Nestie/Data/NpcRows.lua`'ya taşındı; `emit.lua` onu yükler. Taşımadan sonra veri hattı, `built` tarihi dışında aynı `Generated.lua`'yı üretti.
- Kopyalama penceresi genel amaçlıdır (`ExportDialog:Open`), metin kutusu yeni bir widget'tır (`TextArea`).
**Sonuçlar:** Satırlar uzun olabilir (bilinen NPC'nin bütün spawn'ları), ama yapıştırmak güvenlidir ve elle düzeltme gerektirmez. Satır biçimi değişirse tek dosya değişir; `Generated.lua` ve dışa aktarma birlikte uyar.

## ADR-019 · Kendi yön okumuz TomTom'un yanında, yerine değil
**Tarih:** 2026-10-19 · **Durum:** Kabul (P11, 1.0) · ADR-002'yi tamamlar

**Bağlam:** Kullanıcı, TomTom kurmadan waypoint'le nereye gideceğini görmek istedi. TomTom'suz Nestie Blizzard user waypoint'i kurar; bu sadece harita işaretidir. Ekrandaki işaret ve mesafe super-track ile gelir ve Forever'da `C_SuperTrack.SetSuperTrackedUserWaypoint` sorunlu (01). TomTom desteği tamamen kaldırılıp yerine kendi sistemimiz konabilirdi.
**Karar:**
- TomTom entegrasyonu kalır: yazılı, testli, kullanıcısı onu bekliyor; kaldırmak hiçbir şey kazandırmaz.
- Nestie kendi yön okunu (Nav Pill) ve Nestie sağlayıcısını ekler (14). Sıra: `TomTom → Blizzard → Nestie → sohbet`.
- Varsayılan `settings.navPill = "auto"`: waypoint TomTom'daysa Nestie oku gizlenir (iki ok olmaz). Kullanıcı `always` veya `off` seçebilir.
- Ok, mevcut `DirectionArrow` ortak sürücüsünü, `Position` ve `Geo`'yu kullanır; yeni bir geometri veya konum katmanı yazılmaz.
**Sonuçlar:** TomTom'suz oyuncu tam bir yön/mesafe deneyimi alır. 00'daki "Nav Pill 1.1" kapsam satırı P11'e taşınır. Rehber addonlarının oklarıyla çakışma ihtimali `off` seçeneğiyle kapanır (12 §4).

## ADR-020 · Satıcı otomasyonları kullanıcı açarsa çalışır; sadece genel API, kanca yok
**Tarih:** 2026-10-19 · **Durum:** Kabul (P11, 1.0) · 12 §2'deki "Collector sadece okur" kuralını daraltmaz, yanına ekler

**Bağlam:** Kullanıcı otomatik tamir (lonca / kendi parası) ve yapılandırılabilir çöp satışı istedi; ayarlar sidebar'da üçüncü bir sayfada toplanacak. Bugüne kadar Nestie satıcıda hiçbir şey yapmıyordu. Para harcamak ve eşya satmak geri dönüşü zor işlerdir; başka addonlar (Scrap, Leatrix Plus, ElvUI) aynı işi yapıyor olabilir.
**Karar:**
- Yeni modül `Conveniences` (Kolaylıklar), grup `utility`. Modül varsayılan açık, **her özellik varsayılan kapalı**. Kullanıcı açmadan para harcanmaz, eşya satılmaz.
- Ayarların tek yeri Kolaylıklar sayfasıdır; modülün `GetSettingsSchema`'sı yoktur. Satır görünümü Ayarlar sayfasıyla ortak kurucudan gelir (`UI/Shell/SettingRows.lua`).
- Satış ve tamir sadece `RepairAllItems` ve `C_Container.UseContainerItem` ile; `UseContainerItem` sadece Nestie'nin kendi `MERCHANT_SHOW`/`MERCHANT_CLOSED` bayrağı açıkken. `MerchantFrame`'e ve çanta butonlarına kanca yok; listeler sürükle-bırak ve `/nestie junk` ile dolar. Ortak `GameTooltip`'e satır eklenmez.
- `C_MerchantFrame.SellAllJunkItems` (varsa) kullanılmaz: "asla satma" listesine ve 12 eşyalık geri alım sınırına uymaz.
- Varsayılan geri alınabilir sınır: ziyaret başına 12 eşya, en değerliden başlayarak; yanlış satılan eşya geri alınabilir.
- Aynı işi yapan bilinen bir addon yüklüyse sayfada uyarı satırı gösterilir; o addonun ayarına dokunulmaz.
**Sonuçlar:** 12 §2'deki satıcı satırı ve §4'teki ilgili addon satırları güncellenir. Güvenli modda otomasyon çalışmaz. Karakter başına ayar ve altın eşiği sonraya kaldı (backlog).

## ADR-021 · Nameplate görev işareti: kendi küçük frame'imiz, renk değişmez; görev hedefleri statik veriden
**Tarih:** 2026-10-20 · **Durum:** Kabul (P12, 1.0) · ADR-004 ve ADR-016'nın veri hattını genişletir

**Bağlam:** Kullanıcı, görevi için öldürmesi veya yağmalaması gereken yaratıkların nameplate'inde bir işaret istedi ve biçimi bize bıraktı (renk, ikon, yazı, sayı). Seçenekler:
- **Can barını boyamak:** Blizzard'ın nameplate frame'ine yazmak demek (Altın kural 10). Plater, Platynator, ElvUI ve Kui kendi renklerini her karede yeniden uygular.
- **İkon eklemek.**

Bilgi kaynağı için de seçenekler var:
- `C_QuestLog.UnitIsRelatedToActiveQuest` ve unit tooltip'indeki görev satırları: Forever'da belirsiz; Classic içerikte istemci bu veriyi tutmuyor olabilir.
- Questie'nin çalışma anı tabloları: başka addonun iç yapısı (12 §2).
- Veri hattının zaten okuduğu QuestieDB.
**Karar:**
- **Görünüm:** İşaret, nameplate'e `SetParent` edilen kendi küçük frame'imiz: ikon (öldürme: kılıç, yağma: çanta) ve kalan sayı. Nameplate'in rengi, boyu ve metni değişmez.
- **Çapa:** Blizzard `UnitFrame` görünürse onun adına, değilse plate'in kendisine. Her çapa `SafeCall` içinde.
- **Veri:** Görev → hedef NPC eşlemesi veri hattında QuestieDB'den üretilir (`Data/Quests/Generated.lua`):
  - Öldürme hedefleri ve kill credit.
  - Eşya hedeflerinin `npcDrops` listesi.
- **Kalan sayı:** Oyundaki görev günlüğünden (`C_QuestLog.GetQuestObjectives`). Hedefler türe göre sırayla eşlenir. Sayılar tutmazsa işaret sayısız konur.
- **Savaş:** GUID gizliyse yeni plate'e işaret konmaz; savaş sonrası yeniden hesaplanır.
- **Questie:** Questie'nin kendi nameplate ikonları açık olabilir. Ayarı okunmaz; sayfada uyarı satırı.
**Sonuçlar:**
- Veri hattı görev tablosunu da okur. Yeni üretilen dosya için boyut bütçesi < 300 KB.
- V49'da `UnitIsRelatedToActiveQuest` ve tooltip görev satırları yoklanır. Çalışıyorsa verinin bilmediği NPC'ler için ek kaynak olarak sonra eklenebilir.
- Hedef sırası QuestieDB ile oyunda farklıysa sadece sayı kaybolur, işaret kalır.

## ADR-022 · Görev otomasyonu: ödül seçimi her zaman oyuncunun
**Tarih:** 2026-10-20 · **Durum:** Kabul (P12, 1.0) · ADR-020'nin "kullanıcı açarsa çalışır" çizgisini görevlere taşır

**Bağlam:** Kullanıcı otomatik kabul ve otomatik teslim istedi; "ödül seçmeli görevlere dikkat et" dedi. Yanlış ödül geri alınamaz. Questie ve Leatrix Plus'ın da benzer seçenekleri var.
**Karar:**
- **Ayarlar:** Yeni modül `Quests` (Görevler), grup `utility`. Özellikler varsayılan kapalı.
- **Ödül seçimi:**
  - 2+ ödül seçeneği varsa Nestie hiçbir şey seçmez; pencere açık kalır.
  - 0 veya 1 seçenek "seçim" değildir, alınır.
- **Atlananlar:**
  - Teslim için altın isteyen görev: varsayılan atlanır.
  - Eksik eşyalı görev: dokunulmaz.
- **Kabul sınırları:**
  - Paylaşılan görev ve escort onayı varsayılan kapalı.
  - Gri görevler varsayılan atlanır.
  - Günlük doluyken denenmez.
- **Atlatma ve koruma:**
  - Shift basılıyken hiçbir şey yapılmaz.
  - Bir etkileşimde aynı görev bir kez seçilir.
- **Dokunulmaz:** Sadece genel API çağrılır. Görev/gossip frame'leri ve bunları değiştiren addonlar (Immersion vb.) okunmaz, gizlenmez.
- **Sohbet:** Mesaj yazılmaz; oyun kabul ve teslimi zaten yazar.
**Sonuçlar:**
- "En değerli ödülü işaretle" backlog'da kalır. Blizzard'ın ödül butonlarına frame eklemek gerekir; görev penceresini değiştiren addonlarla çalışmaz.
- Aynı işi yapan addon yüklüyse sayfada uyarı satırı.

## ADR-023 · Eksik buff hatırlatıcısı: sadece okur, savaş dışında, rank ID + istemci adıyla eşler
**Tarih:** 2026-10-20 · **Durum:** Kabul (P12, 1.0) · ADR-010'u (secure template yok) korur

**Bağlam:** Kullanıcı eksik buffları ekranın ortasında görmek istedi:
- Kendi buffları, grup buffları, silah büyüleri ve elle eklenenler.
- Hepsi ayarlanabilir, yeri de değiştirilebilir.

Kısıtlar:
- Forever class'larda değişiklik yaptı (V32); bazı spell ID'leri Classic'ten farklı olabilir.
- Retail tabanlı istemcide aura verisi savaşta "secret" dönebilir.
- Tıklayınca buff atan buton secure template ister (ADR-010).
**Karar:**
- **Veri:** `Data/Buffs.lua` el ile tutulur: class başına "bunlardan biri yeter" grupları, tüm rank ID'leriyle.
- **Eşleşme:** Aura `spellId` ile **veya** bu ID'lerin istemcideki adıyla. Böylece değişen bir ID adla yine tutar.
- **"Biliyor mu":** `Compat.IsSpellKnown`. Bilinmeyen buff gösterilmez.
- **Adlar:** Buff adları istemciden gelir, çevrilmez (NPC ve bölge adları gibi; oyuncu spellbook'ta aynı adı görür).
- **Savaş:** Varsayılan olarak sadece savaş dışında taranır ve gösterilir. Savaşta gösterme seçeneği son listeyi tutar; gizli değer gelirse o tur atlanır.
- **Etkileşim:** Gösterim tıklanamaz ve fare almaz. Buff atılmaz.
- **Ayar kapsamı:** Seçimler karakter başına (class'a bağlı). Görünüm ayarları hesap genelinde.
**Sonuçlar:**
- V52'de Forever'daki buff ID'leri ve adları doğrulanır, farklar `Data/Buffs.lua`'ya işlenir.
- Tıkla-buffla özelliği istenirse ADR-010'un yeniden değerlendirilmesi gerekir.

## ADR-024 · Nameplate can barı boyaması: oyuncu açarsa, sadece Blizzard nameplate'lerinde
**Tarih:** 2026-10-23 · **Durum:** Kabul (P13, 1.0) · ADR-021'in "renk değişmez" maddesini oyuncunun açtığı bir seçenekle esnetir

**Bağlam:** Kullanıcı, görev yaratıklarının nameplate'inin açık turuncu olmasını istedi (tikle açılan bir ayar). ADR-021 can barını boyamayı reddetmişti:
- Blizzard'ın nameplate frame'ine yazmak Altın kural 10'a dokunur.
- Plater, Platynator, EllesmereUI, ElvUI ve Kui kendi renklerini her güncellemede yeniden uygular. Onların frame'ine yazmak Altın kural 10b'yi çiğner.

Kullanıcının kurulumunda nameplate'leri EllesmereUI çiziyor. EllesmereUI'nin kendi "görev yaratığı rengi" ayarı var (`questMobColorEnabled`, `questMobColor`).
**Karar:**
- **Açma:** Görevler → Nameplate görev işareti kartında `Turuncu can barı`, varsayılan kapalı. Kart kapalıyken o da çalışmaz.
- **Kapsam:** Sadece Blizzard'ın kendi unit frame'i görünürken (`plate.UnitFrame:IsShown()` ve `healthBar` var). Başka addon nameplate çiziyorsa onun barına dokunulmaz; işaret yine görünür. Sayfada "nameplate'leri X çiziyor, kendi görev rengi ayarını kullan" satırı.
- **Nasıl:** `hooksecurefunc("CompactUnitFrame_UpdateHealthColor", …)` tek kanca, ilk açılışta bir kez kurulur. Kanca sadece boyalı frame'ler tablosuna bakar; diğer her frame için maliyeti tek tablo okuması. Boyalı frame'de `healthBar:SetStatusBarColor(quest.tint)`. Blizzard'ın tablolarına alan yazılmaz, Blizzard fonksiyonu çağrılmaz.
- **Geri verme:** İşaret kalkınca (görev bitti, plate gitti, ayar kapandı) bar, Blizzard'ın son koyduğu renge (`healthBar.r/g/b`) veya boyamadan önceki renge döner.
- **Başkasının vurduğu yaratık:** `UnitIsTapDenied` ise boyanmaz; Blizzard'ın grisi kalır, oyuncu kredi vermeyen yaratığa yönelmez.
- **Mesafe:** İşaretle nameplate arası artık ayar (`offset`, 0–24 px, varsayılan 8). EllesmereUI'nin barı plate'ten 6 px geniş ve 1 px kenarlıklı; 4 px'lik eski boşluk işareti bara yapıştırıyordu.
**Sonuçlar:**
- V55'te `CompactUnitFrame_UpdateHealthColor` ve `UnitFrame.healthBar` Forever'da doğrulanır. Yoksa boyama sadece işaret konduğunda bir kez uygulanır, Blizzard'ın sonraki güncellemesi onu ezebilir.
- Taint: `SetStatusBarColor` bir widget metodu, Lua durumu yazmaz. 09 §0 9y'de `taintLog` ile denenir.

## ADR-025 · Arayüz modülü: Blizzard çubuklarını sadece alpha ve fareyle gizle, fareyi olayla izle
**Tarih:** 2026-10-23 · **Durum:** Kabul (P13, 1.0) · Altın kural 10 ve 10b içinde kalır

**Bağlam:** Kullanıcı "Arayüz" adında yeni bir sayfa istedi: çanta çubuğu ve mikro menü gizlenebilsin veya sadece fare üstündeyken görünsün. Kısıtlar:
- Bu frame'leri istemci kendisi gösterir, taşır ve yeniden ebeveynler: Edit Mode iki çubuğu yerleştirir, mikro menü araç çubuğuna gidip gelir. `Hide` veya `SetParent` istemcinin kendi çağrılarıyla geri alınır ya da Edit Mode'u bozar.
- Kullanıcı: "performansı sakın atlama, addon lightweight olmalı." Aynı özelliği sunan ForeverPlus fareyi her karede `OnUpdate` ile yokluyor.
**Karar:**
- **Sadece alpha ve fare:** `SetAlpha` ve `EnableMouse`; ilk alpha hatırlanır, geri verilir. Gizli parçanın düğmeleri fareyi bırakır, görünmez bir şey tıklanmaz. Korumalı frame'in faresi savaşta değişmez, savaş bitince tamamlanır.
- **Fare olayla:** düğmelere bir kez `HookScript("OnEnter")`; imleç gelince parça çizilir. Sadece imleç bir parçanın üstündeyken 0,2 sn'lik ticker çıkışı yoklar, çıkınca durur. Her karede kod yok.
- **Edit Mode:** `EventRegistry` callback'leri; açıkken her parça görünür.
- **Varsayılan:** her parça `shown` ve o zaman hiçbir şeye dokunulmaz, hiçbir şey dinlenmez.
- **Mikro menü:** önce `MicroMenu` (düğmeler), yoksa `MicroMenuContainer`. Konteyner LFG gözünü de taşıyor; gizlenmemeli.
**Sonuçlar:**
- V56'da frame adları, `IsProtected` ve `EventRegistry` olay adları Forever'da doğrulanır.
- ForeverPlus, EllesmereUI Action Bars, Bartender4, Dominos veya ElvUI aynı çubuğu yönetirse alpha için çekişebilir. Sayfada uyarı satırı; Nestie onların ayarını okumaz.
- Araç çubuğundayken mikro menü gizli modda da gizli kalır (alpha `MicroMenu`'nün üstünde).

## ADR-026 · Tehdit sayacı: oyundaki hasar sayacının atlas'larıyla, hasar sayacı yok
**Tarih:** 2026-10-23 · **Durum:** Kabul (P14, 1.0)

**Bağlam:** Kullanıcı bir tehdit sayacı istedi ve önce hasar sayacını da düşündü. Sonra netleştirdi: hasar sayacı yapılmasın; tehdit sayacı **oyundaki hasar sayacına benzesin, teması onunla aynı olsun**. Gerçekler:
- Forever'da addonlar savaş kaydını okuyamıyor; hasar verisi sadece istemcinin kendi sayacından (`C_DamageMeter`) geliyor. Nestie'nin bir hasar sayacı, Blizzard'ın sayılarını yeniden çizmek olurdu.
- Forever tehdit değerlerini addonlara okunur veriyor (EllesmereUI'nin Forever kodu: `C_Secrets.ShouldUnitThreatValuesBeSecret` false).
- İstemcinin hasar sayacı `ui-damagemeters-header-bar`, `ui-damagemeters-bar-shadowbg`, `ui-damagemeters-bar-shadowedge` atlas'larıyla çiziliyor. Forever bu adların altına kendi "-c60" sanatını koyuyor.
**Karar:**
- **Hasar sayacı yok.** Tehdit sayacı yeni `Threat` modülü.
- **Görünüm:** pencere Nestie'nin, ama başlık ve bar izi o atlas'larla `SetAtlas`; Forever kendi sanatını verir, sayaç oyundakiyle aynı görünür. Barlar sınıf renginde, stok bevel gölgesiyle. Atlas yoksa (`C_Texture.GetAtlasInfo`) Theme token'ları. Metin Nestie fontlarıyla (Türkçe glif, ADR-014).
- **Hafiflik:** olaylar sadece sayaç görünürken; bir patlama 0,2 sn sonra tek okuma. Ticker sadece hedefin hedefini izlerken ve savaşta.
- **Uyarı:** oyuncu tank değilken eşikte sarı, %100'de kırmızı; ses seviye yükselince bir kez.
**Sonuçlar:**
- V57'de `UnitDetailedThreatSituation` değerleri, atlas adları ve sınıf ikonları Forever'da doğrulanır.
- Raid'de 40 unit + evcil hayvanlar okunur; okuma sadece olay patlaması başına bir kez.

## ADR-027 · Görev ödülü işareti: Blizzard'ın ödül düğmelerine kendi frame'imiz, seçim yine oyuncunun
**Tarih:** 2026-10-23 · **Durum:** Kabul (P14, 1.0) · ADR-022'yi (ödül seçimi her zaman oyuncunun) korur

**Bağlam:** Kullanıcı önerilen "görev ödülü vurgusu"nu istedi: seçmeli ödüller arasında satıcıya en pahalı satılan işaretlensin; Pawn kuruluysa yükseltme de görünsün. Pawn yükseltme olan görev ödüllerini zaten kendi oklarıyla işaretliyor. EllesmereUI Forever Essentials'ın da benzer bir "en değerli ödül" özelliği var.
**Karar:**
- **Kanca:** `hooksecurefunc("QuestInfo_Display")`, ayar ilk açıldığında bir kez. Oyun ödülleri yerleştirdikten sonra `QuestInfoFrame.rewardsFrame.RewardButtons` okunur (`type == "choice"`, `objectType == "item"`, `GetID()`).
- **Değer:** satış fiyatı × adet (`GetQuestItemInfo` / görev günlüğünde `GetQuestLogChoiceInfo`, `C_Item.GetItemInfo` 11. dönüş). İki veya daha çok seçenek gerekir; eşitlikte ya da hepsi değersizse işaret yok. Önbellekte olmayan eşya için tek bir `GET_ITEM_INFO_RECEIVED` beklenir.
- **İşaret:** Nestie'nin küçük frame'i, düğmeye `SetParent` edilir, fare almaz; altın para ikonu (`UI-GoldIcon`). Blizzard'ın düğmesine yazılmaz.
- **Yükseltme:** Nestie şimdilik işaretlemez; Pawn yüklüyse sayfada "Pawn kendi oklarıyla işaretler" satırı. Kendi gear advisor'ımız gelirse (öneri, P15) bu işaret ona bağlanır.
- **Varsayılan açık:** bir işaret, hiçbir şey seçmez (ADR-022'nin "kullanıcı açarsa çalışır" çizgisi otomasyonlar içindir).
**Sonuçlar:**
- Immersion, DialogueUI gibi görev penceresini değiştiren addonlarda işaret yok (onların düğmeleri farklı); hata da yok.
- V61'de `QuestInfo_Display` kancası, `RewardButtons` alanları ve görev günlüğü çağrıları doğrulanır.

## ADR-028 · Gear advisor: Nestie'nin ağırlıkları, Pawn metni içe aktarma, tooltip'e TooltipDataProcessor ile satır, kendi oklarımız
**Tarih:** 2026-10-23 · **Durum:** Kabul (P15, 1.0) · Altın kural 10b'ye tek istisna: eşya tooltip'ine satır

**Bağlam:** Kullanıcı Pawn benzeri bir eşya danışmanı istedi (tooltip'te uzmanlık başına yüzde, yükseltmede yeşil ok) ve ağırlıkların kaynağını seçti: "Nestie kendi seviye atlama ve uzmanlık ağırlıklarını taşısın, Pawn ölçek metinleri içe aktarılabilsin." Kullanıcı kurulu UI addonlarını kullanmıyor; düz Blizzard arayüzü esas.
**Karar:**
- **Ağırlıklar:** `Data/StatWeights.lua`, Nestie'nin Classic kurallarından kendi sayıları; Pawn'ın verisi kopyalanmaz (başka bir addonun verisi, kendi lisansıyla). Kullanıcı Pawn metnini yapıştırıp kendi ölçeği yapar; `Spec` Nestie'nin bir ölçeğine denk gelirse metin onun üstüne okunur.
- **Tooltip:** eşya tooltip'i oyuncunun eşyaya baktığı tek yer; ayrı bir Nestie tooltip'i anlamsız. `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)` (Altın kural 10'daki desteklenen kanca) ile sadece `GameTooltip` ve `ItemRefTooltip`'e satır eklenir; başka tooltip'lere, başka addonların satırlarına dokunulmaz. Kapatılabilir, güvenli modda yok.
- **Oklar:** Nestie'nin kendi frame'i Blizzard'ın düğmesine parent edilir; Blizzard'ın `UpgradeIcon`'una yazılmaz. Kancalar `hooksecurefunc`.
- **Hafiflik:** link başına önbellek, değişiklikte tek sürüm numarası; ticker yok; kancalar her çağrıda bir tablo okuması.
**Sonuçlar:**
- Çanta addonlarında ok yok (onlar Pawn'ın API'sini okur; Nestie başka addonun API'sini taklit etmez).
- Ağırlıklar sezgisel; oyunda geri bildirimle ayarlanır. Forever'ın sınıf değişiklikleri (V32) ağırlıkları etkileyebilir.
- V63'te `C_Item.GetItemStats` anahtarları, silah DPS satırı, `GetTalentTabInfo` dönüşü ve çanta/satıcı/ödül kancaları doğrulanır.

## ADR-029 · Tehdit sayacında diğer yaratıklar: nameplate'lerden, sadece kime vurduğu ve oyuncunun tehdidi
**Tarih:** 2026-10-23 · **Durum:** Kabul (P15b, 1.0) · ADR-026'yı genişletir

**Bağlam:** Oyun testinde kullanıcı sordu: sayaç sadece hedefin tehdidini gösteriyor; zindanda 4 yaratık varken tank arkadaki yaratığın şifacıya döndüğünü göremez mi? Doğru: istemci tehdidi sadece bir unit'i olan yaratık için söylüyor (`target`, `targettarget`, `focus`, `mouseover`, `nameplateN`, `bossN`). Hedef dışındaki yaratıkların tek kaynağı ekranda nameplate'i olanlar.
**Karar:**
- Sayacın altında **Diğer yaratıklar** bölümü (`meter.mobs`, varsayılan açık, 1–6 satır): nameplate'i görünen, saldırılabilen ve grubundan birine vuran (`nameplateNtarget` grupta) her yaratık; hedefin kendisi hariç.
- Satır: sol ikon yaratığın vurduğu kişinin sınıfı, metin `Yaratık → Kişi`, sağda oyuncunun o yaratıktaki tehdidi (`UnitDetailedThreatSituation("player", nameplateN)`; listede değilse `–`). Bar o yüzde.
- Renk: oyuncuya vuruyor ve oyuncu tank değil → `danger`; tank olmayan bir grup üyesine vuruyor (gevşek yaratık) → `warning`; tankta → `meter.mob`. Tank: grup bulucunun rolü (`UnitGroupRolesAssigned`), rol yoksa hedefin tehdit listesinde tanklık eden.
- Oyuncuya dönen yaratık aggro uyarısının sesini de çalar (aynı "seviye yükselince bir kez" kuralı).
- Olaylar sadece bölüm açıkken ve sayaç görünürken: `NAME_PLATE_UNIT_ADDED/REMOVED`, `UNIT_TARGET` (sadece `target` ve `nameplateN`), mevcut tehdit olayları; hepsi aynı 0,2 sn'lik tek okumada. Ticker yok.
- CVar'a dokunulmaz: düşman nameplate'leri kapalıysa bölüm boş kalır (ayar açıklaması söyler).
**Sonuçlar:**
- Görüş ve nameplate menzili dışındaki yaratıklar görünmez; Omen ve ThreatClassic2 de aynı sınırla çalışır.
- Nameplate'i başka bir addon çizse de (Plater, ElvUI) unit token'ları aynıdır; sadece okunur.
- V64'te `nameplateNtarget`, `UnitIsUnit`, rol ve savaşta adların okunup okunmadığı doğrulanır.

## ADR-030 · Oyun Seçenekleri → AddOns'ta Nestie girişi: seçilince Nestie'nin ayarları
**Tarih:** 2026-10-23 · **Durum:** Kabul (P15b, 1.0)

**Bağlam:** Kullanıcı Nestie ayarlarının sadece `/nestie` ve minimap butonundan açıldığını, ESC → Options → AddOns listesinde de olması gerektiğini söyledi. Nestie'nin ayarları kendi penceresinde; Blizzard'ın ayar şablonlarıyla yeniden yazmak iki ayar ekranı demek.
**Karar:**
- `Settings.RegisterCanvasLayoutCategory` + `RegisterAddOnCategory` (V19, desteklenen yol) ile "Nestie" kategorisi; sayfada logo, bir satır açıklama ve **Nestie ayarlarını aç** düğmesi.
- Listede Nestie seçilince Options penceresi kapanır (`HideUIPanel(SettingsPanel)`), bir frame sonra Nestie'nin Ayarlar sayfası açılır. Options penceresi son gösterdiği sayfayla açıldığı için, Nestie sayfası pencereyle birlikte kapandıysa bir sonraki açılış atlamaz, düğmeyle kalır; yoksa Options bir daha kullanılamazdı.
- `options` entegrasyonu: kapatılabilir; kategori bir kez kaydedilir ve geri alınamaz, kapalıyken sayfa sadece `/nestie`'yi söyler. Güvenli modda kaydedilmez.
**Sonuçlar:**
- Blizzard'ın ayar frame'ine kanca yok; sadece kendi sayfamızın `OnShow`/`OnHide`'ı.
- V65'te kategorinin listede görünmesi, `OnShow`/`OnHide` sırası ve pencere yeniden açılınca davranış doğrulanır.

## ADR-031 · 1.0.0, oyun içi P10 geçişlerinden önce Release olarak yayınlanır
**Tarih:** 2026-10-24 · **Durum:** Kabul (P10-5)

**Bağlam:** Forever betası 21 Ekim'de kapandı, oyun 4 Kasım'da çıkıyor; P10-1 … P10-3b'nin oyun içi kısımları ve P12–P15b doğrulamaları çıkışa kadar yapılamıyor. `1.0.0-beta.1` CurseForge'a Beta dosyası olarak yüklendi. Kullanıcı Nestie'yi önce arkadaşlarıyla kullanacak; CurseForge uygulaması varsayılan olarak sadece Release dosyalarını gösteriyor.
**Karar:**
- `1.0.0` şimdi **Release** olarak yayınlanır (`1.0.0` etiketi → `.github/workflows/release.yml`).
- Çıkıştan sonra oyun içi testler ve P10 geçişleri yapılır; bulunan hatalar `1.0.x` sürümleriyle, yine etiketle yayınlanır.
**Sonuçlar:**
- Arkadaşlar CurseForge uygulamasında ayar değiştirmeden Nestie'yi bulur ve günceller.
- "1.0" etiketi oyun içi doğrulamadan önce geliyor; P10-5 `[~]` kalır, geçişler bitince `[x]` olur.
- Çıkış istemcisi Interface numarasını değiştirirse ilk iş TOC'u güncelleyip `1.0.1` yayınlamaktır.

## ADR-032 · Zindan Rehberi: ayrı pencere, QuestieDB + Forever istemci tabloları, Ekipman'a servis üzerinden bağ
**Tarih:** 2026-10-24 · **Durum:** Kabul (P16) · ADR-004, ADR-016 ve ADR-028'i genişletir · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Kullanıcı DungeonJournal, Lootified ve AtlasLoot benzeri bir zindan rehberi istedi: resimli, ayrı bir ekran; bosslar, ganimet ve yükseltme, görevler ve zincirleri, harita. Forever'ın wowf derlemesinde Encounter Journal tabloları (`JournalInstance`, `JournalEncounter*`) yok; zindan haritaları da yeni `UiMap` sisteminde değil (`UiMap`'te tür 4 satırı yok). Boss konumları hiçbir açık kaynakta Forever için yok.
**Karar:**
- **Ayrı pencere** (`NestieJournalFrame`), ana pencerenin sayfası değil. Ana pencerede sidebar öğesi rehberi açan küçük bir sayfa.
- **Veri:** QuestieDB Forever (zindan alanları ve girişleri, NPC, eşya `npcDrops`/`questRewards`, görev zincirleri) + Forever istemci tablolarının dökümü (`DungeonEncounter` boss adı ve sırası, `Map`, `LoadingScreens`, `LFGDungeons`, `ContentTuning`; wago.tools, wowf 1.60.1.70532, `tools/build-data/forever/`). Resimler FileDataID ile: EJ zindan resmi ve boss portresi (dosya listesinden, wowf derlemesinde var olduğu kontrol edilerek), yükleme ekranı (`LoadingScreens`), eski `Interface\WorldMap\<zindan>` harita karoları. Hiçbir rehber addonunun (DungeonJournal, DFL, DungeonMaster, Lootified, AtlasLoot) kodu ya da verisi kopyalanmaz; Lootified'ın kodu sadece Forever API gerçeklerini doğrulamak için okundu (`GetFileIDFromPath`, `PlayerModel:SetCreature` + `GetDisplayInfo`, `SetPortraitTextureFromCreatureDisplayID`).
- **Eşya bilgisi oyundan:** veri sadece ID taşır; ad, kalite, ikon, yuva `C_Item` (`GetItemInfoInstant` önbelleksiz, `GetItemInfo` + `ITEM_DATA_LOAD_RESULT`).
- **Boss modeli çalışma anında:** `PlayerModel:SetCreature(npcID)`; gösterim kimliği `GetDisplayInfo` ile alınıp `NestieDB.journal.displays`'te saklanır (portre için). İstemcinin `Creature` tablosu boş (185 satır), veri hattı gösterim kimliği veremez.
- **Ekipman ile bağ `Services/Upgrades`:** Ekipman modülü değerlendiricisini kaydeder; rehber sadece servisi çağırır (CLAUDE.md kural 4). Ekipman kapalıysa yükseltme işareti yok.
- **Veri tembel:** `Data/Dungeons/Generated.lua` bir fonksiyon döndürür; tablolar rehber ilk açıldığında kurulur.
- **Harita üstünde boss pin'i yok** (P16); haritanın yanında sıralı boss listesi.
**Sonuçlar:**
- Forever'ın yeni zindanları (Hall of Thanes, Ruins of Lordaeron, Excavation Site: Wetlands, City of Dalaran) bosslarıyla, ganimetleriyle ve görevleriyle gelir; haritaları istemcide olmadığı için harita sekmesinde boş durum.
- İstemci derlemesi değişince veri hattı yeniden çalıştırılır (DB2 dökümü ve dosya kontrolü yenilenir).
- V66–V72'de dokuların FileDataID ile yüklenmesi, `SetCreature`, `GetInstanceInfo` instance kimliği ve ırk maskesi doğrulanır.
- Sonra: CMaNGOS classic-db (GPL-3.0) konumlarıyla harita pin'leri; düşme oranları.

## ADR-033 · Adım adım yol tarifi: istemcinin uçuş ve sefer tabloları, olayla yeniden hesap, Shift + sağ tık
**Tarih:** 2026-10-24 · **Durum:** Kabul (P17) · ADR-009'u (kuş uçuşu) gevşetir, ADR-019'u (kendi okumuz) genişletir

**Bağlam:** Kullanıcı başka kıtadaki ya da uzaktaki hedefler için adım adım yol tarifi istedi (yürü, uç, gemiye ve zeplinle geç) ve haritada bir kısayolla hedef seçmeyi. Nestie'nin waypoint'i bugün kuş uçuşudur; Nav Pill başka kıtada sadece "Diğer kıta" der.
**Karar:**
- **Veri istemciden:** uçuş noktaları, doğrudan uçuşlar ve **gemi/zeplin seferleri** Forever istemcisinin `TaxiNodes`, `TaxiPath`, `TaxiPathNode` tablolarından (seferler de taxi yollarıdır; `Delay` olan noktalar iskeledir); dünya → harita dönüşümü `UiMapAssignment`. Sefer türü, fraksiyonu ve sınırdaki iskelelerin haritası elle (`travel_manual.lua`). Başka bir addonun rotası ya da verisi kopyalanmaz.
- **Saf Dijkstra** (`Services/Routing.lua`): yürüme (düz çizgi × 1,3), bilinen uçuş noktaları arası uçuş, sefer (ortalama bekleme + yol). Süreler sabitlerle tahmin; oyunda ayarlanır.
- **Bilinen uçuş noktaları** uçuş haritası açılınca (`TAXIMAP_OPENED`, `C_TaxiMap.GetAllTaxiNodes`) karakter başına öğrenilir; istenirse fraksiyonun bütün noktaları.
- **Sadece olayla yeniden hesap:** varış, bölge değişimi, uçuşun bitişi; ticker yok. Uçarken ve sefer bacağında hesap beklenir.
- **Waypoints'i devralma:** her Nestie waypoint'i (ayar açıksa) rotaya döner; Routes'un bacak waypoint'leri `{ leg = true }` ile tekrar yakalanmaz.
- **Kısayol Shift + sağ tık:** harita kabının (`WorldMapFrame.ScrollContainer`) üstünde Nestie'nin kendi tıklama katmanı, sadece harita açıkken ve Shift basılıyken görünür, sağ tık dışındaki düğmeler geçer. `AddCanvasClickHandler` kullanılmaz: Blizzard'ın işleyici tablosuna eklemek taint üretir (Forever'daki TomTom'un kodunda "taint factory" notuyla bırakılmış). Sağ tık tek başına üst haritaya gider, Ctrl + tık Blizzard'ın işareti, Shift + sol tık sohbet linki. Blizzard işaretine rota yok: bacak waypoint'leri Blizzard sağlayıcısında kullanıcının işaretinin yerine geçerdi.
**Sonuçlar:**
- Hearthstone, portallar ve Deeprun Tram ilk sürümde yok (bağlı handın koordinatı istemciden okunmuyor).
- Yürüme süresi arazi engellerini bilmez; rota "en kısa tahmini süre"dir.
- V73–V78'de taxi API'leri, `UnitOnTaxi`, `PLAYER_CONTROL_GAINED`, haritanın tıklama işleyicisi ve süre sabitleri doğrulanır.

## ADR-034 · 1.1.0, P16 ve P17'nin oyun içi doğrulamasından önce yayınlanır; galeri tasarım önizlemeleriyle
**Tarih:** 2026-10-25 · **Durum:** Kabul (P10-6) · ADR-031'in yolunu izler

**Bağlam:** Zindan Rehberi (P16) ve adım adım yol tarifi (P17) beta kapandıktan sonra yazıldı; kod ve offline testler (1058) tamam, oyun içi kontrol listeleri (09 §0 9z14, 9z15) oyun çıkana (4 Kasım) kadar uygulanamıyor. CurseForge galerisi boş; oyundan ekran görüntüsü de çıkışa kadar alınamıyor.
**Karar:**
- `1.1.0` şimdi **Release** olarak etiketlenir; değişiklik notu iki özelliğin oyunda henüz test edilmediğini söyler.
- Galeri, `docs/ui-mockup.html`'den üretilen 1920 × 1080 **tasarım önizlemeleriyle** dolar (`tools/gallery/shoot.js`, İngilizce ve Türkçe, 12'şer resim). Her resimde "Design preview" / "Tasarım önizlemesi" yazar; oyundaki görünüm diye sunulmaz.
**Sonuçlar:**
- Çıkışta P16-11 ve P17-7 yapılır, hatalar `1.1.x` ile çıkar; galeri oyundan ekran görüntüleriyle değişir.
- Mockup ile oyundaki görünüm ayrışırsa önizlemeler yanıltır; bu yüzden ömürleri çıkışa kadardır.
- Bazı bossların (çoğu raid'lerde) ganimet listesi yok (P16-12); not ve rehberdeki boş durum bunu söyler.

## ADR-035 · Destek: bağış linkleri CurseForge ve GitHub'da, oyun içinde kendiliğinden açılmayan bir Destek sayfası
**Tarih:** 2026-10-25 · **Durum:** Kabul (kullanıcı kararı, P18)

**Bağlam:** Kullanıcı Buy Me a Coffee, GitHub Sponsors ve kripto ile bağış almak istiyor; hem CurseForge sayfasında hem addon'da menü olarak. Kurallar (2026-10-25 araştırması):
- Blizzard UI Add-On Development Policy, kural 5: *"Add-ons may not solicit donations… such requests should be limited to the add-on website or distribution site and should not appear in the game."* Kural 1: addon ücretsizdir, ücretli "premium" özellik olamaz. Kural 4: reklam yok. Forever için ayrı bir politika yok; aynı politika geçerli.
- CurseForge (Project Submission Guide, moderasyon rehberi): bağış linkleri serbest, sayfanın **en altında** ve makul boyutta; bağışçılara kilitli özellik tanıtılmaz; bağış sitesi yazarın sorumluluğunda.
- Kripto için iki platformda da ayrı bir kural yok. Türkiye'de PayPal kapalı (2016); Buy Me a Coffee (Stripe Express) ve GitHub Sponsors Türkiye'den ödeme alabiliyor.

**Karar:**
- CurseForge açıklamasının en altında iki dilde "Support / Destek" bölümü ve proje ayarlarındaki bağış butonu; GitHub'da `.github/FUNDING.yml` (Sponsor butonu).
- Addon'da kullanıcının istediği **Destek sayfası** (kenar çubuğunda Ayarlar'ın üstü, 04 §4.10). Kural 5'in metniyle çeliştiği bilinerek alındı; risk şöyle küçültülür:
  - Nestie kendiliğinden hiçbir şey göstermez: popup, sohbet satırı, toast, hatırlatma, giriş mesajı yok. Sayfayı oyuncu açar.
  - Ayarlar → Hakkında'dan kenar çubuğundan kaldırılabilir (`settings.showSupport`); `/nestie support` yine açar.
  - Bağışçılara hiçbir özellik, rozet veya oyun içi isim listesi yok (kural 1).
  - Oyun tarayıcı açamaz: linkler ve adresler kopyalama penceresinde seçili gösterilir.
- Tek veri kaynağı `Data/Support.lua`; `tests/support_spec.lua` linklerin ve adreslerin `docs/curseforge/PROJECT.md` ve `FUNDING.yml` ile aynı olduğunu denetler (yanlış bir adres para kaybettirir).

**Sonuçlar:**
- Blizzard kural 5'i uygularsa (veya bir şikâyet gelirse) sayfa kaldırılır ya da sadece proje sayfasının linkine iner: bir dosya, bir kenar çubuğu öğesi ve bir ayar.
- Tüm modüller açıkken pencerenin en küçük yüksekliği bir kenar çubuğu öğesi (32 px) artar; Destek kapalıyken eski haline döner.
- Adres veya kullanıcı adı değişince `Data/Support.lua`, `PROJECT.md` ve `FUNDING.yml` birlikte güncellenir; test bunu yakalar.
- **Güncelleme (2026-10-25):** kullanıcı kararıyla şimdilik iki yol: Buy Me a Coffee (`buymeacoffee.com/nestie`) ve USDT (Tron TRC-20). GitHub Sponsors kapalı (repo private); `Data/Support.lua`'da girdisi linksiz durur, link verilince geri gelir.

## ADR-036 · Oyun içi doğrulamalar çıkıştaki toplu teste bırakılır, yol haritasında yapıldı sayılır
**Tarih:** 2026-10-25 · **Durum:** Kabul (kullanıcı kararı)

**Bağlam:** P12'den P18'e kadar her görevin kodu ve offline testleri tamam (1070 test). Yol haritasında `[~]` (oyun içi doğrulama bekliyor) ve oyun içi doğrulama satırları birikti; oyun 4 Kasım'a kadar kapalı. Kullanıcı, oyun çıkınca addonu kalabalık bir grupla baştan sona test edecek.
**Karar:** Bütün `[~]` satırlar, faz doğrulama satırları (P12-15, P13-5, P14-9, P15-5, P15b-8, P16-11, P17-7, P18-4) ve oyunda yapılan P10 geçişleri (P10-1 yerelleştirme, P10-2 performans, P10-3 taint, P10-3b uyumluluk) `[x]` işaretlenir. Kontrol listeleri `09-TESTING.md` §0 ve §3'te kalır; toplu test onları kullanır.
**Sonuçlar:**
- Yol haritasında açık kalan işler gerçek işlerdir: P16-12 (eksik ganimet), P18-3 (CurseForge, elle), P10-8 (galeriye oyundan ekran görüntüleri) ve Backlog.
- `01-TARGET-CLIENT.md`'deki doğrulanacak maddeler (V46–V78) toplu testte işlenir; bulunan hatalar yeni görev olarak (`1.2.x`) yol haritasına girer.

## ADR-037 · Eksik boss ganimeti CMaNGOS classic-db'den, kurulu bir veritabanından
**Tarih:** 2026-10-25 · **Durum:** Kabul (P16-12) · ADR-032'ye kaynak ekler · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** QuestieDB Forever raid bosslarının çoğunun ve bazı geç zindan bosslarının ganimetini taşımıyor (32 boss boş, Lucifron gibileri tek eşyalı). CMaNGOS classic-db (GPL-3.0) 1.12 ganimet tablolarını taşıyor: boss satırları paylaşılan referans tablolarına bakar, bazı bossların ganimeti sandıkta, ve tam dökümden sonra 52 güncelleme dosyası ganimeti değiştiriyor (Scholomance ve Stratholme dahil).
**Karar:**
- Kaynak, CMaNGOS'un kendi kurulum sırasıyla (Full_DB, `Updates/*.sql`, `Updates/Instances/*.sql`) MariaDB/MySQL'e kurulmuş veritabanıdır; SQL dökümü elle ayrıştırılmaz (güncellemeleri doğru uygulamanın tek yolu).
- `tools/build-data/build-cmangos-loot.lua` dergideki boss NPC'lerinin ganimetini `tools/build-data/cmangos/loot.lua`'ya yazar (repo'ya girer; derleme veritabanı istemez). Eşya türü ve dünya düşüşü kuralları QuestieDB yoluyla aynı. Sandıklar elle (`dungeons_manual.lua` → `chests`).
- `Dungeons.FillLoot`: boş boss CMaNGOS listesini alır; QuestieDB'nin listesi CMaNGOS'unkinin alt kümesiyse uzun liste alınır; çelişkide QuestieDB (Forever) kalır.
- Atıf: Ayarlar → Hakkında, Zindan Rehberi'nin alt satırı, README ve CurseForge açıklaması.
**Sonuçlar:**
- 27 boss doldu, 55 boss tamamlandı; `Generated.lua` 193 KB (bütçe 220 KB). Düşme oranları hâlâ yok (21 §Sonra).
- CMaNGOS 1.12'yi anlatır; Forever'ın değiştirdiği ganimet oyundaki toplu testte görülür.
- Veritabanı her makinede kurulu değil: `loot.lua` repo'da durur, `fill-dungeon-loot.lua` QuestieDB olmadan da uygular.

## ADR-038 · Zindan Rehberi'nde boss ganimetinin düşme oranı, CMaNGOS'un zar kuralıyla
**Tarih:** 2026-10-25 · **Durum:** Kabul (P16-13) · ADR-037'nin veritabanını kullanır · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Düşme oranları 21 §Sonra'daydı: QuestieDB'de sadece görev eşyaları için var. ADR-037 ile CMaNGOS classic-db'nin ganimet tabloları elimizde; oranlar orada ama satır başına değil, gruplar ve referans tabloları üzerinden.
**Karar:**
- Oran, CMaNGOS'un zar kuralıyla hesaplanır (`Cmangos.Chances`): grup dışı satır kendi oranıyla; bir grup en çok bir eşya verir (oranlı satırlar kendi oranıyla, oransızlar kalanı eşit böler); referans kendi oranıyla bir kez, sonra tablosu `maxcount` kez. Aynı eşya birden çok yoldan: `1 − Π(1 − p)`. Bir öldürme ve bossun sandığı için.
- `tools/build-data/cmangos/loot.lua` her eşyanın oranını iki ondalıkla taşır; `Generated.lua` boss başına `chances` (loot ile aynı sırada) tam yüzde: `%1`'in altı 0, CMaNGOS'un bilmediği −1 (Forever'ın yeni eşyaları, sadece QuestieDB'deki eşyalar). Boyut: 205 KB (bütçe 220 KB).
- Sadece boss ganimeti; Diğer ganimet'in oranı her çöp NPC'sinde başka olduğundan gösterilmez.
- Arayüz: eşya satırının ikinci satırında `· %20 şans`, tooltip'te `Düşme şansı: %20 (CMaNGOS, yama 1.12)`.
**Sonuçlar:**
- Oranlar 1.12'nin topluluk verisidir; Forever'da farklıysa toplu testte görülür. Tooltip kaynağı ve yamayı söyler.
- Ganimet listesiyle aynı araçla (build-cmangos-loot.lua → fill-dungeon-loot.lua) yenilenir.

## ADR-039 · Savaş Yazısı: oyunun kendi hasar sayıları yeniden stillendirilir; CVar ve font yazımına tek istisna
**Tarih:** 2026-10-28 · **Durum:** Kabul (P19, kullanıcı isteği) · 12 §1.6'ya istisna

**Bağlam:** Kullanıcı oyunun hasar sayılarını (font, okunurluk, savrulma) beğenmiyor; "scrolling combat text" addonlarının yaptığı gibi bunu güzelleştiren, ayarlardan açılıp kapanan bir özellik istedi. Forever Midnight (12.x) tabanlı: `COMBAT_LOG_EVENT_UNFILTERED` addonlara kapalı (01), bu yüzden MSBT, xCT+, NameplateSCT gibi kendi sayısını çizen addonlar çalışmıyor; Midnight için yazılanlar da çoğunlukla istemcinin sayılarının sadece fontunu ve boyutunu değiştirebildiğini söylüyor. Bunu yapmanın yolları 12 §1.6'nın ("CVar'lar sadece okunur", "Global font değiştirilmez") yasakladığı şeyler: `DAMAGE_TEXT_FONT` global'i, `CombatTextFont` font nesnesi ve iki CVar.
**Karar:**
- Nestie kendi kayan yazısını çizmez; istemcinin sayılarını stillendirir. Yeni modül `Modules/CombatText` (23).
- 12 §1.6'ya **tek istisna** bu modüldür ve sadece kullanıcı anahtarı açtığında geçerlidir (varsayılan kapalı). Dokunulanlar tam olarak: `DAMAGE_TEXT_FONT` (`ADDON_LOADED`'da, bir sonraki girişte görünür), `CombatTextFont:SetFont` (boyut korunur), `WorldTextScale(_v2)` ve `floatingCombatTextCombatDamageDirectionalScale(_v2)`. Yazma sadece `Compat.SetCVar`, `Compat.SetDamageTextFont` üzerinden.
- **Her değer geri verilir:** CVar'ın eski değeri ilk değişiklikte SavedVariables'a ve belleğe yazılır; anahtar, güvenli mod, modülü kapatma veya seçeneği bırakma onu geri yazar. Font nesnesinin dosyası, boyutu ve konturu saklanıp geri verilir; `DAMAGE_TEXT_FONT` oyunun dosyasına döner ve bir sonraki girişte hiç yazılmaz.
- CVar'lar savaşta yazılmaz (savaş sonunda). Adı `_v2` olan önce denenir (12.0 hotfix'i), yoksa eski adı; hiçbiri yoksa ayar soluk.
- Fontlar SIL OFL 1.1 ile paketlenir (Anton, Russo One, Bangers, Archivo Black; Inter zaten var), değiştirilmeden, lisans dosyalarıyla. Türkçe harfleri çizmeyenler alınmaz.
- Aynı şeyi yapan addonlar (ElvUI, EllesmereUI, NiceDamage, FontMagic, ClassicNumbers) sadece `IsAddOnLoaded` ile tespit edilir; sayfa "sadece birinden ayarla" der. Nestie onların ayarına dokunmaz.
**Sonuçlar:**
- Paket ~400 KB büyür (dört font).
- Hedeflerin üstündeki sayıların fontu ancak yeniden girişte görünür (V79); sayfa bunu söyler ve fontu önizlemede hemen gösterir.
- Anahtar açıkken Nestie kaldırılırsa iki CVar istemcide kalır (oyunun kendi ayarı gibi, `/console` ile değişir); font global'i ve font nesnesi Nestie olmadan kendiliğinden oyunun değerine döner.
- Kenar çubuğu bir öğe uzar (en küçük pencere yüksekliği +32 px, ADR-035'teki gibi); modül kapatılınca geri iner.
- Forever'da yeni bir combat feed açılırsa (ör. `UNIT_COMBAT` secret değilse) Nestie'nin kendi kayan yazısı ayrı bir karar olarak ele alınır.
- **Güncelleme (2026-10-28, 1.5.0):** Meslekler dalı (ADR-041) aynı ihtiyaç için `Services/CVarGuard`'ı getirdi. Savaş Yazısı'nın iki CVar'ı artık onunla tutulur: kendi `originals` kaydı ve `Compat.SetCVar` çağrısı kalktı; CVarGuard değerleri her çıkışta geri yazar, Savaş Yazısı girişte yeniden uygular. Böylece Nestie kaldırılsa da CVar istemcide kalmaz. 12 §1.6 istisnaları tek listede.

## ADR-040 · Destek sayfasında teşekkür listesi: izinli adlar, alfabetik, tutarsız
**Tarih:** 2026-10-25 · **Durum:** Kabul (kullanıcı kararı) · ADR-035'in "oyun içi isim listesi yok" maddesini değiştirir

**Bağlam:** Kullanıcı en çok bağış yapanların adlarının oyunda listelenmesini istedi. Sıralı liste Blizzard kural 5'e (oyunda bağış isteme) bir teşvik olarak daha açık takılır, kural 1'in ruhuna (bağışçıya ayrıcalık) yaklaşır, CurseForge bağışçı ayrıcalığı tanıtmayı istemez; tutar ve sıra kimin ne verdiğini açığa çıkarır (KVKK/GDPR). Seçenekler kullanıcıya sunuldu: teşekkür listesi, sıralı liste, sıralı + tutarlı, sadece CurseForge.
**Karar:** Teşekkür listesi. Destek sayfasının sonunda `Teşekkürler` kartı: `Data/Support.lua` → `thanks` içindeki, listelenmeye izin veren destekçilerin adları, dilin alfabesiyle, tutar ve sıra olmadan. Liste boşken kart gizli. Adlar oyuna sürümle gelir (addon internete bağlanmaz).
**Sonuçlar:**
- Ad eklemek için izin şart; isteyen hemen çıkarılır (`docs/curseforge/PROJECT.md` §Destek ve bağış kuralları).
- Bağışın karşılığı olarak tanıtılmaz (CurseForge açıklamasında da). Blizzard bir gün uyarırsa kart tek fonksiyonla kalkar.

## ADR-041 · Meslekler: tek tuşla balık override binding ile, ses ve soft target CVar'ları geçici ve geri alınır
**Tarih:** 2026-10-26 · **Durum:** Kabul (P20), CVar istisnasını kullanıcı onayladı (2026-10-26) · ADR-010'u korur, 12 §1.6'ya sınırlı bir istisna getirir

**Bağlam:** Kullanıcı tek tuşla balık tutma, balık sesini öne çıkaran bir ses güçlendirici ve toplama oturumları istedi (`24-FEATURE-PROFESSIONS.md`). Addon kodu büyü yapamaz; Forever'daki tek tuş addon'ları (Fishing-OneKey, ForeverOneKeyFishing) atışı `SecureActionButtonTemplate` ile, çekişi `INTERACTTARGET` override'ıyla yapıyor ve şamandırayı bulmak için soft target CVar'larını açıyor. ADR-010 secure template'i yasaklıyor; 12 §1.6 CVar'ları sadece okumayı söylüyor.
**Karar:**
- **Atış secure template'siz:** tuşa `SetOverrideBindingSpell` (yoksa `SetOverrideBinding(…, "SPELL <ad>")`). Bu, oyuncunun tuşunu oyunun kendi büyü bağlamasına çevirmektir; büyüyü yine oyuncunun tuş basışı yapar. ADR-010 geçerli kalır.
- **Çekiş:** kanal sürerken aynı tuş `INTERACTTARGET` (oyunun etkileşim tuşu). Nestie hiçbir zaman kendi başına atmaz, çekmez, ısırmayı algılamaya çalışmaz.
- **Tuş oyuncunun:** sadece Nestie'nin `NESTIE_FISHING` bağlamasının tuşlarına override konur; varsayılan tuş yok. Sayfadaki `Tuş ata` oyuncunun seçtiği tuşu `SetBinding` + `SaveBindings` ile bu bağlamaya atar, tuşun eski işini sohbete yazar. *(3.7.1'de ADR-070 ile değişti: tuş Nestie'nin ayarında, atamalar hiç yazılmaz, override sadece olta eldeyken.)*
- **CVar istisnası (12 §1.6):** özellik açıkken Nestie şu CVar'ları **geçici** yazabilir: soft target (sadece balıkçılık kanalı sürerken) ve ses (atıştan son kanaldan 20 sn sonrasına kadar). Ses güçlendirici kullanıcı onayıyla varsayılan açık: sadece balık tutarken çalışır; Angler, Simply Fishing, HazeFishingMate ve FishButton da aynısını yapıyor. Hepsi `Services/CVarGuard` üzerinden: ilk değer saklanır (`NestieDB.cvarGuard`, çökmeye karşı), iş bitince, çıkışta ve sonraki girişte geri yazılır; oyuncu arada değiştirirse Nestie o CVar'ı bırakır. Liste kodda sabit (`Professions.Logic`), başka CVar yazılmaz; güvenli modda hiçbiri.
- **Fiyat:** Auctionator yumuşak entegrasyon (`Services/Prices`, 12 §3); yoksa satıcı fiyatı. TSM Forever'da bilinmiyor, şimdilik yok.
**Sonuçlar:**
- Başka bir tek tuş addon'u aynı tuşa override koyarsa en son koyan kazanır; sayfada "benzer addon yüklü" satırı.
- Savaş Yazısı da (ADR-039) boyut ve hareket CVar'larını CVarGuard ile tutar (2026-10-28). `/nestie reset` NestieDB'yi silse de CVarGuard oturumda tuttuklarını unutmaz.
- Soft target menzili istemcide sınırlı olabilir: uzağa düşen şamandıra bulunmaz (V83); oyuncu bir adım atıp yeniden atar.
- Savaşta override değiştirilemez: Nestie `PLAYER_REGEN_DISABLED`'da tuşu bırakır, savaş bitince geri koyar.

## ADR-042 · "Nerede tutulur": CMaNGOS balık verisi, QuestieDB'nin Forever bölgeleri, havuz noktaları su işareti
**Tarih:** 2026-10-26 · **Durum:** Kabul (P21-3) · ADR-037'nin veritabanını ve yolunu kullanır

**Bağlam:** Kullanıcı "seçilen balık için en yakın uygun su" istedi (P21). Balıkçılık ganimeti sunucu verisidir, istemcide yok. Su kütlelerinin yeri hiçbir veride yok.
**Karar:**
- **Kaynak:** CMaNGOS classic-db, ADR-037'deki gibi MariaDB'ye kurulmuş (Full_DB + `Updates/*.sql` + `Updates/Instances/*.sql`). `build-cmangos-fishing.lua` → `tools/build-data/cmangos/fishing.lua` (repo'ya girer): `fishing_loot_template` (referanslar üzerinden, `Cmangos.Chances` ile şans), `skill_fishing_base_level`, balık havuzları (`gameobject_template` tür 25) ve çıkabildikleri yerler (doğrudan, `gameobject_spawn_entry` ve `spawn_group_*` ile).
- **Beceri kuralı** CMaNGOS kodundan (`GameObject::Use`, balık şamandırası): bölgenin taban becerisinin altında tutulmaz, şans `beceri − taban + 5` (yüzde). Gösterilen: `beceri {taban, en az 1} · kaçırmadan {taban + 95}`. Önce alt bölgenin, yoksa bölgenin değeri; ganimet de öyle.
- **Alan → harita:** QuestieDB'nin Forever bölge tabloları (`support/Forever/Zones`, `Loader.Zones`; kurulu addon ya da düz bir QuestieDB çalışma kopyası). Dünya konumu → harita konumu: Forever istemcisinin `UiMapAssignment` kutuları (`Travel.MapPos`, P17'deki yol). `build-fishing.lua` → `Nestie/Data/Fishing/Generated.lua` (tembel, 41 KB; bütçe 48 KB).
- **En yakın su:** havuz noktaları suyun içindedir; bir bölge satırının waypoint'i o haritadaki en yakın havuz noktasına, yoksa haritanın ortasına. Uzak hedefe adım adım rota kendiliğinden (P17).
- Atıf: Ayarlar → Hakkında, README, CurseForge açıklaması.
**Sonuçlar:**
- Veri yama 1.12'nin; Forever'ın yeni bölgeleri (Zephras Isle vb.) ve değişen ganimet yok, toplu testte görülür (V88). Kaynak satırı sayfada.
- Veritabanı her makinede kurulu değil: `cmangos/fishing.lua` repo'da durur; `build-fishing.lua` için sadece QuestieDB çalışma kopyası gerekir.

## ADR-043 · Beceri rehberi: canlı, bilinen tariflerden; tam yol planlayıcı istemci tablosunu bekler
**Tarih:** 2026-10-26 · **Durum:** Kabul (P21-4a)

**Bağlam:** Kullanıcı "sonraki rütbeye en ucuz tarif yolu ve Auctionator'la maliyeti" istedi (P21). Tam yol için her tarifin sarı ve gri eşikleri gerekir (`SkillLineAbility`); bu tablo ne CMaNGOS veritabanında ne çekirdeğinin `sql/base/dbc` dökümünde (sadece `Spell`) var, wago.tools bu ortamdan erişilemiyor, bulunan hazır tarif verilerinin lisansı yok.
**Karar:**
- Şimdi **canlı rehber:** meslek penceresi açıkken istemcinin bildirdiği bilinen tarifler ve renkleri; renk başına puan olasılığı (turuncu 1, sarı 0,75, yeşil 0,25, gri 0) × malzeme maliyeti (`Services/Prices`, oturumun `Değer` ayarı) → puan başına en ucuz altı tarif.
- İki API de okunur (Mainline `C_TradeSkillUI`, eski `GetTradeSkillInfo`), hangisi varsa (V89). Hiçbir şey üretilmez, satın alınmaz.
- Pencere Blizzard'ın meslek penceresinin yanına `SetPoint` ile konur; o pencerenin metotlarına, script'lerine, çocuklarına dokunulmaz.
- **Tam yol planlayıcı** (P21-4b) istemcinin `SkillLineAbility`, `SpellReagents`, `SpellEffect`, `SpellName` dökümü kullanıcının makinesinde alınınca yapılır.
**Sonuçlar:**
- Sarı ve yeşilin ortası bir tahmin: aralığın başında sarı daha çok, sonunda daha az puan verir. Rehber her puandan sonra yeniden hesaplar.
- Eğitmenden öğrenilmemiş tarifler canlı rehberde yok; tam yol planlayıcıya kalır.

## ADR-044 · Yeni özellikler varsayılan kapalı, her biri tek anahtarla

> **İlk kurulum için değişti (ADR-092):** hazır bir set açık gelir; her özelliğin tek anahtarı kuralı aynen geçerli.
**Tarih:** 2026-10-27 · **Durum:** Kabul (kullanıcı kararı, P22)

**Bağlam:** P20–P21 ve backlog işlerinde bazı özellikler varsayılan açık geldi (ses güçlendirici, yem hatırlatıcısı, beceri rehberi, silah ustasında not). Kullanıcı yeni özelliklerin çoğunun kapalı gelmesini ve her birinin açılıp kapatılabilmesini istedi; önceki işler dahil.
**Karar:**
- Oyunun bir ayarını değiştiren, para harcayan, satın alan, bir isteği kabul/ret eden veya ekrana kendiliğinden bir şey getiren her yeni özellik **varsayılan kapalı** gelir ve kendi anahtarıyla açılır (Kolaylıklar için ADR-020 zaten böyleydi).
- Bu turda kapatılanlar: ses güçlendirici, yem hatırlatıcısı, beceri rehberi (`modules.Professions`), silah ustasında not (`modules.WeaponTrainers.notice`), yön okunda varış süresi (`settings.navEta`, yeni anahtar).
- İstisna: **tek tuşla balık** açık kalır; oyuncu bir tuş bağlamadan hiçbir şey yapmaz, tuş bağlamak zaten açık bir istektir. Sadece bilgi gösteren sayfa içi araçlar (Nerede tutulur, oturum geçmişi) anahtarsızdır.
- Bu dal henüz yayınlanmadığı için göç (migration) yok; varsayılanlar değişir.
**Sonuçlar:**
- Yeni kurulumda Nestie kendiliğinden ses, para, grup veya ekran üzerinde bir şey yapmaz; kullanıcı ilgili sayfadan açar.
- Testler özelliği açarak başlar; "varsayılan kapalı" her özellikte ayrıca test edilir.

## ADR-045 · Müzayedeci, pet trainer ve posta kutusu ayrı bir kasaba dosyasından (`Town.lua`)
**Tarih:** 2026-10-27 · **Durum:** Kabul (P22-6) · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Kullanıcı müzayede, posta kutusu ve pet trainer kategorilerini istedi. Ana NPC dosyası (`Generated.lua`) kullanıcının kurulu QuestieDB'sinin baked TOC'undan üretilir (ADR-016); bu ortamda o TOC yok, QuestieDB'nin sürüm paketleri proxy'den indirilemiyor ve checkout'u baked hale getiren `generate.lua` indirilmiş kod olduğundan çalıştırılmadı. Posta kutuları NPC değil, nesne.
**Karar:**
- Üç kategori ayrı bir üretilmiş dosyada: `tools/build-data/build-town.lua` → `Data/NPCs/Town.lua`. Builder hem baked TOC'u (`Loader.Load`) hem checkout'u (`Loader.Source`, satırlar sandbox'ta veri olarak) okur.
- `Generated.lua` bu iş için yeniden üretilmedi: kaynak modunda Forever düzeltmeleri (trace'ler) uygulanmadığından ana NPC verisi bozulurdu.
- Posta kutusu her yeri için negatif ID'li bir satır; fraksiyon başkentten. NpcIndex town satırlarını generated sayar, var olan NPC'ye sadece kategori ekler.
- Kategoriler (`auction`, `mailbox`, `pet`) varsayılan **gizli** (ADR-044): Ayarlar → Hizmetler'den açılır; pet trainer sadece avcılara (`classFilter`).
**Sonuçlar:**
- Veri bugün çalışır; kurulu QuestieDB'yle `build-town.lua` tekrar çalıştırılınca düzeltmeli veriye geçilir.
- Forever'a özgü bölgelerdeki posta kutusu ve müzayedeciler, QuestieDB ham verisinde yoksa eksik kalır.


## ADR-046 · Arayüz yenilemesi: üç grup, hub sayfaları, kayan kenar çubuğu, Genel bakış
**Tarih:** 2026-10-29 · **Durum:** Kabul (kullanıcı kararı, P23, `25-UI-REDESIGN.md`)

**Bağlam:** Kabuk iki modül için kuruldu; 1.5.0'da kenar çubuğu 14 öğe taşıyor, ARAÇLAR grubunda birbiriyle ilgisiz 9 sayfa var ve pencere listeyi sığdırmak için en az ~620 px oluyor (varsayılan 520). Ayarlar tek sayfada 76 satır, Hizmetler'in 20 ayarı oraya gömülü, 9 hatırlatıcı 6 yerde, 18 özellik varsayılan kapalı ve 7 sayfaya dağılmış. UI/UX incelemesinin 16 önerisinin hepsi kabul edildi.
**Karar:**
- Gruplar `explore` (KEŞİF), `character` (KARAKTER), `utility` (ARAÇLAR). Görevler, Meslekler, Ekipman `character`'a geçer.
- **Hub sayfası:** birden çok sayfayı sekmelerle tek kenar öğesinde toplar (`UI/Shell/Hubs.lua`). `Screen` (Ekran: Bilgi çubuğu, Tehdit, Hasar sayıları, Oyun çubukları) ve `Reminders` (Hatırlatıcılar: çekirdek Bildirimler sekmesi + Bufflar). Modül `hub = "<id>"` alanıyla katılır; sayfa kimliği değişmez, `Open("InfoBar")` hub'ı o sekmede açar.
- Kenar çubuğunun modül listesi kendi içinde kayar; pencerenin en küçük yüksekliği modül sayısına bağlı olmaktan çıkar (`FitSidebar` kalkar).
- En üstte çekirdek **Genel bakış** sayfası; oturumun ilk açılışında o, sonra son sayfa (S3-C).
- Destek ve sürüm footer'a iner; footer'ın solu aktif waypoint'i gösterir.
- Modül şemaları Ayarlar'dan modülün sayfasındaki ⚙ çekmecesine taşınır; Ayarlar beş sekmeye bölünür; başlıkta arama.
**Sonuçlar:**
- Kenar çubuğu 11 öğe; yeni bir modül pencereyi büyütmez.
- Kart sayfaları hub içinde gömülü çizilir (başlıksız); `CardPage` bunu ebeveyninden anlar, modül kodu değişmez.
- Oyuncunun kayıtlı sayfası ve bütün ayarları korunur.

## ADR-047 · Çekirdek sayfalar için kayıtlar: Features, Reminders, Overview
**Tarih:** 2026-10-29 · **Durum:** Kabul (P23) · **3.0'da Overview kaydı kalktı (ADR-060)**

**Bağlam:** Genel bakış, Hatırlatıcılar, ilk kurulum hazır ayarı ve arama birden çok modülün anahtarlarını ve verisini tek yerde göstermeli. Altın kural 4: modüller birbirini, çekirdek de modülleri doğrudan çağırmaz.
**Karar:**
- Üç servis, Tracking'in kayıt düzeniyle: `Services/Features.lua` (özellik anahtarları: id, ad, açıklama, ikon, sayfa, get/set), `Services/Reminders.lua` (hatırlatıcılar: bölüm, kanal, get/set, alt satırlar), `Services/Overview.lua` (Genel bakış'ın yakındakileri ve önerileri).
- Modül `OnEnable`'da kaydolur; `ModuleManager` modül kapanınca `UnregisterOwner(name)` çağırır. Değerin kendisi modülün DB yolunda kalır, kayıt sadece okur ve yazar.
- Kayıt değişince `NESTIE_FEATURES_CHANGED` / `NESTIE_REMINDERS_CHANGED` yayınlanır.
**Sonuçlar:**
- Yeni bir modül Genel bakış'a, Hatırlatıcılar'a ve aramaya kendi kaydıyla girer; çekirdek sayfa değişmez.
- Hazır ayarlar kimliklerle yazılır (`Data/Presets.lua`); kapalı bir modülün özelliği atlanır.

## ADR-048 · İlk kurulumda hazır ayar; güncelleyene bildirim yok
**Tarih:** 2026-10-29 · **Durum:** Kabul (kullanıcı kararı, S4, S6)

**Bağlam:** ADR-044 gereği özellikler varsayılan kapalı; bedeli keşfedilmemek. Kullanıcı ilk kurulumda bir hazır ayar adımı istedi (C2) ve güncelleyen oyunculara ayrıca bir şey gösterilmemesini seçti (S6-A).
**Karar:**
- Hoş geldin penceresinin dil adımından sonra seçilen dilde ikinci adım: Sade · Önerilen · Kendim seçeceğim. Önerilen: otomatik tamir, çöp satışı, nameplate görev işareti, bilgi çubuğu, eksik bufflar, hasar sayıları fontu (S4).
- Varsayılanlar değişmez (ADR-044 aynen geçerli); açılan her şey oyuncunun Başla'ya basarak yaptığı seçim. ✕ hiçbir şeyi değiştirmez.
- Pencere sadece dil seçilmemişken çıkar; mevcut kurulumlarda ne o ne de "düzen değişti" notu görünür. Değişiklik sürüm notunda anlatılır.
**Sonuçlar:**
- Hasar sayıları fontu bir sonraki girişte görünür (ADR-039); Önerilen'i seçen oyuncuya ikinci adımın altında bu söylenir.

## ADR-049 · 2.0.0 tek sürüm; bildirim süresi genel bir ayara taşınır
**Tarih:** 2026-10-29 · **Durum:** Kabul (kullanıcı kararı, S7-C)

**Bağlam:** Yenileme üç faza bölünebilirdi; kullanıcı hepsinin tek dalda, tek sürümde çıkmasını seçti.
**Karar:**
- P23'ün bütün işleri bu dalda; sürüm **2.0.0** (kabuk değiştiği için ana sürüm). Oyun içi doğrulama tek büyük tur (09 §0 9z21).
- Bildirim süresi `modules.Services.reminders.duration`'dan `settings.toast.duration`'a taşınır; eski değer varsa ilk açılışta bir kez kopyalanır. Bütün toast'lar bu süreyi kullanır.
**Sonuçlar:**
- Bir sorun bütün sürümü bekletir; bu yüzden her parça offline testli ve kendi commit'inde.

## ADR-050 · Dikişsiz dünya haritası Blizzard'ın haritasında; altın kural 10'a sınırlı istisna
**Tarih:** 2026-10-31 · **Durum:** Kabul (kullanıcı kararı, P24) · ADR-012'ye (uyumluluk) sınırlı bir istisna · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Kullanıcı OpenMap'in özelliklerini Nestie'de istedi (26). Üç yol incelendi: Nestie'nin kendi harita penceresi (A), Blizzard'ın haritasını dikişsiz yapmak (B), sadece OpenMap ile uyum (C). Kullanıcı B'yi seçti; şartları: aynı işi yapan addon etkinse uyarı, açılıp kapanabilme, OpenMap'i aratmayan akıcılık. B, kaydırma kabının zoom seviyelerine ve kaydırma sınırına müdahale gerektirir; OpenMap de bunu yapıyor.
**Karar:**
- Dikişsiz harita Blizzard'ın `WorldMapFrame`'inde: sanat bir data provider'la; zoom seviyeleri `CreateZoomLevels` sonrası kancayla (`zoomLevels` tablosu yazılır); kaydırma sınırı için `ScrollContainer.CalculateScrollExtentsAtScale` **sadece özellik açıkken** Nestie'nin fonksiyonudur (diğer haritalarda Blizzard'ınkini çağırır); animasyon karelerinde kaydırma kabının ölçek ve kaydırma alanları doğrudan yazılır; tıklama ve açılış `ResetZoom` sonrası kancayla. Altın kural 10'un istisnası bunlarla sınırlıdır; başka metot değiştirilmez, Blizzard'ın frame'leri gizlenmez.
- Özellik varsayılan kapalı; kapatınca, güvenli modda ve çakışmada Blizzard'ın fonksiyonları ve tabloları geri konur, sağlayıcı kaldırılır.
- Aynı işi yapan addon (OpenMap, ZMap, WanderMap, Forever Simple World Map, Magnify, PatchToolsMaps) yüklüyse Nestie haritaya hiç dokunmaz; Harita kartında uyarı bandı (P23-5) ve girişte bir sohbet satırı.
- Bölge kenarları, veri hattında oyunun bölge vurgu dokularından (`UiMapArt.HighlightFileDataID`) ve keşif parçalarının birleşiminden (`WorldMapOverlay`) üretilen alfa maskeleriyle iki geçişte (hale + sıkı) harmanlanır (26 §4.3). Bölge, kıta ve keşif sanatı çalışma anında istemciden; Nestie sadece maskeleri gönderir (1,7 MB).
- Kod Nestie'nin; OpenMap (MIT) sadece Forever API gerçeklerini doğrulamak için okunur, dokuları ve üçüncü kişi sanatı alınmaz.
- Harita değişimi (`SetMapID`) savaşta yapılmaz.
**Sonuçlar:**
- Taint riski: oyun içi testte savaşta harita, görev günlüğü ve pin'ler kontrol edilir (V99). Sorun çıkarsa özellik kapalı kalır, Nestie'nin geri kalanı etkilenmez.
- Görüntü OpenMap'in pişirilmiş katmanları kadar ayrıntılı değil (renk eşleme, haritası olmayan topraklar, mağaralar yok); karşılığında addon boyutu ~4 MB artar, 270 MB değil.
- Blizzard harita kodunu değiştiren bir yama özelliği bozabilir; açılışta beklenen alanlar yoksa özellik sessizce devre dışı kalır ve kartta söylenir.


## ADR-051 · Müzayede: Nestie'nin penceresi oyunun penceresinin üstünde, kendi fiyat defteri
**Tarih:** 2026-11-01 · **Durum:** Kabul (kullanıcı isteği, P26) · ADR-044'e kullanıcının istediği bir istisna · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Kullanıcı Auctionator'ın özelliklerini (tam ve hızlı tarama, tooltip'te fiyat, meslekte maliyet ve kâr, alım ve satım) Nestie'de istedi; müzayede açılınca önce Nestie'nin ekranı gelsin, bu da ayarlanabilsin (27). Forever'ın müzayedesi ve meslek penceresi retail tipidir (wago.tools, `wowf 1.60.1.70707`). Auctionator kendi sekmelerini oyunun penceresine, `AuctionHouseFrame`'in alanlarını (`displayMode`) yazarak ekliyor; bu Nestie'nin altın kural 10'una aykırı.
**Karar:**
- Nestie'nin müzayede penceresi `AuctionHouseFrame`'in **çocuğu**, köşelerine bağlı, onun üstünde; oyunun penceresi gizlenmez, metodlarına ve alanlarına dokunulmaz. `Blizzard` düğmesi Nestie'ninkini gizler; oyunun penceresinin altındaki Nestie düğmesi (Nestie'nin çerçevesi) geri getirir. ✕ `C_AuctionHouse.CloseAuctionHouse` ile kapatır.
- `Önce Nestie açılsın` **varsayılan açık**: ADR-044'ün "ekrana kendiliğinden bir şey getiren" kuralına kullanıcının açıkça istediği istisna. `Açılınca tara` varsayılan `Tam` (para harcamaz, ekrana bir şey getirmez; 15 dakikalık sınırla). Alım, satış, iptal hiçbir zaman kendiliğinden olmaz: hepsi oyuncunun tıklamasıyla, alım ve iptal iki adımlı.
- Fiyatlar Nestie'nin kendi defterinde (`Services/AuctionData`, `NestieDB.auction`, diyar + fraksiyon başına, kayıt başına tek string, N günlük geçmiş). `Services/Prices` önce bu defteri, sonra Auctionator'ı, sonra satıcı fiyatını okur; Professions modülü değişmeden yararlanır.
- Kısıtlı (`HasRestrictions`) çağrılar sadece Nestie'nin düğmelerinin `OnClick`'inde; sunucuya giden sorgular bir throttle kuyruğunda (`IsThrottledMessageSystemReady`).
- Meslek penceresinde: `SchematicForm`'a çocuk bir şerit ve `hooksecurefunc(form, "Init")`; Blizzard'ın callback kayıtlarına (`RegisterCallback`) eklenmez.
- Auctionator'ın kodu (Mainline/ModernAH) sadece Forever API gerçeklerini ve yöntemi anlamak için okundu; Nestie'nin kodu kendisinin.
**Sonuçlar:**
- Auctionator yüklüyken iki addonun açılışı çakışabilir: sayfada uyarı bandı ve `Önce Nestie açılsın`'ı kapatan düğme.
- Oyun penceresi taşınırsa Nestie'ninki onunla gider; kendi boyutu yoktur.
- `SavedVariables` büyür: 5.000 eşyalık bir defter ~0,4 MB. Geçmiş gün sayısı ayardan kısaltılabilir, `Fiyatları sil` defteri boşaltır.
- Oyun içi doğrulama (V103–V110) çıkıştan sonra; bir API beklendiği gibi değilse ilgili sekme veya şerit kendini gizler, Nestie'nin geri kalanı etkilenmez.

## ADR-052 · Harita katmanları: modüller kaydeder, tek sağlayıcı çizer, her haritada
**Tarih:** 2026-11-02 · **Durum:** Kabul (kullanıcı kararı, P25) · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** P25, dikişsiz haritanın üstüne OpenMap'teki katmanları (zindan girişleri, iskeleler, uçuş ustaları, hizmetler …) getirir (26 §2, §9). Katmanların verisi farklı modüllerde (Zindan Rehberi, yol tarifi, Hizmetler); modüller birbirini çağırmaz (kural 4). Forever'ın kendi haritası zindan girişlerini bilerek göstermiyor (`CanShowDungeonEntrancesOnMapFilterOption` → `false`). Harita pin'leri kanvasın çocuğu; ölçek sınırı olmayan pin zoom'la büyür (`MapCanvasPinMixin:ApplyCurrentScale`).
**Karar:**
- `Services/MapLayers` bir kayıt: modül `Register({ id, owner, labelKey, icon, points() })`. Çizen tek yer `UI/Pins/MapLayerPins`, tek data provider ve tek pin şablonu (`NestieMapLayerPinTemplate`); konum §5.1'in yolu (dikişsiz görünümde `StitchedMap`, değilse dünya koordinatı).
- Katmanlar **her haritada** çalışır, dikişsiz harita kapalıyken de: Harita modülünün anahtarına bağlı değildir.
- Her katman kendi anahtarıyla, **varsayılan kapalı** (ADR-044), hesap başına (`settings.mapLayers`). Harita sayfasındaki Katmanlar kartından ve oyunun harita filtre menüsünden (`Menu.ModifyMenu("MENU_WORLD_MAP_TRACKING")`, kural 10'un desteklenen yolu) açılır. Menü bölümü `worldmapmenu` entegrasyonudur: Ayarlar → Uyumluluk'tan ve güvenli modla kapanır.
- Aynı yerdeki noktalar tek pin olur; menü ve tooltip hepsini sıralar.
- Katman pin'leri ekranda sabit boyludur (`SetScalingLimits(1, 1, 1.15)`); aynı sınır Nestie'nin dünya haritası pin'lerine (`WorldMapPins`) de konur.
**Sonuçlar:**
- Yeni katman bir modülün `OnEnable`'ında tek kayıt; modül kapanınca `UnregisterOwner` ile katman kartta ve menüde görünmez.
- Pin tıklaması başka bir modülün penceresini açabilir (Zindan Rehberi) ama bunu katmanın sahibi olan modül kendi `onClick`'inde yapar.
- Oyun içi doğrulama: V111 (menü tag'i ve onay kutuları), V112 (giriş konumları), V113 (pin boyu ve tıklama), V114 (zindan Rehberi haritanın önünde).

## ADR-053 · Beceri yol planı: istemcinin eşikleri, CMaNGOS'un eğitmenleri, sadece öğrenilebilir tarifler
**Tarih:** 2026-11-02 · **Durum:** Kabul (P21-4b) · ADR-043'ü tamamlar

**Bağlam:** ADR-043 tam yol planlayıcıyı istemcinin tarif tablolarına bağlamıştı; wago.tools bu ortamdan erişilebilir oldu (`forever-art.js --recipes` çalıştı). İstemcide sarı ve gri eşikler var ama tarifin **öğrenme becerisi** (turuncunun başı) `MinSkillLineRank`'te hep 1; 1.12'nin öğreten büyülerinin çoğu Forever istemcisinde yok. CMaNGOS classic-db (GPL, ADR-037 ile zaten kaynak) eğitmen listelerini, fiyatlarını, tarif eşyalarını ve öğreten büyüleri (`spell_template`) taşıyor.
**Karar:**
- Eşikler, malzemeler ve yapılan eşya istemciden (`SkillLineAbility`, `SpellReagents`, `SpellEffect`); öğrenme becerisi, eğitmen fiyatı ve tarif eşyası CMaNGOS'tan. `cmangos-recipes.js` dökümü veritabanı sunucusu olmadan (gzip SQL'in INSERT satırları) okur; `build-recipes.lua` birleştirir ve kontrol eder.
- Planlayıcı sadece **bildiğin** ve **eğitmenin ya da mesleğin öğrettiği** tarifleri kullanır; düşen ve satıcıdan alınan tarifler sadece biliniyorsa (bulunabilirliği belirsiz).
- Açgözlü seçim: her puanda puan başına beklenen maliyet en düşük tarif; eğitmen fiyatı ilk kullanımda bir kez. Ara ürünler (ör. Bronze Bar) kendi fiyatlarıyla sayılır, ayrıca üretilmez.
- Veri tembel (`ns.Data.LoadRecipes`), satırlar konumsal (156 KB); sadece rehber açıkken bir kez çözülür.
**Sonuçlar:**
- Forever'ın yeni tariflerinin çoğunun kaynağı bilinmiyor: biliyorsan kullanılır, bilmiyorsan yolda görünmez; hiçbir tarif yetmezse yol orada durur ve söyler.
- Eşikler Forever'ın; öğrenme becerisi 1.12'nin. Forever bir tarifin öğrenme becerisini değiştirdiyse yol bir puan erken ya da geç önerebilir (V115).

## ADR-054 · Zindan haritasında boss pin'leri: CMaNGOS konumları, WotLK Classic'in kat kutuları, belirsizse pin yok
**Tarih:** 2026-11-02 · **Durum:** Kabul (P27-5) · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** 21 §Sonra'daki "harita üstünde boss pin'leri" için bossun hangi katta ve resmin neresinde olduğu gerekir. QuestieDB zindan içi konumları `-1, -1` tutuyor; Forever istemcisinde zindan haritası (uiMap) yok, Classic Era'da da yok. CMaNGOS classic-db yaratıkların dünya konumunu (yard) taşıyor; WotLK Classic istemcisinde aynı eski kat resimleri (`Interface\WorldMap\<zindan>`) için uiMap'ler ve dünya kutuları (`UiMapAssignment`) var.
**Karar:**
- Konum CMaNGOS'tan, kat kutusu WotLK Classic'ten (`wago.tools`, 3.4.3.54261); x, y kutunun içinde 0–100 (batıdan doğuya, kuzeyden güneye).
- Bir zindanın uiMap'leri ID sırasıyla Rehberin katlarıdır; sayılar tutmazsa zindan dışarıda kalır.
- Kat seçimi verinin izin verdiği kadar: tek kutu → o kat; birden çok → kenarda kalan elenir, sonra katların yaratıklardan öğrenilen yükseklik aralıkları; hâlâ belirsizse **pin konmaz** (yanlış katta pin, pinsizlikten kötü).
- Veri hattı veritabanı sunucusu olmadan (dökümün INSERT satırları, `cmangos-spawns.js`); addona 3 KB'lık sonuç girer.
**Sonuçlar:**
- 156 bossun 112'si pinli; Naxxramas ve Blackwing Lair gibi katları aynı kutuda olan raidlerin çoğu pinsiz.
- Kat sırası varsayımı ve kutuların resimle hizası oyunda doğrulanır (V116); yanlış bir zindan `build-bosspins.lua`'da bir istisna listesiyle düzeltilir.

## ADR-055 · Harita araçları: Nestie'nin kendi çerçeveleri, tek istisna pencere boyutu
**Tarih:** 2026-11-02 · **Durum:** Kabul (P25-3 … P25-16) · ADR-050 ve ADR-052'yi tamamlar · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** P25'in kalanı (26 §2 satır 8–21) haritaya araç çubuğu, arama, işaretler, kalem, etiket ve pencere boyutu getirir. Blizzard'ın haritasında tıklama işleyicisi tablosuna eklemek ve metotlarını değiştirmek taint riskidir (MapClick'in kararı, P17).
**Karar:**
- Araç çubuğu, etiket, Ctrl yakalayıcısı, kalemin çizim yüzeyi ve pencere tutamacı **Nestie'nin kendi çerçeveleri**; Blizzard'ın haritasının çocuğu olarak durur, Blizzard'ın hiçbir alanına ya da metoduna yazmaz. Yakalayıcılar sadece gerektiğinde (Ctrl basılıyken, kalem açıkken) görünür ve kendi tuşu dışındakileri geçirir.
- Kancalar `HookScript` (OnShow/OnHide) ve `hooksecurefunc` (`TakeTaxiNode`, `WorldMapFrame.Minimize`/`Maximize`).
- **İstisna:** pencere boyutu `WorldMapFrame:SetSize` ile; sadece özellik açıkken, sadece pencereli haritada, savaşta değil; kapatınca Blizzard'ın `minimizedWidth`/`minimizedHeight`'i geri konur. Taşıma ve ölçek panel yöneticisine bırakıldı.
- Paylaşım addon mesajıyla (`NestieMark`), alan önce onaylar; Nestie hiçbir zaman kendiliğinden işaret eklemez.
- Hepsi varsayılan kapalı (ADR-044): araç çubuğu, etiket, pencere boyutu ve her katman kendi anahtarıyla; Ctrl + tık açık ama sadece Harita modülü açıkken ve güvenli modda değilken.
**Sonuçlar:**
- Oyun içi doğrulama: V117 (araç çubuğu ve yakalayıcılar haritanın tıklamalarını bozmuyor, taint yok), V118 (`GetMapLevels`), V119 (`GetQuestsOnMap`), V120 (grup konumları), V121 (`GetExploredMapTextures` ofsetleri parçalarla eşleşiyor), V122 (`TakeTaxiNode` kancası ve `slotIndex`), V123 (pencere boyutu ve UIPanel düzeni).

## ADR-056 · Otomatik veri tazeleme: haftalık iş akışı, tek PR, birleştirme elle
**Tarih:** 2026-11-03 · **Durum:** Kabul · ADR-016'yı (kurulu QuestieDB) gevşetir

**Bağlam:** Veri QuestieDB, CMaNGOS classic-db ve Forever istemcisinden (wago.tools) gelir; hepsi sık güncellenir. Güncellemeyi fark etmek ve veri hatlarını sırasıyla çalıştırmak elle yapılıyordu; ana veri hatları kurulu QuestieDB addon'unu (baked) istiyordu.
**Karar:**
- `tools/build-data/sources.json` verinin üretildiği sürümleri tutar (QuestieDB ve classic-db commit'i, `wowf` derlemesi).
- `.github/workflows/data-refresh.yml` haftada bir kaynakları sorar; biri yeniyse QuestieDB'yi kendi `generate.lua Forever`'ıyla pişirir (kurulu addon gerekmez), classic-db'yi MariaDB'ye kurar, `tools/build-data/refresh/run.sh` ile bütün veri hatlarını ve testleri çalıştırır.
- Sadece damgası değişen dosyalar geri alınır; veri değiştiyse `data-refresh/<dal>` dalında **tek PR** açılır veya güncellenir. Açıklamada kaynak farkları, adımlar, testler, sayılar ve NPC farkları.
- Hiçbir şey kendiliğinden birleşmez: veri değişikliği oyunda bakmayı gerektirebilir. Kırık adım iş akışını kırmızı bitirir, PR yine açılır.
- Forever tabloları ve resimleri sadece yeni derlemede yeniden dökülür (wago.tools'a yük).
**Sonuçlar:**
- Haberdar olma GitHub'ın PR ve başarısız run bildirimleriyle; ek servis yok, gizli anahtar yok.
- Yeni bir veri hattı `run.sh`'a eklenmeli (nestie-data skill'i ve 03 §9).
- Zamanlanmış çalışma sadece varsayılan dalda; iş akışına dokunan bir push PR açmadan dener.

## ADR-057 · Dikişsiz haritada minimap karoları: istemcinin WDT dosyalarından, en yakın zoom'da
**Tarih:** 2026-11-03 · **Durum:** Kabul (P25-19) · ADR-050'yi tamamlar · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** 26 §6'nın "Sonra"sı: en yakın zoom'da bölge resmi büyüyüp bulanıklaşır. Minimap'in arazi resimleri (karo başına 512 px, 533⅓ yarda) üç kat daha ayrıntılıdır, ama hangi dosyanın hangi karoya ait olduğu DB2 tablolarında değil, kıtanın WDT dosyasının `MAID` bölümündedir.
**Karar:**
- `tools/build-data/forever-minimap.js` iki kıtanın WDT'sini (`Map.WdtFileDataID`) wago.tools'tan indirir, her karonun minimap dosya kimliğini (`MAID`'deki sekizincisi) `forever/map/MinimapTiles.csv`'ye yazar; `build-map.lua` karoları Azeroth'un o kıtadaki atamasıyla (bölge dikdörtgenleriyle aynı dönüşüm) yerleştirir ve `Data/Map` içinde `minimap` olarak satır satır yazar (+15 KB). Kıtanın dikdörtgeni dışındaki karolar (test adaları) atılır.
- `Art.lua` karoları en üst katmanda (`LEVELS.minimap`) bir karonun ekran/doku oranıyla (`FADES.minimap` 0.45–0.75) soldurarak gösterir; sadece görünümün çevresindeki karolar dokulu, çıkan karo dosyasını bırakır ve havuza döner.
- `modules.Map.minimap` varsayılan kapalı (ADR-044), Harita → Dikişsiz harita kartında anahtar.
**Sonuçlar:**
- Haritası olmayan topraklar (26 §2 satır 3) en yakın zoom'da arazi resmiyle görünür.
- Keşfedilmemiş alan ayarı karolara uygulanmaz (oyunun minimap'i de keşfe bakmaz).
- Oyun içi doğrulama: V124. Veri tazeleme (ADR-056) yeni derlemede karoları da döker.

## ADR-058 · Kavisli rotalar: ayrı, tembel yol dosyası; rota başına tek dönüşüm
**Tarih:** 2026-11-03 · **Durum:** Kabul (P25-20) · ADR-052'yi genişletir

**Bağlam:** Gemi ve zeplin katmanları duraktan durağa düz çizgi çiziyordu, uçuşların hiç çizgisi yoktu. İstemcinin `TaxiPathNode` tablosu her yolun ara noktalarını verir (~11 000 nokta).
**Karar:**
- Yollar `Data/Travel/Paths.lua`'da, `Generated.lua`'dan ayrı ve tembel: rota bulma onları istemez, katman açılmadan bellek harcamaz.
- Noktalar Douglas–Peucker ile 15 yardaya sadeleşir (bölge zoom'unda ~3–5 piksel), kıta haritasında on binde birlik tamsayı.
- Çizimde bir rotanın noktaları tek doğrusal dönüşümle yerleşir; nokta başına harita API çağrısı yok. Açık haritanın uzağındaki parçalar çizilmez.
- Uçuş yolları ayrı katman (`map.flightpaths`): uçuş ustası pin'leri yolları açmadan da kullanılabilsin; varsayılan kapalı (ADR-044).
**Sonuçlar:** Uçuş yolları açıkken kıta haritasında ~1000–1500 `Line`; oyunda akıcılık V125. Veri tazeleme (ADR-056) yeni derlemede yolları da üretir.

## ADR-059 · Eğitim listesi: What's Training?'in Forever verisi, büyü kitabının üstünde Nestie'nin paneli
**Tarih:** 2026-11-04 · **Durum:** Kabul (kullanıcı kararı, P29) · ADR-051 ve ADR-056'yı izler · **3.0'da kaldırıldı (ADR-060)**

**Bağlam:** Kullanıcı "What's Training" addonunun büyü kitabına eklediği, sınıf eğitmeninde şimdi ve ileride öğrenilecek büyüleri gösteren listeyi Nestie'de istedi. Forever'ın eğitmen listeleri klasikten farklı (yeni büyüler: Call of the Elements, Totemic Recall, Fire Nova; farklı ücretler). Projede zaten olan CMaNGOS classic-db dokuz sınıfta büyülerin %90–98'ini tutturuyor ama Forever'ın yeni büyülerini ve avcı/druid ücretlerinin çoğunu bilmiyor; ücretler sunucuda olduğu için istemcinin tablolarında da yok. What's Training?'in Forever (`camelot`) listeleri istemcinin `SkillLineAbility` tablosuyla birebir (şamanda 168/168 büyü, 167/168 seviye) ve MIT lisanslı.
**Karar:**
- Veri **What's Training?**'in `Classes/Camelot/<Sınıf>.lua` dosyalarından (MIT; kullanıcı seçti). `tools/build-data/build-training.lua` dosyaları **sadece veri olarak** okur: boş ortamda (global, `io`, `os` yok), `wt.forClass` için bir taslakla; çıktı `Nestie/Data/Training.lua`. Lisans metni ve telif satırı bu dosyanın başında (pakette), README'de atıf.
- Kaynak haftalık tazelemenin dördüncü kaynağı (ADR-056): `sources.json` → `whatstraining.commit`, `check.js` `git ls-remote` ile sorar, iş akışı klonlar, `run.sh`'ın `training` adımı üretir, PR açıklamasında fark bağlantısı. Kontrol kırılırsa eski dosya kalır.
- Görev büyüleri, warlock kitapları ve avcı pet becerileri bu turda yok; itibar indirimi yok (temel ücret).
- **Büyü kitabında** müzayede penceresi gibi (ADR-051): Nestie'nin paneli `PlayerSpellsFrame.SpellBookFrame`'in çocuğu ve üstünde, düğmesi kitabın altında; oyunun çerçeveleri gizlenmez, değiştirilmez; tek kanca kitabın `OnShow`'una `HookScript`. Gamepad arayüzünde, güvenli modda ve ayar kapalıyken bağlanmaz.
- **ADR-044'e istisna:** `modules.Training.spellbook` **varsayılan açık**. Düğme sadece oyuncunun açtığı bir pencerenin içinde görünür, kendiliğinden ekrana bir şey getirmez, sadece bilgi gösterir (Nerede tutulur gibi); kullanıcı özellikle bu yüzeyi istedi. Sayfadaki ve ayarlardaki anahtarla kapanır.
**Sonuçlar:**
- Liste Forever'ın gerçek eğitmen listesine en yakın kaynaktan gelir; WT güncellenince veri tazelemesi PR açar.
- WT'nin verisi yanlışsa Nestie'ninki de yanlış olur; oyunda bulunan farklar `28` §Kapsam'daki "eğitmenin gerçek listesiyle düzeltmek" işiyle (sonra) giderilebilir.
- Oyun içi doğrulama: V126 (büyü kitabı çerçevesi ve panelin yeri), V127 (eski rütbelerin bilinir görünmesi, kaldırılan büyüler).

## ADR-060 · 3.0: Nestie hafifliyor; başka addonların iyi yaptığı özellikler çıkar
**Tarih:** 2026-11-05 · **Durum:** Kabul (kullanıcı kararı, P30) · ADR-003, ADR-005, ADR-017, ADR-018, ADR-032, ADR-037, ADR-038, ADR-045, ADR-050, ADR-051, ADR-052, ADR-054, ADR-055, ADR-057, ADR-059'u kaldırır; ADR-004, ADR-016, ADR-047'yi daraltır

**Bağlam:** Nestie 2.4'te dürbün menüsünde NPC bulucu, Silah Eğitmenleri, Zindan Rehberi, dikişsiz dünya haritası (katmanları ve araçlarıyla), müzayede penceresi ve eğitim listesi taşıyordu: paketin yarısından fazlası (NPC, zindan, harita ve eğitim verisi, harita maskeleri, ~170 Lua dosyası) bu özelliklerdi. Kullanıcı addonu hafifletmek istedi; bu işleri zaten iyi yapan yaygın addonlar var: NPC'lerin yeri için **Questie**, harita için **OpenMap**, müzayede için **Auctionator**, zindanlar için oyunun kendi **Dungeon Journal**'ı.
**Karar:**
- Çıkanlar (kod, veri, doku, dil anahtarı, test, araç, doküman hepsiyle): `Modules/WeaponTrainers`, `Modules/Services` (Hizmetler sekmesi, hizmet hatırlatıcıları), `Modules/Dungeons`, `Modules/Map`, `Modules/Auction`, `Modules/Training`; `NpcIndex`, `Locator`, `Tracking`, `Collector`, `Overview`, `StitchedMap`, `MapLayers`, `AuctionData`, `Upgrades`; dürbün menüsü bölümü, NPC pin'leri (minimap ve dünya haritası), harita katmanı pin'leri, dünya haritası menüsü, OpenMap entegrasyonu; artık kullanılmayan widget'lar (List, ListRow, NumberBox, MoneyBox, ProgressBar, Drawer) ve ⚙ sayfa ayarı çekmecesi (`GetSettingsSchema`); 873 dil anahtarı; `Data/NPCs`, `Data/Dungeons`, `Data/Map`, `Data/Training.lua`, `Media/Textures/MapMask`; veri hattının NPC, kasaba, zindan, ganimet, harita, minimap, boss pin'i ve eğitim adımları ve What's Training? kaynağı.
- Kalanlar: Nestie waypoint'i (minimap pin'i, Nav Pill, adım adım yol tarifi, haritada Shift + sağ tık), `WeaponSkills`/`WeaponRules` (Ekipman danışmanı okur), `Services/Prices` (sadece Auctionator ve satıcı fiyatı; toplama oturumu ve beceri rehberi). Başlatıcıların sağ tıkı artık **hızlı menü** açar (`UI/Integrations/QuickMenu.lua`): pencere, otomasyon anahtarları, yerleşim modu; Blizzard'ın hiçbir menüsüne dokunulmaz.
- OpenMap haritayı dikişsiz gösterirken (`OpenMapAPI.IsStitched()`) Shift + sağ tık bir şey kurmaz: alttaki haritanın koordinatı imlecin altındaki yer değildir. Yanlış waypoint kurmaktansa hiç kurmamak (12 §1).
- DB şema 2 kaldırılan özelliklerin kayıtlı verisini siler (bkz. 02 §SavedVariables); 1.x'in bildirim süresi taşınır.
- Kural: yeni bir özellik önce "başka yaygın bir addon bunu zaten iyi yapıyor mu?" sorusundan geçer (00 §İlkeler 2, CLAUDE.md).
**Sonuçlar:**
- Paket 8,6 MB'tan ~4,8 MB'a, yüklenen Lua ~66 bin satırdan ~40 bin satıra iner; açılışta kurulan veri ve kayıt sayısı azalır.
- Bu özellikleri kullananlar Questie, OpenMap, Auctionator ve Dungeon Journal'a geçer; CHANGELOG 3.0.0 bunu söyler.
- Hizmetler'in hatırlatıcıları (yeni seviyede eğitmen, meslek rütbesi, dayanıklılık, çanta dolu) da gitti: en yakın NPC'yi gösteremeyen bir hatırlatıcı yarımdı. Dayanıklılık Bilgi çubuğunda görünür.
- Eski dokümanlardaki P-kodları ve ADR'ler tarih olarak durur; silinen feature dokümanları (05, 06, 21, 26, 27, 28) git geçmişindedir.

## ADR-061 · Eksik bufflar: takip yetenekleri ve savaşta atılan buff
**Tarih:** 2026-11-05 · **Durum:** Kabul (kullanıcı isteği, P30-6, P30-7) · ADR-023'ü genişletir

**Bağlam:** (1) Kullanıcı Find Herbs, Find Minerals, Find Treasure gibi takip yeteneklerinin de eksik buff gibi hatırlatılmasını, her birinin açılıp kapatılabilmesini istedi. Forever'ın takibi Mainline'daki gibi minimap'in takip menüsündedir (V11: `C_Minimap.GetTrackingInfo` Find Herbs'ü `type = "spell"`, `spellID` 2383 ile verir); takip bir aura değildir. (2) "Savaşta da göster" açıkken savaşta Lightning Shield atılınca ikon savaş bitene kadar kalıyordu: istemci savaşta oyuncunun auralarını gizliyor (secret), modül de gizli okumada son listeyi tutuyordu.
**Karar:**
- **Takip:** `Data/Buffs.lua`'ya `track = true` girişleri. Class'ı olmayan giriş her class içindir (meslek ve ırk takibi: varsayılan açık); class takipleri (hunter izleri, Sense Undead, Sense Demons, druidin Track Humanoids) varsayılan kapalı. "Açık mı" takip listesinden okunur (`Compat.GetTrackingSpells`), takibin aura olduğu istemcide aura da sayılır; liste de aura da yoksa bilinmiyor sayılır ve ikon çıkmaz. Takip listesinde olan yetenek bilinir sayılır. `MINIMAP_UPDATE_TRACKING` taramayı tetikler. Sayfada ayrı bir "Takip yetenekleri" kartı.
- **Savaş:** `Compat.ReadBuffs` okunabilen auraları ve okumanın tam olup olmadığını verir. Kısmi okumada `Logic.Settle` kendi/elle eklenen girişleri son listeden alır ve atılanları düşürür; gizli auradan yeni ikon çıkarmaz. Atışlar `UNIT_SPELLCAST_SUCCEEDED` (`player`) ile, sadece hatırlatıcı savaşta da gösterilirken dinlenir (kapalı özellik olay dinlemez); gizli spell ID kullanılmaz. Tam okuma atış listesini sıfırlar. Silah büyüsü bilgisi gizliyse bilinmiyor sayılır (son giriş kalır).
**Sonuçlar:**
- Savaşta atılan buffun ikonu hemen gider. Savaşta düşen bir buff (ör. yükleri biten Lightning Shield) auralar gizliyken fark edilmez; en geç savaş bitince görünür (önceki davranış).
- Grup buffu savaşta birine atılırsa sayı savaş bitene kadar değişmez (kime atıldığı bilinmez).
- Oyun içi doğrulama: V128 (takip listesi, birden çok takip, olay), V129 (savaşta auralar ve atış olayı).
- **Ek (2026-11-05, kullanıcı raporu: düzeltme oyunda çalışmadı):** istemcinin savaşta auraları nasıl sakladığı doğrulanmadı (V52, V129). İlk düzeltme sadece gizli değerleri bekliyordu; aura hiç verilmezse okuma tam sayılıyor, atış her taramada siliniyordu. Artık savaştaki her okuma kısmi sayılır (`Compute`), aura alanları `pcall` ile okunur (gizli tablo, okunamayan alan), atış olayının spell ID'si gizliyse son 1 sn'de basılan büyü kullanılır (`Compat.HookSpellPresses`: `UseAction`, `CastSpellByName`, `CastSpellByID` üzerinde `hooksecurefunc`; `Logic.TakePress`) ve ana elin silah büyüsü de atışla düşer. Bedeli: savaşta düşen bir buff (ör. yükleri biten Lightning Shield) ve grubun sayısı savaş bitince güncellenir. `/nestie debug buffs` ve debug modundaki iz, V129'un cevabını oyundan toplar.

## ADR-062 · Posta kutusunda Hepsini al kaldırılır
**Tarih:** 2026-11-05 · **Durum:** Kabul (kullanıcı isteği, P30-11) · ADR-060'ı genişletir

**Bağlam:** 1.x'ten beri (P14-7) Kolaylıklar, gelen kutusuna Nestie'nin `Take all` düğmesini koyuyordu: altın ve ekleri (ya da sadece altını) sırayla alır, kapıda ödemeli postayı açmaz, sohbete özet yazar; istenirse posta kutusu açılınca kendiliğinden başlar. Oyunun gelen kutusunda kendi `Open All` düğmesi var ve posta addonları (Postal vb.) bu işi daha kapsamlı yapıyor. Kullanıcı 3.0.0'dan sonra bunun da çıkmasını istedi.

**Karar:** ADR-060'ın ilkesiyle kaldırılır: `Modules/Conveniences/Mail.lua`, `Logic.MailStep`, `Logic.CodMails`, `Logic.MailSummary`, `Compat.GetInboxMails` / `GetInboxAttachment` / `TakeInboxMoney` / `TakeInboxItem`, Kolaylıklar sayfasının `Posta` bölümü ve 21 dil anahtarı. Kayıtlı `modules.Conveniences.mail` (ve karakterin kendi ayar kopyasındaki `mail`) şema 3 göçüyle silinir (`DB.migrations[3]`, `DB.charMigrations[3]`).

**Sonuçlar:**
- Posta kutusunda Nestie'nin hiçbir çerçevesi yok; Nestie artık posta olaylarını dinlemiyor.
- Kolaylıklar sayfası dört bölüm: Satıcıda, Yağma, Sosyal, Genel.
- V62'nin bulguları (posta API'si) kayıt olarak kalır.

## ADR-063 · Baganator'da yükseltme ikonu: Nestie, Baganator'ın yükseltme kaynağı
**Tarih:** 2026-11-05 · **Durum:** Kabul (kullanıcı raporu: "Baganator kullanınca envanterdeki upgrade ikonu kayboluyor") · ADR-028'i genişletir

**Bağlam:** Ekipman modülünün yeşil oku (P15) Blizzard'ın çanta düğmelerine konan Nestie çerçevesidir. Baganator çantayı kendi düğmeleriyle çizer, bu yüzden ok orada hiç görünmez. Baganator'ın herkese açık API'si (Forever'ı da destekliyor) bir addonun yükseltme kaynağı olmasına izin verir: `Baganator.API.RegisterUpgradePlugin(label, id, function(itemLink) -> true | false | nil)`; Baganator hiçbir kaynak seçili değilken yeni kaydolanı kendisi seçer, ikonu kendisi çizer.

**Karar:** Yumuşak entegrasyon `baganator` (`Modules/Gear/Baganator.lua`, 12 §3): Nestie `"nestie"` kaynağı olarak bir kez kaydolur ve cevabı `M:IsUpgrade(link)` verir. Baganator'ın çerçevelerine, ayarlarına ve seçili kaynağına dokunulmaz; geri alma API'si olmadığı için kapalı durumlarda (entegrasyon, güvenli mod, modül, çanta okları) cevap `false` olur ve Baganator'dan yeniden bakması istenir. Pawn'ın API'si taklit edilmez (ADR-028).

**Sonuçlar:**
- Baganator kurulu ve başka kaynak seçili değilse çantada yükseltme ikonu kendiliğinden görünür; ikon Baganator'ın ikonudur (Nestie'nin yeşil oku değil).
- Başka bir kaynak (ör. Pawn) seçiliyse Nestie'nin cevabı kullanılmaz; Ayarlar → Uyumluluk satırı bunu ve nasıl değiştirileceğini söyler.
- Bagnon ve ArkInventory'de hâlâ ok yok.

## ADR-064 · OpenMap'in dikişsiz haritasında Shift + sağ tık geri gelir
**Tarih:** 2026-11-05 · **Durum:** Kabul (kullanıcı isteği: "Shift + sağ tıkla yol tarifi kayboldu, sadece onu geri getir") · ADR-060'ı daraltır

**Bağlam:** 2.x'te OpenMap dikişsiz görünümdeyken Shift + sağ tık, noktayı OpenMap'in API'siyle imlecin altındaki bölgeden okuyordu (P24-9; `Services/StitchedMap`, `UI/Integrations/OpenMap.lua`). 3.0 (ADR-060) Nestie'nin dikişsiz haritasıyla birlikte bu yolu da kaldırdı; OpenMap kullanan oyuncu (3.0'ın önerisi) dikişsiz haritada Shift + sağ tıkladığında hiçbir şey olmuyordu.

**Karar:** Sadece bu yol geri gelir, `UI/Nav/MapClick.lua` içinde: OpenMap dikişsizken `OpenMapAPI.CursorPosition` → `MapAt` → `MapFromWorld` (major 1, sürüm ≥ 3, her çağrı korumalı). Yumuşak entegrasyon `openmap` (Ayarlar → Uyumluluk) olarak kapatılabilir. Nestie'nin kendi dikişsiz haritası, harita pin'leri ve `StitchedMap` servisi geri gelmez.

**Sonuçlar:** OpenMap'in dikişsiz görünümünde de yol tarifi çalışır; denizde ve entegrasyon kapalıyken tık bir şey kurmaz.


## ADR-065 · Deri yüzülebilir ceset işareti: oyunun etkileşim hedefinin nameplate'i, sadece o ceset için
**Tarih:** 2026-11-06 · **Durum:** Kabul (kullanıcı isteği: "Skinning biliyorsa yerdeki ceset skinnable ise parlasın, bir işaret çıksın; sade olsun, ayarlardan açılıp kapansın")

**Bağlam:** Bir cesedin nameplate'i yoktur; addon'lar dünyadaki bir noktayı ekrana yansıtamaz (WorldToScreen yok). Forever'da cesedi işaretleyen hazır addon yok. **Forever Loot Sparkles** (Lueur'dan uyarlama) ganimeti kalan cesetler, maden ve bitki için oyunun yumuşak etkileşim hedefini (`softinteract`) ve `SoftTargetNameplateInteract` ile ona verilen nameplate'i kullanıyor; Forever istemcisinde denenmiş (savaşta ayar kilitli, açık kalırsa cesetlerde %0 canlı nameplate). Deri yüzülebilirlik bir birim bayrağıdır; istemci onu tooltip'te `UNIT_SKINNABLE_LEATHER` (`Skinnable`) satırıyla ve imleçle (`Skin` / `UnableSkin`) gösterir. Gereken beceri sunucunun kuralıdır (CMaNGOS `Spell::CheckCast`).

**Karar:**
- İşaret Nestie'nin kendi çerçevesidir (`UI.NameplateBeacons`: ışık, post glifi, kıvılcımlar, `AnimationGroup` ile), oyunun etkileşim hedefinin nameplate'ine asılır; nameplate sadece okunur.
- `SoftTargetNameplateInteract = 1` sadece hedef işaretlenecek bir ceset olduğu sürece `CVarGuard` ile tutulur, hedef değişince ve savaş başlarken bırakılır; aynı ceset için oyuncu kapatırsa tekrar açılmaz. `SoftTargetInteract` işaret açıkken `3`'te tutulur, oyuncununki zaten açık değilse; menzil ve yay ayarlarına dokunulmaz. Her şey kapatınca, çıkışta ve güvenli modda geri döner (ADR-041).
- Karar sırası: tooltip satırı (her istemci dilinde) → yoksa imleç; beceri seviyeden (CMaNGOS kuralı), seviye bilinmiyorsa (boss) gri imleç. Sadece deri: bitki, taş ve mekanik cesetler bu işaretin değil.
- `CVarGuard` bir CVar'ı birden çok sahibin tutmasına izin verir: tek tuşla balık ile deri işareti `SoftTargetInteract`'ı birlikte tutabilir; ayar hepsi bırakınca döner.
- Varsayılan kapalı (ADR-044); sadece Skinning bilen karakterde ve savaş dışında çalışır.

**Sonuçlar:**
- Sadece oyunun seçtiği tek ceset (önündeki, yakındaki) işaret alır; etraftaki bütün cesetler değil. Oyunun nameplate'i (ad, boş can barı) cesedin üstünde görünür; Nestie onu değiştirmez.
- Forever Loot Sparkles veya Lueur ile aynı ayarlar değişir: kartta sarı bant; nameplate gidip gelebilir, hata olmaz.
- Doğrulanacak: V130 (yumuşak hedef ve nameplate), V131 (tooltip satırı), V132 (imleç).

**Ek (2026-11-06, P31-7, kullanıcı isteği: "aynı anda 3 ceset parlasın"):** Oyunda sadece önündeki ceset işaret alıyordu. `SoftTargetNameplateInteract` artık sadece hedef bir cesetken değil, işaret çalıştığı sürece savaş dışında sürekli tutulur; oyunun nameplate'ini açık bıraktığı her ceset işaret alır. Bedeli: önündeki NPC veya nesne de nameplate gösterebilir. Oyuncu ayarı kapatırsa kart kapatılıp açılana kadar yazılmaz. Birden çok cesedin gerçekten nameplate alıp almadığı V130'da doğrulanır.

## ADR-066 · Uçuş ustasında süreler: oyunun rotası, Nestie'nin ölçtüğü süreler, haritanın yanında Nestie penceresi
**Tarih:** 2026-11-06 · **Durum:** Kabul (kullanıcı isteği: "flight master'da tahmini kaç dakikada gidilir")

**Bağlam:** ADR-060'a göre önce "başka addon bunu iyi yapıyor mu?": Forever için **ForeverFlightPath** (uçuş haritasında süreler, uçuşta ETA, lonca içinde paylaşılan ölçümler) ve genel **InFlight** var. Kullanıcı Nestie'de istedi. Nestie'de zaten her doğrudan uçuşun süresi (istemcinin uçuş yolları, P17) ve oyunda ölçülen uçuşlar (P25-4) var. Blizzard'ın uçuş haritası (FlightMapFrame veya TaxiFrame) tooltip'ini elle kuruyor; ortak `GameTooltip`'e satır eklemek kurallara aykırı (ADR-012, 12 §1).

**Karar:**
- Harita açıkken yanında Nestie'nin kendi penceresi: ulaşılabilir her yer ve tahmini süresi, en kısa önce. Blizzard'ın haritasına ve tooltip'ine dokunulmaz.
- Rota oyunun kendisinden (`GetNumRoutes`, `TaxiGetNodeSlot`); süre: o uçuşun bütününün ölçülen süresi, yoksa bacakların toplamı (ölçülen ya da yol uzunluğundan), yoksa kuş uçuşu (kaba). Tahmin `~` ve 5 sn'ye yuvarlı.
- Varsayılan kapalı (ADR-044); ForeverFlightPath veya InFlight yüklüyse ayarda sarı bant.

**Sonuçlar:** Uçtukça süreler kesinleşir. Uçuş sırasında kalan süre (ETA) bu işin parçası değil; ForeverFlightPath onu yapıyor. Doğrulanacak: V133.

## ADR-067 · Yemi balık tuşu takar: ADR-010'un tek istisnası, bir secure eylem düğmesi
**Tarih:** 2026-11-10 · **Durum:** Kabul (kullanıcı isteği: "otomatik lure apply etme özelliği ekleyelim balık tutmaya", P33), ADR-010 istisnasını kullanıcı onayladı (2026-11-10) · ADR-010'a dar bir istisna, ADR-041'i genişletir

**Bağlam:** Oltaya yem takmak korumalı bir eylemdir: yem eşyası kullanılır, oyun hedef ister, eşya ana eldeki oltaya uygulanır (`/use item:… /use 16`). Addon kodu bunu yapamaz; sadece oyuncunun bir tuşa ya da düğmeye basışı yapabilir. Yem hatırlatıcısı (P21-1) bu yüzden sadece söylüyordu. ADR-041'in yolu (tuşa `SetOverrideBindingSpell`) bir büyü için yeter ama eşyayı **bir slota hedeflemek** için bağlama türü yok: `ITEM` bağlaması yemi kullanır, hedefi oyuncuya bırakır. Forever'daki iki balık addonu (One-Key Fishing ve FishingForever) yemi `SecureActionButtonTemplate` ile takıyor (`type = item`, `target-slot = 16` ya da `/use item:… /use 16` makrosu). ADR-010'un gerekçesi, Forever'da **secure snippet**'lerin derlenmemesi (`loadstring_untainted` yok) ve Nestie'nin korumalı eyleme ihtiyacı olmamasıydı; eylem düğmesinin öznitelikleri snippet değildir.
**Karar:**
- Nestie **tek** bir secure düğme kurar: `NestieLureButton` (`SecureActionButtonTemplate`, `type = item`, `target-slot = 16`), ilk gerektiğinde ve savaş dışında. Snippet, `SecureHandler*`, durum sürücüsü yok. `item` özniteliği sadece savaş dışında yazılır. Düğme görünmez (boyutsuz), sadece bağlamayla tıklanır.
- Düğmeye sadece tek tuşla balığın kendi tuşu (`NESTIE_FISHING`) bağlanır: oltada yem yokken ve çantada kullanılabilir yem varken `SetOverrideBindingClick` (ADR-041'in override'larıyla aynı kurallar: savaşta, güvenli modda, kapalıyken yok). Ayar `oneKey.lure`, varsayılan kapalı (ADR-044).
- Basış her zaman oyuncunundur; Nestie kendiliğinden yem takmaz, sadece tuşun o anki işini seçer. Takılamayan yem (`LURE_TRIES` basıştan sonra) atlanır, tuş balık tutmayı hiçbir zaman bırakmaz.
- `RegisterForClicks("AnyUp", "AnyDown")`: bağlama tıklaması basınca ve bırakınca gelir, şablon oyuncunun `ActionButtonUseKeyDown` ayarının kenarında çalışır; Nestie basışı aynı kenarda sayar.
**Sonuçlar:**
- ADR-010 başka her şey için geçerli: tıklayınca buff atan düğme vb. yok. 01 ("Secure snippet"), 12 §1 ve `wow-forever-api` skill'i istisnayı söyler.
- İstemci düğmeyi kuramazsa tuş sadece atar, kartta not. Doğrulanacak: V134 (düğme, hedef slot, kenar, `UNIT_INVENTORY_CHANGED`).
- Başka bir addon (One-Key Fishing, Angleur) aynı tuşa override koyarsa en son koyan kazanır (ADR-041).


## ADR-068 · Beceri rehberinde sekmeler ve yükseltmeler: yükseltmenin kaynağını oyuncu seçer (Nestie, Pawn, ForeverGear)
**Tarih:** 2026-11-11 · **Durum:** Kabul (kullanıcı isteği: "yeşil-sarı-kırmızı diye 3 filtre … upgrades'i ok işaretiyle gösterelim, Pawn, ForeverGear yüklüyse oradaki upgrade'leri göstersin … ayarlardan kullanılan upgrade addonu seçilebilsin", P35) · ADR-028 ve ADR-043'ü genişletir

**Bağlam:** Beceri rehberi (ADR-043) bildiğin tariflerden en ucuz puan verenleri renkleriyle listeliyor. Oyuncu tek bir renge bakmak ve mesleğin yaptığı eşyalardan hangisinin kendisi için yükseltme olduğunu görmek istedi. Yükseltme sözü üç yerden gelebilir: Nestie'nin Ekipman modülü (ADR-028), Pawn ve ForeverGear (Forever'a özel, CurseForge'da en çok indirilen yükseltme addonu). Kural 4: Meslekler modülü Ekipman modülünü doğrudan çağıramaz. ADR-060: başka bir addonun iyi yaptığı işi Nestie yeniden yapmaz; burada iş "yükseltme hesabı" değil, o hesabın meslek listesine bağlanması.
**Karar:**
- Rehberin üstünde sekmeler (`UI.Segmented`, renk noktası ya da glifle başlayan seçenekler): Tümü, turuncu, sarı, yeşil, Yükseltmeler. Oyunda "kırmızı" tarif rengi yok; kullanıcının kastettiği turuncu (her yapımda puan). Sekme saklanır.
- Yeni hizmet `Services/Upgrades`: yükseltme kaynaklarının kaydı (`Register`, `Resolve`, `Check`/`Ask`, `NESTIE_UPGRADES_CHANGED`). Ekipman modülü `nestie` kaynağını kaydeder; Pawn ve ForeverGear yumuşak entegrasyon (12 §3), Uyumluluk'tan kapatılabilir. `Otomatik`: ForeverGear → Pawn → Nestie (oyuncunun kurduğu yükseltme addonu önce); oyuncu birini seçebilir, seçtiği yoksa otomatik sıraya düşülür.
- Sadece herkese açık API'ler, kendi kaynaklarından okunarak: Pawn'ın `PawnShouldItemLinkHaveUpgradeArrow(link, true)` (bütçeli; `nil` "henüz değil"), `PawnIsInitialized` olmadan çağrılmaz; ForeverGear'ın `ForeverGearAPI` (apiVersion 2: `IsReady`, `IsUpgrade`, `RegisterCallback`). **Pawn'a çanta addonu olarak kaydolunmaz:** `PawnRegisterThirdPartyBag` Pawn'ın Blizzard çantalarındaki oklarını kapatır (Pawn.lua'daki yorum).
- Sorulan eşyalar: bildiğin ve şu anki becerinle eğitmenin öğrettiği tariflerin giyilen eşyaları. Cevaplar pencere açıkken eşya başına bir kez; ekipman, seviye ya da kaynak değişince yeniden; `nil` cevaplar 1 sn arayla en çok 5 kez.
**Sonuçlar:**
- Yükseltme olan eşyanın satırı her sekmede yeşil okla işaretli; Yükseltmeler sekmesi bilinenleri ve öğrenilebilenleri, maliyetiyle listeler.
- Hiç kaynak yokken (Ekipman modülü kapalı, Pawn ve ForeverGear yok) sekme bunu söyler.
- Nestie'nin kendi çanta okları ve tooltip satırları (ADR-028) değişmez; ForeverGear ya da Pawn kuruluyken onların okları da görünür (12 §4).
- Doğrulanacak: V136 (Pawn ve ForeverGear'ın oyunda cevapları, ForeverGear'ın geri çağrısı).

## ADR-069 · Balıkçılık oturumu silah alınca biter, varsayılan açık
**Tarih:** 2026-11-11 · **Durum:** Kabul (kullanıcı isteği: "fishing session'ı oyuncu eline silah alınca otomatik durdursun; otomatik durduktan sonra 1 dakika beklesin, sonra o ekranı da kapatsın", P36) · ADR-044'e bir istisna

**Bağlam:** Oyuncu balık tutmayı bırakınca oturumu çoğu zaman durdurmayı unutuyor; süre ve saatlik hız şişiyor. Balığı bırakmanın açık bir işareti var: olta elden çıkar, silah takılır. ADR-044 kendiliğinden bir şey yapan yeni özelliklerin kapalı gelmesini ister.
**Karar:**
- Balıkçılık oturumu varken ana ele olta olmayan bir silah gelirse oturum durur (`PLAYER_EQUIPMENT_CHANGED`, yuva 16; boş el bitirmez, diğer oturum türleri silahla bitmez). Dinleyici sadece balıkçılık oturumu varken kayıtlı.
- Pencere sonucu bir dakika gösterir, sonra kapanır; × hemen kapatır.
- Ayar `sessions.autoStop` **varsayılan açık**: davranışı kullanıcı açıkça istedi ve oyuncunun zaten başlattığı bir oturumu bitirir; para harcamaz, oyunun bir ayarını değiştirmez, ekrana yeni bir şey getirmez. Kartta kapatılabilir.
**Sonuçlar:**
- Silahla biten oturum geçmişe her zamanki kurallarla yazılır. Bekleyen dakika `/reload` sonrası yoktur.
- Bir silah takas addonu (savaşta silaha geçen) balık tutarken saldırıya uğrayınca oturumu bitirir; istenen bu.

## ADR-070 · Balık tuşu oyuncunun tuş atamalarını değiştirmez, sadece olta eldeyken balık tutar
**Tarih:** 2026-11-11 · **Durum:** Kabul (kullanıcı raporu: "atadığım keybind bir skille atalıysa o skillin bindini siliyor; silmese nasıl olur? çok kritik", P38) · ADR-041'in "Tuş oyuncunun" maddesinin yerine geçer

**Bağlam:** ADR-041'de `Tuş ata`, seçilen tuşu `SetBinding` + `SaveBindings` ile Nestie'nin `NESTIE_FISHING` bağlamasına atıyordu. WoW'da bir tuşun tek bir bağlaması olur: tuşta bir aksiyon çubuğu yeteneği varsa o atama silinip kaydediliyordu; Nestie eski işi sadece sohbete yazıyordu. Üstelik override savaş dışında hep açık olduğundan tuş, olta olmasa da yetenek yerine olta atıyordu. Olta ana elde değilken balık tutulamaz; olta takmak balığa başlamanın açık işaretidir.
**Karar:**
- Nestie'nin balık tuşu Nestie'nin ayarında durur (`modules.Professions.oneKey.key`). Nestie **hiçbir tuş atamasını yazmaz ya da silmez**; `Compat.BindKey` kaldırıldı. Oyunun Key Bindings'inde `NESTIE_FISHING`'e bağlanan tuşlar da balık tutar (oyuncunun kendi seçimi).
- Override'lar (`SetOverrideBinding*`, geçici, kaydedilmez) sadece ana elde olta varken, savaş dışında konur. Olta yokken tuş, oyuncunun ona atadığı işi yapar; olta takılınca balık tutar, silah takılınca yeteneğe döner.
- Eski sürümün `NESTIE_FISHING`'e bağladığı tuş bir kez Nestie'nin ayarına alınır ve sohbette yeteneğin yeniden atanabileceği söylenir; Nestie silinen atamayı bilmediği için geri koyamaz.
**Sonuçlar:**
- Bir tuş hem yetenek hem balık tuşu olabilir. Olta eldeyken o yetenek o tuştan kullanılamaz (savaşta override kalkar, yetenek çalışır).
- Olta takmadan balık tutmaya çalışan oyuncu için tuş balık atmaz (zaten atamazdı); `NESTIE_FISHING`'e bağlı tuş basınca "Ana eline bir olta tak" der.
- Doğrulanacak: V138.

## ADR-071 · CraftBuddy: Nestie'den doğan yeni bir meslek addonu

**Tarih:** 2026-11-12 · **Durum:** Kabul

**Bağlam:** Kullanıcı addonu meslek odaklı bir addona dönüştürmek istedi; ad da değişiyor. Nestie 4.0 olarak çıkmak, Nestie'yi görevler veya tehdit sayacı için kuranların özelliklerini bir güncellemeyle siler, veriyi korumak için klasörün `Nestie` kalmasını gerektirirdi (docs/26 §7.1).

**Karar:** Yeni addon: **CraftBuddy** (`beratmirzaloglu/wow-forever-craft-buddy`), Nestie 3.7.1'in kodundan tek bir içe aktarma commit'iyle başlar. Klasör, global, SavedVariables (`CraftBuddyDB`, `CraftBuddyCharDB`), komutlar (`/craftbuddy`, boşsa `/cbuddy`) yeni. Görevler, tehdit, savaş yazısı, arayüz çubukları, ekipman danışmanı ve buff hatırlatıcısı çıkarıldı; takip hatırlatıcısı Meslekler'e taşındı (`Tracking.lua`). Nestie kendi reposunda bakım modunda kalır. Bu dosyadaki ADR-001 … ADR-070 Nestie döneminin kararlarıdır; çıkarılan modüllerle ilgili olanlar artık geçerli değildir.

**Sonuç:** Yeni CurseForge projesi (proje kimliği TOC'a sonra eklenir). İlk sürüm oyunda elle denenecek bir test paketi.

## ADR-072 · Hepsi kapalıyken addon yüklü değilmiş gibi

**Tarih:** 2026-11-12 · **Durum:** Kabul

**Karar:** Her özelliğin bir anahtarı var. Kapalı özellik olay kaydetmez, ticker veya `OnUpdate` çalıştırmaz, frame oluşturmaz; geri alınamayan kancalar (`hooksecurefunc`, `TooltipDataProcessor`) sadece özellik ilk açıldığında kurulur ve kapalıyken ilk satırda döner; CVar'lar `CVarGuard` ile geri verilir; büyük veri ilk ihtiyaçta yüklenir; minimap butonu kapatılabilir. Ayrıntı: docs/26 §3.

## ADR-073 · Meslek alanında başka addonlarla daha iyi deneyimle yarışılır

**Tarih:** 2026-11-12 · **Durum:** Kabul

**Bağlam:** ADR-060 "başka bir addon iyi yapıyorsa yapma" der. Forever'da meslek alanı kalabalık (ForeverArtisan, TradeCraft, CraftProfit Forever, Forever Fishing, Lueur…, docs/26 §2, §10).

**Karar:** Meslek alanında (rehber, maliyet ve kâr, kuyruk, disenchant, enchant, toplama, balık, ışıltılar) sade ve iyi bir deneyimle yarışılır; başka alanlarda ADR-060 geçerli. Aynı oyun ayarlarını kullanan bir addon yüklüyse (Lueur, Forever Fishing) CraftBuddy yarışmaz: kartta bant ve tek tıkla kendi özelliğini kapatma.

## ADR-074 · Test paketi 2: rehber hesaplanır, güvenli düğmeler UIParent'te, sayfalar anahtarsız

- **Durum:** Kabul (2026-11-12, test paketi 0.2.0-test.2)
- **Bağlam:** Kullanıcı ilk oyun içi paketin bütün özellikleri yeni tasarımda içermesini istedi. Elle yazılmış rehber omurgaları (§11.1 C) 14 meslek için oyunda doğrulanmadan yazılamaz; Forever'ın kendine özgü tarifleri (yeni spell ID'leri) var.
- **Karar:**
  1. Rehber sekmesi şimdilik **tamamen hesaplanır** (`Logic.FullPath`: `Data/Recipes` üzerinde rütbe rütbe `RoutePlan`, her sınırda eğitmen adımı). Fiyatı olmayan malzeme satıcı fiyatının 4 katıyla tahmin edilir ve sayfada söylenir. Elle yazılmış omurgalar (C2-3) oyundaki geri bildirimden sonra hesaplanan yolun üstüne eklenir.
  2. Güvenli makro düğmeleri (enchant, disenchant) **UIParent'e** bağlanır, sahibinin üstünde durur ve onunla görünür/gizlenir; savaşta gelen değişiklik savaş bitince yapılır. Güvenli çocuğu olan bir çerçeve korumalı olur ve savaşta gizlenemezdi.
  3. CraftBuddy penceresinin içindeki sayfalar (rehber, alışveriş, kâr, kuyruk, analiz, karakterler) **anahtarsızdır**: sadece görünürken dinler. Arka planda çalışan her şey (panel, tooltip, hatırlatıcılar, ışıltılar, uyarılar, nokta hafızası) Ayarlar → Özellikler'de bir anahtardır, varsayılan kapalı.
  4. Karakter verisi (`Services/Characters`) sadece onu kullanan bir özellik açıkken dinler (`Use`/`Release`).
  5. Işıltılar nesnenin türünü oyunun imlecinden okur (maden, bitki, görev, yağma; "unable" = beceri yetmiyor); Lueur, Sparkles ya da Forever Loot Sparkles yüklüyse başlamaz.
- **Sonuç:** Paket her şeyi içerir; oyunda doğrulanmamış çağrılar (V139–V142, ışıltılar, sesli uyarı) çalışmazsa sessizce bir şey yapmaz. Minimapte nokta ve rota çizgisi sonraki pakete kaldı.

## ADR-075 · Üçüncü tur: önerilen tarifler liste, toplama rehberi el ile, minimap rotası nokta hafızasından

- **Durum:** Kabul (2026-11-12, 0.2.0-test.4)
- **Karar:**
  1. Zanaat rehberinin elle tutulan omurgası (`Data/Guides/Crafting`) **sabit aralık değil, önerilen tarif listesidir**: Forever birçok tarifin eşiklerini değiştirmiş (ör. Bolt of Silk Cloth 110–120); rota her puanda listedeki tariflerden puan verenleri tercih eder, yoksa hesaplanan en ucuzla devam eder. Önerilenden %40+ ucuz bir tarif varsa "Şu an daha ucuz" notu çıkar. Her ID `Data/Recipes`'e karşı testle denetlenir.
  2. Toplama rehberi (Madencilik, Bitki, Deri) elle tutulur: beceri aralığı, toplanacaklar, tarafa göre bölgeler; bölge düğmesi bölgenin ortasına yol işareti koyar.
  3. Kilit açma (Lockpicking, skill line 633) meslek listesine girdi; sayfası sınırı (5 × seviye) ve açılabilecek kutuları gösterir. Kamp, Aşçılık sayfasında bir sekme.
  4. Minimap rotası sadece oyuncunun hatırlanan noktalarından kurulur (statik nokta verisi yok); açılınca nokta hafızası da çalışır.
  5. Ctrl ile hızlı yeniden atış kullanıcı kararıyla yapılmadı.

## ADR-076 · Minimap addon butonlarını toplama (kuralın bilinçli istisnası)

- **Durum:** Kabul (2026-11-12, kullanıcı kararı: "2")
- **Bağlam:** Kullanıcı minimapteki addon butonlarının tek, sürüklenebilir bir butonda toplanmasını istedi. Bu, altın kural 10b ile ("başkalarının frame'ine dokunulmaz") ve ADR-060 ile (MinimapButtonButton, MBB bunu yapıyor) çakışıyor; kullanıcıya iki yol sunuldu, CraftBuddy'de olmasını seçti.
- **Karar:** `UI/Integrations/ButtonBin.lua`, varsayılan kapalı (Ayarlar → Genel, Özellikler → Araçlar). Sadece **LibDBIcon** butonları toplanır. Başka addonların butonları **taşınmaz, yeniden ebeveynlenmez, değiştirilmez**: sadece kutu açıkken gizlenir (kütüphane yeniden gösterirse `OnShow` kancasıyla yine gizlenir), kutu kapanınca kendi ayarları gizlemiyorsa geri gösterilir; kaydedilmiş ayarlarına yazılmaz. Kutunun ızgarasındaki her hücre o addonun LibDataBroker nesnesini çağırır (OnClick, OnTooltipShow / OnEnter). CraftBuddy'nin kendi butonu da kutuya girer.
- **Sonuç:** Kural 10b'nin tek istisnası budur ve kapalıyken hiçbir şeye dokunulmaz. LibDBIcon kullanmayan butonlar yerinde kalır.
- **Ek (2026-11-13, kullanıcı isteği: "buffglow, gearquest neden gruplanmadı"):** LibDBIcon kullanmayan, kendi minimap butonunu çizen addonlar da toplanır: minimapin (veya `MinimapBackdrop`'un) çocuğu olan, adı olan, minimap butonu boyunda (14–44 px), tıklanınca bir şey yapan bir `Button`; Blizzard'ın parçaları ve harita pinleri hariç (`ButtonBin.IsLoose`). Aynı kural: sadece gizlenir; ızgarada tıklaması kendi tıklamasıdır (`Button:Click`), ipucu kendi `OnEnter`'ıdır. Addonu onu bu arada kendi ayarıyla gizlerse (`hooksecurefunc(button, "Hide")`), kutu kapanınca gizli kalır. Kullanıcı hangi butonların grupta kalacağını seçer (ızgarada `Seç`, butona sağ tık veya Ayarlar → `Gruptaki butonlar`); dışarıda bırakılanlar minimapte yerinde durur (`settings.buttonBin.out`).
- **Ek (2026-11-19, kullanıcı raporu: "bir addonun minimap ikonunu kendi ayarlarından gizleyince grupta kalıyor, reload atınca gidiyor"):** Izgara, addonun kendi gizlediği düğmeleri atlar: LibDBIcon'da `db.hide` ya da `LibDBIcon:Hide(ad)` (kütüphanenin `Hide`/`Show`/`Refresh`'i `hooksecurefunc` ile izlenir), kendi düğmesini çizenlerde düğmenin `Hide`/`SetShown(false)`'u; dışarıda tutulan düğmede `IsShown()` false. Açık ızgara bir frame sonra yeniden çizilir. Addon düğmeyi tekrar gösterince ızgaraya döner (ve kutuda gizli kalır).

## ADR-077 · En iyi görev ödülü geri geldi (yükseltme kaynağıyla)

- **Durum:** Kabul (2026-11-12, kullanıcı isteği, 0.2.0-alpha.2)
- **Karar:** Nestie'nin ödül altını (ADR-027) Kolaylıklar'a döndü ve genişledi: görev ödülleri arasında **en büyük yükseltme parlar**, yükseltme yoksa **en pahalıya satılana altın simgesi** gelir. Varsayılan kapalı. Neyin yükseltme olduğunu oyuncunun seçtiği kaynak söyler (Otomatik, Pawn, ForeverGear; `Services/Upgrades`). Büyüklük: Pawn'ın `PawnGetItemData` + `PawnIsItemAnUpgrade` yüzdesi; ForeverGear'ın açık API'si (v2) sadece evet/hayır verir, birden çok yükseltme varsa hepsi parlar. Görevler modülü geri gelmez (ADR-060); sadece bu işaret.
- **Kanca:** `hooksecurefunc("QuestInfo_Display")`, ilk açılışta bir kez; Blizzard düğmeleri sadece okunur ve üstlerine kendi çerçevemiz konur.

## ADR-078 · Hatırlatıcılar ve bildirim (toast) sistemi kaldırıldı

- **Durum:** Kabul (2026-11-13, kullanıcı kararı: "genel olarak notification mantığını kaldırabiliriz, gereksiz kod da kalmasın")
- **Karar:** Hatırlatıcılar sayfası (`UI/Shell/RemindersPage`), hub sistemi (`UI/Shell/Hubs`, tek kullanıcısı oydu), kayıt servisi (`Services/Reminders`), toast bileşeni (`UI/Widgets/Toast`), ayar satırlarındaki `link` tipi ve toast ile çalışan bekleme süresi ve rütbe sınırı hatırlatıcıları (`Modules/Professions/Reminders`) testleriyle silindi.
- **Kalanlar:** Yem hatırlatıcısı Balıkçılık sayfasında kendi anahtarıyla kalır; mesajı oyunun kendi uyarı satırına (`UIErrorsFrame:AddMessage`, ekranın üstü) yazılır (`Compat.ScreenMessage`). En iyi yiyecek Kolaylıklar'da kalır; artık satıcı penceresinde en iyi yiyecek ve içecek düğmesi parlar (kendi çerçevemiz düğmenin üstünde, sayfa değişimleri `hooksecurefunc("MerchantFrame_Update")`). Bekleme süreleri Karakterler sayfasında, rütbe sınırı meslek sayfasının bandında görünmeye devam eder.
- **Veri:** DB şema 4: `settings.toast`, `settings.toastPlace`, `modules.Professions.cooldowns` ve `rankCap` silinir.

## ADR-079 · Takip hatırlatıcısına tıklayınca büyü (güvenli büyü düğmesi)

- **Durum:** Kabul (2026-11-13, kullanıcı isteği: "Find Mining reminder'ına tıklayarak basmak istiyorum, BuffGlow bunu yapıyor").
- **Bağlam:** Addon kodu büyü yapamaz (`CastSpellByName` korumalı); tıkla büyünün tek yolu oyunun güvenli eylem düğmesidir (eylem çubukları, BuffGlow gibi hatırlatıcılar). CraftBuddy'de zaten var olan istisnalar: balık tuşunun yem düğmesi (ADR-067), Enchant düğmesi ve deneysel test pencerenin makro düğmeleri (pencere 1.0.0'da kaldırıldı).
- **Karar:** `Compat.CreateSpellButton` (`SecureActionButtonTemplate`, `type = spell`, snippet yok, öznitelikler sadece savaş dışında). Sadece takip hatırlatıcısının ikonlarında, hatırlatıcı açıkken. Savaşta hiçbir şeyi değişmesin diye hatırlatıcı `PLAYER_REGEN_DISABLED` anında gizlenir ve savaş bitene kadar çizilmez.
- **Sonuç:** Bir tık Find Minerals / Find Herbs'ü açar. Hatırlatıcı kapalıyken düğme yapılmaz (ADR-072).

## ADR-080 · Tarif satıcılarını hatırlama ayar değil

- **Durum:** Kabul (2026-11-13, kullanıcı kararı: "option olarak sunmayalım, otomatik açık olsun, değişemesin").
- **Bağlam:** Eksik tarifler, Forever'ın kendi satıcılarını (Merchant's Favor) ancak oyuncu onları açınca öğrenebiliyor (`RecipeVendors.lua`). Anahtar varsayılan kapalıydı (ADR-044); oyuncu bulamadı, liste eksik kaldı.
- **Karar:** Anahtar kaldırıldı. Meslekler modülü açıkken her zaman çalışır; modül kapalıyken ve güvenli modda `MERCHANT_SHOW` dinlenmez. Sadece oyuncunun açtığı satıcı penceresini okur, oyuna bir şey yazmaz, hesaba (`CraftBuddyDB.global.recipeVendors`) yazar.
- **Sonuç:** ADR-072'nin ("her şey kapalıyken yüklü değil") bilinçli istisnası: Meslekler modülü açık ama bütün meslek özellikleri kapalıyken de satıcı penceresi açılınca bir olay dinlenir. Modülü kapatınca hiçbir şey kalmaz.


## ADR-081 · İki tema: Modern ve Klasik (oyunun kendi görünümü)

- **Durum:** Kabul (2026-11-15, kullanıcı isteği: "oyunun UI/UX designı, renkleri, pattern'i, texture'ıyla tıpa tıp aynı olsun"; ilk kurulumda dil gibi tema da seçilsin).
- **Bağlam:** CraftBuddy'nin kendi koyu, yuvarlak köşeli görünümü (bugünkü tema) oyunun pencerelerinden ayrı duruyor; oyunun görünümüne sadık kalmak isteyen oyuncu için ikinci bir tema isteniyor. Forever'ın arayüzü Mainline şablonlarıyla kurulur (`Gethe/wow-ui-source`, `forever` dalı) ama atlas tablosunda aynı adların klasik çizimli `-c60` sürümleri var (metal çerçeve, açılır menü, kapatma düğmesi …; wowf 1.60.1.70753). Oyunun kendi pencereleri (Meslekler, Ayarlar) bu şablonları kullanıyor.
- **Karar:**
  - `settings.theme`: `"modern"` (varsayılan, bugünkü görünüm) | `"classic"`. İlk kurulum penceresi dil seçiminden sonra ikinci adımda sorar (dil → tema → ilgi alanları); Ayarlar → Genel'de satır, `/craftbuddy theme modern|classic`.
  - **Çizim oyunun kendi parçalarıyla:** klasik temada hiçbir resim CraftBuddy'nin değil. `UI/Widgets/Skin.lua` her yüzeyi oyunun aynı işi gören şablonunun dokusu ve ölçüsüyle çizer: ana pencere `DefaultPanelTemplate` (`ButtonFrameTemplateNoPortrait` nine-slice, `UI-Background-Rock`, başlık şeridi, altın başlık, `RedButton-Exit`), diyaloglar `DialogBorderDarkTemplate`, küçük yüzer paneller `TooltipDefaultLayout`, açılır menüler `common-dropdown-bg`, kartlar ve kenar çubuğu `InsetFrameTemplate` (`UI-Background-Marble`), düğmeler `UIPanelButtonTemplate` (`UI-Panel-Button-*`; 32 px'ten yüksek olanlar `128-RedButton`), anahtarlar `UICheckButtonTemplate`, seçimler (Segmented) basılı/basılmamış kırmızı düğme, açılır kutu `WowStyle1DropdownTemplate`, kaydırıcı `UISliderTemplate`, arama kutusu `InputBoxTemplate`, kenar çubuğu listesi oyunun Ayarlar kategori listesi (`Options_List_Active` / `Options_List_Hover`). Nine-slice için `NineSliceUtil.ApplyLayout` ve oyunun düzen tabloları kullanılır, böylece Forever'ın Camelot ofset düzeltmeleri de gelir.
  - **Renkler oyunun:** Forever'ın `GlobalColor` tablosundan (`NORMAL_FONT_COLOR` #FFD200 altın, `HIGHLIGHT_FONT_COLOR` beyaz, `VERY_LIGHT_GRAY_COLOR`, `LIGHTGRAY_FONT_COLOR`, `GREEN/ORANGE/RED_FONT_COLOR`). Başlıklar ve etiketler altın, üzerine gelince ve seçilince beyaz (GameFontNormal → GameFontHighlight); bu kural `Theme.textToken` ile tek yerde.
  - **Font oyunun:** İngilizcede `FRIZQT__.TTF` (oyunun boyutları: 12, 16, 10 …, 1 px siyah gölge). FRIZQT `ğ Ğ ş Ş İ` çizemediği için (V27, ADR-014) Türkçede oyunun diğer arayüz fontu `ARIALN` bir boy büyük. Sayılar her iki dilde ARIALN (NumberFont).
  - **Anında geçiş:** dil değişimi gibi `/reload` istemez. `Theme.Set` paleti ve font nesnelerini değiştirir, `CRAFTBUDDY_THEME_CHANGED` gönderir (token'la boyanan her bölge yeniden boyanır, deri alan yüzeyler ve `FollowTheme` widget'ları görünümünü değiştirir), sonra dil aynı kalarak `CRAFTBUDDY_LANGUAGE_CHANGED` gönderir: yazısını ölçen her yerleşim yeni fontla yeniden kurulur.
  - **Tembel:** klasik parçalar ilk gösterildiklerinde yapılır; modern temadaki oyuncu hiçbirini oluşturmaz. Nine-slice yardımcısı veya bir atlas yoksa (başka istemci, offline testler) yüzey modern şeklinde klasik renklerle kalır.
- **Sonuç:** Token sistemi (altın kural 5) korunur: widget'lar rol token'ı verir, tema onu çözer. Yeni bir widget klasik görünüm isterse `Skin`'e oyunun ilgili şablonunu ekler (resim çizmez). Oyun içi doğrulama: V144, 09 §0 9z38. Blizzard çerçevelerine dokunulmaz (altın kural 10): dokular yalnız CraftBuddy'nin kendi frame'lerinde kullanılır.

## ADR-082 · Katmanlar modülü (varsayılan açık)

> **Kaldırıldı (ADR-092, 2026-11-20).**

- **Durum:** Kabul (2026-11-15, kullanıcı isteği: "solda layer diye ayrı bir kategori", arkadaşların katmanı tooltip'te, hızlı menüden "Katman değiştir").
- **Bağlam:**
  - Forever'da katman API'si yok; katman NPC GUID'indeki `zoneUID`'den okunur (V145).
  - Forever için çok sayıda katman addon'u var. ADR-060 "başka addon iyi yapıyorsa yapma" der.
  - ADR-044 ve ADR-072 her özelliğin kapalı başlamasını ister.
- **Karar:**
  - Yeni modül `Modules/Layers` (SOSYAL grubu) ve paylaşılan durum için `Services/Layers` (bilgi çubuğu da okur). Spesifikasyon: docs/27.
  - ADR-060'ın bilinçli istisnası. CraftBuddy'nin yolu dar tutulur: sadece arkadaşlar ve lonca, CraftBuddy'ler arası gizli addon mesajı. Yabancılara davet isteği, kanal ilanı, sohbet mesajı yok.
  - ADR-044'ün bilinçli istisnası: paylaşım, tooltip, bildirim ve katman değiştirme varsayılan açık (kullanıcı kararı). İlk kurulumda Özellikler sayfası "3 özellik açık" der.
  - ADR-072 korunur: bütün anahtarlar kapatılınca (ve bilgi çubuğunda Katman öğesi yokken) hiçbir olay, ön ek, ticker veya kanca kalmaz. Bilgi çubuğu öğesi varsayılan kapalıdır.
  - Hızlı menü, alt menüsü olan öğeler için `QuickMenu:AddEntry` kazanır (anahtarlardan sonra, yerleşim modundan önce).
  - Katman değiştirme sadece oyunun grup davetini kullanır: arkadaş davet eder, CraftBuddy sadece istenen arkadaşın davetini kabul eder, yeni katman görülünce gruptan ayrılır.
- **Sonuç:**
  - Oyunda doğrulanacaklar V145–V150.
  - Testler: `tests/layers_spec.lua`. `features_spec`, `featuresview_spec` ve `welcome_spec` varsayılan açık üç özelliği hesaba katar.

## ADR-083 · Yol tarifinde bölgeler arası yürüme geçitlerden

- **Durum:** Kabul (2026-11-15, kullanıcı raporu: Stormwind'den Shadowfang Keep'e rota Menethil Harbor'dan Silverpine'a yürütüyordu; Auberdine ve Southshore gemileri daha hızlı. "Bir tek bu yolu değil, buna benzer bütün sorunları düzelt.").
- **Bağlam:** ADR-033 yürümeyi düz çizgi × 1,3 saydı, arazi engellerini "sonra"ya bıraktı. Düz çizgi denizlerin ve dağ sıralarının üstünden geçince yürüme çok ucuz kalıyor, gemiler ve uçuşlar kaybediyor; Teldrassil'e yürünüyor. İstemcide yol ağı ya da navmesh verisi yok.
- **Karar:**
  - Bölgeler arasında elle tutulan geçitler (`tools/build-data/travel_manual.lua` `walk.gates`: yol, geçit, köprü, tünel; klasik haritaların koordinatıyla). Bölge içinde düz çizgi, bölgeler arasında geçitlerin en kısa yolu. Ada (Teldrassil) yürümeyle bağlanmaz. Şehirler bölgelerinin parçası.
  - Geçidi bilinmeyen bölge (Forever'ın yeni Riverglades, Mount Hyjal) en yakın bilinen bölgenin parçası sayılır; düz çizgi köprüsü olmasın.
  - Geçitli yol düz çizgiden %25'ten uzunsa yürüme bacağı geçit geçit bölünür ve ok geçidi gösterir; kısa dolanmada ok düz kalır (geçit koordinatı yaklaşıktır, kısa yolda yanlış yönlendirmesin).
  - Saf mantık `Services/Routing.Pure.Walker`'da; veri yokken (eski veri, testler) yürüme eskisi gibi düz.
- **Sonuç:** Veri 14 KB → 20 KB (bütçe 40 KB). Rota denetimi geçitli yürümeyle çalışır. Geçit konumları oyunda doğrulanacak (V151); yanlış bir geçit rotayı yanlış yöne çekebilir, düzeltmesi tek satır.

## ADR-084 · Oyun çubukları Kolaylıklar'da: gizle, fare üstünde göster, savaşta gizle

- **Durum:** Kabul (2026-11-15, kullanıcı isteği: "Kolaylıklar menüsünde duruş çubuğu, çanta çubuğu, mikro menü, pet çubuğu gibi şeyleri gizleyebilelim ya da fare üstündeyken gösterebilelim"). ADR-071'de çıkarılan Arayüz modülünün (ADR-025) yerine.
- **Bağlam:** ADR-071 arayüz çubuklarını kapsam dışı bırakmıştı. Kullanıcı geri istedi ve eski kodda bir hata bildirdi: "fare üstünde" modunda çubuk bazen imleç yokken de görünüyordu.
- **Hatanın nedeni:** Eski kod alpha'yı sadece kendi olaylarında (ayar, savaş, Edit Mode, fare) yazıyordu. İstemci bu frame'lerin alpha'sını kendisi de yazıyor: yükleme ekranından sonra Edit Mode düzeni, Edit Mode'dan çıkış (Nestie'nin callback'inden **sonra**), opaklık ayarı, araç çubuğu. Bunu duymayan kod çubuğu imleç gelip gidene kadar açık bırakıyordu.
- **Karar:**
  - Ayrı modül değil, Kolaylıklar'da tek kart (`bars`, Oyun bölümü, varsayılan kapalı, ADR-044/072). Parçalar: duruş (`StanceBar`), pet (`PetActionBar`), çanta, mikro menü, XP/itibar, görev takipçisi, minimap yakınlaştırma, saat, takvim. Modlar ADR-025'teki gibi: Görünür, Fare üstünde, Savaşta gizli, Gizli. Sadece `SetAlpha` ve `EnableMouse`; `Hide`/`SetParent` yok.
  - **Düzeltme:** CraftBuddy'nin tuttuğu her frame'in `SetAlpha`'sı `hooksecurefunc` ile izlenir. İstemcinin değeri frame'in kendi alpha'sı olur (görünürken o kullanılır, kapatınca o geri verilir); CraftBuddy frame'i gizli tutuyorsa alpha hemen 0'a döner. Ayrıca etkinken `PLAYER_ENTERING_WORLD`'de ve Edit Mode'dan çıkıştan bir frame sonra bir kez daha uygulanır (animasyonla değişen alpha için).
  - Kanca bir kez kurulur, kart kapalıyken hiçbir şey yapmaz (ADR-072'nin bilinen istisnası, ADR-025'teki `OnEnter` kancalarıyla aynı).
  - **İkinci düzeltme (kullanıcı raporu 2026-11-19, XP çubuğu "gizli" ama arada görünüyor, arada kendiliğinden kayboluyor):** XP/itibar kapları (`StatusTrackingBarContainerTemplate`) alpha'larını `FadeInAnimation`/`FadeOutAnimation` ile (`setToFinalAlpha`, `SetAlpha` çağrısı yok) değiştiriyor; kanca bunu görmüyordu. Üstelik CraftBuddy'nin tuttuğu 0 alpha istemciye "sönük" görünüyor, her çubuk değişiminde yeniden fade-in oynatıyordu. Bu tür parçalarda (`Bars.INNER`, şimdilik `xpbar`) CraftBuddy kabın animasyon gruplarının `OnFinished`/`OnStop`'unu `HookScript` ile izler (istemcinin son alpha'sı kabın kendi alpha'sı olur, gizli tutulan kap hemen 0'a döner) ve kabın yanında içini de (çocuk frame'ler: çubuklar; kendi dokuları: çerçeve) tutar; fade oynarken de bir şey görünmez. Sadece içi tutmak (1.0.0-alpha.3) Forever'da yetmedi: `/reload` sonrası çubuk görünür kaldı. Animasyonu durdurmak seçilmedi: istemcinin çubuk değiştirme sırası `OnFinished`'e bağlı. `/craftbuddy debug bars` kabın alpha'sını ve içindeki frame sayısını yazar.
- **Sonuç:** Duruş ve pet düğmeleri korumalı: savaşta faresi değişmez, savaş bitince tamamlanır; kısayol tuşları gizliyken de çalışır. V56'ya `StanceBar`, `PetActionBar` adları ve `SetAlpha` kancasının Forever'da taint üretmediği eklenir. Kontrol: `/craftbuddy debug bars`, 09 §0 9z3.

## ADR-085 · Beceri yolu: net maliyet, eğitmen fiyatı seçimde, kuyrukta malzeme toplamı

- **Durum:** Kabul (2026-11-16, kullanıcı isteği: "bu guide gerçekten level atlamak için en ucuz yolu mu gösteriyor, çok detaylı kontrol et"). ADR-053'ün seçim kuralını değiştirir.
- **Bağlam:** İnceleme `Logic.RoutePlan` / `Logic.FullPath`'te dört sorun buldu: (1) rütbe sınırını aşan bir eğitmen tarifinin fiyatı iki kez sayılıyordu (her rütbe ayrı planlanıyor, "alındı" bilgisi taşınmıyordu); (2) seçim brüt malzeme maliyetine bakıyordu, ekran ise satıcıya satıştan dönenle net maliyeti gösteriyordu; (3) eğitmen fiyatı seçimde yoktu, sonradan ekleniyordu: birkaç puan için pahalı bir tarif alınabiliyordu; (4) yol bir boşlukta (ör. Demircilik 285) bitince özet yine "…-300" diyordu.
- **Karar:**
  - ~~Her puanda puan başına **net** beklenen maliyet~~ (ADR-087 ile geri alındı: seçim yine satın alınana göre).
  - Eğitmen fiyatı yol boyunca bir kez: `FullPath` alınanları rütbeden rütbeye taşır.
  - Yolun aldığı her eğitmen tarifi (en pahalısından, en çok `Logic.ROUTE_TRIES` = 12) bir kez onsuz denenir; tam kuruş ve eğitmen fiyatıyla toplam ucuzlarsa dışarıda kalır. Önerilen tarifler (rehber omurgası) denenmez. Önce denenen kısa yol ("ikinci en iyiye göre kazanç") kötüleştirdiği için bırakıldı.
  - Özet boşlukta biter: "132-285".
  - **Ek (2026-12-18, kullanıcı isteği: "150'ye kadar kasarsan bu kadar, 225'e kadar bu kadar, 300'e kadar bu kadar, satır satır"):** Özet her rütbe sınırı için bir satır (`Logic.PathMilestones`): bulunduğun beceriden o sınıra kadar adım, alım ve geri dönüş ("176-225 · …", "176-300 · …"); her satır öncekini de içerir, son satır bütün yol (boşlukta biter). Sınırdaki rütbe ya da uzmanlık adımı sınırın ötesindeki satıra sayılır.
  - Kuyruk sekmesi kuyruğun bütün malzemesini (çanta + banka), eksiği ve eksiğin maliyetini gösterir, Auctionator'a gönderir; rehberin her adım satırının sağında bir "Kuyruğa N" düğmesi kuyruğa ekler, satırın kendisi eklemez (kullanıcı isteği 2026-11-16; altyazıda "kuyrukta N").
- **Sonuç:** Demircilik 1-300 hesabı ~2 ms'den ~16 ms'ye çıktı (masaüstü Lua 5.1); rehber yenilemesi 0,1 s ile toplanıyor, kabul edilebilir. Açık kalanlar: rehber omurgası "En ucuz" modda da en ucuzun önüne geçiyor (docs/26 §11.1 kararı); kendi meslekle yapılan ara ürünler (bileği taşı, kumaş topu) müzayede fiyatıyla sayılıyor, yapım maliyetiyle değil; tek puanlık adımlar yukarı yuvarlamayla bir yapım fazla gösterebilir.

## ADR-086 · İki rehber tek kural: aynı fiyat, "En ucuz" saf en ucuz, omurga "Önerilen" modunda

- **Durum:** Kabul (2026-11-16, kullanıcı isteği: "meslek penceresinin yanındaki guide'ı çok beğendim, app içindekinden emin değilim … birleştirmeyi yap"). docs/26 §11.1'deki "varsayılan her zaman omurga" kararını değiştirir.
- **Bağlam:** Meslek penceresinin yanındaki panel (`Guide.lua`) malzemeyi `Prices:Value` ile (müzayede, yoksa satıcının **ödediği** fiyat) sayıyordu; sayfadaki rehber (`CraftViews`) `Prices:Cost` ile (müzayede ile satıcının **sattığı** fiyattan ucuzu, yoksa tahmin). Aynı malzeme iki ekranda iki fiyattı. Sayfa ayrıca "En ucuz" modunda da rehber omurgasını (`Data/Guides/Crafting`) öne alıyordu; panel saf en ucuzdu.
- **Karar:**
  - Tek fiyat kuralı `Prices:Guide(itemID, mode)`: `Cost` (satıcı ya da müzayede, ucuz olan; "Kendim toplarım"da toplanan bedava), yoksa satıcının ödediğinin 4 katı, o da yoksa 1 gümüş, tahmin işaretiyle. Panel de sayfa da bunu ve aynı ayarı (`craft.mode`) kullanır. Panelde tahminli satır "≈" ile, ipucunda bir uyarıyla.
  - Sayfanın modları: **En ucuz** (varsayılan, omurga yok), **Önerilen** (omurga puan verdiği yerde önde, çok daha ucuz bir tarif notla), **Kendim toplarım** (omurga yok). Her birinin ipucu ne yaptığını söyler. Mod düğmeleri kendi satırında, özet altında (Kâr sekmesi gibi).
  - Toplama oturumlarının "Fiyat" ayarı (`sessions.price`) sadece toplanan eşyanın değeri içindir; rehberler onu artık okumaz.
- **Sonuç:** Var olan "cheapest" ayarlı oyuncular saf en ucuz yolu görür. Panelin "Önerilen" desteği yok (o anki iş için). Auctionator yokken tahminler kaba kalır; not ve "≈" bunu söyler.

## ADR-087 · Seçim satın alınana göre; panel ve sayfa aynı puanlama; kuyruk düğmesi bir kez

- **Durum:** Kabul (2026-11-16, kullanıcı raporu: sayfa 132-140 için Golden Rod ×10 ve **Big Bronze Knife ×69** gösterdi, panel Patterned Bronze Bracers; "meslek penceresindeki en ucuz tarifler ile guide'dakiler farklı"). ADR-085'in net maliyet kararını geri alır.
- **Bağlam:** Net seçim (malzeme − satıcıya satış) neredeyse gri bir tarifi, ürünü maliyetinin neredeyse tamamına satıldığı için "ucuz" buldu: 5 puan için 69 yapım, ~20 altın peşin malzeme, 69 eşyayı satma işi. Panel ise satın alınana göre ve rengin kaba olasılığıyla (sarı 0,75, yeşil 0,25) sıralıyordu; iki ekran farklı tarif gösteriyordu.
- **Karar:**
  - Yol ve paneldeki "şu an en ucuz" listesi puan başına **satın alınanla** (malzeme / olasılık; eğitmen fiyatı yolda bir kez) seçer. Satıcıya satıştan dönen gösterilir (sayfada "… back from selling", panel ipucunda), seçmez.
  - Panel olasılığı tarifin eşiklerinden alır (`Logic.SkillChance`, sayfadaki gibi); veride olmayan tarifte rengin olasılığı kalır.
  - Rehber satırındaki "Kuyruğa N" düğmesi basılınca "Kuyrukta" olur ve kapanır; tarif kuyruktan çıkınca geri gelir (bir adım yanlışlıkla altı kez eklenmez).
- **Sonuç:** Aynı fiyat (ADR-086), aynı olasılık, aynı ölçüt: panelin rotası ile sayfanın yolu aynı rütbe içinde aynı adımları verir. Sayfanın ilk adımı eğitmenden alınacak bir tarif olabilir, panelin "şu an" listesi sadece bilinenleri gösterir.

## ADR-088 · Adımın yapım sayısı 10'da 9 yetecek kadar, ortalama değil

- **Durum:** Kabul (2026-11-16, kullanıcı raporu: Deri işçiliğinde "20 tane yap, 85 olursun" diyen adım 20 yapımla 83-84'te bıraktı).
- **Bağlam:** Yol her puan için beklenen yapımı (1 / olasılık) topluyordu. Simülasyon (8 meslek, 150 adım, adım başına 4000 deneme) ortalamanın doğru olduğunu ama sarı/yeşil tariflerde adımın sonuna sadece %59-61 ulaştırdığını gösterdi; bütün adımların ortalaması %81.
- **Karar:** Adımın yapımı `ortalama + 1,28 × sapma` (geometrik çekilişlerin toplamı, normal yaklaşım; `Logic.SURE_Z`), yukarı yuvarlanır. Turuncuda sapma 0, değişmez. Adım ortalamayı da taşır (`average`); şu anki adımın kartı "çoğu zaman N yeter" der. Maliyet, alışveriş listesi ve kuyruk güvenli sayıyı kullanır; tarif seçimi ve eğitmen denemesi de.
- **Sonuç:** Simülasyonda her adım en az %90, ortalama %96. Yol maliyeti biraz artar (fazla malzeme artar, kaybolmaz).

## ADR-089 · Uzman ve Usta rütbesini sadece bazı eğitmenler öğretir

- **Durum:** Kabul (2026-11-17, kullanıcı raporu: Demircilik 150/150'de rehber "her başkentteki eğitmen öğretir" dedi; Stormwind'deki eğitmen Uzman öğretmiyor).
- **Bağlam:** Classic'te Çırak ve Kalfa rütbesini mesleğin eğitmenlerinin çoğu öğretir. Üretim mesleklerinin Uzman (150 → 225, karakter seviyesi 20) ve Usta (225 → 300, seviye 35) rütbesini ise sadece birkaç eğitmen öğretir. CMaNGOS `npc_trainer` / `npc_trainer_template` bunu söylüyor: ör. Uzman Demircilik Bengus Deepforge (Ironforge), Saru Steelfury (Orgrimmar), Brikk Keencraft (Booty Bay); Usta Demircilik sadece Brikk Keencraft. Toplama mesleklerinde neredeyse her eğitmen her rütbeyi öğretir; ikincil mesleklerde kitap ve görev zaten `Sources.ranks`'ta.
- **Karar:**
  - `tools/build-data/cmangos-rank-trainers.js` aynı CMaNGOS dökümünden (37eeeeb, z2815) `Data/Recipes/RankTrainers.lua` üretir: altı üretim mesleği için `{ max, need, level, t = { npc } }`. Seviye, o rütbeyi öğretenlerin istediği en yüksek seviye (veri 0 diyorsa yazılmaz: Usta Terzilik).
  - `Missing:Sources()` bunları `ranks`'a ekler; yerleri Sources'taki npcs'ten (QuestieDB).
  - Rehberin öğrenme adımı en yakın (konum yoksa önce kendi fraksiyonunun, sonra tarafsız) eğitmeni, bölgesini ve seviyeyi söyler, hepsini listeler ve "Yolu göster" ile oku oraya çevirir. Meslek sayfasının ve meslek penceresi panelinin "sınırdasın" notu da eğitmeni söyler. Eksik tarifler sonraki rütbeleri eğitmenleriyle listeler. Kalfa için metin "mesleğin eğitmenleri öğretir".
- **Sonuç:** Forever'ın eğitmenleri Classic'inkilerle aynı varsayılıyor (doğrulanacak: V152). Farklıysa veriyi üreten araç tek komutla yeniden çalışır.

## ADR-090 · Tarif eşyası istemcinin tablolarından; QuestieDB izleri metin olarak okunur

- **Durum:** Kabul (2026-11-17; Kamp rehberine plan kaynakları eklenirken bulundu: Forever'ın yeni tarif eşyaları, ör. `Blueprint: Anvil` 273086 ve Aşçılık'ın 24xxxx tarifleri, CMaNGOS'ta yok; 2.490 tariften 1.249'unun kaynağı bilinmiyordu).
- **Bağlam:** `build-recipes.lua` tarif eşyasını sadece CMaNGOS classic-db'den alıyordu. Forever istemcisi bağı kendisi tutuyor: tarif öğreten eşyanın `ItemEffect` satırı `TriggerType = 6`, `SpellID` = tarif; `ItemXItemEffect` eşyayı, `ItemSparse` adını ve istediği beceriyi verir. Bu eşyaların düşüşü ve yeni NPC'leri QuestieDB'de çoğunlukla sadece Forever izlerinde (`src/corrections/Forever/traces/*.lua`), `data/Forever/*DB.lua`'da değil.
- **Karar:**
  - `forever-tables.js --recipes` `forever/recipes/TeachItems.csv` yazar (`SpellID,ItemID,RequiredSkill,RequiredSkillRank,Name`).
  - Sıra: CMaNGOS eğitmeni → CMaNGOS tarif eşyası → meslekle gelen → istemcinin tarif eşyası. CMaNGOS'un eşyası istemcide yoksa (`ItemSparse` satırı yok ya da `OLD`/`UNUSED`/`Deprecated`) ve istemci başka bir eşya gösteriyorsa istemcininki alınır (8 tarif: Warbear Woolies, Stormcloth kalıpları, Guardian Cloak). Öğrenme becerisi istemcinin `RequiredSkillRank`'ı (0 = bilinmiyor değil, istemci söylüyor). Birden çok eşya varsa en küçük ID. `ItemSparse` satırı olmayan eşya (Season of Discovery artığı, 109 tarif) alınmaz.
  - QuestieDB izleri **çalıştırılmaz**, metin olarak okunur (`Loader.Traces`): sadece `Load()`'un döndürdüğü literal tablo kabul edilir, başka bir şey yapıyı durdurur. Dosya listesi `src/config.lua`'nın manifest satırlarından. Elle yazılan `forever*Fixes.lua` kod içerdiği için okunmaz.
- **Sonuç:** Kaynağı bilinen tarif 1.241 → 2.284; Eksik tarifler'de yeri olan tarif eşyası 711 → 798 (yeni 86'sı izlerden: planlar, Forever'ın kalıpları). 1.000'e yakın yeni tarif eşyasının yerini QuestieDB bilmiyor; satıcıda görülünce listeye girer (ADR-080). Veri tazeleme `build-recipe-sources.lua`'yı da çalıştırır.

## ADR-091 · Eylem çubukları da Oyun çubukları kartında, her biri ayrı

- **Durum:** Kabul (2026-11-19, kullanıcı isteği: "action bars on hover özelliğini eklemeni istiyorum, her bir action bar için ayrı ayrı ayarlanabilmeli"). ADR-084'ü genişletir.
- **Bağlam:** ADR-084 duruş, pet, çanta çubukları ve mikro menü gibi parçaları kapsıyordu; ana eylem çubukları yoktu. Fare üstünde eylem çubukları en çok istenen arayüz kolaylıklarından.
- **Karar:**
  - Edit Mode'un sekiz eylem çubuğu yeni parçalar: `action1` (`MainActionBar`, yoksa `MainMenuBar`), `action2` `MultiBarBottomLeft`, `action3` `MultiBarBottomRight`, `action4` `MultiBarRight`, `action5` `MultiBarLeft`, `action6`–`action8` `MultiBar5`–`MultiBar7`. Kartta en üstte, her biri ayrı açılır menüyle aynı dört mod (Görünür, Fare üstünde, Savaşta gizli, Gizli).
  - Yeni kod yok: ADR-084'ün mekanizması (sadece `SetAlpha` ve `EnableMouse`, `SetAlpha` kancası, `OnEnter` kancası, savaştan sonra fare) aynen. Düğmeler korumalı; gizli çubuğun faresi savaşta değişmez, savaş bitince tamamlanır. Kısayol tuşları her modda çalışır.
  - İstemcide olmayan eylem çubuğunun satırı kartta görünmez (Forever'da 6–8 olmayabilir, V154).
  - **Bütün eylem çubukları** (`bars.actionAll`, kullanıcı isteği 2026-11-19: "all action bars seçilince diğerleri disable olsun; hover'da herhangi birine gelince hepsi senkron gözüksün"): `Her biri ayrı` (varsayılan) ya da dört moddan biri. Mod seçiliyken sekiz çubuk o modu izler, kendi satırları kilitli ve o modu gösterir (kendi kayıtlı modları saklanır, `Her biri ayrı`'ya dönünce geri gelir). Fare üstünde modunda çubuklar birlikte görünür: herhangi birinin üstüne gelince hepsi çizilir, imleç hiçbirinin üstünde değilken hepsi gider (`Logic.BarModes`, `Bars` `peers`).
  - Çubukları yeniden çizmeyiz, taşımayız, düğme eklemeyiz: eylem çubuğu addonu değiliz (CLAUDE.md, ADR-060).
- **Sonuç:** Kart 17 parçaya çıktı. Bartender4, Dominos, ElvUI, EllesmereUI ve ForeverPlus için mevcut uyarı bandı geçerli. Kontrol: `/craftbuddy debug bars`, 09 §0 9z3.

## ADR-092 · İlk kurulumda hazır gelir; Katmanlar kaldırıldı

- **Durum:** Kabul (2026-11-20, kullanıcı kararı: "ilk yükleyen kullanıcıya hazır bir addon olmasını istiyorum"; ayarlar tek tek soruldu). ADR-044'ün "yeni özellikler varsayılan kapalı" kuralını ilk kurulum için değiştirir; ADR-048'in "Ne yapıyorsun?" adımını ve ADR-082'yi (Katmanlar) kaldırır.
- **Bağlam:** Neredeyse her özellik kapalı geliyordu; yeni oyuncu ne açacağını bilmiyordu. Kullanıcı her ayarı tek tek seçti.
- **Karar (ilk kurulumun varsayılanları):**
  - **Açık:** deri yüzülebilir ceset, takip hatırlatıcısı, ışıltılar (görev nesnesi ve sandık açık; maden ve bitki `"auto"`), meslek penceresi paneli (rehber), malzeme/tarif tooltip'leri, ses güçlendirici, yem hatırlatıcısı, tek tuşla balık (tuş yok, oyuncu seçer), toplama oturumu HUD'u ve balık oturumunun kendiliğinden başlaması; otomatik tamir (önce lonca), çöp satışı, satıcıda en iyi yiyecek, en iyi görev ödülü, Oyun çubukları kartı (her çubuk Görünür), hızlı menü anahtarları; bilgi çubuğu (saat, FPS, ping, dayanıklılık, para, çantada boş yer, XP; koordinat kapalı); addon butonlarını topla, uçuş süreleri penceresi, yoldaki uçuş noktalarını öğren, Nav Pill'de varış süresi, adım adım rota, rota çizgisi, Shift + sağ tık; minimap düğmesi, arayüz sesleri, savaşta pencereyi gizle, Destek bağlantısı.
  - **Kapalı:** bütün sosyal kolaylıklar (düello, davet, diriltme, BoP), hızlı yağma, fare halkası, ses çıkış cihazı, nokta hafızası, minimapte toplama rotası, meslek penceresiyle aç, yakalama uyarıları, balık takımı, rotayı sohbete yaz.
  - **Mesleğe bağlı (`"auto"`, `Professions.Module:Switch`):** maden ışıltısı Mining, bitki ışıltısı Herbalism, tooltip'te disenchant değeri ve Alt + tık disenchant Enchanting bilen karakterde açık. Ayarlar hesap genelinde olduğu için değer karakterin mesleğinden o an okunur; oyuncu anahtara dokununca `true`/`false` yazılır ve o geçerli olur.
  - **Karşılama:** iki adım (dil, görünüm); ilk kurulumda görünüm Klasik başlar ve işaretli gelir (`WelcomeDialog.FIRST_THEME`); "Ne yapıyorsun?" adımı kalktı (`Data/Presets.lua`'da sadece `Recommended` kaldı).
  - **Mevcut kullanıcılar etkilenmez:** varsayılanlar sadece kayıtta olmayan anahtarlara yazılır; kayıtlı her anahtar olduğu gibi kalır. Bilgi çubuğunun yeni öğeleri (saat, boş yer) eski kurulumlara eklenmesin diye şema 5 göçü onları `false` yazar ve eski sırayı kaydeder.
  - **Katmanlar kaldırıldı** (kullanıcı kararı): `Modules/Layers`, `Services/Layers`, bilgi çubuğunun Katman öğesi, Katmanlar'ın kullandığı `Compat` çağrıları (addon mesajı, arkadaş/lonca listesi, davet, gruptan ayrılma, oyuncu tooltip kancası) ve "SOSYAL" kenar çubuğu grubu. Şema 5 göçü kayıtlı Katmanlar verisini siler.
- **Sonuç:** ADR-072 (kapalı özellik hiçbir şey çalıştırmaz) aynen geçerli; sadece ilk kurulumda daha çok özellik açık. Testler önceki "hepsi kapalı" varsayılanlarıyla açılır (`tests/stubs/wow.lua`, `WoW.QUIET`); ilk kurulum `tests/firstinstall_spec.lua` ile ayrıca doğrulanır. Özellik dokümanlarındaki "varsayılan kapalı" notları bu ADR'yle geçersizdir.
- **Görev ödülü (aynı oturumda, kullanıcı raporu):** işaret pencere açıldıktan 2–3 sn sonra geliyordu: yükseltme kaynağı giyilemeyen ödüller için hiç cevap vermiyor, kod 6 × 0,5 sn bekliyordu. Artık giyilemeyen ödül "yükseltme değil" sayılır, en değerlinin altını hemen konur (sonradan bulunan yükseltme yerini alır), 0,2 sn'de bir ve `GET_ITEM_INFO_RECEIVED`'da yeniden bakılır.

## ADR-093 · Profiller (AceDB-3.0'ın modeli)

- **Durum:** Kabul (2026-11-20, kullanıcı isteği: "profiles desteği ekler misin, tüm addonlarda oluyor; default profil, yeni profil, karaktere özel profiller"). Kolaylıklar'ın "bu karakter için ayrı ayarlar"ını (P22-4) kaldırır (kullanıcı kararı).
- **Bağlam:** AceDB-3.0 kullanan addonlarda (Bartender4, Details!, WeakAuras'ın seçenekleri vb.) her karakter bir profile bağlıdır (`profileKeys["Ad - Sunucu"]`); `New(…, true)` ile varsayılan olarak ortak "Default" profili kullanılır; seçenekler sayfası (AceDBOptions-3.0) "Mevcut profiller", "Yeni", "Şuradan kopyala", "Profil sil", "Profili sıfırla" sunar; profil değişince `OnProfileChanged` ile addon ayarları yeniden uygular. CraftBuddy AceDB'ye bağımlı değil (hard dependency yok, kendi DB'si var) ve ayarları çok yerde tutulan tablolardan okuyor.
- **Karar:**
  - Profil `settings`, `window`, `navPill`, `modules`'ü tutar. Kullanılan profil eski yerinde durur, diğerleri `CraftBuddyDB.profiles`'ta; karakter → profil `profileKeys`'te; yeni karakter ortak **Default** (kullanıcı kararı). `DB:Init` gerekirse yer değiştirir; okuyan kod değişmez.
  - Profil seçmek, kopyalamak ve sıfırlamak **arayüzü yeniden yükler** (Sıfırla gibi): her parça yeni ayarlarla baştan kurulur, canlı yer değiştirmenin unutulan bir tablosu olmaz. Silmek yükleme istemez; o profili kullanan karakterler Default'a döner. Kullanılan profil ve Default silinmez.
  - Dil hesabındır (her profilde aynı; yeni profil karşılama penceresini açmaz). Veriler (karakterler, fiyatlar, noktalar, kuyruk, ipuçları, güvenli mod) profilde değildir.
  - Yeni profil varsayılan ayarlarla başlar (AceDB gibi); "Şuradan kopyala" başka bir profilin ayarlarını yazar. Ad kırpılır, `|` ve kontrol karakterleri atılır, en çok 40 harf.
  - Ayarlar → **Profiller** sekmesi: kullanılan profil (liste), bu profildeki karakter sayısı, yeni profil (ad kutusu + Oluştur, Enter), şuradan kopyala, profil sil, bu profili sıfırla (iki tık), profilde neler olduğu. `SettingRows`'a `input` satırı ve seçenekleri fonksiyon olan `select` eklendi.
  - Kolaylıklar'ın karaktere özel kopyası (`CraftBuddyCharDB.modules.Conveniences.own/settings`) ilk yüklemede `"Ad - Sunucu"` profiline taşınır: kullandığı profilin kopyası, Kolaylıklar kısmı kendi ayarları. Hiçbir ayar kaybolmaz.
- **Sonuç:** `tests/profiles_spec.lua`. Profil değişiminde pencere kapalı açılır (yeniden yükleme).

## ADR-094 · Görev otomasyonu Kolaylıklar'da (kabul et, teslim et)

- **Durum:** Kabul (2026-11-22, kullanıcı kararı: "auto accept quests, auto turn in quests seçeneklerini geri ekleyelim"). ADR-060'ın "görevler bilerek yok" kuralını bu iki otomasyon için değiştirir; görev hedefleri, görev listesi ya da görev rehberi yine yok.
- **Karar:** `Modules/Conveniences/Quests.lua`, iki kart (`Yağma ve görevler` bölümü): `Görevleri otomatik kabul et` (`questAccept`) ve `Görevleri otomatik teslim et` (`questTurnIn`); ikisi de varsayılan kapalı (ilk kurulumda da), hızlı menüde anahtar. Shift basılıyken hiçbir şey yapılmaz. Ödül seçimi varsa teslimi oyuncu tamamlar (en iyi ödül parlar). Çağrılar oyunun kendi düğmelerinin yaptıkları (Forever arayüz kaynağı: `C_GossipInfo.SelectAvailableQuest` / `SelectActiveQuest`, eski karşılama için `SelectAvailableQuest` / `SelectActiveQuest`, `AcceptQuest` / `AcknowledgeAutoAcceptQuest`, `CompleteQuest`, `GetQuestReward`), `Compat` üzerinden, varlıkları sorulup. AutoTurnIn, QuickQuest ya da Leatrix Plus ya da Questie bu işi yapıyorsa kartta uyarı.
- **Sonuçlar:** 13 §Görevler. Kapalıyken olay dinlenmez (ADR-072).


## ADR-095 · 4.0 sayfa yapısı: her meslek aynı iskelet, ayarlar ⚙ arkasında, Bugün sayfası

- **Durum:** Kabul (2026-11-22, kullanıcı kararı: arkadaşı addonu "çok karışık" buldu; kullanıcı tasarım önerisini, `CraftBuddy İlk Deneyim` kanvası, onaylayıp "tamamla bu ui'ı alpha çık" dedi).
- **Bağlam:**
  - Balıkçılık sayfasında 8, üretim mesleklerinde 5–7 sekme vardı; bazıları aynı soruyu cevaplıyordu (Beceri kas, Balık + Aşçılık, Nerede tutulur).
  - Ayar kartları içerik sekmelerinin arasındaydı ("Balık" sekmesi).
  - Mesleği olmayan yeni karakter boş bir pencere görüyordu; ilk kurulumda açık gelen özellikler (ADR-092) hiçbir yerde anlatılmıyordu.
- **Karar:**
  - **Meslek sayfası:** eski sekme kayıtları (`ProfPage.TABS`, `CRAFT_TABS`, `EXTRA`, `AddTab`) artık *parça*. `ProfPage.LAYOUT` onları her meslekte aynı sırayla birkaç sekmeye koyar: üretim **Yol** (Adımlar, Öğrenilecek tarifler, Kamp, Balık + Aşçılık) · **Liste** (Listem = kuyruk, 300'e kadar her şey = alışveriş) · **Kâr** (+ Büyücülükte Disenchant); Balıkçılık **Yol** (Nerede kasılır, Balık + Aşçılık, Sıradaki rütbe, Eşyalar) · **Balıklar** · **Oturumlar** (+ Analiz); toplama **Yol** · **Oturumlar**. Birden fazla parçalı sekmenin üstünde küçük bir seçici (Segmented) durur. Hiçbir sekmenin adını vermediği bir parça kaybolmaz, sona kendi sekmesi olarak eklenir.
  - **Ayarlar ⚙ arkasında:** `ProfPage.SETTINGS`; sekme satırının sonundaki "⚙ Ayarlar" düğmesi bir panel açar (kart sayfası). alpha.3: ilk hâli sayfanın sağ üstünde yalın bir dişliydi, pencerenin ✕'inin yanında gözden kaçıyordu (kullanıcı geri bildirimi). Eski "Balık", "Takip ve ışıltılar", "Cesetler", Büyücülük "Ayarlar" sekmeleri gitti.
  - **Şimdi kartı:** Balıkçılık → Yol en yakın temiz suyla açılır (yol tarifi düğmesi, balığın Aşçılıkta ne olacağı). Üretim → Yol zaten şimdiki adımla açılıyordu.
  - **Bugün** (`Modules/Professions/Today.lua`, `NextStep.lua`): pencerenin ilk sayfası, kenar çubuğunun en üstünde. Her mesleğe tek adım ve tek düğme (Listeye ekle, Yol tarifi, Aç); listede bekleyen, son oturum, bilmen gereken üç kısayol. Mesleksiz karakterde nasıl meslek alınacağı. Hızlı menü de ilk adımları "Aç"ın hemen altında gösterir (`QuickMenu:AddEntry({ lead = true })`).
  - **Karşılama 3. adım:** açık gelen özellikler anahtarlarıyla listelenir; bir şey sormaz (ADR-092 korunur).
  - **Kolaylıklar:** sekmeler kalır (kullanıcı isteği 2026-11-22), adları çalıştıkları ana göre: Satıcıda · Yağmada · Görevde · Biri isteyince · Ekranda · Genel (alpha.2: Genel her sekmenin altındayken o sekmenin parçası gibi okunuyordu, kendi sekmesine geçti).
  - **Açılış (alpha.2):** pencere her oturumun ilk açılışında Bugün'de açılır; oturum içinde bıraktığın sayfaya döner (`MainFrame:Open`). Kayıtlı son sayfa artık sadece Bugün yokken kullanılır.
  - **Karşılama fontu (alpha.2):** Klasik temada İngilizce seçiliyken oyunun fontu (FRIZQT) ğ ş İ çizemez (V27); karşılamanın Türkçe satırları `Theme.turkishFontFor` kopyasıyla yazılır.
  - **Ayarlar:** 6 sekme → 3: Genel (Profiller dahil) · Özellikler · Gelişmiş (Modüller, Uyumluluk, Veri ve hakkında). Eski sekme kimlikleri yeni sekmelerine gider (`SettingsPage.OLD_TABS`).
  - **İmza:** bilgi çubuğu ve oturum penceresinin tooltip'i "CraftBuddy · <özellik>" der (`Tooltip.Signature`).
  - **Yükseltmeler sekmesi (2026-11-28, kullanıcı isteği):** eşya yapan mesleklerde (Blacksmithing, Leatherworking, Tailoring, Engineering) Kâr'ın yanında; rehber panelinin Yükseltmeler sekmesiyle aynı hesap (`Logic.UpgradeCandidates` + `Logic.UpgradePlan`), bilinen tarifler `Characters:KnownSet`'ten, meslek penceresi açık olmadan (`CraftViews.Upgrades`).
- **Ertelenenler:** haritada bir kerelik ipucu (Bugün'deki kısayollar listesi şimdilik onun yerine), Bugün'de "bu oturumda CraftBuddy şunları yaptı" sayaçları, bilgi çubuğunun çubuğun kendisinden düzenlenmesi, Kolaylıklar'da tek satırlık özellik satırları, kanvastaki diğer ekranların Klasik tema çizimleri.
- **Sonuçlar:** ADR-072 aynen: Bugün ve ⚙ paneli pencere içi; görünmezken dinlemezler. Oyun içi kontrol: her meslek sayfasında sekmeler ve ⚙, Bugün'deki düğmeler, karşılama 3. adım, Klasik temada ⚙ paneli ve Bugün.

## ADR-096 · Işıltılar Kolaylıklar'da; görev nesnesi oyundan öğrenilir

- **Durum:** Kabul (2026-11-24, kullanıcı isteği: "bazı görev itemleri parlıyor bazıları parlamıyor" ve "glows özelliğini mining herbalism sekmesinde değil de genel QoL'e taşıyalım").
- **Bağlam:**
  - Parlamayan bir görev nesnesinde `/craftbuddy debug glows`: `Loamy Soil`, imleç `Cursor Crosshair_Interact_64` (Forever'ın düz etkileşim imleci, türü söylemez), adı görev kaydındaki hiçbir hedefte geçmiyor. Görev nesnesi sadece adıyla (`Glows.IsQuestObject`) ya da görev imleciyle tanınıyordu; adı görev eşyasından farklı olan nesne (ör. "Pile of Wood" → "Wood Bundle") hiç parlamıyordu.
  - Nesne QuestieDB'nin Forever verisinde de yok (Forever'ın kendi içeriği); hazır veriyle çözülmüyor.
  - Işıltılar görev nesnesi ve sandığı da kapsadığı halde kartı sadece Madencilik ve Bitki Toplama sayfalarının ⚙ panelindeydi.
- **Karar:**
  - **Taşıma:** `Modules/Professions/Glows.lua` → `Modules/Conveniences/Glows.lua`; kart Kolaylıklar → **Yağmada** sekmesinde, özellik kimliği `conveniences.glows` (Genel bakışta Araçlar). Ayarlar `modules.Conveniences.glows`; DB şeması 6 (`DB.migrations[6]`) eski `modules.Professions.glows`'u kullanılan profilde ve diğer bütün profillerde taşır. Maden ve bitki anahtarlarının `"auto"` değeri (ADR-092) `Glows.Switch` ile aynı kalır. CVarGuard sahip adları (`Professions.glows…`) değişmedi: `CraftBuddyDB.cvarGuard` bir çökmeden sonra onları geri almak için hatırlar.
  - **Ortak parçalar:** modüller birbirini çağırmadığı için tuş yakalama `UI/KeyCapture.lua`'ya (balık, yüzme, büyü ve toplama tuşları), `InteractReach` `Services/CVarGuard`'a taşındı; `Professions.Logic` aynı fonksiyonlara işaret eder.
  - **Öğrenilen görev nesneleri:** nesnenin kimliği GUID'in 6. parçası (o türün bütün nesnelerinde aynı). İki kaynak:
    - Yağma penceresi: bir nesneden gelen (`GetLootSourceInfo`) ve oyunun görev eşyası dediği (`GetLootSlotInfo`'nun `isQuestItem`'ı) ya da bitmemiş bir hedefin adını verdiği eşya → o nesne o eşyayı verir.
    - Görev kaydı: öldürme ve eşya olmayan bir hedef (`object`, `event`, …), bir nesne öndeyken ya da öndeki nesne gideli en çok `Glows.LEARN_SECONDS` (3 sn) olmuşken ilerlerse → o nesne o hedefi ilerletir.
  - Öğrenilen `CraftBuddyDB.questObjects[objectID] = { adlar… }` (hesap geneli veri, profile girmez; en çok 400 nesne, nesne başına 4 ad, en eski öğrenilen önce gider). Nesne, bitmemiş bir hedef bu adlardan birini andıkça görev nesnesi olarak parlar; hedef bitince susar. `/craftbuddy debug glows` öğrenileni de yazar.
- **Sonuçlar:**
  - Adı farklı bir türün ilk nesnesi yine parlamaz; biri yağmalanınca ya da kullanılınca aynı türün geri kalanı parlar. Kartın `Görev nesneleri` satırı bunu söyler.
  - Hepsi kapalıyken bir şey dinlenmez (ADR-072): öğrenme sadece ışıltılar ve görev nesneleri açıkken çalışır.
  - Doğrulama: V157.
- **Ek (2026-11-24, kullanıcı raporu: "yine parlamadı bazı quest itemleri"):** `Stolen Tools` ("Stolen Saws", hedef `1/8 Saw Blade`) parlamadı; debug çıktısında `learned` yoktu, oyundaki sürüm öğrenmeden öncekiydi. Ama aynı nesnenin üstünde Questie'nin kutusu görev satırlarını gösteriyordu: Forever'ın kendi nesne tooltip'i (`TooltipDataType.Object`) `QuestTitle` ve `QuestObjective` satırları taşıyor (Questie `Modules/Tooltips/Forever.lua` onları okuyor; nesne QuestieDB'de yok). Eklenenler:
  1. Öndeki nesnenin oyun tooltip'i `C_TooltipInfo.GetUnit("softinteract")` ile okunur; görev satırı bitmemiş bir hedefi anıyorsa (`Glows.TooltipSaysQuest`) nesne hemen, hiç yağmalamadan parlar ve türü öğrenilir (V158: GameObject soft target'ı bu yolla tooltip veriyor mu doğrulanmadı).
  2. Fare bir dünya nesnesinin üstüne gelince oyunun tooltip'i görev satırı taşıyorsa (`TooltipDataProcessor.AddTooltipPostCall(Object)`, `Compat.AddObjectTooltipCall`) o tür adıyla öğrenilir (`name:<ad>`; nesne tooltip'i kimlik vermez). Kanca geri alınamaz: ışıltılar ilk çalıştığında bir kez kurulur, kapalıyken bir şey yapmaz.
  - `/craftbuddy debug glows` `game tooltip …` satırında oyun tooltip'inin görev satırlarını yazar.

## ADR-097 · OneForAll yükseltme kaynağı (belgelenmemiş ama açık ad alanından)

- **Durum:** Kabul (2026-12-04, kullanıcı isteği: "Pawn, ForeverGear gibi yükseltme addonlarını destekliyorduk, One For All'un desteğini ekleyebilir miyiz? O da Pawn gibi yükseltme önerisi sunuyor").
- **Bağlam:**
  - OneForAll (Smoergi, GPLv3, Forever için hepsi bir arada; 6.8.1) Armory → Gear Value ile her eşyaya uzmanlığa göre yükseltme/düşüş yüzdesi veriyor, kendi okları çantada, görev ödülünde ve zindan ganimetinde.
  - Başka addonlar için belgelenmiş bir API'si yok (CurseForge sayfası, README). Ama `Data.lua` ad alanını `_G[ADDON] = FLT` ile `_G.OneForAll` olarak açıyor; `UI/GearMarks.lua`'daki kendi okları `FLT.GearValue.Change(id, link)`'i soruyor: `"up"`/`"down"` (tüm ekipmanın Value'suna göre yüzde), `"new"` (orada Value'su olan bir şey giyilmiyor), `"same"`, `"worn"`; veri yokken `nil`; sınıfın kullanamadığı eşyada `nil`.
- **Karar:**
  - `Services/Upgrades`'e üçüncü kaynak `oneforall` (yumuşak entegrasyon, Uyumluluk'ta kapatılabilir): `check` = `"up"` ya da `"new"` (OneForAll'ın kendi okuyla aynı), `amount` = yüzde (düşüşte eksi). Sadece okunur, `pcall` içinde; OneForAll'ın hiçbir şeyi kancalanmaz, yazılmaz.
  - Algılama: `OneForAll` yüklü ve `OneForAll.GearValue.Change` bir fonksiyon. Değilse (başka sürüm, yeniden adlandırma) entegrasyon `not_detected` kalır, hata olmaz.
  - Gear Planner başka bir karakter için planlarken (`OneForAll.Who.Active()`) değerler o karakterin: cevap `nil` (henüz değil).
  - `Otomatik` sıra ForeverGear → Pawn → OneForAll: yükseltme için kurulan addonlar önce, hepsi bir arada olan sonra. Oyuncu açıkça OneForAll'ı seçebilir.
  - Yüzde veren kaynaklar genelleşti (`Upgrades.SIZED` = Pawn, OneForAll): listelerin yüzdesi (`ItemPercent`) ve Disenchant listesinin yüzdesi artık sadece Pawn'a bakmıyor.
- **Sonuçlar:**
  - Belgelenmemiş bir yüzeye bağlıyız: OneForAll iç yapısını değiştirirse kaynak sessizce kaybolur (algılama düşer), hata vermez. Testler (`tests/upgrades_spec.lua`) bugünkü sözleşmeyi sabitler.
  - OneForAll'ın değişim geri çağrısı yok: uzmanlık ya da ağırlık değişince CraftBuddy'nin önbelleği ekipman/seviye değişimine ya da sekmenin yeniden açılmasına kadar eski kalabilir.
  - Doğrulama: V160.

## ADR-098 · Kuyruğun Auctionator listesi kendiliğinden

- **Durum:** Kabul (2026-12-04, kullanıcı isteği: "queue'ya atılan itemler otomatik Auctionator'a CraftBuddy Leatherworking queue diye gitsin"; "tekrar Send to Auctionator'a basınca ayrı bir liste oluştursun da queue listesi de gözüksün").
- **Bağlam:** Liste sekmesinin `Auctionator'a gönder` düğmesi kuyruğun eksiklerini `CraftBuddy · <meslek> queue` adlı listeye yazıyordu; her basış aynı listenin üstüne yazıyordu ve kuyruk değişince liste eskiyordu.
- **Karar:**
  - Yeni `Modules/Professions/AuctionatorQueue.lua`: `guide.auctionatorQueue` açıkken (varsayılan açık) ve Auctionator yüklüyken kuyruğu olan her meslek için `CraftBuddy · <meslek> queue` listesi tutulur; içerik Gönder düğmesininkiyle aynı (`CraftViews.QueueShopping`, `AuctionNeeds`: müzayededen alınacak eksikler).
  - Ne zaman yazılır: kuyruk değişince (`CRAFTBUDDY_QUEUE_CHANGED`, 1 sn bekleyip bir kez) ve müzayede açılınca (`AUCTION_HOUSE_SHOW`). Çanta değişimleri dinlenmez: Auctionator'da liste aranırken altından değişmesin.
  - Kuyruk boşalınca ya da eksik kalmayınca liste silinir (Auctionator'ın `DeleteShoppingList` ve `GetAllShoppingListNames`'i varsa; yoksa liste kalır).
  - Gönder düğmesi artık ayrı, saatli bir liste yapar (`QUEUE_SENT_NAME`: `CraftBuddy · <meslek> 14:32`); kuyruk listesine dokunmaz.
  - Kapalıyken (ayar, modül, güvenli mod ya da Auctionator yok) hiçbir şey dinlenmez (ADR-072). Testler "hepsi kapalı" varsayılanında kapalı açar (`WoW.QUIET`).
- **Sonuçlar:**
  - Liste adı dile bağlı: dil değişince eski adlı liste Auctionator'da kalır (kullanıcı siler).
  - Gönder'e her basış yeni bir liste bırakır; eskileri kullanıcı Auctionator'dan siler.
  - Doğrulama: 09 §0 9z49.

## ADR-099 · Forever Leveling BiS yükseltme kaynağı (belgelenmiş API'siyle)

- **Durum:** Kabul (2026-12-15, kullanıcı isteği: "upgrade addonu olarak forever leveling bis addonunu da destekleyelim").
- **Bağlam:**
  - Forever Leveling BiS (thunder426, Forever için seviye atlarken BiS ekipman) her eşyaya ana uzmanlık için bir kazanç puanı veriyor, yükseltmelere yeşil ok koyuyor. Kaynağı kapalı; ama başka addonlar için **belgelenmiş** bir API'si var: `_G.ForeverLevelingBiS_API` (GitHub `thunder426/ForeverLevelingBiS-API` README, sürüm 7). "Bu API'yi her addon ücretsiz çağırabilir"; verisini ya da kodunu kopyalamak izne bağlı (CraftBuddy sadece çağırır).
  - `GetGain(link, line, opts)` → `gain, loading`: eşyanın ana uzmanlığa kazancı, puan olarak (tooltip'indeki yeşil/kırmızı sayı); `0` o ekipmandaysa; `nil` şu an giyilemiyorsa, ekipman değilse ya da zırh süzgeci dışarıda bırakıyorsa; ikinci dönüş `true` henüz yükleniyorsa. `opts.later` (v4): ancak daha yüksek seviyede giyilebilecek eşyanın kazancı. `UPGRADE_GAIN` (v4, bugün `0.05`): yükseltme dediği en küçük kazanç. `GetTotals()` (v6) `{ worn, best }`: giyilenlerin toplam puanı (bütün BiS listesini sıraladığı için pahalı). `OnChanged(fn)` (v1): ekipman, seviye, uzmanlık, silah düzeni, ağırlıklar, eşya verisi; dinleyiciyi geri almanın yolu yok. Fonksiyonlar noktayla çağrılır (`FLB.GetGain`).
- **Karar:**
  - `Services/Upgrades`'e kaynak `levelingbis` (yumuşak entegrasyon, Uyumluluk'ta kapatılabilir; addon klasörü `ForeverLevelingBiS`). Algılama: addon yüklü ve `ForeverLevelingBiS_API.GetGain` bir fonksiyon; değilse `not_detected`, hata yok.
  - `check`: `GetGain(link) ≥ UPGRADE_GAIN` (API'de yoksa 0.05), kendi yeşil okuyla aynı eşik. Şu an giyilemiyorsa `GetGain(link, nil, { later = true })` da sorulur: ileride giyilecek yükseltme de yükseltme (ForeverGear ve OneForAll gibi; rehber gereken seviyeyi kırmızı ikonla gösterir). `loading` → `nil` (sonra yeniden sorulur). Sadece ana uzmanlık (`line` yok), kendi okları gibi.
  - `amount`: kazancın giyilen ekipmanın toplam puanına oranı, yüzde (`GetTotals().worn`; OneForAll'ın "tüm ekipmanın Value'suna göre" yüzdesi gibi). Böylece en büyük yükseltme Forever Leveling BiS'in en yüksek puan verdiğidir; boş yuvada sıfıra bölme olmaz. Toplam bir kez okunur, cevaplar değişebilene kadar (`Upgrades:Changed`, `Upgrades:Forget`) saklanır. `GetTotals` yoksa (v6 öncesi) yüzde yok, sadece evet/hayır.
  - `OnChanged`'e dinleyici kaynak **ilk sorulduğunda** bir kez verilir (ADR-072: hiçbir özellik sormuyorsa ona hiçbir şey verilmez). Geri alınamadığı için entegrasyon kapalıyken bir şey yapmaz. Değişimler patlamalar halinde gelir (eşyalar yüklenirken): 0,5 sn bekleyip tek bir `CRAFTBUDDY_UPGRADES_CHANGED`.
  - `Otomatik` sıra ForeverGear → Pawn → Forever Leveling BiS → OneForAll: daha önce Otomatik'te ForeverGear ya da Pawn'ı kullanan biri aynısında kalır; sadece Forever Leveling BiS kuruluysa o seçilir. Oyuncu açıkça da seçebilir. Yüzde veren kaynaklar (`Upgrades.SIZED`): Pawn, Forever Leveling BiS, OneForAll.
  - Sadece okunur, `pcall` içinde; Forever Leveling BiS'in hiçbir şeyi kancalanmaz, yazılmaz.
- **Sonuçlar:**
  - CraftBuddy'nin yüzdesi Forever Leveling BiS'in tooltip'indeki puanla aynı sayı değil (puan yerine toplamın yüzdesi); MeioTooltips gibi addonlar yerine geçtiği eşyaya göre yüzde gösterebilir. Sıralama aynı kalır.
  - Çantadaki eşya da `carried` verilmeden, yeni bir kopya gibi sorulur (`Upgrades:Ask` eşyanın nereden geldiğini bilmiyor). Ana uzmanlık giyilenle karşılaştırılırken (varsayılan) fark yok; oyuncu bir ekipman setini seçtiyse Disenchant listesinin cevabı kendi çanta okundan ayrılabilir.
  - Doğrulama: V161, 09 §0 9z50.

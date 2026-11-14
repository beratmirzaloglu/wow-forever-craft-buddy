# 25 · Arayüz yenilemesi (2.0, P23)

> Kaynak: 2026-10-29 UI/UX incelemesi. 16 önerinin hepsi kabul edildi, 7 açık soru cevaplandı (aşağıda).
> Mimari kararlar: ADR-046 … ADR-049. Görevler: `08-ROADMAP.md` P23. Görsel hedef: `ui-mockup.html` §7.
>
> **3.0 notu (ADR-060):** KEŞİF grubunun sayfaları (Silahlar, Hizmetler, Zindanlar), onları kullanan sayfa ayarı çekmecesi (§3.4), Genel bakış'ın `YAKININDA` ve `SENİN İÇİN` bölümleri (`Services/Overview`, §5.3, §6.1), aramanın `EN YAKIN` bölümü (§10) ve `SEVİYE VE EĞİTİM` hatırlatıcıları kaldırıldı. Aşağıdaki metin 2.0'ın tasarımıdır; bu parçalar artık yoktur.

## 1. Kararlar

| ID | Öneri | Karar |
|---|---|---|
| A1 | Kenar çubuğu: KEŞİF · KARAKTER · ARAÇLAR, kendi içinde kayan liste, rozet | Yapılacak |
| A2 | Ekran: Bilgi çubuğu, Tehdit, Hasar sayıları, Oyun çubukları tek sayfada, sekmeli | Yapılacak |
| A3 | Hatırlatıcılar sayfası | Yapılacak |
| A4 | Modül ayarları kendi sayfasında, sağdan açılan çekmecede | Yapılacak |
| A5 | Ayarlar sekmeli | Yapılacak |
| A6 | Başlıkta arama | Yapılacak |
| B1 | Özellik kartı: ad + açıklama, kapalıyken katlanır, bölümler | Yapılacak |
| B2 | Uzun sayfada sabit başlık, bölüm çipleri, kaydırma göstergesi | Yapılacak |
| B3 | Ayar açıklamaları iki satıra sarar | Yapılacak |
| B4 | "Başka bir addon da bunu yapıyor" uyarı bandı | Yapılacak |
| B5 | Canlı önizleme: bilgi çubuğu sürükle-bırak, tehdit sayacı örneği | Yapılacak |
| B6 | Yerleşim modu | Yapılacak |
| C1 | Genel bakış sayfası | Yapılacak |
| C2 | İlk kurulumda ikinci adım: hazır ayar | Yapılacak |
| C3 | Footer: aktif hedef, Destek, sürüm | Yapılacak |
| C4 | Ad değişiklikleri | Yapılacak |

| Soru | Cevap |
|---|---|
| S1 · Hatırlatıcı anahtarı nerede? | **B:** anahtar Hatırlatıcılar'da; modülün sayfasında durumu söyleyen ve oraya götüren bir bağlantı satırı |
| S2 · Eksik bufflar nereye? | **B:** Hatırlatıcılar'ın kendi sekmesi (`Bildirimler · Bufflar`) |
| S3 · Pencere hangi sayfayla açılır? | **C:** oturumun ilk açılışında Genel bakış, sonra son sayfa |
| S4 · "Önerilen" hazır ayarında ne açık? | Otomatik tamir, çöp satışı, nameplate görev işareti, bilgi çubuğu, eksik bufflar, hasar sayıları fontu |
| S5 · Arama kutusu nerede? | **A:** başlıkta, hep görünür |
| S6 · Güncelleyen oyuncu yeni düzeni nasıl öğrenir? | **A:** hiçbir şey gösterilmez (sürüm notu yeterli); ayarlar aynen kalır |
| S7 · Nasıl ilerlenir? | **C:** hepsi tek dalda, tek sürümde: **2.0.0** |

## 2. Bilgi mimarisi

```
Genel bakış                      ← core sayfa "Home"
KEŞİF       (3.0'da boş, çizilmez)
KARAKTER    Görevler · Meslekler · Ekipman
ARAÇLAR     Kolaylıklar · Hatırlatıcılar · Ekran
────────
Ayarlar
footer:  ⌖ aktif hedef … │ ♥ Destek · v3.0.0
```

- **Gruplar:** `ModuleManager.GROUP_ORDER = { "explore", "character", "utility", "social" }`. Görevler, Meslekler ve Ekipman `character` grubuna geçer.
- **Hub sayfası:** birden çok sayfayı sekmelerle tek kenar öğesinde toplayan sayfa (`UI/Shell/Hubs.lua`). İki hub var:
  - `Screen` · **Ekran** (`monitor` glifi): `hub = "Screen"` diyen modüller sekme olur: Bilgi çubuğu, Tehdit, Hasar sayıları, Oyun çubukları.
  - `Reminders` · **Hatırlatıcılar** (`bell`): çekirdek `Bildirimler` sekmesi + `hub = "Reminders"` diyen Skills modülü (`Bufflar`).
  - Hub, en az bir sekmesi varken kenar çubuğunda görünür. Kapatılan modülün sekmesi kaybolur.
- **Sayfa kimlikleri değişmez:** `CraftBuddy:Open("InfoBar")`, `/craftbuddy` komutları ve eski kayıtlı sayfa çalışır; hub'daki bir modülün kimliği hub'ı o sekmeyle açar.
- **Açılış (S3-C):** oturumdaki (giriş veya `/reload`) ilk açılış Genel bakış; sonrakiler son sayfa. `Open(id)` ile açılan sayfa her zaman o sayfadır.
- **Destek** kenar çubuğundan footer'a iner; `settings.showSupport` artık footer bağlantısını yönetir. `/craftbuddy support` aynen çalışır.

## 3. Kabuk

### 3.1 Kenar çubuğu

- Üstte Genel bakış, altında gruplar. Modül listesi bir ScrollFrame'dedir; fare tekerleğiyle kayar, sağda List'teki ince kaydırma göstergesi. Altta ayırıcı ve **Ayarlar** sabit.
- `MainFrame:FitSidebar` ve "pencere en az kenar çubuğu kadar uzun" kuralı kalkar: pencerenin en küçük yüksekliği tekrar 380.
- **Rozet:** modül `navBadge()` ile kısa bir metin döndürebilir (örneğin bir sayı). Sağda `font.overline`, `text.secondary`, `bg` %6 beyaz zeminli küçük kapsül. `CRAFTBUDDY_PLAYER_CHANGED` ve pencere açılışında yenilenir.

### 3.2 Başlık

`◆ CraftBuddy   [⌕ Ara…]          ● Goldshire · 42.1, 65.8   ✕`

- Arama kutusu (`SearchBox`, `size.search` 220 px) wordmark'tan sonra. Pencere daralınca önce konum çipi yer verir (metni `…` ile kesilir, en az 96 px), sonra kutu `size.searchMin` 140 px'e kadar küçülür (`MainFrame.Pure.HeaderWidths`).

### 3.3 Footer (C3)

- Sol: aktif waypoint varsa `⌖ Sığ sular · 1,2k yd ↗ Stormwind City ✕` (yön oku ile aynı satırlar; ✕ waypoint'i kaldırır). Yoksa konum canlı değilse sarı noktalı durum metni (`Zindandasın · son bilinen konum`), o da yoksa bir ipucu (`İpucu: yol tarifi için dünya haritasında Shift + sağ tık`). `CRAFTBUDDY_WAYPOINT_CHANGED` ile yenilenir.
- Sağ: `♥ Destek` (tıklanır, `settings.showSupport` kapalıyken yok) ve sürüm. "Veri · 1.234 NPC" kalkar (Ayarlar → Veri'de var).

### 3.4 Sayfa ayarı çekmecesi (A4)

> 3.0'da kaldırıldı (ADR-060): çekmeceyi kullanan üç sayfa (Silahlar, Hizmetler, Zindanlar) gitti; `Drawer` ve `UI.PageSettings` silindi.

- Yeni widget `Drawer`: içerik alanının sağından açılan, içerik boyunda, 300 px (`size.drawer`) panel. `bg.raised`, sol kenarda `border.strong`, gölge. Başlık + ✕, altında kaydırılan `SettingRows` kartları.
- ESC önce çekmeceyi kapatır (Flyout'un klavye kuralı), dışarı tıklama kapatır, sayfa değişince kapanır.
- Modülün `GetSettingsSchema()`'sı artık Ayarlar sayfasında değil, sayfa başlığındaki **⚙** düğmesiyle (`IconButton`, `Sayfa ayarları`) açılan çekmecede çizilir: Silahlar, Hizmetler, Zindanlar.
- Şema satırına `section` alanı eklenir (çekmecede overline). Hizmetler'in on kategori anahtarı `KATEGORİLER` bölümünde; kategori sütununun altındaki `Kategorileri düzenle` çekmeceyi o bölümle açar.
- Çekmecenin sonunda modülün hatırlatıcıları için bağlantı satırları (S1-B) ve `Bu modülü kapat` düğmesi.

### 3.5 Ayarlar (A5)

Sekmeler: **Genel** (Genel) · **Harita ve yol** (Harita, Waypoint) · **Modüller** · **Uyumluluk** · **Veri ve hakkında** (Veri, Hakkında). Son sekme `CraftBuddyDB.window.tabs.Settings`'te hatırlanır. Modül kartları buradan kalkar (A4).

## 4. Kart sayfaları

### 4.1 Özellik kartı (B1)

```
┌────────────────────────────────────────────────────────┐
│ [ikon 20]  Otomatik tamir (heading)              [●]   │
│            Satıcıyı açınca eşyaların tamir edilir       │  caption, text.secondary
│ ────────────────────────────────────────────────────── │
│ Para kaynağı                     [Önce lonca|…|Kendi]   │  sadece anahtar açıkken
└────────────────────────────────────────────────────────┘
```

- `SettingRows` grubu `icon` ve `descKey` | `desc()` alırsa **özellik kartı** olur: başlık `font.heading`, `text.primary`; altında tek satır açıklama; solda 20 px ikon.
- **Anahtarı kapalı özellik kartı katlanır:** satırları gizlenir, kart sadece başlıktır. Açılınca satırlar belirir. (`locked()` kartlar bugünkü gibi soluk kalır.)
- Anahtarsız gruplar (`GENEL` gibi) bugünkü overline kartı olarak kalır.
- Grup `section = "KEY"` alırsa `CardPage` o bölümün ilk kartının üstüne overline bölüm başlığı koyar.

### 4.2 Sabit başlık ve bölüm çipleri (B2)

- `CardPage` başlığı (ad, alt satır, çipler) kaydırma alanının dışında, yerinde kalır; içerik altında kayar, başlığın altında ince bir gölge.
- Sayfada iki veya daha çok bölüm varsa bölüm çipleri (`Segmented` görünümünde düğmeler): tıklanınca o bölüme kayar; kaydırdıkça görünen bölümün çipi seçili olur.
- Sağda List'teki ince kaydırma göstergesi (`Widgets.ScrollIndicator`, iki yerde ortak).

### 4.3 İki satırlık açıklama (B3)

- Ayarlar → Özellikler hücresinde açıklama en fazla iki satır, hücre de iki satır kadar yüksek (`FeaturesView.CappedHeight`; istemci gizlenen satırları da ölçüyordu, dar pencerede iki satır geniş boşluğun ortasında kalıyordu, kullanıcı raporu 2026-11-14). 480 px'ten dar alanda tek sütun.
- Ayar satırının açıklaması en fazla iki satır sarar (`SetMaxLines(2)`); satır yüksekliği ölçülen metinden: tek satır 44, iki satır 58. İki satıra sığmayan metin `…` ve hover'da tam hali.
- Sayfa genişliği değişince kart sayfası bir kez yeniden düzenlenir.

### 4.4 Uyarı bandı (B4)

- Yeni satır tipi `notice`: `warning.soft` zeminli, `warning` kenarlı, ⚠ ikonlu, iki satıra kadar metin, isteğe bağlı sağda düğme. Kartın başında durur.
- `CONV_OTHER_ADDON` kullanan bütün satırlar (Kolaylıklar, Görevler, Oyun çubukları, Tehdit, Bilgi çubuğu, Hasar sayıları) `notice` olur. Düğme: `CraftBuddy'de kapat` (o özelliğin anahtarını kapatır).

### 4.5 Bağlantı satırı (S1-B)

- Yeni satır tipi `link`: solda glif, ad ve durum (`Yem hatırlatıcısı · açık`), sağda accent `Hatırlatıcılar'da →`. Tıklanınca Hatırlatıcılar açılır ve o satır kısa süre parlar.
- Meslekler (yem) ve Kolaylıklar (satıcıda en iyi yiyecek, dayanıklılık, çanta) bu satırı kullanır.

## 5. Kayıtlar (ADR-047)

Çekirdek sayfalar modülleri doğrudan çağırmaz; modüller `OnEnable`'da kaydolur, `owner` ile kapanınca otomatik silinir.

### 5.1 `Services/Features.lua`: özellik anahtarları

```lua
ns.Services.Features:Register({
  id = "conveniences.repair", owner = "Conveniences", order = 10,
  labelKey = "CONV_REPAIR_TITLE", descKey = "CONV_REPAIR_DESC", icon = "hammer",
  page = "Conveniences",                       -- tıklanınca açılan sayfa (hub sekmesi de olabilir)
  get = function() return … end, set = function(on) … end,
})
Features:List() · Features:Get(id) · Features:Set(id, on) · Features:UnregisterOwner(owner)
```

Kullananlar: Genel bakış (ÖZELLİKLER), ilk kurulum hazır ayarı (C2), arama (A6).

### 5.2 `Services/Reminders.lua`: hatırlatıcılar

```lua
ns.Services.Reminders:Register({
  id = "services.durability", owner = "Services", section = "items", order = 10,
  labelKey = "SET_REMIND_DURABILITY", descKey = "SET_REMIND_DURABILITY_DESC", icon = "hammer",
  channel = "toast",                           -- "toast" | "screen" | "chat" (rozet)
  get = fn, set = fn,
  rows = { <SettingRows satırı>, … },          -- anahtar açıkken altında (eşik kaydırıcısı)
})
```

Bölümler: `items` (EŞYA VE SATICI), `professions` (MESLEKLER). (`level`, SEVİYE VE EĞİTİM, 3.0'da eğitmen hatırlatıcılarıyla kalktı.)

### 5.3 `Services/Overview.lua`: Genel bakış kartları

> 3.0'da kaldırıldı (ADR-060): yakındaki NPC'ler ve öneriler, kaldırılan modüllerden geliyordu.

```lua
ns.Services.Overview:RegisterNearby({ id, owner, order, labelKey | label(), icon, category, resolve = fn(ctx) -> result })
ns.Services.Overview:RegisterSuggestion({ id, owner, order, get = fn() -> { icon, title, subtitle, action } | nil })
```

## 6. Yeni sayfalar

### 6.1 Genel bakış (C1)

- `YAKININDA`: Hizmetler'in dört ana kategorisi + takip ettiğin diğerleri, en fazla 4 kutucuk: ikon, ad, mesafe + yön; ⌖ waypoint, tıklama Hizmetler'de o kategori.
- `SENİN İÇİN`: kayıtlı önerilerden dolu olanlar; ilki highlight kart (tek birincil düğme), diğerleri düz kart.
- `ÖZELLİKLER · 3/18 AÇIK`: 3 sütun kutucuk: ikon, ad, sayfa adı, anahtar. Tıklama sayfaya gider.
- Sayfa görünürken konum alır, kapanınca bırakır.

### 6.2 Hatırlatıcılar (A3, S1-B, S2-B)

- Sekme **Bildirimler**: `BİLDİRİM` kartı (süre kaydırıcısı, `Örnek göster`, yeri sıfırla; taşımak yerleşim modunda), sonra bölümlere göre hatırlatıcı satırları (ikon, ad, açıklama, kanal rozeti, anahtar; açıkken alt satırları).
- Sekme **Bufflar**: bugünkü Yetenekler sayfasının kartları.
- Bildirim süresi `modules.Services.reminders.duration`'dan `settings.toast.duration`'a taşınır (göç, ADR-049); bütün toast'lar onu kullanır.
- Toast'a sağ tık: `<hatırlatıcı adı>` başlığı, `Bu hatırlatıcıyı kapat`, `Hatırlatıcılar'ı aç` (satırı parlatır).

### 6.3 Ekran (A2)

- Sekmeler modül sırasıyla: Bilgi çubuğu, Tehdit, Hasar sayıları, Oyun çubukları. Sağ üstte `Yerleşim modu` (B6).
- Hub içindeki kart sayfası kendi başlığını çizmez, sadece alt satırını (`CardPage` gömülü mod).

## 7. İlk kurulum: ikinci adım (C2, ADR-048)

- Dil seçilince pencere kapanmaz, seçilen dilde ikinci adıma geçer: **Sade** · **Önerilen** (seçili gelir, `ÖNERİLEN` rozeti) · **Kendim seçeceğim**; `Geri`, `Başla`.
- Sade: hiçbir şey değişmez. Önerilen: `Data/Presets.lua` listesindeki özellikler `Features:Set(id, true)`. Kendim seçeceğim: ana pencere Genel bakış'ta açılır.
- ✕ hiçbir şeyi değiştirmez. Dil seçimi daha önce yapılmışsa (mevcut oyuncu, S6-A) pencere hiç görünmez.
- Önerilen: `conveniences.repair`, `conveniences.junk`, `quests.nameplates`, `infobar.bar`, `skills.buffs`, `combattext.styled`.

## 8. Yerleşim modu (B6)

- Açılış: Ekran sayfasının başlığındaki `Yerleşim modu` düğmesi, minimap butonunun sağ tık menüsünün (hızlı menü, `/craftbuddy menu`) son satırı, `/craftbuddy move`. Savaşta açılmaz (sohbete not); savaş başlayınca kapanır. Oyunun Düzen Modu'na dokunulmaz.
- `Movable:Declare(key, { labelKey, icon, default, size })` ile bildirilen her yer için (dosya yüklenirken): çerçeve görünüyorsa düzenlenir (`SetEditing`), görünmüyorsa adı ve glifi yazılı, accent kenarlı bir yer tutucu sürüklenir; bırakınca yer DB'ye yazılır, çerçeve varsa oraya taşınır. Sağ tık yer tutucuyu varsayılan yerine koyar. Izgara açıkken bırakılan çerçeve, merkezi ekranın merkezine göre 32 px ızgaraya oturacak şekilde `CENTER` noktasına bağlanır (`settings.layoutGrid`).
- Altta araç çubuğu: `Yerleşim modu · Sürükle: taşı · Sağ tık: sıfırla`, `Izgara` anahtarı (32 px ızgara, bırakınca oturur), `Hepsini sıfırla`, `Bitti` (accent). ESC de bitirir.
- Bildirilenler: bilgi çubuğu, yön oku, eksik bufflar, tehdit sayacı, toplama oturumu, bildirim.

## 9. Canlı önizleme (B5)

- Bilgi çubuğu sekmesinin başında `ÖNİZLEME` kartı (`Modules/InfoBar/Preview.lua`): açık öğeler çubuğun kendisi gibi, canlı değerleriyle (`Bar.Read`; sayfa görünürken saniyede bir); sürükleyerek sıralanır (bırakılan yer ince accent çizgiyle, `Logic.PlaceShown`: gizli öğeler yerinde kalır), tıklayınca kapanır; kapalılar altta `+ Çanta yeri` gibi ince kenarlı çipler, tıklayınca açılır. Çubuk kapalıyken kart soluk ve kilitli. `ÖĞELER` listesi (gamepad ve klavye için) kalır.
- Tehdit sekmesinin başında sayaç kapalıyken örnek verili sayaç (`ÖRNEK` rozeti; satır sayısı, genişlik ve satır yüksekliği ayarlara uyar; oyuncunun satırı uyarı rengiyle), açıkken `Sayaç açık · Savaşta görünür …` notu.

## 10. Arama (A6)

- En az 2 harf yazılınca (0,15 sn sonra) sonuç Flyout'u: `AYARLAR` (satır veya kart adı + sayfası; açıklamadaki kelimeler de sayılır), `SAYFALAR`. Her grupta en fazla 5; ↑↓ seçer (seçili satır hover gibi yanar), Enter açar, ESC önce listeyi kapatır, ikinci ESC kutuyu temizler. Sonuç yoksa `“x” için sonuç yok`.
- Dizin her aramada o anki dilde kurulur: kenar çubuğu sayfaları (`Sidebar.Pages()`) ve hub sekmeleri, Ayarlar sekmeleri ve grupları, Hatırlatıcılar (`RemindersPage.Groups()`), kart sayfası grupları (`M:GetSearchGroups()`), aynı adla listelenmemiş Features kayıtları. Sıralama: adın tamamı eşit > başında > bir kelimenin başında > içinde > her kelime adda veya açıklamada (`Search.Pure.Score`).
- Eşleşme büyük/küçük harfe ve Türkçe harflere duyarsız (`Search.Pure.Fold`: `ı = i`, `ş = s`, `ğ = g` …): `tamır`, `TAMİR`, `tamir` aynı sonucu verir.
- Bir ayara gidince sayfa (gerekirse sekme) açılır, satır kaydırılarak görünür olur ve 1,2 sn accent ile parlar.
- `/craftbuddy search <metin>` (`/craftbuddy ara`) pencereyi açıp kutuya yazar.

## 11. Ad değişiklikleri (C4)

| Bugün (TR / EN) | Yeni (TR / EN) |
|---|---|
| Yetenekler / Skills | Bufflar / Buffs (Hatırlatıcılar'ın sekmesi) |
| Arayüz / Interface | Oyun çubukları / Game bars |
| Kolaylıklar / Helpers (kenar) · Conveniences (başlık) | Kolaylıklar / Conveniences |
| Savaş Yazısı / Combat Text | Hasar sayıları / Damage numbers |

Modül kimlikleri (`Skills`, `Interface`, `CombatText`) ve DB yolları değişmez.

## 12. Göç ve uyumluluk

- Ayarların hiçbiri sıfırlanmaz. Tek göç: bildirim süresi (§6.2).
- Kayıtlı `window.page` bir hub modülüyse hub o sekmeyle açılır.
- Yeni global yok; yeni frame adı sadece `CraftBuddyLayoutBar` (ESC için `UISpecialFrames`).

## 13. Kabul kriterleri

- Kenar çubuğu 11 öğe (Genel bakış + 9 + Ayarlar), pencere 520 px'te hiçbir şey üst üste binmez; modül sayısı en küçük yüksekliği değiştirmez.
- Ekran ve Hatırlatıcılar sekmeleri modül açılıp kapandıkça gelir gider; eski sayfa kimlikleri hub'ı doğru sekmede açar.
- Kapalı özellik kartı sadece başlık; açınca satırlar; Kolaylıklar varsayılan durumda eskisinin yarısı kadar uzun.
- Açıklamalar iki satıra kadar kesilmeden okunur; TR, EN ve uzun metin testinde taşma yok.
- Hatırlatıcıların hepsi tek sayfada; modül sayfalarında bağlantı satırı; toast sağ tık menüsünden kapatılır.
- Ayarlar'da modül kartı yok; Ayarlar beş sekme.
- Genel bakış oturumun ilk açılışında; özellik anahtarları çalışır.
- İlk kurulumda Önerilen altı özelliği açar; Sade hiçbir şeyi değiştirmez; mevcut kurulumda pencere çıkmaz.
- Yerleşim modunda altı yer sürüklenir, ızgaraya oturur, sıfırlanır; savaşta kapanır.
- Bilgi çubuğu önizlemesinde sürükle-bırak sırayı değiştirir, tıklama aç/kapat yapar.
- "tamir" araması ayarı ve sayfayı bulur; seçilen satır parlar.
- `lua5.1 tests/run.lua` yeşil, `locale_spec` paritesi tam.

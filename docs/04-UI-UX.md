# 04 · UI/UX Tasarım Sistemi

> Görsel hedef: [ui-mockup.html](ui-mockup.html). Bir ekran yazmadan önce mockup'ı aç; boşluk, renk ve hiyerarşi oradaki gibi olmalı.
> Kod tarafı kuralları için `craftbuddy-ui` skill'ini yükle.

## 1. Tasarım ilkeleri

1. **Önce oyunun kendi yüzeyleri.** Sık yapılan işler (otomasyonları açıp kapamak, yerleşim modu) pencere açmadan minimap butonunun sağ tık menüsünden yapılır (§4.1). Ana pencere derinlemesine bakış ve ayarlar içindir.
2. **Sakin arayüz.** Koyu, nötr zemin; tek bir vurgu rengi (amber). Renk sadece anlam taşıyorsa kullanılır.
3. **Hiyerarşi tipografiyle kurulur,** kutularla değil. Kenarlıklar ince ve az, gruplar boşlukla ayrılır.
4. **Her satır tek bakışta okunur:** *ne* (ikon + isim), *kim/nerede* (ikincil satır), *ne kadar uzak* (sağda mesafe + yön oku).
5. **Bağlam > seçenek.** Kullanıcıya sorulacak soruyu azalt. Class, fraksiyon, seviye ve bilinen yetenekler otomatik okunur.
6. **Sessiz hata.** Konum yoksa, veri yoksa, API eksikse kullanıcı kırmızı hata değil, nazik bir boş durum görür.
7. **Tutarlılık > yaratıcılık.** Yeni bir modül yeni bir görsel dil icat etmez; widget kitini kullanır.

## 2. Token'lar (`UI/Theme.lua`)

### 2.0 Temalar: Modern ve Klasik (ADR-081)

İki tema var; `settings.theme`, ilk kurulumun ikinci adımı, Ayarlar → Genel → **Tema** ve `/craftbuddy theme modern|classic` ile seçilir, `/reload` olmadan anında uygulanır.

- **Modern** (varsayılan): bu bölümün token'ları, CraftBuddy'nin kendi koyu, yuvarlak köşeli görünümü (`ui-mockup-v4.html`).
- **Klasik:** oyunun kendi görünümü. Her yüzey Forever'ın aynı işi gören şablonunun dokusuyla çizilir (`UI/Widgets/Skin.lua`); hiçbir resim CraftBuddy'nin değildir.

| Yüzey / bileşen | Modern | Klasik (oyunun şablonu) |
|---|---|---|
| Ana pencere | `Panel(window)`, yuvarlak 14 | `DefaultPanelTemplate`: metal nine-slice `ButtonFrameTemplateNoPortrait`, `UI-Background-Rock`, başlık şeridinde altın "CraftBuddy", `RedButton-Exit` 28 px; kenar çubuğu ve sayfa alanı şeridin altında (`Skin.WINDOW`) |
| Diyalog (ilk kurulum, kopyalama) | `Panel(window)` | `DialogBorderDarkTemplate` (`Dialog` nine-slice, `UI-DialogBox-Background-Dark`) |
| Yüzer paneller (Nav Pill, bilgi çubuğu, rehber, oturum, rota kartı) | `Panel(window)` | `TooltipDefaultLayout`, merkez `TOOLTIP_DEFAULT_BACKGROUND_COLOR` |
| Kart, kenar çubuğu, metin alanı | `bg.raised` + kenar | `InsetFrameTemplate` (`UI-Background-Marble` + iç kenar) |
| Flyout / menü | `bg.raised` | `common-dropdown-bg` (MenuStyle1) |
| Button (her varyant) | dolgu + kenar | `UIPanelButtonTemplate` (`UI-Panel-Button-Up/Down/Disabled/Highlight`, 22 px); 32 px ve üstü `128-RedButton` |
| Toggle | 28 × 16 anahtar | `UICheckButtonTemplate` onay kutusu, 26 × 26 |
| Segmented | kuyu + seçili hap | her seçenek kırmızı düğme, seçili olan basılı ve beyaz |
| Dropdown | dolgu + chevron | `WowStyle1DropdownTemplate` (`common-dropdown-textholder` + `common-dropdown-a-button*`) |
| Slider | ince ray + nokta | `UISliderTemplate` (`SliderBar` nine-slice, `UI-SliderBar-Button-Horizontal`) |
| SearchBox | dolgu + kenar | `InputBoxTemplate` (`common-search-border-*`) |
| NumberBox | dolgu + kenar | `InputBoxTemplate` (SearchBox gibi); oklar oyunun renklerinde glif |
| Kenar çubuğu seçimi | `bg.selected` + accent çubuk | Ayarlar kategori listesi: `Options_List_Active` / `Options_List_Hover` |
| Oyun ikonu | yuvarlak köşe maskesi | kare (oyundaki gibi) |

**Renkler (klasik palet):** Forever'ın `GlobalColor` tablosundan: `text.heading` = `NORMAL_FONT_COLOR` #FFD200, `text.primary` = beyaz, `text.secondary` = `VERY_LIGHT_GRAY_COLOR` #E5E5E5, `text.muted` = `LIGHTGRAY_FONT_COLOR` #999999, `success` #19FF19, `warning` #FF8040, `danger` #FF2020; dolgular kayanın üstünde koyu kuyu (`bg.raised` siyah %40), kahverengi karo (`bg.selected` #33281A), altın-kahve çizgiler. Eşya kaliteleri, meslek ve rota renkleri iki temada aynı. Her iki palet aynı token'lara sahiptir (`tests/themes_spec.lua`).

**Altın yazı kuralı (`Theme.textToken`):** klasik temada başlık fontları (`title`, `heading`, `strong`, `overline`, `wordmark`) hangi metin token'ı verilirse verilsin altın; kontrol fontları (`label`, `button`) normalde altın, üzerine gelince ve seçilince beyaz (GameFontNormal → GameFontHighlight). Widget'lar rol token'ını vermeye devam eder; renk temadan çözülür.

**Fontlar:** klasik temada İngilizce `Fonts\FRIZQT__.TTF`, oyunun font nesnelerinin boyutlarıyla (`display` 24, `title` 16, `heading` 14, gövde ve kontroller 12, `caption`/`overline` 10) ve 1 px siyah gölgeyle. FRIZQT `ğ Ğ ş Ş İ` çizemez (V27, ADR-014): Türkçede `ARIALN` bir boy büyük. `numeric` her dilde ARIALN.

**Kodda:** `Theme.Use(name)` paleti ve font nesnelerini değiştirir; `Theme.Set(name)` kaydeder, `CRAFTBUDDY_THEME_CHANGED` sonra `CRAFTBUDDY_LANGUAGE_CHANGED` (aynı dil) gönderir. `Widgets.Paint`/`TextColor` bölgeleri zayıf bir kayıtta tutar ve `Widgets.RepaintAll` yeniden boyar; `Widgets.Surface` yüzeyleri `ResurfaceAll` ile yeniden çizilir; görünümü renkten fazlası olan widget'lar `Widgets.FollowTheme(widget, "Paint")` ile kaydolur. Bir yüzeye klasik görünüm: `frame.skinKind = "window" | "dialog" | "tooltip" | "menu" | "inset" | "input"` (veya `Panel:Create(…, { classic = … })`); sadece modern görünümde olan parçalar `frame.skinModernOnly`.

### 2.1 Renkler

| Token | Hex | RGBA (0–1) | Kullanım |
|---|---|---|---|
| `bg.window` | `#0F1115` | 0.059, 0.067, 0.082, **0.96** | Pencere zemini |
| `bg.sidebar` | `#13161B` | 0.075, 0.086, 0.106, 1 | Sidebar |
| `bg.raised` | `#181B22` | 0.094, 0.106, 0.133, 1 | Kart, flyout, satır grubu |
| `bg.hover` | `#1F232C` | 0.122, 0.137, 0.173, 1 | Hover |
| `bg.selected` | `#262B36` | 0.149, 0.169, 0.212, 1 | Seçili sidebar öğesi, aktif segment |
| `border.subtle` | `#FFFFFF` @ 6% | 1, 1, 1, 0.06 | Ayırıcılar, kart kenarı |
| `border.strong` | `#FFFFFF` @ 12% | 1, 1, 1, 0.12 | Pencere kenarı, odak |
| `text.primary` | `#ECEEF2` | 0.925, 0.933, 0.949, 1 | Başlık, isim |
| `text.secondary` | `#A3A9B5` | 0.639, 0.663, 0.710, 1 | İkincil satır |
| `text.muted` | `#6B7280` | 0.420, 0.447, 0.502, 1 | Bölüm başlığı, ipucu, kilitli |
| `accent` | `#E8A84A` | 0.910, 0.659, 0.290, 1 | Marka, seçili gösterge, birincil buton |
| `accent.soft` | `#E8A84A` @ 14% | 0.910, 0.659, 0.290, 0.14 | Akıllı kart zemini, "EN YAKIN" rozeti zemini |
| `success` | `#5FC48A` | 0.373, 0.769, 0.541, 1 | "Konum canlı", karşılanabilir maliyet |
| `warning` | `#E8C25A` | 0.910, 0.761, 0.353, 1 | Kilit sebebi |
| `danger` | `#E26D5C` | 0.886, 0.427, 0.361, 1 | Karşılanamaz maliyet, sıfırla butonu |
| `success.soft`, `warning.soft`, `danger.soft` | renk @ 14% | | Rozet zeminleri |
| `text.onAccent` | `#1A1206` | 0.102, 0.071, 0.024, 1 | Accent ve danger zeminli butonların metni, açık toggle'ın düğmesi |
| `state.hover` | `#FFFFFF` @ 8% | 1, 1, 1, 0.08 | Dolu kontrollerde hover katmanı |
| `state.pressed` | `#000000` @ 16% | 0, 0, 0, 0.16 | Dolu kontrollerde basılı katmanı |
| `accent.rim` | `#E8A84A` @ 28% | 0.910, 0.659, 0.290, 0.28 | Vurgulu kartın (highlight) kenarı |
| `warning.rim` | `#E8C25A` @ 28% | 0.910, 0.761, 0.353, 0.28 | Uyarı bandının kenarı (`notice` satırı, P23-5) |
| `icon.rim` | `#000000` @ 60% | 0, 0, 0, 0.6 | Oyun ikonlarının 1 px çerçevesi |
| `icon.scrim` | `#000000` @ 50% | 0, 0, 0, 0.5 | Kilitli satırda ikonun üstündeki karartma (kilit simgesinin altında) |
| `icon.unusable` | `#FF1A1A` | 1, 0.1, 0.1, 1 | Karakterin henüz kullanamadığı eşyanın ikonu (oyunun çantadaki kırmızı ikonu; `IconTile:SetUnusable`) |
| `shadow` | `#000000` @ 40% | 0, 0, 0, 0.4 | Flyout gölgesi (aşağı kaymış, yuvarlak) |
| `faction.alliance` | `#4A7FD6` | | Küçük fraksiyon etiketi |
| `faction.horde` | `#C8433A` | | Küçük fraksiyon etiketi |
| `quest.kill` | `#E8C25A` | | Nameplate görev işareti: öldürme hedefi (P12, 15) |
| `quest.loot` | `#7BC47F` | | Nameplate görev işareti: yağma hedefi (P12, 15) |
| `quest.tint` | `#FFA64D` | | Görev hedefinin can barı, açık turuncu; sadece Blizzard nameplate'lerinde ve oyuncu açarsa (P13, ADR-024) |
| `skin.ready` / `skin.glow` | `#FFCE78` / `#FFB04D` | | Deri yüzülebilir ceset işareti: post ve kıvılcımlar / altındaki ışık (P31, 24) |
| `skin.low` | `#9EA3AD` | | Aynı işaret, becerin yetmiyorsa: soluk gri, hareketsiz (P31) |
| `beacon.shadow` | `#000000` @ 70% | | Nameplate işaretinin glifinin 1 px gölgesi; dünyanın önünde okunur kalsın (P31) |
| `gear.up` | `#5FD95F` | | Gear advisor: yükseltme yüzdesi ve çanta/satıcı/ödül oku (P15) |
| `gear.down` | `#E26D5C` | | Gear advisor: düşüş yüzdesi (P15) |
| `meter.mob` | `#6B7280` | | Tehdit sayacı, Diğer yaratıklar: bir tankın tuttuğu yaratığın barı (P15b, ADR-029). Gevşek yaratık `warning`, oyuncuya dönen `danger` |
| `sct.hit` / `sct.spell` / `sct.heal` / `sct.hurt` | `#FFFFFF` / `#FFE333` / `#4DF24D` / `#FF4D40` | | Savaş Yazısı önizlemesi: oyunun kendi renkleri (vuruş, büyü, iyileşme, alınan hasar; P19, 23). Sadece önizlemede |
| `sct.stage` | `#0A0B0E` @ 90% | | Savaş Yazısı önizlemesinin koyu sahnesi (sayıların arkasındaki dünya) |

> Renk asla tek başına anlam taşımaz. Her anlam ayrıca bir ikon veya metinle de verilir.

### 2.2 Tipografi

Paketlenen font: **Inter** (SIL OFL 1.1). Tüm Türkçe karakterleri destekler. Yüklenemezse `Fonts\ARIALN.TTF` (V28). **`FRIZQT__` ve `GameFont*` objeleri Türkçe `ğ ş İ` çizmez (V27), CraftBuddy metninde kullanılmaz** (ADR-014).

| Token | Ağırlık | Boyut | Kullanım |
|---|---|---|---|
| `font.title` | SemiBold | 15 | Sayfa başlığı |
| `font.heading` | SemiBold | 13 | Satır başlığı (NPC/silah adı), kart başlığı |
| `font.body` | Regular | 12 | Genel metin, ikincil satır |
| `font.caption` | Regular | 11 | Footer, ipucu, koordinat |
| `font.overline` | SemiBold | 10 | BÜYÜK HARF bölüm başlıkları (`text.muted`) |
| `font.numeric` | Medium | 12 | Mesafe, maliyet |
| `font.wordmark` | SemiBold | 14 | Header'daki "CraftBuddy" |
| `font.button` | SemiBold | 12 | Buton metni |
| `font.label` | Medium | 12 | Segmented seçenekleri |
| `font.strong` | SemiBold | 12 | Ayar satırı başlığı |

- Gölge: `(0, -1)`, siyah, alpha 0.5. Outline yok.
- Bölüm başlıkları BÜYÜK HARF yazılır. **Büyük harf dönüşümü** için `Util.Upper(s)` kullan: Türkçe'de `i→İ`, `ı→I` kuralını uygular, İngilizce'de `string.upper`. Lua'nın `string.upper`'ı Türkçe karakterleri bozar.
- Uzun metinler tek satırda `…` ile kesilir. Kesilen metnin tamamı tooltip'te görünür.

### 2.3 Boşluk, boyut, yarıçap

- **4 px grid.** Boşluk token'ları: `space.1=4`, `space.2=8`, `space.3=12`, `space.4=16`, `space.6=24`.
- Yarıçap: `radius.window=10`, `radius.card=8`, `radius.control=6`, `radius.badge=4`. 9-slice texture ile (`Media/Textures/rounded-8.tga` + `SetTextureSliceMargins`). V18 başarısızsa köşeler düz çizilir; tasarım yine çalışmalı.
- İkon boyutları: 16 (satır içi), 20 (kategori), 28 (liste satırı), 36 (akıllı kart).

| Ölçü | Değer |
|---|---|
| Pencere varsayılan | 720 × 520 |
| Pencere min / max | 560 × 380 / 960 × 720 (sağ alt köşeden yeniden boyutlandırılır). 2.0'dan beri kenar çubuğunun listesi kendi içinde kayar; modül sayısı en küçük yüksekliği değiştirmez (P23-7) |
| Header yüksekliği | 40 |
| Footer yüksekliği | 24 |
| Sidebar genişliği | 168 |
| Sidebar öğesi | 32 yükseklik |
| Liste satırı | 44 (iki satırlı), 32 (kompakt) |
| İçerik iç boşluğu | 16 |
| Kontrol (buton) yüksekliği | 28 |
| IconButton | 24 × 24, ikon 16 |
| Toggle | 28 × 16, düğme 10 (kenardan 2 px) |
| Rozet yüksekliği | 16 |
| Liste bölüm başlığı satırı | 24 |
| Liste satırları arası | 2 |
| Yön oku | 12 (satır, kart), 16 (büyük), 24 (HUD: Nav Pill) |
| Nav Pill | 260 × 36 (ikinci satırın en uzun hali `Other continent · Eastern Kingdoms` sığar) |
| Rota adımı (Nav Pill, rota kartı) | glif 18 (`routeGlyph`), kart 300 genişlik (`routeCard`), adım satırı 30 (`routeStep`), işaret 17 (`routeMark`) |
| EmptyState genişliği | 300 |
| Flyout | 240 genişlik, 6 iç boşluk; öğe 28, başlık 24, ayırıcı 9 |
| Segmented | 28 yükseklik (kuyu), seçenek 24, seçenek yan boşluğu 10, kuyu iç boşluğu ve aralık 2; işaret: renk noktası 8 (`segmentDot`), glif 12 (`segmentGlyph`), metne 4 |
| Dropdown | 28 yükseklik, en az 160 genişlik (en uzun seçeneğe göre büyür) |
| Slider | ray 160 × 4, düğme 12 |
| Ayar satırı | 40 (açıklamasız), 44 (tek satır açıklama), açıklama iki satıra sararsa ölçülen metin kadar uzar (P23-4) |
| Başlıktaki arama kutusu | 220 (`search`), dar pencerede en az 140 (`searchMin`); sonuç listesi 360 (P23-17) |
| İlk kurulum, ikinci adım | 420 genişlik (`welcomePresets`) (P23-14) |
| Savaş Yazısı önizlemesi (23) | sahne 112 (`sctStage`), sayı 24 (`sctNumber`), kritik 34 (`sctCrit`); konturlu, etkin fontla |
| Oturum penceresi (24) | 248 genişlik (`sessionWidth`), başlık 24 (`sessionHeader`), eşya ikonu 22 (`sessionItem`) |
| Beceri rehberi (24) | 280 genişlik (`guideWidth`), satır 32 (`rowCompact`); tarif renkleri `skill.optimal`, `skill.medium`, `skill.easy`, `skill.trivial` (oyunun meslek penceresindeki renkler) |
| Uçuş süreleri penceresi (22) | 260 genişlik (`flightWidth`), en fazla 15 satır (`flightRows`), satır 32 (`rowCompact`); ölçülen süre `text.primary`, tahmin `text.secondary` ve `~` |
| Nameplate işareti (§4.2b, 24) | ışık 64 (`beaconGlow`), glif 20 (`beaconGlyph`), kıvılcım 8 (`beaconSpark`), kıvılcımların merkeze uzaklığı 18 (`beaconSparkReach`), nameplate'in ortasından 34 aşağıda (`beaconDrop`) |

- Saydamlık: devre dışı `0.4`, kilitli satır `0.55`, soluk (diğer adaylar) `0.5` (`Theme.alpha`).
- P6-4 dokuları: `arrow` (yön oku, yukarı bakar, `SetRotation` ile döner), `waypoint` (⌖), `compass` (konum durumları), `icon-mask` (oyun ikonlarının köşelerini yuvarlar; maske yoksa ikon köşeli kalır, V36).
- P31 dokuları: `pelt` (gerilmiş bir post: dört bacak ve kuyruk, deri yüzme glifi), `glow` (yumuşak yuvarlak ışık; keskin bir şekil değil, merkezden kenara Gauss gibi sönen bir kapsama, `ADD` karışımla kullanılır).
- P23 glifleri: `bell` (Hatırlatıcılar), `monitor` (Ekran), `hammer` (tamir), `food`, `chat`, `sound`, `move` (yerleşim modu), `alert` (uyarı bandı), `next` (bağlantı satırının oku). Hepsi `tools/textures/textures.lua`'dan üretilir.
- Her yarıçap token'ının kendi 9-slice dokusu var: `rounded-4`, `rounded-6`, `rounded-8`, `rounded-10` (32 px, kenar boşluğu = yarıçap). Kenar çizgisi, 1 px içeriden çizilen zeminin altındaki aynı şekilli ikinci dokudur.

### 2.4 Hareket

| Ne | Nasıl | Süre |
|---|---|---|
| Pencere açılışı | alpha 0→1, scale 0.98→1 | 120 ms, ease-out |
| Sayfa geçişi | çapraz geçiş (alpha) | 100 ms |
| Flyout açılışı | alpha 0→1, x +6→0 | 120 ms |
| Nav Pill | görünürken alpha 0→1; `Vardın` 1,5 sn durduktan sonra alpha 1→0 | 200 ms |
| Nameplate işareti (§4.2b) | ışık alpha 0,4↔0,85 nefes alır (BOUNCE, in-out); kıvılcımlar sırayla: alpha 0→1 ve scale 0,4→1 (%40), alpha 1→0 (%60), sonra aynı süre dinlenme; başlangıçları 0, 0,9, 1,8 kat kaydırılmış | ışık 1,4 sn yön başına (`beaconPulse`), kıvılcım 0,9 sn (`beaconTwinkle`) |

Animasyonlar `AnimationGroup` ile yapılır, `OnUpdate` ile değil. Ayarlarda "Animasyonları azalt" kapalıysa hepsi anında olur.

### 2.4b Kodda (`UI/Theme.lua`, P6-2)

- `Theme.color(token)` → r, g, b, a · `Theme.colorHex` · `Theme.wrap(token, metin)` · `Theme.classColor(class)` · `Theme.categoryColor(kategori)`.
- `Theme.font("heading")` (veya `"font.heading"`) → `CraftBuddyFontHeading` vb.; bir kez oluşturulur, gölge `(0, -1)` siyah %50, renk `text.primary`. Inter yüklenemezse (V28) aynı obje ARIALN ile bir punto büyük kurulur; `Theme.UsesFallbackFont()` bunu söyler.
- `Theme.space[n]`, `Theme.radius.*`, `Theme.icon.inline|category|row|card`, `Theme.size.*` (pencere, header, footer, sidebar, satır, iç boşluk), `Theme.motion.*` süreleri; `Theme.motion.enabled` "Animasyonları azalt" (`settings.reduceMotion`) **açıkken** `false` olur ve animasyonlar anında olur.
- Blizzard'ın çizdiği yüzeylerdeki CraftBuddy satırları (hızlı menü ve diğer bağlam menüleri, `CraftBuddyTooltip`) `Theme.turkishFontFor(fs)` ile kaynak font objesinin Inter kopyasını alır (aynı boyut); Inter yoksa ARIALN bir punto büyük.

### 2.5 Ses

- Pencere aç/kapat: `SOUNDKIT.IG_MAINMENU_OPEN` / `IG_MAINMENU_CLOSE`.
- Waypoint kuruldu: `SOUNDKIT.MAP_PING`.
- Diğer tıklamalar sessiz. Ayarlardan tümü kapatılabilir.

## 3. Bileşen kiti (`UI/Widgets/`)

Her bileşen bir **mixin** + fabrika fonksiyonudur: `ns.UI.Button:Create(parent, opts)`. Bileşenler token dışında renk bilmez.

| Bileşen | Varyantlar / durumlar | Not |
|---|---|---|
| `Panel` | window, raised, flat | 9-slice zemin + 1 px kenar |
| `Button` | primary (accent zemin, koyu metin), secondary (raised zemin), ghost (zeminsiz), danger | normal / hover / pressed / disabled. Yükseklik 28 |
| `IconButton` | 24 × 24, ikon 16 | Tooltip zorunlu |
| `Toggle` | açık / kapalı / disabled | 28 × 16 anahtar. Açıkken accent |
| `Segmented` | 2–4 segment (işaretli seçeneklerle 5: beceri rehberinin sekmeleri, P35) | Aktif segment `bg.selected` |
| `Badge` | neutral, accent, success, warning, danger | Yükseklik 16, `font.overline` |
| `SectionHeader` | sayaçlı, katlanabilir | `ÖZELLİKLER · 3/19 AÇIK` |
| `Card` | default, highlight (accent.soft); başlıkta isteğe bağlı kontrol (`SetHeaderControl`, P11-4); özellik başlığı (`{ titleKey, icon }`: 20 px ikon, `font.heading` ad, iki satıra kadar açıklama, çizgi; `SetDescription`, `SetHeaderIcon`, P23-2) | Akıllı öneri kartı; ayar kartı (`SettingRows`); özellik kartı |
| `Flyout` | sağa açılır panel | Dışına tıklanınca ve ESC ile kapanır. Öğe `selected = true` ise hover gibi yanar (aramanın ↑ ↓ seçimi, P23-17) |
| `Dropdown` | CraftBuddy stili seçici | Ayarlar sayfasında |
| `Slider` | ölçek ayarı | |
| `TextArea` | salt okunur / düzenlenebilir | Kaydırmalı çok satırlı metin kutusu. Dışa aktarma penceresinde |
| `ItemDropList` | boş, dolu, eşya yükleniyor; kutu imleçte eşyayla üzerindeyken vurgulu | Çantadan sürüklenen eşyaların listesi: bırakma kutusu + satır başına ikon, kalite renginde ad, ✕ (P11-5). Kolaylıklar sayfasında |
| `EmptyState` | ikon + başlık + açıklama + opsiyonel buton | |
| `Toast` | ikon + başlık + 1–2 satır + opsiyonel eylem; kendiliğinden gider, imleç üstündeyken bekler | Ekranda kısa not (P14-2): eğitmen, meslek, dayanıklılık, çanta hatırlatmaları. Tek seferde bir tane; `window` paneli, 300 px (`size.toastWidth`), `HIGH` katmanı, sürüklenir (`settings.toastPlace`), × kapatır. Ticker yok, toast başına bir `C_Timer`. Galeride Kontroller → "Bildirim göster" |
| `DirectionArrow` | 12 / 16 px | Oyuncu yönüne göre döner (`SetRotation`) |
| `Tabs` | normal / hover / seçili; sayaç pill'i | Metin + sayaç, seçilinin altında 2 px accent çizgi, sekmeler arası 24 px, yükseklik 36 (`size.tabs`). Hub sayfalarında ve Ayarlar'da. Galeride Kontroller |
| `SearchBox` | boş (soluk ipucu), yazılı (✕ temizle), odakta (accent kenar) | Büyüteç + tek satır EditBox, 28 yükseklik, 220 genişlik (`size.search`); yazınca 0,15 sn sonra `onChange`, Enter klavyeyi bırakır, ESC önce temizler. Kancalar (P23-17): `onArrow(key)`, `onEnter() -> true`, `onEscape() -> true`, `onFocus()`. Zindan Rehberi'nde (P16-5) ve pencere başlığında. Galeride Kontroller |
| `NumberBox` | normal, odakta (accent kenar); oklu ya da oksuz | Tam sayı kutusu, 48 × 28 (`NumberBox.WIDTH`, `size.control`); oklu: ◀ [12] ▶ (tık ±1, Shift + tık ±10), tekerlek de adım atar. Enter veya başka yere tık yazılanı alır, ESC ve geçersiz yazı eskisini geri getirir; `min` … `max` dışına çıkmaz. `onChange(n)` sadece oyuncunun değişikliğinde. Kuyruğa ekle düğmesinin sayacı (oklu) ve Kuyruk sekmesi satırlarının adedi (oksuz). Galeride Kontroller |
| `Tooltip` | CraftBuddy'nin kendi `CraftBuddyTooltip`'i (`GameTooltipTemplate`) | Ortak `GameTooltip` kullanılmaz; tooltip addonlarıyla karışmaz (12 §2). Satır formatı: bkz. 6 |

### 3.0 Kodda (P6-3)

- `UI/Widgets/Base.lua`: `Widgets.Surface` (zemin + 1 px kenar), `RoundedTexture`, `Paint` / `TextColor` (token'la boyar ve bölgede `craftbuddyToken` olarak saklar), `Line` (piksel kesin 1 px), `FollowLanguage` (dil değişince metne göre genişliği yeniden ölçer).
- `Panel:Create(parent, { variant })` · `Button:Create(parent, { variant, textKey | text, onClick, width, icon, disabled })` + `SetEnabled`, `SetTextKey`, `SetLabel` · `IconButton:Create(parent, { icon, tooltipKey, onClick })` (tooltip zorunlu, `CraftBuddyTooltip`) · `Toggle:Create(parent, { get, set, labelKey })` + `Refresh` · `Badge:Create(parent, { variant, textKey | text })` + `SetTextKey`, `SetLabel` · `SectionHeader:Create(parent, { textKey, count, collapsible, collapsed, onToggle })` + `SetCount`, `SetCollapsed`.
- Buton, rozet ve toggle genişliği metinden ölçülür (Türkçe daha uzun); dil değişince yeniden ölçülür. Sabit genişlik yerine `width` en az genişliktir.

### 3.0b Kodda (P6-4)

- `DirectionArrow:Create(parent, { size = "large" })` + `SetBearing(radyan)`: Geo yönünü (kuzey 0, saat yönünün tersine) oyuncunun baktığı yöne göre çevirir, yani yukarı = tam önün. Yön bilinmiyorsa (zindan) ok gizlenir. Tek bir ortak sürücü, sadece ekranda yönü olan bir ok varken ve yön değiştiğinde okları döndürür.
- `Card:Create(parent, { variant, overlineKey })` + `Bind({ icon, title, subtitle, distance, bearing, otherContinent, action })`: yüksekliği içerikten gelir (overline'lı ve butonlu kart 92 px). `card.body` özel içerik için.
- `EmptyState:Create(parent, { variant, icon, titleKey, bodyKey, action })` + `Set(opts)`: 36 px renkli daire + glif, başlık, kaydırmalı açıklama, opsiyonel buton; yükseklik içerikten. §5'teki mesajlar `EMPTY_*` anahtarlarında.

### 3.0c Kodda (P6-5)

- `Flyout:Create({ width, parent, onClose, build })` + `SetItems(items)`, `Open(anchor, { side = "RIGHT" | "LEFT" | "BOTTOM", bounds })`, `Toggle`, `Close`, `IsOpen`. Öğeler: `{ isHeader, textKey }`, `{ text | textKey, icon, rightText, checked, disabled, tooltip, onClick }`, `{ isSeparator = true }`. UIParent'a bağlıdır, açılırken çapasının ölçeğini alır (ölçeklenmiş pencereyle aynı boyda). Aynı anda tek flyout açık. Kapanır: ESC (sadece flyout; savaş dışında klavyeyi alır, V37), dışına tıklama (`GLOBAL_MOUSE_DOWN`), seçim, çapanın gizlenmesi. Pencerenin altına taşacaksa yukarı kayar; `BOTTOM` aşağıda yer yoksa yukarı açılır.
- `Segmented:Create(parent, { options, get, set })` + `Refresh`, `SetOptionEnabled(value, enabled, tooltip)`: devre dışı seçenek soluk, seçilemez, tooltip'te sebebini söyler. Bir seçenek bir işaretle başlayabilir (P35): `dot` (renk token'ı, 8 px nokta) ya da `icon` + `iconColor` (Theme glifi); metni kısa (bir sayı) ya da boş olabilir, ne olduğunu `tooltip` söyler. `SetOptionText(value, text)` / `SetOptionTexts({ [value] = text })` seçeneğin kendi metnini (sayısını) yazar ve bir kez yerleştirir. Galeride `segmented ●`.
- `Dropdown:Create(parent, { options, get, set, width, bounds })` + `Refresh`, `SetOptions`, `SetEnabled`, `SetOptionEnabled(value, enabled, tooltip)` (Segmented ile aynı): seçenekler Flyout'ta (`BOTTOM`), seçili olan accent ve tikli. 4'ten fazla seçenek segmented yerine dropdown olur. Blizzard menüsü değil, çünkü onun fontu `ğ ş İ` çizmez (ADR-014).
- `Slider:Create(parent, { min, max, step, get, set, format })` + `Refresh`, `SetEnabled`: değer adıma oturur; etiket sürüklerken canlı, değer bırakınca kaydedilir (ölçek ayarı pencereyi imlecin altında büyütüp küçültmez). `Slider.Percent`: `100%` / `%100`.
- Tooltip yardımcısı: `Tooltip:Attach(frame, kaynak, anchor)` (kaynak: locale anahtarı, satır tablosu veya fonksiyon; her hover'da okunur, dil hep güncel), `Tooltip:HideFor(owner)`, `Tooltip.Simple(başlıkKey, açıklamaKey)`. Satırlarda `{ spacer = true }` (gruplar arası boş satır) ve `right = "…"` (iki sütun). Devre dışı butonlar da tooltip gösterir (`SetMotionScriptsWhileDisabled`).

### 3.0e Kodda (P9-3)

- `TextArea:Create(parent, { readOnly, font = "caption", color = "text.secondary", onEscape })` + `SetText` (başa kaydırır), `GetText`, `SelectAll`, `ScrollTo`: `bg.raised` zemin, `border.subtle` kenar, `radius.control`. İçinde çok satırlı bir EditBox bir ScrollFrame'de; fare tekerleği 3 satır kaydırır, imleç hep görünür kalır, sağda List'teki gibi ince kaydırma göstergesi. Salt okunurken odakla her şey seçilir, yazılan geri alınır. ESC klavyeyi bırakır ve `onEscape`'i çağırır. Galeride Kontroller bölümünün sonunda.

### 3.0f Kodda (P11-5)

- `ItemDropList:Create(parent, { dropKey, emptyKey, onDrop(itemID, link), onRemove(itemID) })` + `SetItems(ids)`, `GetItems`, `Refresh`, `GetRow(itemID)`. Kutu `control` yüksekliğinde, `radius.control`, `border.strong` kenar, ortada `font.caption` `text.muted`; imleç bir eşya tutarken üzerine gelince `accent.soft` zemin, `accent.rim` kenar, `text.primary`. Bırakma (`OnReceiveDrag`) veya tıklama imleçteki eşyayı alır, `ClearCursor` ile imleci boşaltır; çanta frame'lerine kanca yok, her çanta addonuyla çalışır. Satırlar `rowCompact` (32): 20 px ikon kutusu, `font.body` ad oyunun kalite renginde (`Theme.qualityColor`), sağda ✕ `IconButton` (`Listeden çıkar`). Boşken kutunun altında tek satır `font.caption`. Önbellekte olmayan eşya `eşya 4242` (`text.muted`) olarak görünür, istenir (`RequestLoadItemDataByID`) ve `ITEM_DATA_LOAD_RESULT` gelince dolar. Galeride Listeler bölümünün sonunda.

### 3.0g Kodda (P23)

- `Widgets.ScrollIndicator(frame)` → `{ thumb, Update(offset, range, height) }`: kart sayfaları ve kenar çubuğunda aynı 3 px gösterge (`Widgets.SCROLL_THUMB`).
- `Widgets.Flash(frame, saniye)`: çerçevenin üstüne `accent.soft` bir katman koyar ve söndürür (aramanın ve bağlantı satırının gittiği satır, `CardPage.FLASH = 1.2`).
- `Tabs:SetTabs(defs)` sekmeleri sonradan değiştirir; `line = true` altına bir kenar çizgisi çeker (hub sayfaları, Ayarlar).
- Galeride: Kartlar → özellik kartı (anahtarı kapatınca katlanır), içinde uyarı bandı ve bağlantı satırı.

### 3.0d Galeri (P6-6)

`/craftbuddy debug gallery [controls|lists|cards|media]` (`UI/Dev/Gallery.lua`, sadece debug): ana pencere boyunda bir vitrin. Kontroller her durumda (hover ve pressed donmuş), listeler (sıralanabilir liste, eşya bırakma listesi), kartlar ve beş boş durum, medya (renkler, fontlar, dokular). Başlıktaki dil seçimi ve "Reduce motion" anahtarı canlı. Yeni bir widget veya varyant eklenince galeriye de eklenir; oyun içi karşılaştırma 09 §0 9k.

## 4. Yüzeyler

### 4.1 Hızlı menü (minimap butonuna sağ tık)

Minimap butonuna, LibDBIcon / LibDataBroker başlatıcısına veya Addon Compartment girdisine sağ tık CraftBuddy'nin kendi bağlam menüsünü açar (`MenuUtil.CreateContextMenu`, `UI/Integrations/QuickMenu.lua`). 3.0'dan beri (ADR-060) Blizzard'ın minimap dürbün menüsüne hiçbir şey eklenmez.

```
  ┌───────────────────────────────┐
  │  CraftBuddy                       │  ← başlık
  │  CraftBuddy'yi aç                 │
  │  ───────────────────────────  │
  │  OTOMASYON                    │
  │  ☑ Otomatik tamir             │  ← modüllerin eklediği anahtarlar
  │  ☑ Çöp satışı                 │
  │  ☐ Hızlı yağma                │
  │  ───────────────────────────  │
  │  Yerleşim modu                │
  └───────────────────────────────┘
```

- Anahtarlar `QuickMenu:AddSwitch({ id, owner, order, labelKey, get, set, isVisible })` ile eklenir; sahibine (`owner`) ve sırasına göre dizilir. Güvenli modda anahtar bölümü gösterilmez.
- Checkbox'a tıklamak menüyü **kapatmaz** (birden fazla anahtar hızlıca değiştirilebilir).
- Menünün satırları `QuickMenu.Styled(desc)` ile CraftBuddy'nin Türkçe karakterli fontunu alır (ADR-014); CraftBuddy'nin bütün bağlam menüleri (tehdit sayacı, bilgi çubuğu, yön oku, oturum penceresi, toast) aynısını kullanır.
- Menü sistemi olmayan istemcide sohbete `QUICK_MENU_UNAVAILABLE` yazılır. `/craftbuddy menu` menüyü imleçte açar.

### 4.2 Minimap pin'i (waypoint)

Sağlayıcı CraftBuddy olduğunda (07 §2) aktif waypoint minimap'te tek bir pin'dir; NPC pin'leri 3.0'da kaldırıldı (ADR-060).

| Öğe | Görünüm |
|---|---|
| Pin (menzil içinde) | 18 px daire: koyu zemin (`bg.raised` @ 90%), 1.5 px `accent` halka, içinde 12 px waypoint ikonu |
| Kenar oku (menzil dışında) | Minimap kenarında 14 px chevron, `accent`, hedefe doğru döner. Yanında 10 px waypoint ikonu |
| Hover | Pin 1.15× büyür, `CraftBuddyTooltip` açılır (ortak `GameTooltip` değil; §6 formatı) |
| Sağ tık | Waypoint'i kaldırır |

Texture'lar (`Media/Textures/`, P4-3): `pin` (disk), `pin-ring` (18 px'de 1.5 px halka), `edge-arrow` (yukarıyı gösteren, ortalanmış chevron). 64×64, 32-bit TGA, **beyaz + alfa**: renk `SetVertexColor` ile token'dan verilir (disk `bg.raised` @ 90%, halka ve ok kategori rengi). Yol: `Theme.texture("pin")`. Üretici `tools/textures/gen.lua` (saf Lua 5.1, 4×4 süper örnekleme); şekil değişince yeniden çalıştırılır, `tests/textures_spec.lua` repodaki dosyaların üreticiyle bayt bayt aynı olduğunu kontrol eder.

### 4.2b Nameplate işareti (`UI/Nameplates/Beacons.lua`, P31)

Bir birimin üstünde parlayan, sade bir işaret: deri yüzülebilir ceset (24 §Deri yüzülebilir ceset). Nameplate'in altına asılır, böylece cesedin kendisinin üstünde durur.

```
        ✦
      ░░▒▒░░        ışık (glow, ADD) nefes alır; ortada glif (pelt), 1 px gölgeli;
   ✦ ░▒[post]▒░     kıvılcımlar (spark, ADD) birer birer parlayıp söner
      ░░▒▒░░  ✦
```

| Durum | Görünüm |
|---|---|
| Hazır | ışık `skin.glow`, glif ve kıvılcımlar `skin.ready`; ışık nefes alır, kıvılcımlar sırayla parlar |
| Sakin (`calm`, becerin yetmiyor) | ışık ve glif `skin.low`, ışık 0,3, glif 0,55 (`Theme.alpha.locked`); hareket ve kıvılcım yok |
| Animasyonları azalt | hareket yok: ışık 0,65, kıvılcımlar 0,7'de sabit |

- API: `NameplateBeacons:Set(unit, { icon, token, glow, calm })` (nameplate yoksa `false`), `Clear`, `ClearAll`, `Get`, `Count`. Havuzlu; ilk görünüşte `Widgets.FadeIn`.
- Nameplate sadece okunur (ebeveyn ve çapa), `UI.NameplateMarkers` gibi: Blizzard'ın nameplate'leriyle ve nameplate addonlarıyla aynı çalışır. İşaret nameplate'in alfasını yok sayar (uzak nameplate soluklaşır), ölçeğini izler, bir seviye altında durur (ad okunur kalır), fare almaz.
- Hareket `AnimationGroup` ile; karede bir şey çalışmaz. Galeride Medya bölümünün sonunda iki durum yan yana.

### 4.4 Minimap butonu ve Addon Compartment

- Standart 31 px yuvarlak minimap butonu, CraftBuddy logosu. Minimap çevresinde sürüklenerek taşınır.
- Başka bir addon LibDBIcon'u yüklemişse buton LibDBIcon ile oluşturulur; böylece buton toplayıcılar ve minimap addonları onu tanır. LibDataBroker varsa panellerde (Titan Panel, ElvUI datatext) aynı başlatıcı görünür (bkz. 12 §3).
- **Sol tık:** ana pencereyi aç/kapat. **Sağ tık:** hızlı menü (§4.1).
- Tooltip: `CraftBuddy` + `Sol tık: Aç/kapat` + `Sağ tık: Hızlı menü`.
- Addon Compartment (V20) varsa aynı davranış orada da sunulur. Kullanıcı minimap butonunu gizleyebilir.

**Kodda (P7-4, `UI/Integrations/`):**

- `Launcher.lua`: dört başlatıcının ortak davranışı. Sol tık `MainFrame:Toggle()`, sağ tık `QuickMenu:Open(owner)` (§4.1). Tooltip `CraftBuddyTooltip`: `CraftBuddy`, `Left-click: open or close`, `Right-click: quick menu`; kendi butonda ayrıca `Drag: move it around the minimap`. İkon `logo-icon` (accent rengi dokuda).
- `MinimapButton.lua`: LibDBIcon (+ LDB) başka bir addonla yüklüyse buton LibDBIcon'dan; yoksa CraftBuddy'nin kendi 31 px butonu `CraftBuddyMinimapButton` (LibDBIcon'un standart çerçeve, zemin ve vurgu dokularıyla), minimap kenarında sürüklenir, yuvarlak ve kare minimap'e uyar. İkisi de `settings.minimapButton` (`hide`, `minimapPos` derece) okur; biri kapanınca diğeri aynı yerde açılır. Gizle ayarı ve güvenli mod kendi butonu gizler.
- `DataBroker.lua`: tek LDB nesnesi (`type = "launcher"`), hem paneller hem LibDBIcon kullanır. Tooltip `OnEnter`/`OnLeave` ile `CraftBuddyTooltip` (paylaşılan `GameTooltip`'e satır eklenmez). LDB nesnesi silinemez; ikisi de kapalıyken tıklama bir şey yapmaz.
- `Compartment.lua`: TOC'taki `AddonCompartmentFunc*` alanları `CraftBuddy_OnAddonCompartment{Click,Enter,Leave}` global'lerini çağırır. Entegrasyon kapalıyken tıklama bir şey yapmaz; güvenli moddaysa sohbete hatırlatma.
- `Bindings.xml`: `CraftBuddy'yi aç/kapat`, tek tuşla balık (24), toplama oturumunu başlat/bitir (24); varsayılan tuş yok.

### 4.5 Ana pencere

> **2.0 (P23):** pencerenin bugünkü hali `25-UI-REDESIGN.md` §2–3'te ve aşağıdaki "Kodda (P23)" maddelerinde. **3.0 (ADR-060):** KEŞİF grubundaki sayfalar (Silahlar, Hizmetler, Zindanlar, Harita, Müzayede, Eğitim) kaldırıldı; kenar çubuğu KARAKTER ve ARAÇLAR gruplarıyla açılır.

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ ◆ CraftBuddy  [⌕ Ayar, sayfa ara]               ● Goldshire · 42.1, 65.8     ✕  │ 40
├───────────────┬──────────────────────────────────────────────────────────────┤
│ ⌂ Genel bakış │  Kolaylıklar                                                 │
│ KARAKTER      │  …                                                           │
│   Görevler    │                                                              │
│   Meslekler   │                                                              │
│   Ekipman     │                                                              │
│ ARAÇLAR       │                                                              │
│ ▌Kolaylıklar  │                                                              │
│   🔔 Hatırlat. │                                                              │
│   🖥 Ekran     │                                                              │
│ ───────────── │                                                              │
│ ⚙ Ayarlar     │                                                              │
├───────────────┴──────────────────────────────────────────────────────────────┤
│ ⌖ Waypoint · 1,2k yd ↗ Stormwind City  ✕                 ♥ Destek · v3.0.0 │ 24
└──────────────────────────────────────────────────────────────────────────────┘
```

- **Header:** sürükleme alanı. Logo + wordmark solda; ortada boşluk; sağda canlı konum çipi (bölge · koordinat) ve kapat butonu.
- **Sidebar:** modüller `group` başlıkları altında listelenir (`KARAKTER`, `ARAÇLAR`). Seçili öğede solda 2 px accent çubuk + `bg.selected`. En altta Destek (§4.10), Ayarlar ve sürüm.
- **Sayfa başlığı:** başlık + bağlam alt satırı + sağda sayfanın birincil eylemi (bölüm çipleri veya özellik anahtarı).
- **Footer:** solda aktif waypoint ya da konum durumu (● yeşil "Konum canlı" / ● sarı "Zindandasın, son bilinen konum kullanılıyor"), sağda Destek ve sürüm.
- ESC ile kapanır (`UISpecialFrames`). Konum ve boyut hatırlanır. Ekran dışına taşamaz (`SetClampedToScreen`).
- Savaşa girince opsiyonel otomatik gizleme (varsayılan kapalı).

**Kodda (P7-1, `UI/Shell/MainFrame.lua`):**

- İlk açılışta kurulur (`CraftBuddyMainFrame`, `HIGH` katmanı). Çıplak `/craftbuddy`, `CraftBuddy:Toggle()` ve (P7-4) kısayol `MainFrame:Toggle()`; `CraftBuddy:Open(pageId)` → `MainFrame:Open(pageId)` (boşsa son sayfa).
- Header'dan sürüklenir; sağ alttaki tutamaktan (`grip` dokusu, tooltip'li) 560 × 380 … 960 × 720 arasında boyutlanır. Bırakınca yer (`point`, `relPoint`, `x`, `y`) ve boyut `CraftBuddyDB.window`'a yazılır; istemcinin kendi yer kaydı kapalı (`SetDontSavePosition`). Ölçek `settings.uiScale` (0.8–1.3), değişince anında.
- Konum çipi: yeşil nokta + `Elwynn Forest · 41.2, 65.8` (canlı) / sarı nokta (son bilinen) / `Location unknown`. Footer: aynı nokta + `Live location · straight-line distances`, `In a dungeon · last known position`, `No position here · last known position` veya `Your location isn't known yet`. Pencere açıkken `Position:Acquire` ile canlı konum alır, kapanınca bırakır.
- Sayfa alanı: `CreatePage(parent)` olan etkin modül kendi adıyla bir sayfadır; çekirdek sayfalar `MainFrame:RegisterPage(id, { create, onShow, onHide })` ile kaydolur. Sayfa ilk gösterildiğinde yapılır, `OnPageShow` / `OnPageHide` her görünürlük değişiminde bir kez çağrılır, `CRAFTBUDDY_PAGE_CHANGED (id)` sidebar'a haber verir. Olmayan ya da kapalı modülün sayfası yerine `EmptyState` (`Nothing here yet.`).
- Sidebar (P7-2, `UI/Shell/Sidebar.lua`): etkin modüller grup başlıkları altında (`CHARACTER`, `UTILITY`), ModuleManager sırasıyla; altta ayırıcı, Destek (`heart`, §4.10; `settings.showSupport` kapalıyken yok), Ayarlar (`gear`) ve sürüm (`v0.0.1`). Etiket `navKey` (yoksa `titleKey`), ikon `navIcon` glifi (yoksa modülün oyun ikonu). Seçili öğe: `bg.selected`, `text.primary`, accent ikon ve sidebar kenarında 2 px accent çubuk; hover `bg.hover`. Seçim `CRAFTBUDDY_PAGE_CHANGED`'i izler. Kapatılan modül listeden anında çıkar (`CRAFTBUDDY_MODULE_CHANGED`); sayfası açıksa pencere ilk öğeye geçer. Ayarlar, P7-3 kendi sayfasını kaydedene kadar yer tutucu gösterir.
- Etkin bir modül, `CreatePage`'i olmasa da sayfadır: seçilir, yer tutucu gösterir. Hatırlanan sayfa artık yoksa pencere ilk öğeyle açılır.
- Açılış animasyonu `AnimationGroup` (Alpha + Scale, `OUT`); ses `IG_MAINMENU_OPEN` / `CLOSE` (`settings.sounds`). `settings.hideInCombat` açıksa savaş başında gizlenir (sessiz), bitince geri gelir.

**Kodda (P23, `25-UI-REDESIGN.md`):**

- **Kenar çubuğu** (P23-7): en üstte `Genel bakış` (`home`), altında `ModuleManager.GROUP_ORDER` sırasıyla `KEŞİF`, `KARAKTER`, `ARAÇLAR`, `SOSYAL` (boş grup çizilmez; 3.0'da KEŞİF ve SOSYAL'de modül yok), sonra hub'lar kendi gruplarında; liste bir ScrollFrame'de fare tekerleğiyle kayar, sağda ince gösterge; `Ayarlar` altta sabit. Seçili öğe listede görünür kalacak kadar kaydırılır. Rozet: modül `navBadge()` ile kısa metin döndürürse öğenin sağında küçük kapsül (Silahlar: öğrenilebilir silah sayısı), `CRAFTBUDDY_PLAYER_CHANGED` ile yenilenir. Destek ve sürüm buradan footer'a indi.
- **Hub sayfaları** (P23-8, `UI/Shell/Hubs.lua`): `Ekran` (`monitor`; Bilgi çubuğu, Tehdit, Hasar sayıları, Oyun çubukları) ve `Hatırlatıcılar` (`bell`; Bildirimler, Bufflar). Başlık + alt satır + `Tabs` (alt çizgili); bir modülün eski sayfa kimliği hub'ı o sekmeyle açar, son sekme `CraftBuddyDB.window.tabs` içinde hatırlanır. Hub içindeki kart sayfası kendi başlığını çizmez. Ekran'ın başlığının sağında `Yerleşim modu` düğmesi.
- **Başlık** (P23-17): wordmark'tan sonra arama kutusu (§4.13); pencere daralınca önce konum çipi yer verir (metni `…`), sonra kutu 140 px'e kadar küçülür.
- **Footer** (P23-12): solda aktif waypoint (`⌖ ad · mesafe ↗ bölge ✕`, yön okuyla aynı satırlar), yoksa canlı olmayan konumun durumu (sarı nokta), o da yoksa ipucu; sağda `♥ Destek` (`settings.showSupport`) ve sürüm.
- **Açılış** (S3-C): oturumun ilk açılışı Genel bakış, sonrakiler son sayfa.

### 4.5c Gamepad ile gezinme (P22-7, `UI/Shell/GamepadNav.lua`)

- Ayar: Ayarlar → Genel → `Gamepad ile gezinme` (`settings.gamepad`, **varsayılan kapalı**, ADR-044).
- Açıkken ve **sadece ana pencere görünürken** pencere kolun düğmelerini alır (`Frame:EnableGamePadButton`, `OnGamePadButtonDown`; V93). Pencere kapanınca veya ayar kapanınca bırakır.

| Düğme | Ne yapar |
|---|---|
| D-pad yukarı / aşağı | Önceki / sonraki kontrol: önce kenar çubuğunun sayfaları, sonra açık sayfa; yukarıdan aşağı, soldan sağa |
| D-pad sol / sağ | Odak bir kaydırıcıdaysa değerini bir adım azalt / artır; değilse önceki / sonraki kontrol |
| A (`PAD1`) | Odaktaki kontrolün `OnClick`'i (düğme, anahtar, segment, satır) |
| B (`PAD2`) | Pencereyi kapatır |
| LB / RB | Kenar çubuğunda önceki / sonraki sayfa (başa sarar) |

- **Kontrol:** görünen, tıklanabilen (`Button`/`CheckButton` ya da `EnableMouse` + `OnClick`) ve etkin her frame; CraftBuddy kaydırıcısı (`UI.Slider`) tek kontrol. Sayfanın kaydırılıp görünmeyen kısmındakiler atlanır; son kontrolden sonra aşağı basınca sayfa 80 px kayar ve odak devam eder.
- **Odak:** kontrolün üstünde `accent` renkli, %18 opak yuvarlak bir kat (`Theme.radius.control`), fareyi geçirir. Sayfa değişince odak sıfırlanır.
- Blizzard'ın sanal imleci (gamepad cursor) ve başka hiçbir frame'e dokunulmaz; kol pencere kapalıyken oyundaki gibi çalışır.

### 4.6b Kolaylıklar sayfası ve Nav Pill (P11)

- **Kolaylıklar** (`ARAÇLAR` grubu): her otomasyon bir kart, başlıkta ana anahtar; kart satırları Ayarlar sayfasıyla aynı kurucudan (`UI/Shell/SettingRows.lua`). Yerleşim ve kurallar: `13-FEATURE-CONVENIENCES.md` §Sayfa. Yeni widget: `ItemDropList`.
- **Nav Pill** (`UI/Nav/NavPill.lua`, P11-8): ekranın üst ortasında 260 × 36 kapsül (`Panel` `window` varyantı + gölge, `MEDIUM`, ekrana kenetli, `settings.uiScale` ile ölçeklenir). Solda `DirectionArrow` `"hud"` (24 px, `accent`; varışta yerinde `check`, `success`), ortada ad (`font.strong`, `text.primary`, taşarsa `…`) ve ikinci satır (`font.caption`, `text.secondary`: `mesafe · bölge`, `Diğer kıta · …`, `Konum yok · …`), sağda ✕ (`IconButton`). Sol tıkla sürüklenir, sağ tık menüsü, hover'da `CraftBuddyTooltip`. Görünür olurken 200 ms alpha 0→1; `Vardın` 1,5 sn sonra 200 ms'de solar. Durumlar ve kurallar: `14-FEATURE-NAVIGATION.md` §Nav Pill ve §Uygulama notları (P11-8).
- **Rota adımı ve rota kartı** (`UI/Nav/RouteCard.lua`, P17-5): bir rotanın bacağında Nav Pill'in okunun yerinde adımın glifi (`walk`, `flight`, `boat`, `zeppelin`; 18 px, `text.primary`) ve köşesinde 12 px `accent` küçük ok (yürürken); pill'e tıklayınca altında 300 px rota kartı (`Panel` `window` + gölge). Ayrıntılar: `22-FEATURE-ROUTES.md` §Nav Pill, mockup 3k.
- İkisi de `docs/ui-mockup.html`'de (3b Kolaylıklar, 3c Nav Pill).
- **Oturum penceresi** (`Modules/Professions/Hud.lua`, P20): `Panel` `window` varyantı, 248 px, `MEDIUM`; başlıkta mesleğin ikonu (`IconTile` 20), tür (`font.strong`), saat (`font.numeric`, duraklatılınca `text.muted`), ⏸/▶ ve ■ (`IconButton`, glifler `pause`, `play`, `stop`); altında iki satır (`font.body`, `text.secondary`: sayı · saatlik · isabet, değer · saatlik) ve en değerli altı eşya (22 px `IconTile`, sağ altta adet). Sürüklenir (`modules.Professions.hudPlace`), sağ tık menüsü, eşyada `CraftBuddyTooltip`. Ayrıntılar: `24-FEATURE-PROFESSIONS.md` §Oturum penceresi.

### 4.7 Ayarlar sayfası

Kart grupları halinde, her biri `SectionHeader` + satırlar:

| Grup | Ayarlar |
|---|---|
| Genel | Dil: `Türkçe` / `English` (segmented, seçenek adları her zaman kendi dilinde, **anında uygulanır**) · Oyun terimleri: `Türkçe` / `Orijinal (İngilizce)` (sadece Türkçe arayüzde görünür) · Arayüz ölçeği (80–130%) · Sesler · Animasyonları azalt |
| Harita | Minimap'te waypoint pin'i · Minimap butonu |
| Waypoint | Sağlayıcı: Otomatik / TomTom / Blizzard / Sadece CraftBuddy / Kapalı (dropdown: beş seçenek segmented'a sığmaz, P11-7). TomTom yoksa seçeneği disabled ve açıklamalı · Yön oku: `TomTom yoksa / Her zaman / Kapalı` (segmented, `settings.navPill`, P11-8; anında uygulanır) · Adım adım yol tarifi (toggle, `settings.routes.auto`) · Uçuş noktaları: `Bildiklerim / Fraksiyonumun hepsi` (segmented) · Haritada Shift + sağ tık (toggle) · Sohbette rota özeti (toggle) (P17-6, `22-FEATURE-ROUTES.md` §Ayarlar) |
| Modüller | Her modül için toggle + tek satır açıklama (ModuleManager'dan otomatik) |
| Veri | Sıfırla (danger, onaylı) |
| Uyumluluk | Her entegrasyon için toggle + durum metni (`TomTom: aktif`, `LibDBIcon: bulunamadı, CraftBuddy butonu kullanılıyor`) · "Güvenli mod" açıklaması (bkz. 12 §5) |
| Hakkında | Sürüm, lisans, veri kaynaklarına teşekkür (Questie, CMaNGOS) · Kenar çubuğunda Destek sayfası (toggle, `settings.showSupport`, §4.10) |

2.0'dan beri (P23-11) bu gruplar beş sekmede: **Genel** (Genel) · **Harita ve yol** (Harita, Waypoint) · **Modüller** · **Uyumluluk** · **Veri ve hakkında** (Veri, Hakkında). Son sekme hatırlanır. Modül ayarları modülün kendi sayfasındaki kartlardadır (§4.7b). Destek anahtarı footer'daki bağlantıyı yönetir.

**Kodda (P7-3, `UI/Shell/SettingsPage.lua`):**

- Satırlar ve kartlar `UI/Shell/SettingRows.lua`'dan gelir (P11-4); ayarlardan oluşan modül sayfaları (Kolaylıklar) aynı kurucuyu kullanır. Bir grup `switch = { get, set }` taşırsa kartın başlığının sağında bir Toggle durur (başlık satırı Toggle kadar yükselir, overline ona ortalanır); anahtar kapalıyken kartın bütün satırları soluk ve kilitli, segmented seçenekleri tıklanmaz, "neden" tooltip'i gösterilmez. `custom` satır tipi (P11-6) satırın tamamını bir frame'e bırakır (`create(row)`, `layout(frame, locked) -> yükseklik`); Kolaylıklar'daki eşya listeleri böyle çizilir.

- Sayfa başlığı `Settings` + `Changes apply at once.`; altında sırayla kartlar: Genel, Harita, Waypoint, Modüller, şeması olan her etkin modülün kartı, Veri, Uyumluluk, Hakkında. Her satır: solda başlık (`font.strong`) ve tek satır açıklama (`font.caption`, kesilirse hover'da tam hali), sağda kontrol; satırlar arasında 1 px çizgi. Açıklamasız satır 40, açıklamalı 44 px.
- Her değişiklik anında DB'ye yazılır; servisler `CRAFTBUDDY_SETTINGS_CHANGED` ile uygular (waypoint pin'i, pencere ölçeği). Sayfa görünürken ayar, modül ve güvenli mod mesajlarını izler ve aynı karedeki değişiklikleri tek yeniden düzenlemede toplar.
- Bağlı satırlar: Oyun terimleri sadece Türkçe arayüzde; TomTom seçeneği TomTom yokken soluk, tooltip'i `TomTom is not installed.`; entegrasyon anahtarları güvenli modda kilitli.
- Uyumluluk: her entegrasyon için rozet (`ACTIVE` yeşil, `NOT FOUND` / `OFF` nötr, `SAFE MODE` sarı, `ERROR` kırmızı), açıklamada durum (+ entegrasyonun kendi detayı) ve anahtar; en altta Güvenli mod.
- Veri: Sıfırla (danger): ilk tıklama `Click again to reset` (5 sn), ikinci tıklama sıfırlar ve arayüzü yeniden yükler.
- Hakkında: sürüm, lisans `GPL-3.0`, Questie ve CMaNGOS'a teşekkür, Destek'i kenar çubuğundan kaldıran anahtar (§4.10).

### 4.7b Kart sayfaları (P23-2 … P23-6)

- **Özellik kartı:** `SettingRows` grubu `icon` ve/veya `descKey` | `desc()` alırsa başlığı ikon + ad (`font.heading`) + iki satıra kadar açıklama olur; anahtarı kapalıyken kart katlanır (sadece başlık). Anahtarsız gruplar overline kartı olarak kalır.
- **Bölümler:** grup `section = "KEY"` alırsa `CardPage` bölümün ilk kartının üstüne overline başlık koyar; iki veya daha çok bölüm varsa başlıktaki `Segmented` çipleri o bölüme kaydırır. Başlık (ad, alt satır, çipler) kaydırma alanının dışında sabit; altında ince gölge, sağda kaydırma göstergesi.
- **Satır tipleri:** `notice` (`warning.soft` zemin, `warning.rim` kenar, `alert` glifi, iki satır metin, isteğe bağlı `CraftBuddy'de kapat` düğmesi; başka addon aynı işi yapınca, `SettingRows.OtherAddons`) ve `link` (glif, ad, durum; sağda accent `Hatırlatıcılar'da →`; tıklama Hatırlatıcılar'ı açar ve satırı parlatır).

### 4.8 İlk açılış: dil seçimi (WelcomeDialog)

İlk girişte (dil henüz seçilmemişse) ekranın ortasında küçük bir pencere. **Bilerek iki dilde birden** yazılır, çünkü kullanıcının dili henüz bilinmiyor.

```
┌──────────────────────────────────────────┐
│                 ◆                         │
│        CraftBuddy'ye hoş geldin               │  font.title
│          Welcome to CraftBuddy                │  font.body, text.secondary
│                                           │
│   ┌───────────────┐  ┌───────────────┐   │
│   │    Türkçe     │  │    English    │   │  iki eşit secondary buton, 40 px
│   └───────────────┘  └───────────────┘   │  hover: accent kenar
│                                           │
│  Ayarlar'dan istediğin zaman değiştirebilirsin.
│  You can change this anytime in Settings. │  font.caption, text.muted
└──────────────────────────────────────────┘
```

- 360 px genişlik, `Panel(window)` zemin, ESC ve dışarı tıklama kapatmaz (seçim istenir), sağ üstte küçük ✕ var (bkz. 11 §2 varsayılan davranış).
- Seçim yapılınca pencere 120 ms'de kaybolur ve ilk kullanım ipucu (`07` §6) seçilen dilde gösterilir.

**İkinci adım: görünüm (ADR-081).** Dil seçilince pencere seçilen dilde 420 px'e genişler: `Adım 2 / 3`, "Bir görünüm seç", yan yana iki kart **Modern** ve **Klasik**. Her kartın üstünde kendi temasının parçalarıyla çizilmiş küçük bir resim (Modern: koyu pencere, altın çubuklu seçili satır, altın düğme ve anahtar; Klasik: oyunun kayası, kırmızı panel düğmesi, işaretli onay kutusu, altın yazı). Karta tıklamak temayı hemen uygular (pencerenin kendisi değişir); seçili kartın accent kenarı ve tiki var. `Geri` dile, `İleri` üçüncü adıma. ✕ dili ve temayı bırakır, ilgi alanı uygulanmaz.

**Üçüncü adım (P23-14, ADR-048):** dil seçilince pencere kapanmaz, seçilen dilde 420 px'e genişler: üç seçenek kartı **Sade** · **Önerilen** (seçili gelir, `ÖNERİLEN` rozeti) · **Kendim seçeceğim**, altında `Geri` ve `Başla`. Önerilen `Data/Presets.lua` listesindeki altı özelliği açar; Kendim seçeceğim ana pencereyi Genel bakış'ta açar; Sade hiçbir şeyi değiştirmez. Dil daha önce seçilmişse (güncelleyen oyuncu) pencere hiç görünmez.

**Kodda (P7-5, `UI/Shell/WelcomeDialog.lua`):** `CraftBuddyWelcomeDialog`, `DIALOG` katmanı, `Panel(window)`. Metinler mevcut dilden değil, her biri kendi sözlüğünden (`Locale:GetDictionary`): başlık Türkçe `WELCOME_TITLE`, alt satır İngilizce; iki dipnot. Butonlar `font.heading`, 40 px (`size.buttonLarge`), eşit genişlik (150), hover'da accent kenar. `UISpecialFrames`'e eklenmez (ESC kapatmaz); ✕ `dismiss`. Açılış `Widgets.FadeIn`, kapanış Alpha animasyonu (azaltılmış harekette anında). `/craftbuddy debug welcome` pencereyi sayaca dokunmadan gösterir.

### 4.9 Kopyalama penceresi (ExportDialog)

Oyun panoya yazamadığı için kopyalanacak metin seçili halde bir pencerede gösterilir. 3.0'dan beri tek kullanıcısı Destek sayfasıdır (§4.10, `compact`); öğrenilen NPC'lerin dışa aktarılması (`/craftbuddy export`) NPC verisiyle birlikte kaldırıldı (ADR-060).

- `Panel(window)`, `DIALOG` katmanı, ortada, sürüklenebilir, ekran içinde. Tam boy 560 × 400 (`size.exportWidth`, `size.exportHeight`), `compact` tek satır için 560 × 184 (`size.copyHeight`).
- Açılınca metnin tamamı seçili ve klavye kutuda: Ctrl+C hemen kopyalar. Yazmak metni değiştirmez (geri konur ve yeniden seçilir). Kutuya tıklamak klavyeyi verir ve hepsini seçer.
- ESC (kutu klavyedeyken de) ve ✕ kapatır. `CraftBuddyExportDialog`, `UISpecialFrames` içinde. Dil değişince başlık, açıklama ve buton reload'suz değişir.

**Kodda (P9-3, `UI/Shell/ExportDialog.lua`):** `ExportDialog:Open(text, { titleKey, desc = function, compact })`, `Close`, `IsShown`.

### 4.10 Destek sayfası (ADR-035)

Bağış linkleri ve kripto adresleri. 2.0'dan beri footer'ın sağındaki `♥ Destek` bağlantısıyla açılır (P23-12; önce kenar çubuğunda Ayarlar'ın üstündeydi); kart sayfası (`CardPage`, Kolaylıklar gibi).

```
CraftBuddy'ye destek ol                                       font.title
CraftBuddy ücretsiz ve her özelliği herkese açık              font.body, text.secondary

┌ DESTEK PLATFORMLARI ─────────────────────────────────────┐
│ Buy Me a Coffee                          [ Linki kopyala ] │  primary (ekrandaki tek accent)
│ Bir kahve; bir kez ya da istediğin zaman.                 │  sonraki platformlar secondary
└──────────────────────────────────────────────────────────┘
┌ KRİPTO ──────────────────────────────────────────────────┐  cüzdan yoksa kart gizli
│ Tether (USDT)                           [ Adresi kopyala ] │
│ Ağ: Tron (TRC-20) · TXDtCu…jGdY                           │  adres kısaltılır (6 + … + 4)
│ Ağı kontrol et                                            │
│ Sadece gösterilen ağdan gönder; …                         │
└──────────────────────────────────────────────────────────┘
┌ ÜCRETSİZ DESTEK YOLLARI ─────────────────────────────────┐
│ Bir arkadaşına anlat · Hata ve fikir bildir               │
└──────────────────────────────────────────────────────────┘
┌ TEŞEKKÜRLER ─────────────────────────────────────────────┐  liste boşken kart gizli (ADR-040)
│ CraftBuddy'yi destekleyen herkese, alfabetik sırayla.         │  font.caption, text.muted
│ Ahmet · Ayşe · Çağrı · Zeynep …                           │  font.body, kartın genişliğinde sarar
└──────────────────────────────────────────────────────────┘
```

- Veri `Data/Support.lua` (`links`, `wallets`); linki veya adresi boş olan girdi çizilmez. Platform adları, ağlar ve adresler çevrilmez.
- Oyun tarayıcı açamaz ve panoya yazamaz: "Kopyala" kısa kopyalama penceresini (§4.9, `compact`) metin seçili açar; açıklama `Ctrl+C`'yi ve kripto için ağı söyler.
- **CraftBuddy kendiliğinden hiçbir şey göstermez:** popup, sohbet satırı, toast veya hatırlatma yok; sayfayı oyuncu açar. Ayarlar → Hakkında → "Kenar çubuğunda Destek sayfası" kapatılınca öğe kenar çubuğundan çıkar ve pencerenin en küçük yüksekliği bir öğe kadar azalır; `/craftbuddy support` sayfayı yine açar.
- Bağışçılara hiçbir özellik veya rozet yoktur (Blizzard kural 1, CurseForge kuralı). Teşekkürler kartı (ADR-040) bir teşekkür, sıralama değil: sadece listelenmeye izin veren destekçilerin adı, dilin alfabesiyle (`Util.Compare`), tutar ve sıra yok; liste boşken kart görünmez, böylece "ilk sen ol" gibi bir çağrı da olmaz. Adlardaki `|` olduğu gibi görünür (kaçış kodu çalışmaz).

**Kodda (`UI/Shell/SupportPage.lua`):** `SupportPage.Groups()` kartları `Data/Support.lua`'dan kurar; `SupportPage:Copy(text, name, kind, network)`; sayfa `MainFrame:RegisterPage("Support")` ile kayıtlı, `/craftbuddy support` komutunu bu dosya kaydeder. `Pure.Links`, `Pure.Wallets`, `Pure.ShortAddress` offline test edilir (`tests/support_spec.lua`, linklerin ve adreslerin `docs/curseforge/PROJECT.md` ve `.github/FUNDING.yml` ile aynı olduğunu da denetler).

### 4.11 Genel bakış (P23-13, `UI/Shell/HomePage.lua`)

Kart sayfası görünümünde `ÖZELLİKLER · 3/19 AÇIK` bölümü: her özelliğin kutucuğu (ikon, ad, sayfası, anahtar; tıklama sayfaya gider). 3.0'da `YAKININDA` (Hizmetler'in en yakın NPC'leri) kaldırıldı. Ayrıntılar: `25-UI-REDESIGN.md` §6.1.

### 4.12 Hatırlatıcılar ve Ekran (P23-8, P23-9)

- **Hatırlatıcılar → Bildirimler:** `BİLDİRİM` kartı (süre `settings.toast.duration`, `Örnek göster`, yeri sıfırla), sonra `EŞYA VE SATICI`, `MESLEKLER` bölümlerinde her hatırlatıcı: ikon, ad, açıklama, kanal rozeti, anahtar; açıkken alt satırları. Toast'a sağ tık: `Bu hatırlatıcıyı kapat`, `Hatırlatıcılar'ı aç`.
- **Hatırlatıcılar → Bufflar:** eski Yetenekler sayfası.
- **Ekran:** dört sekme; Bilgi çubuğu sekmesinin başında canlı önizleme (sürükleyerek sırala, tıkla gizle, `+ ad` ile göster), Tehdit sekmesinde sayaç kapalıyken `ÖRNEK` rozetli örnek sayaç (P23-16).

### 4.13 Arama (P23-17, `UI/Shell/Search.lua`)

Başlıktaki kutuya en az iki harf yazınca altında 360 px Flyout: `AYARLAR` ve `SAYFALAR` başlıkları, her birinde en fazla beş satır (ikon, ad, sağda sayfa veya mesafe). ↑ ↓ seçer (seçili satır `bg.hover`), Enter gider, ESC önce listeyi kapatır. Bir ayara gidince sayfa (sekme veya çekmece) açılır, satır görünür olur ve 1,2 sn parlar. Eşleşme Türkçe harflere duyarsızdır. `/craftbuddy search …` (`/craftbuddy ara …`).

### 4.14 Yerleşim modu (P23-15, `UI/Shell/LayoutMode.lua`)

CraftBuddy'nin ekrana koyduğu her şey aynı anda taşınır: görünen çerçeve düzenleme kenarıyla, görünmeyen adı ve glifi yazılı accent kenarlı yer tutucuyla. Altta `CraftBuddyLayoutBar`: `Yerleşim modu · Sürükle: taşı · Sağ tık: sıfırla`, `Izgara` (32 px), `Hepsini sıfırla`, `Bitti`. ESC, Bitti ve savaş bitirir; savaşta açılmaz.

## 5. Boş ve hata durumları

Her mesajın İngilizce karşılığı dil dosyasında zorunludur. Tablo iki dili de tanımlar.

| Durum | Mesaj (TR) | Mesaj (EN) | Görsel |
|---|---|---|---|
| Konum yok (zindan) | `Zindandasın · son bilinen konum` | `In a dungeon · last known position` | footer'da sarı nokta; waypoint pin'i gizlenir |
| Hiç konum yok (ilk giriş + zindan) | `Konumun henüz bilinmiyor` | `Your location isn't known yet` | footer |
| Waypoint kurulamadı | `CraftBuddy: Bu harita için waypoint kurulamıyor. Stormwind City 63.9, 69.1` | `CraftBuddy: Can't set a waypoint on this map. Stormwind City 63.9, 69.1` | sohbete tek satır, koordinatla (07 §5) |

## 6. Tooltip formatı

Waypoint pin'inin tooltip'i (`MinimapPins.WaypointTooltipLines`):

```
 Türkçe                                      English
 ─────────────────────────────────          ─────────────────────────────────
 Sığ sular                                   Shallow waters                  ← beyaz, büyük (waypoint'in adı)
 CraftBuddy waypoint'i                           CraftBuddy waypoint                 ← accent
 Elwynn Forest · 41.2, 65.8                  Elwynn Forest · 41.2, 65.8      ← özel isim + koordinat: iki dilde aynı
 412 yd · kuzeydoğu (kuş uçuşu)              412 yd · northeast (straight line) ← font.numeric; sadece aynı kıtada
 Sağ tık: waypoint'i kaldır                  Right-click: remove waypoint    ← text.muted
```

- Mesafe formatı: `< 1000` → `412 yd`; `≥ 1000` → `1.2k yd` (Türkçe: `1,2k yd`). Kıta dışı: mesafe satırı yerine kıta adı (`Kalimdor`).
- Yön metni 8 yönlü: kuzey, kuzeydoğu, doğu, … / north, northeast, east, …

## 7. Erişilebilirlik ve yerelleştirme

- Metin/zemin kontrastı en az 4.5:1 (`text.secondary` `bg.window` üzerinde ≈ 7.6:1).
- Sadece ikonlu her buton tooltip taşır (iki dilde).
- Arayüz ölçeği UIParent ölçeğinin üstüne uygulanır (`frame:SetScale`).
- **Her ekran iki dilde tasarlanır.** Türkçe metinler İngilizce'den %20–35 uzun olabilir. Sabit genişlikli butonlardan kaçın; metne göre genişleyen butonlar kullan. Pseudo-loc modunda (`/craftbuddy debug locale long`) taşma olmamalı.
- NPC, bölge, şehir ve kıta adları oyun istemcisinden gelir ve bilerek çevrilmez.
- Tüm yerelleştirme kuralları, sözlük ve biçimlendirme: **`11-LOCALIZATION.md`**. Mockup'ta sağ üstteki dil ve terim düğmeleriyle iki dili karşılaştırabilirsin.

## 8. Yap / Yapma

| Yap | Yapma |
|---|---|
| Token kullan: `Theme.color("text.secondary")` | `SetTextColor(0.6, 0.6, 0.6)` |
| Boşlukları `space.*` ile ver | Rastgele 7 px, 13 px |
| Bir ekranda en fazla bir birincil (accent) buton | Her şeyi accent yapmak |
| İkon + metin | Sadece renkle anlam |
| Uzun listede ScrollBox | 100 satırı frame olarak çizmek |
| Kendi menünü `MenuUtil.CreateContextMenu` ile açmak | Blizzard menülerine öğe eklemek, Blizzard frame'lerini yeniden boyamak veya metotlarını ezmek |
| Satır frame'lerini havuzdan almak | Her yenilemede `CreateFrame` |
| `L:F("LOCK_LEVEL", { level = 20 })` | `L.LEVEL .. " " .. 20` |
| `ns.UI.Text.Set(fs, "KEY")` (dil değişince kendiliğinden yenilenir) | `fs:SetText(L.KEY)` ile bir kez atayıp unutmak |
| Ek gerektirmeyen cümle: `Bölge: {zone}` | Özel isme ek yapıştırmak: `{zone}'de` |

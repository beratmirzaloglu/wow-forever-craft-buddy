# 02 · Mimari

## Katmanlar

```
┌──────────────────────────────────────────────────────────────────┐
│ Modules/                Conveniences · Quests · Professions ·    │  ← özellikler
│                         Gear · Skills · InfoBar · Threat ·       │
│                         CombatText · Interface (gelecek…)        │
├──────────────────────────────────────────────────────────────────┤
│ UI/                     Theme · Widgets · Shell (ana pencere)    │  ← sunum
│                         Integrations (hızlı menü, minimap        │
│                         butonu) · Pins (waypoint) · Nav          │
├──────────────────────────────────────────────────────────────────┤
│ Services/               Player · Position · Waypoints · Routes · │  ← paylaşılan iş mantığı
│                         QuestLog · Prices · Recipes · Reminders  │
│                         Features · CVarGuard                     │
├──────────────────────────────────────────────────────────────────┤
│ Data/                   Enums · WeaponSkills · WeaponRules ·     │  ← statik veri
│                         Professions · Buffs · StatWeights ·      │
│                         Quests · Travel · Fishing · Recipes      │
├──────────────────────────────────────────────────────────────────┤
│ Core/                   Init · Util · Compat · Events · Bus ·    │  ← altyapı
│                         DB · Locale · ModuleManager · Slash      │
└──────────────────────────────────────────────────────────────────┘
```

**Bağımlılık yönü yukarıdan aşağıya.** Alt katman üst katmanı bilmez. Modüller birbirini bilmez.

> **3.0 (ADR-060):** NPC bulucu (NpcIndex, Locator, Tracking, Collector, dürbün menüsü, NPC pin'leri), Silah Eğitmenleri, Zindan Rehberi, dikişsiz harita (StitchedMap, MapLayers), müzayede (AuctionData) ve eğitim listesi kaldırıldı. Bu dokümandaki eski P-kodları tarih için durur; kaldırılan parçaların ayrıntısı git geçmişinde ve ADR'lerdedir.

## Klasör yapısı

```
CraftBuddy/
├─ CraftBuddy.toc
├─ Bindings.xml                    -- kısayol tuşları (aç/kapat, tek tuşla balık, toplama oturumu)
├─ Core/
│  ├─ Init.lua                     -- ns tablosu, sürüm, public `CraftBuddy` global'i
│  ├─ Util.lua                     -- tablo, string, sayı, para formatlama yardımcıları
│  ├─ Compat.lua                   -- API yoklamaları ve sarmalayıcılar (TEK API giriş noktası)
│  ├─ Events.lua                   -- WoW olay dağıtıcısı (tek frame)
│  ├─ Bus.lua                      -- dahili mesaj veri yolu (CRAFTBUDDY_* mesajları)
│  ├─ DB.lua                       -- SavedVariables, varsayılanlar, şema migration
│  ├─ Locale.lua                   -- L tablosu, dil seçimi, fallback
│  ├─ ModuleManager.lua            -- modül kaydı ve yaşam döngüsü
│  ├─ Integrations.lua             -- diğer addonlarla yumuşak entegrasyon kaydı (bkz. 12-COMPATIBILITY)
│  └─ Slash.lua                    -- /craftbuddy komutları
├─ Locales/
│  ├─ enUS.lua                     -- temel dil (her anahtar burada olmalı)
│  └─ trTR.lua                     -- tam çeviri; anahtar kümesi enUS ile birebir (bkz. 11-LOCALIZATION)
├─ Data/
│  ├─ Enums.lua                    -- class token'ları, silah ve meslek anahtarları, fraksiyon kodu
│  ├─ WeaponSkills.lua             -- silah anahtarı → spell ID, ikon, maliyet, seviye şartı (Ekipman modülü)
│  ├─ WeaponRules.lua              -- class → kullanılabilir silahlar (+ koşullar) (Ekipman modülü)
│  ├─ Professions.lua              -- meslek tanımları (anahtar, isim anahtarı, ikon, grup)
│  ├─ Buffs.lua                    -- eksik buff hatırlatıcısının bufları ve takip yetenekleri (17)
│  ├─ StatWeights.lua              -- ekipman danışmanının ölçekleri (20)
│  ├─ Support.lua · Presets.lua    -- Destek sayfası, ilk kurulum hazır ayarları
│  ├─ Quests/Generated.lua         -- ÜRETİLİR: görev hedefi NPC'ler (15, nameplate işareti)
│  ├─ Travel/Generated.lua · Paths.lua -- ÜRETİLİR: uçuşlar, gemiler, zeplinler (22)
│  ├─ Fishing/Generated.lua        -- ÜRETİLİR: nerede tutulur (24)
│  └─ Recipes/Generated.lua        -- ÜRETİLİR: beceri yol planı (24)
├─ Services/
│  ├─ Player.lua                   -- class, seviye, fraksiyon, para, bilinen spell'ler, meslekler
│  ├─ Position.lua                 -- canlı oyuncu konumu (throttled), son bilinen konum
│  ├─ Geo.lua                      -- map→dünya dönüşümü, mesafe, yön (saf matematik ayrı)
│  ├─ Waypoints.lua                -- waypoint sağlayıcıları (TomTom → Blizzard → CraftBuddy → sohbet, 07 §5)
│  ├─ Display.lua                  -- mesafe, yön ve yer metinlerini dile göre üretir
│  ├─ Perf.lua                     -- /craftbuddy debug perf
│  ├─ QuestLog.lua                 -- görev günlüğü (Görevler modülü)
│  ├─ Routing.lua · Routes.lua     -- adım adım yol tarifi (22)
│  ├─ CVarGuard.lua                -- geçici oyun seçenekleri, geri alınır (ADR-041, P20)
│  ├─ Prices.lua                   -- eşya değeri: Auctionator varsa onun fiyatı, yoksa satıcı fiyatı (P20, ADR-060)
│  ├─ Reminders.lua                -- hatırlatıcı kaydı: Hatırlatıcılar sayfası, bağlantılar, toast menüsü (P23-9, ADR-047)
│  ├─ Features.lua                 -- özellik anahtarı kaydı: Genel bakış, hazır ayar, arama (P23-13, ADR-047)
│  └─ Recipes.lua                  -- tarif verisine tek erişim: meslek satırları (P21-4b, ADR-053)
├─ UI/
│  ├─ Theme.lua                    -- tasarım token'ları (renk, font, boşluk, yarıçap)
│  ├─ Text.lua                     -- UI.Text.Set(fs, key, args): dil değişince metni kendiliğinden yeniler
│  ├─ Tooltip.lua                  -- CraftBuddyTooltip
│  ├─ Widgets/                     -- tekrar kullanılabilir bileşenler (bkz. 04-UI-UX)
│  │  ├─ Base.lua  Panel.lua  Button.lua  IconButton.lua  Toggle.lua  Badge.lua  SectionHeader.lua
│  │  ├─ DirectionArrow.lua  Card.lua  EmptyState.lua  Flyout.lua  Segmented.lua  Dropdown.lua  Slider.lua
│  │  └─ TextArea.lua  ItemDropList.lua  SortableList.lua  Toast.lua  Tabs.lua  SearchBox.lua
│  ├─ Shell/
│  │  ├─ MainFrame.lua             -- pencere iskeleti: header (arama), sidebar, içerik, footer (waypoint, Destek, sürüm)
│  │  ├─ Movable.lua               -- sürüklenen ekran çerçeveleri; Declare ile yerleşim moduna bildirilir
│  │  ├─ Sidebar.lua               -- Genel bakış, gruplar, hub'lar, kayan liste, rozetler (P23-7)
│  │  ├─ Hubs.lua                  -- sekmeli hub sayfaları: Ekran, Hatırlatıcılar (P23-8)
│  │  ├─ SettingRows.lua           -- ayar satırı ve kartı; özellik kartı, notice ve link satırları (P23-2 … P23-5)
│  │  ├─ CardPage.lua              -- kart sayfası: sabit başlık, bölüm çipleri, Reveal (P23-3)
│  │  ├─ RemindersPage.lua         -- Hatırlatıcılar → Bildirimler sekmesi (P23-9)
│  │  ├─ HomePage.lua              -- Genel bakış: özellik anahtarları (P23-13)
│  │  ├─ LayoutMode.lua            -- yerleşim modu (P23-15)
│  │  ├─ Search.lua                -- başlıktaki arama: ayarlar ve sayfalar (P23-17)
│  │  ├─ SettingsPage.lua          -- beş sekmeli Ayarlar (P23-11)
│  │  ├─ SupportPage.lua           -- Destek (ADR-035)
│  │  ├─ WelcomeDialog.lua         -- ilk girişte iki dilli dil seçimi ve hazır ayar
│  │  ├─ ExportDialog.lua          -- kopyalanabilir metin kutusu (Destek bağlantıları)
│  │  └─ GamepadNav.lua            -- oyun kumandasıyla gezinme (P22-7)
│  ├─ Dev/
│  │  ├─ Gallery.lua               -- sadece debug: tüm widget'ların vitrini
│  │  └─ Diagnostics.lua           -- /craftbuddy debug selftest, perf
│  ├─ Integrations/
│  │  ├─ QuickMenu.lua             -- başlatıcıların sağ tık menüsü: pencere, otomasyon anahtarları, yerleşim modu
│  │  ├─ Launcher.lua              -- başlatıcıların ortak tık ve tooltip davranışı
│  │  ├─ DataBroker.lua            -- LibDataBroker varsa başlatıcı (Titan Panel, ElvUI datatext…)
│  │  ├─ MinimapButton.lua         -- LibDBIcon başka addonla yüklüyse onu, yoksa kendi butonunu kullanır
│  │  ├─ Compartment.lua           -- Addon Compartment girişi (TOC AddonCompartmentFunc*)
│  │  └─ GameOptions.lua           -- oyunun Seçenekler → AddOns listesinde CraftBuddy girişi
│  ├─ Pins/
│  │  └─ MinimapPins.lua           -- CraftBuddy waypoint'inin minimap pin'i ve kenar oku (07 §3)
│  ├─ Nav/
│  │  ├─ NavPill.lua               -- ekrandaki yön oku: ok + ad + mesafe (14, P11-8)
│  │  ├─ RouteCard.lua             -- yol tarifinin adımları (22)
│  │  ├─ MapClick.lua              -- dünya haritasında Shift + sağ tık (22)
│  │  └─ FlightTimes.lua           -- uçuş haritasının yanında uçuş süreleri (22 §Uçuş süreleri)
│  └─ Nameplates/
│     ├─ Markers.lua               -- nameplate görev işareti (15)
│     └─ Beacons.lua               -- nameplate'in altında parlayan işaret: deri yüzülebilir ceset (24, 04 §4.2b)
├─ Modules/                        -- her modül: Logic.lua (saf), Module.lua, Page.lua (+ kendi parçaları)
│  ├─ Conveniences/  Quests/  Professions/  Gear/  Skills/
│  └─ InfoBar/  Threat/  CombatText/  Interface/      (Ekran hub'ının sekmeleri)
├─ Media/
│  ├─ Fonts/  Inter-*.ttf (+ OFL), Savaş Yazısı fontları (Anton, Archivo Black, Bangers, Russo One)
│  └─ Textures/  pin  pin-ring  edge-arrow  rounded-*  logo  gear …  (.tga, tools/textures/gen.lua)
└─ Core/Bootstrap.lua              -- EN SON yüklenir: PLAYER_LOGIN'de her şeyi başlatır
```

## TOC

Dosya sırası `CraftBuddy/CraftBuddy.toc`'tadır (TOC joker desteklemez; her dosya ayrı satırda): Core → Locales → DB/ModuleManager/Integrations/Slash → Data → Services → UI (Theme, Text, Tooltip, Widgets, Shell, Dev, Pins, Nav, Nameplates, Integrations) → Modules → `Core/Bootstrap.lua`. Testler TOC'u okuyup aynı sırayla yükler (`tests/stubs/wow.lua`).

## Namespace ve dosya şablonu

```lua
local ADDON_NAME, ns = ...
local L = ns.L

-- Dosyanın kendi tablosu
local Prices = {}
ns.Services.Prices = Prices
```

- `Core/Init.lua` şu alt tabloları oluşturur: `ns.Core`, `ns.Data`, `ns.Services`, `ns.UI`, `ns.Modules`.
- `_G.CraftBuddy` yalnızca **public API** içerir (makrolar ve diğer addonlar için):
  - `CraftBuddy:Toggle()`, `CraftBuddy:Open(pageId)`
  - `CraftBuddy:FishingKey()`, `CraftBuddy:ToggleSession()` (kısayollar, 24)
  - `CraftBuddy.version`

## Başlatma sırası

1. **Dosya yükleme:** Her dosya sadece tablo ve fonksiyon tanımlar, yan etki üretmez. (Modüller `ns.ModuleManager:Register(...)` çağırabilir; bu sadece kayıttır.)
2. **`ADDON_LOADED` (CraftBuddy):** `DB:Init()` SavedVariables'ı varsayılanlarla birleştirir ve migration çalıştırır. `Locale:Set(settings.language or "enUS")` dili uygular, kısayol isimlerini doldurur. Modüllerin `OnInitialize()` çağrılır.
3. **`PLAYER_LOGIN`:** `Compat:Probe()` sonuçları hazır olur. Servisler başlar (`CVarGuard`, `Player`, `Position`, `Routes`). Entegrasyonlar kurulur (minimap butonu, waypoint pin'i, harita tıklaması); Nav Pill waypoint mesajlarını dinlemeye başlar (frame'i ilk gösterimde kurulur). Etkin modüllerin `OnEnable()` çağrılır. `settings.language == nil` ise iki dilli **WelcomeDialog** gösterilir (bkz. 11 §2).
4. **`PLAYER_ENTERING_WORLD`:** Konum yenilenir.

UI frame'leri **tembel** oluşturulur: ana pencere ilk açılışta, sayfa ilk gösterildiğinde.

## Modül sözleşmesi

```lua
local M = ns.ModuleManager:Register("Conveniences", {
  order    = 40,                        -- sidebar sırası
  titleKey = "MODULE_CONVENIENCES_TITLE", -- L anahtarı
  navKey   = "MODULE_CONVENIENCES_NAV", -- (opsiyonel) sidebar'daki kısa ad; yoksa titleKey
  icon     = 133784,                    -- fileID veya texture yolu
  navIcon  = "coin",                    -- (opsiyonel) sidebar'daki Theme glifi (renklenir); yoksa icon
  group    = "utility",                 -- sidebar grubu: "explore" | "character" | "utility" | "social" (GROUP_ORDER)
  hub      = nil,                       -- (opsiyonel) "Screen" | "Reminders": sayfası o hub'ın sekmesi olur (P23-8)
  defaults = {                          -- CraftBuddyDB.modules.Conveniences altına birleşir
    repair = { enabled = false },
  },
  charDefaults = {},                    -- CraftBuddyCharDB.modules.Conveniences
})

function M:OnInitialize() end            -- DB hazır, oyun verisi henüz hazır değil
function M:OnEnable() end                -- olaylara abone ol, özellik ve hatırlatıcılarını kaydet
function M:OnDisable() end               -- abonelikleri kaldır (kayıtlar ModuleManager'la gider)
function M:CreatePage(parent) end        -- (opsiyonel) ana pencere sayfası (çoğu: UI.CardPage); frame döner
function M:OnPageShow() end              -- (opsiyonel)
function M:OnPageHide() end              -- (opsiyonel)
function M:navBadge() end                -- (opsiyonel) sidebar öğesinin sağındaki kısa metin veya nil (P23-7)
function M:GetSearchGroups() end         -- (opsiyonel) kart sayfasının SettingRows grupları; arama okur (P23-17)
```

**Gruplar ve hub'lar (P23, ADR-046):** `ModuleManager.GROUP_ORDER = { "explore", "character", "utility", "social" }` kenar çubuğunun grup sırasıdır. `hub` alanı olan modül kenar çubuğunda kendi öğesini almaz; `UI/Shell/Hubs.lua`'daki hub sayfasında sekme olur (modül sırasıyla). Sayfa kimliği değişmez: `MainFrame:Open("InfoBar")` Ekran hub'ını o sekmeyle açar.

**Kayıtlar (ADR-047):** çekirdek sayfalar modülleri çağırmaz; modüller `OnEnable`'da kaydolur, `owner` ile kapanınca `ModuleManager.REGISTRIES` (`Features`, `Reminders`) hepsinden `UnregisterOwner` ile silinir:

| Kayıt | Ne için | Mesaj |
|---|---|---|
| `Services.Reminders` | her hatırlatıcının anahtarı, bölümü, alt satırları; Hatırlatıcılar sayfası, modül sayfasındaki bağlantı satırı, toast'ın sağ tık menüsü | `CRAFTBUDDY_REMINDERS_CHANGED` |
| `Services.Features` | her özelliğin anahtarı (`get`/`set`, modülün kendi DB yolunda); Genel bakış, ilk kurulum hazır ayarı, arama | `CRAFTBUDDY_FEATURES_CHANGED` |

Ekrana bir şey koyan modül yerini dosya yüklenirken bildirir: `ns.UI.Movable:Declare(key, { labelKey, icon, default, size })`; yerleşim modu (P23-15) çerçeve henüz yokken de yer tutucuyla taşır.

`ModuleManager` şunları sağlar:
- `self.db` ve `self.charDb` (modüle özel SavedVariables dilimleri)
- `self:On(event, fn)`, `self:Off(event)`: WoW olayları. Modül kapatılınca otomatik temizlenir.
- `self:Listen(msg, fn)`: Bus mesajları. Otomatik temizlenir.
- Kullanıcı modülü Ayarlar → Modüller'den kapatabilir. Kapalı modül `OnEnable` almaz, sayfası ve kayıtları görünmez.

Modüllerden yazılan hiçbir kod başka bir modülün dosyasına referans vermez. Paylaşılması gereken bir şey varsa `Services/` altına taşınır.

## Ayarlar modülün sayfasında

Her modül ayarlarını kendi kart sayfasında çizer (`UI/Shell/CardPage.lua`, satır biçimleri `UI/Shell/SettingRows.lua`). Değer `CraftBuddyDB.modules.<Modül>.<key>` içinde durur, sayfa `DB:Set` ile yazar, modül `self:Listen("CRAFTBUDDY_SETTINGS_CHANGED", fn)` ile uygular. Arama kart sayfalarını `M:GetSearchGroups()` ile okur. (2.x'teki `GetSettingsSchema` ve ⚙ çekmecesi onu kullanan son sayfalarla 3.0'da kalktı, ADR-060.)

## Olaylar ve mesajlar

**Events.lua:** Tek gizli frame, tek `OnEvent`, olay adı → dinleyici listesi. Oyuncu olayları için `RegisterUnitEvent("...", "player")`.

**Bus.lua:** Dahili mesajlar (WoW olayı değil):

| Mesaj | Yük | Yayınlayan |
|---|---|---|
| `CRAFTBUDDY_POSITION_CHANGED` | `pos` (bkz. Position) | Position |
| `CRAFTBUDDY_WAYPOINT_CHANGED` | `active` (veya `nil`), `reason` (`"set"`, `"cleared"`, `"arrived"`, `"replaced"`), `previous` (giden waypoint) | Waypoints (07 §5, 14) |
| `CRAFTBUDDY_ZONE_CHANGED` | `uiMapID` | Position |
| `CRAFTBUDDY_PLAYER_CHANGED` | `field` (`"level"`, `"faction"`, `"spells"`, `"money"`, `"professions"`); aynı karedeki olaylar alan başına tek mesaja birleşir | Player |
| `CRAFTBUDDY_SETTINGS_CHANGED` | `path, value` | DB |
| `CRAFTBUDDY_LANGUAGE_CHANGED` | `lang, gameTerms` | Locale (dil veya oyun terimi modu değişti; tüm metinler yenilenir) |
| `CRAFTBUDDY_LOCATION_UNAVAILABLE` | `reason` (`"instance"`, `"unknown"`) | Position |
| `CRAFTBUDDY_SAFE_MODE_CHANGED` | `on` | Integrations (`/craftbuddy safe`; kancalar gizlenir, bkz. ADR-013) |
| `CRAFTBUDDY_PAGE_CHANGED` | `id` (sayfa yoksa `nil`) | MainFrame (sidebar seçili öğeyi günceller) |
| `CRAFTBUDDY_MODULE_CHANGED` | `name, enabled` | ModuleManager (modül açıldı/kapandı, durum uygulandıktan sonra; sidebar listeyi yeniler) |
| `CRAFTBUDDY_REMINDERS_CHANGED` | — | Reminders (kayıt veya anahtar değişti; Hatırlatıcılar sayfası) |
| `CRAFTBUDDY_FEATURES_CHANGED` | — | Features (kayıt değişti; Genel bakış) |
| `CRAFTBUDDY_LAYER_CHANGED` | `layer` (`{ map, id }` veya `nil`), `previous`, `reason` (`"first"`, `"changed"`, `"zone"`) | Layers (27) |
| `CRAFTBUDDY_LAYER_PEERS` | — | Layers (bir arkadaşın katmanı değişti) |

## Servisler (özet sözleşmeler)

```lua
-- Player
Player:GetClass()          --> "WARRIOR"
Player:GetLevel()          --> 14
Player:GetFaction()        --> "Alliance" | "Horde" | "Neutral"  (bilinmeyen/nil de "Neutral")
Player:GetFactionCode()    --> "A" | "H" | nil (nötr)             (NPC fraksiyon filtresi için)
Player:GetMoney()          --> copper
Player:KnowsSpell(spellID) --> bool       (Compat.IsSpellKnown üzerinden)
Player:GetSkillRank(skillLine) --> rank, max | nil                (silah değeri, V14)
Player:GetProfessions()    --> { {key="ALCHEMY", rank=145, max=150}, ... } (yoksa {}; Data.Professions sırasıyla)
                           --  GetProfessions'ın vermediği meslekler (First Aid, V15) C_SkillInfo'dan
Player:GetProfession(key)  --> tek meslek kaydı | nil

-- Position
Position:Get()  --> { uiMapID, x, y, continentID, wx, wy, facing, live = true|false, t }
                 --  live=false ise son bilinen konum (zindan vb.); her güncellemede yeni tablo
Position:GetUnavailableReason()   --> nil | "instance" | "unknown"
Position:Acquire(owner) / Position:Release(owner)
                 --  canlı takip (0.25 sn ticker) en az bir sahip varken çalışır: pin katmanı, ana pencere
Position:IsLive()                 --> ticker çalışıyor mu

-- Geo (saf fonksiyonlar Geo.Pure altında, offline test edilir)
Geo:ToWorld(uiMapID, x, y)          --> continentID, wx, wy   (önbellekli; NPC spawn'ları için)
Geo:ToWorldUncached(uiMapID, x, y)  --> aynı, önbelleksiz (oyuncu konumu için)
Geo.Pure.Distance(ax, ay, bx, by)   --> yard
Geo.Pure.Bearing(ax, ay, bx, by)    --> radyan (kuzeyden saat yönünün tersine, [0, 2π))
Geo.Pure.RelativeBearing(bearing, facing)          --> yön oku açısı (SetRotation)
Geo.Pure.MinimapOffset(px, py, tx, ty, radius, halfWidth, rotate, facing) --> x, y piksel (07 §3)
Geo.Pure.ClampToEdge(x, y, halfWidth, shape)       --> x, y, onEdge (ROUND daire, diğerleri kutu)
Geo.Pure.EdgeRotation(x, y)                        --> kenar oku açısı

-- Waypoints
Waypoints:Set(spawn, title)   --> "TomTom" | "Blizzard" | "CraftBuddy" | "None" (sohbete yazıldı) | nil (konumsuz spawn)
                              --  TomTom varsa TomTom, yoksa C_Map.SetUserWaypoint, o da olmazsa sohbet (07 §5)
Waypoints:Clear()             --> true (CraftBuddy'nin waypoint'i vardı) | false
Waypoints:GetActive()         --> { m, x, y, title, provider } | nil
Waypoints:GetProviderName()   --> "TomTom" | "Blizzard" | "None"   (sıradaki Set'in ilk deneyeceği)
Waypoints:UseProvider(name)   -- TomTom entegrasyonu çağırır: "TomTom" açar, "Blizzard" kapatır

-- Display (dile göre görünen metni üretir; bkz. 11-LOCALIZATION)
Display.Distance(yards)       --> "412 yd" | "1,2k yd" (TR) | "1.2k yd" (EN) | nil
Display.Direction(bearing)    --> "kuzeydoğu" | "northeast" (8 yön, pusula; oyuncunun baktığı yöne göre değil)
Display.Place(spawn)          --> "Stormwind City · 57.2, 57.6" (harita adı yoksa sadece koordinat)

-- Prices (P20, ADR-060): Auctionator yumuşak entegrasyon (12 §3)
Prices:Value(itemID, "auction" | "vendor") --> bakır, "auction" | "vendor" | nil
Prices:HasAuction()           --> Auctionator yüklü ve entegrasyonu açık
```

## SavedVariables

```lua
CraftBuddyDB = {                 -- hesap geneli
  schema = 3,
  settings = {
    language = nil,          -- nil (henüz seçilmedi) | "trTR" | "enUS"
    gameTerms = "translated",-- "translated" | "original" (sadece trTR'de anlamlı)
    uiScale = 1.0,
    reduceMotion = false,    -- animasyonlar anında (Theme.motion.enabled)
    hideInCombat = false,    -- ana pencere savaşta gizlenir, bitince döner
    waypointProvider = "auto",  -- "auto" | "tomtom" | "blizzard" | "craftbuddy" | "none"
    navPill = "auto",           -- yön oku: "auto" (waypoint TomTom'da değilse) | "always" | "off" (14)
    routes = { auto = true, flights = "known", mapClick = true, chat = false },  -- yol tarifi (22)
    minimapButton = { hide = false, minimapPos = 215 },  -- derece; LibDBIcon'un biçimi, iki buton da okur
    pins = { minimap = true },  -- CraftBuddy waypoint'inin minimap pin'i (07 §3)
    sounds = true,
    toast = { duration = 12 },  -- bütün bildirimlerin süresi, sn; yazılana kadar yok, Reminders:Duration() 12 der (P23-9, ADR-049)
    toastPlace = { point = "TOP", relPoint = "TOP", x = 0, y = -140, locked = false },
    layoutGrid = false,         -- yerleşim modunun ızgarası (P23-15)
    showSupport = true,         -- footer'daki Destek bağlantısı (P23-12)
    integrations = { tomtom = true, libdbicon = true, databroker = true, compartment = true },  -- bkz. 12-COMPATIBILITY
  },
  window = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0, w = 720, h = 520, page = nil,
             tabs = { Screen = "Threat", Settings = "map" } },  -- hub'ların ve Ayarlar'ın son sekmesi (P23-8, P23-11)
  navPill = { point = "TOP", relPoint = "TOP", x = 0, y = -80, locked = false },  -- Nav Pill'in yeri; kilitliyken sürüklenmez
  modules = { Conveniences = { enabled = true, repair = { enabled = false } }, Skills = { … } },
  hints = { languagePrompt = 0, welcome = false, conveniences = false, routes = false, preset = nil },
                             -- preset: ilk kurulumda seçilen ("simple" | "recommended" | "custom", P23-14)
  safeMode = false,          -- /craftbuddy safe; kapatılana kadar açık kalır (ADR-013)
  -- Profiller (ADR-093): yukarıdaki settings, window, navPill, modules kullanılan profildir
  profile = "Default",       -- şu an settings … içinde duran profil
  profiles = { Raid = { settings = {…}, window = {…}, navPill = {…}, modules = {…} } },  -- diğerleri
  profileKeys = { ["Thrall - Forever"] = "Raid" },  -- karakter ("Ad - Sunucu") → profil; yoksa Default
}

CraftBuddyCharDB = {             -- karakter bazlı
  schema = 3,
  lastPosition = { uiMapID = 1453, x = 0.57, y = 0.57 },
  routes = { known = { [2] = true } },  -- bu karakterin bildiği uçuş noktaları (Services/Routes)
  modules = { Skills = { buffs = { choices = {}, custom = {} } } },
}
```

- **Migration:** `DB.lua` içinde `migrations[n] = function(db) ... end`. `schema` alanı artırılır, migration'lar sırayla uygulanır.
- **Şema 2 (3.0, ADR-060):** kaldırılan modüllerin (`WeaponTrainers`, `Services`, `Dungeons`, `Map`, `Auction`, `Training`) dilimleri, fiyat defteri (`auction`), öğrenilen NPC'ler (`learned`), harita katmanları ve pin stilleri, NPC pin ayarları, `trackingmenu`/`worldmapmenu`/`openmap` entegrasyonları ve karakterin takip seçimleri (`tracking`) silinir. 1.x'in bildirim süresi (`modules.Services.reminders.duration`) silinmeden önce `settings.toast.duration`'a taşınır; `hints.trackingMenu` `hints.welcome` olur.
- **Şema 3 (ADR-062):** Kolaylıklar'ın posta ayarı (`modules.Conveniences.mail`) ve karakterin kendi ayar kopyasındaki `mail` silinir.
- **Şema 5 (ADR-092):** Katmanlar'ın verisi silinir; önceden kurulmuş bilgi çubuğu olduğu gibi kalır (saat ve boş yer `false`, eski sıra).
- **Profiller (ADR-093, AceDB-3.0'ın modeli):** profil `DB.PROFILED` tablolarını (`settings`, `window`, `navPill`, `modules`) tutar. Kullanılan profil her zaman eski yerinde durur (kodun geri kalanı `DB:Get`/`Slice` ile değişmeden okur); diğerleri `profiles[ad]`'da bekler. `DB:Init` karakterin profilini `profileKeys`'ten okur, gerekirse yer değiştirir (`swapTo`). Seçme (`SetProfile`), kopyalama (`CopyProfile`) ve sıfırlama (`ResetProfile`) kayıtlı tabloları yazar, arayüzü yeniden yükler (Sıfırla gibi); silme (`DeleteProfile`) yükleme istemez. `settings.language` her profilde hesabındır; `characters`, `vendorPrices`, `nodes`, `queue`, `hints`, `safeMode` profilde değildir. Kolaylıklar'ın eski "bu karakter için ayrı ayarlar" kopyası ilk yüklemede karakterin kendi profiline (`"Ad - Sunucu"`) taşınır.
- SavedVariables `ADDON_LOADED` öncesinde okunmaz.

## Compat katmanı

Tüm "var mı yok mu" belirsizliği tek dosyada toplanır. Diğer dosyalar doğrudan riskli API çağırmaz.

```lua
Compat.has.MenuModify        -- bool
Compat.has.MinimapViewRadius
Compat.has.UserWaypoint
Compat.has.ScrollBox
Compat.has.SliceMargins
Compat.has.Settings
Compat.has.AddonCompartment

Compat.IsSecret(v)                 -- issecretvalue yoksa false
Compat.IsSpellKnown(spellID)       -- C_SpellBook.IsSpellKnown → IsPlayerSpell → IsSpellKnown
Compat.GetSpellName(spellID)       -- C_Spell.GetSpellName / C_Spell.GetSpellInfo().name
Compat.GetSpellIcon(spellID)
Compat.GetPlayerMapPosition()      -- uiMapID, x, y | nil
Compat.MapToWorld(uiMapID, x, y)   -- continentID, wx, wy | nil
Compat.GetMapName(uiMapID)         -- istemciden, çevrilmez
Compat.GetPlayerFacing()           -- radyan | nil (secret ise nil)
Compat.IsInInstance()              -- inInstance, instanceType
Compat.GetProfessionList()         -- { {skillLine, rank, max}, ... } (GetProfessions + GetProfessionInfo)
Compat.GetSkillLineRank(skillLine) -- rank, maxRank | nil (C_SkillInfo)
Compat.CoinText(copper)            -- client helper, else Util.FormatMoney with coin icons; nil if not a number
Compat.GetMinimapRadius()          -- yard | nil
Compat.NpcIdFromGUID(guid)         -- secret ise nil
-- Satıcı eylemleri (Kolaylıklar, 13, ADR-020): sadece Conveniences modülü, sadece satıcı açıkken
Compat.GetRepairCost()             -- cost, canRepair (V40)
Compat.RepairAll(useGuild)         -- RepairAllItems; true = çağrı geçti
Compat.GetGuildRepairInfo()        -- { inGuild, canRepair, withdraw (-1 = sınırsız), money } (V41)
Compat.GetBagItems()               -- { {bag, slot, itemID, quality, count, hasNoValue, locked, link} }, bags, slots (V42)
Compat.GetBagSlot(bag, slot)       -- aynı biçimde tek slot | nil; Compat.GetItemLink(itemID) -- link | nil
Compat.GetItemSellPrice(itemID)    -- bakır | nil (önbellekte yok); Compat.RequestItem(itemID)
Compat.IsMerchantOpen()            -- true/false (etkileşim yöneticisi) | nil (bilinmiyor)
Compat.SellBagItem(bag, slot)      -- savaşta ve satıcı kapalıyken reddeder (V43)
Compat.GetCursorItem()             -- itemID, link | nil; Compat.ClearCursor() (V45)
```

`/craftbuddy debug compat` komutu bu tablonun durumunu sohbete yazar.

## Performans bütçesi

- **Konum:** Ana pencere, waypoint pin'i veya Nav Pill aktifken 0.25 sn'de bir okunur (`C_Timer.NewTicker`); kimse istemiyorsa hiç okunmaz. Oyuncu hareket etmiyorsa (`PLAYER_STOPPED_MOVING` sonrası ve facing değişmiyorsa) tick atlanır.
- **Minimap pin'i:** Pozisyon güncellemesi `OnUpdate` ile, ama sadece waypoint varsa ve en fazla 30 Hz.
- **Olaylar:** bir özellik sadece açıkken dinler (ör. büyü atışı sadece eksik buff hatırlatıcısı savaşta da gösterilirken, toplama oturumu sadece çalışırken).
- **Bellek:** büyük üretilen veri (görev hedefleri, balık, yol, tarif) ilk ihtiyaçta kurulur (`ns.Data.Load*`). Hedef: < 1 MB toplam addon belleği.
- **Ölçüm:** `/craftbuddy debug perf` (`Services/Perf.lua`). Ölçüm sürerken `Util.SafeCall`/`SafeCallAs` en dıştaki her korumalı çağrının süresini `debugprofilestop` ile kaydeder; bu yüzden her olay işleyici, OnUpdate ve zamanlayıcı bu sarmalayıcılardan geçmelidir, yoksa ölçümde görünmez. Bütçe: pencere açıkken ortalama < 0.1 ms/frame.

## Hata yönetimi

- Dış dünyaya açılan her callback (olay işleyici, menü tıklaması, OnUpdate) `ns.Util.SafeCall(fn, ...)` ile sarılır. Hata olursa bir kez `|cffe8a84aCraftBuddy|r: ...` mesajı basılır, sonra o kaynak sessizce devre dışı kalır ve `/craftbuddy debug errors` ile görülebilir.
- `Compat` bir API'yi bulamazsa ilgili özellik gizlenir, Lua hatası fırlatılmaz.
- Diğer addonlarla etkileşim kuralları, yumuşak entegrasyonlar (TomTom, LibDBIcon, LibDataBroker) ve güvenli mod (`/craftbuddy safe`): **`12-COMPATIBILITY.md`**.

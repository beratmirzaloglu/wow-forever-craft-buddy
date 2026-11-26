# 11 · Yerelleştirme: Tam Türkçe ve İngilizce Destek

> **Gereksinim:** Addon baştan sona **Türkçe ve İngilizce** desteklemeli. Kullanıcının gördüğü hiçbir metin tek dilde kalmamalı.
> Kod tarafı kuralları için `craftbuddy-i18n` skill'ini yükle.

## 1. Kapsam: neler çevrilir?

| Yüzey | Çevrilir mi? | Not |
|---|---|---|
| Ana pencere (başlıklar, sidebar, sayfalar, boş durumlar, butonlar) | ✓ | |
| Hızlı menü ve CraftBuddy'nin diğer bağlam menüleri | ✓ | Menü her açılışta yeniden üretildiği için dil anında değişir |
| Waypoint pin'inin tooltip'i | ✓ | Hover anında üretilir |
| Ayarlar sayfası, ayar açıklamaları, onay pencereleri | ✓ | |
| Sohbete yazılan mesajlar (`CraftBuddy: …`), hata ve uyarı mesajları | ✓ | |
| Slash komut yardımı (`/craftbuddy help`) | ✓ | Komut adları İngilizce kalır (`/craftbuddy menu`) |
| Kısayol tuşu isimleri (Key Bindings ekranı) | ✓ | `BINDING_HEADER_CRAFTBUDDY`, `BINDING_NAME_*` global'leri dilden doldurulur. Ekran FRIZQT ile çizildiği için Türkçe adlarda `ğ ş İ` yok (ADR-014 eki, P7-4) |
| İlk açılış ekranı (dil seçimi) | ✓ | Bilerek **iki dilde birden** gösterilir |
| Minimap butonu ve Addon Compartment tooltip'i | ✓ | |
| Kopyalama penceresinin başlığı ve açıklaması | ✓ | Kopyalanan metin (bağlantı, adres) dil bağımsız |
| **Oyun terimleri:** silah, meslek, sınıf, rütbe, yetenek ağacı isimleri | ✓ | "Oyun terimleri" ayarına göre (bkz. §3) |
| **Özel isimler:** NPC adları, bölge, şehir, kıta adları | ✗ | Oyun istemcisinden gelir. Oyuncu haritada ve tabelalarda aynı ismi görsün diye **bilerek çevrilmez** |
| Addon listesindeki başlık ve açıklama (TOC) | Kısmen | İstemci `trTR` olmadığı için `## Notes` İngilizce görünür. `## Notes-trTR` yine de eklenir (zararsız) |
| Kod, yorumlar, commit'ler | ✗ | İngilizce |

## 2. Dil seçimi

WoW'un Türkçe istemcisi yok. `GetLocale()` Türk oyuncu için de `enUS`/`enGB` döner. Bu yüzden dil **CraftBuddy ayarıdır**.

| Durum | Davranış |
|---|---|
| İlk giriş (ayar yok) | Küçük bir **"Hoş geldin / Welcome"** penceresi açılır: iki büyük buton **Türkçe** · **English**. Metinler iki dilde birden. Seçim kaydedilir, pencere bir daha gelmez |
| Pencere seçim yapılmadan kapatılırsa | Varsayılan **English** (uluslararası varsayılan). Pencere bir sonraki girişte bir kez daha gösterilir, sonra gösterilmez |
| Ayarlar → Genel → Dil | `Türkçe` / `English` segmented kontrol. Seçenek isimleri her zaman kendi dillerinde yazılır |
| Slash | `/craftbuddy lang tr` · `/craftbuddy lang en` |

**Dil değişimi anında uygulanır, `/reload` gerekmez** (bkz. §6).

Uygulama (P7-5): pencere `PLAYER_LOGIN`'in sonunda, `settings.language == nil` ve `hints.languagePrompt < 2` ise açılır; her açılış sayacı bir artırır. ✕ hiçbir şey kaydetmez (arayüz İngilizce kalır). Pencere açıkken dil başka yoldan seçilirse (`/craftbuddy lang tr`, Ayarlar) bu da cevap sayılır ve pencere kapanır. Dürbün menüsü ipucu (07 §6) pencere kapandıktan sonra, seçilen dilde; pencere gelmeyen girişlerde yükleme satırından hemen sonra, hesap başına bir kez.

SavedVariables:
```lua
CraftBuddyDB.settings.language  = nil | "trTR" | "enUS"   -- nil = henüz seçilmedi
CraftBuddyDB.settings.gameTerms = "translated" | "original" -- sadece trTR'de anlamlı
CraftBuddyDB.hints.languagePrompt = 0 | 1 | 2                -- kaç kez gösterildi
```

## 3. Oyun terimleri ayarı

Türk oyuncuların çoğu oyun terimlerini İngilizce kullanır ("Polearm", "Blacksmithing", "Warrior"). Oyunun kendi pencereleri de (eğitmen penceresi, meslek kitabı) İngilizce'dir. Bu yüzden Türkçe arayüzde oyun terimleri için ayrı bir seçenek vardır:

**Ayarlar → Genel → Oyun terimleri:** `Türkçe` (varsayılan) · `Orijinal (İngilizce)`

| Terim türü | Türkçe | Orijinal |
|---|---|---|
| Silah | İki El Kılıç | Two-Handed Swords |
| Meslek | Demircilik | Blacksmithing |
| Sınıf | Savaşçı | Warrior |
| Rütbe | Uzman | Expert |

- Ayar sadece dil Türkçe iken görünür. İngilizce'de terimler zaten orijinaldir.
- Kod tarafında oyun terimleri `L:Term("WEAPON_SWORD_2H")` ile istenir, düz `L.KEY` ile değil (bkz. §5).

## 4. Sözlük (Glossary)

Tek doğruluk kaynağı bu tablodur. Yeni bir terim eklenince önce buraya, sonra iki dil dosyasına eklenir.

### 4.1 Silahlar (`WEAPON_*`)

| Anahtar | Türkçe | English |
|---|---|---|
| `WEAPON_AXE_1H` | Tek El Balta | One-Handed Axes |
| `WEAPON_AXE_2H` | İki El Balta | Two-Handed Axes |
| `WEAPON_MACE_1H` | Tek El Topuz | One-Handed Maces |
| `WEAPON_MACE_2H` | İki El Topuz | Two-Handed Maces |
| `WEAPON_SWORD_1H` | Tek El Kılıç | One-Handed Swords |
| `WEAPON_SWORD_2H` | İki El Kılıç | Two-Handed Swords |
| `WEAPON_POLEARM` | Mızrak | Polearms |
| `WEAPON_STAFF` | Asa | Staves |
| `WEAPON_DAGGER` | Hançer | Daggers |
| `WEAPON_FIST` | Yumruk Silahı | Fist Weapons |
| `WEAPON_BOW` | Yay | Bows |
| `WEAPON_CROSSBOW` | Arbalet | Crossbows |
| `WEAPON_GUN` | Tüfek | Guns |
| `WEAPON_THROWN` | Fırlatma Silahı | Thrown |

### 4.2 Meslekler (`PROF_*`) ve rütbeler (`RANK_*`)

| Anahtar | Türkçe | English |
|---|---|---|
| `PROF_ALCHEMY` | Simya | Alchemy |
| `PROF_BLACKSMITHING` | Demircilik | Blacksmithing |
| `PROF_ENCHANTING` | Efsunculuk | Enchanting |
| `PROF_ENGINEERING` | Mühendislik | Engineering |
| `PROF_HERBALISM` | Bitki Toplama | Herbalism |
| `PROF_LEATHERWORKING` | Deri İşçiliği | Leatherworking |
| `PROF_MINING` | Madencilik | Mining |
| `PROF_SKINNING` | Deri Yüzme | Skinning |
| `PROF_TAILORING` | Terzilik | Tailoring |
| `PROF_COOKING` | Aşçılık | Cooking |
| `PROF_FIRST_AID` | İlk Yardım | First Aid |
| `PROF_FISHING` | Balıkçılık | Fishing |
| `RANK_APPRENTICE` | Çırak | Apprentice |
| `RANK_JOURNEYMAN` | Kalfa | Journeyman |
| `RANK_EXPERT` | Uzman | Expert |
| `RANK_ARTISAN` | Usta | Artisan |
| `RANK_MASTER` | Üstat | Master |

### 4.3 Sınıflar (`CLASS_*`)

| Anahtar | Türkçe | English |
|---|---|---|
| `CLASS_WARRIOR` | Savaşçı | Warrior |
| `CLASS_PALADIN` | Paladin | Paladin |
| `CLASS_HUNTER` | Avcı | Hunter |
| `CLASS_ROGUE` | Haydut | Rogue |
| `CLASS_PRIEST` | Rahip | Priest |
| `CLASS_SHAMAN` | Şaman | Shaman |
| `CLASS_MAGE` | Büyücü | Mage |
| `CLASS_WARLOCK` | Kara Büyücü | Warlock |
| `CLASS_DRUID` | Druid | Druid |

> Sınıf isimleri oyun istemcisinden (`LOCALIZED_CLASS_NAMES_MALE`) **alınmaz**, çünkü istemci her zaman İngilizce döner.

### 4.3b Yetenek ağaçları (`SPEC_*`, gear advisor, P15)

`L:Term` ile: "Orijinal" modda İngilizce adlar.

| Anahtar | Türkçe | English |
|---|---|---|
| `SPEC_LEVELING` | Seviye atlama | Leveling |
| `SPEC_ARMS` / `SPEC_FURY` / `SPEC_PROTECTION` | Silah Ustalığı / Öfke / Koruma | Arms / Fury / Protection |
| `SPEC_HOLY` / `SPEC_RETRIBUTION` | Kutsal / İntikam | Holy / Retribution |
| `SPEC_BEAST_MASTERY` / `SPEC_MARKSMANSHIP` / `SPEC_SURVIVAL` | Hayvan Ustalığı / Nişancılık / Hayatta Kalma | Beast Mastery / Marksmanship / Survival |
| `SPEC_ASSASSINATION` / `SPEC_COMBAT` / `SPEC_SUBTLETY` | Suikast / Dövüş / Gizlilik | Assassination / Combat / Subtlety |
| `SPEC_DISCIPLINE` / `SPEC_SHADOW` | Disiplin / Gölge | Discipline / Shadow |
| `SPEC_ELEMENTAL` / `SPEC_ENHANCEMENT` / `SPEC_RESTORATION` | Elemental / Güçlendirme / Onarım | Elemental / Enhancement / Restoration |
| `SPEC_ARCANE` / `SPEC_FIRE` / `SPEC_FROST` | Gizem / Ateş / Buz | Arcane / Fire / Frost |
| `SPEC_AFFLICTION` / `SPEC_DEMONOLOGY` / `SPEC_DESTRUCTION` | Lanet / Şeytanbilim / Yıkım | Affliction / Demonology / Destruction |
| `SPEC_BALANCE` / `SPEC_FERAL` | Denge / Vahşi Dövüş | Balance / Feral Combat |

### 4.3c Meslek uzmanlıkları (`PSPEC_*`)

`L:Term` ile (`SPEC_*` yetenek ağaçlarıdır).

| Anahtar | Türkçe | English |
|---|---|---|
| `PSPEC_ARMORSMITH` / `PSPEC_WEAPONSMITH` | Zırh Demircisi / Silah Demircisi | Armorsmith / Weaponsmith |
| `PSPEC_HAMMERSMITH` / `PSPEC_AXESMITH` / `PSPEC_SWORDSMITH` | Çekiç Ustası / Balta Ustası / Kılıç Ustası | Master Hammersmith / Master Axesmith / Master Swordsmith |
| `PSPEC_DRAGONSCALE` / `PSPEC_ELEMENTAL` / `PSPEC_TRIBAL` | Ejderha Pulu / Elemental / Kabile Deri İşçiliği | Dragonscale / Elemental / Tribal Leatherworking |
| `PSPEC_GNOMISH` / `PSPEC_GOBLIN` | Gnom Mühendisliği / Goblin Mühendisliği | Gnomish Engineering / Goblin Engineering |

### 4.4 Arayüz terimleri

| Anahtar | Türkçe | English |
|---|---|---|
| `DUNGEON_DESC_<anahtar>` | Zindan başına bir cümle, CraftBuddy'nin kendi sözleri; yer adları oyundaki gibi, ek almadan | One line per dungeon, CraftBuddy's own words |
| `ROUTE_GO_*` | Uçuş ustasına git · Gemiye git · Zeplin kulesine git · Hava gemisine git | Go to the flight master · Go to the boat · Go to the zeppelin tower · Go to the airship |
| `ROUTE_WALK` / `ROUTE_FLY` / `ROUTE_BOAT` / `ROUTE_ZEPPELIN` / `ROUTE_AIRSHIP` | Yürü · Uç · Gemiye bin · Zepline bin · Hava gemisine bin | Walk · Fly · Take the boat · Take the zeppelin · Take the airship |
| `ROUTE_KIND_*` | Yürü · Uçuş · Gemi · Zeplin · Hava gemisi | Walk · Flight · Boat · Zeppelin · Airship |
| `ROUTE_STEP_TITLE` | {step} · {place} (yer adı oyundaki gibi, ek almadan) | {step} · {place} |
| `MODULE_CONVENIENCES_TITLE` | Kolaylıklar | QoL (kullanıcı kararı 2026-11-13; önce Conveniences) |
| `MODULE_CONVENIENCES_NAV` | Kolaylıklar | QoL (2.0'a kadar Helpers, sonra Conveniences) |
| `MODULE_PROFESSIONS_TITLE` (P20) | Meslekler | Professions |
| `FISHING_CARD` / `FISHING_SOUND_CARD` | Tek tuşla balık / Ses güçlendirici | One-key fishing / Sound enhancer |
| `SESSION_CARD` / `SESSION_HISTORY_CARD` | Toplama oturumu / Geçmiş | Gathering session / History |
| `SESSION_COUNT_*` | Yakalanan · Damar · Bitki · Deri · Yağma | Catches · Nodes · Herbs · Skins · Loots |
| `SESSION_PRICE_*` | Müzayede · Satıcı | Auction house · Vendor |
| `SESSION_PER_HOUR` | {value}/sa | {value}/h |
| `SESSION_WHEN` | {day}.{month} {hour}:{minute} | {month}/{day} {hour}:{minute} |
| `CONV_SOURCE_GUILD_FIRST` | Önce lonca | Guild first |
| `CONV_SOURCE_GUILD_ONLY` | Sadece lonca | Guild only |
| `CONV_SOURCE_OWN` | Kendi param | My gold |
| `CONV_REPAIR_TITLE` | Otomatik tamir | Auto-repair |
| `CONV_JUNK_TITLE` | Çöpleri otomatik sat | Auto-sell junk |
| `CONV_JUNK_NEVER` / `CONV_JUNK_ALWAYS` | Asla satma / Her zaman sat | Never sell / Always sell |
| `CONV_JUNK_BUYBACK` | Geri alınabilir sınır | Buyback-safe limit |
| `CONV_REPAIR_SOURCE` | Para kaynağı | Pay with |
| (terim) junk | çöp (gri eşya; Poor kalite) | junk (grey items) |
| (terim) guild bank | lonca bankası | guild bank |
| (terim) buyback | geri alım | buyback |
| `CONV_LOOT_TITLE` | Hızlı yağma | Fast loot |
| (terim) loot | yağma, yağmalamak | loot |
| `MODULE_QUESTS_TITLE` | Görevler | Quests |
| `QUESTS_ACCEPT_TITLE` / `QUESTS_TURNIN_TITLE` | Otomatik kabul / Otomatik teslim | Auto-accept / Auto turn-in |
| `QUESTS_NAMEPLATES_TITLE` | Nameplate görev işareti | Quest marks on nameplates |
| (terim) turn in | teslim etmek | turn in |
| (terim) nameplate | nameplate (çevrilmez; oyuncular böyle bilir) | nameplate |
| (terim) grey quest | gri görev (seviyene göre çok kolay) | grey quest |
| `MODULE_INFOBAR_TITLE` | Bilgi çubuğu | Info Bar |
| (terim) durability | dayanıklılık | durability |
| (stat) Stamina | Dayanım (dayanıklılık durability'dir) | Stamina |
| (stat) Strength / Agility / Intellect / Spirit | Güç / Çeviklik / Zekâ / Ruh | aynı |
| (stat) Armor / damage per second | Zırh / saniye başı hasar | aynı |
| (terim) latency | ping | latency |
| `MODULE_SKILLS_TITLE` | Bufflar (2.0'a kadar Yetenekler) | Buffs (2.0'a kadar Skills) |
| `BUFFS_TITLE` | Eksik bufflar | Missing buffs |
| (terim) buff | buff (çevrilmez) | buff |
| (terim) weapon enchant | silah büyüsü (poison, imbue, yağ, bileği taşı) | weapon enchant |
| (oyun verisi) buff ve büyü adları | istemciden, çevrilmez (ADR-023) | from the client |
| `SECTION_YOUR_PROFESSIONS` | Senin mesleklerin | Your professions |
| `PROF_GROUP_PRIMARY` | Ana meslekler | Primary professions |
| `PROF_GROUP_GATHERING` | Toplayıcı meslekler | Gathering professions |
| `PROF_GROUP_SECONDARY` | İkincil meslekler | Secondary professions |
| `LIST_COMMA`, `LIST_SEPARATOR` | `, ` / ` · ` | `, ` / ` · ` |
| `BADGE_NEAREST` | EN YAKIN | NEAREST |
| `ACTION_DIRECTIONS` | Yol tarifi | Directions |
| `ACTION_WAYPOINT` | Waypoint kur | Set waypoint |
| `LOCK_LEVEL` | Seviye {level} | Level {level} |
| `LOCK_TALENT` | Talent gerekli | Talent required |
| `DIR_N` … `DIR_NW` | kuzey, kuzeydoğu, doğu, güneydoğu, güney, güneybatı, batı, kuzeybatı | north, northeast, east, southeast, south, southwest, west, northwest |
| `DISTANCE_YARDS` | {yards} yd | {yards} yd |
| `DISTANCE_KYARDS` | {yards}k yd | {yards}k yd |
| `PLACE` | {map} · {coords} | {map} · {coords} |
| `THREAT_MOBS` / `THREAT_MOBS_TITLE` | Diğer yaratıklar | Other mobs |
| `GEAR_REASON_CLASS` | CraftBuddy: başka bir sınıfın eşyası | CraftBuddy: an item for another class |
| `COMPAT_OPTIONS` | Oyun ayarlarındaki giriş | Game Options entry |
| `OPTIONS_PANEL_OPEN` | CraftBuddy ayarlarını aç | Open CraftBuddy settings |
| `MODULE_INTERFACE_TITLE` (P23) | Oyun çubukları (2.0'a kadar Arayüz) | Game bars (2.0'a kadar Interface) |
| `MODULE_COMBATTEXT_TITLE` (P23) | Hasar sayıları (2.0'a kadar Savaş Yazısı) | Damage numbers (2.0'a kadar Combat Text) |
| `NAV_HOME` | Genel bakış | Overview |
| `NAV_REMINDERS` / `REMINDERS_TAB` | Hatırlatıcılar / Bildirimler | Reminders / Notifications |
| `NAV_SCREEN` | Ekran | Screen |
| `GROUP_EXPLORE` / `GROUP_CHARACTER` / `GROUP_UTILITY` | Keşif / Karakter / Araçlar (büyük harfle) | Explore / Character / Utility |
| `REMINDER_LINK` | Hatırlatıcı · {state} | Reminder · {state} |
| `ACTION_TURN_OFF_HERE` | CraftBuddy'de kapat | Turn off in CraftBuddy |
| `PRESET_SIMPLE` / `PRESET_RECOMMENDED` / `PRESET_CUSTOM` | Sade / Önerilen / Kendim seçeceğim | Simple / Recommended / I'll choose |
| `SETTINGS_TAB_*` | Genel · Harita ve yol · Modüller · Uyumluluk · Veri ve hakkında | General · Map and route · Modules · Compatibility · Data and about |
| `LAYOUT_MODE` / `LAYOUT_GRID` | Yerleşim modu / Izgara | Layout mode / Grid |
| `SEARCH_SETTINGS` / `SEARCH_NEAREST_TITLE` / `SEARCH_PAGES` | Ayarlar · En yakın · Sayfalar | Settings · Nearest · Pages |
| `INFOBAR_PREVIEW_TITLE` / `BADGE_SAMPLE` | Önizleme / ÖRNEK | Preview / SAMPLE |
| (terim) layout mode | yerleşim modu (oyunun "Düzen Modu"ndan ayrı) | layout mode (not the game's Edit Mode) |

## 5. Locale sistemi (`Core/Locale.lua`)

### 5.1 Dosyalar

```
CraftBuddy/Locales/
├─ enUS.lua     -- TEMEL dil. Her anahtar burada olmak ZORUNDA.
└─ trTR.lua     -- Her anahtar burada da olmak zorunda (parite testi, §8)
```

```lua
-- Locales/trTR.lua
local _, ns = ...
ns.Locale:Register("trTR", {
  MODULE_GEAR_TITLE    = "Ekipman",
  SUMMARY_SOLD         = { other = "{count} çöp eşya satıldı: {money}" },
  LOCK_LEVEL           = "Seviye {level}",
  WEAPON_SWORD_2H      = "İki El Kılıç",
  -- …
})
```

### 5.2 API

```lua
local L = ns.L

L.KEY                                  -- düz metin (mevcut dilde, yoksa enUS, yoksa anahtarın kendisi + debug uyarısı)
L:F("LOCK_LEVEL", { level = 20 })      -- isimli yer tutucular: "Seviye 20" / "Level 20"
L:P("SUMMARY_SOLD", 3, { money = m }) -- çoğul: EN "Sold 3 junk items for …", TR "3 çöp eşya satıldı: …"
L:Term("WEAPON_SWORD_2H")              -- oyun terimi: gameTerms="original" ise enUS değeri
L:Original("WEAPON_SWORD_2H")          -- her zaman enUS değeri; yer tutucu alabilir
ns.Locale:Get()                        -- "trTR" | "enUS"
ns.Locale:Set("enUS")                  -- anında uygular, CRAFTBUDDY_LANGUAGE_CHANGED yayınlar
ns.Locale:SetPseudo(true)              -- pseudo-loc (§8): kaydedilmez, CRAFTBUDDY_LANGUAGE_CHANGED yayınlar
```

- `L` bir **proxy tablodur**: her erişimde o anki dilden okur. Dil değişince eski referanslar da yeni dili verir.
- **Yer tutucular isimlidir** (`{level}`, `{zone}`, `{count}`), sıralı `%s` değil. Türkçe ve İngilizce cümle dizilişi farklıdır.
- **Çoğul:** İngilizce `{ one = "…", other = "…" }`. Türkçe'de sayıdan sonra çoğul eki gelmez, sadece `other` yeterlidir.

### 5.3 Yasaklar

- **Dosya yüklenirken metni yerel değişkene kopyalamak yasak:** `local TITLE = L.TITLE` dil değişince güncellenmez. Metin her zaman kullanım anında okunur.
- **Metni parça parça birleştirmek yasak:** `L.LEVEL .. " " .. n` yerine `L:F("LOCK_LEVEL", { level = n })`.
- **Türkçe ekleri değişkene yapıştırmak yasak:** `"{zone}'de balık tut"` gibi kalıplar adın son ünlüsüne göre bozulur ("Elwynn Forest'te" ama "Durotar'da"). Cümleyi ek gerektirmeyecek şekilde kur: `Bölge: {zone}`, `{zone} · 3 su`.
- **Ok karakteri (`→`, `←`) ve Inter'de olmayan simgeler yasak:** oyun `→`'yu Inter'de glif olmasına rağmen bazı boyutlarda kutu olarak çizdi (0.2.0-test.8, rehber özeti), `▾` Inter'de hiç yok. Beceri aralığı `47-300` (rehberlerin yazdığı gibi), yol ve menü yolu `Ayarlar > Özellikler`, açılır işaret `edge-arrow` dokusu. Kontrol: `tests/fonts_spec.lua` her locale karakterinin üç Inter dosyasında da olduğuna bakar ve okları reddeder.
- Kullanıcıya görünen hiçbir string literal Lua dosyalarında bulunmaz (`Locales/` hariç). Kontrol: `tests/locale_spec.lua` + grep (§8).

## 6. Anında dil değişimi

`ns.Locale:Set(lang)` çağrıldığında:

1. Proxy yeni sözlüğe döner.
2. `CRAFTBUDDY_LANGUAGE_CHANGED` yayınlanır.
3. **Statik metinler** otomatik yenilenir: widget'lar metni `ns.UI.Text.Set(fontString, key, args)` ile atar. Bu yardımcı fontString'i bir kayda ekler ve mesaj gelince yeniden uygular. Diğer biçimler: `Text.SetUpper` (bölüm başlıkları, `Util.Upper` ile dile göre büyük harf), `Text.SetTerm` (oyun terimi, terim modu değişince de yenilenir). Kayıt zayıf referanslıdır (atılan frame'ler tutulmaz). Metni başka kod `SetText` ile değiştirmişse o fontString bir sonraki değişimde kayıttan düşer; dinamik metne geçen havuz satırları `Text.Clear(fs)` çağırır.
4. **Dinamik içerik** (listeler, kartlar) sayfa görünürse `Page:Refresh()` ile, görünmezse bir sonraki `OnPageShow`'da yenilenir.
5. **Hızlı menü, pin tooltip'i, bağlam menüleri** zaten açılış anında üretildiği için ek iş gerekmez.
6. **Kısayol isimleri:** `BINDING_HEADER_CRAFTBUDDY` ve `BINDING_NAME_*` global'leri yeniden atanır.
7. Sohbete tek satır: `CraftBuddy: Dil Türkçe olarak ayarlandı.` / `CraftBuddy: Language set to English.`

## 7. Biçimlendirme kuralları

| Ne | Türkçe | English | Not |
|---|---|---|---|
| Ondalık ayırıcı | `,` | `.` | `Util.FormatNumber` dile göre |
| Binlik ayırıcı | `.` | `,` | `1.234 yd` / `1,234 yd` |
| Mesafe | `412 yd`, `1,2k yd` | `412 yd`, `1.2k yd` | Birim her iki dilde `yd` |
| Koordinat | `57.2, 57.6` | `57.2, 57.6` | **İki dilde de nokta.** Oyunun ve diğer addonların gösterimiyle aynı olsun, virgül ayırıcıyla karışmasın diye |
| Para | `Compat.CoinText`: `1[a] 32[g]` coin ikonlarıyla | aynı | İkonlu, dil bağımsız; altın kısmında binlik ayırıcı dile göre. İstemcinin yardımcısı yoksa (Forever, V54) `Util.FormatMoney` |
| Yüzde | `%100` | `100%` | Türkçe'de işaret sayının önünde: `VALUE_PERCENT`, `Slider.Percent` |
| Büyük harf | `Util.Upper(s)` → `i→İ`, `ı→I` | `string.upper` | `Util.Upper` dile göre doğru fonksiyonu seçer |
| Alfabetik sıralama | `Util.Compare(a, b)`: Türkçe harf sırası (a b c ç d e f g ğ h ı i j … ö … ş … ü) | standart | Meslek listesi vb. görünen isme göre sıralanır |
| Saat/tarih (oturum geçmişi) | `15.10.2026 14:30` | `2026-10-15 14:30` | |

## 8. Kalite güvencesi

- **Parite testi** (`tests/locale_spec.lua`): `enUS` ve `trTR` anahtar kümeleri **birebir aynı** olmalı. Yer tutucu isimleri de aynı olmalı (`{level}` bir dilde var, diğerinde yoksa test kırılır). Çoğul tablolarında `other` zorunlu.
- **Hardcode metin taraması:** `CraftBuddy/` altında `Locales/` dışındaki dosyalarda `SetText("` ile başlayan literal kullanımını arayan test.
- **Eksik anahtar uyarısı:** debug modda eksik anahtar bir kez sohbete yazılır. `/craftbuddy debug locale` eksik ve kullanılmayan anahtarları listeler.
- **Font:** Oyunun varsayılan fontu (FRIZQT) `ğ ş İ` çizmez (V27). CraftBuddy metni sadece CraftBuddy font objeleriyle çizilir (Inter → ARIALN). Blizzard'ın çizdiği yüzeylerdeki sınırlamalar: ADR-014.
- **Uzun metin testi (pseudo-loc):** `/craftbuddy debug locale long` her metni %35 uzatır ve işaretler (`[!! Kolaylıklar ~~~~ !!]`: görünen karakter sayısının %35'i kadar `~`, yukarı yuvarlanır). Dönüşüm yer tutucular doldurulmadan önce şablona uygulanır, bu yüzden `L:F`, `L:P`, `L:Term` aynen çalışır; iç içe terimler kendi işaretini taşır (`[!! [!! Mage ~~ !!] Trainer ~~~ !!]`). Harf içermeyen metinler (ayırıcılar, tek yer tutucu) değişmez. `/reload` gerektirmez (`CRAFTBUDDY_LANGUAGE_CHANGED`), kaydedilmez; komut tekrar çalıştırılınca veya `/reload` ile kapanır. İşaretsiz kalan metin `L`'den gelmiyor demektir (NPC ve yer adları hariç). Taşan, kesilen, üst üste binen her metin düzeltilir.
- **Manuel geçiş:** her kilometre taşında tüm ekranlar iki dilde ve iki terim modunda gezilir (`09-TESTING.md`).

## 9. Kabul kriterleri

- [ ] İlk girişte dil seçim penceresi çıkar, seçim kaydedilir.
- [ ] Ayarlardan dil değişince ana pencere, açık sayfa, hızlı menü, pin tooltip'i, sohbet mesajları ve kısayol isimleri **reload olmadan** yeni dile geçer.
- [ ] Türkçe + "Orijinal" terim modunda silah, meslek, sınıf ve rütbe isimleri İngilizce, geri kalan arayüz Türkçe.
- [ ] Türkçe + "Türkçe" terim modunda tooltip'lerde "Oyundaki adı" satırı görünür.
- [ ] Hiçbir yerde ham anahtar (`WEAPON_SWORD_2H`) veya karışık dil görünmez.
- [ ] `tests/locale_spec.lua` geçer.
- [ ] Pseudo-loc modunda hiçbir metin taşmaz.

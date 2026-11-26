# 03 · Veri Modeli ve Veri Hattı

CraftBuddy 3.0'dan beri **NPC veritabanı taşımaz** (ADR-060): eğitmen, satıcı ve hizmet NPC'lerinin yerini bulmak Questie'nin işidir. CraftBuddy'nin verisi iki türdür:

- **Elle tutulan statik tablolar:** küçük, dil bağımsız, `tests/` ile doğrulanan dosyalar.
- **Üretilen veri:** `tools/build-data/` içindeki veri hatlarının dış kaynaklardan (QuestieDB, CMaNGOS classic-db, Forever istemcisinin tabloları) yazdığı `Generated.lua` dosyaları. Elle düzenlenmez.

## 1. Veri dosyaları

| Dosya | Tür | Okuyan | Ayrıntı |
|---|---|---|---|
| `Data/Enums.lua` | statik | her yer | §2 |
| `Data/WeaponSkills.lua`, `Data/WeaponRules.lua` | statik | Ekipman | §3 |
| `Data/Professions.lua` | statik | Meslekler, Genel bakış | §4 |
| `Data/Buffs.lua` | statik | Yetenekler (eksik buff ve takip yeteneği) | `17-FEATURE-SKILLS.md` §Veri |
| `Data/StatWeights.lua` | statik | Ekipman | `20-FEATURE-GEAR.md` §Ağırlıklar |
| `Data/Presets.lua` | statik | İlk kurulum | `25-UI-REDESIGN.md` §7 |
| `Data/Support.lua` | statik | Destek sayfası | `04-UI-UX.md` §4.10 |
| `Data/GatherNodes.lua` | statik (elle) | Klasik maden ve bitkilerin istediği beceri, İngilizce adıyla (ışıltılar: uzaktan "yapamazsın" imleci) | `24-FEATURE-PROFESSIONS.md` §Işıltılar |
| `Data/Containers.lua` | üretilen | Balıkla çıkan kapların ortalama içeriği | `24-FEATURE-PROFESSIONS.md` §Toplama oturumu |
| `Data/Quests/Generated.lua` | üretilen | Nameplate görev işareti | `15-FEATURE-QUESTS.md` §Veri |
| `Data/Fishing/Generated.lua` | üretilen | Nerede balık tutulur | `24-FEATURE-PROFESSIONS.md` §Nerede tutulur |
| `Data/Recipes/Generated.lua` | üretilen | Meslek yol planı | `24-FEATURE-PROFESSIONS.md` §Yol planı |
| `Data/Recipes/Sources.lua` | üretilen | Eksik tarifler (satıcı, düşüş, görev, eğitmen), görevle açılan uzmanlıklar (`specs`: elle seçenekler, görev ve verenleri QuestieDB'den) ve meslek eşyaları (`profItems`) | `24-FEATURE-PROFESSIONS.md` §Eksik tarifler |
| `Data/NoDisenchant.lua` | üretilen | Disenchant (bozulamayan yeşil-mor eşyalar: büyücülük asaları, PvP ödülleri) | `24-FEATURE-PROFESSIONS.md` §Enchant düğmesi, Disenchant sekmesi |
| `Data/Travel/Generated.lua`, `Data/Travel/Paths.lua` | üretilen | Yol tarifi | `22-FEATURE-ROUTES.md` §Veri |

## 2. Ortak sabitler (`Data/Enums.lua`)

Diğer veri dosyaları ve servisler anahtarları buradan alır, string'leri tekrar yazmaz:

| Alan | İçerik |
|---|---|
| `CLASSES` | Class token'ları, Classic sırasıyla (`UnitClass`'ın ikinci dönüşü) |
| `WEAPONS` | Eğitmenden öğrenilen 14 silah anahtarı, 3.1 tablosu sırasıyla |
| `PROFESSIONS` | 12 meslek anahtarı, 4. bölüm sırasıyla |
| `PROFESSION_GROUP` | `primary`, `gathering`, `secondary` |
| `FACTION_CODE` | Oyuncu fraksiyonunu (`UnitFactionGroup`) koda çevirir: `"A"`, `"H"`; nötr oyuncunun kodu yoktur |
| `LOCK_REASON` | Class'ın kullanabildiği ama henüz kullanamadığı silahın sebebi: `LEVEL`, `TALENT`. Metni `LOCK_<SEBEP>` anahtarıdır |

## 3. Silah verisi

Ekipman modülü (`20-FEATURE-GEAR.md`) bir silahı önerirken class'ın onu kullanıp kullanamayacağını ve karakterin o silah yeteneğini bilip bilmediğini bu iki tablodan okur. 3.0'da Silahlar sekmesi ve silah eğitmeni listesi kaldırıldı (ADR-060); tablolar sadece bunun için kaldı.

### 3.1 Silah yetenekleri (`Data/WeaponSkills.lua`)

> Spell ID'leri Classic Era değerleridir. **V12 ✓, V13 ✓ (P0-2):** hepsi Forever'da Classic adını verir; bilinen silahı `IsPlayerSpell` ve `C_SpellBook.IsSpellKnown` doğru bildirir.

| Anahtar | Spell ID | Skill line | İsim (enUS) | Maliyet | Min. seviye |
|---|---|---|---|---|---|
| `AXE_1H` | 196 | 44 | One-Handed Axes | 10s | 1 |
| `AXE_2H` | 197 | 172 | Two-Handed Axes | 10s | 1 |
| `MACE_1H` | 198 | 54 | One-Handed Maces | 10s | 1 |
| `MACE_2H` | 199 | 160 | Two-Handed Maces | 10s | 1 |
| `POLEARM` | 200 | 229 | Polearms | **1g** | **20** |
| `SWORD_1H` | 201 | 43 | One-Handed Swords | 10s | 1 |
| `SWORD_2H` | 202 | 55 | Two-Handed Swords | 10s | 1 |
| `STAFF` | 227 | 136 | Staves | 10s | 1 |
| `BOW` | 264 | 45 | Bows | 10s | 1 |
| `GUN` | 266 | 46 | Guns | 10s | 1 |
| `DAGGER` | 1180 | 173 | Daggers | 10s | 1 |
| `THROWN` | 2567 | 176 | Thrown | 10s | 1 |
| `CROSSBOW` | 5011 | 226 | Crossbows | 10s | 1 |
| `FIST` | 15590 | 473 | Fist Weapons | 10s | 1 |

Wand (5009) eğitmenden öğrenilmez. Bu yüzden listede yoktur.

**Skill line** (V14): `C_SkillInfo.GetSkillLineInfoByID(skillLine)` bilinen silahın değerini verir (`rank` / `maxRank`, örn. 25/30), bilinmeyende `nil`. Forever'da 173 (Daggers) doğrulandı; diğerleri Classic SkillLine değerleridir. Sadece bilgi amaçlı; "biliyor mu" kararı spell ID ile verilir.

```lua
ns.Data.WeaponSkills = {
  SWORD_2H = { spell = 202, skillLine = 55, cost = 1000, minLevel = 1, nameKey = "WEAPON_SWORD_2H",
               iconFallback = "Interface\\Icons\\INV_Sword_39" },
  POLEARM  = { spell = 200, skillLine = 229, cost = 10000, minLevel = 20, nameKey = "WEAPON_POLEARM",
               iconFallback = "Interface\\Icons\\INV_Spear_06" },
  -- ...
}
-- Maliyet bakır cinsinden (10s = 1000, 1g = 10000).
-- İkon önce Compat.GetSpellIcon(spell) ile alınır, yoksa iconFallback.
```

### 3.2 Class kuralları (`Data/WeaponRules.lua`)

> Classic Era kuralları. Forever "her class için değişiklik" vaat ediyor. **V32 ile doğrula.** Tablo veri olduğu için değişiklik tek satırdır.

| Class | Kullanabildiği (eğitmenden öğrenilebilir) silahlar |
|---|---|
| WARRIOR | AXE_1H, AXE_2H, MACE_1H, MACE_2H, SWORD_1H, SWORD_2H, POLEARM, STAFF, DAGGER, FIST, BOW, CROSSBOW, GUN, THROWN |
| PALADIN | AXE_1H, AXE_2H, MACE_1H, MACE_2H, SWORD_1H, SWORD_2H, POLEARM |
| HUNTER | AXE_1H, AXE_2H, SWORD_1H, SWORD_2H, POLEARM, STAFF, DAGGER, FIST, BOW, CROSSBOW, GUN, THROWN |
| ROGUE | DAGGER, SWORD_1H, MACE_1H, FIST, BOW, CROSSBOW, GUN, THROWN |
| PRIEST | MACE_1H, STAFF, DAGGER |
| SHAMAN | AXE_1H, MACE_1H, STAFF, DAGGER, FIST · *AXE_2H, MACE_2H: "Two-Handed Axes and Maces" talent'ı (spell 16269) gerekir* |
| MAGE | STAFF, DAGGER, SWORD_1H |
| WARLOCK | STAFF, DAGGER, SWORD_1H |
| DRUID | STAFF, MACE_1H, MACE_2H, DAGGER, FIST |

```lua
ns.Data.WeaponRules = {
  SHAMAN = {
    AXE_1H = true, MACE_1H = true, STAFF = true, DAGGER = true, FIST = true,
    AXE_2H  = { requiresSpell = 16269, reason = "TALENT" },
    MACE_2H = { requiresSpell = 16269, reason = "TALENT" },
  },
  -- true = koşulsuz kullanılabilir; tablo = koşullu
  -- reason: Enums.LOCK_REASON değeri; rozet metni L["LOCK_" .. reason] (LOCK_TALENT)
  -- Listede olmayan silah = bu class için ASLA gösterilmez
}
```

Irk bazlı kural yoktur (Classic'te silah öğrenimi class'a bağlıdır). Irk sadece başlangıç silahlarını belirler. Bunu `Compat.IsSpellKnown` zaten yakalar.

## 4. Meslekler (`Data/Professions.lua`)

| Anahtar | Grup | İkon spell (Apprentice) | Skill line | Yedek ikon |
|---|---|---|---|---|
| ALCHEMY | primary | 2259 | 171 | `Trade_Alchemy` |
| BLACKSMITHING | primary | 2018 | 164 | `Trade_BlackSmithing` |
| ENCHANTING | primary | 7411 | 333 | `Trade_Engraving` |
| ENGINEERING | primary | 4036 | 202 | `Trade_Engineering` |
| HERBALISM | gathering | 2366 | 182 | `Trade_Herbalism` |
| LEATHERWORKING | primary | 2108 | 165 | `Trade_LeatherWorking` |
| MINING | gathering | 2575 | 186 | `Trade_Mining` |
| SKINNING | gathering | 8613 | 393 | `INV_Misc_Pelt_Wolf_01` |
| TAILORING | primary | 3908 | 197 | `Trade_Tailoring` |
| COOKING | secondary | 2550 | 185 | `INV_Misc_Food_15` |
| FIRST_AID | secondary | 3273 | 129 | `Spell_Holy_SealOfSacrifice` |
| FISHING | secondary | 7620 | 356 | `Trade_Fishing` |
| LOCKPICKING | secondary | 1804 | 633 | `Spell_Nature_MoonKey` |

**Skill line:** `GetProfessionInfo` yedinci dönüşü (V15). Oyuncunun mesleklerini CraftBuddy anahtarına çevirmek için kullanılır ("Senin mesleklerin"). Forever'da 171 (Alchemy) ve 182 (Herbalism) doğrulandı; diğerleri Classic SkillLine değerleridir.

```lua
-- Dizi: sayfa sırası görünen isme göre çalışma anında sıralanır.
ns.Data.Professions = {
  { key = "ALCHEMY", group = "primary", spell = 2259, skillLine = 171, nameKey = "PROF_ALCHEMY",
    iconFallback = "Interface\\Icons\\Trade_Alchemy" },
  -- ...
}
ns.Data.ProfessionByKey      -- key → kayıt
ns.Data.ProfessionBySkillLine -- skillLine → kayıt
```

Forever 2027 yazında meslek güncellemesi planlıyor. Yeni meslek gelirse bu tabloya bir satır ve iki dil anahtarı eklemek yeterli olmalı.

## 5. Veri hattı (`tools/build-data/`)

Veri hatları **Lua 5.1** (ve dış tabloları indiren birkaç **Node** betiği) ile yazılır. Her biri tek bir `Generated.lua` yazar, deterministiktir (aynı kaynaktan tekrar üretim sadece damga satırını değiştirir) ve kabul kontrolleri geçmezse çıktıyı yazmaz (`--force` hariç). Raporlar `tools/out/` altına gider (gitignore).

```
tools/build-data/
├─ questie_loader.lua        -- kurulu QuestieDB'nin baked TOC verisini okur (ADR-016); kaynak modu + Forever izleri (traces, metin olarak, ADR-090)
├─ decode.lua                -- SAF: base64 + CBOR çözücü
├─ build-quests.lua          -- görev hedefleri → Data/Quests/Generated.lua (15 §Veri)
├─ questtargets.lua          -- SAF: görev hedefleri, paketleme ve yazıcı (tests/questtargets_spec.lua)
├─ build-cmangos-fishing.lua -- CMaNGOS veritabanından balık ganimeti → cmangos/fishing.lua
├─ cmangos.lua               -- SAF: CMaNGOS ganimet satırları ve düşme oranları
├─ build-fishing.lua         -- cmangos/fishing.lua + QuestieDB bölgeleri → Data/Fishing/Generated.lua (24)
├─ cmangos-recipes.js        -- CMaNGOS dökümünden tarif kaynakları → cmangos/recipes.lua
├─ cmangos-rank-trainers.js  -- CMaNGOS dökümünden Uzman/Usta rütbesini öğreten eğitmenler → Data/Recipes/RankTrainers.lua (ADR-089)
├─ build-recipes.lua         -- istemcinin tarif tabloları + cmangos/recipes.lua → Data/Recipes/Generated.lua (24); CMaNGOS'un bilmediği tarifin eşyası istemciden (forever/recipes/TeachItems.csv, ADR-090)
├─ build-recipe-sources.lua  -- QuestieDB (Forever, izlerle) → Data/Recipes/Sources.lua: tarifin satıcı/düşüş/nesne/görev/eğitmen yerleri, meslek eşyaları (24)
├─ cmangos-profession-items.js -- CMaNGOS dökümü → cmangos/profession_items.lua: becerisi artıran eşya, yem, eldiven enchant'ı (24)
├─ cmangos-containers.js      -- CMaNGOS dökümü → Data/Containers.lua: balıkla çıkan kapların ortalama içeriği (24 §Toplama oturumu)
├─ build-no-disenchant.js   -- wago.tools ItemSparse (Flags_0 0x8000) → Data/NoDisenchant.lua (24)
├─ forever-tables.js         -- wago.tools'tan Forever istemci tabloları → forever/*.csv (http.js ile); --recipes: forever/recipes/*.csv
├─ build-travel.lua          -- forever/*.csv (uçuş, gemi, zeplin) → Data/Travel/Generated.lua (22 §Veri)
├─ travel.lua, travel_manual.lua, csv.lua, literal.lua
├─ sources.json              -- verinin hangi kaynak sürümlerinden üretildiği (§7)
└─ refresh/                  -- otomatik tazeleme (§7)
```

### Tarif eşyası istemciden (ADR-090)

`forever-tables.js --recipes` tarif tablolarının yanında `forever/recipes/TeachItems.csv` yazar: `SpellID,ItemID,RequiredSkill,RequiredSkillRank,Name`. Bir eşya bir tarifi öğretir: `ItemEffect` satırı `TriggerType = 6` (LEARN_SPELL_ID) ve `SpellID` = tarif büyüsü; eşyayı `ItemXItemEffect` (ItemEffectID → ItemID), adını ve istediği meslek/beceriyi `ItemSparse` verir (`ItemSparse` satırı yoksa ad boş: istemcinin gösteremediği eşya, ör. Season of Discovery artığı).

`build-recipes.lua` sırası: CMaNGOS eğitmeni → CMaNGOS tarif eşyası (istemci o eşyayı hâlâ gösteriyorsa; Forever'ın değiştirdiği eşyada istemcininki ve becerisi: Warbear Woolies 15754 → 20254, Stormcloth kalıpları 103xx → 2546xx) → meslekle gelen → istemcinin tarif eşyası (`RequiredSkillRank` öğrenme becerisi olur; İlk Yardım kitapları istemcinin ikinci İlk Yardım hattını, 2942, ister). Adı boş, `UNUSED`, `Deprecated` ya da ` OLD` ile biten eşya alınmaz; birden çoksa en küçük ID. wowf 1.60.1.70753'te: 2.490 tarifin 2.284'ünün kaynağı belli (eğitmen 417, tarif eşyası 1.839, 1.043'ü istemciden; meslekle 28), 206'sı bilinmiyor.

`build-recipe-sources.lua` QuestieDB'yi **izlerle** okur (`Loader.Source{ traces = true }`): Forever'ın yeni eşyalarının düşüşleri ve yeni NPC'leri çoğunlukla sadece `src/corrections/Forever/traces/*.lua` içinde (oyuncuların izinden üretilmiş düzeltmeler; `data/Forever/*DB.lua`'da yoklar). Dosyalar **çalıştırılmaz**, metin olarak okunur (`Loader.Traces`): `src/config.lua` manifest satırlarından `<flavor>/traces/` dosyaları, her birinin `Load()`'unun döndürdüğü tek literal tablo (sayı, metin, `true/false/nil`, iç içe tablo, `[xKeys.alan]` anahtarı); başka bir şey yapıyı durdurur. QuestieDB'nin uyguladığı gibi birleşir (`Loader.ApplyTraces`): `alan_add` eksikleri ekler, `alan_remove` yok sayılır, diğer alan değiştirir. Elle yazılan `forever*Fixes.lua` okunmaz (kod içeriyor). 2.284 kaynaklı tariften 1.043'ü yeni bağlandı; bunların 86'sının eşyası izlerle bir yere (düşüren NPC, nesne) bağlanır, gerisini QuestieDB bilmiyor.

**Forever delta base (kullanıcı raporu 2026-11-21):** QuestieDB 31cc4af, Forever'ın yeni eşya, NPC, nesne ve görevlerini (satıcıları, tarafları, doğma yerleri) `src/corrections/Forever/generated/foreverBase*.lua` dosyalarına taşıdı (manifestte `window = 'ForeverDeltaBase'`). `Loader.Traces` bunları da manifest sırasıyla okur (önce delta base, sonra izler). Bu dosyalardaki adlandırılmış sabitler (`zoneIDs.RIVERGLADES`, `raceIDs.HUMAN + raceIDs.GNOME`, `classIDs.*`, `sortKeys.*`) veri olarak çözülür: değerleri `src/corrections/enum/zones.lua` ve `quests.lua` ile `expansions.lua`'nın Forever ve Classic `raceKeys` / `classKeys` tablolarından gelir; bilinmeyen sabit yapıyı durdurur. Birleştirmede bir alanın tamamen yerine geçen değeri önce, `alan_add` sonra uygulanır; iki dosyanın `alan_add` listeleri birleşir. Etkisi: kaynağı belli tarif eşyası 798 → 1.225 (ör. Recipe: Plain Ol' Paletusk, Riverglades'te Martha Wellsworth).

Örnek:

```powershell
lua tools/build-data/build-quests.lua --questiedb "C:\Program Files (x86)\World of Warcraft\_classic_beta_\Interface\AddOns\QuestieDB"
```

### Lisans

Questie **GPL-3.0** lisanslıdır; QuestieDB'nin verisi Questie'den türetilir. Veriden türetilen dosyalar (görev hedefleri, balık bölgeleri) dağıtıldığı için CraftBuddy de GPL-3.0'dır (ADR-004). README'de Questie, QuestieDB ve CMaNGOS'a atıf yapılır.

## 6. Veri ve dil

Veri dosyaları **dil bağımsızdır**. Görünen her metin çalışma anında `L` ile üretilir (bkz. `11-LOCALIZATION.md`).

| Veri | Saklanan | Gösterilen |
|---|---|---|
| Bölge, şehir, kıta | uiMapID | `C_Map.GetMapInfo(id).name` (istemciden, çevrilmez) |
| Silah | anahtar (`SWORD_2H`) | `L:Term("WEAPON_SWORD_2H")` |
| Meslek | anahtar (`ALCHEMY`) | `L:Term("PROF_ALCHEMY")` |
| Sınıf | class token (`WARRIOR`) | `L:Term("CLASS_WARRIOR")` (istemcinin `LOCALIZED_CLASS_NAMES_*` tablosu kullanılmaz) |
| Büyü, eşya | spellID, itemID | İstemcinin verdiği ad (çevrilmez) |

- `WeaponSkills` ve `Professions` sadece `nameKey` taşır, metin taşımaz.
- Veri hatları İngilizce kaynak veriyle çalışır. Bu, arayüz dilini etkilemez.

## 7. Otomatik veri tazeleme (ADR-056)

Veri üç dış kaynaktan gelir. Hangi sürümlerden üretildiği `tools/build-data/sources.json`'da durur:

| Kaynak | Ne için | `sources.json` |
|---|---|---|
| [QuestieDB](https://github.com/Questie/QuestieDB) | Görev hedefleri, balık bölgeleri (bölge → harita) | `questiedb.commit` |
| [CMaNGOS classic-db](https://github.com/cmangos/classic-db) | Balık ganimeti, tarif kaynakları | `cmangos.commit` |
| Forever istemcisi ([wago.tools](https://wago.tools), `wowf`) | Uçuş, gemi, zeplin; harita kutuları; tarif tabloları | `forever.build` |

**İş akışı** `.github/workflows/data-refresh.yml`, her pazartesi 03:41 UTC (ve Actions → Data refresh → Run workflow ile elle; `force` kaynak değişmese de yeniden üretir):

1. `node tools/build-data/refresh/check.js`: QuestieDB'nin ve classic-db'nin varsayılan dalının başı (`git ls-remote`), wago.tools'ta `wowf`'un en yeni derlemesi. Hepsi `sources.json` ile aynıysa iş biter.
2. QuestieDB o commit'te klonlanır ve `lua5.1 generate.lua Forever` ile **baked** veri üretilir (`QuestieDB_Forever.toc`). Kurulu addon gerekmez.
3. classic-db o commit'te klonlanır, `tools/build-data/refresh/cmangos-db.sh` ile MariaDB'ye kurulur: `Full_DB`, `Updates/*.sql`, `Updates/Instances/*.sql` (InstallFullDB.sh'ın içerik kısmı).
4. `tools/build-data/refresh/run.sh` bütün veri hatlarını bağımlılık sırasıyla çalıştırır: Forever tabloları ve tarif tabloları (sadece yeni derlemede), CMaNGOS balık ve tarif dökümleri, sonra görev, balık, yol, tarif, tariflerin kaynakları (`build-recipe-sources.lua`, tariflere göre) ve testler. Bir adım kırılırsa eski çıktısı kalır, diğerleri devam eder.
5. `node tools/build-data/refresh/report.js`: sadece damgası (tarih, kaynak commit'i, sürüm) değişen dosyaları geri alır, PR açıklamasını yazar: kaynaklar eski → yeni (fark bağlantılarıyla), adımlar, testler, dosya başına değişen sayılar.
6. Veri değiştiyse `data-refresh/<dal>` dalına commit ve **tek bir PR** açılır (açık PR varsa güncellenir). Günlükler ve veri hattı raporları run'ın `data-refresh` dosyasında (30 gün).

**Haberdar olma:** GitHub, PR açılınca repo sahibine e-posta ve bildirim gönderir; kırmızı biten run için de. Hiçbir şey kendiliğinden birleşmez.

**Birleştirmeden önce:** PR'daki sayılara bak; bir uçuş yolu veya balık bölgesi kaybolduysa oyunda kontrol et. Kırık adım varsa günlüğünü oku (`tools/out/refresh/<adım>.log`), düzelt, Run workflow.

**Ağ hataları:** wago.tools istekleri (`forever-tables.js`) `tools/build-data/http.js` üzerinden gider: her denemenin zaman sınırı vardır; bağlantı kopması, zaman aşımı, 5xx veya 429 olursa istek 2, 4, 8 ve 16 sn bekleyerek 4 kez daha denenir ve her deneme günlüğe URL'siyle bir `retry` satırı yazar; 404 yeniden denenmez.

**Gerekenler:** Settings → Actions → General → "Allow GitHub Actions to create and approve pull requests" açık. Gizli anahtar yok. Zamanlanmış çalışma sadece varsayılan dalda (`master`) çalışır; bu dosyaya veya veri hatlarının koduna (`tools/build-data/` kökündeki betikler ve elle tutulan dosyalar, `tools/build-data/refresh/`) dokunan bir push iş akışını PR açmadan dener. Ürettiği veri (`cmangos/`, `forever/`, `sources.json`, `CraftBuddy/Data/`) çalışma başlatmaz: bir tazeleme PR'ını birleştirmek iş akışını yeniden çalıştırmaz.

**Elle çalıştırmak:** aynı adımlar yerel makinede de çalışır (MariaDB veya MySQL ve `~/.my.cnf` ile):

```bash
node tools/build-data/refresh/check.js
QUESTIEDB=<QuestieDB klonu> CMANGOS=<classic-db klonu> CMANGOS_SHA=<commit> FOREVER_BUILD=<derleme> FOREVER_CHANGED=true tools/build-data/refresh/run.sh
node tools/build-data/refresh/check.js --write --questiedb <commit> --cmangos <commit> --forever <derleme>
node tools/build-data/refresh/report.js --out tools/out/refresh/body.md
```

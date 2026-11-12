---
name: craftbuddy-data
description: CraftBuddy data work - the hand-kept static tables (WeaponSkills, WeaponRules, Professions, Buffs incl. tracking abilities, StatWeights, Presets, Support) and the generated data (quest targets from QuestieDB, fishing waters from CMaNGOS + QuestieDB, recipes, flight/boat/zeppelin routes from the Forever client tables), the tools/build-data pipelines and the weekly data refresh. Use when a data table is wrong or missing, regenerating a Generated.lua, adding a buff or tracking ability, or changing weapon/class rules. Türkçe: veri, veri hattı, silah kuralları, buff listesi, görev hedefleri, balık verisi, uçuş yolları.
---

# CraftBuddy verisiyle çalışma

Tek doğruluk kaynağı: `docs/03-DATA.md`. Şemayı değiştirirsen önce o dokümanı güncelle.

> **3.0'dan beri (ADR-060) NPC veritabanı yok.** Eğitmen, satıcı, hizmet NPC'leri, silah eğitmenleri, zindan ganimeti, müzayede ve eğitim listesi verisi kaldırıldı; NPC bulmak Questie'nin işi. Geri ekleme.

## Hangi dosya?

| Sorun | Dokunulacak yer |
|---|---|
| Bir class'ın kullanabildiği silah yanlış (Ekipman) | `CraftBuddy/Data/WeaponRules.lua` + `docs/03-DATA.md` §3.2 (`tests/data_spec.lua` ikisini karşılaştırır) |
| Silah spell ID, skill line, maliyet veya seviye şartı yanlış | `CraftBuddy/Data/WeaponSkills.lua` + 03 §3.1 |
| Yeni meslek veya meslek ikon/skill line'ı | `CraftBuddy/Data/Professions.lua` + 03 §4 + iki dil dosyası (`PROF_*`) |
| Eksik buff, takip yeteneği (Find Herbs …) veya rütbe | `CraftBuddy/Data/Buffs.lua` (17 §Veri; `tests/buffs_data_spec.lua`). Takip yeteneği: `track = true`, `class` yok (herkes) ya da sınıfa özel |
| Yetenek ağacı ağırlıkları | `CraftBuddy/Data/StatWeights.lua` (20 §Ağırlıklar) |
| İlk kurulum hazır ayarları | `CraftBuddy/Data/Presets.lua` (25 §7) |
| Destek bağlantıları | `CraftBuddy/Data/Support.lua` + `docs/curseforge/PROJECT.md` + `.github/FUNDING.yml` (`tests/support_spec.lua`) |
| Nameplate görev işareti yanlış NPC'de | `lua tools/build-data/build-quests.lua --questiedb <QuestieDB>` → `Data/Quests/Generated.lua` (15 §Veri) |
| Balık suyu eksik/yanlış | `build-cmangos-fishing.lua` (CMaNGOS veritabanı) → `build-fishing.lua --questiedb <QuestieDB>` → `Data/Fishing/Generated.lua` (24) |
| Tarif kaynağı veya yol planı yanlış | `node tools/build-data/cmangos-recipes.js --dump <Full_DB>` ve `forever-tables.js --recipes` → `build-recipes.lua` → `Data/Recipes/Generated.lua` (24) |
| Uçuş noktası, gemi veya zeplin eksik | `node tools/build-data/forever-tables.js` → `lua tools/build-data/build-travel.lua` → `Data/Travel/Generated.lua` (22 §Veri); elle bilgiler `travel_manual.lua` |

`Generated.lua` dosyalarını **asla elle düzenleme**. Bir sonraki build değişikliği siler.

## Veri hattını çalıştırma

**Otomatik tazeleme (03 §7, ADR-056):** `.github/workflows/data-refresh.yml` her hafta QuestieDB, CMaNGOS classic-db ve Forever derlemesini `tools/build-data/sources.json` ile karşılaştırır; biri yeniyse bütün veriyi yeniden üretir ve PR açar. Elle tetiklemek: Actions → Data refresh → Run workflow. Yerelde: `tools/build-data/refresh/run.sh` (adımlar ve ortam değişkenleri dosyanın başında). Yeni bir veri hattı eklersen `run.sh`'a da ekle.

QuestieDB kaynağı kurulu addon'un **baked** verisidir (TOC metadata'sında base64 + CBOR, `questie_loader.lua`; ADR-016). Bu makinede yorumlayıcının adı `lua` olabilir (Lua for Windows); CI'da `lua5.1`.

Bir build'den sonra:
1. `tools/out/<ad>-report.md` dosyasını oku. Kabul kontrolleri geçmezse dosya yazılmaz (`--force` hariç).
2. `git diff --stat CraftBuddy/Data/`: beklenmedik büyük farkların nedenini bul (kaynak sürümü mü değişti, kural mı bozuldu?).
3. `lua5.1 tests/run.lua`.
4. Commit mesajına kaynağı yaz: `data: regenerate quest targets from QuestieDB 1.0.10 (Forever, 31cc4af)`.

## Koordinatlar ve haritalar

- uiMapID şeması: **Classic Era** (V02 ✓, P0-2: Durotar 1411, Kalimdor 1414). Başkentler: Stormwind 1453, Orgrimmar 1454, Ironforge 1455, Thunder Bluff 1456, Darnassus 1457, Undercity 1458. Retail ID'leri (84, 85, …) kullanılmaz.
- Dünya koordinatı istemcinin tuttuğu gibi: X kuzey, Y batı, kıta başına (`Map.ID`); harita konumu `UiMapAssignment` kutusundan (`travel.lua` → `Travel.MapPos`).

## Veri ve dil

Veri dosyaları dil bağımsızdır: sadece anahtar (`WEAPON_SWORD_2H`, `PROF_ALCHEMY`) ve ID taşır. Büyü, eşya, bölge adları istemciden gelir ve çevrilmez (03 §6, `craftbuddy-i18n`).

## Doğrulama

Bir veri değişikliğinden sonra oyunda `/craftbuddy debug selftest` çalıştır; ilgili özelliği (nameplate işareti, Meslekler → Nerede balık tutulur, haritada Shift + sağ tıkla rota, eksik buff sırası) oyunda dene.

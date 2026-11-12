# 17 · Modül: Yetenekler (`Modules/Skills`) · Eksik bufflar

> **Durum:** Uygulandı (P12-9 … P12-11); takip yetenekleri (P30-6) ve savaşta atılan buff (P30-7) 3.0'da eklendi. Karar: ADR-023, ADR-061. Doğrulanacak API'ler: `01-TARGET-CLIENT.md` V52, V53, V128, V129. Ortak parça: `UI/Shell/Movable.lua` (P12-2).

## Amaç

Karakterin üzerinde olması gereken bir buff eksikse ya da bitmek üzereyse ekranın ortasında ikonunu göstermek. Örnek: Mage'de Arcane Intellect ve Frost Armor yoksa iki ikon görünür.

Yetenekler sayfası ileride başka yetenek araçlarına da ev sahipliği yapar. İlk kartı **Eksik bufflar**.

Sidebar'a yeni sayfa: **Yetenekler** (`ARAÇLAR`, `spark` glifi).

## Kullanıcı hikayeleri

- **S35.** Eksik buff hatırlatıcısını açınca, class'ımın kendime atabildiği bir buff üzerimde yoksa ikonu ekranın ortasında görünsün.
- **S36.** Gruptayken grubuma atabildiğim bir buff (Arcane Intellect, Fortitude …) birilerinde eksikse ikonun altında kaç kişide eksik olduğu yazsın.
- **S37.** Rogue'da poison, Shaman'da silah büyüsü (imbue) yoksa veya bitmek üzereyse silah ikonu görünsün.
- **S38.** Hangi buffların takip edileceğini tek tek seçebileyim. Listede olmayan bir buffu (iksir, yiyecek, başka bir büyü) sürükleyerek ekleyip çıkarabileyim.
- **S39.** İkon sırasının yerini ve boyutunu ayarlayabileyim; savaşta, binekteyken veya şehirde görünüp görünmeyeceğini seçebileyim.
- **S35b (P30-6).** Find Herbs, Find Minerals, Find Treasure gibi bir takip yeteneğim minimap'in takip menüsünde kapalıysa ikonu görünsün; her birini ayrı ayrı açıp kapatabileyim.
- **S35c (P30-7).** Savaşta eksik görünen bir buffu (ör. Lightning Shield) attığımda ikon savaş bitmesini beklemeden hemen gitsin.

## Kapsam

| Dahil (P12) | Hariç (sonra) |
|---|---|
| Kendi bufflarım, grup bufflarım, silah büyüleri, elle eklenenler | Tıklayınca buffu atmak (secure buton gerekir, ADR-010) |
| Bitmek üzere uyarısı (dakika eşiği) | Hazır kontrolünde (ready check) sesli uyarı |
| Paladin blessing ve aura: "herhangi biri yeter" | Paladin'de hedef class'a göre blessing planlaması |
| Sadece mana kullananlara (Arcane Intellect, Divine Spirit) | Raid grubu (`raid1-40`) için alt grup filtresi |
| Karakter başına seçimler | Profil kopyalama |

## Veri (`Data/Buffs.lua`, P12-9)

Class başına buff grupları. Bir grup "bunlardan biri üzerimdeyse tamam" demektir:

```lua
ns.Data.Buffs = {
  { id = "ARCANE_INTELLECT", class = "MAGE", self = true, group = true, manaOnly = true,
    spells = { 1459, 1460, 1461, 10156, 10157 },   -- every rank; spells[1] gives the icon and name
    also = { 23028 } },                              -- also counts when present (Arcane Brilliance)
  { id = "MAGE_ARMOR", class = "MAGE", self = true,
    spells = { 168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783 } }, -- Frost / Ice / Mage Armor
  { id = "ROGUE_POISON", class = "ROGUE", weapon = true, icon = "Interface\\Icons\\Ability_Poisons" },
  …
}
```

| Class | Kendi (varsayılan açık) | Grup | Silah | Varsayılan kapalı |
|---|---|---|---|---|
| Mage | Arcane Intellect, zırh (Frost/Ice/Mage) | Arcane Intellect (mana) | — | Amplify/Dampen Magic |
| Priest | Power Word: Fortitude, Inner Fire | Fortitude | — | Shadow Protection, Divine Spirit (talent; grupta mana) |
| Druid | Mark of the Wild | Mark of the Wild | — | Thorns, Omen of Clarity |
| Paladin | Herhangi bir aura, herhangi bir blessing | Herhangi bir blessing | — | Righteous Fury |
| Warlock | Demon Skin/Demon Armor | — | — | — |
| Shaman | Lightning Shield | — | Silah büyüsü (Rockbiter, Flametongue, Frostbrand, Windfury) | — |
| Rogue | — | — | Poison (ana el, yan el) | — |
| Hunter | Herhangi bir aspect | — | — | Trueshot Aura |
| Warrior | — | — | — | Battle Shout |

**Takip yetenekleri (P30-6, `track = true`):** class'ı olmayan girişler her class içindir (bilen için):

| Giriş | Spell | Varsayılan |
|---|---|---|
| `FIND_HERBS` | 2383 (Herbalism) | açık |
| `FIND_MINERALS` | 2580 (Mining) | açık |
| `FIND_TREASURE` | 2481 (Dwarf) | açık |
| Paladin `SENSE_UNDEAD`, Warlock `SENSE_DEMONS`, Druid `TRACK_HUMANOIDS_DRUID` | 5502, 5500, 5225 | kapalı |
| Hunter `TRACK_BEASTS` … `TRACK_DRAGONKIN` (8 iz) | 1494, 19878–19885 | kapalı |

- "Açık mı" sorusunun cevabı minimap'in takip listesidir: `Compat.GetTrackingSpells()` (`C_Minimap.GetTrackingInfo(i)`, `type == "spell"` olanlar; Forever'da tablo döner, V11: Find Herbs `spellID` 2383). Eşleşme spell ID veya istemcideki ad ile. Takibin aura olduğu bir istemcide üzerimdeki aura da sayılır. Liste yoksa ve aura da yoksa hiçbir şey gösterilmez (bilinmiyor).
- "Biliyor mu": spell biliniyor **veya** takip listesinde var.

- **Kurallar:**
  - Rank ID'lerinin tamamı tutulur. Görünen ad ve ikon istemciden gelir (`C_Spell.GetSpellName/GetSpellTexture(spells[1])`); buff adları çevrilmez (ADR-023).
  - "Biliyor mu": `spells` içinden biri `Compat.IsSpellKnown` → true. Bilmediği buff hiç gösterilmez; seviye atlayınca `SPELLS_CHANGED` ile görünür.
- **Eşleşme:** Bir aura gruba sayılır, eğer:
  - `spellId`'si `spells` ya da `also` içinde, **veya**
  - adı bu ID'lerden birinin istemcideki adına eşit.

  Forever bir ID'yi değiştirdiyse ad yine tutar (V52).
- **Test** (`tests/buffs_data_spec.lua`):
  - Her grubun `id`, `class` ve en az bir türü (`self` / `group` / `weapon`) var.
  - Silah dışı grupların `spells` listesi boş değil.
  - Bir spell ID iki grupta yok.
  - `class` geçerli bir `CLASS_*`.

## Mantık (`Logic.lua`, saf)

`Logic.Missing(defs, state, opts)` → sıralı liste `{ id, icon, reason = "missing" | "expiring", remaining, count, hand }`.

- **`state`:**
  - `known[id]`: oyuncu bu grubu biliyor mu.
  - `player`: üzerimdeki auralar.
  - `members`: grup üyeleri, `{ unit, auras, usesMana, eligible }`.
  - `weapon`: `{ main = { has, remaining }, off = { has, remaining, isWeapon } }`.
  - `now`.
- **`opts`:** `enabled[id]` (karakter seçimi), `expiring` (saniye; 0 = kapalı), `custom` (elle eklenenler).
- **Kendi:** grup `self` ve biliniyor ve açık:
  - Üzerimde yok → `missing`.
  - Var ama `remaining < expiring` → `expiring`.
- **Grup:** grup `group`, biliniyor, açık ve bir gruptayım. Uygun üyeler (`eligible`: bağlı, canlı, görünür; `manaOnly` ise mana kullanan) içinde aurası olmayanların sayısı `count`. `count > 0` → `missing`.
  - Kendim bu sayıya girmem; kendim için "Kendi" kuralı geçerli.
  - Aynı buff hem kendi hem grup için eksikse tek ikon gösterilir, sayı grubunkidir.
- **Silah:**
  - Ana elde silah var ve büyü yok ya da `remaining < expiring` → `hand = "main"`.
  - Yan el ancak `isWeapon` ise.
  - Rogue iki eli de kontrol eder, Shaman sadece ana eli (ayarla yan el de).
- **Elle eklenenler:** `{ kind = "spell" | "item", id }`. Eşyada büyü `C_Item.GetItemSpell(itemID)` ile bulunur. Sadece kendi üzerimde aranır, aynı eksik/bitiyor kuralı.
- **Takip (P30-6):** giriş `track`, biliniyor, açık. Takip listesinde eşleşen tür aktifse ya da üzerimde aurası varsa tamam; değilse `missing` (`kind = "track"`). Liste de aura da yoksa giriş yok.
- **Sıra:** silah, kendi, takip, grup, elle eklenenler; her biri veri sırasıyla.
- **Kısmi okuma (P30-7, `Logic.Settle`):** savaştaki her okuma kısmi sayılır: istemci auraları gizli değerle, gizli tabloyla, okunamayan alanla **ya da hiç vermeyerek** saklayabilir (sonuncusu "aura yok" gibi görünür; ilk düzeltme bunu tam okuma sandığı için kullanıcının Lightning Shield'ı savaş bitene kadar kaldı, 2026-11-05). Kendi ve elle eklenen girişler son listeden gelir: okuma onu görmediyse **ve** o arada atılmadıysa kalır; gizli okumadan yeni ikon çıkmaz. Grubun sayısı savaşta son sayıda kalır; silah ve takip okunabiliyorsa taze gelir.
- **Atış (P30-7, `Logic.CastKeys`):** oyuncunun attığı büyü kendi buffunu, takip yeteneğini, ana elin silah büyüsünü (Rockbiter Weapon) veya elle eklenen bir buffu (iksirin büyüsü) karşılıyorsa o anahtar "atıldı" sayılır. Bir grup buffu (kime atıldığı bilinmez) ve iki ele giden giriş (hangi el bilinmez) sayılmaz. **Spell ID gizliyse** (`UNIT_SPELLCAST_SUCCEEDED`'in 3. argümanı) son 1 sn içinde basılan büyü kullanılır (`Logic.TakePress`): aksiyon düğmesi (`UseAction` → `GetActionInfo`, makroda `GetMacroSpell`), `/cast` (`CastSpellByName`) ve `CastSpellByID` `hooksecurefunc` ile izlenir (`Compat.HookSpellPresses`; kancalar ilk gerektiğinde bir kez kurulur, güvenli modda kurulmaz ve kayıt tutmaz). Bir basış bir atışı karşılar.

## Modül (`Module.lua`)

```lua
local M = ns.ModuleManager:Register("Skills", {
  order = 34, titleKey = "MODULE_SKILLS_TITLE", navKey = "MODULE_SKILLS_NAV", descKey = "MODULE_SKILLS_DESC",
  icon = "Interface\\Icons\\Spell_Holy_MagicalSentry", navIcon = "spark", group = "utility",
  defaults = {          -- account-wide: how the reminder looks and when it shows
    buffs = { enabled = false, size = 36, expiring = 120, inCombat = false, mounted = false, resting = true },
  },
  charDefaults = {      -- per character: what to track (it depends on the class)
    buffs = { choices = {}, custom = {} },  -- choices["self:ARCANE_INTELLECT"] = false overrides the data; custom = { { kind, id } }
  },
})
```

- **Ne zaman taranır:**
  - Olaylar: `UNIT_AURA` (player ve grup unit'leri), `GROUP_ROSTER_UPDATE`, `UNIT_INVENTORY_CHANGED("player")`, `PLAYER_EQUIPMENT_CHANGED`, `SPELLS_CHANGED`, `PLAYER_REGEN_ENABLED/DISABLED`, `PLAYER_UPDATE_RESTING`, `PLAYER_MOUNT_DISPLAY_CHANGED`, `PLAYER_ALIVE/DEAD/UNGHOST`.
  - Olaylar 0,2 sn'de bir toplanır.
  - Süre eşiği açıkken (`expiring > 0`) ve hatırlatıcı gösterilebilirken 5 sn'lik ticker kalan süreyi günceller; eşik kapalıyken veya hatırlatıcı gizliyken ticker yok.
- **Savaş:**
  - `inCombat = false` (varsayılan): savaşta sıra gizli, tarama yok.
  - `true` ise savaşta da taranır. Aura okumaları `Compat.ReadBuffs` ile yapılır: gizli değerli aura atlanır ve okuma "kısmi" sayılır (`Logic.Settle`, yukarıda). Silah büyüsü bilgisi gizliyse `Compat.GetWeaponEnchants` `nil` döner.
  - `UNIT_SPELLCAST_SUCCEEDED` (sadece `player`) ve basışlar sadece hatırlatıcı açık ve `inCombat` seçiliyken izlenir. `/nestie debug buffs` son okumayı (aura sayısı, savaşta mı, tam mı), son atış olayını (ID okunuyor mu) ve son basılan büyüyü yazar; debug modunda (`/nestie debug on`) savaştaki her atış sohbete neyi düşürdüğünü yazar (V129).
  - `MINIMAP_UPDATE_TRACKING`: bir takip yeteneği açılıp kapanınca tarama.
- **Her zaman gizli:** ölüyken veya hayaletken, taksideyken (`UnitOnTaxi`), araçtayken. Binekteyken ve dinlenirken (şehir, han) ayarla.
- **Aura okuma:** `Compat.ReadBuffs(unit)` → liste, tam mı (`C_UnitAuras.GetAuraDataByIndex`, yoksa `UnitBuff`); grup üyeleri için `Compat.GetBuffs` (gizliyse `nil`, üye atlanır).
- **Silah:** `Compat.GetWeaponEnchants()` (`GetWeaponEnchantInfo`); yan eldeki eşyanın silah olup olmadığı `C_Item.GetItemInfoInstant` → classID 2.
- **Debug:**
  - `/nestie debug buffs`: bilinen gruplar, üzerimdeki eşleşmeler, eksikler ve gruptaki sayılar.
  - `/nestie buffs add|remove <büyü linki veya ID>`: elle ekleme, sürüklemeyenler için.

## Gösterim (`Display.lua`)

- Ekranın ortasının biraz üstünde yatay ikon sırası. Varsayılan yer `CENTER`, y = 120 (`modules.Skills.place`, Movable).
- **İkon:** `size` px (24–64, varsayılan 36), `icon-mask` ile köşeleri yuvarlak, `space[1]` aralık.
- **İkon altı** (`caption` font):
  - Bitmek üzere: kalan süre (`4m`, `45s`).
  - Grupta eksik: sayı (`3`).
  - Silah: el (`Ana` / `Yan`).
  - Sadece eksikse boş.
- **Durum rengi:** eksik ikon tam renkli; bitmek üzere olanın kenarında `warning` halkası.
- **Fare almaz** (kilitliyken tıklamalar dünyaya geçer).
- **"Yerini ayarla":** sayfadaki düğme düzenleme modunu açar.
  - Sıra örnek ikonlarla, çerçeveli ve sürüklenebilir görünür.
  - Esc, düğmeye tekrar basma veya sayfadan çıkma modu kapatır.
- Gizliyken olay aboneliği ve ticker yok.

## Sayfa (`Page.lua`)

```
│  Yetenekler                                                                  │
│  Buffların ve yeteneklerin için hatırlatmalar                                │
│  ┌ EKSİK BUFFLAR ───────────────────────────────────────────────── [  ●] ┐  │
│  │ İkon boyutu                    ──●──────  36                            │  │
│  │ Yerini ayarla                                         [ Yerini ayarla ]  │  │
│  │ Bitmek üzere uyar              Son 2 dakikada göster   ──●──── 2 dk     │  │
│  │ Savaşta da göster                                                  [ ]   │  │
│  │ Binekteyken göster                                                 [ ]   │  │
│  │ Dinlenirken göster             Şehirde ve handa                    [●]   │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ KENDİ BUFFLARIM ──────────────────────────────────────────────────────┐  │
│  │ [▣] Arcane Intellect                                               [●]  │  │
│  │ [▣] Frost Armor                                                    [●]  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ GRUP BUFFLARIM ───────────────────────────────────────────────────────┐  │
│  │ [▣] Arcane Intellect     Sadece mana kullananlar                   [●]  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ SİLAH BÜYÜLERİ ───────────────────────────────────────────────────────┐  │
│  │ (Rogue/Shaman değilse: "Class'ın silah büyüsü kullanmıyor" + elle aç)   │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ [⌖] TAKİP YETENEKLERİ ────────────────────────────────────────────────┐  │
│  │ Minimap'in takip menüsünde kapalıyken ikonu görünür.                    │  │
│  │ [▣] Find Herbs                                                     [●]  │  │
│  │ [▣] Find Minerals                                                  [●]  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ ELLE EKLENENLER · 1 ──────────────────────────────────────────────────┐  │
│  │ [ ⬚ Bir büyüyü veya eşyayı buraya sürükle ]                             │  │
│  │   [▣] Elixir of the Mongoose                                   ✕       │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
```

- **Kartlar ve satırlar:**
  - Buff satırları `toggle` satırıdır; etiket istemcinin büyü adı, solunda büyü ikonu (SettingRows'a satır ikonu desteği, P12-11).
  - Bilinmeyen gruplar listelenmez. Karakterin bildiği hiçbir buff yoksa kartta tek satır `Class'ın bu türde bir buff kullanmıyor`.
- **Elle eklenenler:** `ItemDropList` büyüleri de kabul edecek şekilde genişler (`spells = true`):
  - Spellbook'tan sürüklenen büyü → `GetCursorInfo()` `"spell", index, book, spellID`.
  - Çantadan sürüklenen eşya → listeye eşya olarak girer.

  Satırda ikon ve ad (büyü adı beyaz, eşya kalite renginde).
- Mockup: `docs/ui-mockup.html` §3f "Ana pencere: Yetenekler" ve ekrandaki ikon sırası (TR ve EN).

## Uyumluluk (12)

- Sadece okuma API'leri (aura, büyü, eşya, grup). Secure buton yok, buff atılmaz (ADR-010, ADR-023).
- Başka buff hatırlatıcıları (ör. WeakAuras paketleri) bağımsız çalışır; Nestie onlara dokunmaz.
- Güvenli modda sıra gizli.

## Dil anahtarları (öneri, 11 §4.4)

| Anahtar | Türkçe | English |
|---|---|---|
| `MODULE_SKILLS_TITLE` / `_NAV` | Yetenekler | Skills |
| `MODULE_SKILLS_DESC` | Eksik buff hatırlatıcısı | Missing buff reminder |
| `SKILLS_SUBTITLE` | Buffların ve yeteneklerin için hatırlatmalar | Reminders for your buffs and abilities |
| `BUFFS_TITLE` | Eksik bufflar | Missing buffs |
| `BUFFS_SELF` / `_GROUP` / `_WEAPON` / `_CUSTOM` | Kendi bufflarım / Grup bufflarım / Silah büyüleri / Elle eklenenler | My buffs / Group buffs / Weapon enchants / Added by hand |
| `BUFFS_POSITION` | Yerini ayarla | Set position |
| `BUFFS_EXPIRING` | Bitmek üzere uyar | Warn before they run out |
| `BUFFS_HAND_MAIN` / `_OFF` | Ana / Yan | Main / Off |
| `BUFFS_TRACKING` | Takip yetenekleri | Tracking abilities |
| `BUFFS_TRACKING_DESC` | Minimap'in takip menüsünde kapalıyken ikonu görünür. | An icon while one is off in the minimap's tracking menu. |
| `BUFFS_KIND_TRACK` | takip | tracking |
| (terim) buff | buff | buff |
| (terim) weapon enchant | silah büyüsü (poison, imbue, yağ, bileği taşı) | weapon enchant |

## Kabul kriterleri

- [ ] Yeni kurulumda hatırlatıcı kapalı. Açınca bilinen ve eksik bufflar ortada görünür; buff atılınca ikon kaybolur.
- [ ] Mage: Arcane Intellect + Frost Armor yokken iki ikon; Arcane Brilliance varken AI ikonu yok.
- [ ] Partide mana kullanan iki üyede AI yokken AI ikonunun altında `2`; savaşçıda yoksa sayılmaz.
- [ ] Rogue: iki elde poison yokken iki ikon (`Ana`, `Yan`). Poison son 2 dakikadayken `warning` halkası ve süre.
- [ ] Kendi bufflarım kartında bir buffu kapat → ikon gitmez, `/reload` sonrası da kapalı (karakter başına).
- [ ] Spellbook'tan bir büyüyü ve çantadan bir iksiri sürükle → listede, eksikken ikon; ✕ ile çıkar.
- [ ] Yerini ayarla → örnek ikonlar sürüklenir, `/reload` sonrası aynı yer.
- [ ] Savaşta gizli (varsayılan), ölüyken ve taksideyken gizli; savaşta Lua veya secret value hatası yok.
- [ ] (P30-6) Herbalist: takip menüsünde Find Herbs kapalıyken ikonu görünür, açınca gider; Takip yetenekleri kartından kapatılınca hiç görünmez. Hunter'ın izleri varsayılan kapalı.
- [ ] (P30-7) "Savaşta da göster" açık, Shaman: savaşta Lightning Shield ikonu görünürken Lightning Shield at → ikon hemen gider, savaş bitince de geri gelmez (buff üzerindeyse).
- [ ] Tüm metinler TR/EN, dil değişimi reload'suz.
- [ ] `tests/skills_spec.lua`: `Missing` (kendi, grup sayısı, manaOnly, `also`, adla eşleşme, süre eşiği, silah iki el, elle eklenenler, takip, kapalı seçimler), `Tracking`, `CastKeys`, `Settle`; sahte istemciyle modül (aura değişimi, grup, savaş, takip listesi, savaşta atış, gizleme koşulları).

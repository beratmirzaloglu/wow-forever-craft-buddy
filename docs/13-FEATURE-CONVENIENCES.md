# 13 · Modül: Kolaylıklar (`Modules/Conveniences`)

> **Durum:** P11'de yapıldı ve oyunda doğrulandı. P12-3 hızlı yağmayı ekler (§Hızlı yağma). Kararlar: ADR-020. Doğrulanacak API'ler: `01-TARGET-CLIENT.md` V40–V43, V45, V46.

## Amaç

Satıcıyla konuşunca tekrarlanan küçük işleri oyuncunun yerine yapmak. İlk iki özellik:

1. **Otomatik tamir:** tamir yapabilen bir satıcının penceresi açılınca ekipman tamir edilir. Para kaynağını kullanıcı seçer (lonca / kendi parası).
2. **Çöpleri otomatik sat:** satıcı penceresi açılınca çöp (gri, Poor) eşyalar satılır. Kullanıcı "asla satma" ve "her zaman sat" listeleriyle ayarlar.

Sidebar'a üçüncü bir sayfa eklenir: **Kolaylıklar** (`ARAÇLAR` grubu altında). Bütün otomasyon anahtarları burada toplanır; ileride gelecek benzer özellikler (aç/kapat) aynı sayfaya kart olarak eklenir.

## Kullanıcı hikayeleri

- **S19.** Otomatik tamiri açtığımda, tamirci bir satıcıyla konuşunca ekipmanım kendiliğinden tamir edilsin.
- **S20.** Tamirin lonca bankasından mı yoksa kendi paramdan mı ödeneceğini seçebileyim; lonca parası yetmezse kendi paramla tamamlansın (isteğe bağlı).
- **S21.** Çöp satışını açtığımda gri eşyalarım satıcıyı açınca satılsın; ne kazandığım sohbete tek satırla yazılsın.
- **S22.** Satılmasını istemediğim bir gri eşyayı ("asla satma") ve her ziyarette satılmasını istediğim gri olmayan bir eşyayı ("her zaman sat") listeye ekleyebileyim.
- **S23.** Yanlışlıkla bir şey satılırsa satıcıdan geri alabileyim (varsayılan: ziyaret başına en fazla 12 eşya, geri alım listesine sığar).
- **S24.** Bir ziyarette otomasyonun çalışmasını istemezsem satıcıyı açarken Shift'i basılı tutayım.

## Kapsam

| Dahil (P11) | Hariç (sonra) |
|---|---|
| Otomatik tamir: lonca önce / sadece lonca / kendi param | ~~Karakter başına farklı ayar~~ (P22-4) |
| Lonca yetmezse kendi parasıyla tamamlama | ~~"En az X altın bırak" eşiği~~ (2026-10-26'da eklendi: `repair.keep`) |
| Gri eşyaları satma, satış değeri olmayanları atlama | Kullanılamayan beyaz/yeşil ekipmanı otomatik tanıma |
| "Asla satma" ve "Her zaman sat" listeleri (sürükle-bırak) | Eşya tooltip'ine "CraftBuddy satacak" satırı (12 §2: ortak `GameTooltip`'e satır eklenmez) |
| Geri alınabilir sınır (12 eşya) | Çanta addonlarının (Bagnon, Baganator) butonlarına Alt-tık kancası |
| Sohbete özet, Shift ile atlama | ~~Minimap butonu hızlı menüsünde anahtarlar~~ (P22-4) |
| Aynı işi yapan addon için uyarı satırı | O addonun ayarını okumak veya değiştirmek |

## Akış: satıcı penceresi

```
MERCHANT_SHOW
  ├─ savaşta, güvenli modda ya da Shift basılı → bu ziyarette hiçbir şey yapma (ipucu da yok)
  ├─ iki özellik de kapalı → hiçbir şey yapma; tamirci satıcıysa bir kez ipucu
  ├─ 1. Tamir  (otomatik tamir açıksa ve CanMerchantRepair)
  │     plan = Logic.RepairPlan(M:RepairState())  → "guild" | "own" | nil
  │     RepairAllItems(plan == "guild"); maliyet düşünce (UPDATE_INVENTORY_DURABILITY) ya da 2 sn
  │     sonra ödenen kısım kaydedilir. Lonca tamiri maliyet bıraktıysa plan guildTried ile yeniden:
  │     guildFirst → kendi parası, guildOnly → sebep
  │     "no_funds" → satıştan 0,5 sn sonra bir kez daha dene (çöp parası tamiri karşılayabilir)
  ├─ 2. Satış  (çöp satışı açıksa)
  │     plan = Logic.JunkPlan(M:PricedBagItems(), listeler, sınır 12 | yok)
  │     ilk adım hemen, sonra 0,2 sn'lik ticker; her adımda en fazla 6 slot: Compat.SellBagItem
  │     slot hâlâ planlanan eşyayı tutmuyorsa atlanır; kilitliyse 5 adım beklenir
  │     liste bitince, savaş başlayınca ya da MERCHANT_CLOSED gelince durur; kalanlar "held" sayılır
  └─ 3. Özet  (ayar açıksa, tek satır, Logic.Summary)
        "Repaired for 1g 20s from the guild bank · Sold 12 junk items for 43s · 3 more wait for your next visit"
MERCHANT_CLOSED → ticker durur; bekleyen tamir ödenmiş sayılır (pencere kapanınca maliyet 0 okunur);
                  özet yazılır, ziyaret biter
```

- **Sıra:** önce tamir, sonra satış. Kendi parası tamire yetmiyorsa tamir satıştan sonra bir kez daha denenir.
- **Satıcı penceresi açık değilken asla `UseContainerItem` çağrılmaz.** Bu çağrı satıcı yokken eşyayı *kullanır* (giyer, yer). Modül `MERCHANT_SHOW` / `MERCHANT_CLOSED` ile ziyaretin açık olup olmadığını kendisi tutar ve her adımdan önce bakar; ayrıca `Compat.SellBagItem` savaşta ve etkileşim yöneticisi "satıcı kapalı" derken satmaz. `MerchantFrame`'e dokunulmaz, okunmaz (başka addonlar onu değiştirebilir).
- **Zamanlayıcılar kendi ziyaretlerini tutar:** geç kalan bir onay veya tekrar denemesi bir sonraki ziyarete dokunmaz. Modül ziyaret ortasında kapatılırsa satış hemen durur, özet yazılmaz.
- **Sabitler** (`M.SELL_INTERVAL` 0,2 sn, `M.SELL_PER_STEP` 6, `M.LOCKED_TRIES` 5, `M.REPAIR_WAIT` 2 sn, `M.RETRY_DELAY` 0,5 sn) V43 ve V41 sonuçlarına göre ayarlanır.
- **Tekrar yok:** Bir ziyarette tamir ve satış bir kez başlar. Aynı ziyarette tekrar gelen `MERCHANT_SHOW` (bazı NPC'lerde gossip → merchant geçişi) yeni bir plan başlatmaz.

## Saf mantık (`Logic.lua`, `tests/conveniences_spec.lua`)

### `Logic.RepairPlan(s)`

Girdi: `{ cost, canRepair, source, playerMoney, keep, guild = { inGuild, canRepair, withdraw, money }, guildTried }` (`guild` = `Compat.GetGuildRepairInfo()`; `keep` bakır, ayardaki altın × 10000; modülde `M:RepairState(guildTried)` kurar)
Çıktı: `action, reason` → `"guild" | "own" | nil`, `"nothing" | "no_funds" | "reserve" | "no_guild" | "no_right" | "guild_short"`

- `cost <= 0` veya `canRepair == false` → `nil, "nothing"`.
- Loncanın kullanılabilir parası `Logic.GuildFunds(guild)` (Blizzard'ın satıcı penceresiyle aynı kural): `withdraw == -1` ise `money`, değilse `min(withdraw, money)`; loncada değilken, tamir izni yokken veya değer gelmediyse 0.
- `guildTried = true`: bu ziyarette lonca tamiri denendi ve maliyet kaldı; lonca bir daha seçilmez (`guildFirst` kendi parasına geçer, `guildOnly` `"guild_short"` der).
- `source = "guildFirst"`: lonca yetiyorsa `"guild"`, yetmiyorsa ve oyuncunun parası yetiyorsa `"own"`, ikisi de yetmiyorsa `nil, "no_funds"`.
- `source = "guildOnly"`: lonca yetiyorsa `"guild"`; değilse loncada değilken `"no_guild"`, izin yokken `"no_right"`, para yetmiyorken `"guild_short"`. Kendi parasına dokunulmaz.
- `source = "own"`: oyuncunun parası yetiyorsa `"own"`, değilse `nil, "no_funds"`.
- Bilinmeyen `source` → `"guildFirst"` (`Logic.DEFAULT_SOURCE`).
- **En az bırak (`keep`):** oyuncunun kendi parası ancak tamirden sonra en az `keep` bakır kalıyorsa öder (`playerMoney - cost >= keep`). Para tamire yetiyor ama eşiğin altına düşürecekse `nil, "reserve"` (`Tamir edilmedi (1g): ayırdığın altının altına düşerdin`); hiç yetmiyorsa yine `"no_funds"`. Lonca bankası eşikten etkilenmez. Çöp satışı para getirirse `"reserve"` da `"no_funds"` gibi bir kez daha denenir. 0 veya negatif = eşik yok.
- Kısmi tamir yok: CraftBuddy "hepsini tamir et" der ya da hiç etmez (Blizzard'ın `RepairAllItems` davranışı).

### `Logic.JunkPlan(items, opts)`

Girdi: `items` = çantalardaki `{ bag, slot, itemID, quality, count, sellPrice, hasNoValue, locked }` listesi (`M:PricedBagItems()`); `opts = { never = {[id]=true}, always = {[id]=true}, limit = 12 | nil }`
Çıktı: `{ sell, value, unknown, held }`: satılacak eşyalar (sıralı), getirecekleri bakır, fiyatı henüz yüklenmemiş adaylar (modül `Compat.RequestItem` ile ister) ve sınırı aşan, sonraki ziyarete kalan adaylar.

- Satılır: (`quality == 0` **veya** `always[itemID]`) **ve** `never[itemID]` değil **ve** `hasNoValue` değil **ve** `sellPrice > 0`.
- `sellPrice` bilinmiyorsa (eşya önbellekte yok) o eşya bu ziyarette atlanır, hata yok.
- Sıra: en değerliden en ucuza (`sellPrice * count`), eşitlikte çanta ve slot sırası. Sınır varsa ilk `limit` slot; geri alım listesi en değerlileri tutar.
- Kilitli slotlar da plana girer; satıcı adımı onları bir sonraki adımda yeniden dener.
- `never` her zaman kazanır: aynı eşya iki listedeyse satılmaz (arayüz zaten engeller).

### `Logic.Summary(result, L, money)`

Girdi: `result = { repairs = { { source = "guild" | "own", cost }, ... }, skipped = { reason, cost } | nil, sold, earned, held }`; `money(copper)` metni modülden gelir (`Compat.CoinText`).

Tamir tutarı ve kaynağı (lonca + kendi parası ayrı ayrı), tamir edilmediyse sebebi, satılan eşya sayısı (`L:P`) ve kazanç, sınırda kalanlar → `SUMMARY_JOIN` (` · `) ile tek satır. Hiçbir şey yapılmadıysa (`skipped.reason == "nothing"` dahil) `nil`: sohbete boş satır düşmez. Örnek: `Repaired for 1g 20s from the guild bank · Sold 12 junk items for 43s · 3 more wait for your next visit` / `Tamir: 1g 20s, lonca bankasından · 12 çöp eşya satıldı: 43s · 3 eşya sonraki ziyarete kaldı`.

`/craftbuddy debug merchant` aynı kuralları kullanır: kayıtlı kaynakla şu an ne yapılacağını (`Auto-repair (Guild first) would now: …`) ve listeler uygulanmış çöp sayısını yazar.

## Modül (`Module.lua`)

```lua
local M = ns.ModuleManager:Register("Conveniences", {
  order = 30,
  titleKey = "MODULE_CONVENIENCES_TITLE",   -- Kolaylıklar / QoL
  navKey = "MODULE_CONVENIENCES_NAV",
  descKey = "MODULE_CONVENIENCES_DESC",
  icon = 132281,
  navIcon = "bolt",                         -- şimşek: Media/Textures/bolt (tools/textures)
  group = "utility",                        -- sidebar'da ARAÇLAR başlığı ilk kez görünür
  defaults = {
    repair = { enabled = false, source = "guildFirst", keep = 0 }, -- keep: altın, 0 = kapalı
    junk = { enabled = false, buybackSafe = true, never = {}, always = {} },
    summary = true,
  },
})
```

- Modülün kendisi varsayılan **açık** (sayfa görünür), özellikler varsayılan **kapalı** (ADR-020). Kullanıcı açmadan hiçbir şey satılmaz, para harcanmaz.
- Ayarlar hesap genelidir (`CraftBuddyDB.modules.Conveniences`). Listeler eşya ID'siyle tutulur: `never = { [6948] = true }`.
- `GetSettingsSchema` yok: ayarların tek yeri Kolaylıklar sayfası. Ayarlar → Modüller kartı sadece modülü açıp kapatır; kapatınca sayfa sidebar'dan kalkar ve hiçbir otomasyon çalışmaz.
- Olaylar `self:On(...)` ile (`MERCHANT_SHOW`, `MERCHANT_CLOSED`, `UPDATE_INVENTORY_DURABILITY`); ticker `OnDisable`'da durur.
- **Tek seferlik ipucu:** İki özellik de kapalıyken tamir yapabilen bir satıcıya ilk kez gidilince sohbete bir kez `CraftBuddy satıcıda senin yerine tamir edip çöpleri satabilir: /craftbuddy → Kolaylıklar` (`hints.conveniences`, hesap geneli). Bir daha gösterilmez.
- **Listeler:** `M:GetListed(itemID)` → `"never" | "always" | nil`, `M:SetListed(itemID, "never" | "always" | nil)`; bir eşya en fazla bir listededir. Her değişiklik `CRAFTBUDDY_SETTINGS_CHANGED("modules.Conveniences.junk")` yayınlar (sayfa P11-6'da dinler).
- Slash: `/craftbuddy junk` (iki listeyi linkleriyle yazar), `/craftbuddy junk never|always|remove <eşya linki veya ID>`. Sürükle-bırak yapamayanlar için; linki önbellekte olmayan eşya `eşya 6948` diye yazılır.
- Debug: `/craftbuddy debug merchant` → V40–V45'teki API'lerin durumu, kayıtlı kaynakla şu anki tamir planı ve listeler uygulanmış çöp sayısı.

## Sayfa (`Page.lua`)

```
│  Kolaylıklar                                                                 │
│  Satıcıyla konuşunca CraftBuddy senin yerine halleder                            │
│                                                                              │
│  ┌ OTOMATİK TAMİR ──────────────────────────────────────────────── [  ●] ┐  │
│  │ Para kaynağı        [ Önce lonca │ Sadece lonca │ Kendi param ]         │  │
│  │                     Loncada değilsin: kendi paran kullanılır            │  │
│  │ En az bırak                                ───●────────── 25 altın      │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ ÇÖPLERİ OTOMATİK SAT ────────────────────────────────────────── [  ●] ┐  │
│  │ Geri alınabilir sınır   Ziyaret başına en fazla 12 eşya          [●]    │  │
│  │ ASLA SATMA · 2                       [ ⬚ Eşyayı buraya sürükle ]        │  │
│  │   [▣] Rusty Hatchet                                         ✕          │  │
│  │   [▣] Gnoll Skull                                           ✕          │  │
│  │ HER ZAMAN SAT · 1                    [ ⬚ Eşyayı buraya sürükle ]        │  │
│  │   [▣] Linen Cloth                                           ✕          │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ GENEL ────────────────────────────────────────────────────────────────┐  │
│  │ Sohbete özet yaz                                                [●]     │  │
│  │ Shift ile atla: satıcıyı açarken Shift basılıysa hiçbir şey yapılmaz    │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
```

- **Sekmeler (kullanıcı isteği 2026-11-22: "QoL altında çok ayar birikti"):** sayfa tek uzun liste değil; başlığın altında sekmeler: `Satıcı ve yağma` (tamir, çöp, en iyi yiyecek, hızlı yağma, BoP) · `Görevler` (otomatik kabul, otomatik teslim, en iyi görev ödülü) · `Sosyal` (düello, davet, diriltme) · `Arayüz` (ses cihazı, fare halkası, oyun çubukları). Sadece seçili sekmenin kartları görünür; `Genel` kartı (sohbet özeti, Shift ile atla) her sekmenin altında. Arama bir karta gidince önce onun sekmesine geçer. `UI.CardPage`'in `tabs = true` seçeneği (bölüm kısayolları yerine sekmeler; `everyTab` kartı her sekmede).
- **Kartlar:** her özellik bir kart; başlıkta ana anahtar (`Toggle`, grubun `switch`'i). Kapalıyken kartın satırları soluk ve kilitli (Ayarlar sayfasındaki bağlı satırlar gibi). Satır görünümü Ayarlar sayfasıyla aynıdır: iki sayfa da `UI/Shell/SettingRows.lua`'yı kullanır (P11-4). Genel kartının başlığı Ayarlar'ınkiyle aynı anahtar (`SETTINGS_GENERAL`). Eşya listeleri SettingRows'un `custom` satırıdır: `SectionHeader` (`ASLA SATMA · 2`) + `ItemDropList`; liste ID sırasıyla.
- **Para kaynağı:** `Segmented`. Loncada değilken veya lonca tamir izni yokken iki lonca seçeneği soluk, tooltip sebebi söyler (`Bir loncada değilsin.`, `Loncan sana lonca bankasından tamir izni vermiyor.`). Seçili değer korunur; açıklama ne olacağını söyler: `guildFirst` → `… Kendi paran kullanılır.`, `guildOnly` → `… Hiçbir şey tamir edilmez.`; lonca kullanılabilirken `Önce lonca: lonca bankası ödeyemezse kendi paran kullanılır.` Lonca durumu sayfa görünürken `PLAYER_GUILD_UPDATE` / `GUILD_ROSTER_UPDATE` ile yenilenir.
- **Eşya listeleri:** yeni genel widget `ItemDropList` (P11-5): bir bırakma kutusu (çantadan eşya sürükle → `GetCursorInfo()` `"item"` → listeye ekle, `ClearCursor()`), altında eşya satırları (ikon, kaliteye göre renkli ad, ✕). Bir eşya bir listeye eklenince diğerinden çıkar. Liste boşken tek satır yardım metni. Eşya adı önbellekte yoksa `ITEM_DATA_LOAD_RESULT` gelince satır güncellenir. Widget veri tutmaz: sayfa `onDrop` içinde `M:SetListed(itemID, "never" | "always")`, `onRemove` içinde `M:SetListed(itemID, nil)` çağırır ve `CRAFTBUDDY_SETTINGS_CHANGED` ile iki listeyi yeniden `SetItems` eder (API: 04 §3.0f).
- **Uyarı satırı (`info`):** aynı işi yapabilen bilinen bir addon yüklüyse ilgili kartta tek satır, başlık `Başka bir addon da bunu yapıyor`, açıklama `Çöp satabilen bir addon daha yüklü: Scrap. İkisi birlikte hata vermez ama sohbete iki mesaj düşebilir; birinde kapat.` (Türkçe cümle addon adına ek getirmez). Liste `Conveniences.OTHER_ADDONS`: `Scrap`, `Leatrix_Plus`, `ElvUI`, `AutoVendor` (klasör adları P10-3b'de doğrulanır); `M:OtherAddons("repair" | "junk")`. Sadece `C_AddOns.IsAddOnLoaded` okunur; diğer addonun ayarlarına bakılmaz. Sonradan yüklenen addon `ADDON_LOADED` ile görünür.
- **Uyarı sadece diğer addon gerçekten yapıyorsa (kullanıcı raporu 2026-11-22):** Leatrix Plus yüklü ama tamiri kapalıyken de uyarı çıkıyordu; Questie'nin kendi görev otomasyonu açıkken çıkmıyordu. `Conveniences.OTHER_ADDONS`'ta bir özellik ya `true` (addon hep yapar) ya da addonun kendi ayarını **sadece okuyan** bir fonksiyon: Leatrix Plus `LeaPlusDB` (`AutoRepairGear`, `AutoSellJunk`, `FasterLooting`, `AutoAcceptRes`, `AutomateQuests` + `AutoQuestAvailable` / `AutoQuestCompleted`, değer `"On"`), Questie `Questie.db.profile.autoAccept.enabled` ve `.autocomplete`. Ayar okunamıyorsa uyarı yok (ikisinde de bu özellikler varsayılan kapalı). Diriltme kartına da uyarı satırı geldi.
- **Güvenli mod:** açıkken Genel kartında `Güvenli mod açık` satırı (`Kapatana kadar CraftBuddy hiçbir şey tamir etmez ve satmaz`).
- **Sayfa başlığının sağı:** birincil eylem yok (diğer sayfalardaki "Minimap'te göster" toggle'ının karşılığı yok).
- Mockup: `docs/ui-mockup.html` §3b "Ana pencere: Kolaylıklar", Türkçe ve İngilizce (sidebar'da `ARAÇLAR` → şimşek glifiyle `Kolaylıklar`).

## Hızlı yağma (P12-3)

> Kullanıcı isteği (2026-10-20). Doğrulanacak: `01-TARGET-CLIENT.md` V46.

**Amaç:** Oyunun otomatik yağması (Auto Loot) açıkken yağma penceresi bir an açılıp eşyalar tek tek alınır. Hızlı yağma hepsini aynı karede alır.

- **S40.** Hızlı yağmayı açtığımda öldürdüğüm yaratığı yağmalayınca her şey anında çantama gelsin.

**Akış:**

```
LOOT_READY
  ├─ modül veya özellik kapalı, güvenli mod → hiçbir şey yapma
  ├─ otomatik yağma etkin değil → hiçbir şey yapma (pencere normal açılır)
  │     etkin = GetCVarBool("autoLootDefault") ~= IsModifiedClick("AUTOLOOTTOGGLE")
  ├─ son yağmadan beri 0,3 sn geçmediyse → hiçbir şey yapma (LOOT_READY + LOOT_OPENED tekrarı)
  └─ plan = Logic.LootPlan(slotlar, boş çanta yeri) → her slot için LootSlot(i), sondan başa
```

- **`Logic.LootPlan(slots, freeSlots)`** (saf).
  - Girdi: `{ { index, kind = "item" | "money" | "currency", locked } }`; `freeSlots` normal çantalardaki boş yer, bilinmiyorsa `nil` (sınırsız).
  - Çıktı: alınacak slot indeksleri, büyükten küçüğe.
  - `locked` (zar, master loot) atlanır.
  - Para ve currency her zaman alınır.
  - Eşyalar `freeSlots` kadar alınır; kalanlar pencerede kalır. Böylece çanta doluyken "Inventory is full" hatası art arda yağmaz. Yarım yığına eklenebilecek eşya da bu durumda pencerede kalır; oyuncu tıklar.
- **Dokunulmayanlar:**
  - BoP onayı (`LOOT_BIND_CONFIRM`) ve zar pencereleri. Onaylar her zaman oyuncunundur.
  - Blizzard'ın yağma penceresi gizlenmez, taşınmaz. Hepsi alınınca oyun kendisi kapatır.
- **Oyunun ayarı:** `autoLootDefault` CVar'ı sadece okunur. Kapalıysa kartta satır: `Oyunun Otomatik Yağma ayarı kapalı: hızlı yağma sadece Shift ile yağmalarken çalışır. Ayar: Esc → Seçenekler → Kontroller.`
- **Ayar:** `modules.Conveniences.loot = { enabled = false }`. Kart: `HIZLI YAĞMA` (başlıkta anahtar), oyun ayarı satırı, diğer addon satırı (`Leatrix_Plus`, `SpeedyAutoLoot`, `AutoLootPlus`; `OTHER_ADDONS`'a `loot = true`).
- **Debug:** `/craftbuddy debug loot` yağma penceresi açıkken slotları (`kind`, `locked`), boş çanta yerini ve planı yazar.

**Kabul:**

- [ ] Kapalıyken yağma eskisi gibi.
- [ ] Açıkken ve Auto Loot açıkken yağma penceresi görünür görünmez kapanır, eşyalar çantada.
- [ ] Shift ile yağmalayınca (Auto Loot açıkken) pencere açık kalır, hızlı yağma çalışmaz.
- [ ] Çanta doluyken para alınır, eşyalar pencerede kalır, art arda hata yok.
- [ ] Grup yağmasında zar bekleyen eşya atlanır; BoP onayı kendiliğinden geçilmez.
- [ ] Leatrix Plus'ın hızlı yağması da açıkken Lua hatası yok, uyarı satırı var.
- [ ] `tests/conveniences_spec.lua`: `LootPlan` (kilitli, para, dolu çanta, sıra); sahte yağma penceresiyle modül.

## Posta: Hepsini al (kaldırıldı, ADR-062)

1.x–3.0.0'da gelen kutusunda CraftBuddy'nin `Take all` düğmesi vardı (P14-7). 3.0.0'dan sonra kaldırıldı: oyunun gelen kutusunda kendi `Open All` düğmesi var ve posta addonları (Postal vb.) bu işi daha kapsamlı yapıyor. Kayıtlı ayarı (`mail`) şema 3 göçüyle silinir.

## Yiyecek: satıcıda en iyi yiyecek/içecek (P22-5, `Food.lua`)

- Kart `Satıcıda en iyi yiyecek` (`food.enabled`, **varsayılan kapalı**, ADR-044); hızlı menüde de anahtarı var.
- Yiyecek/içecek satan bir satıcı açılınca (`MERCHANT_SHOW` + 0,3 sn; önbellekte olmayan eşya varsa istenir ve 1 sn sonra bir kez daha bakılır) bir toast:

```
🍞  Seviye 12 için buradaki en iyi
    Yiyecek: Freshly Baked Bread · 1s 25c
    İçecek: Ice Cold Milk · 1s 25c
```

- Satıcının eşyaları `Compat.GetMerchantItems()` (V92; `C_MerchantFrame.GetItemInfo` ya da `GetMerchantItemInfo`; altın dışında bir bedel isteyenler hariç). Yiyecek/içecek: `Consumable` (0) / `Food & Drink` (5) alt sınıfı ve kullanınca yaptığı büyünün adı istemcinin dilindeki `Food` (433) / `Drink` (430) adını içeriyorsa (`Logic.FoodKind`; ikisi birden `both`). Başka büyü (sadece buff) → sayılmaz.
- `Logic.BestFood(items, level)`: gereken seviyesi oyuncununkini geçmeyenlerden en yükseği; eşitse eşya seviyesi yüksek olan, o da eşitse ucuz olan.
- İçecek satırı sadece mana kullananlara (`UnitPowerType == 0`). Uygun bir şey yoksa toast yok.
- Aynı satıcı için oturumda bir kez (NPC ID'si). Savaşta ve güvenli modda yok. **Satın alma yok**: CraftBuddy sadece söyler.

## Sosyal (P22-4, `Social.lua`)

Dört yeni kart, her biri başlıktaki anahtarla, **varsayılan kapalı** (ADR-044). CraftBuddy isteği, isteğin kendi açılır penceresindeki düğme gibi cevaplar ve o pencereyi kapatır (`Compat`, V91); `Sohbete özet yaz` açıksa tek satır yazar. Sadece açık olanların olayı dinlenir; güvenli modda hiçbiri.

| Kart | Olay | Ne olur | Satır |
|---|---|---|---|
| `Düelloları reddet` | `DUEL_REQUESTED(name)` | `CancelDuel()`, `DUEL_REQUESTED` penceresi kapanır | `Grommash düello istedi, reddedildi` |
| `Grup davetlerini kabul et` | `PARTY_INVITE_REQUEST(name, …, inviterGUID)` | `Kimden`: `Arkadaşlar` (Battle.net arkadaşları dahil) / `Lonca` / `İkisi de` (varsayılan). `Logic.InviteAllowed(Compat.Relation(guid), from)` doğruysa `AcceptGroup()`; başkasının davetine dokunulmaz. GUID yok veya secret → dokunulmaz | `Gil gruba davet etti, kabul edildi` |
| `Diriltmeyi kabul et` | `RESURRECT_REQUEST(name)` | Diriltenin savaşta olduğu biliniyorsa (`UnitAffectingCombat`) bekler; değilse `AcceptResurrect()` | `Mira diriltti, kabul edildi` |
| `Alınca bağlanan ganimeti onayla` | `LOOT_BIND_CONFIRM(slot)` | Grupta değilken `ConfirmLootSlot(slot)`; grupta soru oyuncunun | — |

- `Compat.Relation(guid)` → `{ friend = C_FriendList.IsFriend, guild = IsGuildMember, bnet = C_BattleNet.GetAccountInfoByGUID }`; isimler secret ise sohbette `?`.
- Hızlı yağmanın (§Hızlı yağma) "BoP onayı kendiliğinden geçilmez" kuralı değişmedi: o, hızlı yağmanın kendisi için; bu kart ayrı ve isteğe bağlı.
- Leatrix Plus da düello/davet/diriltme otomasyonu sunar; ikisi birlikte açıksa ilk cevaplayan kazanır, ikinci çağrı boşa gider, hata olmaz (12 §4).

## Görevler (`Quests.lua`, ADR-094, kullanıcı isteği 2026-11-22)

| Kart | Olay | Ne yapar |
|---|---|---|
| `Görevleri otomatik kabul et` (`questAccept`) | `GOSSIP_SHOW` / `QUEST_GREETING`, sonra `QUEST_DETAIL` | NPC'nin sunduğu, oyuncunun yok saymadığı ilk görevi seçer (`Logic.QuestToAccept`), görev penceresinde kabul eder (otomatik kabul görevinde `AcknowledgeAutoAcceptQuest`). Sohbete `Görev kabul edildi: …` |
| `Görevleri otomatik teslim et` (`questTurnIn`) | `GOSSIP_SHOW` / `QUEST_GREETING`, `QUEST_PROGRESS`, `QUEST_COMPLETE` | Önce biten görevi seçer (`Logic.QuestToTurnIn`), eşyalar tamamsa teslim eder (`IsQuestCompletable` → `CompleteQuest`), ödül seçimi yoksa ödülü alır (`GetQuestReward`); seçim varsa oyuncu seçer, en iyisi parlar (`Rewards.lua`). Sohbete `Görev teslim edildi: …` |

- Shift basılıyken hiçbir şey yapılmaz. İkisi de varsayılan kapalı; kapalıyken ve güvenli modda olay dinlenmez. Sohbet özeti Genel kartındaki `Sohbete özet yaz`'a bağlı. AutoTurnIn, QuickQuest, Leatrix Plus yüklüyse kartta uyarı ve kapatma düğmesi.
- `Yağma` bölümü `Yağma ve görevler` oldu (bölüm kısayolları en çok 5).

## Işıltılar (`Glows.lua`, ADR-096, kullanıcı isteği 2026-11-24)

Önündeki görev nesnesi, maden damarı, bitki ya da sandık parlar. 1.3.1'e kadar Madencilik ve Bitki Toplama sayfalarının ⚙ panelindeydi; ayrıntılı geçmiş [24 §Işıltılar](24-FEATURE-PROFESSIONS.md).

- **Kart:** Yağmada sekmesi, `conveniences.glows`. Satırlar: Görev nesneleri · Maden damarları · Bitkiler (ikisi `"auto"`: karakter Madencilik / Bitki Toplama biliyorsa açık, `Glows.Switch`) · Sandıklar · Savaşta da göster · Geniş açı · Toplama tuşu (`UI.KeyCapture`). Lueur, Sparkles ya da Forever Loot Sparkles yüklüyse sarı bant.
- **Ayarlar:** `modules.Conveniences.glows`; eski `modules.Professions.glows` DB şeması 6'da taşınır (bütün profiller).
- **Görev nesnesi nasıl tanınır:**
  1. Oyunun imleci görev imleciyse.
  2. Adı görev kaydındaki bitmemiş bir hedefte geçiyorsa (`Glows.IsQuestObject`).
  3. **Oyunun kendi tooltip'i görev satırı taşıyorsa** (ADR-096 eki, V158): öndeki nesnenin tooltip'i `C_TooltipInfo.GetUnit("softinteract")` ile okunur; bitmemiş bir hedefi anan `QuestObjective` satırı (ya da sadece `QuestTitle`) varsa hemen parlar. Fare bir nesnenin üstüne gelince açılan tooltip'te görev satırı varsa o tür adıyla öğrenilir.
  4. **Öğrenilmişse** (kullanıcı raporu 2026-11-24: "bazı görev itemleri parlıyor bazıları parlamıyor"; parlamayan `Loamy Soil`, imleci `Crosshair_Interact_64`, adı hiçbir hedefte yok). Nesnenin kimliği GUID'in 6. parçasıdır. Bir nesneden yağmalanan eşya görev eşyasıysa (`isQuestItem`) ya da bir hedef onu anıyorsa o nesne o eşyayla öğrenilir. Öldürme ve eşya olmayan bir hedef, öndeki nesne gideli en çok 3 saniye olmuşken ilerlerse o nesne o hedefle öğrenilir (`Glows.Learn`, `CraftBuddyDB.questObjects`). Öğrenilen nesne, bitmemiş bir hedef onu andıkça parlar.
- `/craftbuddy debug glows` öndeki nesne için `learned …` satırını da yazar.
- Test: `tests/gathering_spec.lua` (Glows), `tests/compat_spec.lua`, `tests/db_spec.lua` (şema 6).

## Ses cihazı (`Audio.lua`, kullanıcı isteği 2026-11-13)

- Oyun, çıkışı "System Default" olsa bile açıldığı ses cihazında kalır. Anahtar (`audio.enabled`, varsayılan kapalı, Oyun bölümü): cihazlar değişince oyunun ses sistemi yeniden başlatılır (`Sound_GameSystem_RestartSoundSystem`), böylece bilgisayarın varsayılan cihazına geçer. Leatrix Plus ve AudioDeviceSync aynı işi yapar; yüklüyse kartta sarı bant.
- Olay belgelenmemiş (V143): `SOUND_DEVICE_UPDATE` ve `VOICE_CHAT_OUTPUT_DEVICES_UPDATED` ikisi de dinlenir. Bir olay patlamasına 1 sn sonra ve 3 sn sonra bir daha bakılır (bilgisayar cihazı haber verdikten sonra değiştirebilir; kullanıcı raporu 2026-11-13: beş geçişten biri kaçıyordu). Yeniden başlatmadan sonraki 2 sn'deki olaylar onun yankısıdır, yok sayılır. Bir sonraki geçiş ilk bakış biter bitmez duyulur (kullanıcı raporu 2026-11-14: beş geçişin hepsi takip edilmedi; önceki geçişten ~6 sn içinde gelen geçiş 5 sn'lik yankı penceresi ve 4 sn'lik bekleme yüzünden yutuluyordu). Yankı bir gün 2 sn'den geç gelirse diye 30 sn'de en fazla 4 yeniden başlatma (`Audio.BURST`): döngü olmaz.
- Bir grup ya da sesli sohbet kanalı değişiminin 10 sn öncesinde veya sonrasında gelen **her** cihaz olayı (`VOICE_CHAT_OUTPUT_DEVICES_UPDATED` de `SOUND_DEVICE_UPDATE` de) sesi yeniden başlatmaz (`Audio.GROUP_QUIET`; `GROUP_ROSTER_UPDATE`, `GROUP_LEFT`, `GROUP_JOINED`, `PARTY_LEADER_CHANGED`, `VOICE_CHAT_CHANNEL_*`). Grup olayı gelmese ya da geç gelse de grupta olup olmama durumunun iki bakış arasında değişmesi de grup değişimi sayılır (`IsInGroup`). Kullanıcı raporları: 2026-11-13 gruptan çıkınca "ses cihazı değişti" deyip oyun bir an dondu; 2026-11-15 ilk düzeltmeden sonra devam etti (eski kural sadece 3 sn içinde ve sadece sesli sohbet olayı tek başına geldiyse susuyordu). O sırada sadece cihaz listesi başka bir varsayılan cihaz gösterirse yeniden başlar. Başka her durumda olay yeniden başlatır: Forever'da cihaz listesi (`C_VoiceChat.GetAvailableOutputDevices`) geçişte değişmiyordu, listeye bakmak ses izlemeyi durdurdu (kullanıcı raporu). Liste bir geçişi geç gösterirse ikinci bakış da yeniden başlatır.
- `/craftbuddy debug audio`: anahtarın durumu, oyunun çıkışı, varsayılan cihaz ve son 12 cihaz/grup olayı ile verilen karar (`Bakış: ses yeniden başlatıldı` / `Bakış: yeniden başlatılmadı (grup değişimi 4,2 sn önce)`). Yine olursa bu çıktı hangi olayın ne zaman geldiğini gösterir.

## Fare halkası (`Cursor.lua`, kullanıcı isteği 2026-11-13)

- Fare imlecinin etrafında bir halka; kalabalık ekranda imleç bir bakışta bulunur. Anahtar `cursor.enabled` (varsayılan kapalı, ADR-044), Oyun bölümü.
- Ayarlar: boyut 24–96 px (varsayılan 48), renk Altın (accent) / Sınıf / Beyaz, `Sadece savaşta`. Opaklık %90, ayar değil (kullanıcı raporu 2026-11-13: opaklık ayarı çalışmıyordu, gerek de yok).
- CraftBuddy'nin kendi çerçevesi, `TOOLTIP` katmanında, fareyi almaz; doku `cursor-ring` (128 px, kalınlığı genişliğinin 1/16'sı: 48 px'de 3 px). İmleci `OnUpdate` ile izler; bu sadece halka görünürken çalışır. Kamera fareyle döndürülürken (`IsMouselooking`, imleç gizli) halka saydam olur. Kapalıyken çerçeve yapılmaz, olay dinlenmez (ADR-072).
- Test: `tests/cursor_spec.lua`.

## Oyun çubukları (`Bars.lua`, ADR-084, ADR-091, kullanıcı istekleri 2026-11-15 ve 2026-11-19)

- **Request Stop (kullanıcı raporu 2026-11-21):** uçuşun ve aracın iniş düğmesi (`MainMenuBarVehicleLeaveButton`) Forever'da `MainActionBar`'ın içinde (Blizzard_ActionBar `VehicleLeaveButton.xml`). Ana çubuk gizli ya da fare üstünde gösterken düğme çubuğun saydamlığını devralıp kayboluyor, gizliyken fare tıklaması da alınıyordu. Artık `Bars.KEEP` listesindeki çerçevelerin faresine dokunulmaz ve çubuk dokunuluyken çubuğun saydamlığını yok sayarlar (`SetIgnoreParentAlpha`, eski hâli geri verilir): oyun düğmeyi gösterdiği anda görünür ve tıklanır.

- Oyunun kendi parçaları, her biri `Görünür` (varsayılan), `Fare üstünde`, `Savaşta gizli` veya `Gizli`. Kartın anahtarı `bars.enabled` (varsayılan kapalı); kapalıyken ya da her parça `Görünür`ken hiçbir frame'e dokunulmaz, olay dinlenmez (ADR-072). Ayarlar `bars.<parça>`.

| Parça | Frame (ilk bulunan) |
|---|---|
| `action1` Eylem çubuğu 1 (ana) | `MainActionBar`, `MainMenuBar` |
| `action2` … `action5` | `MultiBarBottomLeft`, `MultiBarBottomRight`, `MultiBarRight`, `MultiBarLeft` |
| `action6` … `action8` | `MultiBar5`, `MultiBar6`, `MultiBar7`; istemcide yoksa satır kartta görünmez |
| `actionAll` Bütün eylem çubukları | `separate` (varsayılan) ya da bir mod: sekizi o modu izler, satırları kilitli; fare üstünde hepsi birlikte (ADR-091) |
| `stance` Duruş çubuğu | `StanceBar`, `StanceBarFrame`, `ShapeshiftBarFrame` |
| `pet` Pet çubuğu | `PetActionBar`, `PetActionBarFrame` |
| `bags` Çanta çubuğu | `BagsBar` |
| `micro` Mikro menü | `MicroMenu`, yoksa `MicroMenuContainer` (konteyner LFG gözünü de taşır) |
| `xpbar` XP ve itibar | `MainStatusTrackingBarContainer` (yoksa `StatusTrackingBarManager`) ve `SecondaryStatusTrackingBarContainer` |
| `tracker` Görev takipçisi | `ObjectiveTrackerFrame`, yoksa `QuestWatchFrame`; sonradan gelen modül ve bloklar `AddModule`/`AddBlock` kancasıyla |
| `zoom` Minimap + / − | `Minimap.ZoomIn`/`ZoomOut` (yoksa `MinimapZoomIn`/`MinimapZoomOut`) |
| `clock`, `calendar` | `TimeManagerClockButton`, `GameTimeFrame` |

- **Sadece alpha ve fare** (ADR-025): `SetAlpha`, `EnableMouse`. Gizli parçanın düğmeleri fareyi bırakır, kısayol tuşları çalışır. Korumalı düğmenin (duruş, pet, görev eşyası) faresi savaşta değişmez, `PLAYER_REGEN_ENABLED`'da tamamlanır.
- **Fare üstünde:** düğmelere bir kez `HookScript("OnEnter")`; imleç gelince çizilir, sadece imleç üstündeyken 0,2 sn'lik ticker çıkışı yoklar.
- **İstemcinin alpha'sı (hata düzeltmesi, ADR-084):** tutulan her frame'in `SetAlpha`'sı `hooksecurefunc` ile izlenir; istemcinin değeri frame'in kendi alpha'sı olur, gizli tutulan frame hemen 0'a döner. Etkinken `PLAYER_ENTERING_WORLD` ve Edit Mode çıkışından bir frame sonra yeniden uygulanır.
- **Kendi kendini canlandıran kaplar (`Bars.INNER`, kullanıcı raporu 2026-11-19):** XP/itibar kapları alpha'larını bir Alpha animasyonuyla (`FadeInAnimation`, `SetAlpha`'sız) değiştirir. `xpbar`'da CraftBuddy kabın animasyonlarının bitişini (`OnFinished`/`OnStop`) izler ve kabın yanında çocuk frame'lerini ve dokularını da tutar (ADR-084).
- **Edit Mode** açıkken her parça görünür. **Güvenli mod** veya modül kapalı: her şey geri verilir.
- Başka addonlar (`bars = true`): ForeverPlus, EllesmereUI Action Bars, Bartender4, Dominos, ElvUI; kartta uyarı bandı.
- Hata ayıklama: `/craftbuddy debug bars`. Test: `tests/bars_spec.lua`.

## Karakter başına ayar (P22-4) — profillere taşındı

- `Bu karakter için ayrı ayarlar` kalktı (ADR-093): karaktere özel ayar artık Ayarlar → Profiller'de bir profille yapılır. Anahtarı açmış karakterin kopyası ilk yüklemede `"Ad - Sunucu"` adlı kendi profiline taşınır (kullandığı profilin kopyası, Kolaylıklar kısmı kendi ayarlarıyla).
- Kodda tek giriş kaldı: okuma `M:Settings()`, yazma `M:Write(key, value)`; ikisi de profilin `modules.Conveniences`'ı.

## Hızlı menü anahtarları (P22-4)

- Genel kartında `Minimap butonu menüsünde anahtarlar` (`quickMenu`, varsayılan kapalı).
- Açıkken CraftBuddy'nin minimap butonuna (ve LibDBIcon/LDB/Compartment başlatıcılarına) sağ tıklayınca açılan hızlı menünün (`/craftbuddy menu` aynı menü) sonunda `Otomasyon` başlığı ve onay kutuları: Otomatik tamir, Çöpleri otomatik sat, Hızlı yağma, Satıcıda en iyi yiyecek, Düelloları reddet, Grup davetlerini kabul et, Diriltmeyi kabul et, Alınca bağlanan ganimeti onayla. Tıklayınca menü açık kalır.
- Blizzard'ın menülerine hiçbir şey eklenmez (12 §2).
- Genel API: `UI.QuickMenu:AddSwitch({ id, owner, order, labelKey, get, set, isVisible })`, `RemoveSwitches(owner)`; modül kapanınca kalkar, güvenli modda gösterilmez.

## Uyumluluk (12)

- Satış ve tamir sadece Blizzard'ın herkese açık fonksiyonlarıyla: `RepairAllItems`, `C_Container.UseContainerItem`. Secure veya protected çağrı yok; savaşta başlamaz.
- `MerchantFrame`'e, çanta frame'lerine, çanta addonlarının butonlarına kanca yok. Listeler sürükle-bırak ve slash ile dolar.
- Ortak `GameTooltip`'e satır eklenmez.
- Başka bir otomatik tamir/satış addonuyla birlikte: tamir `GetRepairAllCost()` sıfırsa hiçbir şey yapmaz (ilk davranan addon kazanır); satış kilitli veya boşalmış slotları atlar. Lua hatası veya çift satış olmaz. Uyarı satırı kullanıcıyı bilgilendirir.
- Güvenli modda (`/craftbuddy safe`) otomasyonlar çalışmaz (CraftBuddy para harcamaz, eşya satmaz); sayfa açıklamasında bu yazar.

## Dil anahtarları (öneri, 11 §4.4'e eklenecek)

| Anahtar | Türkçe | English |
|---|---|---|
| `MODULE_CONVENIENCES_TITLE` | Kolaylıklar | QoL |
| `MODULE_CONVENIENCES_NAV` | Kolaylıklar | QoL |
| `MODULE_CONVENIENCES_DESC` | Satıcıda otomatik tamir ve çöp satışı | Auto-repair and junk selling at vendors |
| `CONV_SUBTITLE` | Satıcıyla konuşunca CraftBuddy senin yerine halleder | CraftBuddy handles it when you talk to a vendor |
| `CONV_REPAIR_TITLE` | Otomatik tamir | Auto-repair |
| `CONV_REPAIR_SOURCE` | Para kaynağı | Pay with |
| `CONV_SOURCE_GUILD_FIRST` | Önce lonca | Guild first |
| `CONV_SOURCE_GUILD_ONLY` | Sadece lonca | Guild only |
| `CONV_SOURCE_OWN` | Kendi param | My gold |
| `CONV_REPAIR_KEEP` | En az bırak | Keep at least |
| `CONV_REPAIR_KEEP_DESC` | Kendi paran, sana bundan azını bırakacak bir tamiri ödemez; lonca bankası yine ödeyebilir. | Your gold never pays a repair that would leave less; the guild bank still can. |
| `CONV_KEEP_GOLD` / `CONV_KEEP_OFF` | {n} altın / Kapalı | {n} gold / Off |
| `CONV_REASON_RESERVE` | ayırdığın altının altına düşerdin | it would leave less than the gold you keep |
| `CONV_JUNK_TITLE` | Çöpleri otomatik sat | Auto-sell junk |
| `CONV_JUNK_BUYBACK` | Geri alınabilir sınır | Buyback-safe limit |
| `CONV_JUNK_NEVER` | Asla satma | Never sell |
| `CONV_JUNK_ALWAYS` | Her zaman sat | Always sell |
| `CONV_DROP_HINT` | Eşyayı buraya sürükle | Drop an item here |
| `CONV_SUMMARY` | Sohbete özet yaz | Print a summary in chat |
| `CONV_SHIFT_SKIP` | Shift ile atla | Hold Shift to skip |
| `CONV_DUEL_TITLE` / `CONV_INVITE_TITLE` / `CONV_RESURRECT_TITLE` / `CONV_BOP_TITLE` | Düelloları reddet / Grup davetlerini kabul et / Diriltmeyi kabul et / Alınca bağlanan ganimeti onayla | Decline duels / Accept group invites / Accept resurrection / Confirm bind-on-pickup loot |
| `CONV_INVITE_FROM` (+ `_FRIENDS`, `_GUILD`, `_BOTH`) | Kimden: Arkadaşlar / Lonca / İkisi de | From: Friends / Guild / Both |
| `CONV_FOOD_TITLE`, `FOOD_TITLE`, `FOOD_LINE_FOOD` / `FOOD_LINE_DRINK` | Satıcıda en iyi yiyecek, `Seviye {level} için buradaki en iyi`, `Yiyecek: {name} · {price}` / `İçecek: …` | Best food at vendors, `Best here for level {level}`, `Food: {name} · {price}` / `Drink: …` |
| `CONV_PER_CHAR`, `CONV_QUICK_MENU`, `QUICK_SWITCHES_TITLE` | Bu karakter için ayrı ayarlar, Minimap butonu menüsünde anahtarlar, Otomasyon | Separate settings for this character, Switches in the minimap button menu, Automation |
| `SOCIAL_DUEL_DECLINED` / `SOCIAL_INVITE_ACCEPTED` / `SOCIAL_RESURRECT_ACCEPTED` | `{name} düello istedi, reddedildi` / `{name} gruba davet etti, kabul edildi` / `{name} diriltti, kabul edildi` | `Declined a duel from {name}` / `Accepted the group invite from {name}` / `Accepted the resurrection from {name}` |

"Çöp" oyundaki Poor (gri) kalite için kullanılır; ilk geçtiği yerde açıklamada `gri eşyalar` diye belirtilir. "Lonca bankası" Guild Bank karşılığıdır.

## Kabul kriterleri

- [ ] Yeni kurulumda iki özellik de kapalı; satıcı açılınca hiçbir şey satılmaz, para harcanmaz, bir kez ipucu satırı çıkar.
- [ ] Otomatik tamir açık + `Kendi param`: hasarlı ekipmanla tamirciyi aç → tamir edilir, sohbette tutar. Tamirci olmayan satıcıda hiçbir şey olmaz.
- [ ] `Önce lonca`: tamir izni olan lonca üyesi lonca parasıyla tamir eder; lonca parası yetmezse kendi parasıyla tamamlanır ve özet ikisini ayrı yazar. Loncasız karakterde kendi parasıyla tamir eder.
- [ ] `Sadece lonca`: lonca yetmezse tamir edilmez, sohbette sebep yazar; oyuncunun parası değişmez.
- [ ] Para hiçbir kaynağa yetmezse Lua hatası veya kırmızı oyun hatası yok; sohbette tek satır sebep.
- [ ] Çöp satışı açık: gri eşyalar satılır, "asla satma" listesindekiler kalır, "her zaman sat" listesindeki beyaz eşya satılır. Satış değeri olmayan gri eşya kalır.
- [ ] Geri alınabilir sınır açıkken 20 gri eşyadan en değerli 12'si satılır; hepsi satıcının Geri Al sekmesinde.
- [ ] Satış sürerken satıcı kapatılırsa satış durur; hiçbir eşya kullanılmaz veya giyilmez.
- [ ] Shift basılı açılan satıcıda hiçbir şey olmaz.
- [ ] Sürükle-bırak ve slash komutları listeleri doldurur; Bagnon/Baganator/ElvUI çantalarıyla da çalışır.
- [ ] Scrap veya Leatrix Plus da açıkken Lua hatası yok; uyarı satırı görünür.
- [ ] Modül kapatılınca sayfa sidebar'dan kalkar ve otomasyon çalışmaz; güvenli modda otomasyon çalışmaz.
- [ ] Tüm metinler TR/EN, dil değişimi reload'suz; `tests/locale_spec.lua` geçer.
- [ ] `tests/conveniences_spec.lua`: `RepairPlan` (üç kaynak × lonca var/yok/yetmiyor × para yetiyor/yetmiyor, `-1` sınırsız çekim), `JunkPlan` (listeler, sınır, sıralama, bilinmeyen fiyat), `Summary` (TR/EN, çoğul).

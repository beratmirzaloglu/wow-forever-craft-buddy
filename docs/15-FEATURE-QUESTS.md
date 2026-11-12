# 15 · Modül: Görevler (`Modules/Quests`)

> **Durum:** Planlandı (P12-4, P12-5, P12-12 … P12-14, bkz. `08-ROADMAP.md`). Kararlar: ADR-021, ADR-022. Doğrulanacak API'ler: `01-TARGET-CLIENT.md` V47–V50.

## Amaç

Görevlerle ilgili tekrarlanan işleri oyuncunun yerine yapmak ve görev hedeflerini dünyada göstermek:

1. **Otomatik kabul:** Görev veren NPC'yle konuşunca sunulan görevler kabul edilir.
2. **Otomatik teslim:** Tamamlanmış görevler teslim edilir. **Birden çok ödül seçeneği varsa seçim oyuncuya bırakılır.**
3. **Nameplate görev işareti:** Görev günlüğündeki bir görev için öldürülmesi veya yağmalanması gereken yaratığın nameplate'inde küçük bir ikon ve kalan sayı görünür.

Sidebar'a yeni sayfa: **Görevler** (`ARAÇLAR` grubunda, Kolaylıklar'ın altında, `quest` glifi).

## Kullanıcı hikayeleri

- **S26.** Otomatik kabulü açtığımda görev veren NPC'yle konuşunca görevler kendiliğinden kabul edilsin; düşük seviyeli (gri) görevler istersem atlansın.
- **S27.** Otomatik teslimi açtığımda tamamlanmış görevlerim teslim edilsin. Ödül seçmem gereken görevde pencere açık kalsın, seçimi ben yapayım.
- **S28.** Bir NPC'de otomasyonun çalışmasını istemezsem konuşurken Shift'i basılı tutayım.
- **S29.** Nameplate işaretini açtığımda görevim için öldürmem veya yağmalamam gereken yaratıkları uzaktan tanıyayım; kaç tane kaldığını göreyim.
- **S30.** İşaretin yerini (adın solu, sağı, üstü) ve boyutunu seçebileyim; Questie'nin kendi ikonlarıyla çakışıyorsa uyarı göreyim.

## Kapsam

| Dahil (P12) | Hariç (sonra) |
|---|---|
| Gossip (`GOSSIP_SHOW`) ve eski tip karşılama (`QUEST_GREETING`) pencereleri | Görevsiz gossip seçeneklerini otomatik seçmek ("sohbeti atla") |
| Gri görevleri atlama, paylaşılan görevler ve escort onayı (ayarla) | NPC veya görev bazında kara liste |
| Tek ödüllü ve ödülsüz görevi teslim; çok ödüllüde bekleme | "En değerli ödülü işaretle" (Blizzard'ın ödül butonlarına dokunur) |
| Teslim için altın isteyen görevi atlama (ayarla açılır) | Görev metnini hızlandırma, ses kapatma |
| Nameplate'te öldürme ve yağma işareti, kalan sayı | Nameplate'i boyamak, minimap'te görev alanı |
| Statik görev hedefi verisi (QuestieDB'den, veri hattı) | Questie'nin çalışma anı verisini okumak |

## Otomasyon akışı

```
Her olayda önce: modül açık · özellik açık · güvenli mod kapalı · Shift basılı değil
                 değilse → hiçbir şey yapma

GOSSIP_SHOW
  1. teslim açıksa: Logic.PickTurnIn(GetActiveQuests()) → isComplete olan ilk görev
       → C_GossipInfo.SelectActiveQuest(questID)                    (bu görev verende henüz seçilmediyse)
  2. değilse kabul açıksa: Logic.PickAccept(GetAvailableQuests()) → ilk uygun görev
       → C_GossipInfo.SelectAvailableQuest(questID)                 (bu görev verende henüz seçilmediyse)
  Olay başına tek seçim. Görev penceresi kapanınca NPC gossip'i yeniden açar → sıradaki.

QUEST_GREETING                    (eski tip karşılama; aynı kurallar, indeksle)
  GetNumActiveQuests / GetActiveTitle(i) → isComplete → SelectActiveQuest(i)
  GetNumAvailableQuests / GetAvailableQuestInfo(i) → isTrivial … → SelectAvailableQuest(i)

QUEST_DETAIL                      (kabul açıksa; Logic.AcceptAction)
  QuestGetAutoAccept() → AcknowledgeAutoAcceptQuest()  (istemci zaten kabul etti; ayarlardan bağımsız)
  paylaşan bir oyuncu ve "paylaşılanları kabul et" kapalı → dur
  görev günlüğü dolu → dur (kırmızı "günlük dolu" hatası çıkmasın)
  gri ve "gri görevleri atla" açık (C_QuestLog.IsQuestTrivial varsa) → dur
  → AcceptQuest()

QUEST_ACCEPT_CONFIRM              (escort başlatma; "escort onayı" açıksa)
  → ConfirmAcceptQuest(), StaticPopup_Hide("QUEST_ACCEPT")

QUEST_PROGRESS                    (teslim açıksa; Logic.CompleteAction)
  IsQuestCompletable() değil → dur (eksik eşya; pencere açık kalır)
  GetQuestMoneyToGet() > 0 ve "altınla teslim" kapalı → dur
  → CompleteQuest()

QUEST_COMPLETE                    (teslim açıksa)
  Logic.RewardAction(GetNumQuestChoices())
    0 seçenek → GetQuestReward(0)    1 seçenek → GetQuestReward(1)
    2+ seçenek → hiçbir şey yapma: pencere açık kalır, oyuncu seçer
```

- **Döngü koruması:** Aynı görev veren (`"npc"` unit'inin npcID'si, yoksa adı) son seçimden sonraki 30 sn içinde (`M.PICK_MEMORY`) aynı görevi ikinci kez seçmez. Gossip penceresi her görevden sonra kapanıp yeniden açıldığı için "etkileşim" pencereyle değil görev verenle ölçülür. Böylece kabul edilemeyen bir görev (ön koşul, sunucu reddi) ya da oyuncunun ödül penceresinden geri çıktığı görev döngüye girmez.
- **Sohbet mesajı yok:** Oyun zaten `Quest accepted: …` ve `… completed.` yazar.
- **Pencerelere dokunulmaz:** `QuestFrame`, `GossipFrame` ve görev pencerelerini değiştiren addonlar (Immersion, DialogueUI) okunmaz, gizlenmez; sadece genel API çağrılır. Oyun pencereyi kendisi kapatır.
- **Savaş:** Görev API'leri korumalı değil; savaşta da çalışır.

## Nameplate görev işareti

### Veri

- **Kaynak:** Veri hattı (`tools/build-data`, P12-12) QuestieDB'nin görev tablosunu da okur. Her görevin hedefleri:
  - Öldürme: `creatureObjectives` ve `killCreditObjectives` (aynı hedefe sayılan NPC'ler).
  - Yağma: `itemObjectives` → eşyanın `npcDrops` listesi.
- **Çıktı:** `Data/Quests/Generated.lua`, `ns.Data.QuestTargets[npcID] = "783a 7A"`. Her parça bir görev ID'si ve bir harf; bellekte tablo yerine tek string (P12-12).
  - Harf `a…z`: görevin 1.…26. öldürme hedefi. Sıra önce `creatureObjectives`, sonra `killCreditObjectives`.
  - Harf `A…Z`: görevin 1.…26. eşya hedefi (bu NPC düşürüyor).
  - Çözümü `Logic.UnpackTargets`; üretici `tools/build-data/questtargets.lua` aynı biçimi yazar.
- **Dünya düşüşleri atlanır:** 40'tan fazla NPC'den düşen bir eşya hedefi (`DROP_LIMIT`; iksirler, kumaş, süt gibi) hiçbir NPC'yi işaretlemez. İlk derlemede 122 eşya hedefi böyle (15.475 eşleşme). Liste raporda.
- **Giriş noktası:** `lua tools/build-data/build-quests.lua --questiedb "<AddOns>/QuestieDB"`. Rapor `tools/out/quests-report.md`: görev ve NPC sayısı, boyut, en çok hedefi olan NPC'ler, atlanan eşyalar.
- **Bütçe:** dosya < 300 KB, yükleme < 20 ms. İlk derleme: 1926 görev, 3487 NPC, 160 KB, Lua 5.1'de yükleme ~2 ms.

### Çalışma anı

- **`Services/QuestLog.lua`** (yeni servis): görev günlüğünün anlık görüntüsü, `{ [questID] = { complete, objectives = { { type, finished, have, need } } } }`.
  - Kaynak: `C_QuestLog.GetNumQuestLogEntries`, `GetInfo`, `GetQuestObjectives`.
  - Olaylar: `QUEST_LOG_UPDATE`, `UNIT_QUEST_LOG_CHANGED("player")`, `QUEST_ACCEPTED`, `QUEST_REMOVED`, `QUEST_TURNED_IN`. 0,2 sn'de bir toplanır.
  - Yayın: `NESTIE_QUESTLOG_CHANGED`.
  - Başka modüller de kullanabilir.
- **`Logic.MarkerFor(entries, log)`** (saf) → `nil | { kind = "kill" | "loot", remaining }`. Kurallar:
  - Görev günlükte ve tamamlanmamış olmalı.
  - Oyundaki hedeflerden aynı türün (`"monster"` / `"item"`) `index`'inci olanı bitmemiş olmalı.
  - Kalan sayı: `need - have`. Birden çok hedef eşleşirse toplanır.
  - Oyundaki o türden hedef sayısı veriyle tutmuyorsa işaret konur ama sayı gösterilmez (V49).
  - Öldürme hedefi yağmadan önce gelir: ikon kılıç olur.
- **`UI/Nameplates/Markers.lua`** (yeni, genel): unit'e işaret koyar ve kaldırır.
  - Havuzdan küçük bir frame; plate'e `SetParent` edilir, plate gizlenince o da gizlenir.
  - Çapa: Blizzard'ın `plate.UnitFrame` görünürse adına, değilse plate'in kendisine. Plater, Platynator, ElvUI ve Kui `UnitFrame`'i gizler; o zaman işaret plate'in üst ortasına göre konur.
  - Her `SetPoint` `SafeCall` içinde; hata olursa plate'e düşer.
  - Fare almaz (tıklamalar nameplate'e geçer).
- **Akış:**
  - `NAME_PLATE_UNIT_ADDED(unit)` → `UnitGUID(unit)` (`Compat.IsSecret` ise dur) → `Creature`/`Vehicle` GUID'inden npcID → `QuestTargets[npcID]` → `MarkerFor` → işaret.
  - npcID unit'e göre önbelleklenir; `NESTIE_QUESTLOG_CHANGED` gelince açık plate'ler önbellekteki npcID'yle yeniden hesaplanır (GUID tekrar okunmaz).
  - `NAME_PLATE_UNIT_REMOVED` → işaret havuza.
  - **Ölü yaratık** (kullanıcı raporu, 2026-11-05): cesedin nameplate'i açık kalabiliyor. `Compat.UnitIsDead(unit)` doğruysa işaret konmaz; `UNIT_HEALTH` (işaret açıkken dinlenir) ölen yaratığın işaretini hemen kaldırır, günlük değişince ve savaştan sonra her plate yeniden kontrol edilir. Savaşta ölüm bilgisi gizliyse (secret) işaret savaş bitene kadar kalır.
- **Savaş:** Savaşta GUID gizli dönebilir. O durumda yeni plate'e işaret konmaz; var olanlar kalır ve sayıları güncellenir. `PLAYER_REGEN_ENABLED`'da açık plate'ler baştan işlenir.
- **Görünüm:**
  - İkon: öldürme için `sword` (renk `quest.kill`), yağma için `bag` (renk `quest.loot`).
  - Kalan sayı ikonun yanında `numeric` fontla, gölgeli.
  - Konum: `left` (adın solu, varsayılan) | `right` | `top`. Boyut 12–24 px (varsayılan 16).
  - Mesafe: işaretle nameplate arası 0–24 px (`offset`, varsayılan 8). Bazı nameplate addonlarının barı plate'ten geniş (EllesmereUI +6 px); oyuncu işaret bara değiyorsa artırır (P13-2).
  - Nameplate'in boyu ve metni değişmez. Rengi sadece "Turuncu can barı" açıksa ve nameplate Blizzard'ınsa değişir (aşağıda, ADR-024).
- **Turuncu can barı (P13-3, ADR-024):** oyuncu açarsa (`tint`, varsayılan kapalı) işaretli yaratığın can barı `quest.tint` (açık turuncu) olur.
  - Sadece Blizzard'ın unit frame'i görünürken. Başka addonun çizdiği nameplate'e dokunulmaz; sayfa "nameplate'lerini X çiziyor" satırını gösterir (`Quests.OTHER_ADDONS`, `plates = true`).
  - Tek kanca: `hooksecurefunc("CompactUnitFrame_UpdateHealthColor")`, ilk boyamada kurulur; boyalı olmayan frame için tek tablo okuması.
  - Başkasının vurduğu yaratık (`UnitIsTapDenied`) boyanmaz. İşaret kalkınca bar Blizzard'ın rengine döner.
- **Kapalıyken:** olay aboneliği yok, havuz boş.

### Questie

Questie'nin kendi nameplate ikon ayarı vardır. Nestie o ayarı okumaz (12 §2). Questie yüklüyse kartta tek satır uyarı: `Questie de nameplate'lere görev ikonu koyabilir (kendi ayarı). İkisi açıksa iki ikon görünür; birini kapat.`

## Modül (`Module.lua`)

```lua
local M = ns.ModuleManager:Register("Quests", {
  order = 32, titleKey = "MODULE_QUESTS_TITLE", navKey = "MODULE_QUESTS_NAV", descKey = "MODULE_QUESTS_DESC",
  icon = "Interface\\GossipFrame\\AvailableQuestIcon", navIcon = "quest", group = "utility",
  defaults = {
    accept = { enabled = false, skipTrivial = true, shared = false, escort = false },
    turnIn = { enabled = false, payGold = false },
    nameplates = { enabled = false, kill = true, loot = true, count = true, position = "left", size = 16 },
  },
})
```

- Modül varsayılan açık (sayfa görünür), özellikler varsayılan kapalı (ADR-020 çizgisi).
- Ayarlar hesap genelinde.
- `GetSettingsSchema` yok: ayarların tek yeri Görevler sayfası.
- Olaylar `self:On(...)` ile. Nameplate olayları sadece işaret açıkken dinlenir.
- Debug:
  - `/nestie debug quests`: V47–V50 API'lerinin durumu, günlükteki görev sayısı ve kapasite, açık nameplate'ler ve işaretleri.
  - `/nestie debug quests <npcID>`: o NPC için verideki görevler ve `MarkerFor` sonucu.

## Saf mantık (`Logic.lua`, `tests/quests_spec.lua`)

Görev listeleri `Compat.GetGossipQuests` / `GetGreetingQuests`'ten gelir: `{ key, questID, index, isComplete, isTrivial, isIgnored }`; `key` görev ID'si (eski tip pencerede ID yoksa başlık). Aynı fonksiyonlar iki pencere türünde de kullanılır.

- **`Logic.PickTurnIn(quests, picked)`** → `isComplete` olan ve seçilmemiş ilk görev, ya da `nil`.
- **`Logic.PickAccept(quests, opts, picked)`** → ilk uygun görev, ya da `nil`:
  - Atlananlar: `isIgnored`, `opts.skipTrivial` iken `isTrivial`, `picked[key]` (bu görev verende seçildi).
  - `opts.logFull` iken hiçbiri.
  - Kalanlar listedeki sırayla.
- **`Logic.AcceptAction(offer, opts)`** → `"accept" | "acknowledge" | nil, sebep` (`"shared" | "full" | "trivial"`). İstemcinin zaten kabul ettiği görev her zaman `"acknowledge"`.
- **`Logic.CompleteAction(progress, opts)`** → `"complete" | nil, sebep` (`"items" | "gold"`).
- **`Logic.RewardAction(numChoices)`** → `"take", choice` (0 → 0, 1 → 1) | `"choose"` (2+).
- **`Logic.MarkerFor(entries, log)`**: yukarıdaki kurallar.
- **`Logic.MostValuable(choices)`** (P14-6) → en değerli seçeneğin sırası | nil, bekleyen fiyat var mı.

## Ödül işareti (P14-6, `Rewards.lua`, ADR-027)

- Seçmeli ödüller arasında satıcıya en pahalı satılanın (fiyat × adet) ikonunun sağ üst köşesine altın para. İki veya daha çok seçenek gerekir; eşitlikte işaret yok. **Hiçbir şey seçilmez** (ADR-022).
- Görev penceresinde ve görev günlüğünün ayrıntısında. `hooksecurefunc("QuestInfo_Display")`, ayar ilk açıldığında bir kez; önbellekte olmayan eşya için tek `GET_ITEM_INFO_RECEIVED`.
- Ayar: Görevler → `Görev ödülleri` kartı → `En değerlisini işaretle` (varsayılan açık). Pawn yüklüyse "Pawn yükseltmeleri kendi oklarıyla işaretler" satırı; EllesmereUI Forever Essentials yüklüyse "başka bir addon da işaretliyor" satırı.

## Sayfa (`Page.lua`)

```
│  Görevler                                                                    │
│  Görev verenlerle konuşurken ve dünyada Nestie yardım eder                   │
│  ┌ OTOMATİK KABUL ──────────────────────────────────────────────── [  ●] ┐  │
│  │ Gri görevleri atla              Seviyene göre çok kolay görevler   [●]  │  │
│  │ Paylaşılan görevleri kabul et   Grup arkadaşlarının paylaştıkları  [ ]  │  │
│  │ Escort görevlerini başlat       Biri escort başlatınca onayla      [ ]  │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ OTOMATİK TESLİM ─────────────────────────────────────────────── [  ●] ┐  │
│  │ Altın isteyen görevler          Teslim için altın ödenir            [ ]  │  │
│  │ Ödül seçimi                     Birden çok ödül varsa seçimi sana bırakır │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ NAMEPLATE GÖREV İŞARETİ ─────────────────────────────────────── [  ●] ┐  │
│  │ Öldürme hedefleri  [●]   Yağma hedefleri  [●]   Kalan sayı  [●]         │  │
│  │ Konum              [ Solda │ Sağda │ Üstte ]                            │  │
│  │ Boyut              ──●──────  16                                        │  │
│  │ Mesafe             ───●─────  8 px                                      │  │
│  │ Turuncu can barı                                                  [  ] │  │
│  │ Başka bir addon da bunu yapıyor · Questie …                             │  │
│  │ Nameplate'ler başka bir addondan · EllesmereUI Nameplates …            │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ GENEL ────────────────────────────────────────────────────────────────┐  │
│  │ Shift ile atla: konuşurken Shift basılıysa hiçbir şey yapılmaz         │  │
│  │ Başka bir addon da bunu yapıyor · Questie, Leatrix Plus …              │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
```

- Kartlar Kolaylıklar sayfasıyla aynı kurucudan gelir (`UI.SettingRows`, başlıkta anahtar).
- **Diğer addonlar** (`Quests.OTHER_ADDONS`, sadece `C_AddOns.IsAddOnLoaded`):
  - Otomasyon: `Questie` (kendi otomatik kabul ve teslim ayarı), `Leatrix_Plus`, `AutoTurnIn`, `QuickQuest`.
  - Nameplate: `Questie`.
  - Nameplate'i kendisi çizen (`plates`, boyama onlara ulaşmaz): `EllesmereUINameplates`, `Plater`, `Platynator`, `Kui_Nameplates`, `TidyPlates_ThreatPlates`. ElvUI listede yok: nameplate modülü kapalı olabilir.
- **Güvenli mod:** Genel kartında satır.
- **Mockup:** `docs/ui-mockup.html` §3d "Ana pencere: Görevler" ve nameplate görünümü (TR ve EN).

## Uyumluluk (12)

- Sadece genel API: `C_GossipInfo.Select*`, `AcceptQuest`, `CompleteQuest`, `GetQuestReward`, `ConfirmAcceptQuest`. Korumalı çağrı yok.
- Blizzard'ın görev ve gossip frame'lerine kanca yok. Nameplate'lerde sadece Nestie'nin kendi frame'i var; Blizzard'ın veya nameplate addonunun frame'lerine yazılmaz, metotları değiştirilmez. Tek istisna oyuncunun açtığı turuncu can barı: Blizzard'ın kendi barına `SetStatusBarColor`, `hooksecurefunc` ile (ADR-024); nameplate addonlarının barlarına hiç.
- Aynı işi yapan iki addon: ikincisi açılmış bir pencere bulamaz veya görev zaten kabul edilmiştir. Lua hatası olmaz, en fazla oyunun kırmızı hata satırı çıkar. Uyarı satırı kullanıcıyı bilgilendirir.
- Güvenli modda otomasyon çalışmaz, nameplate işareti konmaz.

## Dil anahtarları (öneri, 11 §4.4)

| Anahtar | Türkçe | English |
|---|---|---|
| `MODULE_QUESTS_TITLE` / `_NAV` | Görevler | Quests |
| `MODULE_QUESTS_DESC` | Otomatik kabul ve teslim, nameplate görev işareti | Auto-accept, auto turn-in and quest marks on nameplates |
| `QUESTS_SUBTITLE` | Görev verenlerle konuşurken ve dünyada Nestie yardım eder | Nestie helps at quest givers and out in the world |
| `QUESTS_ACCEPT_TITLE` | Otomatik kabul | Auto-accept |
| `QUESTS_TURNIN_TITLE` | Otomatik teslim | Auto turn-in |
| `QUESTS_SKIP_TRIVIAL` | Gri görevleri atla | Skip grey quests |
| `QUESTS_SHARED` | Paylaşılan görevleri kabul et | Accept shared quests |
| `QUESTS_ESCORT` | Escort görevlerini başlat | Start escort quests |
| `QUESTS_PAY_GOLD` | Altın isteyen görevler | Quests that cost gold |
| `QUESTS_REWARD_CHOICE` | Ödül seçimi | Reward choice |
| `QUESTS_NAMEPLATES_TITLE` | Nameplate görev işareti | Quest marks on nameplates |
| `QUESTS_MARK_KILL` / `_LOOT` | Öldürme hedefleri / Yağma hedefleri | Kill targets / Loot targets |
| `QUESTS_MARK_COUNT` | Kalan sayı | Number left |
| `QUESTS_MARK_OFFSET` | Mesafe | Distance |
| `QUESTS_MARK_TINT` | Turuncu can barı | Orange health bar |
| `QUESTS_TINT_OTHER_TITLE` | Nameplate'ler başka bir addondan | Nameplates from another addon |
| (terim) nameplate | nameplate | nameplate |
| (terim) turn in | teslim etmek | turn in |

## Kabul kriterleri

- [ ] Yeni kurulumda üç özellik de kapalı; görev veren NPC'de hiçbir şey olmaz, nameplate'lerde işaret yok.
- [ ] Otomatik kabul açık: birkaç görevi olan NPC'de görevler sırayla kabul edilir; gri görevler (ayar açıkken) kalır; günlük doluyken deneme yok.
- [ ] Otomatik teslim açık: tamamlanmış görev teslim edilir. Tek ödüllü görevde ödül alınır. 3 ödüllü görevde pencere açık bekler, seçince teslim olur.
- [ ] Eksik eşyalı görevde pencere açık kalır; altın isteyen görev (ayar kapalıyken) teslim edilmez.
- [ ] Shift basılıyken hiçbir şey olmaz; aynı görev aynı görev verende 30 sn içinde iki kez seçilmez.
- [ ] Nameplate işareti açık: görev hedefi yaratıkta kılıç + kalan sayı, yağma hedefinde çanta; görev bitince işaretler kaybolur, sayı her öldürmede azalır.
- [ ] Plater veya ElvUI nameplate'leriyle de işaret doğru yerde, Lua hatası yok; Questie yüklüyken uyarı satırı var.
- [ ] Savaşta Lua hatası veya secret value hatası yok; savaş sonrası işaretler tamam.
- [ ] Modül kapatılınca sayfa kalkar, otomasyon durur, işaretler silinir; güvenli modda hiçbiri çalışmaz.
- [ ] Tüm metinler TR/EN, dil değişimi reload'suz; `tests/locale_spec.lua` geçer.
- [ ] `tests/quests_spec.lua`: `PickTurnIn`, `PickAccept`, `AcceptAction`, `CompleteAction`, `RewardAction` (0, 1, 3 seçenek), `MarkerFor` (tamamlanmış görev, eşleşmeyen sıra, iki görev); sahte görev verenle tam akış; sahte nameplate'le ekle/kaldır ve secret GUID.

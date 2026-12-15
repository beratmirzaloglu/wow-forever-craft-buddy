# 12 · Diğer Addonlarla Uyumluluk

> **Gereksinim:** CraftBuddy, popüler addonlarla birlikte sorunsuz çalışmalı. Ne kendi hata vermeli ne de başka bir addonun hata vermesine yol açmalı.
> Lua yazarken `wow-forever-api` skill'indeki "Uyumluluk" bölümüne uy.

## 1. İlkeler

1. **İyi komşu ol.** CraftBuddy başka bir addonun ya da Blizzard'ın sahip olduğu hiçbir şeyi değiştirmez, gizlemez, yeniden konumlandırmaz.
2. **Sadece ekle, asla ezme.** Blizzard veya başka addonların fonksiyonları üzerine yazılmaz. Gerekirse `hooksecurefunc` (sonradan çalışan, zincire dokunmayan kanca) kullanılır.
3. **Hata yalıtımı.** CraftBuddy'nin her giriş noktası (olay, OnUpdate, menü, tooltip, slash) `Util.SafeCall` ile sarılır. CraftBuddy'de oluşan bir hata başka bir addonun akışını asla kesmez.
4. **Varlığı sor, varsayma.** Başka bir addonun API'si kullanılmadan önce hem addon yüklü mü (`C_AddOns.IsAddOnLoaded`) hem de çağrılacak fonksiyon var mı diye kontrol edilir. Yoksa sessizce geri çekilir.
5. **Yükleme sırasından bağımsız ol.** Diğer addonlar CraftBuddy'den önce veya sonra yüklenebilir. Entegrasyonlar `PLAYER_LOGIN` sonrasında kurulur. Sonradan yüklenen (LoadOnDemand) addonlar `ADDON_LOADED` ile yakalanır.
6. **Ayarları değiştirme.** CVar'lar (örn. `rotateMinimap`) sadece okunur. Varsayılan kısayol tuşu atanmaz (çakışma riski). Global font ve UI ölçeği değiştirilmez. **İstisnalar, hepsi oyuncu açtığında ve geri verilerek:**
   - **CVar'lar (ADR-041):** sadece `Services/CVarGuard` üzerinden, geçici: iş bitince, çıkışta ve sonraki girişte geri yazılır; oyuncu arada değiştirirse dokunulmaz. Meslekler soft target ve ses CVar'larını (24; deri yüzülebilir ceset işareti `SoftTargetInteract` ve `SoftTargetNameplateInteract`, ADR-065), Savaş Yazısı hasar sayılarının boyut ve hareket CVar'larını (`WorldTextScale(_v2)`, `floatingCombatTextCombatDamageDirectionalScale(_v2)`, 23) bu yolla yazar.
   - **Hasar sayılarının fontu (ADR-039):** Savaş Yazısı `DAMAGE_TEXT_FONT` global'ini ve `CombatTextFont` font nesnesini değiştirir; kapatınca oyunun değerleri geri gelir (23).
   - **Tuş:** tek tuşla balık sadece CraftBuddy'nin kendi bağlamasına (`CRAFTBUDDY_FISHING`) oyuncunun atadığı tuşa override koyar (24).
7. **Kapatılabilir ol.** Her entegrasyon Ayarlar → Uyumluluk bölümünden tek tek kapatılabilir. Sorun çıkarsa kullanıcı diğer addonunu kapatmak zorunda kalmaz.

## 2. Kurallar (kod tarafı)

| Alan | Kural |
|---|---|
| Global isimler | Sadece: `CraftBuddy`, `CraftBuddyDB`, `CraftBuddyCharDB`, `SLASH_CRAFTBUDDY1`, `BINDING_*_CRAFTBUDDY*`, `BINDING_NAME_CLICK CraftBuddy*` (CraftBuddy düğmesine tuş atama), `CraftBuddy_OnAddonCompartment*` ve `CraftBuddy` önekli frame/font adları. Başka global yok |
| Slash komutları | `/craftbuddy`. Kısa takma ad (`/cbuddy`) sadece `SlashCmdList` içinde başka bir addon kullanmıyorsa kaydedilir |
| Blizzard frame'leri | Metot ezme, `SetScript` ile script değiştirme, `SetParent`/`ClearAllPoints` ile taşıma, `Hide` ile gizleme **yasak**. Sadece `HookScript` / `hooksecurefunc` |
| Menüler | CraftBuddy sadece **kendi** bağlam menülerini açar (`MenuUtil.CreateContextMenu`: hızlı menü, sayaç ve çubuk menüleri). 3.0'dan beri (ADR-060) Blizzard'ın ve başka addonların menülerine (minimap dürbünü, dünya haritası filtresi) öğe eklenmez |
| Tooltip | Pin ve satır tooltip'leri için **CraftBuddy'nin kendi tooltip'i**: `CreateFrame("GameTooltip", "CraftBuddyTooltip", UIParent, "GameTooltipTemplate")`. Ortak `GameTooltip`'e satır eklenmez. Böylece tooltip addonları (TipTac, ElvUI, idTip, Questie) ile karışmaz |
| Olaylar | `RegisterAllEvents` yasak. Başka frame'lerin olayları unregister edilmez |
| Minimap | Waypoint pin'i `Minimap`'e doğrudan değil, CraftBuddy'nin **tek, isimsiz bir katman frame'ine** (`Minimap`'in çocuğu) eklenir. Buton toplayıcı addonlar (MinimapButtonButton, MBB) isimsiz pin'i buton sanmaz. Minimap boyutu, şekli, ölçeği ve ebeveyni değiştirilmez |
| Minimap şekli | `GetMinimapShape()` (SexyMap, ElvUI, BasicMinimap gibi addonların tanımladığı global) varsa kullanılır. Yoksa yuvarlak varsayılır |
| Frame seviyeleri | Pin katmanı `Minimap:GetFrameLevel() + 5`. Diğer addon pin'lerinin (Questie, GatherMate2, HandyNotes, TomTom) üstüne çıkmak için seviye yarışına girilmez |
| Kütüphaneler | Kütüphane gömülürse **sadece LibStub sürümlemesiyle** ve değiştirilmemiş kopya olarak. Şu an gömülü kütüphane yok |
| Satıcı ve eğitmen pencereleri | CraftBuddy eğitmen penceresini okumaz (3.0'da NPC öğrenme modu kaldırıldı). **Kolaylıklar modülü** (P11, 13, ADR-020) sadece kullanıcı açtıysa tamir eder ve satar: yalnız `RepairAllItems` ve `C_Container.UseContainerItem`, yalnız satıcı penceresi açıkken; `MerchantFrame`'e ve çanta butonlarına kanca yok, savaşta ve güvenli modda çalışmaz |
| Font | Kendi font objeleri (`CraftBuddyFont*`). `STANDARD_TEXT_FONT` gibi globaller okunmaz ve değiştirilmez; ElvUI font değişiklikleri CraftBuddy'yi bozmaz. İstisna: Savaş Yazısı açıkken `DAMAGE_TEXT_FONT` ve `CombatTextFont` (ADR-039, 23) |
| Ölçek | `PixelUtil` ile çizim. ElvUI "pixel perfect" gibi farklı `uiScale` değerlerinde 1 px çizgiler bulanıklaşmaz |
| Secure | Secure template ve protected çağrı yok (ADR-010). Tek istisna: yemi takan, snippet'siz eylem düğmesi `CraftBuddyLureButton` (ADR-067); sadece CraftBuddy'nin balık tuşu ona bağlanır, öznitelikleri savaş dışında yazılır. Savaşta hiçbir Blizzard frame'ine dokunulmaz |

## 3. Yumuşak entegrasyonlar (varsa kullan, yoksa yok say)

`Core/Integrations.lua` küçük bir kayıt tutar. Her entegrasyon bağımsızdır, kendi `SafeCall`'u içinde çalışır, ayarlardan kapatılabilir.

```lua
ns.Integrations:Register({
  id = "tomtom",
  labelKey = "COMPAT_TOMTOM",
  detect = function()
    return Compat.IsAddOnLoaded("TomTom") and type(TomTom) == "table"
      and type(TomTom.AddWaypoint) == "function" and type(TomTom.RemoveWaypoint) == "function"
  end,
  enable = function() ns.Services.Waypoints:UseProvider("TomTom") end,
  disable = function() ns.Services.Waypoints:UseProvider("Blizzard") end,
})
```

| Entegrasyon | Ne kazandırır | Tespit |
|---|---|---|
| **TomTom** | Waypoint ve yön oku TomTom'dan | `TomTom.AddWaypoint` var mı. CraftBuddy sadece kendi kurduğu waypoint'i siler, kullanıcınınkilere dokunmaz |
| **LibDBIcon-1.0** | Minimap butonu LibDBIcon ile oluşturulur; buton toplayıcılar (MinimapButtonButton, ElvUI, SexyMap) onu tanır ve yönetir | `LibStub` ve `LibStub("LibDBIcon-1.0", true)` başka bir addon tarafından yüklenmişse. Yoksa CraftBuddy kendi butonunu kullanır |
| **LibDataBroker-1.1** | Titan Panel, ChocolateBar, ElvUI datatext gibi panellerde CraftBuddy başlatıcısı (sol tık aç, sağ tık hızlı menü) | `LibStub("LibDataBroker-1.1", true)` |
| **Addon Compartment** | Blizzard'ın addon menüsünde CraftBuddy girişi | `AddonCompartmentFrame` varsa (V20) |
| **Oyun Seçenekleri girişi** (P15b) | ESC → Options → AddOns listesinde "CraftBuddy"; seçilince CraftBuddy'nin Ayarlar sayfası açılır (ADR-030) | `Settings.RegisterCanvasLayoutCategory` varsa (V19, V65). Kategori bir kez kaydedilir; kapalıyken sayfa sadece `/craftbuddy`'yi söyler |
| **Auctionator** (P20) | Toplama oturumunun değeri ve meslek yol planı müzayede fiyatıyla (`Services/Prices`, ADR-041); yoksa veya kapalıysa satıcı fiyatı; kuyruğun eksikleri Auctionator'da `CraftBuddy · <meslek> queue` alışveriş listesi olarak durur ve kuyrukla değişir (ADR-098; `CreateShoppingList`, varsa `DeleteShoppingList`/`GetAllShoppingListNames`) | `Auctionator.API.v1.GetAuctionPriceByItemID` var mı. Sadece okunur; secret fiyat kullanılmaz |
| **Baganator** (ADR-063) | Baganator'ın kendi çanta düğmelerinde yükseltme ikonu: CraftBuddy, Baganator'ın yükseltme kaynağı olur, ikonu Baganator çizer | `Baganator.API.RegisterUpgradePlugin` var mı (Baganator Forever'ı, Interface 16001, destekliyor). Kaynak bir kez kaydedilir (geri alma API'si yok); entegrasyon, güvenli mod, Ekipman modülü veya çanta okları kapalıyken cevap `false`. Baganator'da başka bir kaynak seçiliyse ona dokunulmaz; Uyumluluk satırı bunu söyler |
| **OpenMap Flightmap** | Rotanın uçuşu onun uçuş haritasında parlar | Pin'leri sadece okunur: ekranda ve görünümünün içinde çizili, `pin.node = { slot, omID, isTaxiSlot }` (22 §Uçuş haritasında hedef). Bulunamazsa CraftBuddy'nin kendi kartı ve `Uç` düğmesi; addonun hiçbir şeyine dokunulmaz |
| **OpenMap** (ADR-064) | Dikişsiz haritasında Shift + sağ tıkla yol tarifi, imlecin altındaki bölgeye | `OpenMapAPI`, major 1, sürüm ≥ 3 (`IsStitched`, `CursorPosition`, `MapAt`, `MapFromWorld`); her çağrı korumalı. Kapalıyken veya başka sürümde dikişsiz haritadaki tık bir şey kurmaz |
| **Pawn** (P35, ADR-068) | Beceri rehberinin Yükseltmeler sekmesi ve okları Pawn'ın sözüyle (`Services/Upgrades`) | `PawnShouldItemLinkHaveUpgradeArrow` var mı; sadece `PawnIsInitialized` iken `(link, true)` ile sorulur, `nil` "henüz bilmiyor" demek. Pawn'a çanta addonu olarak **kaydolunmaz** (`PawnRegisterThirdPartyBag` Pawn'ın kendi çanta oklarını kapatır); Pawn'ın hiçbir şeyi kancalanmaz, yazılmaz |
| **ForeverGear** (P35, ADR-068) | Aynısı ForeverGear'ın sözüyle (aktif profili, en az yükseltme eşiği) | `ForeverGearAPI.IsUpgrade` var mı (apiVersion 2; `IsReady`, `RegisterCallback`/`UnregisterCallback` varsa kullanılır). Geri çağrı sadece entegrasyon açıkken, sahibi `"CraftBuddy"` |
| **Forever Leveling BiS** (ADR-099) | Aynısı Forever Leveling BiS'in ana uzmanlık kazancıyla (yüzdesi giyilen ekipmanın toplam puanına göre) | Belgelenmiş API: `ForeverLevelingBiS_API.GetGain` var mı; `GetGain(link)` ≥ `UPGRADE_GAIN` yükseltme, giyilemiyorsa `{ later = true }` ile de sorulur, `loading` "henüz bilmiyor". Yüzde `GetTotals().worn`'a göre (v6). `OnChanged` dinleyicisi ilk soruda bir kez verilir, geri alınamadığı için kapalıyken bir şey yapmaz, 0,5 sn bekleyip tek değişim. Hiçbir şeyi kancalanmaz, yazılmaz |
| **OneForAll** (ADR-097) | Aynısı OneForAll'ın "Gear Value"suyla (yükseltmenin yüzdesiyle) | Belgelenmiş bir API yok; addon ad alanını `_G.OneForAll` olarak açıyor ve kendi okları `OneForAll.GearValue.Change(itemID, link)`'i soruyor ("up"/"new" = yükseltme). Var mı diye bakılır, `pcall` içinde sadece okunur; Gear Planner başka bir karakter için planlarken (`OneForAll.Who.Active()`) cevap yok. Geri çağrısı yok; ekipman ve seviye değişimini CraftBuddy kendisi duyar |
| **BugGrabber** | CraftBuddy hataları BugSack'te düzgün görünür | Ek iş yok; hatalar normal Lua hatası olarak raporlanır |

> Bu kütüphaneler CraftBuddy'ye **gömülmez**. Başka bir addon zaten yüklemişse kullanılır (ADR-002 ile uyumlu).

Uygulama (P7-4): LibDBIcon ve LDB aynı LDB nesnesini paylaşır. LDB tooltip'i `OnTooltipShow` yerine `OnEnter`/`OnLeave` ile `CraftBuddyTooltip`'te açılır. LibDBIcon kapalı veya yoksa CraftBuddy'nin kendi butonu (`CraftBuddyMinimapButton`) görünür; güvenli modda o da gizlenir, böylece minimap'te CraftBuddy'den hiçbir şey kalmaz (pencere `/craftbuddy` ile açılır).

## 4. Bilinen temas noktaları

Forever'da sürümü olan veya olması muhtemel popüler addonlar. "Forever'da" sütunu P0 ve yayın öncesi testlerde güncellenir.

| Addon | Forever'da | Temas noktası | CraftBuddy'nin davranışı |
|---|---|---|---|
| **Questie** | ✓ (sürümü var) | Minimap/harita pin'leri, kendi "townsfolk" takibi, tooltip satırları | 3.0'dan beri (ADR-060) eğitmen, satıcı ve hizmet NPC'lerini bulmak Questie'nin işi; CraftBuddy'nin NPC pin'i yok. Waypoint pin'i ayrı katmanda, tooltip ayrı |
| **TomTom** | ✓ (sürümü var) | Waypoint, yön oku | Yumuşak entegrasyon (§3) |
| **Details!** | Bildirilmiş | Savaş verisi | Temas yok |
| **Auctionator** | Bildirilmiş | AH penceresi, tooltip satırları, meslek penceresinde maliyet, fiyat API'si | CraftBuddy'nin müzayede penceresi 3.0'da kaldırıldı (ADR-060): müzayede tamamen Auctionator'ın. CraftBuddy sadece fiyat API'sini okur (§3); meslek şeritleri ayrı çerçeveler, birbirine dokunmaz |
| **TradeSkillMaster, Auctioneer, Oribos Exchange** | ? | Kendi müzayede arayüzleri, tooltip fiyatları | Temas yok: CraftBuddy'nin müzayede arayüzü yok, fiyat sadece Auctionator'dan |
| **ElvUI** | ? | Minimap'i yeniden şekillendirir ve taşır, dürbün butonunu gizleyebilir, frame'leri skinler | `GetMinimapShape` desteklenir. CraftBuddy'nin hızlı menüsü minimap butonunun ve LDB'nin sağ tıkıyla açılır, dürbün menüsüne bağlı değildir. CraftBuddy frame'leri ElvUI'ya kendini skinletmez |
| **EllesmereUI** | ✓ (P0-2'de kurulu) | Blizzard font objelerini kendi fontuyla değiştirir (menülerde `Expressway.TTF`, `İ` çizmiyor); menü arka planını, tooltip'leri ve minimap'i skinler | CraftBuddy menü satırları kendi font objesini `SetFontObject` ile alır; EllesmereUI açıkken doğrulandı (`tools/probe-results/menu-test.png`). Menü skini sadece arka plan dokusunu boyar, satırlara dokunmaz. Minimap, pin ve tooltip testi P10-3b'de |
| **SexyMap, BasicMinimap** | ? | Minimap şekli, boyutu, buton gizleme | `GetMinimapShape`, `Minimap:GetWidth()` her tick'te okunur |
| **MinimapButtonButton, MBB** | ? | Minimap butonlarını toplar | LibDBIcon varsa onunla; yoksa kendi butonumuz `CraftBuddy` önekli isimle. Pin'ler isimsiz katmanda |
| **HandyNotes, GatherMate2** | ? | Harita ve minimap pin'leri | CraftBuddy'nin sadece waypoint pin'i var, ayrı katmanda. Seviye yarışı yok |
| **OpenMap** (ve ZMap, WanderMap, Forever Simple World Map, Magnify, PatchToolsMaps) | ✓ (Forever için yazılmış) | Blizzard'ın dünya haritasını dikişsiz yapar ya da zoom'unu yönetir | CraftBuddy'nin kendi dikişsiz haritası 3.0'da kaldırıldı (ADR-060): dünya haritasına hiç kanca kurulmaz. OpenMap dikişsiz görünümdeyken haritada Shift + sağ tık noktayı OpenMap'in API'siyle okur (§3, ADR-064); diğer harita addonlarında düz görünümde çalışır (22) |
| **Leatrix Plus, Leatrix Maps** | ? | Otomatik tamir/satış, harita değişiklikleri | Kolaylıklar açıksa ikisi de tamir/satış yapabilir: maliyet 0 ise CraftBuddy tamir etmez, boşalmış slotları atlar; sayfada uyarı satırı (13) |
| **NiceDamage, FontMagic, ClassicNumbers** | ? | Hasar sayılarının fontu (`DAMAGE_TEXT_FONT`) ve boyutu | Savaş Yazısı açıksa ikisi de aynı fontu yazar; en son yazan görünür. Sayfada "sadece birinden ayarla" satırı (23). ElvUI ve EllesmereUI'nin font seçenekleri de aynı satırda |
| **Scrap** | ✓ (Forever flavor'ı listeleniyor) | Çöp satışı, otomatik tamir | Leatrix Plus ile aynı; uyarı satırı |
| **ElvUI** (satıcı seçenekleri) | ? | "Auto Repair" (lonca/oyuncu) ve "Sell Junk" ayarları | Leatrix Plus ile aynı; ElvUI'nin ayarı okunmaz, sadece yüklü olduğu söylenir |
| **Bagnon, Baganator, ElvUI çantaları** | ? | Çanta frame'lerini değiştirir | CraftBuddy çanta butonlarına kanca kurmaz; "asla satma / her zaman sat" listeleri sürükle-bırak ile dolar, imleç her çanta addonundan çalışır (V45) |
| **Bartender4, Dominos** | ? | Aksiyon barları | Temas yok |
| **Titan Panel, ChocolateBar** | ? | LDB panelleri | Yumuşak entegrasyon (§3) |
| **DBM, BigWigs** | ? | Savaş uyarıları | Temas yok; waypoint pin'inin güncellemesi hafif |
| **Rehber addonları** (RestedXP, Guidelime vb.) | ? | Kendi ok ve waypoint'leri | TomTom yoksa CraftBuddy'nin yön oku (Nav Pill, P11, 14) görünür; Ayarlar → Waypoint → `Yön oku: Kapalı` ile tamamen kapanır |
| **TipTac, idTip** | ? | `GameTooltip` | CraftBuddy kendi tooltip'ini kullanır |
| **What's Training?** | ✓ (Forever sürümü var) | Büyü kitabında eğitim listesi | CraftBuddy'nin eğitim listesi 3.0'da kaldırıldı (ADR-060); temas yok |
| **Questie** (P12) | ✓ | Kendi otomatik kabul/teslim ayarı ve nameplate görev ikonları | Ayarları okunmaz. Görevler sayfasında uyarı satırı. İki otomasyon da açıksa ikincisi pencere bulamaz; Lua hatası yok. İki nameplate ikonu yan yana görünebilir (15, ADR-021) |
| **Leatrix Plus** (P12) | ? | "Automate quests", "Faster auto loot"; "Block duels", "Accept party from friends", "Accept resurrection" | Görevler ve Kolaylıklar sayfalarında uyarı satırı; ayarı okunmaz. Sosyal kartlar (P22-4) ikisi birlikte açıkken ilk cevaplayan kazanır, ikinci çağrı boşa gider, hata yok |
| **AutoTurnIn, QuickQuest** | ? | Otomatik görev kabul/teslim | Görevler sayfasında uyarı satırı |
| **SpeedyAutoLoot, AutoLootPlus** | ? | Hızlı yağma | Kolaylıklar'da uyarı satırı. İki addon aynı slotu alırsa ikincisi boş slot bulur; hata yok |
| **Plater, Platynator, ElvUI nameplate'leri, KuiNameplates** | ? | Blizzard'ın `UnitFrame`'ini gizleyip kendi nameplate'ini çizer | CraftBuddy işareti plate'in kendisine bağlanır, onların frame'lerine yazılmaz; çapa `SafeCall` içinde (V50). Turuncu can barı onlara uygulanmaz; Görevler sayfasında "nameplate'leri X çiziyor" satırı (ADR-024) |
| **Immersion, DialogueUI** | ? | Görev ve gossip penceresini değiştirir | Otomasyon sadece olay ve genel API kullanır, pencereye bakmaz |
| **Titan Panel, ChocolateBar, ElvUI veri metinleri** (P12) | ? | Kendi bilgi çubukları | CraftBuddy'nin bilgi çubuğu ayrı ve kapatılabilir; onlara dokunulmaz (16) |
| **WeakAuras** (buff paketleri) | ? | Kendi buff hatırlatıcıları | CraftBuddy'nin eksik buff sırası ayrı ve kapatılabilir (17) |
| **EllesmereUI modülleri** (P12) | ? (kurulu ama kullanılmıyor; P10-3b) | `EllesmereUINameplates` nameplate'leri çizer; `EllesmereUIAuraBuffReminders` eksik buffları hatırlatır; `EllesmereUIDataBars` bilgi çubukları gösterir | Nameplate işareti plate'e bağlanır, EllesmereUI'nin frame'lerine yazılmaz. Yetenekler ve Bilgi çubuğu sayfalarında "benzer addon yüklü" satırı; ayarları okunmaz. Oyunda 09 §0 9y, 9z, 9z2 ile denenir |
| **ForeverPlus, Bartender4, Dominos, ElvUI, EllesmereUI Action Bars** (P13) | ? (kurulu ama kullanılmıyor; P10-3b) | Çanta çubuğunu ve mikro menüyü gizler, soluklaştırır veya kendi çubuğuna alır. ForeverPlus aynı üç modu her karede alpha yazarak uygular | Arayüz sayfasında "benzer addon yüklü" satırı; ayarları okunmaz. CraftBuddy sadece alpha ve fareye dokunur, varsayılanda hiçbir şeye; iki addon aynı çubuğa ayar verirse çekişir, hata olmaz (ADR-025, 09 §0 9z3) |
| **EllesmereUI Forever Essentials (tehdit), Omen, ThreatClassic2** (P14) | ? (kurulu ama kullanılmıyor; P10-3b) | Kendi tehdit sayaçları | CraftBuddy'nin sayacı ayrı ve kapalı başlar; Tehdit sayfasında "benzer addon yüklü" satırı. Aynı API'yi okur, birbirini etkilemez (19, ADR-026) |
| **Pawn, çanta addonları (Baganator, Bagnon, ArkInventory)** (P15) | ? | Pawn kendi tooltip satırlarını ve oklarını çizer; çanta addonları okları Pawn'ın veya kendi kaynak API'lerinden alır | CraftBuddy'nin satırları Pawn'ınkilerin yanında durur (ikisi de `GameTooltip`'e ekler, birbirine dokunmaz); CraftBuddy Pawn'ın API'sini taklit etmez. Baganator'da CraftBuddy yükseltme kaynağı olarak kayıtlı (§3, ADR-063); Bagnon ve ArkInventory'de CraftBuddy oku yok. Ekipman sayfasından tooltip ve oklar kapatılabilir (ADR-028) |
| **ForeverGear** (P35) | ? | Kendi tooltip puanı, yükseltme okları (çanta, görev ödülü, grup ganimeti), Baganator/Bagnon/BetterBags kaynakları | CraftBuddy'nin Ekipman tooltip satırları ve okları ayrı (ikisi de görünebilir, Ekipman sayfasından kapatılır). Beceri rehberi ForeverGear'ın sözünü `ForeverGearAPI` ile okur (ADR-068); Uyumluluk'ta kapatılabilir |
| **Forever Leveling BiS** (ADR-099) | ✓ (Forever için, API sürüm 7) | Kendi tooltip kutusu (kazanç, BiS sırası), çanta okları (yeşil, mavi, altın), BiS listesi, istek listeleri | Okları ve kutusu kendisinin; CraftBuddy onlara dokunmaz. Rehber, Eksik tarifler, Yükseltmeler sekmesi, Disenchant listesi ve ödül parlaması onun sözünü kaynak olarak okuyabilir (ADR-099); Uyumluluk'ta kapatılabilir |
| **OneForAll** (ADR-097) | ✓ (Forever için, 6.8.1) | Kendi Gear Value tooltip satırı, yükseltme okları (çanta, Baganator, Bagnon, görev ödülü, zindan ganimeti), Gear Planner | Okları ve satırları kendisinin; CraftBuddy onlara dokunmaz. Rehber, Eksik tarifler, Yükseltmeler sekmesi, Disenchant listesi ve ödül parlaması OneForAll'ın sözünü kaynak olarak okuyabilir (ADR-097); Uyumluluk'ta kapatılabilir |
| **Tek tuş balık addonları** (ForeverOneKeyFishing, Fishing-OneKey, Angleur, Fishing Buddy) (P20) | ✓ (ForeverOneKeyFishing, Angleur_Camelot Forever'da) | Aynı tuşa override binding, soft target CVar'ları | Meslekler sayfasında "benzer addon yüklü" satırı; ayarları okunmaz. İkisi aynı tuşa override koyarsa en son koyan kazanır; CraftBuddy CVar'ı onlar değiştirdiyse geri yazmaz (CVarGuard) |
| **Forever Loot Sparkles**, **Lueur** (P31) | ✓ (ikisi de Forever için) | Yumuşak etkileşim hedefi CVar'ları (`SoftTargetInteract`, `SoftTargetNameplateInteract`), hedefin nameplate'i | Deri yüzülebilir cesetler kartında sarı bant. İkisi de nameplate ayarını kendi hedefleri için açıp kapatır: cesedin nameplate'i gidip gelebilir, hata olmaz; CraftBuddy başkasının kapattığı ayarı aynı ceset için tekrar açmaz (ADR-065) |
| **ForeverFlightPath**, **InFlight** (P32) | ✓ (ForeverFlightPath Forever için) | Uçuş haritasında süreler | CraftBuddy'nin penceresi haritanın yanında, kendi çerçevesi; Blizzard'ın haritasına ve tooltip'ine dokunulmaz, çakışma yok. Ayarda sarı bant (ikisine gerek olmayabilir) ve `Burada kapat` (ADR-066) |
| **GatherMate2, Gathering trackers** (P20) | ? | Toplama kayıtları | Temas yok: CraftBuddy sadece kendi oturumu için yağma olaylarını okur |
| **BugSack + BugGrabber** | ? | Hata yakalama | Geliştirmede zorunlu araç |

## 5. Tanı araçları

| Komut | Ne yapar |
|---|---|
| `/craftbuddy debug addons` | Yüklü ve tanınan addonları, her entegrasyonun durumunu (aktif / tespit edilmedi / kullanıcı kapattı) listeler |
| `/craftbuddy safe` | **Güvenli mod:** tüm entegrasyonları, hızlı menünün anahtarlarını, haritada Shift + sağ tık'ı ve waypoint pin'ini kapatır. `/reload` sonrasında da açık kalır, böylece girişte kurulan kancalar da devre dışı kalır (ADR-013); her girişte hatırlatma basılır. Sorunun CraftBuddy'den mi geldiğini anlamak için. `/craftbuddy safe off` ile geri |
| `/craftbuddy debug errors` | CraftBuddy'nin yakaladığı hataların listesi (kaynak, sayı, ilk ve son zaman) |

Ayarlar → **Uyumluluk** kartı: her entegrasyon için toggle ve durum metni (`TomTom: aktif` / `LibDBIcon: bulunamadı, CraftBuddy butonu kullanılıyor`). Metinler iki dilde (bkz. 11).

## 6. Test planı

Yayından önce ve her büyük sürümde (bkz. `09-TESTING.md` §Uyumluluk):

1. **Sadece CraftBuddy** ile temel senaryolar (referans).
2. **Popüler set:** Questie + TomTom + OpenMap + Auctionator + Details! + BugSack ile tüm senaryolar.
3. **UI overhaul:** ElvUI (veya Forever'daki muadili) ile hızlı menü, waypoint pin'i, minimap butonu, ana pencere.
4. **Minimap seti:** SexyMap/BasicMinimap + MinimapButtonButton + GatherMate2 + HandyNotes.
5. Her kombinasyonda: BugSack temiz, `taint.log` içinde `CraftBuddy` yok, diğer addonların kendi özellikleri (Questie pin'leri, TomTom oku, ElvUI minimap'i) değişmeden çalışıyor.
6. **Yükleme sırası:** CraftBuddy'yi devre dışı bırak, oyuna gir, AddOns menüsünden aç, `/reload`. LoadOnDemand entegrasyonlar sonradan yüklenince tanınıyor.

## 7. Kabul kriterleri

- [ ] §6'daki dört kombinasyonda sıfır Lua hatası ve sıfır taint kaydı.
- [ ] Hiçbir diğer addonun görünümü veya davranışı CraftBuddy açıkken değişmiyor (CraftBuddy'yi aç/kapat ve karşılaştır).
- [ ] TomTom varken waypoint TomTom'da; CraftBuddy kullanıcının TomTom waypoint'lerine dokunmuyor.
- [ ] LibDBIcon yüklü bir ortamda buton toplayıcı CraftBuddy butonunu topluyor; pin'leri toplamıyor.
- [ ] `/craftbuddy safe` sonrası CraftBuddy'nin Blizzard'a ve diğer addonlara hiçbir dokunuşu kalmıyor.
- [ ] Her entegrasyon ayarlardan tek tek kapatılabiliyor.

# 22 · Adım adım yol tarifi (`Services/Routes.lua`)

> **Durum:** Uygulandı (P17-2 … P17-6), oyunda doğrulama bekliyor (P17-7, bkz. `08-ROADMAP.md`). Karar: ADR-033. Doğrulanacak: `01-TARGET-CLIENT.md` V73–V77. Görsel hedef: `ui-mockup.html` §3k.

## Amaç

Kullanıcının isteği (2026-10-24):

> Yürüyerek gidemeyeceğimiz yerler için step-by-step nasıl gidileceği anlatılsın: şuradan bota bin, sonra zepline bin, gryphona bin, biraz yürü; en kısa sürede gidilecek yolu hesaplasın. Haritada bir yere Shift + sağ tık (ya da önerdiğin başka bir kısayol) yapınca oraya nasıl gideceğimi anlatsın.

Bugün CraftBuddy'nin waypoint'i kuş uçuşudur (ADR-009): hedef başka bir kıtadaysa Nav Pill sadece `Diğer kıta` der. Bu özellik her CraftBuddy waypoint'ini (haritada Shift + sağ tıkla seçilen yer, Meslekler'de seçilen balık suyu) **adım adım bir rotaya** çevirir: yürüme, uçuş, gemi, zeplin; toplam süresi en kısa olanı seçer.

## Kullanıcı hikayeleri

- **S80.** Başka kıtadaki bir hedef için Nav Pill bana sıradaki adımı söylesin: `Gemiye bin · Menethil Harbor`, ok iskeleyi göstersin.
- **S81.** Rotanın bütün adımlarını tek bakışta göreyim (yürü → uç → gemi → yürü), her birinin yaklaşık süresiyle.
- **S82.** Bir adımı bitirince (iskeleye vardım, uçuş bitti, gemiden indim) Nav Pill kendiliğinden sıradakine geçsin.
- **S83.** Uçuş ustası varsa ve yürümekten hızlıysa rota uçuşu kullansın; sadece bildiğim uçuş noktalarını hesaba katsın.
- **S84.** Haritada bir yere **Shift + sağ tık** yapınca CraftBuddy oraya rota kursun.
- **S85.** Kendi fraksiyonumun kullanamadığı zeplini, uçuş noktasını önermesin.

## Kapsam

| Dahil (P17) | Hariç (sonra) |
|---|---|
| Yürüme (kuş uçuşu × yol payı), uçuş (bilinen noktalar, çok duraklı), gemi ve zeplin seferleri, Deeprun Tram (Stormwind ↔ Ironforge, Alliance; kullanıcı raporu 2026-11-14: Stormwind'den Loch Modan'a dağların üstünden yürütüyordu), Teldrassil portalı (Rut'theran Village ↔ Darnassus) | Hearthstone (bağlı handın koordinatı istemciden okunamıyor), büyücü portalları |
| Deeprun Tram: `travel_manual.lua` `fixed` (taksi tablolarında yok); kapıları instance'ın oyuncuyu dışarı bıraktığı yerler (CMaNGOS `areatrigger_teleport` 2171, 2166), bir yön ~80 sn (aşağı yürüme, tram, yukarı yürüme), iki tram döndüğü için bekleme kısa (`cycle` 160). Rota kartında başlangıcın adı yoksa "Buradan". Teldrassil portalı aynı yolla (`areatrigger_teleport` 542, 527), bekleme yok. İstemcinin taksi tablolarında başka sefer yok (2026-11-14 tarandı: durağı olmayan yollar görev uçuşları ve sinematikler). Tram ve portalda "her ~X dk" yazılmaz (`Routes.Pure.NO_TIMETABLE`). Uçuş inişinde `PLAYER_CONTROL_GAINED` geldiğinde istemci bir an hâlâ "taksideyim" diyebilir: 0,5 sn arayla 6 kez yeniden bakılır, uçuş adımındayken konum değişince de bakılır (kullanıcı raporu 2026-11-15: Sentinel Hill'e indi, adım "Uç" kaldı) | |
| Forever'ın yeni hatları (Stormwind ↔ Auberdine, Menethil ↔ Southshore ↔ Auberdine, Tanaris ↔ Riverglades, Zephras Isle hatları) | Bölge içindeki arazi engelleri (bölge içinde yürüme düz çizgi × 1,3) |
| Bölgeler arası yürüme geçitlerden (Thandol Span, Dun Algaz, Great Lift …), adaya (Teldrassil) yürüme yok (§Yürüme, ADR-083) | Riverglades ve Mount Hyjal'ın geçitleri (bilinmiyor: en yakın bilinen bölgenin parçası sayılır) |
| Bildiğin uçuş noktaları (uçuş haritası açılınca öğrenilir) | Uçuş sürelerini oyunda ölçüp öğrenme (V76 sonrası) |
| Haritada Shift + sağ tık | Zindan içi rota; Blizzard'ın kendi harita işaretine rota (bacak waypoint'leri Blizzard sağlayıcısında kullanıcının işaretinin yerine geçerdi) |

## Veri (P17-2, `tools/build-data/build-travel.lua`)

Kaynak: Forever istemcisinin tabloları (wowf 1.60.1.70532, wago.tools dökümü, `tools/build-data/forever/`; ADR-032 ile aynı yol):

- `TaxiNodes`: uçuş noktası adı, kıta, dünya koordinatı; `MountCreatureID_0` (Horde) / `_1` (Alliance) hangi fraksiyonun kullanabildiğini söyler. 100 nokta.
- `TaxiPath` + `TaxiPathNode`: doğrudan uçuşlar (293 uçuş, iki uçuş noktası arasında) ve **gemi/zeplin seferleri**: sefer yolları da bu tablolardadır; `Delay > 0` olan noktalar iskelelerdir (duraklar), yolun uzunluğu süreyi verir. Sefer yolu bir döngüdür; `Flags` 0x1 olan nokta bir sonrakine **ışınlanır** (Grom'gol → Undercity zeplini yolun ortasında), yolun sonundan başına dönüş de ışınlanmadır; bunlar mesafeye katılmaz. Bir iskelede art arda bekleyişler ve döngünün son ve ilk bekleyişi aynı iskeledeyse tek duraktır (Feathermoon feribotu).
- `UiMapAssignment`: dünya koordinatını harita koordinatına çevirir (`x = (maxY − Y) / (maxY − minY)`, `y = (maxX − X) / (maxX − minX)`; bilinen uçuş ustalarıyla birebir: Westfall 56.6, 52.7, Menethil 9.5, 59.7).
- Elle (`tools/build-data/travel_manual.lua`): sefer yolunun türü (gemi / zeplin / hava gemisi), fraksiyonu, duraklarının haritası (bölge sınırındaki iskeleler için: Ratchet, Theramore, Auberdine, Thunder Bluff kulesi), yakınında uçuş noktası olmayan iskelenin adı (Steamwheedle Port, The Forgotten Coast), atlanacak uçuş noktaları (Naxxramas, Alterac Valley). Görev uçuşları, sefer yollarının uçları ve eski noktalar addan elenir; hiç uçuşu olmayan nokta (Booty Bay'in eski kaydı, Powderfuse Port) rapora yazılıp bırakılır.
- İskele adı: 600 yd içindeki en yakın uçuş noktasının yeri (`Menethil Harbor, Wetlands` → `Menethil Harbor`), yoksa elle verilen ad, yoksa bölgenin adı. Adlar istemciden gelir, çevrilmez.
- Rapor: `tools/out/travel-report.md` (her sefer: duraklar, harita konumu, bacak süreleri). Kontroller geçmezse `Generated.lua` yazılmaz.

```lua
ns.Data.LoadTravel = function() return {
  meta = { client = "1.60.1.70532", built = "2026-10-24", flights = 72, links = 293, transports = 13 },
  flights = { [7] = { "Menethil Harbor, Wetlands", 0, -3792.3, -783.3, 1437, 9.5, 59.7, f = "A" }, … },  -- ad, kıta, dünya X, Y, uiMapID, x, y, fraksiyon
  links = { [6] = { [7] = 115, [8] = 91, … }, … },                      -- doğrudan uçuşlar: saniye
  transports = { { id = 292, kind = "boat", f = "A", cycle = 379,
    stops = { { 0, -3905.2, -585.8, 1437, 4.7, 63.8, "Menethil Harbor" }, { 1, -4016.4, -4740.6, 1445, 71.7, 56.7, "Theramore" } },
    legs = { 128, 131 } }, … },                                         -- durak: kıta, dünya X, Y, uiMapID, x, y, ad; legs[i]: durak i → i+1 saniye
} end
```

Sayılar: uçuş hızı 32 yd/sn (Stormwind → Sentinel Hill 2.329 yd ≈ 73 sn, klasikteki süre), sefer hızı 25 yd/sn + kıta değişiminde 30 sn yükleme. Hepsi `Routing.Pure` sabitleri; oyun testinde (V76) ayarlanır.

## Rota arama (`Services/Routing.lua`, saf; P17-3)

Grafik: başlangıç (oyuncu), hedef, bilinen uçuş noktaları, sefer durakları. Kenarlar:

| Kenar | Süre |
|---|---|
| Yürüme (aynı kıtadaki her iki nokta) | mesafe × 1,3 / hız; hız 7 yd/sn, 40. seviyeden sonra 11,2 (binek). Mesafe bölge içinde düz çizgi, bölgeler arasında geçitlerden (§Yürüme); adaya yürüme yok |
| Uçuş (bilinen iki nokta arası doğrudan uçuş) | `links` + biniş için 10 sn (ilk uçuşta) |
| Sefer (durak i → durak i+1) | ortalama bekleme (tur süresinin yarısı) + yol süresi |

Dijkstra, en çok ~150 düğüm (O(N²), < 1 ms). Sonuç: bacaklar `{ kind = "walk" | "fly" | "boat" | "zeppelin" | "airship", from, to, seconds }`; art arda gelen uçuşlar tek uçuş bacağı olur (oyun çok duraklı uçuşu tek seferde yapar). Rota, düz yürümekten en az %15 kısa değilse tek yürüme bacağıdır (Nav Pill bugünkü gibi).

Fraksiyon: uçuş noktası `f` oyuncunun fraksiyonunu içermeli; seferde `f` varsa aynı olmalı. Nötr Skyborne (fraksiyon seçmemiş): sadece nötr noktalar ve seferler.

Bilinen uçuş noktaları: `TAXIMAP_OPENED`'da `C_TaxiMap.GetAllTaxiNodes(uiMapID)` (V74) ile gelen, ulaşılabilir durumdaki noktalar karakter başına saklanır (`CraftBuddyCharDB.routes.known`). Ayar `Uçuş noktaları: Bildiklerim / Fraksiyonumun hepsi` (varsayılan bildiklerim). Hiç uçuş haritası açılmadıysa rota uçuşsuz kurulur; rota kartı ve pill'in tooltip'i `Henüz uçuş yok: uçuş noktalarını öğrenmek için bir uçuş ustasıyla konuş.` der (`route.noFlights`).

## Yürüme: bölgeler arası geçitler (ADR-083, kullanıcı raporu 2026-11-15)

> "Stormwind'den Shadowfang Keep girişine Shift + sağ tık ile tarif aldım. Stormwind'den Darkshore'a gemi, oradan bir daha gemiyle daha hızlı gidebilirim ama verdiği tarif baya yürütüyor."

Rota Menethil Harbor'dan Silverpine'a dümdüz yürütüyordu ("13 dk"): düz çizgi denizin ve Arathi'nin dağlarının üstünden geçer. Yayan yol Thandol Span → Arathi → Thoradin's Wall → Hillsbrad'dır; Auberdine → Southshore gemisi çok daha hızlıdır. Aynı hata her yerde vardı: dağ aşırı yürüme, Darkshore'dan Teldrassil'e denizden yürüme, Riverglades üzerinden kısa yol.

- **Veri** (`travel_manual.lua` `walk`, `build-travel.lua`): bölgeler arasındaki yollar, geçitler, köprüler ve tüneller (Doğu Krallıkları 23, Kalimdor 18; Hillsbrad ile Alterac arasında iki yol: Tarren Mill'in kuzeyi ve Hillsbrad Fields'tan Dalaran'a, kullanıcı raporu 2026-11-27; klasik haritaların koordinatlarıyla; birkaç yüz yard sapma süreyi bozmaz). Şehirler bölgelerinin parçasıdır (Stormwind City → Elwynn, Ironforge → Dun Morogh, …). Teldrassil ada: oraya ve oradan yürünmez (gemi, portal). Her uçuş noktasının bölgesi adından (`Menethil Harbor, Wetlands` → Wetlands), her iskeleninki haritasından (`z`). Üretilen veri: `walk = { zones (bölge kutuları), merge, islands, gates }`. Kontrol: her geçit iki bölgesinin kutusunun içinde (rapor `travel-report.md`).
- **Mesafe** (`Routing.Pure.Walker`): aynı bölgede düz çizgi; iki bölge arasında geçitlerin en kısa yolu (Floyd–Warshall, bir kez; ~40 geçit). Ada başka bölgeyle bağlanmaz (`INF`). Geçidi olmayan bir bölge (Riverglades, Mount Hyjal, Shen'dralas) en yakın bilinen bölgenin parçası sayılır: geçitlerin etrafından kısa yol olmasın. Başka kıtalarda (Zephras Isle) düz çizgi.
- **Bölge:** oyuncu için `Position`'ın haritası (şehir → bölgesi), hedef için waypoint'in haritası; harita bir bölge değilse (kıta haritası, alt harita) noktayı ortasına en yakın tutan bölge kutusu (kutular kenarlarda örtüşür: Darkshire, Deadwind Pass kutusunun kenarında, Duskwood'unkinin içinde).
- **Uzun dolanma adım adım** (`Pure.DETOUR` 1,25): geçitlerden yol düz çizgiden %25'ten uzunsa yürüme bacağı geçit geçit bölünür; ok önce geçidi gösterir (`Yürü · Thandol Span`, pill'de `Yol: Thandol Span üzerinden · 420 yd`). Adı olmayan geçit girilen bölgenin adını alır (`Yürü · Westfall`). Geçide 60 yd waypoint varışı, 80 yd'de bacak biter; bölge değişince de rota yeniden hesaplanır. Kısa dolanmada tek düz bacak kalır (süre yine geçitlerden). Düz yürümek en iyisiyse ve yol geçit geçit bölündüyse Routes yine rota kurar (düz waypoint değil).
- **Adımlar:** geçitlerden geçen yürüyüşler tek adımdır (rota kartında tek "Yürü" satırı, `Menethil Harbor > Shadowfang Keep`); yoldaki uçuş noktalarını öğrenme de geçitli süreleri kullanır, hedefin yanındaki uçuş noktası eklenmez.
- **Denetim** (`tests/routeaudit_spec.lua`): her yürüme bacağının bir yayan yolu var, art arda iki yürüme sadece bir geçitte, hiçbir rota geçitli yürümeden yavaş değil; ada için rota yoksa doğru.
- **Oyunda doğrulama:** V151, 09 §0 9z40.

## Oyunda (`Services/Routes.lua`, P17-4)

- **Devralma:** `Waypoints:Set(spawn, title)` çağrısını, ayar açıksa (`settings.routes.auto`, varsayılan açık) Routes yakalar (`Waypoints:SetRouter`, `SafeCallAs`: bir hatada Waypoints düz waypoint'e döner): rota düz yürümekten açıkça hızlıysa sıradaki bacağın hedefine waypoint kurar ve son hedefi kendisi tutar; değilse `nil` döner ve Waypoints bugünkü gibi düz waypoint koyar. Routes'un kendi kurduğu bacak waypoint'leri tekrar yakalanmaz (`Waypoints:Set(spawn, title, { leg = true, arrival = yd })`).
- **Bacak hedefi:** yürüme → bir sonraki noktanın kendisi (uçuş ustası, iskele, son hedef); uçuş ve sefer → varış noktası (ok inilecek yeri gösterir). Waypoint başlığı `{adım} · {yer}`: `Uçuş ustasına git · Ironforge`, `Uç · Menethil Harbor`, `Gemiye git · Menethil Harbor`, `Gemiye bin · Theramore`; son bacakta hedefin kendi adı. Varış yarıçapı: iskeleye yürürken 40 yd (gemi iskelenin açığında durur), uçuş ustasına 20 yd, son hedefe 10 yd.
- **Bacağın bitişi** (`Routes.Pure.Reached`): bacağın varış noktasına yürürken 40, uçuşta 300, seferde 200 yd; son bacak sadece waypoint'in kendi varışıyla biter.
- **İlerleme (sadece olaylarla):** `CRAFTBUDDY_WAYPOINT_CHANGED("arrived")` (bacağın waypoint'i), `ZONE_CHANGED_NEW_AREA`, `PLAYER_CONTROL_GAINED` (uçuş bitti, V75), kıta değişimi ve sefer bacağında iskeleye yanaşma (Waypoints'in zaten açık olan konum güncellemesinden, `CRAFTBUDDY_POSITION_CHANGED`). Bacak bittiyse geride kalanlara eklenir; rota oyuncunun şimdiki yerinden **yeniden hesaplanır** ve ilk bacak gösterilir; böylece kaçırılan uçuş, değişen yol kendiliğinden düzelir. Uçarken (`UnitOnTaxi`) hesap yok, inişi `PLAYER_CONTROL_GAINED` söyler. Sefer bacağında (iskelede beklerken ve gemideyken) bölge değişimi hesap yaptırmaz; bacak öbür iskelede biter ya da `Yeniden hesapla` (rota kartı) çağrılır. Bölge ve iniş olayları sadece rota varken kayıtlıdır.
- **Bilinen uçuş noktaları:** `TAXIMAP_OPENED`'da `GetTaxiMapID()` + `C_TaxiMap.GetAllTaxiNodes` (yoksa oyuncunun kıta haritası); `state` ulaşılamaz olmayanlar `CraftBuddyCharDB.routes.known`'a eklenir, hiç silinmez. Yeni nokta öğrenildiyse açık rota yeniden hesaplanır.
- **Bitiş:** son hedefe varınca normal varış (`Vardın`); ✕ ya da yeni bir CraftBuddy waypoint'i rotayı bitirir; `settings.routes.auto` kapanınca açık rota hedefe düz waypoint'e döner.
- **Mesaj:** `CRAFTBUDDY_ROUTE_CHANGED(route | nil, reason)`: `start`, `step` (bir bacak bitti), `replan`, ve bitişte `arrived`, `cleared`, `replaced`, `off`, `failed`. `route = { goal, legs (kalan, legs[1] gösterilen), done (geride kalan), seconds, noFlights }`.
- **Sohbet özeti** (`settings.routes.chat`, varsayılan kapalı): rota kurulunca adımlar tek satırda (`Rota, yaklaşık 45 dk: Yürü → Uçuş → Gemi → Yürü`).

### Nav Pill (P17-5)

```
┌───────────────────────────────────────┐
│ ⛵↗ 2/3 · Gemi: Theramore           ✕ │
│     İskele: Menethil Harbor · 42 yd   │
└───────────────────────────────────────┘
┌ ROTA · ~9 DK ─────────────────────────────┐   pill'e tıklayınca açılır, tekrar tıklayınca kapanır
│ ✓ Uç           Ironforge → Menethil   3 dk │
│ ● Gemiye bin   Menethil → Theramore  ~6 dk │
│ ○ Yürü         Theramore → hedef      1 dk │
│                          [Yeniden hesapla] │
└───────────────────────────────────────────┘
```

- **Adım** (`Routes.Pure.Steps`): bir uçuş ustasına ya da iskeleye yürüyüş ve oradan uçuş ya da sefer **tek adımdır**; son yürüyüş kendi adımıdır. Böylece adım sayısı "kaç kez bir şeye bineceğim + son yürüyüş"tür.
- Pill'in solunda adımın glifi (`walk`, `flight`, `boat`, `zeppelin`; hava gemisi zeplin glifini kullanır; 18 px, `text.primary`) ve köşesinde küçük dönen ok (12 px, `accent`, sadece yürürken). Birinci satır `{i}/{n} · Uçuş: Menethil Harbor` / `Gemi: Theramore` / son adımda hedefin adı. İkinci satır şimdi ne yapılacağı: binişe yürürken `Uçuş ustası: Ironforge · 120 yd` / `İskele: …` / `Zeplin kulesi: …`; uçuş ustasının yanında `Uçuş ustasıyla konuş`, uçarken `Uçuşta · ~2 dk`; iskelede (100 yd içinde) `Gemi yanaşınca bin`, açılınca `Yolda · ~2 dk`; son adımda bugünkü mesafe · bölge satırı.
- Bacağın varışında `Vardın` gösterilmez, pill sıradaki bacağa geçer; sadece son hedefte `Vardın`.
- Rota kartı (`UI/Nav/RouteCard.lua`): pill'in çocuğu (onunla taşınır, ölçeklenir, gizlenir), altında 8 px, 300 px, `Panel(window)`; başlık `ROTA · ~9 DK`, adımlar bir zincir olarak (geçen adım yeşil zeminde ✓; şimdiki adım accent zeminde glifle, satırı `accent.soft`; sıradaki gri zeminde glifle; aralarında 1 px ray), sağda tahmini süre (seferde `~`); uçuş noktası bilinmiyorsa altında `Henüz uçuş yok: …` notu; altta ghost `Yeniden hesapla` (`Routes:Recalculate`). Kart açıkken sadece `CRAFTBUDDY_ROUTE_CHANGED` ve dil değişimini dinler; rota bitince kapanır. Sürüklemenin sonundaki bırakış kartı açmaz.
- Hover: hedefin adı, `Rota · ~9 dk`, uçuşsuz rotada not, `Tık: bütün adımlar` ve bugünkü fare ipuçları.

### Haritada kısayol (P17-6)

- **Shift + sağ tık** dünya haritasında: tıklanan yere bir CraftBuddy waypoint'i (`UI/Nav/MapClick.lua`); Routes onu rotaya çevirir. Başlık: `Harita · Westfall 42.5, 71.7`.
- **Nasıl (taint yok):** haritanın tablolarına ve metotlarına dokunulmaz. `WorldMapFrame:AddCanvasClickHandler` kullanılmaz: Blizzard'ın tıklama işleyici tablosuna eklemek taint üretir (Forever'daki TomTom aynı gerekçeyle bu yolu bırakıp bir katmana geçti). Bunun yerine `WorldMapFrame.ScrollContainer` üstünde CraftBuddy'nin kendi görünmez çerçevesi: sadece harita açıkken ve **sadece Shift** basılıyken görünür (`MODIFIER_STATE_CHANGED`, yalnızca harita açıkken kayıtlı; `WorldMapFrame`'e sadece `HookScript("OnShow"/"OnHide")`); sağ tık dışındaki bütün düğmeler geçer (`SetPassThroughButtons`, bir kez, savaş dışında); fare hareketi geçer, altındaki pin'lerin tooltip'i çalışır (`SetMouseMotionEnabled(false)`); sağ tıkı yakaladığı için harita üst haritaya geçmez. Yakalayıcı haritanın bir üst katmanındadır (strata; harita `HIGH` ise `DIALOG`, en çok `FULLSCREEN_DIALOG`): daha yüksek seviyeli bir pin (Blizzard'ın ya da Questie, HandyNotes gibi bir addonun) sağ tıkı önce alıp haritaya verince harita uzaklaşıyordu (kullanıcı bildirimi 2026-11-13). Konum `WorldMapFrame:GetNormalizedCursorPosition()` ve `GetMapID()` (V77). OnUpdate yok.
- Neden Shift + sağ tık: tek başına sağ tık haritayı bir üst haritaya götürür, Ctrl + tık Blizzard'ın kendi işaretidir, Shift + sol tık sohbete link ve takip için kullanılır; Shift + sağ tık boştur.
- Ayar `settings.routes.mapClick` (varsayılan açık) ve güvenli mod kapatır; Blizzard_WorldMap girişten sonra yüklenirse `ADDON_LOADED` ile bağlanır.
- **Dikişsiz haritada** (OpenMap, ADR-064): OpenMap dikişsiz görünümdeyken (`OpenMapAPI.IsStitched()`) imlecin altındaki yer alttaki harita değildir; nokta OpenMap'in herkese açık API'siyle okunur (major 1, sürüm ≥ 3: `CursorPosition` → `MapAt` → `MapFromWorld`), 2.x'teki gibi. Açık denizde waypoint kurulmaz. Uyumluluk'taki `OpenMap` anahtarı kapalıysa ya da API başka bir sürümse dikişsiz haritadaki tık bir şey kurmaz; düz görünümde her zaman çalışır. CraftBuddy'nin kendi dikişsiz haritası 3.0'da kaldırıldı.
- Haritanın altında bir kez ipucu yok: ipucu Ayarlar'da ve ilk rota kurulduğunda sohbette bir kez (`hints.routes`).

## Bilinmeyen uçuş ustasından kalkış (`Services/Routing.lua`, `Services/Routes.lua`, kullanıcı raporu 2026-11-21)

- **Sorun:** rota sadece bilinen uçuş noktalarından kalkıyordu. Nighthaven'da, 184 yd ötedeki bilinmeyen uçuş ustası yerine bilinen Talonbranch Glade'e yürütüp yoldaki üç uçuş ustasını "öğrenme" adımı olarak ekliyordu: doğrudan ~10 dk'lık yol 39 dk oldu. Kısa bir yürüyüşte de (Moonglade'de kuşçuya Shift + sağ tık) önce yandaki uçuş ustasına uğratıyordu.
- **Şimdi:** fraksiyonun bilinmeyen uçuş noktaları da yerdir (`unknown = true`, `Pure.Places`): oraya yürümek onu öğretir, uçuş oradan **kalkabilir**; hiçbir uçuş oraya inmez ya da üstünden geçmez (oyun sadece bilinen noktalar arasında uçurur; o noktaya gelen bağlantı eklenmez). Rota bunu sadece daha hızlıysa seçer. O yürüyüşün adımı `Uçuş yolunu öğren · Nighthaven` (`Pure.MarkLearn`, ardından `Uç`); konuşunca harita açılır, nokta öğrenilir, rota yeniden kurulur ve aynı yerdeki adımın başlığı yenilenir.
- **Kaldırıldı:** sadece ileride işe yarasın diye yoldan sapıp uçuş noktası öğrenme durakları (2026-11-13, `LEARN_DETOUR`, `Pure.LearnStops`) ve ayarı `settings.routes.learnFlights`.
- Rota denetimi (`tests/routeaudit_spec.lua`): gerçek veride iki fraksiyon, bütün ve yarı bilinen uçuş noktalarıyla her yerden her yere binlerce rota: bulunur, bacaklar uç uca, yürüme ve uçuş tek kıtada, sadece fraksiyonun noktaları ve seferleri, süreler sıfırdan büyük ve toplamı tutar, art arda iki yürüme yok, düz yürümekten yavaş değil.

## Uçuş haritasında hedef (`UI/Nav/TaxiHighlight.lua`, kullanıcı isteği 2026-11-13)

- Rotanın sıradaki adımı uçuşsa (ya da uçuş ustasına yürüyüş ve ardından uçuş) uçuş haritası açılınca uçulacak nokta parlar: nefes alan accent ışık (`glow`, ADD) ve halka (`pin-ring`). "Uç · Menethil Harbor" → haritada Menethil Harbor.
- Blizzard'ın haritasına dokunulmaz: CraftBuddy'nin kendi çerçevesi (`FULLSCREEN` katmanında, haritanın ve pin'lerinin seviyesi ne olursa olsun üstte; kullanıcı raporu 2026-11-13: parlamıyordu), noktanın pin'ine (`FlightMapFrame`: önce `EnumeratePinsByTemplate`, bulamazsa `EnumerateAllPins` içinde `taxiNodeData.nodeID`'si eşleşen pin; sadece okunur) ya da `TaxiButton<slot>`'una (`TaxiFrame`) sadece bağlanır; fare içinden geçer. `TAXIMAP_OPENED`'dan 0 / 0,2 / 0,6 / 1,2 / 2,5 sn sonra yerleştirilir (istemci noktaları gösterirken dizer), `TAXIMAP_CLOSED`'da gider. Hedef: rotanın ilk uçuşu, önündeki bütün yürüyüşler (uçuş ustasına, yoldaki uçuş noktasını öğrenmeye) atlanarak. Sadece rotada uçuş varken uçuş haritası dinlenir.
- **Başka addonun uçuş haritası** (OpenMap Flightmap, kullanıcı raporu 2026-11-19: o addon varken hiçbir şey parlamıyordu): bir bölge ancak ekranda çiziliyse sayılır (görünür, alpha ≥ 0,05, ortası ekranda). `FlightMapFrame` pin'i ve `TaxiButton` çizili değilse `Compat.FindTaxiPin` ekrandaki frame'lerde (`EnumerateFrames`, en çok 60.000) düğümü taşıyanı arar: `node` / `nodeID` / `taxiNodeID` sayı alanı (OpenMap'in dünya haritası pin'leri `pin.node` = id) ya da `taxiNodeData` / `nodeData` / `node` / `data` / `info` tablosunda `nodeID` veya `omID`, ya da taksi slotu olduğunu söyleyen tabloda (`isTaxiSlot` ya da yanında `nodeID`) `slot` / `slotIndex`. OpenMap Flightmap (STBU_OpenMapFlightmap 1.0.03, `TaxiMap.lua`): `STBU_OpenMapFlightViewport` → tuval → havuzdan pin, `pin.node = { slot, omID, name, state, isTaxiSlot = true }` (`omID` ada ve konuma göre eşleşir, boş olabilir; kullanıcının `/fstack`'i 2026-11-20). Kırpan bir görünümün (viewport) dışındaki pin sayılmaz. Harita açıkken ışık 0,5 sn'de bir pin'in hâlâ o noktayı taşıdığına ve çizili olduğuna bakar (havuz pin'leri yeniden dağıtır); değilse yeniden yerleşir; pin yokken 2 sn'de bir arar. Sadece okunur.
- **Hiçbir pin göstermiyorsa:** harita açıldıktan 0,6 sn sonra uçuş haritasının sağ alt köşesinde küçük bir kart (harita: oyunun `FlightMapFrame` / `TaxiFrame`'i, yoksa başka bir noktanın pinini taşıyan pencere, ör. OpenMap; harita bulunamazsa ekranın altında ortada; 1.3.1, kullanıcı raporu: ekranın üstündeyken rota kapsülü ve kartıyla üst üste biniyordu): `Uçuş: Menethil Harbor` ve `Uç` düğmesi (`TakeTaxiNode(slot)`, haritanın kendi tıkının yaptığı çağrı). Ulaşılamayan ya da bulunulan noktada kart yok; pin sonradan bulunursa kart gider, ışık gelir; `TAXIMAP_CLOSED`'da gider.

## Gemi ne zaman gelir (`Services/Routes.lua`, kullanıcı isteği 2026-11-13)

- Veride her seferin bacak süreleri (`legs`) ve turu (`cycle`) var, şu an nerede olduğu yok. Rotada bir sefer bacağı bir iskelede bitince (gemiden inince) sefer o anda o duraktadır: `CraftBuddyDB.routes.docked[id] = { stop, at }` (`GetServerTime`, hesap başına). Sonraki uğrayış `Pure.NextArrival`: `(at + ofs(durak) − ofs(görülen durak) − şimdi) mod tur`; `ofs(k)` = 1. duraktan k'ya bacakların toplamı. 24 saatten eski görülme kullanılmaz (sunucu yeniden başlayınca tarife kayabilir); bir sonraki yolculuk yeniden öğretir.
- Nav Pill: iskelede beklerken `Gemi yanaşınca bin · Gemi ~30 sn sonra`, iskeleye yürürken `İskele: X · 120 yd · Gemi ~2 dk sonra`; görülmemişse `· sefer aralığı ~3 dk`. Geri sayım varken pill saniyede bir yenilenir (yerinde dururken konum değişmez).
- Pill yazısı kadar genişler (260–400 px, `navPillMaxWidth`); daha uzunu kesilir ama pill'in ipucu adımı ve ne yapılacağını tam, satır kırarak yazar (kullanıcı raporu 2026-11-13: uzun yazı okunmuyordu).

## Noktalı yol (`UI/Pins/RouteTrail.lua`, kullanıcı isteği 2026-11-13)

> "Tarif alınca hem minimapte hem büyük mapte her bir adım için hedefe giden nokta nokta işaret olsun, GPS gibi."

- Oyuncudan kalan her bacağın sonuna, oradan hedefe noktalar; rota yoksa düz CraftBuddy waypoint'ine tek yürüme çizgisi. Renk bacağın türünden (`route.walk` accent, `route.fly` mavi, `route.boat` turkuaz, `route.zeppelin` zeplin ve hava gemisi); şimdiki bacak tam, sonrakiler %45. Bir bacağın bittiği yerde (uçuş ustası, iskele) bir sonraki bacağın renginde büyük nokta, hedefte accent büyük nokta.
- Noktalar dünyaya sabittir: her bacağın sonundan geriye sayılır, yürürken kaymazlar. Ekranda 9 px aralık, 4 px nokta (büyük 8 px), toplam en çok 600. Bacak önce görünen kutuya kırpılır (Liang-Barsky), 3.000 yd'lik bacak sadece görünen noktaları kadar iş yapar. İki kıta arasındaki bacağın (gemi, zeplin) çizgisi yok, iskeleleri var.
- **Minimap:** Minimap'te kendi adsız katmanı (MinimapTrail gibi), saniyede en çok 15 güncelleme, dönen minimap ve yuvarlak/kare şekil okunur. **Dünya haritası:** kaydırma çerçevesinin (`WorldMapFrame.ScrollContainer`, haritanın sınırında kırpar) içinde, tuvalin (`…ScrollContainer.Child`) 500 seviye üstünde kendi katmanı: başka bir harita addonunun tuvale çizdiği sanat noktaları örtmez (kullanıcı raporu 2026-11-13, OpenMap). Nokta tuvalin sol üstüne bağlanır, konumu tuval pikseli × tuval ölçeği; boyut ve aralık ekranda sabit (9 px). MapClick gibi haritanın hiçbir şeyine dokunmaz, data provider yok; sadece harita açıkken saniyede 10 güncelleme. Haritanın dünya kutusu üç köşesinden (`Geo:ToWorld`, önbellekli), rotanın kıtasındaki her haritada çalışır.
- **OpenMap'in dikişsiz haritası** (kullanıcı bildirimi 2026-11-13: noktalar görünmüyordu): OpenMap alttaki haritanın etrafında komşularını kendi yerleştirdiği yerde gösterir. Dikişsizken ve `openmap` entegrasyonu açıkken her nokta OpenMap'in API'siyle konur (`MapClick.OpenMapHost`: `OM.WorldFromMap(harita, x, y)` → `OM.MapFromWorld(alttaki harita, u, v)`, Nestie 2.x'in pin'leri gibi; her çağrı korumalı) ve kutu alttaki haritanın 4 katı ötesine uzanır.
- Sadece rota ya da waypoint varken çalışır (konum güncellemesi o sürede alınır); ayar `settings.routes.trail` (Navigasyon sayfası, varsayılan açık) ve güvenli mod kapatır.
- Geçit geçit bölünmüş yürüyüşte (§Yürüme) noktalar geçitlerden kırılarak gider.
- Test: `tests/routetrail_spec.lua`.

## Uçuş süreleri (`UI/Nav/FlightTimes.lua`, P32, ADR-066)

Kullanıcı isteği (2026-11-06): uçuş ustasında her yere tahmini kaç dakikada gidildiği görünsün. 2026-11-13: ayrı pencere yerine her uçuş noktasının ipucunda.

```
Darkshire, Duskwood
(oyunun kendi satırları)
CraftBuddy · Uçuş: ~2 dk 40 sn · 1 aktarma     daha önce uçulmuşsa ölçülen süre, düz; "~" tahmin
Stormwind > Lakeshire > Darkshire               oyunun rotası, aktarma varsa
```

- Uçuş haritası açılınca (`TAXIMAP_OPENED`) ulaşılabilir her nokta (`C_TaxiMap.GetAllTaxiNodes`, V133) ve oyunun oraya uçacağı rota (`GetNumRoutes`, `TaxiGetNodeSlot`) okunur. Harita açıkken `GameTooltip`'in `OnShow`'una (bir kez `HookScript`, harita kapalıyken bir şey yapmaz) bakılır: ipucunun sahibi bir uçuş noktasıysa (pin'in `taxiNodeData.nodeID`'si ya da `TaxiButton<slot>`) satırlar eklenir. Blizzard'ın haritasının hiçbir şeyi değiştirilmez.
- **Süre** (`FlightTimes.Pure.Trip`): o uçuşun bütünü daha önce ölçüldüyse o (`CraftBuddyDB.routes.measured`, P25-4: her uçuş kalkıştan inişe ölçülür); yoksa aktarmaların toplamı (her bacak: ölçülen süresi ya da istemcinin uçuş yolunun uzunluğu, 32 yd/sn); veride olmayan bir bacak kuş uçuşu × 1,15'ten. Farklı kıta veya bilinmeyen nokta `?`.
- Ayar: Navigasyon sayfası → `Uçuş ustasında süreler` (`settings.routes.flightTimes`, varsayılan **kapalı**, ADR-044). Kapalıyken ve güvenli modda harita dinlenmez. **ForeverFlightPath** veya **InFlight** yüklüyse ayarın altında sarı bant (onlar da süre gösteriyor).

## Ayarlar (Navigasyon sayfası; 0.2.2 öncesi Ayarlar → Harita ve yol)

| Anahtar | Varsayılan | |
|---|---|---|
| `settings.routes.auto` | açık | Adım adım yol tarifi |
| `settings.routes.flights` | `known` | Uçuş noktaları: Bildiklerim / Fraksiyonumun hepsi |
| `settings.routes.mapClick` | açık | Haritada Shift + sağ tık |
| `settings.routes.chat` | kapalı | Rota kurulunca sohbete özet |
| `settings.routes.trail` | açık | Haritalarda noktalı yol (§Noktalı yol) |
| `settings.routes.flightTimes` | kapalı | Uçuş noktalarının ipucunda uçuş süreleri (§Uçuş süreleri) |
| `CraftBuddyCharDB.routes.known` | `{}` | Karakterin bildiği uçuş noktaları (`TaxiNodes.ID → true`) |

## Performans

- Hesap sadece olaylarla; uçuş haritası açılınca bir okuma. Ticker yok; Nav Pill'in mevcut konum güncellemesi (4 Hz, pill görünürken) dışında bir şey yok.
- Veri tembel (`ns.Data.LoadTravel()`), ilk rotada kurulur; 14 KB (bütçe 40 KB, `build-travel.lua` kontrol eder).

## Kabul kriterleri

- [ ] Ironforge'dan Theramore'a: yürü → (Menethil bilinen nokta ise) uç → gemi → yürü; Nav Pill sıradaki adımı ve iskeleyi gösterir.
- [ ] Uçuş bitince ve gemiden inince Nav Pill kendiliğinden sıradaki adıma geçer.
- [ ] Horde karakteri Alliance uçuş noktasını, Alliance karakteri zeplini almaz.
- [ ] Dünya haritasında Shift + sağ tık bir rota kurar, harita üst haritaya geçmez.
- [ ] Aynı kıtada, yakındaki hedef için rota tek yürüme adımıdır (Nav Pill bugünkü gibi).
- [ ] Uçuş süreleri (açınca): Stormwind'de uçuş ustası → Sentinel Hill'in üstüne gel: ipucunda `CraftBuddy · Uçuş: ~1 dk 15 sn`; aktarmalı bir yerde `· 1 aktarma` ve duraklar; bir yere uç, dönüşte aynı uçuş ölçülen süreyle (`~` yok); kapalıyken ipucu oyunun kendi ipucu.
- [x] TR/EN; offline: `tests/routing_spec.lua`, `tests/traveldata_spec.lua`, `tests/routes_spec.lua`, `tests/mapclick_spec.lua`, `tests/flighttimes_spec.lua` (oyundaki kriterler P17-7'de).

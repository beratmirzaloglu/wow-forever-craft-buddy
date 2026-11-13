# 14 · Navigasyon: CraftBuddy'nin kendi yön oku (Nav Pill)

> **Durum:** P11-7 (servis, CraftBuddy sağlayıcısı, minimap pin'i) ve P11-8 (Nav Pill, `UI/Nav/NavPill.lua`) kodda ve offline testli; oyunda V44 ve 09 §0 9w bekliyor (bkz. `08-ROADMAP.md`). Karar: ADR-019. Doğrulanacak: `01-TARGET-CLIENT.md` V44. Waypoint servisinin mevcut hali: `07-MINIMAP-WAYPOINT.md` §5.

## Sorun

TomTom yüklü değilken CraftBuddy, Blizzard user waypoint'i kurar (`C_Map.SetUserWaypoint`). Bu sadece haritaya bir işaret koyar. Retail'deki ekran üstü işaret ve mesafe, super-track ile gelir; Forever'da `C_SuperTrack.SetSuperTrackedUserWaypoint` sorunlu olduğu için CraftBuddy onu çağırmaz (01, 07 §5). Sonuç: TomTom'suz oyuncu nereye gideceğini ancak haritayı açarak görür.

## Karar özeti

TomTom desteği **kalır** (zaten yazılı, kullanıcısı onu bekler, maliyeti sıfır). Yanına CraftBuddy'nin kendi yön oku gelir:

- **Nav Pill:** ekranda küçük, sürüklenebilir bir kapsül: dönen ok + hedefin adı + mesafe.
- **CraftBuddy sağlayıcısı:** Blizzard waypoint'i kurulamayan haritalarda bile hedef CraftBuddy'de tutulur, ok çalışır.
- **Minimap waypoint pin'i:** Blizzard'ın user waypoint'i minimap'te görünmüyorsa (V44) CraftBuddy hedefi kendi pin katmanında çizer; menzil dışındaysa kenar oku olur.

TomTom CraftBuddy'nin waypoint'ini tutuyorsa (varsayılan "Otomatik" modda) Nav Pill gizlenir: TomTom'un kendi oku var, iki ok olmaz.

## Neden ucuz?

Gereken parçaların çoğu var:

| Parça | Durum | Nerede |
|---|---|---|
| Hedef, varış takibi (≤ 10 yd), sahiplik | Var | `Services/Waypoints.lua` (`active`, `watch`, `Pure.Arrived`) |
| Hedefin dünya koordinatı | Var | `Geo:ToWorld` (waypoint kurulunca `w.c`, `w.wx`, `w.wy`) |
| Mesafe ve yön | Var | `Geo.Pure.Distance`, `Geo.Pure.Bearing`, `Geo.Pure.RelativeBearing` |
| Canlı konum (4 Hz), zindan durumu | Var | `Services/Position.lua` (`Acquire` / `Release`) |
| Bakışa göre dönen ok, ortak sürücü | Var | `UI/Widgets/DirectionArrow.lua` (sadece görünür ok varken çalışır) |
| Mesafe metni | Var | `Services/Display.lua` (`Distance`) |
| Minimap pin + kenar oku | Var | `UI/Pins/MinimapPins.lua`, `Media/Textures/edge-arrow.tga`, `waypoint.tga` |
| Waypoint değişim mesajı | Var (P11-7) | `CRAFTBUDDY_WAYPOINT_CHANGED` (`Services/Waypoints.lua`) |
| Kapsül frame'i, sürükleme, kalıcı yer | Var (P11-8) | `UI/Nav/NavPill.lua` |
| Ayar satırı | Var (P11-8) | Navigasyon sayfası → `Yön oku` |

Tahmini büyüklük: iki roadmap görevi (P11-7, P11-8), yaklaşık 400–500 satır Lua + testler. TomTom'un "crazy arrow"u gibi 3B görünüm yok; tek doku `SetRotation` ile döner.

## Waypoints servisindeki değişiklikler (P11-7)

- **Mesaj:** `CRAFTBUDDY_WAYPOINT_CHANGED (active | nil, reason)`; `reason` = `"set" | "cleared" | "arrived" | "replaced"` (kullanıcı kendi waypoint'ini koydu veya TomTom'da sildi). Nav Pill ve minimap pin'i bunu dinler.
- **CraftBuddy sağlayıcısı:** sıraya Blizzard'dan sonra, sohbetten önce girer: `TomTom → Blizzard → CraftBuddy → sohbet`. CraftBuddy sağlayıcısı hiçbir Blizzard API'si çağırmaz; hedefin dünya koordinatı varsa her zaman kurulur. Böylece "Bu harita için waypoint kurulamıyor" durumunda bile ok çalışır.
- **Ayar:** `settings.waypointProvider`'a `"craftbuddy"` seçeneği: Blizzard harita işareti olmadan sadece CraftBuddy oku ve pin'i. Sıra kuralları (`Pure.Order`) testleriyle birlikte genişler.
- **Her CraftBuddy waypoint'i hedefini taşır:** sağlayıcı TomTom veya Blizzard olsa da `active` dünya koordinatını tutar (bugün de öyle); Nav Pill sağlayıcıdan bağımsız çalışır.
- **Minimap pin'i:** V44 sonucu "Blizzard user waypoint'i super-track olmadan minimap'te görünmüyor" ise `MinimapPins` aktif waypoint için ayrı bir pin çizer (`waypoint` dokusu, `accent` rengi, her zaman kenar oku). Görünüyorsa CraftBuddy pin'i sadece CraftBuddy sağlayıcısında çizilir (çift işaret olmasın). TomTom sağlayıcısında hiç çizilmez.

### Uygulama notları (P11-7)

Spesifikasyondan farklı veya ona eklenen noktalar:

- **Mesajın üçüncü argümanı:** `CRAFTBUDDY_WAYPOINT_CHANGED(active | nil, reason, previous)`. `previous` giden waypoint'tir (varışta, silinince, yerine yenisi kurulunca); Nav Pill varışta adı göstermek için kullanabilir.
- **Tek mesajlık değiştirme:** yeni bir `Set` eskisinin yerine geçerken sadece `"set"` gider (`previous` = eskisi); araya `"cleared"` girmez, böylece pill yanıp sönmez. Yeni `Set` sadece sohbete yazabildiyse `"cleared"` gider.
- **TomTom'un kendi varışı:** TomTom waypoint'i sildiğinde oyuncu 10 yd içindeyse neden `"arrived"`, değilse `"replaced"`.
- **CraftBuddy sağlayıcısı istemciye bağlı:** `Pure.Order(setting, hasTomTom, hasBlizzard, hasWorld)`. CraftBuddy sadece `C_Map.GetWorldPosFromMapPos` olan istemcide sıraya girer (Forever'da var, V05); yoksa `GetProviderName` ve self-test dürüstçe "sohbet" der.
- **Ayar satırı dropdown:** beş seçenek (`Otomatik / TomTom / Blizzard / Sadece CraftBuddy / Kapalı`) segmented'ın 2–4 sınırını aşar ve 560 px'lik en dar pencerede sığmaz. `Dropdown:SetOptionEnabled` eklendi; TomTom yoksa seçeneği yine soluk ve açıklamalı.
- **Minimap pin'i ayrıntıları:** NPC pin'lerinin altında durur (hedef takip edilen bir NPC ise NPC pin'i zaten yeri gösterir), menzil dışında `settings.pins.edgeArrows` kapalı olsa da kenar okudur, `settings.pins.minimap` ve güvenli moda uyar. Tooltip: ad, `CraftBuddy waypoint'i`, yer, mesafe, `Sağ tık: waypoint'i kaldır`. V44 anahtarı: `MinimapPins.DRAW_FOR_BLIZZARD_WAYPOINT` (şimdilik `false`; V44 "görünmüyor" derse `true`, Blizzard sağlayıcısı da pin alır).
- **Dil anahtarları (P11-7):** `WAYPOINT_PROVIDER_CRAFTBUDDY`, `SETTING_PROVIDER_CRAFTBUDDY` (`Sadece CraftBuddy` / `CraftBuddy only`), `PIN_WAYPOINT`, `PIN_WAYPOINT_HINT`; `SETTING_PROVIDER_DESC` CraftBuddy seçeneğini de anlatır.

## Nav Pill (P11-8)

```
   ┌──────────────────────────────────────────┐
   │  ➤   Woo Ping                        ✕   │   36 px yükseklik, 260 px genişlik
   │      1.2k yd · Stormwind City            │
   └──────────────────────────────────────────┘
```

- **Ok:** `DirectionArrow` (yeni boyut `"hud"`, 24 px), `accent` rengi. Hedef başka kıtadaysa ok gizli, ikinci satır `Diğer kıta · Kalimdor`. Konum yoksa (zindan, `GetPlayerFacing` nil/secret) ok gizli, ikinci satır `Konum yok · son bilinen konum`.
- **Metin:** ad `font.strong` (taşarsa `…`, hover'da tam), ikinci satır `Display.Distance` + bölge adı (istemciden, çevrilmez). Mesafe `CRAFTBUDDY_POSITION_CHANGED` ile (4 Hz) güncellenir; ok her karede değil, bakış değişince ortak sürücüyle döner.
- **Varış:** `reason == "arrived"` → ok yerine `check` dokusu + `Vardın`, 1,5 sn sonra kaybolur (`settings.reduceMotion` açıksa animasyonsuz). Ses `settings.sounds`'a bağlı.
- **Etkileşim:** sol tıkla sürükle (bırakınca `CraftBuddyDB.navPill = { point, relPoint, x, y }`), ✕ waypoint'i kaldırır (`Waypoints:Clear()`), sağ tık küçük menü: `Waypoint'i kaldır`, `Haritada göster`, `Kilitle` / `Kilidi aç`. Hover: `CraftBuddyTooltip`'te ad, unvan, bölge, koordinat ve `Kuş uçuşu mesafe`.
- **Görünürlük ayarı** `settings.navPill = "auto" | "always" | "off"` (Navigasyon sayfası, segmented): `auto` → waypoint TomTom'da değilse görünür; `always` → TomTom'dayken de; `off` → hiç. Rehber addonlarının (RestedXP, Guidelime) kendi oklarıyla çakışırsa kullanıcı kapatır (12 §4).
- **Çerçeve:** `CraftBuddyNavPill`, `UIParent` çocuğu, `MEDIUM` katmanı, `SetClampedToScreen`, ölçek `settings.uiScale`. Varsayılan yer: ekranın üst ortası, minimap ve görev takipçisiyle çakışmayacak kadar aşağıda.
- **Savaş:** görünür kalır (bilgi amaçlı, secure değil). `settings.hideInCombat` sadece ana pencereyi etkiler.
- **Performans:** gizliyken hiçbir `OnUpdate` veya abonelik yok. Görünürken ok ortak sürücüden, metin konum mesajından; bütçe pencere + 4 takip + pill açıkken yine < 0.1 ms/frame (P10-2).

### Uygulama notları (P11-8)

Spesifikasyondan farklı veya ona eklenen noktalar:

- **Genişlik 260 px** (spesifikasyonda ~200): 200 px'te metin alanı 128 px kalıyordu ve `1,2k yd · Stormwind City` bile kesiliyordu. 260 px'te ikinci satırın en uzun yaygın hali (`Other continent · Eastern Kingdoms`, Inter 11 ile 185 px) sığar. Token'lar: `Theme.size.navPillWidth` / `navPillHeight` / `arrowHud`.
- **Durumlar** (`NavPill.Pure.State`): `near` (aynı kıta, canlı konum: ok + `mesafe · bölge`), `far` (diğer kıta: ok yok, `Diğer kıta · {kıta}`), `lost` (canlı konum yok: ok yok, `Konum yok · son bilinen konum`), `place` (waypoint'in dünya koordinatı yok, ör. zindan haritasındaki Blizzard waypoint'i: ok yok, ikinci satırda bölge adı), `arrived`. Canlı konum varken bakış alınamazsa (`GetPlayerFacing` nil/secret) mesafe yine yazılır, sadece ok gizlenir (`DirectionArrow` kendisi yapar).
- **Görünürlük** (`NavPill.Pure.Visible`): `off` → hiç; `always` → her yerleşmiş waypoint; `auto` (ve bilinmeyen değer) → TomTom'dakiler hariç. Sohbete yazılan koordinat (`None`) pill açmaz. **Güvenli modda gizli** (pin katmanları gibi).
- **Abonelik:** gizliyken sadece `CRAFTBUDDY_WAYPOINT_CHANGED`, `CRAFTBUDDY_SETTINGS_CHANGED` ve `CRAFTBUDDY_SAFE_MODE_CHANGED` dinlenir. Görünürken dil mesajı; konum mesajı ve `Position:Acquire("UI.NavPill")` sadece metin konumla değişebiliyorsa (`Vardın` gösterilirken ve dünya koordinatı olmayan waypoint'te yok).
- **Varış:** sadece pill o waypoint'i gösterecek olsaydı (TomTom + `auto` değilse) `Vardın` gelir. Ses `SOUNDKIT.IG_QUEST_LIST_COMPLETE` (`NavPill.ARRIVAL_SOUND`; istemcide yoksa sessiz, oyunda dinlenecek). 1,5 sn sonra `Theme.motion.navPill` (200 ms) ile solar; animasyonlar azaltılmışsa anında kalkar. Bu sırada yeni waypoint gelirse varış iptal, yeni hedef gösterilir. ✕ veya `Waypoint'i kaldır` varış sırasında pill'i hemen kapatır.
- **Yer ve kilit:** `CraftBuddyDB.navPill = { point, relPoint, x, y, locked }`, varsayılan `TOP` / `TOP` / 0 / -80 (üstteki bölge widget'larının altı, hata mesajlarının üstü). Kilit de burada; kilitliyken sürükleme başlamaz.
- **Hover:** ad (pill'de kesildiyse tam hali), `bölge · koordinat`, kuş uçuşu mesafe ve yön (`PIN_DISTANCE`), ipucu `Sürükle: taşı · Sağ tık: diğer` (kilitliyken `Kilitli · Sağ tık: diğer`). **Unvan yok:** `Waypoints:Set(spawn, title)` NPC kaydını taşımaz; unvan istenirse `Set`'e NPC eklemek gerekir (sonra).
- **Menü:** `MenuUtil.CreateContextMenu` (Compat `ContextMenu` yoksa açılmaz), satırlar `TrackingMenu.Styled` ile CraftBuddy fontunda (ADR-014). `Haritada göster` `OpenWorldMap(m)` varsa görünür.
- **Varış süresi** (backlog'dan, 2026-10-26; **varsayılan kapalı**, Navigasyon sayfası → `Okta varış süresi` = `settings.navEta`, ADR-044): açıkken `near` durumunda `Compat.GetPlayerSpeed()` (V90) bir hız verirse ikinci satır `39 yd · ~5 sn · Stormwind City` olur; hover'a `Bu hızla varış: ~5 sn` satırı eklenir. Hız: hareket ederken anlık hız (`GetUnitSpeed` 1. dönüş), dururken koşu hızı (2. dönüş; binekteyken bineğin). Uçuşta (`UnitOnTaxi`) süre yok: rota kuş uçuşu değil. Biçim `NavPill.Pure.Eta`: bir dakikanın altında 5 sn adımlarla (`~45 sn`, titremesin diye), üstünde `~3 dk` (`ROUTE_MINUTES_ABOUT`). Süre kuş uçuşu mesafeden hesaplanır, yol tarifi değildir. Uzun bölge adı (`Stranglethorn Vale`) satırın sonunda `…` ile kesilir; hover'da tam. Konum mesajı gelmezse (oyuncu durdu) son hesap kalır. Anahtarlar `NAV_DISTANCE_ETA`, `NAV_ETA_SECONDS`, `NAV_ETA_TOOLTIP`.
- **Dil anahtarları:** `NAV_ARRIVED`, `NAV_DISTANCE`, `NAV_OTHER_CONTINENT`, `NAV_NO_POSITION`, `NAV_REMOVE`, `NAV_LOCK`, `NAV_UNLOCK`, `NAV_HINT`, `NAV_HINT_LOCKED`, `SETTING_NAV_PILL(_DESC)`, `SETTING_NAV_PILL_AUTO` / `_ALWAYS` / `_OFF`. `Haritada göster` mevcut `ACTION_SHOW_ON_MAP`.

## Dil anahtarları (öneri; uygulanan liste yukarıdaki notlarda)

| Anahtar | Türkçe | English |
|---|---|---|
| `SETTING_NAV_PILL` | Yön oku | Waypoint arrow |
| `SETTING_NAV_PILL_DESC` | Waypoint'e giden ok ve mesafe ekranda | Arrow and distance to your waypoint on screen |
| `SETTING_NAV_PILL_AUTO` | TomTom yoksa | Without TomTom |
| `SETTING_NAV_PILL_ALWAYS` | Her zaman | Always |
| `WAYPOINT_PROVIDER_CRAFTBUDDY` | CraftBuddy | CraftBuddy |
| `NAV_ARRIVED` | Vardın | You've arrived |
| `NAV_OTHER_CONTINENT` | Diğer kıta · {continent} | Other continent · {continent} |
| `NAV_NO_POSITION` | Konum yok · son bilinen konum | No position · last known position |
| `NAV_REMOVE` | Waypoint'i kaldır | Remove waypoint |
| `NAV_LOCK` / `NAV_UNLOCK` | Kilitle / Kilidi aç | Lock / Unlock |

## Kabul kriterleri

- [ ] TomTom yokken bir satıra veya pin'e tıklayınca ekranda Nav Pill çıkar; ok, karakter dönünce hedefi gösterecek şekilde döner; mesafe yürüdükçe azalır.
- [ ] Hedefe 10 yd yaklaşınca `Vardın` görünür, pill kaybolur, Blizzard waypoint'i de kalkar.
- [ ] TomTom varken (`auto`) pill görünmez; TomTom'un oku çalışır. `always` seçilince ikisi birlikte görünür.
- [ ] Blizzard waypoint'inin kurulamadığı bir haritada hedef CraftBuddy sağlayıcısına düşer ve ok yine çalışır.
- [ ] V44'e göre: minimap'te hedef tek işaretle görünür (Blizzard'ınki veya CraftBuddy'ninki, ikisi birden değil); menzil dışında kenar oku.
- [ ] Başka kıtadaki hedefte ok gizli, metin kıta adını söyler. Zindanda ok gizli, hata yok.
- [ ] Pill sürüklenir, yeri `/reload` sonrası korunur; kilitliyken sürüklenmez.
- [ ] ✕ ve sağ tık menüsü çalışır; `Haritada göster` hedefin haritasını açar.
- [ ] Pill gizliyken `/craftbuddy debug perf` CraftBuddy OnUpdate'i göstermez.
- [ ] Tüm metinler TR/EN, dil değişimi reload'suz.
- [x] `tests/waypoints_spec.lua`: yeni sıra kuralları (`craftbuddy` ayarı, Blizzard başarısız → CraftBuddy), mesaj nedenleri. `tests/navpill_spec.lua`: görünürlük kuralı (`auto`/`always`/`off` × sağlayıcı), metin durumları (aynı kıta, diğer kıta, konum yok, varış).

## Sonra

- ~~Tahmini varış süresi (`GetUnitSpeed("player")` ile `~45 sn`)~~ → yapıldı (Uygulama notları (P11-8) → Varış süresi).
- ~~Rota adımları (uçuş ustası, gemi) ile çok duraklı yol (ADR-009: MVP'de kuş uçuşu)~~ → yapıldı (P17, 22-FEATURE-ROUTES.md).

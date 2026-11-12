# 07 · Minimap: CraftBuddy waypoint'i ve Waypoint servisi

> **3.0 (ADR-060):** Bu doküman eskiden CraftBuddy'nin birincil yüzeyini anlatıyordu: dürbün menüsünde en yakın eğitmen ve satıcıların takibi, minimap ve dünya haritasında NPC pin'leri. O katman (Tracking servisi, dürbün menüsü bölümü, NPC pin'leri) 3.0'da kaldırıldı; NPC'lerin yeri için Questie kullanılır. Kalan: CraftBuddy'nin kendi waypoint'inin minimap pin'i (§3) ve waypoint sağlayıcıları (§5). Bölüm numaraları başka dokümanlar atıf verdiği için korundu.

## 3. Minimap pin'i (`UI/Pins/MinimapPins.lua`)

CraftBuddy sağlayıcısındaki waypoint minimap'te tek bir pin olarak çizilir: `waypoint` dokusu ve halka `accent` renginde, menzil dışında her zaman kenar oku. TomTom kendi okunu, Blizzard'ın işareti kendini çizer; bu yüzden pin sadece CraftBuddy sağlayıcısında görünür (Blizzard için V44'e bağlı anahtar: `MinimapPins.DRAW_FOR_BLIZZARD_WAYPOINT`, şimdilik `false`).

### Konumlandırma matematiği

```
Girdi:  oyuncu dünya konumu (px, py), hedef (tx, ty), aynı kıta
        R   = C_Minimap.GetViewRadius()             -- yard (zoom ve iç/dış mekana göre değişir)
        W/2 = Minimap:GetWidth() / 2                -- piksel
        s   = (W/2) / R                             -- piksel / yard

Dünya eksenleri (V05 ✓, P0-2): +X = kuzey, +Y = batı
        dNorth = tx - px
        dEast  = -(ty - py)

Döndürmeyen minimap:   x = dEast * s,  y = dNorth * s
Döndüren minimap (GetCVar("rotateMinimap") == "1"), f = GetPlayerFacing():
        x' =  x*cos(f) + y*sin(f)
        y' = -x*sin(f) + y*cos(f)
```

- **Menzil içinde** (`sqrt(x²+y²) <= W/2 - 10`): pin `Minimap` merkezine göre `(x, y)` ofsetine yerleşir.
- **Menzil dışında:** her zaman kenar okuna dönüşür (hedef kaybolmaz). Yuvarlak minimap'te vektör `W/2 - 8` uzunluğuna ölçeklenir. Kare minimap'te (`GetMinimapShape` tanımlıysa ve `"ROUND"` değilse) kutuya kırpılır.
- Kenar okunun dönüşü: `SetRotation(atan2(y, x) - π/2)` (texture yukarıyı gösterecek şekilde çizilir).
- Pin, `Minimap`'in çocuğu olan **tek, isimsiz bir katman frame'inin** içindedir (`FrameLevel = Minimap:GetFrameLevel() + 5`). Buton toplayıcı addonlar isimsiz pin'i buton sanmaz; Questie, GatherMate2, HandyNotes pin'leriyle seviye yarışına girilmez (bkz. 12 §2).
- Minimap'in boyutu, şekli, ölçeği ve konumu başka addonlar tarafından değiştirilebilir (ElvUI, SexyMap). `Minimap:GetWidth()` ve `GetMinimapShape()` her tick'te okunur; CraftBuddy bunları asla değiştirmez.

### Güncelleme döngüsü

- Pin varken tek sürücü frame `OnUpdate` ile en fazla **30 Hz** konum günceller; konum, görüş yarıçapı, genişlik, şekil, döndürme veya yön değişmediyse hiçbir şey yapmaz. Konum `Position` anlık görüntüsünden (pin varken `Acquire("MinimapPins")`, 0.25 sn), yön her tick'te taze okunur.
- Yerleşim saf fonksiyondadır (`MinimapPins.Pure.Place`, `Pure.DrawsWaypoint`; `tests/minimappins_spec.lua`).

### Görünüm ve etkileşim

| Etkileşim | Davranış |
|---|---|
| Hover | Pin 1.15× büyür, `CraftBuddyTooltip` açılır: başlık, `CraftBuddy waypoint'i`, yer, anlık mesafe ve yön `(kuş uçuşu)`, ipucu |
| Sağ tık | Waypoint'i kaldırır |

### Gizleme kuralları

- Konum `live = false` ise (zindan, battleground) gizlenir; başka kıtadaki hedef çizilmez.
- `Minimap` gizliyse pin de gizlidir (çocuk olduğu için).
- Ayarlar → Harita ve yol → `Minimap'te waypoint` (`settings.pins.minimap`) ve güvenli mod kapatır.

## 5. Waypoint servisi (`Services/Waypoints.lua`)

| Sağlayıcı | Koşul | Çağrı |
|---|---|---|
| TomTom | `C_AddOns.IsAddOnLoaded("TomTom")` ve ayar `auto`/`tomtom` | `TomTom:AddWaypoint(m, x, y, { title = …, persistent = false, minimap = true, world = true, crazy = true, from = "CraftBuddy" })` |
| Blizzard | `C_Map.CanSetUserWaypointOnMap(m)` | `C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(m, x, y))` |
| CraftBuddy | Hedefin dünya koordinatı var (`Geo:ToWorld`); istemcide `C_Map.GetWorldPosFromMapPos` var | Oyun API'si yok: hedef CraftBuddy'de tutulur, CraftBuddy'nin minimap pin'i (§3) ve Nav Pill çizer |
| Yok | Hiçbiri yoksa | Sohbete koordinat yaz: `CraftBuddy: Lake Everstill — Redridge Mountains 52.1, 46.0` |

- **`C_SuperTrack.SetSuperTrackedUserWaypoint` çağrılmaz** (Forever'da sorun bildirilmiş, bkz. 01).
- **CraftBuddy sağlayıcısı (P11-7):** `14-FEATURE-NAVIGATION.md`, ADR-019. Ekrandaki yön oku (Nav Pill) P11-8.
- CraftBuddy aynı anda tek bir waypoint yönetir. Yenisi kurulunca eskisi temizlenir.
- Varışta (≤ 10 yd) CraftBuddy'nin kurduğu waypoint temizlenir. Kullanıcının kendi kurduklarına dokunulmaz.
- **Sıra ve geri düşme:** `settings.waypointProvider` sırayı daraltır (`auto`/`tomtom`: TomTom → Blizzard → CraftBuddy → sohbet; `blizzard`: Blizzard → CraftBuddy → sohbet; `craftbuddy`: CraftBuddy → sohbet, Blizzard harita işareti yok; `none`: sadece sohbet). TomTom ayarı seçili ama TomTom yoksa Blizzard kullanılır. Bir sağlayıcı noktayı kuramazsa (harita izin vermiyor, dünya koordinatı yok, hata) sıradakine geçilir; sohbet her zaman son çaredir, yani tıklama hiçbir zaman boşa gitmez. Kurulamama durumunda sohbet satırı başına `Bu harita için waypoint kurulamıyor.` eklenir (04 §5). CraftBuddy sağlayıcısı dünya koordinatı olan her hedefi aldığı için sohbete pratikte sadece zindan haritalarındaki hedefler düşer.
- **Mesaj:** her değişiklik `CRAFTBUDDY_WAYPOINT_CHANGED(active | nil, reason, previous)` ile yayınlanır. `"set"`: yeni waypoint kuruldu (`previous`: yerine geçtiği, varsa; değiştirme tek mesajdır, araya `"cleared"` girmez). `"cleared"`: `Clear()`, TomTom entegrasyonu kapatıldı veya yeni `Set` sadece sohbete yazabildi. `"arrived"`: ≤ 10 yd; TomTom waypoint'i varış mesafesindeyken kendisi sildiyse de. `"replaced"`: kullanıcı yerine kendi Blizzard waypoint'ini koydu veya TomTom'da sildi.
- **Minimap pin'i:** CraftBuddy sağlayıcısındaki waypoint `MinimapPins`'te çizilir (§3). Blizzard sağlayıcısı için V44'e bağlı anahtar: `MinimapPins.DRAW_FOR_BLIZZARD_WAYPOINT` (şimdilik `false`). TomTom için hiç çizilmez.
- **TomTom hatası:** TomTom çağrısı bir kez hata verirse (`SafeCallAs`, kaynak `waypoints:tomtom`) o oturumda TomTom kullanılmaz, Blizzard'a geçilir. TomTom entegrasyonu ayardan veya güvenli modla kapatılınca CraftBuddy'nin TomTom'daki waypoint'i silinir.
- **Sahiplik:** TomTom'da CraftBuddy sadece kendi `uid`'sini siler (`IsValidWaypoint` ile hâlâ var mı bakar). Blizzard waypoint'i, haritadaki nokta hâlâ CraftBuddy'nin koyduğu noktaysa silinir; kullanıcı yerine başka bir nokta koyduysa (`USER_WAYPOINT_UPDATED`) CraftBuddy onu bırakır ve izlemeyi keser. Blizzard noktası sadece bu olayda kontrol edilir, her adımda değil. İstemci noktayı CraftBuddy'nin kurduğundan farklı geri verebilir (oyunda yürüyünce waypoint kayboluyordu, 2026-10-20; V34): başka harita ID'si veya küçük kayma. Bu yüzden iki tarafın da dünya konumu varsa karşılaştırma dünya konumuyla yapılır (`Pure.SamePoint`, 5 yd), yoksa harita konumuyla. Okunamayan nokta CraftBuddy'nin sayılır.
- **Varış takibi:** Waypoint dünya konumu olan bir haritadaysa (CraftBuddy sağlayıcısında her zaman) CraftBuddy `Position:Acquire("Waypoints")` ile canlı konumu açar ve `CRAFTBUDDY_POSITION_CHANGED` dinler; waypoint silinince, bırakılınca veya varılınca `Release` eder. Sadece canlı konum (zindan dışı) ve aynı kıta varış sayılır.
- Kurulunca `SOUNDKIT.MAP_PING` çalar (`settings.sounds` kapalıysa sessiz). Sohbete yazılan koordinat ses çıkarmaz.
- **Oyunda kontrol:** `/craftbuddy debug waypoint` (sağlayıcı ve mevcut waypoint), `/craftbuddy debug waypoint clear`.
- **Kim kurar:** haritada Shift + sağ tık (22 §Haritada kısayol), Meslekler sayfasının "Nerede tutulur" satırları (24) ve yol tarifi bacakları (22). 3.0'dan önce en yakın NPC'ye kuran hizmet bulucu ve silah eğitmenleri de vardı (ADR-060).

## 7. Public API

```lua
CraftBuddy:Toggle()            -- ana pencere
CraftBuddy:Open("Quests")      -- bir sayfa
```

`Bindings.xml` kısayolları: `CraftBuddy'yi aç/kapat`, tek tuşla balık, toplama oturumu. Hiçbirine varsayılan tuş atanmaz.

## Kabul kriterleri

- [ ] CraftBuddy sağlayıcısıyla kurulan waypoint minimap'te pin olarak görünür; menzil dışında kenarda doğru yönü gösteren ok olur, döndüren minimap'te doğru döner.
- [ ] Minimap zoom değişince pin'in konumu doğru ölçeklenir.
- [ ] Sağ tık waypoint'i kaldırır; varınca (≤ 10 yd) pin kendiliğinden gider.
- [ ] Zindana girince pin gizlenir, çıkınca geri gelir. Hiç Lua hatası yok.

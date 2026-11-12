# 18 · Modül: Arayüz (`Modules/Interface`)

> **Durum:** Yapıldı, oyunda denenecek (P13-4, bkz. `08-ROADMAP.md`). Karar: ADR-025. Doğrulanacak: `01-TARGET-CLIENT.md` V56.

## Amaç

Oyunun kendi arayüz parçalarını sadeleştirmek. İlk iki parça **çanta çubuğu** ve **mikro menü**: her biri `Görünür`, `Fare üstünde` veya `Gizli`.

Sidebar'a yeni sayfa: **Arayüz** (`ARAÇLAR`, `layout` glifi). İleride başka parçalar (minimap düğmeleri, XP çubuğu …) aynı karta veya yeni kartlara eklenir.

## Kullanıcı hikayeleri

- **S41.** Çanta çubuğunu ve mikro menüyü gizleyeyim; ekranım sade olsun, kısayol tuşlarım yine çalışsın.
- **S42.** İstersem sadece faremi üstüne getirince görünsünler.
- **S43.** Edit Mode'da yerlerini değiştirmek istediğimde onları bulabileyim.

## Parçalar

| id | Frame (ilk bulunan) | İçinde |
|---|---|---|
| `bags` | `BagsBar` | Sırt çantası ve çanta yuvaları |
| `micro` | `MicroMenu`, yoksa `MicroMenuContainer` | Mikro düğmeler. `MicroMenu` önce gelir: konteyner LFG gözünü (`QueueStatusButton`) de taşır, o gizlenmemeli |
| `xpbar` (P14-5) | `MainStatusTrackingBarContainer` (yoksa `StatusTrackingBarManager`) **ve** `SecondaryStatusTrackingBarContainer` | Tecrübe ve izlenen itibar çubukları; iki frame birlikte |
| `tracker` (P14-5) | `ObjectiveTrackerFrame`, yoksa `QuestWatchFrame` | Görev takipçisi. Görev eşyası düğmeleri korumalı: savaşta faresi değişmez |
| `zoom` (P14-5) | `Minimap.ZoomIn` (yoksa `MinimapZoomIn`) **ve** `Minimap.ZoomOut` (yoksa `MinimapZoomOut`) | Minimap + / −; tekerlek yine yakınlaştırır |
| `clock` (P14-5) | `TimeManagerClockButton` | Minimap saati (Blizzard_TimeManager girişten sonra yüklenir; her seferinde yeniden aranır) |
| `calendar` (P14-5) | `GameTimeFrame` | Takvim düğmesi |

Minimap'in **dürbün düğmesi hiçbir zaman parça değildir**: oyunun kendi takipleri (bitki, maden, hazine bulma) oradan açılır. Nestie 3.0'dan beri (ADR-060) o menüye bir şey eklemez.

Frame adları ForeverPlus ve EllesmereUI'nin Forever kodunda da aynı (V56'da doğrulanır). Bulunmayan parça sessizce atlanır; `/nestie debug interface` aranan adları yazar.

## Modlar (`Logic.State`)

| Mod | Görünüm | Fare |
|---|---|---|
| `shown` (varsayılan) | İstemcinin kendi alpha'sı | Dokunulmaz |
| `mouseover` | İmleç parçanın üstündeyken kendi alpha'sı, değilken 0 | Açık kalır: imleç gelince tıklamadan önce çizilir |
| `combat` (P14-5) | Savaş dışında kendi alpha'sı, savaşta 0 | Açık kalır (korumalı frame'in faresi savaşta değişemez) |
| `hidden` | 0 | Düğmelerin faresi alınır: görünmez bir şey tıklanmaz |

- **Edit Mode açıkken** her parça görünür ve faresi açıktır (taşınabilsin).
- **Güvenli mod, modül kapalı veya hepsi `shown`:** hiçbir şeye dokunulmaz; önceden değiştirilen alpha ve fare geri verilir.

## Çalışma (`Bars.lua`, ADR-025)

- **Sadece alpha ve fare:** `SetAlpha`, `EnableMouse`. `Hide`, `SetParent`, `SetPoint` yok: istemci bu frame'leri kendisi gösterir, taşır, araç çubuğuna alır; alpha bunların üstünde durur ve geri alınmaz.
- **İlk alpha hatırlanır** ve `shown`'a dönünce geri verilir.
- **Korumalı frame:** savaşta `EnableMouse` engellenir. O frame atlanır, `PLAYER_REGEN_ENABLED`'da tamamlanır. Alpha savaşta da değişir.
- **Fare takibi olayla, her karede değil:**
  - `mouseover` bir parçanın fareyi alan frame'lerine (düğmeler) bir kez `HookScript("OnEnter")`. İmleç bir düğmeye gelince parça çizilir.
  - Sadece imleç bir parçanın üstündeyken 0,2 sn'lik bir ticker `IsMouseOver` ile çıkıp çıkmadığına bakar. Çıkınca parça gizlenir, ticker durur.
  - Kanca, parça `mouseover` değilse hiçbir şey yapmaz.
  - **Sonradan gelen frame'ler (`Bars.LATER`):** görev takipçisinin modülleri girişten sonra (`ObjectiveTrackerFrame:AddModule`), görev blokları görev izlendikçe (`module:AddBlock`) gelir. Bu metotlar `hooksecurefunc` ile izlenir; bir frame sonra (istemcinin kendi çağrısının içinde değil) yeni frame'ler kancalanır, gizli modda faresi alınır. Oyun testi (2026-10-23): bu olmadan takipçi "üzerine gelince" modunda hiç geri gelmiyordu.
- **Edit Mode:** `EventRegistry` `EditMode.Enter` / `EditMode.Exit` callback'leri, ilk etkinleşmede bir kez.
- **Sessizken:** olay yok, ticker yok.

## Sayfa (`Page.lua`)

```
Arayüz
Oyunun kendi çubuklarını sadeleştir
┌ ÇUBUKLAR ─────────────────────────────────────────────────────────┐
│ Çanta çubuğu                                     [ Görünür     ▾ ] │
│ Mikro menü                                       [ Fare üstünde ▾ ] │
│ XP ve itibar çubuğu                              [ Görünür     ▾ ] │
│ Görev takipçisi                                  [ Savaşta gizli ▾ ] │
│ Edit Mode'da hepsi görünür                                        │
│ Başka bir addon da bunu yapıyor · ForeverPlus …                   │
└───────────────────────────────────────────────────────────────────┘
┌ MİNİMAP ──────────────────────────────────────────────────────────┐
│ Yakınlaştırma düğmeleri · Saat · Takvim düğmesi   [ … ▾ ]          │
│ Dürbün düğmesi kalır: oyunun takipleri orada                      │
└───────────────────────────────────────────────────────────────────┘
```

- P14-5: dört mod bir segmented'e sığmadığı için her parça bir açılır listeden (`Dropdown`) seçer: Görünür, Fare üstünde, Savaşta gizli, Gizli.
- **Savaş:** sadece `Savaşta gizli` bir parça varken `PLAYER_REGEN_DISABLED` dinlenir; savaşın sonu her etkin durumda (korumalı frame bekliyorsa da).

- **Diğer addonlar** (`Interface.OTHER_ADDONS`, sadece `IsAddOnLoaded`): ForeverPlus (aynı özellik, her karede alpha yazar), EllesmereUI Action Bars, Bartender4, Dominos, ElvUI. İkisi aynı çubuğa ayar verirse alpha için çekişir; satır "sadece birinden ayarla" der.
- **Güvenli mod:** kartta satır.
- **Mockup:** `docs/ui-mockup.html` §3g.

## Uyumluluk (12)

- Blizzard frame'lerinin metotları değiştirilmez; sadece widget metotları çağrılır (`SetAlpha`, `EnableMouse`) ve `HookScript` ile `OnEnter`'a eklenir.
- Başka bir addon çubuğu kendine aldıysa (Bartender4, Dominos, ElvUI) Nestie'nin alpha'sı onların çubuğunu etkilemeyebilir. Hata olmaz; sayfa uyarır.

## Dil anahtarları

| Anahtar | Türkçe | English |
|---|---|---|
| `MODULE_INTERFACE_TITLE` | Arayüz | Interface |
| `INTERFACE_SUBTITLE` | Oyunun kendi çubuklarını sadeleştir | Tidy up the game's own bars |
| `INTERFACE_BARS_TITLE` | Çubuklar | Bars |
| `INTERFACE_PIECE_BAGS` / `_MICRO` | Çanta çubuğu / Mikro menü | Bag bar / Micro menu |
| `INTERFACE_MODE_SHOWN` / `_MOUSEOVER` / `_HIDDEN` | Görünür / Fare üstünde / Gizli | Shown / On hover / Hidden |
| `INTERFACE_EDIT_MODE` | Edit Mode'da hepsi görünür | Edit Mode shows everything |

## Kabul kriterleri

- [ ] Varsayılanla hiçbir Blizzard frame'ine dokunulmaz (`/nestie debug interface` → `Nestie holds the bars: no`).
- [ ] `Gizli`: çubuk görünmez, yerine tıklayınca bir şey açılmaz; `B` ve `C` gibi kısayollar çalışır.
- [ ] `Fare üstünde`: imleç bir düğmeye gelince anında görünür, çıkınca en geç 0,2 sn'de kaybolur.
- [ ] Edit Mode'da iki çubuk görünür, çıkınca moduna döner.
- [ ] Savaşta mod değiştir: hata yok, fare savaş bitince tamamlanır.
- [ ] `/nestie safe` ve modülü kapatmak her şeyi geri verir; `/reload` sonrası ayar kalır.
- [ ] Taint kaydında `Nestie` yok. Offline: `tests/interface_spec.lua`.

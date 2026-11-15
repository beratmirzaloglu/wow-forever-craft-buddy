---
name: craftbuddy-ui
description: CraftBuddy design system and UI implementation rules (Theme tokens, widget kit, card pages and setting rows, flyouts, main window, the quick menu, the waypoint pin, animations, Turkish typography). Use whenever creating or changing any frame, widget, page, pin, tooltip or visual element in CraftBuddy, or when reviewing UI against docs/ui-mockup.html. Türkçe: arayüz, UI, frame, widget, tasarım yazarken.
---

# CraftBuddy UI yazma

Kaynaklar: `docs/04-UI-UX.md` (tasarım sistemi, tek doğruluk kaynağı) ve `docs/ui-mockup.html` (görsel hedef).
Kod yazmadan önce ilgili ekranın mockup'ına bak. Kod yazdıktan sonra oyunda ekran görüntüsü alıp mockup'la karşılaştır.

## 1. Token'lar: tek renk, font, boşluk kaynağı

```lua
local Theme = ns.UI.Theme

Theme.color("text.secondary")          --> r, g, b, a
Theme.colorHex("accent")               --> "e8a84a" (metin içi |cff…|r için)
Theme.classColor("WARRIOR")            --> r, g, b
Theme.qualityColor(4)                  --> r, g, b (eşya kalitesi)
Theme.font("heading")                  --> FontObject (CraftBuddyFontHeading)
Theme.space[3]                         --> 12
Theme.radius.card                      --> 8
Theme.size.rowHeight                   --> 44
```

- `SetTextColor(0.6, 0.6, 0.6)` gibi sayısal değerler **yasak**. Token yoksa önce `04-UI-UX.md` tablosuna ve `Theme.lua`'ya ekle.
- Boşluklar sadece `Theme.space[n]` (4 px grid).

## 1b. İki tema: Modern ve Klasik (ADR-081, 04 §2.0)

- `Theme.Current()` / `Theme.IsClassic()`; oyuncunun seçimi `Theme.Set(name)` (kaydeder, `/reload` olmadan her şeyi günceller).
- Renkleri her zaman `Widgets.Paint` / `Widgets.TextColor` ile ver: bölge kayda girer ve tema değişince yeniden boyanır. Doğrudan `SetVertexColor`/`SetTextColor` yapıp eski token'ı bırakma (`craftbuddyToken = nil`).
- Klasik temada başlık fontları altın, kontrol etiketleri altın → beyaz (`Theme.textToken`); widget sadece rol token'ı verir.
- Bir yüzey klasik görünüm istiyorsa `frame.skinKind = "window" | "dialog" | "tooltip" | "menu" | "inset" | "input"` (veya `Panel:Create(…, { classic = "tooltip" })`), sonra `Widgets.SetSurface` normal çağrılır. Yalnız modern görünümde kalan parçalar (gölge) `frame.skinModernOnly`.
- Görünümü renkten fazlası olan widget (durum, boyut, doku): `Widgets.FollowTheme(widget, "Paint")` ve `Paint`/`Refresh` içinde `ns.UI.Skin.Controls()` dalı. Klasik dal oyunun şablonunun dokusunu ve ölçüsünü kullanır (Forever arayüz kaynağı, `Gethe/wow-ui-source` `forever` dalı); kendi resmini çizme.
- Yerleşimi temaya göre değişen kabuk (ana pencere) `CRAFTBUDDY_THEME_CHANGED` dinler; yazı ölçüleri `CRAFTBUDDY_LANGUAGE_CHANGED` ile yeniden kurulur.
- Testte klasik çizimi görmek için `NineSliceUtil` ve `C_Texture.GetAtlasInfo` taklidi ver (`tests/themes_spec.lua`).

## 2. Widget kullan, frame icat etme

```lua
local btn  = ns.UI.Button:Create(parent, { variant = "primary", textKey = "ACTION_DIRECTIONS", onClick = fn })
local page = ns.UI.CardPage:Create(parent, { titleKey = "MODULE_<AD>_TITLE", subtitleKey = "…", groups = Page.Groups() })
-- Page.Groups(): { { id, titleKey, icon, descKey, section, switch = { get, set }, rows = { <SettingRows satırları> } }, … }
local sort = ns.UI.SortableList:Create(parent, { onToggle = fn(id, on), onMove = fn(id, delta) })
local drop = ns.UI.ItemDropList:Create(parent, { dropKey = "…", emptyKey = "…", onDrop = fn, onRemove = fn })
local card = ns.UI.Card:Create(parent, { variant = "highlight", overlineKey = "…" })
card:Bind({ icon = …, title = "…", subtitle = "…", distance = 1240, bearing = 0.7,
            action = { textKey = "ACTION_DIRECTIONS", icon = "waypoint", onClick = fn } })
local arrow = ns.UI.DirectionArrow:Create(parent)   -- arrow:SetBearing(result.bearing)
local tog  = ns.UI.Toggle:Create(parent, { get = fn, set = fn, labelKey = "…" })
local fly  = ns.UI.Flyout:Create({ width = 240 })   -- UIParent'a bağlı, açılınca çapanın ölçeğini alır
fly:SetItems({ { isHeader = true, textKey = "…" }, { text = "…", icon = …, rightText = "62/75", onClick = fn },
               { isSeparator = true } })
fly:Toggle(tileButton, { side = "RIGHT", bounds = mainWindow })   -- ESC, dışarı tıklama, seçim kapatır
local seg  = ns.UI.Segmented:Create(parent, { options = { { value = "trTR", text = "Türkçe" }, … }, get = fn, set = fn })
local dd   = ns.UI.Dropdown:Create(parent, { options = { { value = "auto", textKey = "…" }, … }, get = fn, set = fn })
local sl   = ns.UI.Slider:Create(parent, { min = 80, max = 130, step = 5, get = fn, set = fn, format = ns.UI.Slider.Percent })
ns.UI.Tooltip:Attach(frame, "LOCALE_KEY")          -- veya satır tablosu / function(frame) return lines end
local es   = ns.UI.EmptyState:Create(parent, { icon = "compass", titleKey = "WINDOW_EMPTY_TITLE", bodyKey = "WINDOW_EMPTY_BODY" })
ns.UI.QuickMenu:Open(owner)                        -- hızlı menü; CraftBuddy'nin bağlam menü satırları QuickMenu.Styled(desc) ile
```

Yeni bir görsel ihtiyaç doğarsa:
1. Mevcut widget'ın bir varyantı olabilir mi? Önce bunu dene.
2. Olamıyorsa `UI/Widgets/` altına **genel amaçlı** yeni widget ekle (modüle özel değil), galeriye (`/craftbuddy debug gallery`, `UI/Dev/Gallery.lua`) koy ve `04-UI-UX.md` §3 tablosuna yaz.

## 3. Ayar satırları (`UI/Shell/SettingRows.lua`)

Modül sayfaları ve Ayarlar aynı kurucuyu kullanır. Satır tipleri: `toggle`, `range`, `select`, `segmented`, `button`, `value`, `info`, `notice` (başka addon aynı işi yapınca, `SettingRows.OtherAddons`), `link` (Hatırlatıcılar'daki bir anahtara). Her satır `labelKey` / `descKey` (veya `desc()`), `get` / `set`, isteğe bağlı `visible()` ve `enabled()` alır. Kart `switch = { get, set }` alırsa başlıkta bir Toggle durur, kapalıyken kart katlanır.

## 4. Kurallar

- **Pixel-perfect:** 1 px çizgiler `PixelUtil` ile. Konumlar tam sayı.
- **Tipografi:** bölüm başlıkları `ns.Util.Upper(L.KEY)` ile BÜYÜK HARF ve `Theme.font("overline")`. Uzun metin tek satır + `…` + tooltip.
- **Metin her zaman iki dilli:** statik metinleri `ns.UI.Text.Set(fs, "KEY", args)` ile ata (dil değişince kendiliğinden yenilenir). Dinamik içerik `CRAFTBUDDY_LANGUAGE_CHANGED` ile `Refresh`. Ayrıntılar `craftbuddy-i18n` skill'inde.
- **Genişlik:** Türkçe metin %20–35 daha uzun olabilir. Butonlar ve rozetler metne göre genişler; sabit genişlik gerekiyorsa en uzun dile göre ölç. Pseudo-loc ile kontrol et.
- **Renk anlam taşır:** accent bir ekranda bir birincil eylem içindir.
- **Durumlar:** her etkileşimli öğe normal / hover / pressed / disabled durumlarına sahip. Sadece ikonlu her butonun tooltip'i olmalı.
- **Hareket:** `AnimationGroup` ile, süreler `04-UI-UX.md` §2.4. "Animasyonları azalt" ayarı açıkken `Theme.motion.enabled == false` olur, animasyon yerine anında durum değişimi yapılır.
- **Havuz:** tekrar eden satırlar ve rozetler havuzdan (`CreateFramePool` / `CreateObjectPool`).
- **Tembel oluşturma:** sayfalar ilk gösterimde. Pencere ilk açılışta.
- **Yenileme:** sayfa görünürken Bus mesajlarını dinle. Görünmezken dinleme veya yenileme planla (`OnPageShow` içinde tek bir tam yenileme).
- **Ölçek:** ana pencere `frame:SetScale(settings.uiScale)`. Waypoint pin'i ölçeklenmez (minimap ile uyumlu kalmalı).
- **Blizzard yüzeyleri:** Blizzard'ın menülerine öğe ekleme (3.0, ADR-060); CraftBuddy'nin menüleri `MenuUtil.CreateContextMenu` ile kendi menüleridir. Blizzard frame'lerini yeniden boyama.

## 5. Ekran kontrol listesi (PR öncesi)

- [ ] Mockup ile yan yana: hiyerarşi, boşluk ve renkler tutarlı.
- [ ] TR, EN ve "TR + orijinal terimler" modlarında metin taşması yok; dil değişince ekran reload'suz güncelleniyor.
- [ ] %80 ve %130 ölçekte düzgün.
- [ ] Boş, yükleniyor/konum yok ve hata durumları tasarlandı (04 §5).
- [ ] Klavye: ESC kapatır. Flyout ESC ile kapanır, pencereyi kapatmaz.
- [ ] Hiçbir hardcode renk, font veya metin yok (`grep -n "SetTextColor(0\|SetColorTexture(0" CraftBuddy/`).

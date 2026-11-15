# 16 · Modül: Bilgi çubuğu (`Modules/InfoBar`)

> **Durum:** Planlandı (P12-6 … P12-8, bkz. `08-ROADMAP.md`). Doğrulanacak API'ler: `01-TARGET-CLIENT.md` V51. Ortak parça: `UI/Shell/Movable.lua` (P12-2).

## Amaç

Ekranda küçük, taşınabilir bir çubuk: oyuncunun sık baktığı değerler tek satırda. Kullanıcının örneği: `28.7 : 70.6 · 2g 2s · 100% · 158 ms · 281 fps`. Hangi öğenin görüneceği ve sırası ayarlanır.

Karakter paneline (C) yazı eklenmez. Blizzard'ın `PaperDollFrame`'ine ve onu skinleyen addonlara dokunmak gerekir. Dayanıklılık çubukta durur, tıklayınca karakter paneli açılır.

Sidebar'a yeni sayfa: **Bilgi çubuğu** (`ARAÇLAR`, `bars` glifi).

## Kullanıcı hikayeleri

- **S31.** Bilgi çubuğunu açınca ekranın üstünde koordinatım, param, genel dayanıklılığım, pingim ve FPS'im görünsün.
- **S32.** Çubuğu sürükleyip istediğim yere koyayım; kilitleyince yanlışlıkla kaymasın.
- **S33.** Hangi öğelerin görüneceğini ve sırasını seçeyim (çanta yeri, saat gibi ek öğeler).
- **S34.** Dayanıklılık düşükse renginden anlayayım; üzerine gelince hangi parçanın zayıf olduğunu göreyim.

## Öğeler

| id | Varsayılan | Gösterim | Kaynak ve güncelleme | Tooltip | Tıklama |
|---|---|---|---|---|---|
| `coords` | açık | `28.7, 70.6` (`Util.FormatCoords`) · zindanda `—` | `Position` (`Acquire("InfoBar")`, sadece çubuk ve öğe açıkken) | Bölge ve alt bölge adı (istemciden) | — |
| `money` | açık | `Compat.CoinText(GetMoney())`, ayarla sadece altın | `PLAYER_MONEY` | Oturum başındaki para ve fark (+/−) | Çantaları aç/kapa |
| `durability` | açık | `%87` / `87%` (`L:F`) | `UPDATE_INVENTORY_DURABILITY`, `PLAYER_EQUIPMENT_CHANGED` | En düşük parça ve %50'nin altındakiler | Karakter paneli (savaş dışı) |
| `bags` | kapalı | `12/80` (boş/toplam, normal çantalar) | `BAG_UPDATE_DELAYED` | Çanta başına boş yer | Çantaları aç/kapa |
| `latency` | açık | `158 ms` (ev ve dünyadan yüksek olanı) | 1 sn ticker (`GetNetStats`) | Ev / dünya ayrı | — |
| `fps` | açık | `281 fps` | 1 sn ticker (`GetFramerate`) | — | — |
| `clock` | kapalı | `21:04` (yerel; ayarla 12 saat) | 1 sn ticker | Sunucu saati (`GetGameTime`) | — |
| `xp` (P14-4) | açık | `%62 +%40` (dinlenmiş XP seviyenin yüzdesi olarak); ayarla seviyeye kalan süre `1 sa 5 dk`; seviye sınırında `Azami` | `PLAYER_XP_UPDATE`, `UPDATE_EXHAUSTION`, `PLAYER_LEVEL_UP` (oturum kazancı seviye atlamayı da sayar) | `820 / 1.000 XP`, dinlenmiş, saatte XP ve seviyeye kalan süre (bir dakikadan sonra) | — |
| `supply` (P14-4) | kapalı | Sınıfın malzemesi: avcıda çantadaki tüm ok ve kurşun (eşya sınıfı 6), diğerlerinde ilk taşınan reagent (Soul Shard, Rune of Teleportation, Holy Candle, Ankh, tohumlar, Symbol of Divinity, Flash Powder); savaşçıda `—` | `BAG_UPDATE_DELAYED` | Listedeki her eşya ve sayısı (ad istemciden) | Çantaları aç/kapa |
| `layer` (ADR-082) | kapalı | `Katman 2`; bilinmiyorsa `—` | `Services/Layers` (`Acquire`, sadece öğe görünürken), `CRAFTBUDDY_LAYER_CHANGED`, `CRAFTBUDDY_LAYER_PEERS` | Bölge, ham id, görülen katman sayısı, arkadaşların katmanı (docs/27) | Katmanlar sayfası |
| `hearth` (P14-4) | kapalı | `Hazır` (yeşil) veya kalan süre | 1 sn ticker (`C_Container.GetItemCooldown(6948)`) | Eşyanın adı, `Bağlı yer: …` (`GetBindLocation`) | — |

- **Sıra:** varsayılan tablodaki gibi. Kullanıcı ▲▼ ile değiştirir (`SortableList`, P12-7).
- **İkonlar:** CraftBuddy glifleri, `text.secondary` ile boyanır:
  - Mevcut: `compass`.
  - Yeni (P12-6): `coin`, `armor`, `bag`, `signal`, `gauge`, `clock`.
- **Renkler:**
  - Değer metni `text.primary`.
  - Dayanıklılık en düşük parçaya göre: ≥ 50 normal, 25–49 `warning`, < 25 `danger`.
  - Ping: < 150 normal, 150–399 `warning`, ≥ 400 `danger`.
  - FPS: ≥ 30 normal, 15–29 `warning`, < 15 `danger`.
  - Malzeme (P14-4): avcıda < 200 `warning`, < 50 `danger`; reagent'ta < 3 `warning` (Ankh ve tohumlarda < 2), 0 `danger` (`Logic.SUPPLIES`).
- **Glifler (P14-4):** `star` (tecrübe), `flask` (malzeme), `home` (Hearthstone).
- **Ayar (P14-4):** Öğe seçenekleri kartında `Tecrübe gösterimi` [Yüzde | Seviyeye kalan].

### Dayanıklılık

`Logic.Durability(slots)` (saf). Girdi: `{ { slot, cur, max } }` (`GetInventoryItemDurability(1…18)`; dayanıklılığı olmayan slot listeye girmez). Çıktı: `{ percent, lowest, lowestSlot, weak = { … } }`.

- `percent` = toplam `cur` / toplam `max` × 100, aşağı yuvarlanır. Hiç parça yoksa `nil` (gösterim `—`).
- `lowest`: en düşük parçanın yüzdesi.
- Ayar `durabilityMode`: `"overall"` (varsayılan) | `"lowest"`. Renk her iki modda da `lowest`'a göre.

## Çubuk (`Bar.lua`)

- Tek satır: `[ikon] değer` öğeleri arasında `space[3]`. Arka plan `Panel` (`window` varyantı); ayarla saydamlık (0–100, varsayılan 85). Ölçek `settings.uiScale`'den bağımsız, kendi ayarı (0,7–1,5).
- Varsayılan yer: ekranın üstü ortası (`TOP`, y = −4). `modules.InfoBar.place` içinde saklanır (Movable). Her öğe de sürükleme tutamağıdır (`Movable:AddDragHandle`).
- **Movable:**
  - Kilitli değilken sol tıkla sürüklenir.
  - Sağ tık menüsü: Kilitle / Kilidi aç, Ayarlar (CraftBuddy'yi Bilgi çubuğu sayfasında açar), Çubuğu gizle (özelliği kapatır).
- **Görünürlük:** özellik açık, modül açık, güvenli mod kapalı; ayarla savaşta gizli (varsayılan kapalı). Gizliyken olay aboneliği yok, ticker yok, `Position` bırakılır.
- **Performans:**
  - Olay güdümlü. 1 sn'lik tek ticker sadece `latency`, `fps` veya `clock` açıkken.
  - Değer değişmedikçe `SetText` çağrılmaz. Genişlik sadece metin değişince yeniden hesaplanır.
  - Hedef: 02 §Performans bütçesi (P10-2'de ölçülür).
- Tooltip `CraftBuddyTooltip`'te (`UI.Tooltip:Attach`), öğe başına.

## Modül (`Module.lua`)

```lua
local M = ns.ModuleManager:Register("InfoBar", {
  order = 36, titleKey = "MODULE_INFOBAR_TITLE", navKey = "MODULE_INFOBAR_NAV", descKey = "MODULE_INFOBAR_DESC",
  icon = "Interface\\Icons\\INV_Misc_Note_01", navIcon = "bars", group = "utility",
  defaults = {
    -- the bar itself; the module's own `enabled` keeps the page in the sidebar
    bar = { enabled = false, scale = 1.0, background = 85, hideInCombat = false, dividers = false }, -- dividers: her iki bilgi arasında 1 px border.strong çizgi (kullanıcı isteği, varsayılan kapalı)
    elements = { order = { "coords", "money", "durability", "bags", "latency", "fps", "clock" },
                 shown = { coords = true, money = true, durability = true, latency = true, fps = true } },
    durabilityMode = "overall", moneyGoldOnly = false, clock24 = true,
  },
})
```

- Ayarlar hesap genelinde.
- Yeni bir öğe sonradan eklenirse `order`'da yoksa sona eklenir. DB birleştirme bunu yapmaz; `Logic.NormalizeOrder` yapar ve bilinmeyen id'leri atar.
- Debug: `/craftbuddy debug infobar` → her öğenin ham değeri ve V51 API'lerinin durumu.

## Sayfa (`Page.lua`)

```
│  Bilgi çubuğu                                                                │
│  Koordinat, para, dayanıklılık, ping ve FPS tek satırda                      │
│  ┌ ÇUBUK ───────────────────────────────────────────────────────── [  ●] ┐  │
│  │ Kilitle                       Kilitliyken sürüklenmez               [●]  │  │
│  │ Ölçek                         ──●──────  100%                           │  │
│  │ Arka plan                     ─────●───  85%                            │  │
│  │ Savaşta gizle                                                       [ ]  │  │
│  │ Yeri sıfırla                                              [ Sıfırla ]   │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ ÖĞELER ───────────────────────────────────────────────────────────────┐  │
│  │ [●] ⌖ Koordinat                                               ▲ ▼      │  │
│  │ [●] ◎ Para                                                    ▲ ▼      │  │
│  │ [●] ⛨ Dayanıklılık                                            ▲ ▼      │  │
│  │ [ ] ▣ Çanta yeri                                              ▲ ▼      │  │
│  │ …                                                                       │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
│  ┌ ÖĞE SEÇENEKLERİ ──────────────────────────────────────────────────────┐  │
│  │ Dayanıklılık                 [ Genel │ En düşük ]                       │  │
│  │ Para                         Sadece altın                         [ ]   │  │
│  │ Saat                         24 saat                              [●]   │  │
│  └───────────────────────────────────────────────────────────────────────┘  │
```

- Sayfa görünürken çubuk kapalıysa bile önizleme yok. Anahtar açılınca çubuk anında çıkar.
- Mockup: `docs/ui-mockup.html` §3e "Ana pencere: Bilgi çubuğu" ve çubuğun kendisi (TR ve EN).

## Uyumluluk (12)

- Titan Panel, ChocolateBar ve ElvUI veri metinleri ayrı çubuklardır; CraftBuddy onlara dokunmaz. Aynı bilgiyi iki yerde görmek kullanıcının seçimidir.
- Tıklamalar sadece Blizzard'ın genel fonksiyonlarını çağırır: `ToggleCharacter("PaperDollFrame")`, `ToggleAllBags()`. Savaşta karakter paneli çağrılmaz (korumalı panel açma hatası olmasın).
- Güvenli modda çubuk gizli.

## Dil anahtarları (öneri, 11 §4.4)

| Anahtar | Türkçe | English |
|---|---|---|
| `MODULE_INFOBAR_TITLE` / `_NAV` | Bilgi çubuğu | Info Bar |
| `MODULE_INFOBAR_DESC` | Koordinat, para, dayanıklılık, ping ve FPS tek satırda | Coordinates, gold, durability, latency and FPS in one line |
| `INFOBAR_ELEMENT_COORDS` … `_CLOCK` | Koordinat, Para, Dayanıklılık, Çanta yeri, Ping, FPS, Saat | Coordinates, Gold, Durability, Bag space, Latency, FPS, Clock |
| `INFOBAR_PERCENT` | %{value} | {value}% |
| `INFOBAR_MS` / `INFOBAR_FPS` | {value} ms / {value} fps | {value} ms / {value} fps |
| `INFOBAR_LOCK` | Kilitle | Lock |
| `INFOBAR_RESET_PLACE` | Yeri sıfırla | Reset position |
| (terim) durability | dayanıklılık | durability |
| (terim) latency | ping | latency |

## Kabul kriterleri

- [ ] Yeni kurulumda çubuk yok; sayfadan açınca üst ortada beş öğeyle çıkar.
- [ ] Koordinat yürürken değişir, zindanda `—`; para alışverişte, dayanıklılık hasar ve tamirde güncellenir; ping ve FPS saniyede bir.
- [ ] Bir parçası %20'nin altında olan ekipmanda dayanıklılık kırmızı; tooltip parçayı söyler; tıklayınca karakter paneli açılır (savaşta açılmaz, hata yok).
- [ ] Öğeleri gizle ve sırala → çubuk anında değişir, `/reload` sonrası aynı.
- [ ] Sürükle, kilitle, `/reload` → aynı yer; Yeri sıfırla → üst orta.
- [ ] Savaşta gizle açıkken savaşta yok, sonra geri gelir; güvenli modda yok.
- [ ] "Bilgiler arasında çizgi" açılınca her iki bilgi arasında ince çizgi, kapanınca yok (varsayılan kapalı).
- [ ] Çizgi `text.muted` %80, kalınlığı 1–4 px (`bar.dividerWidth`, çizgiler açıkken görünen ayar); şeffaf çubukta da görünür (kullanıcı bildirimi 2026-11-13: görünmüyordu).
- [ ] Yazı kenarlığı (`bar.textOutline`: Otomatik / Açık / Kapalı): Otomatik, arka plan %40'ın altındayken yazıya siyah kenar verir (`Theme.outlinedFont`); açık zeminde şeffaf çubuk okunur.
- [ ] Gizliyken ticker ve `Position` kullanımı yok (`/craftbuddy debug pos` → `InfoBar` listede değil).
- [ ] Tüm metinler TR/EN, dil değişimi reload'suz.
- [ ] `tests/infobar_spec.lua`: `Durability` (boş, tek parça, kırık parça), biçimlendiriciler (TR/EN), `NormalizeOrder`; sahte istemciyle çubuk: öğe aç/kapa, sıra, olaylar, ticker'ın sadece gerekince çalışması.

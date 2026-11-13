---
name: craftbuddy-i18n
description: CraftBuddy localization rules - every user-facing string must exist in both English (enUS) and Turkish (trTR). Use whenever adding or changing ANY visible text in CraftBuddy (labels, tooltips, chat messages, menu entries, settings, errors, key binding names), adding game terms (weapon, profession, class, rank names), formatting numbers/distances, or touching Core/Locale.lua and Locales/*. Türkçe: metin, çeviri, dil dosyası, Türkçe/İngilizce destek.
---

# CraftBuddy yerelleştirme

Tek doğruluk kaynağı: `docs/11-LOCALIZATION.md` (kapsam, sözlük, API, biçimlendirme). Bu skill çalışma sırasında uyulacak kısa kuralları verir.

## Altın kural

**Kullanıcının gördüğü her metin iki dilde vardır.** `enUS` ve `trTR` dosyalarına aynı anda eklenmeyen bir anahtar, görevin bitmediği anlamına gelir. `lua5.1 tests/run.lua` içindeki parite testi bunu yakalar.

## Metin eklerken

1. Anahtar adı: `ALAN_ANLAM` (`CONV_REPAIR_TITLE`, `LOCK_LEVEL`, `BUFFS_TRACKING`). Oyun terimleri sabit önekle: `WEAPON_*`, `PROF_*`, `CLASS_*`, `RANK_*`.
2. Önce `Locales/enUS.lua`, hemen ardından `Locales/trTR.lua`. Yeni bir oyun terimiyse `docs/11-LOCALIZATION.md` §4 sözlüğüne de ekle.
3. Kullanım:

```lua
local L = ns.L
ns.UI.Text.Set(title, "MODULE_GEAR_TITLE")                    -- statik: dil değişince kendiliğinden yenilenir
row.badge:SetText(L:F("LOCK_LEVEL", { level = 20 }))           -- değişkenli: isimli yer tutucu
sub:SetText(L:P("SUMMARY_SOLD", count, { money = m }))         -- sayılı: çoğul formu
name:SetText(L:Term("WEAPON_" .. key))                         -- oyun terimi: "Türkçe/Orijinal" ayarına uyar
```

## Yasaklar

| Yapma | Neden | Yap |
|---|---|---|
| `fs:SetText("Repair")` | Tek dil | `ns.UI.Text.Set(fs, "CONV_REPAIR_TITLE")` |
| `local TITLE = L.TITLE` (dosya başında) | Dil değişince güncellenmez | Kullanım anında `L.TITLE` |
| `L.LEVEL .. " " .. n` | Cümle dizilişi dile göre değişir | `L:F("LOCK_LEVEL", { level = n })` |
| `"%s'de balık tut"` / `"{zone}'de"` | Türkçe ek, ismin son ünlüsüne göre değişir | `Bölge: {zone}` gibi ek gerektirmeyen cümle |
| `n .. " items"` | Çoğul | `L:P("SUMMARY_SOLD", n, { money = m })` |
| `string.upper(s)` | Türkçe `i/ı` bozulur | `ns.Util.Upper(s)` |
| `table.sort` ile isim sıralama | Türkçe harf sırası | `ns.Util.Compare` |
| `LOCALIZED_CLASS_NAMES_MALE[class]` | İstemci hep İngilizce | `L:Term("CLASS_" .. class)` |
| NPC, bölge, şehir adını çevirmek | Oyuncu haritada aynı ismi görmeli | Oyun verisindeki orijinali kullan |
| `→` / `←` / `▾` metinde | Oyun kutu çiziyor (`▾` Inter'de yok, `→` bazı boyutlarda) | Aralık `47-300`, yol `A > B`, açılır işaret `edge-arrow` dokusu; `tests/fonts_spec.lua` kontrol eder |
| Koordinatta virgül | Oyun ve diğer addonlarla uyumsuz | `57.2, 57.6` iki dilde de |

## Sayı ve mesafe

- Mesafe: `ns.Services.Display.Distance(yards)` → TR `1,2k yd`, EN `1.2k yd`.
- Sayı: `ns.Util.FormatNumber(n)` → TR `1.234`, EN `1,234`.
- Yön: `ns.Services.Display.Direction(bearing)` → `kuzeydoğu` / `northeast`.
- Para: `ns.Compat.CoinText(copper)` (dil bağımsız coin ikonları; istemcide yardımcı yoksa CraftBuddy kendisi biçimler).

## Kontrol listesi (değişiklik sonrası)

- [ ] `lua5.1 tests/run.lua`: `locale_spec` yeşil (anahtar ve yer tutucu paritesi).
- [ ] Oyunda `/craftbuddy lang en` ve `/craftbuddy lang tr`: değiştirdiğin ekran reload'suz doğru dilde.
- [ ] Türkçe + Ayarlar → Oyun terimleri → Orijinal: terimler İngilizce, geri kalan Türkçe.
- [ ] `/craftbuddy debug locale long`: taşma yok.
- [ ] `/craftbuddy debug locale`: eksik veya kullanılmayan anahtar yok.

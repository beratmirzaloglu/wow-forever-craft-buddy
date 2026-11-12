---
name: craftbuddy-module
description: How to create, extend or review a CraftBuddy module (Modules/<Name>/ with Logic.lua, Module.lua, Page.lua), its card page and search groups, feature switches, reminders, quick menu switches and lifecycle. Use when adding a new feature/tool to CraftBuddy or touching the ModuleManager, Features, Reminders or QuickMenu contracts. Türkçe: yeni modül, yeni özellik eklerken.
---

# CraftBuddy modülü yazma

Önce oku: `docs/02-ARCHITECTURE.md` ("Modül sözleşmesi") ve `docs/10-ADDING-MODULES.md`.

## Karar: Gerçekten yeni modül mü?

0. **Başka bir addon bunu zaten iyi yapıyor mu?** (ADR-060) CraftBuddy hafif kalır: NPC bulmak (Questie), müzayede (Auctionator), dikişsiz harita (OpenMap), eğitim listesi (What's Training?) ve zindan rehberi (oyunun Dungeon Journal'ı) bilerek kaldırıldı. Böyle bir işi geri ekleme; gerekirse o addonun herkese açık API'sini yumuşak entegrasyonla oku (`docs/12-COMPATIBILITY.md` §3).
1. **Mevcut modülün yeteneği mi?** → O modülün `Logic.lua` / `Module.lua` / `Page.lua` dosyalarını genişlet.
2. **Bağımsız bir araç mı?** → Yeni modül (aşağıdaki adımlar).

## Dosya rolleri (katı)

| Dosya | İçerir | İçermez |
|---|---|---|
| `Logic.lua` | Saf fonksiyonlar. Tüm girdiler parametre. | WoW API çağrısı, frame, global okuma |
| `Module.lua` | `ModuleManager:Register`, olaylar, `Features` / `Reminders` / `QuickMenu` kayıtları, servis çağrıları | Frame çizimi |
| `Page.lua` | `M:CreatePage(parent)` (genellikle `UI.CardPage`), `Page.Groups()`, `M:GetSearchGroups()`, Bus dinleme ile yenileme | İş kuralı (Logic'e taşı) |

## Adımlar

1. `Modules/<Ad>/` klasörünü ve üç dosyayı oluştur. TOC'ta `Core\Bootstrap.lua` satırından önce Logic → Module → Page sırasıyla ekle.
2. `Module.lua` içinde kaydet:
   ```lua
   local ADDON_NAME, ns = ...
   local M = ns.ModuleManager:Register("<Ad>", {
     order = <n>, titleKey = "MODULE_<AD>_TITLE", descKey = "MODULE_<AD>_DESC",
     icon = <fileID>, group = "character" | "utility" | "explore" | "social",
     navKey = "MODULE_<AD>_NAV", navIcon = "<Theme doku adı>",   -- opsiyonel: sidebar'daki kısa ad ve glif
     -- hub = "Screen" | "Reminders",                            -- opsiyonel: hub'ın sekmesi olur
     defaults = { … }, charDefaults = { … },
   })
   ```
3. Olaylara `self:On(...)` / `self:Listen(...)` ile abone ol (otomatik temizlenir). Asla kendi event frame'ini açma.
4. Ayarlar: `Page.Groups()` içinde `UI.SettingRows` kartları (`toggle` | `range` | `select` | `segmented` | `notice` | `link` | `info` satırları); `M:GetSearchGroups()` aynı kartları döndürür, arama onları bulur.
5. Kayıtlar (`owner = self.name`, modül kapanınca silinir):
   - Özellik anahtarı: `ns.Services.Features:Register` / `RegisterPath` (Genel bakış, ilk kurulum, arama).
   - Toast hatırlatıcısı: `ns.Services.Reminders:Register` (Hatırlatıcılar sayfası).
   - Hızlı menü anahtarı: `ns.UI.QuickMenu:AddSwitch({ id, owner, order, labelKey, get, set, isVisible })`; `OnDisable` → `RemoveSwitches(owner)`.
   - Ekrandaki çerçeve: `ns.UI.Movable:Declare(key, …)` + `Attach` (yerleşim modu).
6. Dil anahtarlarını **hem** `Locales/enUS.lua` **hem** `Locales/trTR.lua` içine ekle (`craftbuddy-i18n` skill'i). Oyun terimleri `L:Term`, sayılı metinler `L:P`, değişkenli metinler `L:F`. Dil değişince modülün metinleri reload'suz yenilenmeli.
7. `tests/<ad>_spec.lua` ile `Logic.lua`'yı test et.
8. `docs/NN-FEATURE-<AD>.md` (sıradaki boş numara) (kısa spesifikasyon + kabul kriterleri) ve `docs/08-ROADMAP.md` görevleri.

## Yasaklar

- Başka modülün dosyasına veya tablosuna erişmek (`ns.Modules.Other.*`). Paylaşılacak bir şey varsa `Services/` altına taşı.
- `_G`'ye yeni global yazmak (public API sadece `Core/Init.lua` içinde, `CraftBuddy` tablosunda).
- Hardcode renk, font ya da metin.
- Blizzard'ın veya başka addonların menülerine öğe eklemek; CraftBuddy sadece kendi bağlam menülerini açar (`MenuUtil.CreateContextMenu`).
- `OnDisable` sonrası çalışmaya devam eden ticker veya `OnUpdate`.

## Bitti mi?

`docs/10-ADDING-MODULES.md` §C.3 kontrol listesinin tamamı + `lua5.1 tests/run.lua` yeşil + oyunda modülü kapat/aç denemesi.

# 10 · Yeni Modül veya Özellik Ekleme

CraftBuddy bir "yuva"dır: yeni araçlar eklendikçe büyür. Ama **hafif** kalmalıdır (ADR-060): yeni bir özellik önce "başka bir addon bunu zaten iyi yapıyor mu?" sorusundan geçer. Questie (NPC'ler), Auctionator (müzayede), OpenMap (dikişsiz harita), What's Training? (eğitim listesi) ve oyunun Dungeon Journal'ının işini CraftBuddy yapmaz. Bu rehber iki büyüklükte genişlemeyi anlatır.

| Ne eklemek istiyorsun? | Yol | Dokunulan dosyalar |
|---|---|---|
| Mevcut modüle **yeni bir yetenek** | B. Modülü genişlet | Modül klasörü |
| Tamamen **yeni bir araç** | C. Yeni modül | `Modules/<Ad>/`, TOC, 2 dil dosyası |

---

## B. Mevcut modülü genişletme

- Saf mantık `Logic.lua`'ya (testli), WoW API'si ile konuşan kısım `Module.lua`'ya, görünüm `Page.lua`'ya.
- Yeni bir ayar → modülün kart sayfasında (`CardPage`) `Page.Groups()` içindeki karta bir satır; arama `M:GetSearchGroups()` üzerinden bulur.
- Yeni bir özellik anahtarı → `ns.Services.Features:Register` (veya `RegisterPath`). Genel bakış, ilk kurulum hazır ayarı ve arama otomatik alır.
- Yeni bir hatırlatıcı (toast) → `ns.Services.Reminders:Register`; anahtarı Hatırlatıcılar sayfasında durur, modülün sayfasına `UI.RemindersPage.Link(id)` bağlantı satırı konur; toast'ı `reminder = id` ile göster (sağ tık menüsü onu kapatabilsin).
- Hızlı menüye bir aç/kapa anahtarı → `ns.UI.QuickMenu:AddSwitch({ id, owner, order, labelKey, get, set, isVisible })`; modül kapanınca `RemoveSwitches(owner)` (04 §4.1).
- Ekrana yeni bir çerçeve → `UI.Movable:Attach` ve dosya yüklenirken `UI.Movable:Declare(key, { labelKey, icon, default, size })`; yerleşim modu otomatik taşır.

---

## C. Yeni modül (örnek: "Tamir Hatırlatıcı")

### 1. Dosyalar

```
CraftBuddy/Modules/RepairReminder/
├─ Logic.lua     -- saf: dayanıklılık eşiği hesabı
├─ Module.lua    -- kayıt, olaylar, ayarlar
└─ Page.lua      -- (opsiyonel) ana pencere sayfası
```

TOC'a, `Core\Bootstrap.lua` satırından **önce** ekle:

```toc
Modules\RepairReminder\Logic.lua
Modules\RepairReminder\Module.lua
Modules\RepairReminder\Page.lua
```

### 2. İskelet

```lua
-- Modules/RepairReminder/Module.lua
local ADDON_NAME, ns = ...
local L = ns.L

local M = ns.ModuleManager:Register("RepairReminder", {
  order = 30,
  titleKey = "MODULE_REPAIR_REMINDER_TITLE",
  descKey  = "MODULE_REPAIR_REMINDER_DESC",     -- Ayarlar → Modüller'de görünür
  navKey   = "MODULE_REPAIR_REMINDER_NAV",      -- (opsiyonel) sidebar'daki kısa ad
  icon = 132281,
  navIcon = "gear",                            -- (opsiyonel) sidebar glifi (Theme.TEXTURES); yoksa icon
  group = "utility",                           -- "explore" | "character" | "utility" | "social"
  -- hub = "Screen",                           -- (opsiyonel) ekrana bir şey koyuyorsa: Ekran'ın sekmesi olur
  defaults = { threshold = 25 },
})

function M:OnEnable()
  self:On("UPDATE_INVENTORY_DURABILITY", function() self:Check() end)
  self:On("MERCHANT_SHOW", function() self:Check() end)
end

function M:Check()
  -- Logic.ShouldWarn(...) saf fonksiyonunu çağır, gerekirse uyar
end

-- Ayarlar modülün kendi kart sayfasında (Page.lua, UI.CardPage); arama aynı kartları okur:
-- function Page.Groups() return { { id = "warn", titleKey = "…", rows = {
--   { type = "range", labelKey = "SET_REPAIR_THRESHOLD", min = 5, max = 75, step = 5,
--     get = function() return M.db.threshold end, set = function(v) ns.DB:Set("modules.RepairReminder.threshold", v) end },
-- } } } end
-- function M:GetSearchGroups() return Page.Groups() end

-- (opsiyonel) Genel bakış'ın, hazır ayarın ve aramanın gördüğü anahtar:
-- ns.Services.Features:RegisterPath({ id = "repairreminder.warn", owner = self.name, labelKey = "…", descKey = "…",
--   icon = "hammer", page = self.name }, "modules.RepairReminder.enabledWarn")
-- (opsiyonel) kenar çubuğu rozeti: function M:navBadge() return count > 0 and tostring(count) or nil end
```

Bir uyarıyı toast'la gösteren modül, uyarının anahtarını kendi sayfasına değil Hatırlatıcılar'a kaydeder (S1-B):

```lua
ns.Services.Reminders:Register({ id = "repairreminder.low", owner = self.name, section = "items", order = 50,
  labelKey = "…", descKey = "…", icon = "hammer", channel = "toast",
  get = function() return self.db.warn ~= false end, set = function(on) ns.DB:Set("modules.RepairReminder.warn", on) end })
```

### 3. Kontrol listesi

- [ ] Modül başka bir modülün dosyasına referans vermiyor.
- [ ] Tüm metinler `L` üzerinden (`L.KEY`, `L:F`, `L:P`). Oyun terimleri `L:Term`. **Hem `enUS` hem `trTR`** anahtarları eklendi, `tests/locale_spec.lua` geçiyor.
- [ ] Yeni oyun terimi varsa `11-LOCALIZATION.md` §4 sözlüğüne eklendi.
- [ ] Statik metinler `ns.UI.Text.Set` ile atandı; dinamik içerik `CRAFTBUDDY_LANGUAGE_CHANGED` ile yenileniyor. Dil değişince reload gerekmiyor.
- [ ] Modül hem Türkçe hem İngilizce arayüzde gezildi; taşan metin yok.
- [ ] Uyumluluk kurallarına uyuyor (`12-COMPATIBILITY.md` §2): Blizzard'ın veya başka addonların frame'lerine dokunmuyor, `CraftBuddyTooltip` kullanıyor, başka addon API'lerini varlık kontrolüyle ve `SafeCall` içinde çağırıyor.
- [ ] Renk, font, boşluk sadece `Theme` token'larından.
- [ ] Yeni widget gerekiyorsa `UI/Widgets/` altına genel amaçlı olarak eklendi ve galeriye kondu.
- [ ] `OnDisable` ile her şey temizleniyor (ModuleManager olayları otomatik siler; frame'leri gizle, hızlı menü anahtarlarını `RemoveSwitches` ile sil).
- [ ] Saf mantık için `tests/<modül>_spec.lua` var.
- [ ] `docs/` altına kısa bir spesifikasyon (`NN-FEATURE-<AD>.md`, sıradaki boş numara) ve `08-ROADMAP.md` içine görevler eklendi.
- [ ] Ayarlar → Modüller'den kapatınca sidebar'dan (veya hub'ın sekmelerinden), hızlı menüden, Genel bakış'tan ve Hatırlatıcılar'dan kayboluyor (kayıtlar `owner` ile silinir).
- [ ] Kart sayfası varsa `M:GetSearchGroups()` `Page.Groups()`'u döndürüyor; özellik kartı ve bölümler `25-UI-REDESIGN.md` §4'e uyuyor; başka addon aynı işi yapıyorsa `SettingRows.OtherAddons` uyarı bandı var.

## Grup başlıkları

Sidebar, modülleri `group` alanına göre başlıklar altında toplar. Mevcut gruplar:

| group | TR | EN |
|---|---|---|
| `explore` | KEŞİF | EXPLORE |
| `character` | KARAKTER | CHARACTER |
| `utility` | ARAÇLAR | UTILITY |
| `social` | SOSYAL | SOCIAL |

Yeni grup gerekiyorsa `Core/ModuleManager.lua` içindeki `GROUP_ORDER` listesine ve dil dosyalarına eklenir. Boş grup çizilmez.

## Hub'lar

Birden çok küçük sayfa tek bir kenar öğesinde sekme olarak toplanabilir (`UI/Shell/Hubs.lua`, ADR-046). Bugün iki hub var: `Screen` (Ekran: Bilgi çubuğu, Tehdit, Hasar sayıları, Oyun çubukları) ve `Reminders` (Hatırlatıcılar: Bildirimler, Bufflar). Modül `hub = "<id>"` derse sayfası o hub'ın sekmesi olur (modül sırasıyla, etiket `navKey`); kapatılınca sekme gider, hub'ın sekmesi kalmazsa hub da gider. Yeni bir hub `UI.Hubs:Register(id, { navKey, navIcon, group, order, titleKey, subtitleKey, action })` ile, çekirdek bir sekme `UI.Hubs:AddTab(hubId, { id, labelKey, order, create, onShow, onHide })` ile eklenir.

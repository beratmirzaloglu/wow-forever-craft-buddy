---
name: wow-forever-api
description: WoW Forever (interface 16001, Mainline-based API) addon Lua reference and gotchas, including rules for staying compatible with other addons (Questie, TomTom, ElvUI, minimap/button addons, LibDBIcon, LibDataBroker). Use whenever writing or reviewing any Lua/XML for the CraftBuddy addon, calling a WoW API or another addon's API, handling events, map positions, menus, ScrollBox, waypoints, tooltips, SavedVariables, or secret values. Türkçe: Forever API, WoW addon Lua kodu, diğer addonlarla uyumluluk.
---

# WoW Forever API: CraftBuddy için çalışma rehberi

Forever, 2004 dünyasını **Mainline (retail 12.x) UI mimarisiyle** çalıştırır. Classic Era (1.15) kalıpları geçerli değildir.
Gerçekler ve doğrulama durumu: `docs/01-TARGET-CLIENT.md`. Bir API'nin varlığından emin değilsen doğrulama tablosuna bak. Orada `?` ise `Compat` üzerinden yokla.

## Lua ortamı

- Lua 5.1: `goto`, `//`, `&`, `|`, `~`, `_ENV`, `require`, `dofile`, `loadfile`, `io`, `os` **yok**. Bit işlemleri: `bit.band`, `bit.bor`.
- Dosya başı her zaman: `local ADDON_NAME, ns = ...`
- Yükleme sırası TOC sırasıdır. Bir dosya, kendisinden sonra yüklenen bir dosyanın tablosunu yükleme anında kullanamaz (fonksiyon içinde kullanabilir).
- Sık kullanılan global'leri dosya başında yerelleştir: `local C_Map, C_Timer, math_sqrt = C_Map, C_Timer, math.sqrt`

## Kaldırılan → kullanılacak

| Kullanma | Kullan |
|---|---|
| `GetSpellInfo(id)` | `C_Spell.GetSpellInfo(id)` → `{ name, iconID, … }` veya `nil`. Sadece isim: `C_Spell.GetSpellName(id)`. İkon: `C_Spell.GetSpellTexture(id)` |
| `GetItemInfo(id)` | `C_Item.GetItemInfo(id)` (önbellekte yoksa `nil`). Sınıf bilgisi için **`C_Item.GetItemInfoInstant(id)`** (önbellek gerektirmez). Global `GetItemInfo` 70374'te hâlâ var ama kullanılmaz |
| `GetNumSkillLines` / `GetSkillLineInfo` | Yok. Silah bilgisi: `Compat.IsSpellKnown(spellID)`. Silah değeri: `C_SkillInfo.GetSkillLineInfoByID(skillLineID)` → `{ name, rank, maxRank, … }` veya `nil` (V14 ✓) |
| `IsSpellKnown(id)` (silah becerisi) | Silah becerileri için `false` döner (V13). `IsPlayerSpell` / `C_SpellBook.IsSpellKnown` doğru; `Compat.IsSpellKnown` kullan |
| `GetMerchantItemInfo(i)` | Yok. `C_MerchantFrame.GetItemInfo(i)`; eşya ID'si için `GetMerchantItemID(i)` |
| `GetAddOnMetadata` | `C_AddOns.GetAddOnMetadata(name, field)` |
| `IsAddOnLoaded` | `C_AddOns.IsAddOnLoaded(name)` |
| `UIDropDownMenu_*` | `MenuUtil.CreateContextMenu`, `Menu.ModifyMenu`, `WowStyle1DropdownTemplate` |
| `FauxScrollFrame` | `ScrollBox` + `DataProvider` |
| `InterfaceOptions_AddCategory` | `Settings.RegisterCanvasLayoutCategory` + `Settings.RegisterAddOnCategory` |
| `CombatLogGetCurrentEventInfo` | Kullanılamıyor. CraftBuddy'nin ihtiyacı yok |

**Asla çağırma:** `C_SuperTrack.SetSuperTrackedUserWaypoint`, `ChatFrame_OpenChat`, `ChatEdit_ActivateChat` (Forever'da sorun bildirilmiş). `Secure*Template` kullanma (ADR-010). Tek istisna: yemi takan `CraftBuddyLureButton` (`SecureActionButtonTemplate`, snippet'siz, ADR-067); yenisini eklemeden önce ADR yaz.

## Secret values

Savaşta ve kısıtlı bağlamlarda bazı değerler "gizli" döner: `type()` normal görünür ama karşılaştırma, aritmetik, string birleştirme **hata verir**.

```lua
-- Her zaman Compat üzerinden:
local guid = UnitGUID("npc")
if Compat.IsSecret(guid) then return end      -- Compat.IsSecret = issecretvalue or function() return false end
```

- Riskli: `UnitHealth`, `UnitName`, `UnitGUID`, `UnitExists`, `UnitCanAttack`, aura ve cooldown verileri.
- `pcall` secret value hatalarını her zaman güvenli yakalamaz. Önce kontrol et, sonra kullan.
- **Savaşta auralar (P30-7, V129):** oyuncunun auraları savaşta okunamayabilir; o zaman son okunan durum tutulur ve oyuncunun kendi `UNIT_SPELLCAST_SUCCEEDED("player", _, spellID)` olayıyla düzeltilir (spellID secret ise yok sayılır). Dinleyici sadece gerektiğinde kayıtlıdır (`Modules/Skills/Module.lua`, `Logic.Settle`).
- **Takip yetenekleri (V11, V128):** `C_Minimap.GetTrackingInfo(i)` tablo döner; Find Herbs gibi büyüler `type = "spell"`, `spellID`, `active` taşır (`Compat.GetTrackingSpells`). Değişince `MINIMAP_UPDATE_TRACKING`. CraftBuddy takip menüsüne bir şey eklemez, sadece okur.

## Yoklama kalıbı (`Core/Compat.lua`)

```lua
local function resolve(path)            -- "C_Map.SetUserWaypoint" → fonksiyon veya nil
  local t = _G
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return t
end

Compat.has = {
  MenuModify        = resolve("Menu.ModifyMenu") ~= nil,
  MinimapViewRadius = resolve("C_Minimap.GetViewRadius") ~= nil,
  UserWaypoint      = resolve("C_Map.SetUserWaypoint") ~= nil,
  -- …
}

function Compat.IsSpellKnown(id)
  if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
  if IsPlayerSpell then return IsPlayerSpell(id) end
  if IsSpellKnown then return IsSpellKnown(id) end
  return false
end
```

Yeni bir API kullanacaksan önce `Compat`'a ekle, `/craftbuddy debug compat` çıktısına koy.

## Konum ve harita

```lua
local mapID = C_Map.GetBestMapForUnit("player")                 -- zindanda nil olabilir
local pos   = mapID and C_Map.GetPlayerMapPosition(mapID, "player")  -- Vector2DMixin veya nil
if pos then local x, y = pos:GetXY() end                        -- 0–1

-- Map koordinatından dünya koordinatına (yard):
local continentID, world = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
local wx, wy = world:GetXY()                                    -- +wx = kuzey, +wy = batı (V05 ✓)

local facing = GetPlayerFacing()                                -- radyan, 0 = kuzey, saat yönünün tersine; zindanda nil
local radius = C_Minimap.GetViewRadius()                        -- yard (V07)
local info   = C_Map.GetMapInfo(mapID)                          -- { name, mapType, parentMapID }
```

- Mesafe yalnızca aynı `continentID` içinde anlamlıdır.
- Map → dünya dönüşümünü önbellekle; her frame çağırma.

## Waypoint

```lua
if C_Map.CanSetUserWaypointOnMap(mapID) then
  C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x, y))   -- x,y 0–1
end
C_Map.ClearUserWaypoint()
-- TomTom: TomTom:AddWaypoint(mapID, x, y, { title = "…", persistent = false, minimap = true, world = true, crazy = true })
```

## Menü API'si (11.0+ sistemi)

```lua
-- CraftBuddy sadece kendi bağlam menülerini açar (3.0, ADR-060: Blizzard'ın menülerine öğe eklenmez):
MenuUtil.CreateContextMenu(ownerFrame, function(owner, root)
  root:CreateTitle("CraftBuddy")
  root:CreateCheckbox(label, isSelectedFn, function() toggle(); return MenuResponse.Refresh end) -- açık kalır
  root:CreateButton("Waypoint", fn)
end)
-- Satırlara CraftBuddy fontu: ns.UI.QuickMenu.Styled(desc) (aşağıdaki ADR-014 kuralı).
```

- Açık menünün tag'ini öğrenmek için menü açıkken: `/run Menu.PrintOpenMenuTags()` (V09).
- **Menü satırında font (ADR-014):** satır FontString'leri Blizzard'ın Compositor'ından gelir ve **`SetFont` sessizce yutulur** (hata yok, etki yok). Kendi öğene initializer ekle, `SetFontObject` kullan, sonra metni yeniden sığdır:
  ```lua
  desc:AddInitializer(function(button)
    local fs = button.fontString
    if fs then fs:SetFontObject(CraftBuddyFontBody); fs:SetTextToFit(fs:GetText()) end
  end)
  ```
  Compositor'lı frame'lerde `CreateTexture`/`CreateFontString` da engellidir; gerekirse `frame:AttachTexture()` / `frame:AttachFontString()`. Blizzard öğelerine ve root'a initializer ekleme, `DisableCompositor()` çağırma.
- İkon için label'a texture markup ekle: `CreateTextureMarkup(icon, 64, 64, 16, 16, 0.07, 0.93, 0.07, 0.93) .. " " .. text`.

## ScrollBox listesi

```lua
local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
local scrollBar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
local view = CreateScrollBoxListLinearView()
view:SetElementInitializer("Frame", function(row, data) bindRow(row, data) end)
view:SetElementExtent(44)                                     -- satır yüksekliği
ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
local provider = CreateDataProvider(items)
scrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
```

Satır frame'leri görünüm tarafından havuzlanır. `Bind` her çağrıda tüm alanları yeniden ayarlamalı (önceki veriden kalıntı olmamalı).

## Olaylar

- Tek frame, tek `OnEvent`, tablo dağıtımı. Oyuncu olayları: `frame:RegisterUnitEvent("UNIT_…", "player")`.
- SavedVariables **`ADDON_LOADED` (arg1 == "CraftBuddy")** içinde hazırdır. Daha önce okuma.
- Oyun verisi (class, konum, spell'ler) `PLAYER_LOGIN` / `PLAYER_ENTERING_WORLD` sonrası güvenilirdir.
- Faydalı olaylar: `ZONE_CHANGED`, `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED_INDOORS`, `PLAYER_LEVEL_UP`, `SPELLS_CHANGED`, `PLAYER_MONEY`, `MERCHANT_SHOW`, `TRAINER_SHOW`, `GOSSIP_SHOW`, `PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, `PLAYER_REGEN_DISABLED/ENABLED`, `PLAYER_STARTED_MOVING/STOPPED_MOVING`, `MINIMAP_UPDATE_ZOOM`.
- Olay adı Forever'da var mı emin değilsen `pcall(frame.RegisterEvent, frame, name)` ile kaydet; başarısızsa yok say. **Kaydı silmek de korunmalı:** Forever bilmediği bir olayın `UnregisterEvent`'inde de hata verir (`TRADE_SKILL_UPDATE` yok; 3.4.3). Her ikisi `ns.Events` içinde zaten korunuyor: olaylar sadece `ns.Events:On` ile.

## NPC kimliği

```lua
local guid = UnitGUID("npc")                                    -- "Creature-0-XXXX-X-XXX-<npcID>-<spawnUID>"
if guid and not Compat.IsSecret(guid) then
  local unitType, _, _, _, _, npcID = strsplit("-", guid)
  if unitType == "Creature" then npcID = tonumber(npcID) end
end
```

## Texture ve font

- Özel texture'lar: 32-bit TGA, kenarlar 2'nin kuvveti. Yol: `Interface\\AddOns\\CraftBuddy\\Media\\Textures\\name` (uzantısız).
- Yuvarlak köşe: `tex:SetTextureSliceMargins(8, 8, 8, 8); tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)` (V18).
- Döndürme: `tex:SetRotation(radians)` (merkez etrafında).
- Font: `fs:SetFont("Interface\\AddOns\\CraftBuddy\\Media\\Fonts\\Inter-SemiBold.ttf", 13, "")`. Font objeleri `CreateFont("CraftBuddyFontHeading")` ile bir kez oluşturulur.
- **Türkçe glif uyarısı (V27, ADR-014):** `Fonts\\FRIZQT__.TTF` ve onu kullanan `GameFont*` objeleri `ğ ş İ` çizmez. CraftBuddy metni için asla `GameFont*` kullanma; yedek font `Fonts\\ARIALN.TTF`. Blizzard'ın paylaşılan font objelerini değiştirme, sadece kendi FontString'lerinin fontunu ayarla. Blizzard menüsündeki kendi satırların için yukarıdaki "Menü satırında font" kalıbı.
- 1 px çizgiler için `PixelUtil.SetHeight(line, 1)` / `PixelUtil.SetPoint`.

## Hata ayıklama komutları (oyun içi)

| Komut | Ne işe yarar |
|---|---|
| `/dump select(4, GetBuildInfo())` | Interface numarası |
| `/dump C_Map.GetBestMapForUnit("player")` | Mevcut uiMapID |
| `/fstack` | Fare altındaki frame'ler |
| `/etrace` | Canlı olay izleyici |
| `/tinspect <tablo>` | Tablo gezgini |
| `/run Menu.PrintOpenMenuTags()` | Açık menünün tag'i |
| `/console scriptErrors 1` | Lua hatalarını göster |
| `/console taintLog 1` | Taint kaydı (`Logs/taint.log`) |

## Diğer addonlarla uyumluluk

Tam kurallar: `docs/12-COMPATIBILITY.md`. Kod yazarken kısa liste:

- **Başka addonun API'si:** önce `C_AddOns.IsAddOnLoaded("X")`, sonra fonksiyonun varlığı (`type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function"`), sonra `ns.Util.SafeCall`. Hepsi `Core/Integrations.lua` kaydı üzerinden.
- **Kütüphane:** `local LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)`. İkinci argüman `true` (silent): yoksa hata değil `nil`. Kütüphane gömme.
- **Tespit zamanı:** `PLAYER_LOGIN` sonrası (tüm addonlar yüklendi) + sonradan yüklenenler için `ADDON_LOADED`. Dosya yüklenirken başka addona bakma.
- **Tooltip:** `CraftBuddyTooltip` (kendi `GameTooltipTemplate` örneği). Ortak `GameTooltip`'e satır ekleme, `GameTooltip`'in script'lerini değiştirme.
- **Minimap:** waypoint pin'i tek isimsiz katman frame'inde. `Minimap`'in boyutuna, şekline, ebeveynine dokunma; `GetMinimapShape` varsa kullan.
- **Menü:** sadece `Menu.ModifyMenu` ile ekle. Başkalarının öğelerini silme, sıralama.
- **Global:** sadece `CraftBuddy*` önekli isimler. `SlashCmdList` içinde başka komutu ezme; kısa takma adı sadece boşsa kaydet.
- **CVar ve kısayol:** CVar'ları sadece oku. Varsayılan tuş atama.
- **Satıcı/eğitmen olayları:** sadece oku, `C_Timer.After(0.3, …)` ile ertele; alım, satım, tamir çağırma.
- **Güvenli mod:** her kanca ve entegrasyon `ns.Integrations:IsSafeMode()` kontrolüne uyar.

## Kaçınılacak hatalar

- Blizzard frame metodunu üzerine yazmak (`Minimap.SomeMethod = …`) → taint. `hooksecurefunc` kullan.
- `OnUpdate`'i sürekli açık bırakmak → sadece pin veya görünür frame varken çalıştır.
- Her yenilemede `CreateFrame` → havuz kullan.
- Global isimli frame'ler → sadece gerekirse ve `CraftBuddy` ön ekiyle (`CraftBuddyMainFrame`, ESC desteği için gerekli).
- `string.upper` ile Türkçe → `ns.Util.Upper` (dile göre doğru dönüşüm).

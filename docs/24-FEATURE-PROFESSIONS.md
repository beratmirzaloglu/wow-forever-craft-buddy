# 23 · Modül: Meslekler (`Modules/Professions`)

> **Durum:** Yapıldı, oyunda denenecek (P20, bkz. `08-ROADMAP.md`). Karar: ADR-041. Doğrulanacak: `01-TARGET-CLIENT.md` V82–V86. Deri yüzülebilir ceset: P31, ADR-065, V130–V132. Yemi tuşla takma, fare tuşu, beceri rehberinin kapanması: P33, ADR-067, V134–V135.

## Amaç

Kullanıcının isteği (2026-10-26): balıkçılık için **tek tuşla balık tutma**, **ses güçlendirici** ve **toplama oturumu** (sayaç, yakalanan sayısı, kazanılan para, geçmiş). Oturum sadece balıkçılık için değil, madencilik, bitki toplama ve deri yüzme için de çalışır. Meslekler için ileride gelecek özellikler de bu modüle girer (§Sonra).

Sidebar'a yeni sayfa: **Meslekler** (`ARAÇLAR`, `fish` glifi).

## Kullanıcı hikayeleri

- **S61.** Bir tuşa (ör. F) basınca olta atılsın; balık sesini duyunca aynı tuşa basınca balık çekilsin. Fareyle şamandırayı aramayayım.
- **S62.** Balık tutarken şamandıranın sesi daha yüksek, müzik ve ortam sesleri kısık olsun; bırakınca seslerim eski haline dönsün.
- **S63.** Bir oturum başlatayım: ekranda süre, yakaladığım sayısı, eşyalar ve kazandığım tahmini para (Auctionator fiyatıyla) görünsün; saatlik hız da olsun.
- **S64.** Aynı oturumu madencilik, bitki toplama ve deri yüzme için de açayım.
- **S65.** Eski oturumlarımı (ne zaman, ne kadar sürdü, ne topladım, ne kazandım) göreyim.
- **S66.** (P33, 2026-11-10) Balık tuşu oltada yem yoksa önce yemi taksın; yem bitince ya da süresi dolunca yine taksın.
- **S67.** (P33) Balık tuşuna farenin yan tuşunu (ya da orta tuşu) atayabileyim.
- **S68.** (P35, 2026-11-11) Beceri rehberinin üstündeki sekmelerden sadece turuncu, sarı ya da yeşil tarifleri, en ucuzu önce, göreyim.
- **S69.** (P35) Pawn, ForeverGear (ya da CraftBuddy'nin Ekipman modülü) hangi meslek eşyasını benim için yükseltme sayıyorsa rehberde bir sekmede ve ok işaretiyle göreyim; hangisinin sözüne bakılacağını ayarlardan seçeyim.

## Tek tuşla balık tutma (`Fishing.lua`)

**Nasıl çalışır:** Oyun, addonların büyü yapmasına sadece gerçek bir tuş basışıyla izin verir. CraftBuddy tuşu kendisi basmaz, bir şey otomatik yapmaz; her atış ve her çekiş oyuncunun tuşa basmasıdır. Isırmayı oyuncu dinler.

1. Oyuncu tuşu seçer: Meslekler → `Tuş ata` → tuşa ya da fare tuşuna bas (Esc vazgeçer). Tuş **CraftBuddy'nin ayarında** durur (`modules.Professions.oneKey.key`); **oyuncunun tuş atamalarına yazılmaz** (P38, ADR-070): tuşta bir yetenek varsa yerinde kalır. Ayrıca Key Bindings → AddOns → CraftBuddy → `Tek tuşla balık tut` ile oyunun atamalarında CraftBuddy'ye ayrılan tuşlar da balık tutar (`Logic.FishingKeys`: önce CraftBuddy'nin tuşu, sonra `CRAFTBUDDY_FISHING`'e bağlı tuşlar). Varsayılan tuş yok.
   - **Sadece olta eldeyken (P38, kullanıcı raporu 2026-11-11: "atadığım tuş bir yeteneğe atalıysa o yeteneğin bindini siliyor"):** override'lar yalnızca ana elde olta varken konur (`Logic.KeyMode`, `pole`; `PLAYER_EQUIPMENT_CHANGED`, yuva 16). Olta yokken, savaşta ve kapalıyken override yok: tuş oyuncunun atadığı işi (aksiyon çubuğundaki yetenek) yapar. Olta takılınca tuş balık tutar, silah takılınca yeteneğe döner. Kanal sürerken (`reel`) olta okuması aranmaz.
   - **Eski sürümden kalan tuş:** 3.7.0 ve öncesi `Tuş ata`'da `SetBinding` + `SaveBindings` ile tuşu `CRAFTBUDDY_FISHING`'e bağlıyordu; tuştaki yetenek atamadan düşüyordu. İlk açılışta (`oneKey.adopted` yokken) `CRAFTBUDDY_FISHING`'e bağlı ilk tuş CraftBuddy'nin ayarına alınır ve sohbette bir kez yazılır: tuştaki yeteneği yeniden ata, tuş ikisini de yapar. CraftBuddy eski yeteneği bilmediği için kendisi geri koyamaz.
   - **Tuşu kaldır:** sadece CraftBuddy'nin ayarını siler. Oyunun atamalarında `CRAFTBUDDY_FISHING`'e bağlı tuşlar oyuncunundur, kalır (sohbet adlarını söyler). CraftBuddy hiçbir tuş atamasını yazmaz ya da silmez (`Compat.BindKey` kaldırıldı).
   - **Fare tuşu (P33):** yakalama penceresi ekranı kaplar (`FULLSCREEN_DIALOG`, görünmez) ve klavyeyle birlikte fare tıklamasını da dinler (`OnMouseDown`): orta tuş `BUTTON3`, yan tuşlar `BUTTON4` … `BUTTON31` (`Logic.MouseKey`), basılı Shift/Ctrl/Alt ile (`SHIFT-BUTTON4`). Sol ve sağ tık bağlanmaz, vazgeçer (kamera ve hedef seçimi onlarda kalır). Tekerlek dinlenmez, sayfa kaymaya devam eder. Fare tuşu bağlamaları oyunda sadece imleç dünyanın üstündeyken çalışır (oyunun kuralı).
2. Tuş **olta atar:** CraftBuddy o tuşa bir **override binding** koyar: `SetOverrideBindingSpell(sahip, false, tuş, "Fishing")` (istemcinin dilindeki ad). Secure template yok (ADR-010 geçerli).
3. Olta suya düşünce (`UNIT_SPELLCAST_CHANNEL_START`, balıkçılık kanalı) aynı tuş **`INTERACTTARGET`** olur (`SetOverrideBinding(sahip, true, tuş, "INTERACTTARGET")`): oyunun kendi etkileşim tuşu, şamandırayı yumuşak hedefle (soft target) bulur.
4. Kanal bitince (balık çekildi, kaçtı, oyuncu hareket etti) tuş tekrar olta atar.

**Yumuşak hedef (soft interact):** şamandırayı etkileşim tuşunun bulması için sadece kanal sürerken şu CVar'lar `Services/CVarGuard` ile geçici olarak açılır, kanal bitince eski değerlerine döner (ADR-041): `SoftTargetInteract = 3`, `SoftTargetInteractArc = 2`, `SoftTargetInteractRange = 50`, `SoftTargetInteractRangeIsHard = 0`, `SoftTargetIconInteract = 1` (şamandıranın üstünde kanca ikonu). İstemcide olmayan CVar atlanır. Değerler ForeverOneKeyFishing'in Forever'da denediği değerler.

**Kurallar:**

- Override binding'ler savaşta değiştirilemez. Savaş başlarken (`PLAYER_REGEN_DISABLED`, kilit daha başlamamışken) CraftBuddy tuşu bırakır: savaşta tuş oyuncunun atadığı işi (yeteneği) yapar; `CRAFTBUDDY_FISHING`'e bağlı bir tuşsa hiçbir şey yapmaz. Savaş bitince tuş geri gelir. Kilit erken başlarsa iş savaş sonuna bekler.
- CraftBuddy sadece kendi tuşuna (ayar) ve kendi bağlamasının (`CRAFTBUDDY_FISHING`) tuşlarına override koyar, başka tuşa dokunmaz. Atamalar değişince (`UPDATE_BINDINGS`) yeniden okunur. Olta yokken `CRAFTBUDDY_FISHING`'e bağlı tuşa basınca sohbet: "Ana eline bir olta tak".
- Balıkçılık bilinmiyorsa (`Compat.FindFishingSpell` boş) override yok; tuşa basınca sohbet satırı: "Önce balıkçılığı öğren".
- Kapalıyken, güvenli modda, modül kapalıyken hiçbir override yok; `ClearOverrideBindings`.
- Şamandıra uzağa düşüp bulunamazsa: oyuncu bir adım atar (kanal biter), tuş tekrar atar. İstemcinin soft target menzili sınırlı olabilir (V83).
- Balıkçılık büyüsü: kitaptaki ad; ID'ler `7620, 7731, 7732, 18248, 33095, 51294, 88868, 131474` sırayla (bilinen en yüksek). Kanal, ID kümesiyle ya da adla tanınır (`Logic.IsFishingCast`).

## Yemi tuşla takma (`Fishing.lua`, P33, ADR-067)

Kullanıcının isteği (2026-11-10): balık tutarken yemi otomatik taksın. Addon kodu eşyayı oltaya kullanamaz (korumalı eylem); her takış yine oyuncunun tuş basışıdır, ama ayrı bir tıklama gerekmez: **balık tuşu** takar.

- Ayar: Meslekler → Tek tuşla balık → `Önce yemi tak` (`oneKey.lure`, varsayılan **kapalı**, ADR-044). Sadece tek tuşla balığın tuşu bağlıyken çalışır.
- Oltada yem yokken (ana elde olta, `GetWeaponEnchantInfo` ana elde büyü yok, V87) ve çantada kullanabildiğin bir yem varken tuşun modu `lure` olur: tuş, CraftBuddy'nin **tek secure düğmesine** tıklar (`SetOverrideBindingClick(sahip, false, tuş, "CraftBuddyLureButton")`). Düğme oyunun kendi eylem düğmesi (`SecureActionButtonTemplate`, `type = item`, `item = item:<yem>`, `target-slot = 16`): yemi kullanır ve hedef isteyince ana eldeki oltaya takar. ADR-010'un tek istisnası (ADR-067): snippet ve secure handler yok, öznitelikler sadece savaş dışında yazılır.
- **Hangi yem (`Logic.LureToApply`):** en güçlüsü (`Logic.LURES` sırası), istemci kullanılabilir diyorsa (`C_Item.IsUsableItem`: becerin yetmiyorsa kırmızı) ve tuş onu atlamadıysa.
- **Sonra:** basış oyuncunun basışı sayılır (oyunun `ActionButtonUseKeyDown` ayarının seçtiği kenar: basınca ya da bırakınca). Tuş hemen tekrar olta atar. Yem `Logic.LURE_WAIT` (10 sn, yemin kendi büyüsü dahil) içinde oltada görünürse tamam (`UNIT_INVENTORY_CHANGED`); görünmezse tuş onu bir kez daha dener, `Logic.LURE_TRIES` (2) basıştan sonra **atlar** ve sohbete yazar: `Nightcrawlers oltana takılmadı; “Önce yemi tak”ı kapatıp açana kadar balık tuşu onu atlıyor.` Sıradaki yeme geçer; hiçbiri kalmazsa tuş sadece atar. Böylece takılamayan bir yem tuşu hiçbir zaman kilitlemez.
- **Ne zaman yeniden:** yemin süresi dolunca ya da çanta/el değişince (`UNIT_INVENTORY_CHANGED`, `BAG_UPDATE_DELAYED`, `PLAYER_EQUIPMENT_CHANGED`; sadece ayar açık ve tuş bağlıyken dinlenir) ve her kanal bitiminde (her yakalamadan sonra) bakılır. Olta sudayken yem biterse, kanal bitince tuş önce yemi takar.
- Savaşta ve güvenli modda tuşun bütün override'ları gider (tek tuşla balığın kuralı); oltada yem bilgisi gizliyse (secret) yem takılmaz.
- Düğme ilk takışta, savaş dışında kurulur. İstemci kuramazsa (şablon yok) tuş sadece atar ve kartta `Yemi takmak senin tıklaman` satırı.
- `/craftbuddy debug fishing`: `Tuşla yem: evet · sıradaki: Nightcrawlers · oltada yem: hayır · atlanan: yok · tuşa basınca çalışır: evet` (V134).
- Benzer addonlar (One-Key Fishing, FishingForever) aynı yolu kullanıyor: secure eylem düğmesi, `type = item` ve `target-slot = 16` ya da `/use item:… /use 16` makrosu.

## Ses güçlendirici (`Fishing.lua`)

Varsayılan **kapalı** (ADR-044; Meslekler → `Ses güçlendirici` kartının anahtarı). Açıksa balıkçılık kanalı başlayınca (CraftBuddy tuşuyla ya da eylem çubuğundan, fark etmez) `CVarGuard` ile:

| CVar | Değer |
|---|---|
| `Sound_EnableAllSound`, `Sound_EnableSFX` | `1` |
| `Sound_MasterVolume` | ayar: `Balık tutarken ses` (%30–100, varsayılan %100) |
| `Sound_SFXVolume` | `1` (şamandıranın sesi efekt sesidir) |
| `Sound_MusicVolume`, `Sound_AmbienceVolume`, `Sound_DialogVolume` | `0` (ayar: `Müziği ve ortamı kıs`, varsayılan açık) |
| `Sound_EnablePetSounds`, `Sound_EnableEmoteSounds`, `Sound_EnableErrorSpeech` | `0` (aynı ayar): efekt sesi tam açıkken şamandıranın sesini bastıran evcil hayvan, emote ve "yapamam" sesleri |
| `Sound_EnableSoundWhenGameIsInBG` | `1` (ayar: `Arka planda da duy`, varsayılan açık) |

- Son kanal bittikten **20 sn** sonra (`Logic.SOUND_LINGER`) her şey eski haline döner; arada yeni atış süreyi yeniler, böylece atışlar arasında müzik gidip gelmez.
- Ana ele olta olmayan bir şey (silah) takılınca beklemeden hemen döner (kullanıcı isteği 2026-11-21; `PLAYER_EQUIPMENT_CHANGED`, ana el yuvası).
- Kapatınca, modül kapanınca, güvenli modda, çıkışta ve `/reload`'da hemen geri döner.
- Varsayılan **açık** (kullanıcı onayı, 2026-10-26; ADR-041): sadece balık tutarken çalışır ve her zaman geri döner. Angler, Simply Fishing, HazeFishingMate ve FishButton da aynı yolu kullanıyor: efekt sesi tam, müzik ve ortam kapalı, arka planda ses açık.

## Nerede tutulur (`Where.lua`, `Page.lua`, P21-3, ADR-042)

Meslekler sayfasında **Nerede tutulur** kartı:

```
┌ NEREDE TUTULUR ─────────────────────────────────────────────┐
│ Burada · Elwynn Forest: beceri 1 · kaçırmadan 25 · Raw Brilliant Smallfish %59, … │
│ [🔍 Balık ara…                                              ] │
│ Oily Blackmouth                                               │
│ [🐟] Oily Blackmouth School · Westfall   beceri 1 · kaçırmadan 75 · %85 · 340 yd [⌖] │
│ [🗺] Longshore · Westfall                beceri 1 · kaçırmadan 75 · %15 · 520 yd [⌖] │
│ …                                       (en fazla 8; becerin yetmeyenler soluk, sonda) │
│ Kaynak: CMaNGOS classic-db (yama 1.12)                        │
└─────────────────────────────────────────────────────────────┘
```

- **Burada:** oyuncunun haritasındaki alanların en düşük tabanlısı: beceri aralığı ve en olası üç balık (%1 ve üstü).
- **Arama:** eşya adının içinde geçen (başında geçen önce), en fazla 6 öneri; adlar istemciden, önbellekte yoksa verinin İngilizce adı.
- **Sonuç satırları:** açık su (alan) ve havuz (o haritadaki sürü). Sıra: becerinin yettiği önce, sonra yakın (aynı kıta, yard), sonra şans. Satırın tooltip'inde yer, beceri, tutuş başına şans, mesafe ya da "becerin yetmiyor".
- **⌖ (waypoint):** havuz satırında o haritadaki en yakın havuz noktası; alan satırında o haritadaki en yakın havuz noktası (su), yoksa haritanın ortası. Uzak hedefte adım adım rota (P17).
- Beceri kuralı (CMaNGOS): taban becerinin altında balık tutulmaz; şans `beceri − taban + 5`, `taban + 95`'te hiç kaçmaz. Yem bonusu beceriye eklenir.
- Veri: `CraftBuddy/Data/Fishing/Generated.lua` (`ns.Data.LoadFishing`, ilk kullanımda): 135 alan, 14 havuz türü, 1457 nokta, 128 eşya. Üretim: `build-cmangos-fishing.lua` → `cmangos/fishing.lua` → `build-fishing.lua --questiedb <QuestieDB>`.

## Seviye atla (`FishLevel.lua`, kullanıcı isteği 0.2.0-test.9; 2026-11-21 yenilendi)

- **Sunucunun kuralı (CMaNGOS mangos-classic, `GameObject::Use`, `Player::UpdateFishingSkill`):** oltaya gelen balık, toplam beceri (rütbe + yem + olta + ekipman) suyun tabanına **en az eşitse** ve d100 ≤ `beceri − taban + 5` ise tutulur; taban + 95'ten itibaren hiç kaçmaz. Puan saf rütbeden gelir, suya bağlı değildir: 75'e kadar her yakalama, sonra yaklaşık her `rütbe / 44` yakalamada bir (300'den sonra `rütbe / 31`; CMaNGOS'un perakende eğrisi tahmini). Kaçan balık puan vermez (ihtiyatlı kabul; CMaNGOS kaçışta da adım sayıyor, sıralamayı değiştirmez).
- **Sonuç:** balık kaçmayan her su aynı hızda kasar; en hızlısı **en yakın temiz su**. `Logic.LevelWaters`: önce temiz sular en yakından (`LEVEL_NEAR` = 400 yarda içinde eşit sayılır, o zaman tabanı yüksek, yani balığı iyi olan önce), sonra en çok tutan sular. Taban becerinin üstündeyse su listelenmez (eskiden formül %1–4 diyordu). Mesafe, haritanın oyuncuya en yakın balık sürüsü noktasına (yoksa haritanın ortasına) dünya yardası; satıra tık o noktaya yol işareti koyar.
- **Yem (kullanıcı isteği 2026-11-21):** `Yem: Yok · +25 · +50 · +75 · +100` (`fishLevel.lure`; varsayılan `"auto"`: çantadaki en güçlü yem, `Logic.BestLure`). Yem yakalama becerisine eklenir; sadece yemle temiz olan su `Yemle hiç balık kaçmaz` der. Altta `Balıkçılık 194 + yem 75 = 269`; olta ve ekipman bonusu henüz sayılmıyor (istemcinin bonus değeri Forever'da doğrulanmadı).
- Altında: `194 becerisinde yaklaşık 4 yakalama bir puan verir.` (`Logic.FishingCatchesPerPoint`) ve daha iyi suların temizlendiği beceri (yemle: hangi rütbede).
- **Veri:** taban değerleri CMaNGOS `skill_fishing_base_level` ile birebir (2026-11-21 karşılaştırıldı, 57 bölge). Forever'ın kendi bölgeleri (Riverglades, Zephras Isle …) CMaNGOS'ta olmadığı için listede yok.
- Test: `tests/gathering_spec.lua` "Fishing: where to level", `tests/fishcook_spec.lua` "Level up".

## Beceri rehberi (`Guide.lua`, P21-4a, ADR-043)

Meslek penceresi açıkken (`TRADE_SKILL_SHOW` … `TRADE_SKILL_CLOSE`) yanında küçük bir CraftBuddy penceresi:

```
┌ CraftBuddy · En ucuz beceri ───────── 60/75 ┐
│ [◆] Rough Blasting Powder    puanı 13c  │  ad tarifin renginde (turuncu, sarı, yeşil)
│ [◆] Handful of Copper Bolts  puanı 40c  │
└─────────────────────────────────────────┘
```

- **Tarifler:** istemcinin meslek penceresinden, bilinenler (Mainline `C_TradeSkillUI` ya da eski `GetTradeSkillInfo`, hangisi varsa; V89). Gri tarifler ve malzemesizler yok.
- **Puan olasılığı** (`Logic.SKILLUP_CHANCE`): turuncu 1, sarı 0,75, yeşil 0,25, gri 0. İstemci sadece rengi söylüyor, aralıktaki yeri değil: sarı ve yeşilin ortası alınır.
- **Maliyet:** yapım başına malzeme, Toplama oturumunun `Değer` ayarıyla (Auctionator ya da satıcı fiyatı); `puan başına = maliyet / olasılık`. Fiyatı olmayan malzeme maliyete katılmaz, satır sona gider ve tooltip'te söylenir.
- **Tooltip:** yapım başına olasılık, malzeme maliyeti, çantadaki malzemenin kaç yapıma yettiği.
- Pencere Blizzard'ın meslek penceresinin (`ProfessionsFrame` / `TradeSkillFrame`) sağına, **sağ kenarından taşan meslek sekmelerinin ötesine** konumlanır (`Guide.TabsOut`: `ProfessionsOverviewTab` ve `rightProfessionTabs`'ın sağ kenarı; P34). O pencereye dokunulmaz (sadece `SetPoint` ve `HookScript`). Bulunamazsa ekranın orta sağında.
- **Forever'ın meslek penceresi (P34, Blizzard arayüz kaynağı, `forever` dalı, Camelot):** `ProfessionsFrame` (Blizzard_Professions, isteğe bağlı yüklenir), 673 × 594; sağ kenarında, üstten 60 px aşağıda başlayan meslek sekmeleri; bir **kitap sayfası** (`BookPage`, genel bakış) ve bir **zanaat sayfası** (`CraftingPage`). Kitap sayfası öndeyken meslek arkada açık kalabilir; meslek kapanınca pencere kapanmaz (`OnTradeSkillClosed`). Pencere kapanınca `C_TradeSkillUI.CloseTradeSkill()`.
- **Pencereyi izler (P33–P34, kullanıcı raporları 2026-11-10: "kapanmıyor", "×'le kapattım, yeniden açınca gelmedi"):** `TRADE_SKILL_SHOW`/`TRADE_SKILL_CLOSE` her zaman gelmediği için rehber pencerenin kendi `OnShow`/`OnHide`'ını da dinler (`HookScript`, pencere yüklenince: `ADDON_LOADED`). Pencere kapanınca rehber kapanır.
- **Asıl neden (P34-6, 3.4.3):** rehber açılırken dinlediği olaylardan `TRADE_SKILL_UPDATE` Forever'da yok. `ns.Events` olayı kaydetmeden önce korumasız `UnregisterEvent` çağırıyordu; Forever bilinmeyen olayın kaydını silerken de hata verdiği için rehberin açılış (`TRADE_SKILL_SHOW`, pencerenin `OnShow`) ve kapanış (`TRADE_SKILL_CLOSE`) işleri ilk seferde hata verip kapandı (`/craftbuddy debug errors`: "Attempt to unregister unknown event"). 3.4.0'daki "kapanmıyor" ve "× sonrası gelmiyor" raporları da büyük olasılıkla buydu. Kayıt silme artık korunuyor (01 "Bilinmeyen olay").
- **Kitap sayfası öndeyken de görünür (P34-5, 3.4.2):** 3.4.1 rehberi kitap sayfası öndeyken (zanaat sayfası gizli) gizliyordu. Kullanıcıda o sayfa (ya da bir addonun sayfası, ör. What's Training?) meslek açıkken de önde kalabildiği için rehber hiç açılmadı ("ekran hiç açılmıyor"). Kural kaldırıldı: meslek açık ve pencere açıksa rehber görünür.
- **×:** rehberi gizler; pencere yeniden görününce, `TRADE_SKILL_SHOW` gelince ya da meslek değişince (başka bir beceri hattı) geri gelir.
- **Katman (P33, kullanıcı raporu: "üzeri kapanıyor"):** `HIGH` strata; sekmelerin ötesinde durduğu için hiçbir sekmeyi de örtmez.
- **Taşıma (P34, kullanıcı isteği 2026-11-10):** pencerenin herhangi bir yerinden (satırlar dahil) sürüklenir (`UI.Movable`, `modules.Professions.guidePlace`); bırakılan yer saklanır ve rehber hep orada açılır. Beceri rehberi kartında `Yeri sıfırla`: meslek penceresinin yanına geri döner. Yerleşim modunda yok (yeri başka bir pencereye bağlı; "hepsini sıfırla" onu ekranın ortasına çivilerdi).
- Büyük harfli başlıklar (`75 İÇİN YOL · ≈ 39` ve bakır ikonu) para ikonunun kodunu bozmaz: `Util.Upper` istemcinin kaçış dizilerini (`|T…|t`, `|c…`, `|H…|h`) olduğu gibi bırakır (P33; önceden `|t` büyüyüp `|TINTERFACE\MONEYFRA…` yazıyordu).
- Ayar: Meslekler → `Beceri rehberi` kartının anahtarı (varsayılan kapalı, ADR-044). Kapalıyken meslek penceresinin açılışı bile dinlenmez; açıkken sadece pencere açıkken liste ve çanta olayları (0,3 sn'de bir okuma).
- Üstte sekmeler ve Yükseltmeler: §Sekmeler ve yükseltmeler (P35).
- **Tıklayınca meslek penceresinde gösterir (P37, kullanıcı isteği 2026-11-11: "skill-up'taki bir iteme tıklayınca soldaki menüde otomatik o iteme gitsin"):** rehberdeki bir satıra (en ucuz beceri, yol adımı, yükseltme) sol tık, o tarifi meslek penceresinin soldaki listesinde seçer ve oraya kaydırır. CraftBuddy pencereye dokunmaz: istemcinin kendi isteği `C_TradeSkillUI.OpenRecipe(tarif)` (`Compat.OpenRecipe`, V137); Blizzard_Professions `OPEN_RECIPE_RESPONSE`'ta tarifi listede bulur, `RecipeList:SelectRecipe(…, kaydır)` (Forever'ın `forever` dalı, Camelot de aynı işleyiciyi kullanır). Tarif kimliği satırın büyüsü (Mainline'da tarif kimliği = büyü kimliği). Satırdan sürüklemek rehberi taşır, tarif açmaz (sürükleme başlayınca bırakış sayılmaz); sağ tık bir şey yapmaz. Açabilen satır fareyle üstüne gelince `bg.hover` ile aydınlanır, tooltip'in son satırı `Tıkla: meslek penceresinde göster`. Listede olmayan tarif (bilinmeyen ve pencerenin filtresi öğrenilmemişleri gizliyorsa) seçilmez; pencerenin kendi kuralı. Eski API'de (`GetTradeSkillInfo`, tarif kimliği yok) ve `OpenRecipe` olmayan istemcide satırlar tıklanmaz. `/craftbuddy debug guide` ikinci satırın sonunda `click shows a recipe yes/no`.

## Yol planı (`Guide.lua`, P21-4b, ADR-053)

Beceri rehberinin altında, becerinden rütbenin sınırına kadar bütün yol:

```
│ 75 İÇİN YOL · ≈ 1g 20s                   │
│ [◆] Linen Bandage           1–40 · 52×   │   satır başına bir tarif, adın rengi o adımın başındaki renk
│ [◆] Heavy Linen Bandage    40–75 · 61×   │   tooltip: beceri aralığı, yapım ve maliyet, nereden öğrenilir,
│ Eğitmenden alınacak tarifler için 1s dahil. │   adımın bütün malzemesi
```

- **Veri** (`Data/Recipes/Generated.lua`, tembel, 167 KB): istemcinin `SkillLineAbility` (sarı `TrivialSkillLineRankLow`, gri `TrivialSkillLineRankHigh`), `SpellReagents`, `SpellEffect` (yapılan eşya ve adet) tabloları (`forever-tables.js --recipes`, wowf 1.60.1.70753) ve **nereden öğrenildiği** CMaNGOS classic-db'den (`cmangos-recipes.js`): eğitmenin istediği beceri ve fiyat (`npc_trainer`, `npc_trainer_template`; listede öğreten büyü var, `spell_template`'in LEARN_SPELL etkisiyle tarife bağlanır), tarif eşyası ve becerisi (`item_template`, sınıf 9). `lua tools/build-data/build-recipes.lua` ikisini birleştirir; rapor `tools/out/recipes-report.md`. CMaNGOS'un bilmediği tarifin (Forever'ın kendi tarifleri: Aşçılık'ın 24xxxx tarifleri, kamp planları) eşyası ve istediği beceri istemcinin kendi tablolarından (`ItemEffect` TriggerType 6 + `ItemXItemEffect` + `ItemSparse`, `TeachItems.csv`, 03 §5 Tarif eşyası istemciden, ADR-090). 2.490 tarif, 2.284'ünün kaynağı belli (eğitmen 417, tarif eşyası 1.839, 1.043'ü istemciden; meslekle gelen 28); 206'sı bilinmiyor.
- **Tarifi kim öğretiyor (kullanıcı raporu 2026-11-21):** Barbecued Buzzard Wing, Stormwind'in Aşçılık eğitmeni Stephen Ryback'te gösteriliyordu; oyunda yok. CMaNGOS'ta onu yalnız Slagg (Hammerfall, Horde) öğretiyor; eski veri "bir eğitmen öğretir"i mesleğin bütün eğitmenlerine (QuestieDB `trainers[hat]`) yayıyordu. Artık `cmangos-recipes.js` her eğitmen tarifi için onu listesinde tutan **dünyada var olan** yaratıkları yazar (`npc_trainer` girişi, `npc_trainer_template` için `creature_template.TrainerTemplateId`, `creature` tablosunda doğma yeri olanlar); hiçbir doğan yaratığın listesinde olmayan tarif eğitmen tarifi sayılmaz. `build-recipes.lua` bu listeleri hat başına bir kez `trainers[hat] = { { npc, … } }` olarak yazar; satırın 11. alanı listenin sırası, 12. alanı tarifin ayrıca bir tarif eşyası varsa o (Barbecued Buzzard Wing: 4609). `build-recipe-sources.lua` bu eğitmenleri ve rütbe eğitmenlerini (`RankTrainers.lua`) yer ve taraf için `npcs`'e ekler. Oyunda `RecipesFor` her tarifi karakterin tarafına göre çözer (`Logic.ForFaction`): eğitmenlerinin hiçbiri karakterin tarafında değilse tarif tarif eşyasından öğrenilir (eşyası yoksa kaynağı bilinmez); rehber onu planlamaz, Eksik tarifler o tarafın eğitmenini göstermez. Eksik tarifler bir eğitmen tarifini yalnız onu öğreten eğitmenlerde gösterir.
- **Renkler:** turuncu öğrenmeden sarıya, sarı yeşile (`(sarı + gri) / 2`), yeşil griye (istemcinin kuralı).
- **Puan olasılığı:** turuncuda 1, sarıdan griye `(gri − beceri) / (gri − sarı)`, × puan başına `NumSkillUps`.
- **Hangi tarifler:** bildiklerin (pencereden: Mainline'da `recipeID`, eski API'de ad) ve eğitmenin ya da mesleğin öğrettikleri. Düşen ve satıcıdan alınan tarifler sadece biliyorsan. Ad, sadece verinin o `recipeID` ile satırı olmayan pencere tarifi için eşlenir (eski API; verininkinden farklı bir istemci ID'si), ikisinin de ürünü varsa ürünü de tutmalı (`Guide.KnownSet`). Veride aynı adlı başka sürüm tarifler var (66 çift; kullanıcı raporu 2026-12-18: Guardian Pants 7147, 175'te gri, ve Season of Discovery'nin 439114'ü, 180'e kadar turuncu): bilinen 7147 adıyla 439114'ü de bilinir yapıyordu, yol 176'da puan vermeyen "Guardian Pants 176–185" diyordu.
- **Seçim:** her puanda puan başına beklenen maliyeti en düşük tarif (yapım maliyeti / olasılık); art arda aynı tarif tek adım. Eğitmen fiyatı tarif ilk kullanıldığında bir kez eklenir. Fiyatı olmayan malzemeli tarifler dışarıda (sayılır).
- **Notlar:** daha çok adım varsa `n adım daha`; sınırdaysan `sonraki rütbeyi eğitmenden öğren`; eğitmenin öğretmediği rütbede kitabı ya da görevi (Aşçılık, İlk Yardım: Expert kitapla, Artisan görevle; `Sources.ranks`, `CraftViews.RankOf`; kullanıcı raporu 2026-11-14: rehber 150'de "eğitmenden öğren" diyordu, kitap yoktu); hiçbir tarif puan vermiyorsa nerede kaldığı; eğitmen fiyatları toplamı.
- **Uzmanlık (kullanıcı isteği 2026-11-24: "Armorsmith Demircilik'te bir görevle açılıyor, açılınca oraya yönlendirelim"):** görevle açılan uzmanlıklar rehberin yolunda kendi adımıdır, beceri o sayıya geldiği yerde (rütbeyle aynı sınırdaysa rütbeden sonra): Demircilik 200 Zırh Demircisi veya Silah Demircisi (seviye 40), 250 Çekiç / Balta / Kılıç Ustası (sadece Silah Demircisi; seviye 50, Everlook), Mühendislik 200 Gnom veya Goblin Mühendisliği (seviye 30; önce bir mühendisin görevi, sonra ustadaki The Pledge of Secrecy), Deri İşçiliği 225 Ejderha Pulu, Elemental veya Kabile (seviye 40). Kart her seçeneği görevi ve vereniyle yazar, her seçeneğe bir düğme (oku o seçeneğin en yakın görev verenine çevirir); karakter seviyesi yetmiyorsa seviye uyarı renginde. İsteğe bağlıdır: puanlar devam eder, adım beceri geçince yoldan çıkar (Eksik tarifler'de kalır). Seçeneklerden biri alınınca (büyü `Player:KnowsSpell` ya da son görevi bitmiş, `Compat.IsQuestDone`; V159) grup kaybolur (`Logic.OpenSpecs`, `CraftViews.OpenSpecs`, `CraftViews.SpecText`). Bugün sayfası da aynı adımı söyler (`NextStep`, `kind = "spec"`). Veri: `Sources.specs` (elle tutulan `SPECS`, görev ve verenleri QuestieDB'den, görevin izin verdiği ırklara göre tarafı; `Logic.SpecPlaces`).
- **Yeniden hesap:** sadece meslek, beceri, bilinen tarif sayısı, fiyat ayarı değişince ya da çantadaki eşyalar değişince; her puan için ~500 tarif, pencere başına bir kez.
- **Sadece bandajlar (kullanıcı isteği 2026-12-21):** İlk Yardım iksir ve panzehir de yaptığı için en ucuz yol bandajdan çıkabiliyor (ör. 80–130 Anti-Venom). İlk Yardım'da `Sadece bandajlar` anahtarı: meslek sayfasının Yol'unda modun yanında (dar pencerede altında), meslek penceresinin yanındaki panelde sekmelerin altında (Yükseltmeler sekmesinde yok). Tek ayar (`craft.bandagesOnly`, varsayılan kapalı); ikisi birlikte değişir. Açıkken `M:GuideRecipes` sadece `Data/Guides/Crafting.lua` `Bandages` listesindekileri verir: yol, panelin listesi ve renk sayıları, Alışveriş, Bugün ve tooltip'lerdeki "daha lazım" buna uyar; Eksik tarifler ve Kâr etkilenmez. Heavy Silk ve Mageweave kitapları satıcıdan: ikisi de bilinmiyorsa yol 210'da durur, not kitabın satıcıda olduğunu söyler (`GUIDE_BANDAGES_GAP`); biri bilinince 300'e kadar gider.
- **Ayar:** Beceri rehberi kartında `Sınıra kadar yol` (rehber açıkken varsayılan açık).

## Sekmeler ve yükseltmeler (`Guide.lua`, `Services/Upgrades.lua`, P35, ADR-068)

- **Pawn ölçeği (kullanıcı isteği 2026-11-27):** Yükseltmeler sekmesinde, kaynak Pawn ve Pawn'da ölçek varken `Sadece seviyemin yettikleri`nin altında Eksik tarifler'deki gibi açılır liste (en iyisi ya da bir ölçek). Ayar aynı (`settings.upgrades.pawnScale`, `Upgrades:SetPawnScale`); Pawn'ın cevabı ve yüzdesi ona uyar, rehber seçimde yeniden sorar.

Kullanıcı isteği (2026-11-11): "üst tarafa filtre gibi sekmeler; yeşil, sarı, kırmızı; tıklayınca sadece o renkteki en ucuz beceriler. Bir de yükseltmeleri ok işaretiyle gösterelim: Pawn, ForeverGear yüklüyse oradaki yükseltmeler; hangi addonun kullanılacağı ayarlardan seçilsin."

```
┌ CraftBuddy · En ucuz beceri ─────────── 91/150 [×] ┐
│ [Tümü] [● 2] [● 4] [● 3] [↑ 2]                 │   renk noktası + o renkte kaç tarif; ok + kaç yükseltme
│ YÜKSELTMELER · FOREVERGEAR                      │   (Yükseltmeler sekmesi)
│ [↑◆] Simple Kilt                       4s 36c   │   bildiğin tarif: bir yapımın malzemesi
│ [↑◆] Azure Silk Hood              öğren · 45s   │   eğitmenin şimdi öğrettiği: öğrenme ücreti
└────────────────────────────────────────────────┘
```

- **Sekmeler** (`UI.Segmented`, işaretli seçenekler: renk noktası `skill.*`, `upgrade` glifi `gear.up`; 04 §3): `Tümü` · turuncu · sarı · yeşil · Yükseltmeler. Oyunda tarif renkleri turuncu (her yapımda puan), sarı, yeşil ve gridir; kullanıcının "kırmızı" dediği turuncu. Renk sekmesinin sayısı o renkte puan veren (malzemeli) bilinen tarif sayısı (`Logic.ColorCounts`); seçilince en ucuz puan listesi sadece o renkten (`Logic.SkillUpPlan(…, renk)`), en çok 6 satır. Liste boşsa `Şu an turuncu tarif yok.` Yol planı renk sekmelerinde altta kalır (bütün yol renklerden bağımsız).
- Sekme saklanır (`modules.Professions.guide.filter`, varsayılan `all`); tıklayınca pencere hemen yeniden boyanır (0,3 sn beklemeden).
- **Yükseltmeler sekmesi:** mesleğin yaptığı **giyilen** eşyalar (`Compat.GetItemEquipInfo`; çanta, sadak, mühimmat değil: `Logic.NOT_GEAR`): bildiğin tarifler (pencereden) ve eğitmenin (ya da mesleğin) **şu anki becerinle** öğrettikleri (`Data/Recipes`, `learn ≤ beceri`), her eşya bir kez (`Logic.UpgradeCandidates`). Seçilen kaynak hangilerine yükseltme diyorsa onlar (`Logic.UpgradePlan`): en büyük yükseltme yüzdesi önce (ForeverGear'ın tooltip'e yazdığı, yoksa Pawn'ın seçilen ölçekteki yanıtı, `Upgrades:ItemPercent`; kullanıcı isteği 2026-11-17), yüzdesi olmayanlar arkadan; eşitlikte bilinenler önce, sonra ucuz yapım önce (fiyatsız sona), en çok 8 satır (yüzdeye göre sıralandığı için en büyük 8 yükseltme). Yüzde satırda fiyatın solunda kendi sütununda (`numeric`, artıysa `success`, eksiyse `danger`; `Upgrades.PercentLabel`), isim kalan yere sığar, sığmazsa `…`. Karakterin seviyesinin yetmediği eşya (`GetItemInfo` en az seviyesi > `UnitLevel`) satırda kalır, ikonu oyunun çantadaki gibi kırmızı (`icon.unusable`, `IconTile:SetUnusable`; isim rengi tarifin beceri rengi olarak kalır), tooltip'te `Seviye 45 gerekiyor (sen 38)` (`danger`). Sekmelerin altında, sadece bu sekmede ve bir kaynak varken `Sadece seviyemin yettikleri` anahtarı (`guide.onlyLevel`, varsayılan kapalı; kullanıcı isteği 2026-11-17): açıkken onlar listeden ve sekmenin sayısından çıkar, altta `n tanesi gizli: seviyen yetmiyor.`, fazlası `n tane daha.` Sağda bilinen için bir yapımın malzemesi, öğrenilecek için `öğren · ücret`. Tooltip: tarif, `Senin için yükseltme · kaynak`, biliyorsun / eğitmenden öğren, yapım maliyeti, çantadaki malzeme kaç yapıma yeter, malzemeler. Yol planı bu sekmede yok.
- **Ok:** herhangi bir sekmedeki satırın (en ucuz beceri, yol adımı, yükseltme) eşyası yükseltmeyse ikonun sol üstünde küçük yeşil ok (`upgrade` glifi, `gear.up`, 10 px); satırın tooltip'inde `Senin için yükseltme · kaynak` satırı. Yol planındaki, becerinin henüz öğretmediği tariflere sorulmaz (ok yok).
- **Zırh ya da silah öğrenince (kullanıcı sorusu 2026-11-24: 40. seviyede Plate açan paladin):** Eksik tarifler zırh türüne göre süzmez; Demircilikte plate planları önceden de listelenir. Değişen yükseltme yüzdesidir: önbellekteki "yok" cevabı artık yeni bir büyü öğrenince (`LEARNED_SPELL_IN_SKILL_LINE`, eski istemcide `LEARNED_SPELL_IN_TAB`; Plate Mail bir büyü), seviye atlayınca, ekipman değişince ve sekme her açıldığında unutulur (`Missing.UPGRADE_EVENTS`); rehberin Yükseltmeler sekmesi de öğrenilen büyüde yeniden sorar.
- **Kaynak** (`Services/Upgrades`, ADR-068): `Otomatik` (varsayılan) sırayla ForeverGear → Pawn → Forever Leveling BiS (ADR-099) → OneForAll (ADR-097); ya da biri seçilir. Seçilen şu an yoksa (yüklü değil, Uyumluluk'ta kapalı, Ekipman modülü kapalı) otomatik sıraya düşer. Hiçbiri yoksa sekme `Yükseltme kaynağı yok: …` der, sayısı boş.
  - **Pawn** (yumuşak entegrasyon `pawn`): `PawnShouldItemLinkHaveUpgradeArrow(link, true)` (Pawn'ın kendi kaynağında başka addonlar için yazılmış sözleşme: `true`, `false`, emin değilse `nil`; seviye kontrolüyle). `PawnIsInitialized` olmadan sorulmaz (Pawn sohbete hata yazar). Pawn'a **çanta addonu olarak kaydolunmaz** (`PawnRegisterThirdPartyBag` Pawn'ın kendi çanta oklarını kapatır).
  - **ForeverGear** (yumuşak entegrasyon `forevergear`): `ForeverGearAPI` (apiVersion 2, "diğer addonlar için küçük, herkese açık yüzey"): `IsReady()`, `IsUpgrade(link)` (aktif profili ve en az yükseltme eşiğiyle), `RegisterCallback("CraftBuddy", fn)` (ekipman, seviye, profil, ağırlık değişince). Entegrasyon kapanınca `UnregisterCallback`.
  - **Forever Leveling BiS** (yumuşak entegrasyon `levelingbis`, ADR-099): belgelenmiş `ForeverLevelingBiS_API`: `GetGain(link)` ana uzmanlığın kazancı (puan) `UPGRADE_GAIN`'e (bugün 0,05) ulaşıyorsa yükseltme; şu an giyilemiyorsa `{ later = true }` ile ileride giyileceklerin kazancı; `loading` henüz bilmiyor. Yüzde: kazancın giyilen ekipmanın toplam puanına oranı (`GetTotals().worn`). `OnChanged` ile değişince (0,5 sn bekleyip) hepsi yeniden.
  - **OneForAll** (yumuşak entegrasyon `oneforall`, ADR-097): belgelenmiş API yok; `_G.OneForAll.GearValue.Change(itemID, link)` (kendi oklarının sorduğu): `"up"`/`"new"` yükseltme, yüzdeyle (tüm ekipmanın Value'suna göre); `"down"`, `"same"`, `"worn"` değil; `nil` henüz bilmiyor. Gear Planner başka karakter için planlarken sorulmaz.
  - **CraftBuddy:** (kaldırıldı) Ekipman modülünün `IsUpgrade`'i (aktif ölçek, `En az yükseltme`); modül kapalıyken yok.
- **Ne zaman sorulur:** her eşya pencere açıkken bir kez (cevap saklanır). Ekipman ya da seviye değişince (`PLAYER_EQUIPMENT_CHANGED`, `PLAYER_LEVEL_UP`), kaynağın kendisi değişince (`CRAFTBUDDY_UPGRADES_CHANGED`: ForeverGear'ın geri çağrısı, Ekipman modülünün `CRAFTBUDDY_GEAR_CHANGED`'i, entegrasyon açılıp kapanınca) hepsi yeniden. Önbellekte olmayan eşya istemciden bir kez istenir (`ITEM_DATA_LOAD_RESULT` zaten dinleniyor); kaynak `nil` derse (Pawn'ın süre bütçesi) 1 sn sonra, en çok 5 kez yeniden sorulur. Liste boşken bekleyen varsa `Eşyalara bakılıyor…`.
- **Ayar:** Meslekler → Beceri rehberi kartında `Yükseltmelerin kaynağı` (`Otomatik`, ForeverGear, Pawn, Forever Leveling BiS, OneForAll); şu an olmayan seçilemez, açıklama şu an hangisinin kullanıldığını söyler (`modules.Professions.guide.upgrades`). Pawn, ForeverGear, Forever Leveling BiS ve OneForAll Ayarlar → Uyumluluk'ta kapatılabilir.
- `/craftbuddy debug guide` üçüncü satır: sekme, seçilen ve kullanılan kaynak, yükseltme sayısı, henüz bilinmeyen.

## Enchant düğmesi (`Guide.lua`, kullanıcı isteği, V141; 2026-11-13 sadeleşti)

- Rehberin "Yap" bölümünde, sadece Enchanting'de: tam genişlikte `Enchantla · E` güvenli makro düğmesi (`CraftBuddyEnchantButton`). Sayı seçici ve "Hepsini enchantla" kaldırıldı (kullanıcı raporu: toplu enchant zaten mümkün değil).
- **Tuş:** CraftBuddy'nin kendi ayarı (`guide.enchantKey`, seçilmediyse `E`; `false`: tuş yok), Enchanting sayfasının Rehber sekmesindeki `Enchant tuşu` kartından seçilir. Oyunun tuş atamalarına yazılmaz: düğme görünürken (`OnShow`) `SetOverrideBindingClick` ile tuş düğmeye basar, düğme gizlenince (`OnHide`) bırakılır; savaşa girerken (`PLAYER_REGEN_DISABLED`) bırakılır, savaş bitince düğme hâlâ görünüyorsa geri konur. Başka her yerde tuş oyuncunun atadığı şeyi yapar (balık tuşu gibi, ADR-070). Tuş Atamaları'ndaki eski `CLICK` bağlaması kaldırıldı.
- **Bir basış = bir enchant.** "Eski enchantın yerine geçsin mi?" sorusunu cevaplayan `ReplaceEnchant` korumalı: sadece oyuncunun kendi basışı cevaplayabilir. Basış soruyu açmadan geçer: makronun ikinci satırı `/click StaticPopup<n>Button1`.
- Her basıştan hemen önce (`PreClick`, savaş dışında) o basışın makrosu kurulur (`Guide.EnchantPress`, saf): soru açıksa sadece onu cevaplar; hedef yuvası boşsa (`Compat.EnchantTargetEmpty`: `SchematicForm` işleminin `GetEnchantAllocation`'ı, doğrulanmadı) boş makro ve sohbete "önce eşyayı hedef yuvasına koy"; meslek penceresinin Enchant düğmesi hazırsa `/run …CreateButton:Click()` + `/click`; değilse boş makro ve sohbete neden.
- **Kuyruktaki enchant (kullanıcı raporu 2026-12-01: "kuyruktaki enchant'a tıklayınca solda açılmıyor; Enchant · E çalışıyor"):** hedefsiz bir enchant büyüsü (`CraftRecipe`) hiçbir şey yapmıyordu. Enchanting'de kuyruğun ve rehberin `Yap` düğmeleri artık tarifi meslek penceresinde **seçer** (`Queue.Picks`, `Guide.Open`); düğmenin adı `Seç: <tarif> ×n` (`QUEUE_PICK_NEXT`, adımdaki düğme `GUIDE_PICK`). Sonra Enchant · E onu hedef yuvasındaki eşyaya basar; her başarılı basış kuyruktaki satırı bir azaltır (basış `Queue:Listen` ile dökümü dinletir). "Durdur" hâli yok.

## Disenchant sekmesi (`Disenchant.lua`, docs/26 §10.5)

- Enchanting sayfasında: çantadaki yeşil, mavi ve mor silah ve zırhlar, her biri disenchant ya da satış değeriyle; üstte `<eşya> disenchant et` düğmesi (bir tık bir eşya). **Satıra sol tık o eşyayı bozar** (kullanıcı isteği 2026-11-26), sağ tık listeden çıkarır.
- **Düğmeyi ve satırları CraftBuddy çizer, güvenli düğme görünmez ve üstlerinde (kullanıcı raporu 2026-11-26: güvenli düğmenin kendi çizdiği düğme oyunda pencerenin altında soluk kaldı; yan paneldeki görünmez düğmeler çalıştı):** `Button:CreateSecureOver` her satırın ve büyük düğmenin üstünde; satırda sadece sol tık büyü atar (`type1`, `Disenchant.Arm(..., true)`), sağ tık `PostClick` ile listeden çıkarır. Kaydırılan listede görünmeyen satırın düğmesi tık almaz (`clip`, `Button.Inside`).
- **Büyü ve hedef, makro değil (kullanıcı raporu 2026-11-26: tık disenchant etmiyordu, "Interface action failed because of an AddOn"):** düğme `type = spell`, `spell = Disenchant`, `target-bag` / `target-slot` (`Disenchant.Arm`, `Compat.SetSpellOnBagItem`): büyü bir eşya isteyince istemcinin kendi düğmesi o yuvayı hedefler; yem düğmesinin Forever'da çalışan `target-slot` yolu (V134). Sekmenin düğmesi, yan panel ve Alt + tık aynı.
- **Güvenli düğme hiçbir pencereye iliştirilmez (aynı rapor: savaşta rehber kapanmıyordu):** korumalı bir frame'in iliştirildiği (anchor) frame de korumalı olur ve savaşta gizlenemez. CraftBuddy'nin güvenli düğmeleri UIParent'ta, takip ettikleri yerin (`slot`, sahibinin içinde normal bir frame) ekrandaki dikdörtgeninin üstüne, onun ölçeğinde her karede yeniden konur (`Button.PlaceOver`; `CreateMacro` düğmesinin `SetPoint`'i slot'u konumlar; `Button:CreateSecureOver` görünmez düğme bir bölgenin üstünde). Savaş başlarken (`PLAYER_REGEN_DISABLED`, henüz izinliyken) hepsi kalkar, bitince geri gelir.
- **Kendini öne alan pencerede bir üst katman (kullanıcı raporu 2026-11-27: yan panel ve Alt + tık çalıştı, sekmedeki düğme ve satırlar çalışmadı):** CraftBuddy'nin ana penceresi `SetToplevel`: her tıkta katmanındaki bütün frame'lerin, üstüne konmuş güvenli düğmenin de üstüne çıkar. Böyle bir pencerenin üstündeki güvenli düğme bir üst katmanda (HIGH → DIALOG), en düşük seviyede durur (`Button.MacroLayer`, `STRATA_UP`); CraftBuddy'nin açılır menüleri açılınca kendini öne alır, hep üstte kalır. Rehber, yan panel ve çantalar kendini öne almaz: onların kuralı aynı kaldı (Alt + tık: TOOLTIP).
- **Düğme pencerenin üstünde (kullanıcı raporu 2026-11-26: soluk görünüyordu, tık işe yaramıyordu):** güvenli düğme UIParent'a bağlı; katmanı artık sayfaya göre değil, içinde durduğu pencereye göre: pencerenin katmanı (strata) ve pencerenin en az 100 seviye üstü (`Button.MacroLayer`; Ayarlar'daki yeniden yükle ve rehberin enchant düğmesi de aynı).
- **Sağ tık listeden çıkarır; çıkarılanlar altta (kullanıcı isteği 2026-11-26):** `Listeden çıkarılanlar · n` başlığının altında soluk satırlar (sadece çantada olanlar, eşya başına bir); sağ tık listeye geri koyar.
- **Yükseltmeler korunur (kullanıcı isteği 2026-11-26: "upgrade bir itemi yanlışlıkla disenchant etmek istemez kimse"; Pawn'ın satırları CraftBuddy'nin tooltip'ine gelmiyor):** her eşya, çantadaki kendi bağlantısıyla (rastgele eki sayılır) rehberin seçtiği yükseltme kaynağına sorulur (`Disenchant.UpgradeOf`: Pawn'ın yüzdesi, yoksa evet / hayır; ForeverGear). Yükseltmenin adının yanında yeşil `yükseltme +%12`, cevabı henüz gelmeyenin yanında `bakılıyor`; ikisi de listenin sonunda (`MarkUpgrades`), sadece **Shift + tık** bozar (`shift-type1`), tooltip'te uyarı satırı. Sekmenin büyük düğmesi onları atlar (`NextSafe`). Kaynak cevap vermediyse liste saniyede bir, en çok 5 kez yeniden sorar. Kaynak yoksa hiçbir eşya işaretlenmez. Yan panel aynı.
- **Tooltip:** satırın üstüne gelince CraftBuddy'nin satırı (değer, sağ tık ne yapar) ve altında oyunun o çanta yuvasındaki eşyanın tooltip'i (`Tooltip:ShowItemUnder(..., { bag, slot })`, `SetBagItem`: rastgele ekiyle); Pawn ve ForeverGear'ın yükseltme satırları onunla gelir, Shift giyileni yanında gösterir.
- Test: `tests/enchantsettings_spec.lua`.

## Meslek penceresinin yanında disenchant listesi (`DisenchantPanel.lua`, kullanıcı isteği 2026-11-26)

- Anahtar `modules.Professions.deWindow.enabled`, varsayılan `auto` (Enchanting bilen karakterde açık); sadece Enchanting sayfasının ⚙ Ayarlar'ında (`deWindow` kartı; Özellikler listesinde yok, `listed = false`).
- Oyunun meslek penceresinde Enchanting açıkken (`Compat.GetTradeSkillLine() == 333`) sağında `CraftBuddy · Disenchant` paneli: çantadaki yeşil–mor silah ve zırhlar (`Disenchant.List`, sekmede listeden çıkarılanlar hariç), değerleriyle, en çok 10 satır (fazlası `n tane daha … Disenchant sekmesinde`). Beceri rehberi görünüyorsa onun altında, değilse pencerenin sağ kenarı ve sekmelerinin ötesinde.
- Her satır panelin kendi frame'i, üstünde görünmez güvenli düğme (`Button:CreateSecureOver`, `Disenchant.Arm`; sol tık, sağ tık bir şey yapmaz): bir tık o eşyayı bozar. Düğme satıra iliştirilmez, üstüne konur (panel savaşta da kapanabilsin); savaş dışında kurulur; savaş başlarken kalkar, bitince geri gelir. İlk açılışta rehber penceresi henüz yokken yerleşim hata veriyordu (`Guide.TabsOut(pencere, kendi)`; kullanıcı raporu 2026-11-26: panel açılmadı). Rehber panelden bir an sonra açılınca ikisi üst üste biniyordu (aynı gün): panel her karede rehberin görünüp görünmediğine bakar, değişince altına ya da pencerenin yanına geçer. Üstüne gelince CraftBuddy'nin satırı ve çanta yuvasındaki eşyanın oyun tooltip'i (Pawn satırlarıyla).
- Anahtar kapalıyken hiçbir şey dinlenmez; açıkken sadece meslek penceresinin açılıp kapanması (ve pencerenin `OnShow` / `OnHide` kancası, V135), panel görünürken çantalar ve meslek değişimi. × pencere bir dahaki açılışına kadar gizler.
- Test: `tests/depanel_spec.lua`.

## Alt + tık ile disenchant (`AltDisenchant.lua`, docs/26 §10.5 #1)

- Anahtar `modules.Professions.altDisenchant.enabled`, varsayılan `auto` (Enchanting bilen karakterde açık). **Sadece Enchanting sayfasının ⚙ Ayarlar panelinde** (`altDisenchant` kartı, başlıktaki anahtar; kullanıcı isteği 2026-11-26: Ayarlar → Özellikler'de aranıp bulunamadı, "sadece orada olsun"). Özellikler listesinde ve ilk kurulumun özet listesinde yok (`listed = false`); kayıtlı kaldığı için arama onu bulur ve "Her şeyi kapat" onu da kapatır.
- Test: `tests/enchantsettings_spec.lua`.

## Meslek penceresiyle aç (`AutoOpen.lua`, kullanıcı isteği)

- Anahtar `modules.Professions.autoOpen.enabled`, **varsayılan kapalı**; Ayarlar → Özellikler → Üretim (`professions.autoOpen`).
- Meslek penceresi açılınca CraftBuddy penceresi o mesleğin sayfasında (`Prof:<KEY>`) açılır; pencere kapanınca CraftBuddy de kapanır, **ama sadece onu bu özellik açtıysa**. Oyuncunun kendi açtığı CraftBuddy penceresi sayfa değiştirir, açık kalır.
- Aynı pencerede başka meslek seçilince (`TRADE_SKILL_LIST_UPDATE`, beceri hattı değişti) sayfa onu izler; CraftBuddy kapalıysa yeniden açılmaz.
- Beceri hattı `Compat.GetTradeSkillLine()` ile okunur (tarif okumaz, ucuz). İstemci her zaman `TRADE_SKILL_SHOW` / `TRADE_SKILL_CLOSE` göndermediği için pencerenin `OnShow` / `OnHide`'ı da `HookScript` ile izlenir (Rehberdeki gibi); kancalar anahtar ilk açıldığında takılır, kapalıyken hiçbir şey yapmaz. Kapalıyken hiçbir olay dinlenmez (ADR-072).
- Test: `tests/professions_spec.lua` "Open with the profession window".

## Kuyruğa ekle düğmesi (`QueueButton.lua`, kullanıcı isteği 2026-11-17)

- Meslek penceresinin tarif ayrıntılarında (`ProfessionsFrame.CraftingPage.SchematicForm`, `Compat.GetRecipeForm`) **sol altta**, oyunun `Track Recipe` kutusunun tam karşısında `Kuyruğa ekle` düğmesi (`UI.Button`, secondary; Klasik temada oyunun kırmızı düğmesi). Dikeyde Track Recipe kutusuyla aynı hizada, soldan 14 px; kutu bulunamazsa alttan 10 px.
- **Sayaç (kullanıcı isteği 2026-11-21):** düğmenin sağında CraftBuddy'nin kendi sayacı (`UI.NumberBox`, oklu: ◀ n ▶, Shift ±10, yazılabilir, 1 … 9999). 1'den başlar ve sayısını tutar. Pencerenin adet kutusu artık okunmuyor.
- Tık: seçili tarif (`Compat.GetSelectedRecipe`) sayaçtaki sayıyla (en az 1; `QueueButton.CountFrom`) CraftBuddy kuyruğuna (`Queue:Add`, beceri hattı `Compat.GetTradeSkillLine`) eklenir; kuyrukta zaten varsa adet üstüne eklenir. Sohbete `Kuyruğa eklendi: <tarif> ×n (kuyrukta artık m).` Sağ tık: tarif kuyruktan çıkar. Tarif seçili değilse `Önce meslek penceresinde bir tarif seç.`
- Tooltip: ne yaptığı ve seçili tarifin kuyruktaki adedi (`kuyrukta n` / `kuyrukta değil`).
- Düğme CraftBuddy'nin kendi frame'i, pencereye sadece çocuk olarak eklenir; pencerenin hiçbir metodu değiştirilmez, kanca yok (altın kural 10).
- **Beceri rehberinin parçası:** rehber açıkken ve rehber kartındaki `Kuyruğa ekle düğmesi` satırı (`guide.queueButton`, varsayılan açık) açıkken görünür. Ayrı bir özellik değil: "hepsi kapalı = yüklü değil" (ADR-072) bozulmasın diye. Kapalıyken düğme gizlenir, olay dinlenmez; düğme anahtar ilk açıldığında ve pencere yüklendiğinde (`ADDON_LOADED`, `TRADE_SKILL_SHOW`) bir kez yapılır.
- Test: `tests/professions_spec.lua` "Add to queue button".
- **Adet kutusu sınırı (kullanıcı raporu 2026-11-21: 44 eklendi, kuyrukta 7):** oyunun adet kutusu, çantadakilerle şu an yapılabilecek sayıdan fazlasını tutmaz (`NumericInputSpinner` en büyük değere kırpar; oyunda doğrulanacak, V156). Düğme kutunun değerini okuduğu için kuyruğa en çok yapılabilen sayı girer. Bu yüzden düğmenin yanına CraftBuddy'nin kendi sayacı geldi (yukarıda); Kuyruk sekmesinde satırın kutusuna da yazılabilir.

## Kuyruk sekmesi ve rehberin Yap düğmeleri (kullanıcı isteği 2026-11-21)

- **Sıra:** Kuyruk sekmesinde bir satır sürüklenip başka bir yere bırakılır (`Queue:Move(hat, nereden, nereye)`; sadece aynı grubun satırları arasında: önce eritme, sonra mesleğin tarifleri). Başka mesleklerin satırları hesaptaki yerlerinde kalır. Sürüklenirken satır soluklaşır, bırakılacağı yer ince bir accent çizgisiyle görünür (`Logic.QueueDropPlace`), liste üst veya alt kenarda tutulunca kayar. Sürükleme sürerken liste yeniden dizilmez; bırakınca dizilir. En üstteki önce yapılır (`Sıradakini yap`).
- **Adet:** her satırın sağında bir sayı kutusu (`Queue:SetCount`); Enter veya başka yere tık kaydeder, ESC ve geçersiz sayı eskisini geri getirir. Satırın kendisine tık artık bir şey silmez (sürüklemeyle karışmasın); ✕ düğmesi satırı çıkarır.
- **Tooltip:** rehber kartının ikonu ve adı, rehberin adım satırları, Kuyruk, Alışveriş ve Kâr satırları fare üstündeyken tarifin adını (kalite renginde) ve malzemelerini, altında oyunun eşya tooltip'ini (`Tooltip:ShowItemUnder`) gösterir.
- **Yap / Durdur:** rehber kartında `n tane yap` (birincil; `n tanesini kuyruğa ekle` ikincil oldu) ve bilinen tarifli adım satırlarında `n tane yap`. Meslek penceresi bu meslekte açık değilken soluk (tooltip: `Yapmak için … pencereni aç.`). Bir Yap tıkı (`Queue:Craft`) tarifi yaparken o tarifin düğmeleri (rehber kartı, satır, Kuyruk sekmesinin büyük düğmesi) `Durdur` olur (`Queue:IsCrafting`); tık `Queue:Stop` → `C_TradeSkillUI.StopRecipeRepeat` (süren döküm biter, sonrakiler başlamaz; V156). Adet bitince, döküm kesilince (`UNIT_SPELLCAST_INTERRUPTED` / o tarifin `UNIT_SPELLCAST_FAILED`), pencere kapanınca veya dinleme süresi dolunca düğme yine `Yap` olur. Bir tarif yapılırken başka tarifin Yap düğmesi soluktur. Kuyruktaki satır yine her başarılı dökümde azalır.
- **Kendin yap (kullanıcı raporu 2026-11-26: kuyruk 90 Bolt of Linen Cloth'u müzayededen istedi, 2 Linen Cloth bir tane yapıyor ve daha ucuz; Coarse Thread Auctionator'a gitti, satıcı 10 bakıra satıyor):** Kuyruk ve Alışveriş listeleri, karakterin bildiği bir tarifin (Madencilik ve toplama meslekleri dışında her mesleği; `CraftViews.Makeable`, bekleme süreli tarifler hariç: `Logic.COOLDOWN_SPELLS`) satın almaktan ucuza yaptığı ya da hiç satın alınamayan malzemeyi `n tanesini kendin yap: satın almaktan ucuz · ≈ kazanç` diye işaretler ve yerine malzemesini koyar (`Logic.MakeCover`, iki adıma kadar: çanta için top, top için kumaş). Eklenen malzemenin satırı `şunun için: Bolt of Linen Cloth` der. Kuyruk sekmesinde `Kendin yapacaklarını kuyruğa ekle (n)`: bu tarifler kendi mesleklerinin kuyruğunun en üstüne (önce en derindeki) girer; kuyruktaki bir tarifin yapacağı eşya o listede "var" sayılır, bir daha istenmez. Rehberin yolu ve maliyetleri de malzemeyi bu ucuz yoldan sayar (`Logic.CheapestEach`). `Auctionator'a gönder` sadece müzayedede satıcıdan ucuz (ya da satıcısı olmayan) eksikleri gönderir (`CraftViews.AuctionNeeds`); satıcı malzemesi ve kendin yapılacaklar gitmez. Test: `tests/makecover_spec.lua`.
- **Auctionator'da kuyruk listesi (kullanıcı isteği 2026-12-04, ADR-098):** Auctionator yüklü ve açıkken her mesleğin kuyruğu için Auctionator'da `CraftBuddy · <meslek> queue` (Türkçe: `… kuyruğu`) alışveriş listesi durur: kuyruğun müzayededen alınacak eksikleri (`CraftViews.QueueShopping` + `AuctionNeeds`, Gönder düğmesiyle aynı). Kuyruk değişince (1 sn sonra) ve müzayede açılınca (`AUCTION_HOUSE_SHOW`) yeniden yazılır; kuyruk boşalınca ya da eksik kalmayınca liste silinir (Auctionator'ın `DeleteShoppingList`'i varsa). Liste sekmesindeki `Auctionator'a gönder` artık bu listenin üstüne yazmaz: saatli ayrı bir liste yapar (`CraftBuddy · <meslek> 14:32`). Ayar: Beceri rehberi kartında `Auctionator'da kuyruk listesi` (`guide.auctionatorQueue`, açık; Auctionator yüklü değilken görünmez). Kapalıyken hiçbir şey dinlenmez (`AuctionatorQueue.lua`). Test: `tests/auctionatorqueue_spec.lua`.
- `Meslek penceresinde göster` düğmesi rehber kartından kalktı (Yap düğmesi işi görüyor; Beceri rehberi panelinin satır tıkı `OpenRecipe` ile durur).
- Test: `tests/craftviews_spec.lua` "drag and drop", "typed count", "Stop", "tooltip".

## Balık + Aşçılık birlikte (`FishCook.lua`, `Data/Guides/FishCook.lua`, kullanıcı isteği 2026-11-17)

- Balıkçılık sayfasında `Seviye atla`'dan sonra, Aşçılık sayfasında Kamp'tan önce `Balık + Aşçılık` sekmesi. Tuttuğun her balık bir Aşçılık puanı da olur; iki beceri birlikte kasılır.
- Aşçılık aralığı başına bir kart (1-50, 50-100, 100-175, 175-225, 225-250, 250-275, 275-300): başlıkta tutulacak balıklar, sağda `Aşçılık 50-100`. Balık → yemek eşleşmeleri ve eşikler oyunun tarif verisinden (`Data/Recipes`); test her tarifin balığı o yemeğe pişirdiğini, aralığın başında öğrenilebildiğini ve sonunda hâlâ puan verdiğini doğrular (`tests/fishcook_spec.lua`).
- **Buradasın kartı** (Aşçılık becerine göre, `FishCook.StepAt`): ne pişirileceği, çantadaki çiğ ve pişmiş sayısı, yemeğin balık dışında istediği (baharat, su; tarif verisinden), bilinmeyen tarif varsa `Eksik tarifler nereden alınacağını gösterir` (bilinen tarifler `Services/Characters`; pencere hiç açılmadıysa söylenmez).
- **Sular** (`FishCook.Waters`): her balığın `Where:Rows`'u birleşir; sadece açık su (balık okulu yer değiştirir), balığın avın en az %5'i olduğu yerler; becerinin yettiği önce, sonra yakın, sonra olası (`Logic.SortWhere`); harita başına bir, en çok 4 düğme. Düğme en yakın balık noktasına yol işareti koyar. `Bu sularda Balıkçılık 130 ile tutulur (yem de sayılır); seninki 64.` Becerin yetmiyorsa uyarı renginde. 275-300 suları 330 ister: yemle ulaşılır.
- Biten kartlar `Tamam`, düğmesiz. Meslek eksikse en üstte `… mesleğini bir eğitmenden öğren`.
- Sadece görünürken dinler (çanta, eşya adları, bölge, beceri; art arda gelenler tek çizim).

## Kamp rehberi (`Camping.lua`, `Data/Guides/Camping.lua`, kullanıcı isteği 2026-11-17)

- Aşçılık sayfasının `Kamp` sekmesi. Kullanıcı "ne işe yaradığını çözemedim" dedi; eski sayfa ateşin "3/5/10 kişi" aldığını söylüyordu, oysa sayı **kamp eşyası** sayısı.
- Üstte kampın ne olduğu, sonra `Nasıl kurulur` adımları: Simple Wood al (çantadaki sayı; yoksa uyarı rengi), Aşçılıkla kamp ateşi kiti yap ve kullan, mesleklerinin kamp eşyalarını ateşin yanına koy (kit 3, 5 ya da 10 eşya alır), başkaları da eşya koyabilir, bir saat bekleme.
- `Kamp ateşi kitleri`: üç kit, Aşçılık 1 / 95 / 205, 3 / 5 / 10 eşya; ilki meslekle gelir, diğerleri planla (Blueprint).
- `Senin kamp eşyaların`: karakterin mesleklerinin eşyaları (beceri 20 / 140 / 300; Aşçılığın 145 / 300; Terziliğin 20'de iki bayrağı), `Diğer mesleklerin getirdikleri`: gerisi, soluk. Her satırda durum (`Camping.State`): `Biliyorsun`, `Becerin yetiyor`, `140 gerekiyor`. Eşya adı ve buff'ı oyundan: üstüne gelince CraftBuddy tooltip'inin altında oyunun eşya tooltip'i.
- **Nasıl öğrenilir** (kullanıcı sorusu 2026-11-17: "Anvil'in tarifi var mı, nasıl öğrenirim?"; `Camping.LearnedBy`): ilk kit Aşçılıkla gelir; her mesleğin ilk kamp eşyası (beceri 20) eğitmenden (istemcinin TeachSpells'i); diğer 26'sı (kademe 2-3 ve iki büyük kit) bir **plandan** (`Blueprint: Anvil` gibi, istemcinin ItemSparse'ı; kullanımı tarifi öğretir: ItemEffect TriggerType 6 → tarif büyüsü). Satırın alt yazısı `Demircilik 140 · Plan: Gilnid · The Deadmines`; durum `Planı bul` (beceri yetiyor, plan yok), `Plan çantanda` (kullan), `eğitmenden` / `Becerin yetiyor`. Tooltip: planın adı, düşürenler, kaynak bilinmiyorsa söyler, planlar takas edilir (müzayede). Hedef düğmesi (◎) zindanın girişine ok koyar (`Camping.Target`); girişi bilinmeyen yerlerde (Forever'ın yeni bölgeleri) düğme yok.
- **Düşürenler:** QuestieDB'nin Forever eşya izlerinden (npcDrops, QuestieDB e1652ce), elle `Data/Guides/Camping.lua`'ya: NPC, bölge (AreaTable ID; adı istemciden) ve zindan girişi (`Data/Recipes/Sources.lua`'daki koordinat; test doğrular). 18 planın kaynağı biliniyor, 8'inin (çoğu kademe 3) bilinmiyor. NPC adı oyunun İngilizce adı (istemci bir yaratığı ID'sinden adlandıramaz).
- **Sonra:** bu bağlantı genel bir veri hattı işi: `build-recipes.lua` Forever tablolarından (ItemEffect TriggerType 6) tarif eşyasını bağlarsa 1249 kaynaksız tariften 1152'si eşyasına kavuşur; büyük bir veri değişikliği olduğu için ayrı iş.
- Veri oyunun tarif tablolarından (yapılan eşya ve tarifin sarıya döndüğü beceri); test her satırı onlarla karşılaştırır (`tests/camping_spec.lua`).

## Yem hatırlatıcısı (`Fishing.lua`, P21-1)

Olta atınca (balıkçılık kanalı başlayınca) ana elde olta varsa (`GetInventoryItemID(16)`, eşya sınıfı 2 / alt sınıf 20) ve oltada geçici büyü yoksa (`GetWeaponEnchantInfo`, V87) ekranın ortasındaki uyarı satırında bir not (`Compat.ScreenMessage`, oyunun kendi hata/uyarı satırı; bildirim kutuları ADR-078 ile kaldırıldı):

- Çantada yem varsa: `Oltanda yem yok · Çantanda: Nightcrawlers ×3` (en güçlüsü: Aquadynamic Fish Attractor 100, Bright Baubles 75, Flesh Eating Worm 75, Nightcrawlers 50, Aquadynamic Fish Lens 50, Shiny Bauble 25). Tekrar en erken 2 dakika sonraki atışta (`Logic.LURE_EVERY`).
- Çantada yem yoksa: bir kez `Çantanda da yem yok`; oltaya yeniden yem takılana kadar tekrar yok.
- **Yem bitti (kullanıcı isteği 2026-11-21):** her atışta oltadaki yemin kalan süresi okunur (`GetWeaponEnchantInfo`) ve süre dolunca (+1 sn, `Logic.LureEndDelay`) bir kez bakılır. Olta hâlâ eldeyse, yem yoksa ve son atış 2 dakikadan yakınsa (`Logic.LureEnded`, `LURE_END_RECENT`) küçük bir ses (`SOUNDKIT.TELL_MESSAGE`) ve uyarı satırında `Yemin bitti: Çantanda: Bright Baubles ×3` (yoksa `Çantanda da yem yok …`). Bu arada yeni yem takıldıysa onun süresi beklenir; savaşta okunamazsa 5 sn sonra tekrar. Hemen sonraki atış hatırlatıcısı aynı şeyi tekrar söylemez. Yem hatırlatıcısının anahtarına bağlı; kapalıyken zamanlayıcı yok.
- Yemi takmak oyuncunun basışı: addon kodu eşyayı oltaya kullanamaz (korumalı eylem). Tek tuşla balığın tuşu takabilir (§Yemi tuşla takma).
- **Ses (kullanıcı isteği 2026-11-23, 1.3.1):** yemsiz atış hatırlatması da küçük bir sesle gelir (`Fishing.LURE_SOUND`, `SOUNDKIT.TELL_MESSAGE`). Kartta `Ses çal` (`lure.sound`, varsayılan açık); kapalıyken iki hatırlatma (yemsiz atış, yem bitti) sadece yazıyla.
- Ayar: Balıkçılık sayfası → ⚙ Ayarlar → `Yem hatırlatıcısı` kartının anahtarı (ilk kurulumda açık, ADR-092). Kapalıyken, güvenli modda ve oltasız hiçbir şey yok.

## Takip hatırlatıcısı (`Tracking.lua`)

- Find Herbs ya da Find Minerals biliniyor ve minimapin takip menüsünde kapalıyken ekranın ortasının biraz üstünde ikonu (`C_Minimap.GetTrackingInfo`). Savaşta, ölüyken ve uçuşta yok. Meslek sayfasındaki `Takip hatırlatıcısı` kartından açılır, `Taşı` ile yeri değişir.
- İkonun etrafında altın bir ışık nefes alır (kullanıcı raporu: ikon soluk duruyordu); hareket azaltılmışsa sabit.
- **Tıklayınca açılır** (kullanıcı isteği 2026-11-13, BuffGlow'daki gibi; ADR-079): her ikonun üstünde oyunun güvenli eylem düğmesi (`Compat.CreateSpellButton`, `type = spell`, büyünün adı ya da ID'si), savaş dışında yapılır. Güvenli düğme savaşta gizlenemez ve taşınamaz: hatırlatıcı `PLAYER_REGEN_DISABLED`'ın kendisinde (kilit başlamadan) gider, savaş boyunca çizilmez, savaş bitince geri gelir. Taşırken düğmeler fareyi geçirir. İpucu: büyünün adı ve `Tık: aç`.
- Test: `tests/tracking_spec.lua`.

## Işıltılar (`Glows.lua`, C4-3, docs/26 §10.7)

> **Kolaylıklar'a taşındı (2026-11-24, ADR-096):** kod `Modules/Conveniences/Glows.lua`, kart Kolaylıklar → Yağmada, ayarlar `modules.Conveniences.glows`. Güncel özet ve öğrenilen görev nesneleri: [13 §Işıltılar](13-FEATURE-CONVENIENCES.md). Aşağıdaki maddeler geçmiş ve ayrıntı olarak geçerli.

- Öndeki maden, bitki, görev nesnesi ya da sandık (oyunun yumuşak etkileşim hedefi, `softinteract`) parlar: nameplate'inin altında `UI.NameplateBeacons` ışığı. Ne olduğu oyunun onun üstündeki imlecinden okunur.
- **Forever imleci dosya ID'si olarak verir** (kullanıcı raporu 2026-11-13: madende ışık yoktu, sadece oyunun kendi parlatması): `Glows.CURSOR_FILES` `interface/cursor/*.blp` ID'lerini tanır (mine 131025, gatherherbs 131018, quest/questinteract, pickup/lootall/openhand/picklock, "unable" ve 2x sürümleri; wago.tools dosya listesi). Yol ya da atlas adı gelirse kelimelerinden okunur.
- Düğüm ışığı cesetinkinin `Glows.SCALE` (1,8) katı ve güçlü: altında iki kat geniş ikinci bir hale, daha parlak nefes (`strong`). Beceri yetmiyorsa gri ve sakin.
- **Nameplate ayarları artık tutulmuyor** (kullanıcı raporu 2026-11-14: `SoftTargetNameplateInteract` önündeki ganimetli cesede can barıyla nameplate veriyordu; Forever nesnelere zaten nameplate vermiyor). Aşağıdaki nameplate araması, istemci bir gün nesneye nameplate verirse diye duruyor.
- Nameplate aranırken önce `softinteract` sorulur; yoksa ekrandaki nameplate'ler arasında birimi o nesnenin GUID'i olan aranır (`Compat.GetNamePlateByGUID`; kullanıcı raporu 2026-11-14: iki ayar tutulduğu halde `softinteract` ile nameplate bulunamadı). Tutulan ayarlar: `SoftTargetNameplateInteract = 1`, `nameplateGameObjectMaxDistance = 40` ve oyunun kendi etkileşim ikonu (`SoftTargetIconGameObject = 1`, `SoftTargetIconInteract = 1`: nesnenin üstünde kazma ya da çiçek; ayrı sahibi `Professions.glows.icon` altında, sadece öndeki nesnenin türü açıkken tutulur, kapalı bir tür, posta kutusu ya da yaratık önündeyken oyuncunun kendi değerine döner. Kullanıcı raporu 2026-11-14: Bitkiler kapalıyken bitkide yine çiçek çıkıyordu, çünkü ikon oyunun ve her nesnede çıkar), ve uzaktan görünsün diye `SoftTargetInteractRange = 60`, `SoftTargetInteractRangeIsHard = 0` (kullanıcı raporu 2026-11-14: ikon sadece çok yakında çıkıyordu; Lueur da 60 yapar; etkileşim tuşu yine sadece erişimde çalışır). **Geniş açı** (`glows.wide`, varsayılan açık; kullanıcı kararı 2026-11-14): nesne sadece bakılan yönde değil her yanda aranır (`SoftTargetInteractArc = 2`, balık tuşunun şamandıra için tuttuğu değer). Etkileşim tuşu da o nesneye gider; yan yana düğümlerde istemeyen kapatır. Kullanıcı raporu 2026-11-14: Forever'da öndeki nesne bu ayarlarla ve dost nameplate ayarlarıyla da nameplate almadı ("ekrandaki nameplate 0"; `nameplateShowFriends` Forever'da yok); ışık asılamıyor, nesneyi oyunun ikonu işaretliyor. **Tek işaret** (0.2.31, kullanıcı isteği 2026-11-16: ortada ışık, üstünde oyunun ikonu, ikisi birden): ışık nesnenin nameplate'ine asılınca o nameplate'teki oyun ikonu (`plate.UnitFrame.SoftTargetFrame`, `Compat.GetSoftTargetIconFrame`) saydam yapılır (sadece alpha; ayar tutulmaya devam eder, nesneye nameplate'i o veriyor olabilir). Işık asılamazsa nesneyi yine oyunun ikonu işaretler. Alpha geri verilir: başka nesne, ışıltılar kapanınca, savaş, nameplate havuza dönünce (`NAME_PLATE_UNIT_REMOVED`, önce geri ver sonra bir kare sonra yeniden bak). `/craftbuddy debug nameplates` istemcinin nameplate, soft target ve outline ayarlarını değerleriyle listeler (`C_Console.GetAllCommands`) (Lueur da bunu tutar) ışıltılar çalışırken `CVarGuard` ile tutulur (kullanıcı raporu 2026-11-13: maden tanınıyordu ama nameplate'i yoktu, ışık çıkmadı; doğrulanmadı).
- **Toplama tuşu** (`glows.key`, varsayılan yok; kullanıcı isteği 2026-11-14: "madene 2-4 kez sağ tık gerekiyor, tek tuşla yapabilir miyiz"): oyuncunun seçtiği tuş, önünde becerinin yettiği bir maden, bitki ya da sandık varken oyunun etkileşim tuşu olur (`SetOverrideBinding` → `INTERACTTARGET`, balık tuşu gibi; oyuncunun tuş atamalarına yazılmaz); başka zamanlarda ona atanan şeyi yapar. Her basış bir kazma: oyun her vuruş için oyuncunun basışını ister, basılı tutulan tuş da tekrarlamaz (kendi kendine kazan addon bot sayılır). Savaş başlamadan (`PLAYER_REGEN_DISABLED`) ve ışıltılar kapalıyken bırakılır. Tuş, balık tuşu gibi Işıltılar kartından seçilir.
- **Görev nesnesi** (kullanıcı raporu 2026-11-14: görev nesnelerinde ikon çıkmıyordu, maden çalışıyordu): imleç tek başına söylemiyor; çoğu görev nesnesi "eline al" imlecini gösteriyor, bu da sandık sayılıyor ve sandıklar varsayılan kapalı. Maden ya da bitki olmayan bir nesnenin adı görev günlüğündeki bitmemiş bir hedefin metninde geçiyorsa (ya da hedefin nesnesi adında geçiyorsa: "Gnoll Paw: 3/8", "0/6 Bundle of Wood") görev nesnesidir (`Glows.IsQuestObject`, `Compat.GetQuestObjectiveTexts`; `QUEST_LOG_UPDATE` ile tazelenir). `/craftbuddy debug glows` öndekinin adını ve görev günlüğüyle eşleşip eşleşmediğini de yazar.
- **Görev nesnesinde tuş yok** (kullanıcı kararı 2026-11-14): toplama tuşu sadece maden, bitki ve sandıkta etkileşir (`Glows.KeyFor`); görev nesnesinin çevresinde savaş ya da kullanılacak bir yetenek olabilir. Bir sürüm denenen ayrı görev tuşu kaldırıldı.
- **Platynator** (kullanıcı bildirimi 2026-11-22: uzaktan yine kazma çıkıyor, yaklaşınca gidiyor): Platynator soft target ikonunu kendisi çizer ve `SoftTargetIconInteract` ayarını sadece nameplate gelince ve öndeki nesne değişince okur. Yüklüyse (`Glows.ICON_ADDONS`) ikon ayarı baştan kapalı tutulur (`ICON_BEACON_CVARS`; nesne nameplate'ini `SoftTargetIconGameObject` ile yine alır), yoksa kazmayı uzaktan çizip nesne değişene kadar bırakmaz.
- **Savaşta da göster** (`glows.combat`, varsayılan kapalı; kullanıcı isteği 2026-11-14): ışık ve oyunun ikonu savaşta kalır, ayarlar savaş başında bırakılmaz. Toplama tuşu savaşta hiç toplamaz: kilitten önce (`PLAYER_REGEN_DISABLED`) bırakılır, savaş bitene kadar bağlanmaz.
- Savaş bitince (kullanıcı raporu 2026-11-14: madende bir dövüşten sonra ikon yoktu, ayarlar oyunun kendi değerlerindeydi): `CVarGuard`'ın savaşta reddedilen geri yazmaları bekletip savaş sonunda yapan adımı (`FlushReleased`) artık sadece bırakılmış (sahibi olmayan) ayarları geri alır; ışıltıların savaş bitince tekrar tuttuğu ayarlara dokunmaz. Önce hepsini geri alıyordu.
- **Çark yok, sadece ışık ve ortasında işaret (kullanıcı isteği 2026-11-21):** ışık nesnenin nameplate'ine asılınca oyunun ikonu (çark, kazma, çiçek) gider: `SoftTargetIconInteract = 0` tutulur, `SoftTargetIconGameObject = 1` kalır (`Glows.ICON_BEACON_CVARS`). Forever'ın arayüz kaynağına göre (`Gethe/wow-ui-source` `forever`, `Blizzard_NamePlates.lua` `UpdateSoftTargetIconInternal`) plakadaki ikonu sadece `SoftTargetIconInteract` gösterir; `SoftTargetIconGameObject` Lua'da hiç okunmaz, nesneye plakayı veren istemcinin kendisidir. İkonu saydamlaştırmak (2026-11-16) çarkı kaldırmamıştı. Oyun plakadaki ikonu sadece öndeki nesne değişince yeniden çizer, ayar değişince değil (kullanıcı raporu 2026-11-21: kazma uzaktan görünüyor, yaklaşınca gidiyordu); bu yüzden ışık asılınca ikon dokusu hemen gizlenir (`Compat.HideSoftTargetIcon`, oyunun aynı ayarla yapacağı şey). Işık asılamazsa (plaka yok) oyunun ikonu yine tek işarettir (`ICON_CVARS`, ikisi de `1`).
- **Uzaktan da parlak (kullanıcı raporu 2026-11-21):** oyun, nesne erişim mesafesine girene kadar "yapamazsın" imlecini gösteriyor; ışık uzaktan gri ve hareketsiz, yakında parlaktı. Maden ya da bitkinin adı `Data/GatherNodes.lua`'da varsa (klasik eşikler: Copper Vein 1 … Rich Thorium Vein 275, Peacebloom 1 … Black Lotus 300) ve Madencilik/Bitki Toplama rütben yetiyorsa ışık parlak kalır (`Glows.SkillAllows`); gerçekten yetmiyorsa gri. Listede olmayan (Forever'ın kendi) düğümlerde oyunun imleci geçerli. `/craftbuddy debug glows` doğruladı (2026-11-21): aynı Iron Deposit uzakta `Cursor Crosshair_UnableMine_64`, yakında `Cursor Crosshair_Mine_64`.
- **Kazma mesafesinde daha parlak (kullanıcı isteği 2026-11-21):** becerinin yettiği düğüm erişim dışındayken (oyunun "yapamazsın" imleci) aynı renkte ama `Glows.FAR_SCALE` (×0,8), ikinci halesiz, soluk ve hareketsiz (`Glows.FAR`, `calm`; 1.2.2-alpha.1'deki sadece küçük görünüm yakındakine fazla benziyordu); erişime girince büyür, ikinci geniş hale ve daha parlak nefes (`Glows.LOOK`, `strong`): tıklayınca toplanacağı belli olur.
- **Oyunun ikonu uzaktan da yok (kullanıcı raporu 2026-11-21):** ayar `0` iken bile kazma uzaktan görünüyordu; oyun ikonu, ayarın yeni değerini henüz duymadan çizip öndeki nesne değişene kadar yeniden çizmiyordu. CraftBuddy oyunun `NamePlateDriverFrame:UpdateSoftTargetIconInternal`'ının ardına takılır (`hooksecurefunc`, `Compat.HookSoftTargetIcon`): ışığın asılı olduğu plakada her güncellemeden sonra ikon gizlenir; ayrıca bir kare sonra bir kez daha.
- `/craftbuddy debug glows`: öndeki nesne, imleç (ID ya da atlas adı), tür, nameplate var mı, iki ayarın değeri ve ışık takılı mı.

## Deri yüzülebilir ceset (`Skinning.lua`, P31, ADR-065)

Kullanıcının isteği (2026-11-06): oyuncu Skinning biliyorsa yerdeki ceset deri yüzülebilirse parlasın, bir işaret çıksın; göze güzel ve sade olsun, ayarlardan açılıp kapansın. Araştırma: Forever'da bunu yapan hazır bir addon yok. En yakını **Forever Loot Sparkles** (conoar; içinde ganimeti kalan cesetlere ve maden/bitkiye ışıltı, Lueur'dan uyarlama): yöntemi Forever istemcisinde denenmiş (oyunun etkileşim hedefi ve onun nameplate'i). Retail'deki **There They Are** canlı canavarlar için "yüksek değerli deri" ünlemi koyuyor; **MySkinningReminder** ekranın ortasında bir ikon, **SkinningTooltip** tooltip'te deri listesi gösteriyor. Hiçbiri cesedin üstünde değil.

```
        ✦                     Plainstrider          ← oyunun nameplate'i (ad, boş can barı)
      ░░▒▒░░                  [▁▁▁▁▁▁▁▁▁▁▁▁]
   ✦ ░▒[post]▒░                   ░▒[post]▒░        ← CraftBuddy'nin işareti, cesedin üstünde
      ░░▒▒░░  ✦
   yüzebilirsin: altın, parlar     becerin yetmiyor: gri, hareketsiz
```

**Nerede:** Cesedin kendi nameplate'i yoktur. İşaret, oyunun etkileşim hedeflerine verdiği nameplate'lere asılır (04 §4.2b):

- İşaret çalışırken, savaş dışında CraftBuddy `SoftTargetNameplateInteract = 1`'i `CVarGuard` ile **sadece önünde yüzülebilir bir ceset varken** tutar (`Professions.skinning.plate`), başka zaman oyuncunun kendi değerine bırakır. Kullanıcı raporu 2026-11-14: ayar sürekli tutulunca ganimeti olan her cesette boş can barlı nameplate görünüyordu. Önceden sürekli tutuluyordu (P31-7, kullanıcı isteği 2026-11-06: aynı anda birden çok ceset parlasın); artık birden çok ceset sadece önünde yüzülebilir biri varken parlar. Önündeki ceset (`softinteract`) nameplate alır; oyun nameplate'ini açık bıraktığı **her** ceset de işaret alır, böylece birden çok ceset aynı anda parlar (Forever Loot Sparkles bu ayarla ganimeti kalan her cesette nameplate kaldığını gördü; Forever'da doğrulanacak, V130). Yan etki: önündeki bir NPC ya da nesne de oyunun nameplate'ini gösterebilir (kartta yazar).
- Savaş başlarken bırakılır (istemci savaşta bu ayarı kilitler; açık kalsa savaş boyunca her cesette %0 canlı nameplate kalırdı), savaş bitince yine tutulur. Oyuncu ayarı kapatırsa CraftBuddy, kart kapatılıp açılana kadar tekrar yazmaz; kartta `Ceset nameplate'leri kapalı`.
- Etkileşim hedeflemesi (`SoftTargetInteract`, oyunun "Enable Interact Key" ayarı) işaret açıkken `3`'te tutulur (`Professions.skinning`), oyuncununki zaten `2` veya `3` değilse. Kapatınca, modül kapanınca, güvenli modda ve çıkışta oyuncunun değeri geri gelir. Menzil ve yay (arc) ayarlarına dokunulmaz: önündeki yakın ceset.
- Tek tuşla balık da `SoftTargetInteract`'ı tutar; `CVarGuard` artık bir ayarı birden çok sahibin tutmasına izin verir: ayar, hepsi bırakınca geri döner (P31).
- Başka bir nedenle nameplate'i olan cesetler (oyuncunun ayarları, bir addon) de işaret alır. Oyun yumuşak hedefin nameplate'ini bir `nameplateN` olarak bildirmezse işaret doğrudan `softinteract`'ın nameplate'ine asılır.

**Ne zaman (`Logic.SkinVerdict`):**

- Birim ölü (`UnitIsDead`), oyuncu değil ve tooltip'i **Skinnable** diyor (`UNIT_SKINNABLE_LEATHER`, istemcinin kendi metni: her dil, V131). `Requires Herbalism`, `Requires Mining`, `Requires Engineering` diyen cesetler (bitki, taş, mekanik) bu işaretin değil. Tooltip satırı yoksa oyunun o cesedin üstündeki imleci karar verir (`SetUnitCursorTexture` CraftBuddy'nin gizli dokusuna: `Interface\Cursor\Skin` → yüzülebilir, `UnableSkin` → beceri yetmiyor; mühendislik ve savaş alanı imleçleri değil; V132).
- Gereken beceri seviyeden (`Logic.SkinningRequired`, CMaNGOS `Spell::CheckCast`): beceri 100'ün altındayken `(seviye − 10) × 10`, 100'den sonra `seviye × 5`, en az 1. Boss'un seviyesi bilinmez (`-1`): o zaman gri imleç = yetmiyor.
- Sonuç: `ready` (altın, parlar), `low` (gri, hareketsiz; ayar `Becerin yetmiyorsa gri`, varsayılan açık; kapalıyken hiç işaret yok) ya da hiçbir şey.
- Sunucu cesedi ganimeti bitince yüzülebilir yapar: yağma penceresi kapanınca (`LOOT_CLOSED`, 0,2 sn sonra) ve yakında bir ceset ya da ceset nameplate'i varken 0,4 sn'de bir bakılır (`Skinning.TICK`); başka biri yağmalayınca da yakalanır. Yüzülünce işaret gider.

**Kurallar:**

- Sadece karakter Skinning biliyorsa (`C_SkillInfo`, beceri hattı 393). Öğrenince kendiliğinden başlar (`CRAFTBUDDY_PLAYER_CHANGED("professions")`).
- Savaşta işaret yok; savaş bitince geri gelir.
- **Görünüm** (kullanıcı isteği 2026-11-22: "en üstteki renkli deri simgesi kalsa, nameplate gitse, altındaki simge gitse"): işaret, oyunun o an cesedin üstünde gösterdiği imlecin kopyası (`SetUnitCursorTexture`; yoksa `Interface\Cursor\Skin` 131035 / `UnableSkin` 131062), oyunun soft target ikonunun yerinde (nameplate'in üstü: 24 px, alt kenarı tepeden 8 px aşağıda; Platynator da kendi ikonunu oraya koyar, `UI.NameplateBeacons.GAME_ICON`), biraz daha büyük (`Theme.size.beaconFile`). Erişince renkli ve parlıyor; uzaktan oyun griyse gri ve ışıksız kalıyor (kullanıcı isteği 2026-11-22: "bir tık büyütüp glowlatabilir miyiz; uzaktayken gri gözüküyor onu bozma"); beceri yetmiyorsa gri. Blizzard unit frame'in alpha'sını durum güncellemesinde (`CompactUnitFrame_UpdateCenterStatusIcon`: birim atanınca, menzil, faz) geri yazar; `Compat.HidePlateUnitFrame` bu fonksiyona bir `hooksecurefunc` son kancasıyla tuttuğu frame'leri yeniden görünmez yapar (kullanıcı bildirimi 2026-11-22: nameplate hâlâ görünüyordu). Bir nameplate addonu Blizzard'ın unit frame'ini almışsa (Platynator onu kendi gizli frame'ine taşır, nameplate'i kendisi çizer) frame'e dokunulmaz: o addonun nameplate'i görünür kalır, Nameplate'te bir addon imlecin ikonunu zaten gösteriyorsa (Platynator ikonunu nameplate'in kendi dokusu olarak, imlecin atlas'ıyla çizer; `Compat.FindPlateCursorIcon` sadece okur) CraftBuddy kendi postunu çizmez, sadece ışığı o ikonun arkasına koyar; ikon yoksa kendi büyük postunu gösterir (kullanıcı isteği 2026-11-22: "platynator simgesi çıkıyosa gizleyelim, çıkmıyosa göstersin"). Her güncellemede bakılır: Platynator ikonu sadece öndeki ceset için gösterir. Platynator ölü hedefe (az önce öldürdüğün, hâlâ hedefteki canavar) tam nameplate çizer; hedef değilse sadece ikonu. Cesedin nameplate'inin Blizzard unit frame'i (`plate.UnitFrame`) işaret üstündeyken görünmez (sadece alpha; `UI.NameplateBeacons` `hidePlate`), işaret gidince, savaş başlamadan ve nameplate oyunun havuzuna dönerken eski alpha'sına döner. Nameplate addonunun kendi frame'lerine dokunulmaz.
- **Deri yüzme tuşu** (`skinning.key`, varsayılan yok; kullanıcı isteği 2026-11-22: "buna da tuş atabilir miyiz"): toplama tuşunun aynısı. Önünde becerinin yettiği bir ceset (`ready`, gri değil) varken oyuncunun seçtiği tuş oyunun etkileşim tuşu olur (`SetOverrideBinding` → `INTERACTTARGET`, kendi sahip frame'iyle; oyuncunun tuş atamalarına yazılmaz); başka zamanlarda ona atanan şeyi yapar. Toplama tuşuyla aynı tuş olabilir: ikisi de aynı eylemi bağlar. Savaş başlamadan (`PLAYER_REGEN_DISABLED`) ve işaret kapalıyken bırakılır. Tuş kartın içinden seçilir.
- Ayar: Meslekler → Toplama → `Deri yüzülebilir cesetler` kartının anahtarı (varsayılan **kapalı**, ADR-044) ve `Becerin yetmiyorsa gri`. Genel bakış'ta `professions.skinning` (ilk kurulumun hazır ayarlarında yok). Kapalıyken hiçbir şey dinlenmez.
- Kartta: deri yüzme bilinmiyorsa `Karakterin henüz deri yüzemiyor`; oyuncu etkileşim hedeflemesini sonradan kapattıysa `Etkileşim hedeflemesi kapalı` (CraftBuddy tekrar açmaz; kartı kapatıp açmak açar); **Forever Loot Sparkles** veya **Lueur** yüklüyse sarı bant: aynı ayarları değiştiriyorlar, nameplate gidip gelebilir.
- Oyunun nameplate'i Blizzard'ındır: ceset adı ve boş can barı görünür (Forever Loot Sparkles'ta da öyle). CraftBuddy onu değiştirmez.
- `/craftbuddy debug skinning`: çalışıyor mu, beceri, savaş, iki ayarın değeri ve tutulan, işaret sayısı; yumuşak hedef: GUID, ölü mü, tooltip satırı, imleç, seviye, gereken beceri, karar, nameplate'i var mı (V130–V132).

## `Services/CVarGuard.lua` (ADR-041)

Oyuncunun ayarını geçici olarak değiştiren her şey buradan geçer: Meslekler (soft target, ses) ve Savaş Yazısı (hasar sayılarının boyutu ve hareketi, 23).

- `CVarGuard:Apply(owner, { name = value })`: istemcide olan her CVar için ilk değeri saklar (sahibi ne olursa olsun ilk saklanan kazanır), yeni değeri yazar. `CVarGuard:Release(owner)`: o sahibin CVar'larını saklanan değere döndürür.
- **Birden çok sahip (P31):** iki sahip aynı CVar'ı tutarsa ayar ikisi de bırakınca geri döner; biri bırakınca hâlâ tutanın değeri yazılır (tek tuşla balık ve deri yüzme işareti ikisi de `SoftTargetInteract`'ı tutar).
- **Sessiz enchant (2026-11-28, kullanıcı raporu "her basışta tak tak tak"):** Enchant düğmesi basarken (`PreClick`, makro boş değilse) `Professions.enchantQuiet` sahibi `Sound_EnableSFX`'i `0` tutar; son basıştan `Guide.QUIET_FOR` (0,6 sn) sonra bırakır. Meslek penceresinin Create düğmesi ve "eskisinin yerine geçsin mi?" sorusunun açılıp kapanması ses çıkarmaz. Enchanting ayarlarında **Sessiz basış** (`guide.enchantQuiet`, varsayılan açık) kapatır.
- **Kalıcı:** saklanan değerler `CraftBuddyDB.cvarGuard`'da. Oyun çökerse ya da CraftBuddy dönmeden kapanırsa, bir sonraki girişte değer hâlâ CraftBuddy'nin yazdığıysa eskisi geri yazılır.
- **Oyuncu kazanır:** tutulan bir CVar'ı oyuncu (veya başka bir addon) değiştirirse (`CVAR_UPDATE`, değer CraftBuddy'ninki değil) CraftBuddy o CVar'ı bırakır, geri yazmaz.
- **Savaş:** istemci bir yazmayı reddederse ve savaştaysa iş `PLAYER_REGEN_ENABLED`'a bekler.
- Çıkışta (`PLAYER_LOGOUT`) tutulan her şey döner.
- `/craftbuddy reset` CraftBuddyDB'yi silse de oturum tuttuklarını unutmaz: liste geri konur, sonra yine geri yazılabilir.
- `/craftbuddy debug cvars`: tutulan CVar'lar, sahipleri, saklanan ve yazılan değerler.

## Toplama oturumu (`Sessions.lua`, `Hud.lua`)

**Sandıkların değeri (kullanıcı isteği 2026-11-21: "trunk'lar değersiz görünüyor, içinden 20-40 silver çıkıyorsa 30 deriz"):** kendi fiyatı olmayan, balıkla çıkan bir kap (Iron Bound Trunk, Heavy Crate, kilitli sandıklar, şişkin balıklar …) içinden ortalama çıkanla değerlenir (`Prices:ContainerValue`, kaynak `"estimate"`, tooltip `Tanesi: ≈ 16 s (içinden ortalama çıkan)`). Veri `Data/Containers.lua` (`tools/build-data/cmangos-containers.js`, CMaNGOS `item_loot_template` + `reference_loot_template`, CMaNGOS'un zar kuralıyla beklenen adetler, satıcı fiyatı, `minMoneyLoot … maxMoneyLoot`'un ortası): kabın parası ve her içeriğin satıcı değeri; en değerli 12 içerik (değerin %1'inden azı değil) oyunda bugünkü fiyatla (müzayede ayarındaysa Auctionator) yeniden fiyatlanır. Kilitli sandıklar açılırsa diye sayılır. 21 kap; örnek: Iron Bound Trunk ≈ 16 s, Mithril Bound Trunk ≈ 31 s (satıcıya göre). Kabın kendi satıcı fiyatı tahminden küçükse tahmin geçer (kullanıcı raporu 2026-11-21: bir sandık 2 copper görünüyordu).

**Açılan sandık (kullanıcı isteği 2026-11-21: "açınca içinden çıkanların değeri gelsin"):** oturum bir kap tutarken (`Data/Containers.lua`'da, yoksa oyunun tooltip'i `<Right Click to Open>` diyorsa: Forever'ın kendi sandıkları, `Compat.IsItemOpenable`) oturumun saymadığı bir yağma penceresi bekletilir; kapandıktan 1 sn sonra (`Sessions.OPEN_CHECK`) tutulan bir kap çantada bir eksikse açılmıştır: alınan eşyalar ve para oturuma girer, kap oturumdan düşer (`s.opened` sayılır; "Hepsi" oturumunda pencere zaten sayıldığı için yalnız kap düşer). Kap azalmadıysa (bir yaratığın yağması) bekletilen hiçbir şey sayılmaz. Açılmamış kap ortalama içeriğiyle değerlenmeye devam eder.

**Türler:** `fishing` (Balıkçılık), `mining` (Madencilik), `herbalism` (Bitki Toplama), `skinning` (Deri Yüzme), `all` (Hepsi: her yağma ve para).

**Başlatma:** Meslekler sayfası → tür + `Başlat`; `/craftbuddy session start [fishing|mining|herbalism|skinning|all]`; kısayol `Oturumu başlat / durdur` (tür: son seçilen); ayar `İlk atışta balıkçılık oturumu başlat` (varsayılan kapalı). Oturum karakter başına `CraftBuddyCharDB` içinde: `/reload` ve çıkış-giriş sonrası devam eder. Duraklat / sürdür; süre duvar saatiyle (`time()`).

**Neyi sayar (`Logic.SourceOf`, `Logic.Counts`):** yağma penceresi açılınca (`LOOT_READY`, yoksa `LOOT_OPENED`) kaynağı:

- `IsFishingLoot()` → `fishing`
- son 3 sn içinde başarılı bir toplama büyüsü (`UNIT_SPELLCAST_SUCCEEDED`, adı Mining / Herb Gathering / Skinning, `Data.Professions` ID'lerinden) → o meslek
- değilse → `other`

Oturumun türü kaynağı kabul ederse (`all` her şeyi) pencerenin eşyaları alınır (`GetLootSlotLink`, adet), **slot boşaldıkça** (`LOOT_SLOT_CLEARED`) sayılır: çanta doluysa alınmayan sayılmaz. Bir pencereden ilk eşya alınınca yakalama (`catches`) bir artar. Para: pencere açıkken ve kapanınca `GetMoney()` farkı. Balıkçılıkta ayrıca atış sayısı (`casts`) tutulur: isabet oranı = yakalama / atış.

**Değer (`Services/Prices.lua`, `Logic.PickPrice`):** ayar `Değer`:
- `Müzayede` (varsayılan): Auctionator yüklü ve fiyatı biliyorsa `Auctionator.API.v1.GetAuctionPriceByItemID("CraftBuddy", itemID)`; bilmiyorsa satıcı fiyatı.
- `Satıcı`: her zaman satıcı fiyatı (`GetItemInfo`'nun 11. dönüşü).
- Auctionator yumuşak entegrasyondur (12 §3, `auctionator`): Ayarlar → Uyumluluk'tan kapatılabilir.
- Toplam = Σ adet × fiyat + para. Saatlik: toplam / saat (ilk 60 sn `—`).

**Geçmiş:** durdurulan oturum (en az bir eşya ya da 60 sn) geçmişe yazılır: tür, başlangıç, süre, eşyalar, yakalama, atış, para ve **o anki fiyatlarla değer**. En fazla 30 kayıt (`Logic.HISTORY_MAX`), en yeni üstte.

**Silah alınca biter (P36, ADR-069, kullanıcı isteği 2026-11-11: "fishing session'ı oyuncu eline silah alınca otomatik durdursun; 1 dakika beklesin, sonra o ekranı da kapatsın"):**
- Balıkçılık oturumu varken (çalışıyor ya da duraklatılmış) sadece ana el izlenir (`PLAYER_EQUIPMENT_CHANGED`, yuva 16). Oraya olta olmayan bir silah (eşya sınıfı 2, alt sınıf 20 değil; `Logic.WeaponEndsSession`) gelince oturum durur: geçmişe yazılır, sohbette `Eline silah aldın, oturum bitti: …`.
- Boşalan el (olta çıkarıldı), yan el, olta yeniden takılması bir şey yapmaz. Madencilik, bitki toplama, deri yüzme ve `Hepsi` oturumları silahla bitmez.
- Oturum penceresi sonucu **1 dakika** gösterir (`Logic.SESSION_LINGER`, `Sessions:Finished()`): başlıkta `Balıkçılık · bitti`, süre oturumun uzunluğunda durur, duraklat düğmesi yok, durdur düğmesinin yerinde × (hemen kapatır); başlığın tooltip'i bir dakika sonra kendiliğinden kapanacağını söyler. Bir dakika sonra pencere kapanır. Bu arada yeni bir oturum başlarsa pencere hemen onu gösterir.
- Geçmişe yazılmayacak kadar kısa ve boş oturum (60 sn'den az, hiçbir şey yok) durur ve pencere hemen kapanır.
- Elle durdurmak (düğme, `/craftbuddy session stop`, kısayol) bugünkü gibi pencereyi hemen kapatır. `/reload` bekleyen bir dakikayı unutur (pencere gelmez).
- Ayar: Toplama oturumu kartında `Silah alınca bitir` (`sessions.autoStop`, **varsayılan açık**: kullanıcının açıkça istediği davranış, ADR-069).

### Oturum penceresi (`Hud.lua`)

```
┌ [🎣] Balıkçılık ───────────── 0:42:10  ⏸ ■ ┐
│ Yakalanan 42 · 60/sa · isabet %89          │
│ Değer 3g 12s · 4g 45s/sa                    │
│ Balıkçılık 125/150 · +5 · Eğitmende Expert  │  beceri (P21-2)
│ [ikon]23 [ikon]12 [ikon]7 [ikon]2           │  en değerli 6 eşya, adetiyle
└────────────────────────────────────────────┘
```

- **Beceri satırı (P21-2):** oturumun mesleği öğrenilmişse `Meslek rank/max`, bu oturumda kazanılan puan (`+5`; başlangıç `skillStart`, oturum başlarken okunur) ve eğitmenin şimdi öğretebileceği sonraki rütbe (`Data.ProfessionTiers`, Hizmetler'in eğitmen hatırlatıcısıyla aynı kural: sınırda, `at` puanına ve seviyeye ulaşınca). `Tüm yağma` türünde ve öğrenilmemiş meslekte satır yok. `SKILL_LINES_CHANGED` ile yenilenir (sadece pencere görünürken dinlenir). Geçmiş satırının tooltip'inde `Beceri 120 → 125`.

- Oturum varken görünür (ayar `Oturum penceresi`, varsayılan açık); duraklatılınca başlıkta `Duraklatıldı`. Silahla biten balıkçılık oturumundan sonra bir dakika daha, `… · bitti` başlığıyla (§Silah alınca biter).
- Sürüklenir (UI.Movable, `modules.Professions.hud`), kilitlenir, ölçeklenir. Sağ tık: Duraklat/Sürdür, Durdur, Kilitle, Ayarlar.
- Eşya ikonunun üstüne gelince `CraftBuddyTooltip`: ad, adet, birim ve toplam değer, kaynak (Müzayede/Satıcı).
- Sadece görünürken 1 sn'lik ticker (süre); veri değişince hemen boyanır.

## Sayfa (`Page.lua`)

```
Meslekler
Tek tuşla balık, ses güçlendirici ve toplama oturumları
┌ TEK TUŞLA BALIK ───────────────────────────────── [●] ┐
│ Tuş: F                                    [Tuş ata] [Kaldır] │
│ Önce yemi tak                                           [○] │
│ Nasıl: bas → olta; sesi duyunca bas → çek                     │
│ (Balıkçılık bilinmiyor / benzer addon yüklü satırları)         │
└───────────────────────────────────────────────────────┘
┌ SES GÜÇLENDİRİCİ ──────────────────────────────── [●] ┐
│ Balık tutarken ses · Müziği ve ortamı kıs · Arka planda da duy │
└───────────────────────────────────────────────────────┘
┌ YEM HATIRLATICISI ─────────────────────────────── [●] ┐
│ Yemsiz olta atınca: çantadaki en iyi yemi söyler              │
└───────────────────────────────────────────────────────┘
┌ DERİ YÜZÜLEBİLİR CESETLER ─────────────────────── [●] ┐
│ Becerin yetmiyorsa gri · Nasıl çalışır                         │
└───────────────────────────────────────────────────────┘
┌ TOPLAMA OTURUMU ────────────────────────────────────────┐
│ Tür [Balıkçılık ▾] [Başlat] | Şimdi: … [Duraklat] [Durdur]     │
│ Oturum penceresi · İlk atışta başlat · Değer [Müzayede|Satıcı] │
│ Kilitle · Ölçek · Konumu sıfırla                              │
└───────────────────────────────────────────────────────┘
┌ GEÇMİŞ ─────────────────────────────────────────────────┐
│ [🎣] Balıkçılık · 26 Eki 14:02 · 0:42      3g 12s · 4g 45s/sa │
│ …                                              [Geçmişi temizle] │
└───────────────────────────────────────────────────────┘
```

- **Benzer addonlar** (`Professions.OTHER_ADDONS`, sadece yüklü olmaları okunur): ForeverOneKeyFishing / BudgetFishing, Fishing-OneKey, Angleur, FishingBuddy. İkisi aynı tuşa override koyarsa en son koyan kazanır; hata olmaz.
- Güvenli modda bilgi satırı; kartlar çalışmaz.

## Meslek eşyaları (`Items.lua`, kullanıcı isteği 2026-11-14)

Balıkçılık, Madencilik, Bitki Toplama ve Deri Yüzme sayfalarında `Eşyalar` sekmesi: o mesleğin becerisini artıran eşyalar, ne kadar artırdıkları ve nereden alındıkları.

```
Gear, lures and enchantments that raise your Fishing
[icon] Nat Pagle's Extreme Angler FC-5000                      +25   [⌖]
       Quest · Nat Pagle · Dustwallow Marsh
[icon] Strong Fishing Pole                         You have it  +5   [⌖]
       Vendor · Old Man Heming · Stranglethorn Vale
[icon] Enchant Gloves - Fishing                                  +2
       An enchanter puts it on gloves · Enchanting 145
```

- **Veri:** `tools/build-data/cmangos-profession-items.js` CMaNGOS classic-db dökümünden giyince (`spelltrigger 1`) becerinin artıran eşyaları (`spell_template` aura 30, misc = meslek), kullanınca artıran yemleri (efekt 54, istemcinin `SpellItemEnchantment` tablosundaki 263–266 enchant'ları) ve eldiven enchant'larını (efekt 53, 844/845/846/865/906/909) bulur → `tools/build-data/cmangos/profession_items.lua`. `build-recipe-sources.lua` bunları okur, satıcı/düşüş/nesne/görev yerlerini QuestieDB'den ekler ve `Sources.lua` içine `profItems[skill line]` yazar.
- **Forever'a özel ekipman** (Miner's Workgloves, Master Angler's Fishing Hat...): istemcide beceri büyüleri var ("Mining 02".."Mining 04", "Master Forager") ama eşyaya bağlanmıyor, QuestieDB'de de yok. `FOREVER_ITEMS` (adına göre seçilmiş) listesindeki eşyanın bonusu oyunda tooltip'inden okunur (`Compat.GetItemSkillBonus`); tooltip'i mesleği anmayan eşya gösterilmez. Nereden çıktığı "henüz verimizde yok" yazar.
- Üretilen eşya (Goblin Mining Helmet, Herbalist's Gloves) üreten meslek ve becerisiyle; enchant, Enchanting tarifinin becerisi ve formülün nereden alındığıyla.
- Sıra: giyilen eşyalar (bonusu büyük önce), yemler, enchant'lar (`Logic.ProfessionItems`). Sende olan (çanta, banka ya da üstünde: `Compat.HasItem`) "Sende var" der. Satırın üstüne gelince oyunun eşya tooltip'i bizimkinin altında; ok en yakın yere waypoint koyar (Eksik tarifler'in `Target`'ı).
- **Tooltip'ten öğrenilenler** (kullanıcı raporu 2026-11-14: "smelting pants galiba"): Forever'ın istemcisinde `Improved Smelting 01` büyüsü var (aura 4, 25) ama hiçbir eşyaya bağlı değil. Oyuncunun gördüğü her eşya tooltip'inde `Equip:` ya da `Use:` satırı bir mesleği (`Items.WORDS`; eritme Madencilik'in) anıyorsa eşya hesap genelinde hatırlanır (`CraftBuddyDB.global.professionItems`, `Items.Learn`) ve o mesleğin sekmesinde satırın kendisiyle görünür. Kanca (`TooltipDataProcessor`) Meslekler modülü açıkken ve güvenli mod kapalıyken kurulur; her eşya oturumda bir kez okunur.

## Eksik tarifler (`Missing.lua`, `RecipeVendors.lua`, kullanıcı isteği 2026-11-13)

Satıcıda görülen planın (Merchant's Favor satıcısı) ürettiği eşya, planın adından ("Plans: Crusader's Gloves" → "Crusader's Gloves") mesleğin tariflerinde aynı adlı büyünün yaptığı eşya olarak bulunur (`Missing.ProductOf`); satırda o eşyanın ikonu ve yükseltme yüzdesi görünür (kullanıcı isteği 2026-11-14: planlar parşömen ikonuyla ve yüzdesiz çıkıyordu). Silah ve zırh satırlarında adın yanında Pawn ya da ForeverGear'ın tooltip'e yazdığı yükseltme yüzdesi, artıysa yeşil eksiyse kırmızı (`Upgrades:TooltipPercent`: CraftBuddy'nin gizli tooltip'i item'e kurulur, oyunun kendi satırlarından sonraki ilk işaretli yüzde okunur; iki addonun herkese açık API'si de hem iyi hem kötü item için büyüklük vermiyor; kullanıcı isteği 2026-11-14). Ekipman ya da kaynak değişince yeniden okunur. **Pawn (kullanıcı raporu 2026-11-22):** Pawn satırını sadece oyunun `GameTooltip`'ine yazıyor (Pawn kaynağı, `hooksecurefunc(GameTooltip, …)`), CraftBuddy'nin tarama tooltip'ine değil; ForeverGear'dan Pawn'a geçince yüzde çıkmıyordu. Artık tooltip'te yüzde yoksa Pawn'ın kendi API'si sorulur (`Upgrades:ItemPercent`: `PawnGetItemData` → `PawnIsItemAnUpgrade`, `PercentUpgrade` × 100; sadece yükseltmeler, Pawn eksi vermez). **Ölçek seçimi:** Pawn'da birden çok ölçek açık olabilir; listenin üstünde `Pawn: ölçeklerimin en iyisi` açılır menüsü (`settings.upgrades.pawnScale`, `PawnGetAllScalesEx`'in görünür ölçekleri): en büyüğü ya da seçilen ölçek. Üstteki `Yükseltme %'sini gizle` anahtarı (`missing.hidePercent`) kaldırır; `Yükseltmeye göre sırala` (`missing.sortUpgrade`, varsayılan kapalı; kullanıcı isteği 2026-11-15) listeyi en büyük yükseltme üstte olacak şekilde dizer: rütbe kitabı ve görevi yine en üstte, yüzdesi olmayanlar geldikleri sırayla en altta (`Missing.SortByUpgrade`); anahtar sadece biri yüklüyken görünür. İki anahtar ve yüzdeler sadece zırh ve silah yapan mesleklerde (`Missing.GEAR_PROFESSIONS`: Demircilik, Deri İşçiliği, Terzilik, Mühendislik; kullanıcı isteği 2026-11-17: Aşçılık gibi mesleklerde gereksiz). Büyücülük dışarıda: büyü eşya yapmaz, yüzde çıkmaz.

Her üretim mesleğinin sayfasında `Eksik tarifler` sekmesi (önce kenar çubuğunda ayrı bir sayfaydı; kullanıcı: "her mesleğin kendi menüsü var, onun içinde olsun"): o meslekte henüz bilinmeyen ama öğrenilebilen her tarif, nereden alındığıyla.

- **Sıradaki rütbe** listenin başında: ikincil mesleklerde eğitmenin yetmediği rütbe açan şey, rütbe sınırı ona ulaşmamışken. Aşçılık ve İlk Yardım'da Uzman (225) için satıcıdan alınan kitap (`Expert Cookbook`, `Expert First Aid - Under Wraps`, beceri 125), Usta (300) için görev (`Clamlette Surprise`, `Triage`, beceri 225). Kullanıcı: "cooking'im 150, bir sonraki rütbe için bir NPC'den 1 altına kitap almam lazım."
- **Uzmanlıklar** rütbelerden sonra (kullanıcı isteği 2026-11-24): açık her uzmanlık grubunun her seçeneği bir satır (`Zırh Demircisi (uzmanlık): The Art of the Armorsmith`), Görev sekmesinde; GPS en yakın görev verenine (Mühendislikte önce mühendisin görevi, ipucunda `Sonra:` ile ustadaki pledge). İpucu sadece birinin alınabileceğini ve seviyeyi söyler; seviye yetmiyorsa satır "şimdi değil" sayılır.
- **Rütbe kitabı satıcıda görülse de tarif değil (kullanıcı raporu 2026-11-21):** Expert Fishing - The Bass and You okunduktan sonra da listede kalıyordu; Old Man Heming'de görülen satıcı kaydından (`seen`, "verinin bilmediği tarif") geliyordu. `src.ranks`'taki kitaplar bu kayıttan sayılmaz; onları yalnız sıradaki rütbe satırı, rütbe sınırı ulaşmamışken gösterir.
- Kaynaklar (`Data/Recipes/Sources.lua`, `tools/build-data/build-recipe-sources.lua`, QuestieDB Forever, delta base'i (03 §5) ve izleriyle: Forever'ın yeni tarif eşyalarının düşüşü ve yeni NPC'leri çoğunlukla sadece `traces` dosyalarında, metin olarak okunur, 03 §5 Tarif eşyası istemciden): tarif eşyasını satan satıcılar, düşüren yaratıklar (8'den fazlaysa "dünya düşüşü", sadece sayı), içinden çıkan nesneler, ödül veren görevler (görevi veren NPC ile), meslek eğitmenleri ve rütbeler (`ranks`, elle tutulan `RANKS` tablosu). Her birinin haritada bir yeri var; zindan içindekiler zindan girişini gösterir.
- Tarif eşyası istemcinin tablolarından da gelir (ADR-090): Forever'ın yeni tarifleri (ör. `Blueprint: Anvil` → Gilnid, The Deadmines; `Blueprint: Journeyman Campfire` → Mad Magglish) artık kaynağı belli tarif. Yeri olmayan (QuestieDB'nin bilmediği) tarif eşyası, satıcıda görülene kadar listelenmez; kaynağı bilinmeyen tarifler (öğreten eşyası istemcide yok) ve meslekle gelen tarifler de listelenmez.
- **Görülen satıcılar:** Merchant's Favor (Forever'ın para birimi, 3402) ile alınan tarifler QuestieDB'de ve istemci tablolarında yok. Meslekler modülü açıkken her zaman (ayar değil, kullanıcı kararı 2026-11-13, ADR-080) satıcı penceresi açılınca orada satılan tarifler, satıcının adı, oyuncunun o anki yeri (`Compat.GetPlayerMapPosition`; önbellekteki konum değil, kullanıcı raporu: hiçbir şey hatırlanmıyordu) ve fiyatı (para veya Merchant's Favor gibi bedeller) `CraftBuddyDB.global.recipeVendors` içine yazılır; sohbete bir kez "X'in sattığı N tarif hatırlandı". CraftBuddy'nin verisinde olmayan bir tarif de adı ve mesleğiyle (tarif eşyasının alt sınıfı) saklanır ve listede çıkar; karakter onu biliyorsa (adı "Recipe: " gibi önekten sonra bilinen bir tarifin adıysa) çıkmaz. Modül kapalıyken ve güvenli modda olay dinlenmez. Görülen satıcı listede ilk sırada.
- Sekmeler: Hepsi, Eğitmen, Satıcı, Düşen, Görev (sayılarıyla; sayılar `Sadece şimdi öğrenebileceklerim` anahtarına uyar, `Logic.MissingCounts`). Sıra: rütbe, şimdi öğrenilebilenler, sonra beceri düzeyi.
- Her satırın sağında GPS düğmesi: en yakın yere (eğitmenlerde aynı kıtadaki en yakını; belli yaratıkların düşürdüğü tariflerde ilk yaratığın yeri) CraftBuddy waypoint'i koyar; yol tarifi açıksa adımlar da gelir. Dünya düşüşlerinde düğme kapalı.
- Bilinen tarifler meslek penceresi bir kez açılınca öğrenilir; açılmadıysa sekme bunu söyler.
- Enchanting sayfasının sekmeleri: üretim sekmeleri, `Ayarlar` (Enchant tuşu) ve `Disenchant`; Aşçılık'ınki: üretim sekmeleri ve `Kamp` (`ProfPage.EXTRA`: üretim sekmelerine sonradan eklenen sekme, Eksik tarifler gibi, bunlara da gelir).
- Saf mantık: `Logic.MissingRecipes`, `Logic.MissingCounts`, `Logic.MissingFilter`, `RecipeVendors.Remember`. Test: `tests/missing_spec.lua`.

## Komutlar ve kısayollar

- `/craftbuddy session` (durum), `/craftbuddy session start [tür]`, `/craftbuddy session stop`, `/craftbuddy session pause`.
- `/craftbuddy debug fishing`: büyü adı ve ID'si, CraftBuddy tuşları, mod (`off`/`cast`/`lure`/`reel`), tutulan CVar'lar, `softinteract` hedefi, tuşla yem satırı, API listesi (V82–V86, V134).
- `/craftbuddy debug cvars`: CVarGuard'ın tuttukları.
- `/craftbuddy debug skinning`: deri yüzülebilir ceset işareti ve yumuşak hedef (V130–V132).
- `/craftbuddy debug guide`: beceri rehberi açık mı, meslek açık mı, × ile kapatıldı mı, ekranda mı, taşındı mı, hata yüzünden kapandı mı; meslek penceresinin adı, görünür mü, genel bakış ve zanaat sayfası, tarif sayısı, beceri ve beceri hattı (V135).
- Bindings.xml: `CRAFTBUDDY_FISHING` (tek tuşla balık), `CRAFTBUDDY_SESSION` (oturumu başlat / durdur).

## Sonra (kullanıcı kararı, 2026-10-26)

Önerilerden kullanıcının seçtikleri (P21):

- **Yem hatırlatıcısı** → yapıldı (P21-1, §Yem hatırlatıcısı).
- **Beceri ilerlemesi** → yapıldı (P21-2, §Oturum penceresi).
- **"Nerede tutulur"** → yapıldı (P21-3, §Nerede tutulur).
- **Seviyelendirme rehberi** → canlı hali P21-4a (§Beceri rehberi); sonraki rütbeye **tam yol planlayıcı** P21-4b'de yapıldı (§Yol planı, 2026-11-02): wago.tools bu ortamdan erişilebilir oldu, tablolar döküldü, eğitmen ve tarif eşyaları CMaNGOS classic-db'den.

Yapılmayacaklar (kullanıcı kararı): toplama noktası hafızası (şimdilik), balıkçılık kıyafeti, tarif kaynağı ve waypoint, meslek bekleme süreleri, Fishing Extravaganza hatırlatıcısı.

## Kabul kriterleri

- [ ] Key Bindings'te ve sayfada `Tek tuşla balık tut`; tuş ata → F; F ile olta atılır, şamandıra suya düşünce şamandıranın üstünde kanca ikonu; sesi duyunca F → balık çekilir; tekrar F → yeni atış.
- [ ] Savaşta F hiçbir şey yapmaz, savaş bitince tekrar atar; güvenli modda ve kapalıyken override yok.
- [ ] Ses güçlendirici (varsayılan kapalı; açınca) atışla müzik/ortam kısılır, efekt sesi yükselir; son atıştan 20 sn sonra ve kapatınca ayarlar eski haline döner; `/reload` ve çıkış sonrası değerler oyuncunun değerleri.
- [ ] Oyuncu güçlendirici açıkken müzik sesini elle değiştirirse CraftBuddy o değeri geri yazmaz.
- [ ] Balıkçılık oturumu: süre, yakalama, atış, eşyalar ve değer doğru; Auctionator varken müzayede fiyatı, yokken satıcı fiyatı.
- [ ] Madencilik oturumu sadece maden damarından gelenleri sayar; yaratık yağması sayılmaz. `Hepsi` her şeyi sayar.
- [ ] Oturum `/reload` sonrası devam eder; durdurunca geçmişte.
- [ ] Oltada yem yokken atınca not: çantadaki en iyi yem; 2 dk içinde tekrar yok; çantada yem yoksa bir kez söylenir; yem takılıyken, oltasız ve kapalıyken not yok.
- [ ] Nerede tutulur: Elwynn'de "Burada" satırı; "blackm" → Oily Blackmouth; satırlar becerine ve mesafeye göre; ⌖ suya waypoint kurar; başka kıtada rota.
- [ ] Beceri rehberi: meslek penceresi açılınca yanında en ucuz puan veren tarifler, renkleriyle; kapanınca gider; kapalıyken hiç görünmez.
- [ ] Oturum penceresinde beceri: `Balıkçılık 120/150`, beceri artınca `+N`, sınıra gelince `Eğitmende Expert`; geçmişte `Beceri 120 → 125`.
- [ ] Birden çok ceset (P31-7): 3 yaratık öldür, hepsini yağmala, geri çekil → oyun hepsine nameplate bırakıyorsa üçü de parlar.
- [ ] Deri yüzülebilir cesetler (P31): kapalıyken hiçbir şey; açınca Skinning bilen karakterle bir canavarı öldür, yağmala → önüne gelince cesedin üstünde altın, nefes alan bir ışık ve post; arkanı dön → gider; becerinin yetmediği bir ceset gri ve hareketsiz (ayar kapalıyken hiç); savaşta yok, sonra geri; yüzünce gider; kapatınca `SoftTargetInteract` ve `SoftTargetNameplateInteract` oyuncunun değerinde; tek tuşla balık sonrası işaret hâlâ çalışır. Deri yüzme tuşu seçiliyken: yüzülebilir cesede bakınca tuş derisini yüzer, gri cesette ve arkanı dönünce tuş kendi atamasını yapar.
- [ ] Tuş ata → farenin yan tuşu (Mouse Button 4) → sohbette `Mouse Button 4 now casts and hooks`; o tuşla olta atılır ve çekilir. Sol/sağ tık vazgeçer (P33).
- [ ] `Önce yemi tak` açık, oltada yem yok, çantada Nightcrawlers: tuş → yem oltaya takılır; tekrar tuş → olta atılır. Yem bitince (10 dk) tuş yine önce takar. Becerinin yetmediği bir yem kullanılmaz; takılamayan yem iki basıştan sonra atlanır ve sohbette söylenir; tuş hiçbir zaman atmayı bırakmaz. Kapalıyken tuş sadece atar (P33).
- [ ] Beceri rehberi meslek penceresi kapanınca kapanır; × ile kapanır ve pencere yeniden açılınca ya da meslek değişince gelir; meslek sekmelerinin ötesinde durur, hiçbirini örtmez; genel bakış sayfası öndeyken de görünür; `… İÇİN YOL` başlığında para ikonu (P33–P34).
- [ ] Beceri rehberi sürüklenir, bırakılan yerde açılır; `Yeri sıfırla` meslek penceresinin yanına döndürür (P34).
- [ ] Bir aksiyon çubuğu tuşunu (ör. 3) `Tuş ata` ile seç → sohbette "olta yokken yine … olarak çalışır"; olta takılıyken 3 olta atar, silah takınca 3 yine yetenek; ESC → Key Bindings'te 3 hâlâ yetenekte (P38).
- [ ] Rehberde bir satıra tıkla → meslek penceresinin listesinde o tarif seçili ve görünür; rehberi satırdan sürüklemek tarif açmaz (P37).
- [ ] Balıkçılık oturumu açıkken ana ele silah tak → oturum biter, sohbette `Eline silah aldın …`; pencere `Balıkçılık · bitti` ile bir dakika kalır, sonra kapanır; × hemen kapatır. Olta çıkarıp eli boş bırakmak bitirmez; madencilik oturumu silahla bitmez; `Silah alınca bitir` kapalıyken bitmez (P36).
- [ ] Beceri rehberinin üstünde `Tümü` · turuncu · sarı · yeşil · ok sekmeleri; renk sekmesinin sayısı o renkteki tarif sayısı, tıklayınca sadece o renk; sekme pencere yeniden açılınca kalır (P35).
- [ ] Pawn ya da ForeverGear kuruluyken Yükseltmeler sekmesi o addonun yükseltme dediği meslek eşyalarını listeler; aynı eşyanın satırı diğer sekmelerde yeşil okla; eşyayı giyince ok kalkar. `Yükseltmelerin kaynağı`'ndan seçilen addon kullanılır; Pawn'ın kendi çanta okları yerinde kalır (P35).
- [ ] TR ve EN, dil değişince reload'suz.
- [ ] Offline: `tests/professions_spec.lua`, `tests/cvarguard_spec.lua`, `tests/prices_spec.lua`, `tests/skinning_spec.lua`, `tests/upgrades_spec.lua`.

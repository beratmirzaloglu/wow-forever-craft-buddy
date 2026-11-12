# 20 · Modül: Ekipman (gear advisor, `Modules/Gear`)

> **Durum:** Yapıldı, oyunda denenecek (P15-1 … P15-4, bkz. `08-ROADMAP.md`). Karar: ADR-028. Doğrulanacak: `01-TARGET-CLIENT.md` V63.

## Amaç

Pawn gibi bir eşya danışmanı, Nestie'nin içinde (kullanıcı: "bu addondaki amacım 10 farklı addonun yaptığı işi tek bir addonda toplamak"):

- Eşya tooltip'inde **her yetenek ağacı için** yükseltme yüzdesi (spec-by-spec).
- Yükseltme olan eşyanın ikonunda **yeşil ok**: Blizzard çantası, satıcı, görev ödülleri.
- Ağırlıkları **Nestie taşır** (seviye atlama + 3 uzmanlık, her sınıf); **Pawn ölçek metni içe aktarılır**.

Sidebar'a yeni sayfa: **Ekipman** (`ARAÇLAR`, `upgrade` glifi).

## Kullanıcı hikayeleri

- **S61.** Bir eşyanın üzerine gelince Silah Ustalığı, Öfke ve Koruma için yüzde kaç yükseltme olduğunu göreyim.
- **S62.** Çantamda, satıcıda ve görev ödüllerinde yükseltme olanı yeşil oktan tanıyayım.
- **S63.** Seviye atlarken seviye atlama ağırlıkları, 60'ta en çok puan verdiğim ağacın ağırlıkları kullanılsın; istersem kendim seçeyim.
- **S64.** Pawn'da kullandığım bir ölçeği yapıştırıp Nestie'de kullanayım; Nestie'ninkini Pawn'a kopyalayayım.

## Ağırlıklar (`Data/StatWeights.lua`)

- Her sınıf: `specs = { "LEVELING", <ağaç 1>, <ağaç 2>, <ağaç 3> }` (yetenek sekmesi sırası) ve her ölçek için `{ STAT = ağırlık }`.
- **Nestie'nin kendi sayıları**, Classic stat kurallarından: savaşçı ve paladinde 1 Güç = 2 AP; kritik ve isabet tam yüzde (Classic eşyaları `%1` verir); yakın dövüşte silah DPS'i ~14 AP; büyücülerde büyü gücü, mana yenilenmesi. Her ölçekte ana stat 1'e normalize. Pawn'ın verisi kopyalanmadı (başka bir addonun verisi; ADR-028).
- **Her ölçekte zırh ağırlığı** (büyücülerde 0,01–0,015, yakın dövüşte 0,02, tankta 0,08–0,1): sadece zırh veren eşya da ölçülür (oyun testi, 2026-10-23: büyücüde zırhlı beyaz eşya yükseltme sayılmıyordu).
- Stat anahtarları: `STR AGI STA INT SPI ARMOR AP RAP FERAL CRIT HIT SP HEAL SCRIT SHIT MP5 HP5 DEF DODGE PARRY BLOCK BLOCKV DPS RDPS`. `DPS` yakın dövüş silahının, `RDPS` menzil yuvasının (yay, tüfek, arbalet, atma, wand).
- Test: her sınıfta 4 ölçek, bilinmeyen stat yok, ana stat 1–1,1.

## Hesap (`Logic.lua`, saf)

- **Statlar:** `C_Item.GetItemStats(link)` anahtarları (`ITEM_MOD_STRENGTH_SHORT`, `RESISTANCE0_NAME` …) Nestie anahtarlarına; derece ve yüzde varyantları tek anahtara. Tooltip'ten okunanlar (`Compat.ReadItemTooltip`, istemcinin kendi kalıplarıyla, her dilde çalışır): silah DPS'i (`DPS_TEMPLATE`), zırh satırı (`ARMOR_TEMPLATE`; `GetItemStats` zırhı vermiyorsa sayılır) ve "Classes: Priest" satırı (`ITEM_CLASSES_ALLOWED`, sınıf adı `LOCALIZED_CLASS_NAMES_MALE/FEMALE` ile sınıf koduna). Kalıp `Compat.TemplatePattern` ile Lua desenine çevrilir.
- **Puan:** Σ ağırlık × değer.
- **Neyin yerine (`Logic.Base`):** yuva tek ise o yuvadaki eşya; yüzük ve trinket'te zayıf olan; iki el silahta ana el + yan el; tek el silah çift silah kullanabilen için zayıf el, diğerinde ana el; iki el silah takılıyken yan el eşyası kıyaslanmaz. Boş yuva → "boş yuva".
- **Yüzde:** `(puan − taban) / taban`, bir ondalık (tam sayıysa ondalıksız).
- **Kullanabilir mi (`Logic.Usable`):** önce eşyanın sınıf kısıtı ("Classes: Priest" → başka sınıf için `class`, sadece sebep satırı, ok yok; oyun testi 2026-10-23); sonra zırh türü sınıfa göre (mail avcı ve şamanda 40, plate savaşçı ve paladinde 40), kalkan, kutsal emanetler; silah `Data/WeaponRules` ve bilinen silah becerisi; wand sadece büyücü, rahip, warlock; eşyanın seviye şartı. Sebep: `class`, `armor` (seviyeyle), `weapon`, `skill`, `level`.
- **Ölçek (`Logic.ActiveScale`):** oyuncunun seçimi; `Otomatik`te seviye sınırının altında Seviye atlama, sınırda en çok puanlı ağaç (`GetTalentTabInfo`, iki dönüş düzeni okunur, V63).
- **Pawn metni:** `( Pawn: v1: "Ad": Class=Warrior, Spec=Fury, Strength=1.5, … )`. `Class`, `Spec`, Pawn stat adları (`Strength`, `Ap`, `CritRating`, `SpellDamage`, `Healing`, `Mp5`, `Dps` …) okunur; `X` ve `Is…=X` atlanır, tanınmayan adlar listelenir. `Spec` Nestie'nin bir ölçeğine denk gelirse metin onun **üstüne** okunur (Pawn'ın şablon davranışı). Avcı ve büyücülerde `Dps` menzil yuvasına. Dışa aktarma her sıfır olmayan değeri yazar (`Class=` ile, `Spec` olmadan; Pawn şablon gerektirmez).

## Modül (`Module.lua`)

- **Ölçekler:** sınıfın 4 yerleşik ölçeği + içe aktarılanlar (hesap geneli `modules.Gear.custom`, sınıfa bağlı). Aktif ölçek karakter başına (`charDb.scale`).
- **Önbellek:** eşyanın statları link başına bir kez; sonuç bir sürüm numarasıyla. Sürüm; ekipman, seviye, yetenek puanı, silah becerisi, içe aktarılan ölçekler veya seçim değişince ilerler ve `NESTIE_GEAR_CHANGED` gider. Ticker yok.
- `M:Evaluate(link)` → `{ usable, reason, reasonLevel, worn, results = { { id, name, percent, active } } }`; `M:IsUpgrade(link)` aktif ölçekte, kullanılabilir, giyilmemiş ve `boş yuva` ya da en az `arrows.min` yüzde.
- `/nestie debug gear [eşya linki]`.

## Tooltip (`Tooltip.lua`, ADR-028)

```
Nestie · Seviye atlama ●          +%120
Nestie · Silah Ustalığı           +%112
Nestie · Öfke                     +%110
Nestie · Koruma                   +%200
Nestie: 40. seviyeden itibaren giyebilirsin
```

- `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)`, sadece `GameTooltip` ve `ItemRefTooltip` (giyilen eşyanın kıyas tooltip'leri değil). Kanca ayar ilk açıldığında bir kez; her seferinde ayar ve güvenli mod kontrolü + önbellek okuması.
- Renk: yükseltme `gear.up`, düşüş `gear.down`, sıfır `text.muted`. `●` okların izlediği ölçek.
- Sınıfın hiç kullanamayacağı eşyada sadece sebep satırı; ileride kullanabileceğinde (seviye, zırh seviyesi, silah becerisi) yüzdeler ve sebep.
- Ayar: `Sınıfımın her ölçeği` (varsayılan açık; kapalıysa sadece aktif ölçek).

## Oklar (`Arrows.lua`)

- Nestie'nin kendi küçük frame'i (`upgrade` glifi, `gear.up`, 14 px), düğmenin sol üstünde; Blizzard'ın `UpgradeIcon`'una dokunulmaz.
- **Çanta:** `hooksecurefunc(ContainerFrameMixin, "UpdateItems")` ve önceden oluşmuş çanta frame'leri (`ContainerFrameCombinedBags`, `ContainerFrame1…13`); düğmelerden `GetBagID()`/`GetID()` → `C_Container.GetContainerItemLink`.
- **Satıcı:** `MerchantFrame_UpdateMerchantInfo` (sayfa × 10); geri alım sekmesinde (`MerchantFrame_UpdateBuybackInfo`) oklar kalkar.
- **Görev ödülleri:** `QuestInfo_Display`; `RewardButtons` içindeki eşyalar (seçmeli ve sabit), görev günlüğünde de.
- `NESTIE_GEAR_CHANGED` açık yüzeyleri yeniden boyar; önbellekte olmayan eşya için tek `GET_ITEM_INFO_RECEIVED`.
- Çanta addonları (Baganator, Bagnon, ArkInventory …) kendi düğmelerini çizer: Nestie'nin oku orada yok. **Baganator** (ADR-063, `Baganator.lua`): Nestie, Baganator'ın yükseltme kaynağı olarak kaydolur (`Baganator.API.RegisterUpgradePlugin("Nestie", "nestie", fn)`); Baganator kendi yükseltme ikonunu Nestie'nin `IsUpgrade` cevabına göre çizer. Cevap çanta okları ayarına, Ekipman modülüne, güvenli moda ve Uyumluluk'taki `Baganator` anahtarına uyar; önbellekte olmayan eşya için `nil` ve eşya gelince `RequestItemButtonsRefresh`. Baganator'da başka bir kaynak (Pawn) seçiliyse Nestie onu değiştirmez; Uyumluluk satırı "Baganator ayarlarından Nestie'yi seç" der. Bagnon ve ArkInventory'de ok yok (Pawn'ın API'sini okurlar; Nestie onu taklit etmez).
- Ayarlar: Çantalar, Satıcı, Görev ödülleri; `En az yükseltme` (%0–20, varsayılan %1).

## Sayfa (`Page.lua`)

```
Ekipman
Hangi eşya senin için daha iyi, ölçek ölçek
┌ ÖLÇEK ───────────────────────────────────────────────────────┐
│ Oklar şu ölçeğe göre [Otomatik ▾] · Şu an: Öfke · 5/31/15      │
└──────────────────────────────────────────────────────────────┘
┌ TOOLTIP ──────────────────────────────────────────────── [●] ┐
│ Sınıfımın her ölçeği                                     [●] │
└──────────────────────────────────────────────────────────────┘
┌ YÜKSELTME OKLARI ────────────────────────────────────────────┐
│ Çantalar · Satıcı · Görev ödülleri · En az yükseltme (%)      │
└──────────────────────────────────────────────────────────────┘
┌ PAWN METİNLERİ ──────────────────────────────────────────────┐
│ Göster [Öfke ▾]                                                │
│ ( Pawn: v1: "Öfke": Class=Warrior, Strength=1, … )            │
│                                        [Sil] [İçe aktar]      │
│ Son işlem: İçe aktarıldı: Tanky.                               │
└──────────────────────────────────────────────────────────────┘
```

- Metin kutusu seçilen ölçeği Pawn metni olarak gösterir; başka bir ölçek seçilmedikçe veya içe aktarmadan sonra yeniden doldurulmaz (yazılan kaybolmaz).
- `İçe aktar`: metin kendi adıyla ölçek olur ve gösterilir; `Sil` sadece içe aktarılanlarda.

## Kabul kriterleri

- [ ] Tooltip'te sınıfın her ölçeği için doğru yüzde; okların ölçeği `●`; plate eşyada savaşçı 30. seviyede "40. seviyeden itibaren".
- [ ] Çantada, satıcıda, görev ödülünde yükseltmede yeşil ok; eşya giyilince ok kalkar.
- [ ] 60'ta `Otomatik` en çok puanlı ağacı seçer; elle seçim çalışır.
- [ ] Pawn'dan alınan bir metin içe aktarılır ve tooltip'te görünür; Nestie'nin metni Pawn'a yapıştırılınca Pawn kabul eder.
- [ ] Kapalıyken ve güvenli modda tooltip satırı ve ok yok; taint kaydı temiz.
- [ ] Offline: `tests/gear_spec.lua`, `tests/gearmodule_spec.lua`.

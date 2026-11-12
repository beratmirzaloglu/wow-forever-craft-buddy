# 19 · Modül: Tehdit (`Modules/Threat`)

> **Durum:** Yapıldı, oyunda denenecek (P14-1, bkz. `08-ROADMAP.md`). Karar: ADR-026. Doğrulanacak: `01-TARGET-CLIENT.md` V57.

## Amaç

Bir tehdit sayacı: yaratığın tehdit listesinde grubun nerede durduğu, oyuncu aggro çekmeden önce uyarı. Kullanıcının isteği: **oyundaki hasar sayacına benzesin, teması onunla aynı olsun.** Ayrı bir hasar sayacı yapılmaz (istemcinin kendi sayacı var, addonlar savaş kaydını okuyamıyor).

Sidebar'a yeni sayfa: **Tehdit** (`ARAÇLAR`, `target` glifi).

## Kullanıcı hikayeleri

- **S51.** Savaşta hedefimin tehdit listesini oyundaki hasar sayacıyla aynı görünümde göreyim: tank en üstte, ben ve diğerleri altında.
- **S52.** Aggro çekmeye yaklaşınca barım sarı, çekince kırmızı olsun; bir kez ses çalsın.
- **S53.** Şifacıysam tankı hedeflediğimde de tankın dövüştüğü yaratığın tehdidini göreyim.
- **S54.** Sayacı savaş dışında örnek satırlarla yerleştirip boyutlandırayım.

## Veri (`Logic.lua`, saf)

- **Kaynak:** hedef saldırılabiliyorsa `target`, değilse hedefin hedefi (`targettarget`) saldırılabiliyorsa o.
- **Satırlar:** `player`, `pet`, grup üyeleri ve evcil hayvanları (`Compat.GetThreatUnits`). Her biri için `UnitDetailedThreatSituation(unit, mob)` → tank mı, `scaled` (aggro çekmek için gerekenin yüzdesi), `raw`, tehdit puanı. Listede olmayan veya secret dönen unit atlanır.
- **Sıra:** tehdit puanı büyükten küçüğe; eşitlikte tank önce. En fazla `rows` satır. **Oyuncunun satırı her zaman görünür:** sığmıyorsa son satırın yerine gerçek sırasıyla geçer (hasar sayaçları gibi).
- **Bar:** `scaled / 100`; tank her zaman dolu.
- **Uyarı:** oyuncu tank değilken `scaled ≥ eşik` → `warning`, `≥ 100` → `danger`. Ses (`RAID_WARNING`) seviye yükselince bir kez; tekrar çalması için önce eşiğin altına inmesi gerekir.

## Diğer yaratıklar (`meter.mobs`, ADR-029)

Oyun testi (2026-10-23): tank sadece hedefinin tablosunu görüyordu; arkadaki bir yaratık şifacıya dönünce fark edilmiyordu. İstemci tehdidi sadece unit'i olan yaratık için söyler; hedef dışındakilerin kaynağı ekrandaki nameplate'ler.

- **Hangi yaratıklar:** `nameplateN`'lerden saldırılabilen, `nameplateNtarget`'ı grupta (oyuncu, grup üyesi veya evcil hayvan) olan her yaratık; hedefin kendisi hariç.
- **Satır:** sol ikon yaratığın vurduğu kişinin sınıfı; metin `Yaratık → Kişi`; sağda oyuncunun o yaratıktaki tehdidi (listede değilse `–`); bar o yüzde.
- **Renk ve sıra (`Logic.MobRows`):** oyuncuya vuruyor ve oyuncu tank değil → `danger` (en üstte); tank olmayan bir grup üyesine vuruyor → `warning`; tankta → `meter.mob`. Eşitlikte oyuncunun tehdidi büyük olan önce. Tank (`Logic.IsTank`): grup bulucunun rolü; rol yoksa hedefin tablosunda tanklık eden.
- **Ses:** oyuncuya dönen yaratık aggro uyarısının sesini çalar (aynı kural: seviye yükselince bir kez).
- **Ayar:** `Diğer yaratıklar` (varsayılan açık), `Yaratık satırı` 1–6 (varsayılan 3). Kapalıyken bölüm yok, sayaç kısalır, nameplate olayları dinlenmez.
- **Sınır:** nameplate'i olmayan (uzak, görüş dışı, düşman nameplate'leri kapalı) yaratık görünmez; Nestie CVar'a dokunmaz.

## Görünüm (`Meter.lua`, ADR-026)

```
┌ Tehdit · Hogger ─────────────────────┐  ← ui-damagemeters-header-bar
│ [◆] 1. Thrall                  %100 │  ← sınıf rengi, ui-damagemeters-bar-shadowbg / -shadowedge
│ [◆] 2. Berat                    %92 │  ← oyuncu: warning / danger
│ [◆] 3. Wolfie                   %30 │  ← evcil hayvan: meter.pet
└──────────────────────────────────────┘
```

- **Oyundaki hasar sayacının atlas'ları:** başlık `ui-damagemeters-header-bar`, bar izi `ui-damagemeters-bar-shadowbg` (dolgunun 2 px dışında), kenar ışığı `ui-damagemeters-bar-shadowedge`. Forever bu adların altına kendi sanatını koyuyor; aynı adları kullanmak oyundaki sayaçla aynı görünümü verir. Atlas yoksa aynı şekiller Theme token'larıyla (`meter.header`, `meter.track`).
- **Barlar:** sınıf rengi (`Theme.classColor`), üst yarıda stok bevel gölgesi (`meter.shade`). Solda sınıf ikonu (`CLASS_ICON_TCOORDS`), evcil hayvanda hayvan ikonu.
- **Metin:** solda `sıra. ad`, sağda yüzde; ayarla `tehdit puanı · yüzde`.
- **Gövde:** `meter.body`, alpha arka plan ayarından.
- **Etkileşim:** sürükle (UI.Movable, `modules.Threat.place`), sağ tık menüsü (Kilitle, Ayarlar, Gizle), başlıkta ipucu.

## Çalışma

- **Olaylar (sadece görünürken):** `UNIT_THREAT_LIST_UPDATE`, `UNIT_THREAT_SITUATION_UPDATE`, `PLAYER_TARGET_CHANGED`, `UNIT_TARGET("target")`, `GROUP_ROSTER_UPDATE`, `UNIT_PET`; diğer yaratıklar açıkken ayrıca `NAME_PLATE_UNIT_ADDED/REMOVED` ve `UNIT_TARGET` (sadece `target` ve `nameplateN`). Bir patlama 0,2 sn sonra tek okuma olur.
- **Hedefin hedefi:** o yaratığın tehdidini hiçbir olay bildirmiyor; sadece savaşta ve kaynak `targettarget` iken 0,5 sn'lik ticker.
- **Görünürlük:** modül açık, sayaç açık, güvenli mod kapalı ve (`Savaşta` → savaştayken | `Her zaman`). Önizleme her şeyin üstünde (savaş dışında da); sayfa kapanınca biter.
- Gizliyken olay yok, ticker yok.

## Sayfa (`Page.lua`)

```
Tehdit
Yaratık kimin peşinde, oyunun hasar sayacı görünümünde
┌ TEHDİT SAYACI ─────────────────────────────────────────── [●] ┐
│ Göster [Savaşta | Her zaman] · Satır sayısı · Genişlik · Satır yüksekliği │
│ Değer [Yüzde | Tehdit ve yüzde] · Evcil hayvanlar                        │
│ Diğer yaratıklar · Yaratık satırı                                        │
│ Kilitle · Ölçek · Arka plan · Önizleme · Konumu sıfırla                  │
└───────────────────────────────────────────────────────────────┘
┌ AGGRO UYARISI ─────────────────────────────────────────── [●] ┐
│ Uyarı eşiği (%50–100) · Ses                                     │
└───────────────────────────────────────────────────────────────┘
```

- Sayaç kapalıyken uyarı kartı soluk.
- **Diğer addonlar** (`Threat.OTHER_ADDONS`): EllesmereUI Forever Essentials (kendi tehdit sayacı), Omen, ThreatClassic2.

## Kabul kriterleri

- [ ] Savaşta hedefin tehdit listesi oyundaki hasar sayacıyla aynı başlık ve bar görünümünde; tank üstte, oyuncu her zaman görünür.
- [ ] %90'da bar sarı ve bir ses, %100'de kırmızı ve bir ses; aynı seviyede tekrar ses yok.
- [ ] Şifacı tankı hedefleyince tankın yaratığı gösterilir.
- [ ] Önizleme savaş dışında yerleştirmeyi sağlar; sayfa kapanınca biter.
- [ ] Savaş dışında (`Savaşta` modunda), güvenli modda, modül kapalıyken hiçbir olay dinlenmez.
- [ ] Arkadaki bir yaratık şifacıya dönünce Diğer yaratıklar'da sarı ve listenin başında; oyuncuya dönen kırmızı ve sesli.
- [ ] Offline: `tests/threat_spec.lua`.

# 23 · Modül: Savaş Yazısı (`Modules/CombatText`)

> **Durum:** Yapıldı, oyunda denenecek (P19, bkz. `08-ROADMAP.md`). Karar: ADR-039. Doğrulanacak: `01-TARGET-CLIENT.md` V79–V81. Mockup: `docs/ui-mockup.html` §3l.

## Amaç

Oyunun hasar sayıları (vurduğun hedefin üstünde çıkan sayılar ve ekranın ortasında kayan kendi savaş yazın) varsayılan fontuyla zor okunuyor ve yanlara savrularak üst üste biniyor. Kullanıcının isteği (2026-10-28): "scrolling combat text" addonlarının yaptığı gibi bunu güzelleştiren, ayarlardan açılıp kapanan, daha okunur bir özellik.

**Forever'da kendi kayan yazımızı çizemeyiz:** `COMBAT_LOG_EVENT_UNFILTERED` addonlara kapalı (01, Midnight'ın kısıtı). MikScrollingBattleText, xCT+, NameplateSCT gibi addonlar bu yüzden 12.0'da çalışmıyor. Açık kalan yol, istemcinin **kendi** sayılarını yeniden stillendirmek: fontları, boyutları ve hareketleri (ADR-039).

Sidebar'a yeni sayfa: **Savaş Yazısı** (`ARAÇLAR`, Tehdit'in altında, `burst` glifi: vuruş patlaması).

## Kullanıcı hikayeleri

- **S86.** Hasar sayılarını bir bakışta okuyayım: kalın, net, konturlu bir font.
- **S87.** Sayılar yana savrulmasın, hedefin üstünde düz yükselsin; istersem büyüsünler.
- **S88.** Fontu seçmeden önce nasıl görüneceğini göreyim.
- **S89.** Tek anahtarla kapatayım; oyun tam eski haline dönsün.

## Parçalar

| Parça | İstemcideki karşılığı | Ne zaman uygulanır |
|---|---|---|
| Hedeflerin üstündeki sayıların fontu | `DAMAGE_TEXT_FONT` global'i (dosya yolu). İstemci onu dünya yüklenirken okur | **Bir sonraki girişte**: karakter ekranına çıkıp girmek gerekir, `/reload` yetmez (V79). Nestie değeri `ADDON_LOADED`'da yazar |
| Boyut | CVar `WorldTextScale_v2`, yoksa `WorldTextScale` (1.0 = oyunun boyutu) | Anında (V80) |
| Düz yukarı | CVar `floatingCombatTextCombatDamageDirectionalScale_v2`, yoksa adı `_v2`'siz olanı; `0` = düz yukarı (oyunun varsayılanı 1, 5'e kadar yelpaze) | Anında (V80) |
| Kendi savaş yazının fontu | `CombatTextFont` font nesnesi (Blizzard_CombatText); boyut korunur, kontur `OUTLINE` | Anında (V81) |

- **CVar adları:** 12.0'daki bir hotfix bu CVar'lara `_v2` ekledi. Nestie listedeki ilk var olanı kullanır (`Compat.FindCVar`); hiçbiri yoksa satır soluk ve "Bu oyun istemcisinde bu ayar yok" der.
- **Kendi savaş yazın oyunda kapalıysa** (`enableFloatingCombatText` = `0`) kartta "Oyunda kapalı" satırı açmanın yolunu söyler; Nestie bu CVar'ı yazmaz.
- **Rakam dışı yazılar** ("Dodge", "Immune") istemcinin İngilizce kelimeleridir; fontlar Türkçe harfleri de çizer (`tests/fonts_spec.lua`).

## Fontlar (`Logic.FONTS`, `Media/Fonts`)

Hepsi SIL Open Font License 1.1, lisans dosyası fontun yanında (`*-OFL.txt`), değiştirilmeden paketlenir.

| id | Font | Görünüm | Dosya |
|---|---|---|---|
| `game` | Oyunun kendi fontu | dokunulmaz | — |
| `anton` (varsayılan) | Anton | uzun, kalın, dar: büyük sayılar yer kaplamaz | `Anton-Regular.ttf` (171 KB) |
| `russo` | Russo One | yuvarlak hatlı, net | `RussoOne-Regular.ttf` (39 KB) |
| `bangers` | Bangers | çizgi roman, oyunsu | `Bangers-Regular.ttf` (93 KB) |
| `archivo` | Archivo Black | geniş, tok | `ArchivoBlack-Regular.ttf` (91 KB) |
| `inter` | Inter SemiBold | sade, Nestie'nin kendi fontu | zaten paketli |

Lilita One ve Passion One da denendi: `ğ ş İ` yok, alınmadı. Bebas Neue küçük boyda ince kaldı.

## Durum ve geri verme (`Module.lua`)

- **Varsayılan kapalı** (`styled = false`): Nestie hiçbir global'e, font nesnesine veya CVar'a dokunmaz (`/nestie debug combattext` → `Styling: no`).
- **Açınca** (kartın başlığındaki anahtar): seçili fontlar, `straightUp = true` (varsayılan) ve kullanıcı kaydırdıysa boyut uygulanır.
- **CVar'lar `Services/CVarGuard` ile (ADR-041, 24 §CVarGuard):** modül istediği değerleri (`Logic.Wanted`) `CombatText` sahibiyle tutar; tuttuğu istediğinden farklıysa bırakır ve yeniden tutar (`Logic.SameValues`). CVarGuard ilk değeri saklar ve anahtar kapanınca, güvenli modda, modül kapanınca, o seçenek bırakılınca **ve her çıkışta** geri yazar; sonraki girişte modül yeniden uygular. Oyuncu arada değeri kendisi değiştirirse ona dokunulmaz. `/nestie reset` SavedVariables'ı silse de tutulanlar geri verilir.
- **`DAMAGE_TEXT_FONT`:** oyunun dosyası `ADDON_LOADED`'da saklanır. Nestie onu sadece kendi fontunu istediğinde yazar; kapatınca oyunun dosyası geri yazılır, bir sonraki girişte Nestie hiç yazmaz.
- **`CombatTextFont`:** ilk değişiklikte dosya, boyut ve kontur saklanır; kapatınca aynen geri verilir. İstemci dosyayı almazsa (`GetFont` aynı dosyayı vermezse) oyunun fontu geri konur, debug `file refused: yes` der. Blizzard_CombatText sonradan yüklenip kendi fontunu koyarsa (`ADDON_LOADED`) Nestie'ninki yeniden konur.
- **Savaş:** CVar'lar savaşta tutulmaz, `PLAYER_REGEN_ENABLED`'da tutulur (modülün yaşam döngüsünden bağımsız tek seferlik dinleyici). Font nesnesi ve `DAMAGE_TEXT_FONT` savaşta da değişebilir.
- **Sessizken:** olay yok, ticker yok. Sadece ayar değişikliği, güvenli mod ve Blizzard_CombatText'in yüklenmesi dinlenir.

## Saf mantık (`Logic.lua`)

| Fonksiyon | Ne yapar |
|---|---|
| `NormalizeFont(id)` | Bilinen font veya `game` |
| `FontFile`, `FontName`, `FontKey` | Dosya, aile adı (çevrilmez), dil anahtarı |
| `NormalizeScale(p)` / `ScaleValue(p)` / `ScalePercent(v)` | %50–200, 10'luk adım; `120 → "1.2"`, `"1.25" → 130` |
| `Active(enabled, safeMode, styled)` | Modül açık, güvenli mod kapalı, anahtar açık |
| `Effective(active, id)` | Etkin font (aktif değilken `game`) |
| `Pending(loaded, effective)` | Girişte yüklenen font şimdikinden farklı mı ("bir sonraki girişte" satırı) |
| `Wanted(s)` | İstenen CVar değerleri (istemcinin bildiği adlarla) |
| `SameValues(a, b)` | Tutulan CVar değerleri istenenlerle aynı mı |

## Sayfa (`Page.lua`, mockup §3l)

```
Savaş Yazısı
Oyunun hasar sayılarını daha kolay okunur yap
┌ ÖNİZLEME ─────────────────────────────────────────────────────────┐
│        1486                      │       -158                       │
│             742                  │            +325                  │
│   Hedeflerin üstünde · Anton     │   Ekranın ortasında · Anton      │
└───────────────────────────────────────────────────────────────────┘
┌ HASAR SAYILARI ───────────────────────────────────────────── [●] ┐
│ Font                                            [ Anton · uzun ▾ ] │
│ Bir sonraki girişte görünür                                        │
│ Boyut                                         [=====o====]  %120   │
│ Düz yukarı çıksın                                            [●]   │
│ Başka bir addon da bunu yapıyor · ElvUI …                          │
└───────────────────────────────────────────────────────────────────┘
┌ KENDİ SAVAŞ YAZIN ────────────────────────────────────────────────┐
│ Font                                            [ Anton · uzun ▾ ] │
│ Oyunda kapalı · Açmak için: Esc → Options → Combat                 │
└───────────────────────────────────────────────────────────────────┘
```

- **Önizleme** en üstte: koyu sahne (`sct.stage`), solda hedeflerin üstündeki sayılar (bir vuruş `sct.hit`, bir büyü kritiği `sct.spell`, büyük), sağda kendi savaş yazın (alınan hasar `sct.hurt`, iyileşme `sct.heal`). Etkin fontlarla ve konturla çizilir; anahtar kapalıyken oyunun fontlarıyla. Altında hangi fontun göründüğü. Sadece rakam: istemcinin kelimeleri iki dilde de İngilizce.
- **Anahtar** Hasar sayıları kartının başlığında; kapalıyken iki kart da soluk ve kilitli.
- **"Bir sonraki girişte görünür"** sadece seçili font girişte yüklenenden farklıysa görünür.
- **Boyut** kaydırıcısı Nestie'nin seçimini, seçim yoksa istemcinin şimdiki değerini gösterir.
- **Diğer addonlar** (`CombatText.OTHER_ADDONS`, sadece `IsAddOnLoaded`): ElvUI, EllesmereUI, NiceDamage, FontMagic, ClassicNumbers. Aynı fontu en son kim yazarsa o görünür; satır "sadece birinden ayarla" der.
- **Güvenli mod:** kartta satır; önizleme oyunun fontlarını gösterir.
- Sayfa görünürken `ADDON_LOADED` ve `CVAR_UPDATE` dinlenir (oyunun Seçenekler penceresinde değişen CVar'lar).

## Uyumluluk (12)

- 12 §1.6'nın istisnaları: iki CVar CVarGuard üzerinden (ADR-041), bir global ve bir font nesnesi (ADR-039); sadece kullanıcı açtığında, hepsi geri verilir. Başka hiçbir CVar yazılmaz (`enableFloatingCombatText` sadece okunur).
- Blizzard frame'lerine, fonksiyonlarına ve diğer font nesnelerine dokunulmaz; kanca yok (sadece `ADDON_LOADED` dinlenir).
- Nestie kaldırılırsa geride bir şey kalmaz: CVar'lar her çıkışta geri yazılır, font global'i ve font nesnesi Nestie olmadan zaten oyunun değerine döner.

## Dil anahtarları

| Anahtar | Türkçe | English |
|---|---|---|
| `MODULE_COMBATTEXT_TITLE` | Savaş Yazısı | Combat Text |
| `COMBATTEXT_SUBTITLE` | Oyunun hasar sayılarını daha kolay okunur yap | Make the game's damage numbers easier to read |
| `COMBATTEXT_NUMBERS_TITLE` / `_SELF_TITLE` / `_PREVIEW_TITLE` | Hasar sayıları / Kendi savaş yazın / Önizleme | Damage numbers / Your combat text / Preview |
| `COMBATTEXT_FONT_*` | Anton · uzun, Russo One · yuvarlak, Bangers · çizgi roman, Archivo Black · geniş, Inter · sade, Oyunun kendi fontu | Anton · tall, Russo One · rounded, Bangers · comic, Archivo Black · wide, Inter · clean, The game's own |
| `COMBATTEXT_PENDING` | Bir sonraki girişte görünür | Shows at your next login |
| `COMBATTEXT_SIZE` / `_STRAIGHT_UP` | Boyut / Düz yukarı çıksın | Size / Rise straight up |

## Kabul kriterleri

- [ ] Varsayılanla hiçbir şeye dokunulmaz: `/nestie debug combattext` → `Styling: no`, CVar'lar ve fontlar oyunun.
- [ ] Anahtarı aç: kendi savaş yazın (ekranın ortası) anında Anton; sayılar düz yukarı çıkar; boyut kaydırıcısı anında büyütür.
- [ ] Karakter ekranına çıkıp gir: hedeflerin üstündeki sayılar Anton; "Bir sonraki girişte görünür" satırı yok.
- [ ] Önizleme seçilen fontu hemen gösterir; dil değişince alt yazılar reload'suz değişir.
- [ ] Anahtarı kapat, `/nestie safe` veya modülü kapat: boyut ve hareket anında geri gelir, font bir sonraki girişte.
- [ ] Savaşta ayar değiştir: hata yok, CVar'lar savaş bitince yazılır.
- [ ] Taint kaydında `Nestie` yok. Offline: `tests/combattext_spec.lua`, `tests/fonts_spec.lua`.

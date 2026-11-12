# Probe sonuçları (P0-2)

`CraftBuddyProbe.lua`, oyunun yazdığı SavedVariables dosyasının birebir kopyasıdır (sadece satır sonları LF'ye çevrildi):

```
World of Warcraft\_classic_beta_\WTF\Account\<HESAP>\SavedVariables\CraftBuddyProbe.lua
```

Dosya her turda üzerine yazılır. `CraftBuddyProbeDB.reports` birikir (`/nprobe clear` yapılmadıkça), eski turlar git geçmişinde kalır. Okunan sonuçlar `docs/01-TARGET-CLIENT.md` doğrulama tablosuna işlenir.

## Turlar

| Tur | Tarih | İstemci | Karakter | Yer | İçerik |
|---|---|---|---|---|---|
| 1 | 2026-10-15 | 1.60.1 (70374), Interface 16001, `WOW_PROJECT_ID` 18, enUS | Orc Warlock 6 (Horde) | Durotar (2 rapor: `Durotar`, `menuas`) | `reports`, `menuTags`, `menuTest` |
| 2 | 2026-10-15 | aynı | aynı | Orgrimmar (2 rapor), axis, menü testi (`menu-test.png`), satıcı/eğitmen etkileşimleri | `axis`, `interactions`, round-2 alanları; `font-test.png` |

### 1. tur notları

- `axis` ve `interactions` kaydı yok: `/nprobe axis` çalıştırılmadı, NPC etkileşimi kaydedilmedi. V05 önce iki rapordaki konumlardan türetildi, 2. turdaki `axis` kaydı aynı sonucu verdi.
- `menuTest` **geçersizdi**: probe `FontString:SetFont` kullanıyordu. Blizzard'ın menü compositor'ı bu çağrıyı sessizce engeller; `fontStringsChanged = 1` font değişti demek değildi (ADR-014).

### 2. tur notları

- Dosyadaki `menuTest` kaydı 2. turundur: `method = "SetFontObject"`, `fontBefore` = EllesmereUI `Expressway.TTF`, `fontAfter` = `Fonts\ARIALN.TTF`. Ekran görüntüsü: `menu-test.png` (B satırı doğru, A'da `İ` kutu).
- `font-test.png`: `/nprobe font` penceresi (FRIZQT, skurri, MORPHEUS'ta `ğ ş İ` kutu, ARIALN doğru).
- `interactions` 1–24 Durotar'da (Spirit Healer, Brakk; sadece `GOSSIP_SHOW`), 25–42 Orgrimmar'da (Morgum, Kaja, Mirket, Hanashi, Orgrimmar Grunt).
- Eğitmenlerde (Mirket, Hanashi) `services` boş: `TRAINER_SHOW` anında liste dolmamış (V25). Probe artık listeyi 0,5 sn sonra tekrar okuyor ve `eventRegistration` kaydediyor; bu alanlar bu dosyada henüz yok.

## Açık kalan

Tek isteğe bağlı oyun adımı: `tools/CraftBuddyProbe/README.md` → "2. tur: kalan tek adım" (V25, V31). Diğer açık satırlar ADR-015'e göre ilgili görevlerde kapanır.

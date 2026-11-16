# YouTube Shorts reklamı

34 saniyelik, 1080 × 1920 (9:16), 30 fps tanıtım videosu. Görseller `docs/ui-mockup-v4.html` tasarım dilinden canlandırılır (oyun içi kayıt değildir); müzik ve efektler `music.py` ile sıfırdan sentezlenir, telif sorunu yoktur.

```bash
node tools/promo/render.js --lang tr
```

```bash
node tools/promo/render.js --lang en
```

Çıktı: `tools/promo/out/craftbuddy-short-<dil>.mp4` (`out/` git'e girmez). Tek kare kontrolü: `--stills 4,8.6,25.8`. Tarayıcıda önizleme: `short.html?lang=tr&t=8.6`.

Gerekenler: Playwright + Chromium, ffmpeg, Python 3 + numpy.

## Akış (saniye)

| Zaman | Sahne |
|---|---|
| 0–3 | Kanca: sekmeler yağar, "Meslek kasmak için... hâlâ 12 sekme mi?" |
| 3–5.5 | Düşüş (drop): örs maskot, CraftBuddy yazısı |
| 5.5–10.5 | 300'e rehber: "9 tanesini yap", beceri 142 → 148, adım tamam |
| 10.5–14.5 | Alışveriş: çanta/banka/diğer karakterler, Auctionator'a gönder |
| 14.5–18.5 | Kâr: en çok kazandıran tarifler, altın yağmuru |
| 18.5–23 | Toplama: ışıltılar, oturum kartı, minimap rotası |
| 23–26.5 | Balık: tek tuş, şamandıra, yakalama |
| 26.5–29.5 | Yol tarifi: "Booty Bay", adımlar, yön hapı |
| 29.5–34 | Kapanış: Ücretsiz, TR & EN, "CurseForge'da ara: CraftBuddy" |

Sahne zamanları değişirse `music.py` içindeki efekt zamanları da aynı saniyelere çekilir.

## Yükleme metni

**Başlık (TR):** `Meslek kasmak için 12 sekme açma 😅 CraftBuddy | WoW Forever #shorts`

**Açıklama (TR):**

```
CraftBuddy: WoW Forever için ücretsiz meslek addonu.
✔ 1'den 300'e adım adım rehber
✔ Alışveriş listesi + Auctionator'a gönder
✔ Kâr: hangi tarif kazandırır
✔ Toplama ışıltıları, oturum ve minimap rotası
✔ Tek tuşla balık
✔ Adım adım yol tarifi
Tamamen Türkçe ve İngilizce. CurseForge'da "CraftBuddy" ara.
https://www.curseforge.com/wow/addons/craftbuddy

#worldofwarcraft #wow #wowforever #wowaddon #addon #meslek #shorts
```

**Title (EN):** `Stop leveling professions with 12 tabs open 😅 CraftBuddy | WoW Forever #shorts`

**Description (EN):**

```
CraftBuddy: a free profession addon for WoW Forever.
✔ Step-by-step guide from 1 to 300
✔ Shopping list + send to Auctionator
✔ Profit: which recipe actually pays
✔ Gathering glows, sessions and a minimap route
✔ One-key fishing
✔ Step-by-step directions
Fully English and Turkish. Search "CraftBuddy" on CurseForge.
https://www.curseforge.com/wow/addons/craftbuddy

#worldofwarcraft #wow #wowforever #wowaddon #addon #professions #shorts
```

> CurseForge adresi proje ID'sinden (`1801338`) tahmin edildi; yüklemeden önce proje sayfasından doğru slug'ı kontrol et.

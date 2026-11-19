# Sosyal medya görselleri

CraftBuddy'nin Instagram ve YouTube hesapları için görseller. Özellik ekranları CurseForge galerisinden (`tools/gallery/promo.js`) gelir, `docs/ui-mockup-v4.html` üstünde çizilir; görünüm Modern temanınkidir.

```bash
node tools/social/posts.js
```

Çıktı `tools/social/out/` (git'e girmez):

| Dosya | Boyut | Nerede |
|---|---|---|
| `<dil>/01-cover.png` … `06-directions.png` | 1080 × 1350 (4:5) | Instagram akış postları, YouTube topluluk gönderileri |
| `avatar.png` | 800 × 800 | Instagram ve YouTube profil fotoğrafı (daire kırpılınca da düzgün) |
| `<dil>/youtube-banner.png` | 2560 × 1440 | YouTube kanal kapağı; yazı 1546 × 423 güvenli alanda |

Tek dosya: `--only cover`, tek dil: `--lang tr`.

## Paylaşım sırası

Instagram profilde en yeni post sol üstte durur. Kapak sol üstte dursun diye **ters sırada** paylaşılır: önce `06-directions`, en son `01-cover`. Altı post ızgarada iki tam satır olur. Günde iki post, üç günde biter; reklamlar ondan sonra başlar.

| Sıra | Dosya |
|---|---|
| 1. gün | `06-directions`, `05-gathering` |
| 2. gün | `04-shopping`, `03-profit` |
| 3. gün | `02-guide`, `01-cover` |

Tek bir hesap iki dile de hitap ettiği için görseller **İngilizce**, açıklamalar iki dilli (önce İngilizce, altında Türkçe). Türkçe görseller (`out/tr/`) Türkçe reklamlar ve Türkçe topluluklar için durur.

Instagram'da açıklamadaki link tıklanmaz; CurseForge linki biyografide durur. Instagram bir postta en fazla 5 hashtag kabul eder.

## Biyografi

**Instagram (150 karakter):**

```
Free profession addon for WoW Forever ⚒️
Guide to 300 · Profit · Gathering · Fishing
English & Türkçe
⬇️ CurseForge
```

Link: `https://www.curseforge.com/wow/addons/craftbuddy`

**YouTube kanal açıklaması:**

```
CraftBuddy is a free profession addon for World of Warcraft: Forever. Every profession from 1 to 300 in one clean window: a step-by-step guide, a shopping list, profit by recipe, a craft queue, gathering and fishing helpers, and step-by-step directions. Fully English and Turkish.

CraftBuddy, WoW Forever için ücretsiz bir meslek addonu. Her meslek 1'den 300'e tek pencerede: adım adım rehber, alışveriş listesi, tarif başına kâr, üretim kuyruğu, toplama ve balık yardımcıları, adım adım yol tarifi. Tamamen Türkçe ve İngilizce.

Download / İndir: https://www.curseforge.com/wow/addons/craftbuddy

Not affiliated with Blizzard Entertainment.
```

## Açıklamalar

Her postun sonuna aynı satırlar eklenir:

```
⬇️ Free on CurseForge, link in bio · CurseForge'da ücretsiz, link biyografide
#wowforever #worldofwarcraft #wowaddons #mmorpg #curseforge
```

### 01-cover

```
Meet CraftBuddy: your profession companion for WoW Forever. Every profession from 1 to 300 in one clean window: what to craft next, what to buy, what sells, where to gather and fish, and how to get there. Free, and fully English and Turkish.

🇹🇷 CraftBuddy ile tanış: WoW Forever için meslek arkadaşın. Her meslek 1'den 300'e tek pencerede: sırada ne yapılır, ne alınır, ne kazandırır, nerede toplanır ve balık tutulur, oraya nasıl gidilir. Ücretsiz, tamamen Türkçe.
```

### 02-guide

```
Every profession to 300, step by step. CraftBuddy works out the whole way from your skill now: what to craft, how many, what it costs, and when to visit a trainer. One click puts the step in your craft queue.

🇹🇷 Her meslek 300'e, adım adım. CraftBuddy bulunduğun beceriden bütün yolu çıkarır: ne yapacağın, kaç tane, kaça mal olacağı ve ne zaman eğitmene gideceğin. Tek tıkla adım üretim kuyruğuna girer.
```

### 03-profit

```
Craft what sells. Every recipe you know, ranked by profit, with each reagent at its cheapest source: a vendor, the auction house or your own craft.

🇹🇷 Kazandıranı üret. Bildiğin her tarif kâra göre sıralı; her malzeme en ucuz kaynağından sayılır: satıcı, müzayede ya da kendi yapımın.
```

### 04-shopping

```
One list, every reagent. Everything your guide needs, checked against your bags, your bank and your other characters. Send what's missing to Auctionator in one click.

🇹🇷 Tek liste, her malzeme. Rehberinin istediği her şey; çantan, bankan ve diğer karakterlerinle karşılaştırılır. Eksikleri tek tıkla Auctionator'a gönder.
```

### 05-gathering

```
Farm where the gold is. Gathering sessions count every ore, herb, hide and fish with its worth, learn which places pay the most per hour, and make what's in front of you glow.

🇹🇷 Altının olduğu yerde topla. Toplama oturumları her madeni, bitkiyi, deriyi ve balığı değeriyle sayar, saatte en çok kazandıran yerleri öğrenir ve önündekini parlatır.
```

### 06-directions

```
Ask the way, get there. Type a town or Shift + right-click the world map: the fastest route comes step by step, on foot, by flight, boat, zeppelin or tram, with an arrow that points the way.

🇹🇷 Yolu sor, oraya git. Bir şehir yaz ya da dünya haritasında Shift + sağ tık: en hızlı rota adım adım gelir; yürüyerek, uçuşla, gemiyle, zeplinle ya da tramvayla, yolu gösteren bir okla.
```

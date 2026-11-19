# CurseForge proje sayfası

> CurseForge'daki proje alanlarına kopyalanacak metinler. Proje açıklaması CurseForge'da tutulur, paketleyici güncellemez; burası tek kaynak. Bir özellik eklenince iki dildeki açıklama da güncellenir.

## Alanlar

| Alan | Değer |
|---|---|
| Proje ID | `1801338` (TOC'ta `X-Curse-Project-ID`). Yönetim: `https://authors.curseforge.com/#/projects/1801338`. (`1762075` **Nestie'nin** projesidir; CraftBuddy oraya yüklenmez) |
| Oyun | World of Warcraft |
| Proje adı | `CraftBuddy` |
| Özet (summary) | `Your profession companion for WoW Forever: a guide to 300 for every profession, shopping list, profit, craft queue, gathering and fishing helpers, step-by-step directions, in one clean window.` |
| Ana kategori | Professions |
| Ek kategoriler | Auction & Economy, Map & Minimap, Bags & Inventory, Miscellaneous |
| Lisans | GNU General Public License version 3 (GPLv3) |
| Yorumlar | Açık (açıklama hata bildirimi için yorum istiyor) |
| Dağıtım | Allow distribution to 3rd party (WowUp gibi yöneticiler de indirebilir) |
| Logo (avatar) | [logo-512.png](logo-512.png) (512×512, `tools/textures` logosu, `bg.window` zemin, `accent` renk) |
| Dosya oyun sürümü | Forever `1.60.1` (Interface `16001`) |
| Bağış (Donate butonu) | Yazar paneli → proje ayarları → bağış alanı: `https://buymeacoffee.com/nestie`. Listede Buy Me a Coffee yoksa açıklamanın sonundaki "Support / Destek" bölümü yeterli (ADR-035) |

## Açıklama

Aşağıdaki iki bölüm (İngilizce üstte, Türkçe altta) açıklama alanına olduğu gibi yapıştırılır.

---

# CraftBuddy

**Your profession companion for World of Warcraft: Forever.** Every profession from 1 to 300 in one clean window: what to make next, what to buy, what sells, where to gather and fish, and how to get there.

> **Alpha.** CraftBuddy is new (it grew out of Nestie). Every feature starts **off**: with everything off CraftBuddy does nothing at all, as if it were not installed. Turn on what you want in Settings → Features, or pick what you do at the first start.

## Your professions

The sidebar lists your professions with their skill; a profession at its rank's cap turns yellow. Each one has its own page:

- **Guide to 300:** the whole way from your skill now: the step you are on as a big card (recipe × how many, the skill range, your reagents, the cost after selling the products back to a vendor), the next steps, and a trainer step at every rank's cap. It prefers recipes an experienced crafter would pick and tells you when another is much cheaper right now. "Cheapest" or "I gather" for the reagents.
- **Shopping:** every reagent the whole way needs, against your bags, your bank and your other characters'. **Send to Auctionator** makes a shopping list there.
- **Profit:** your recipes (or the ones a trainer teaches you now) by profit, from the cheapest source of each reagent: vendor, auction house or your own craft.
- **Queue:** queue a step or a recipe; at the profession window one click crafts the next row.
- **Enchanting:** an **Enchant and confirm** button that also answers "replace the enchant?", a **Disenchant** tab with "disenchant or sell?", and **Alt + click** to disenchant in your bags.
- **Gathering (Mining, Herbalism, Skinning):** where to gather at your skill, with a waypoint to each zone; sessions and gold per hour by place; glows on the ore, herb or quest object in front of you; a glow on corpses you can skin; node memory with a **route on the minimap**.
- **Fishing:** one-key fishing with the lure, a louder bobber, **where to level** at your skill, where each fish is caught, catch alerts (sound or voice), a fishing outfit that goes on and off with your session.
- **Lockpicking** and **Camping** pages, a **Characters** page with every character's professions and cooldowns, and tooltips that tell what your guides still need and who knows a recipe.

## Also

- **Directions:** Shift + right-click on the world map, or type a town in "Search or go", for a step-by-step route on foot, by flight, boat or zeppelin, with CraftBuddy's direction pill (or TomTom's arrow).
- **Conveniences:** auto repair, sell junk, fast loot, the best food at vendors.
- **Info Bar:** your main profession, the next cooldown, gold, durability, latency, FPS, clock and more.
- **Minimap:** one button that holds your addons' minimap buttons (optional).

## Languages

Fully localized in **English** and **Turkish**. Pick a language at first login, then what you do (gathering, crafting, fishing, everyday help). Switch any time without a reload (`/craftbuddy lang`).

## Commands

- `/craftbuddy` (or `/cbuddy`): open or close the CraftBuddy window
- `/craftbuddy menu`: the quick menu
- `/craftbuddy search <text>`: search settings and pages, or a town to go to
- `/craftbuddy move`: layout mode
- `/craftbuddy help`: every command
- `/craftbuddy safe`: turn every integration and hook off, for troubleshooting

## Compatibility

CraftBuddy works with the plain Blizzard UI and plays nicely with popular addons (Questie, TomTom, OpenMap, Auctionator, Pawn, ForeverGear, Forever Fishing, Lueur, ElvUI). Where another addon already does the same job, CraftBuddy says so and steps aside. It never changes another addon's settings, uses its own tooltip, and every integration can be turned off. It needs no libraries; LibDBIcon and LibDataBroker are used when another addon provides them.

## Credits

- Zone tables are derived from the [Questie](https://github.com/Questie/Questie) / [QuestieDB](https://github.com/Questie/QuestieDB) database (GPLv3). Thanks to the Questie team and its contributors.
- The fishing waters (what each area and fishing school gives, and where the schools appear) and where recipes are learned come from the [CMaNGOS classic-db](https://github.com/cmangos/classic-db) database (GPLv3). Thanks to the CMaNGOS team.
- Font: [Inter](https://rsms.me/inter/), under the SIL Open Font License 1.1.
- CraftBuddy is released under GPLv3.

## Support

CraftBuddy is free, and every feature is for everyone. If it saves you time, you can support its development:

- [Buy Me a Coffee](https://buymeacoffee.com/nestie)

Crypto (send only on the network shown):

- Tether (USDT), Tron (TRC-20) network: `TXDtCu6dMR9HMVmAGDHBeLcyWXfTVmjGdY`

In game: **Support** at the bottom of the sidebar (you can hide it in Settings → About).

---

# CraftBuddy (Türkçe)

**World of Warcraft: Forever için meslek arkadaşın.** Her meslek 1'den 300'e tek ve sade bir pencerede: sırada ne yapacağın, ne alacağın, ne satıldığı, nerede toplayıp balık tutacağın ve oraya nasıl gideceğin.

> **Alfa.** CraftBuddy yeni (Nestie'den doğdu). Her özellik **kapalı** başlar: hepsi kapalıyken CraftBuddy hiçbir şey yapmaz, yüklü değilmiş gibidir. İstediklerini Ayarlar → Özellikler'den aç ya da ilk açılışta neyle uğraştığını seç.

## Mesleklerin

Kenar çubuğunda meslekler becerileriyle durur; rütbe sınırındaki meslek sarıya döner. Her birinin kendi sayfası var:

- **300'e rehber:** bulunduğun beceriden bütün yol: üzerinde olduğun adım büyük kartta (tarif × kaç tane, beceri aralığı, malzemelerin, ürünleri satıcıya satınca kalan maliyet), sonraki adımlar ve her rütbe sınırında eğitmen adımı. Deneyimli bir zanaatkârın seçeceği tarifleri tercih eder, başka biri şu an çok daha ucuzsa söyler. Malzeme için "En ucuz" ya da "Kendim toplarım".
- **Alışveriş:** bütün yolun malzemesi; çantan, bankan ve diğer karakterlerininkiyle karşılaştırılır. **Auctionator'a gönder** orada alışveriş listesi kurar.
- **Kâr:** tariflerin (ya da eğitmenin şu an öğretebilecekleri) kâra göre; her malzeme en ucuz kaynağından: satıcı, müzayede ya da kendi yapımın.
- **Kuyruk:** bir adımı ya da tarifi kuyruğa ekle; meslek penceresinde tek tık sıradaki satırı yapar.
- **Enchanting:** "eskisinin yerine geçsin mi?" sorusunu da geçen **Enchant bas ve onayla** düğmesi, "boz mu sat mı?" diyen **Disenchant** sekmesi ve çantada **Alt + tık** ile bozma.
- **Toplama (Madencilik, Bitki, Deri):** becerine göre nerede toplanır, her bölgeye yol işaretiyle; oturumlar ve yer başına saatlik kazanç; önündeki maden, bitki ya da görev nesnesinde ışıltı; deri yüzülebilir cesette ışıltı; **minimapte rota** çizen toplama noktası hafızası.
- **Balıkçılık:** yemi de takan tek tuşla balık, yüksek şamandıra sesi, becerine göre **nerede kasılır**, hangi balık nerede, yakalama uyarıları (ses ya da konuşma), oturumla giyilip çıkarılan balık takımı.
- **Kilit Açma** ve **Kamp** sayfaları, her karakterin meslek ve bekleme sürelerini gösteren **Karakterler** sayfası, rehberlerinin daha neye ihtiyacı olduğunu ve bir tarifi kimin bildiğini söyleyen tooltip'ler.

## Ayrıca

- **Yol tarifi:** dünya haritasında Shift + sağ tık ya da "Ara veya git"e bir şehir adı: yürüyerek, uçuşla, gemiyle ya da zeplinle adım adım rota; CraftBuddy'nin yön okuyla (ya da TomTom'un okuyla).
- **Kolaylıklar:** otomatik tamir, çöp satışı, hızlı yağma, satıcıda en iyi yiyecek.
- **Bilgi çubuğu:** ana mesleğin, sıradaki bekleme süresi, altın, dayanıklılık, ping, FPS, saat ve daha fazlası.
- **Minimap:** addonlarının minimap butonlarını tek butonda toplar (isteğe bağlı).

## Diller

Baştan sona **Türkçe** ve **İngilizce**. Dili ilk girişte seç, sonra neyle uğraştığını (toplama, zanaat, balıkçılık, günlük yardım). İstediğin zaman `/reload` olmadan değiştir (`/craftbuddy lang`). Türkçe arayüzde oyun terimleri Türkçe veya orijinal (İngilizce) gösterilebilir.

## Komutlar

- `/craftbuddy` (veya `/cbuddy`): CraftBuddy penceresini aç veya kapat
- `/craftbuddy menu`: hızlı menü
- `/craftbuddy ara <metin>`: ayarları ve sayfaları ara, ya da gidilecek bir şehir
- `/craftbuddy move`: yerleşim modu
- `/craftbuddy help`: bütün komutlar
- `/craftbuddy safe`: sorun ararken bütün entegrasyonları ve kancaları kapat

## Uyumluluk

CraftBuddy düz Blizzard arayüzüyle çalışır ve popüler addonlarla (Questie, TomTom, OpenMap, Auctionator, Pawn, ForeverGear, Forever Fishing, Lueur, ElvUI) çakışmaz. Başka bir addon aynı işi zaten yapıyorsa bunu söyler ve kenara çekilir. Başka addonların ayarlarına dokunmaz, kendi tooltip'ini kullanır ve her entegrasyon kapatılabilir. Kütüphane gerektirmez; başka bir addon LibDBIcon ve LibDataBroker getirirse onları kullanır.

## Atıflar

- Bölge tabloları [Questie](https://github.com/Questie/Questie) / [QuestieDB](https://github.com/Questie/QuestieDB) veritabanından türetilir (GPLv3). Questie ekibine ve katkı verenlere teşekkürler.
- Balık suları (her bölgenin ve balık sürüsünün verdikleri, sürülerin çıktığı yerler) ve tariflerin nerede öğrenildiği [CMaNGOS classic-db](https://github.com/cmangos/classic-db) veritabanından gelir (GPLv3). CMaNGOS ekibine teşekkürler.
- Font: [Inter](https://rsms.me/inter/), SIL Open Font License 1.1.
- CraftBuddy GPLv3 lisanslıdır.

## Destek

CraftBuddy ücretsiz ve her özelliği herkese açık. Sana zaman kazandırıyorsa geliştirilmesine destek olabilirsin:

- [Buy Me a Coffee](https://buymeacoffee.com/nestie)

Kripto (sadece gösterilen ağdan gönder):

- Tether (USDT), Tron (TRC-20) ağı: `TXDtCu6dMR9HMVmAGDHBeLcyWXfTVmjGdY`

Oyunda: kenar çubuğunun altındaki **Destek** (Ayarlar → Hakkında'dan gizleyebilirsin).

---

## Destek ve bağış kuralları

Linkler ve adresler üç yerde aynıdır: `CraftBuddy/Data/Support.lua` (oyundaki Destek sayfası), yukarıdaki iki "Support / Destek" bölümü ve `.github/FUNDING.yml`. Biri değişince üçü birlikte güncellenir; `tests/support_spec.lua` farkı yakalar. Ayrıntılar ve gerekçe: ADR-035.

- CurseForge: bağış linkleri açıklamanın **en altında** ve küçük kalır; bağışçılara özel özellik tanıtılmaz.
- Blizzard (UI Add-On Development Policy, kural 5): oyun içinde bağış istemek yasak. Destek sayfası bu yüzden kendiliğinden hiçbir şey göstermez ve kapatılabilir; bağışçılara hiçbir ayrıcalık verilmez (kural 1).
- Kripto: her adresin yanında ağı yazar; yanlış ağdan gönderilen para kaybolur.
- Teşekkür listesi (ADR-040): oyundaki Destek sayfasında, `CraftBuddy/Data/Support.lua` → `thanks`. Sadece listelenmeye **izin veren** destekçinin adı girer (Buy Me a Coffee'de yazdığı ad ya da istediği ad; kripto bağışçısı ancak kendisi söylerse). Tutar ve sıra yazılmaz, sayfa adları alfabetik sıralar. Çıkmak isteyen hemen çıkarılır; değişiklik bir sonraki sürümle oyuna gelir. CurseForge açıklamasında "bağış yap, adın oyunda görünsün" gibi bir şey yazılmaz (ayrıcalık tanıtımı sayılır).

## Yeni sürüm yayınlama

**Varsayılan: her sürüm önce alpha çıkar** (kullanıcı kararı 2026-11-17). Sürüm `X.Y.Z-alpha.N` (ör. `0.2.42-alpha.1`; ilk alpha `.1`, aynı sürümün düzeltmesi `.2`, …). Kullanıcı oyunda dener; "full release'e çevir" deyince aynı sürüm ekisiz çıkar (`0.2.42`). Kullanıcı açıkça "full release" demedikçe ekisiz sürüm çıkarılmaz.

- **Alpha:** `CHANGELOG.md`'nin en üstündeki başlık `## 0.2.42-alpha.1`; Run workflow'a sürüm `0.2.42-alpha.1`. CurseForge'da Alpha dosyası, GitHub'da ön sürüm (pre-release) olur.
- **Alpha'yı full release'e çevirme:** başlık `## 0.2.42-alpha.N` → `## 0.2.42` (metin aynı kalır; aradaki alpha'ların notları tek bölümde birleşir), commit, Run workflow'a `0.2.42`. Eski alpha etiketleri ve dosyaları kalır.
- Bir alpha açıkken yeni iş gelirse: aynı sürümün sonraki alpha'sı (`0.2.42-alpha.2`), notu aynı bölüme eklenir, başlık yeni alpha adını alır.

1. `CHANGELOG.md` en üste yeni sürümün bölümü: `## <sürüm>`, İngilizce metin, sonra `**Türkçe**` ve Türkçe metin. Paketleyici dosyanın tamamını CurseForge'daki değişiklik notu yapar.
2. `lua tests/run.lua` geçer.
3. Etiket: `git tag -a 1.0.0 -m "CraftBuddy 1.0.0"` ve `git push origin 1.0.0`. Etiket `v` ile başlamaz: oyun sürümü `v{version}` olarak kendisi yazar.
   - Etikette `beta` geçerse CurseForge'da Beta, `alpha` geçerse Alpha, ikisi de yoksa Release dosyası olur.
   - Git'siz yol: GitHub → Actions → **Release** → **Run workflow**, dal `main`, sürüm `1.1.0` gibi. İş etiketi kendisi atar (`CHANGELOG.md` o sürümle başlamalı, etiket daha önce olmamalı), sonra 4. adım aynen. Bulut oturumları etiket push edemediği için onlar da bu yolu kullanır.
4. `.github/workflows/release.yml` testleri çalıştırır, BigWigs packager `CraftBuddy-<etiket>.zip`'i kurar, GitHub release'e ekler ve `CF_API_TOKEN` secret'ı ile TOC'taki `X-Curse-Project-ID` varsa CurseForge'a yükler (oyun sürümü Interface `16xxx` → Forever).

Yerelde paket denemesi (Git Bash; zip'i PowerShell kurar):

```bash
curl -sSL https://raw.githubusercontent.com/BigWigsMods/packager/master/release.sh -o /tmp/release.sh
bash /tmp/release.sh -d -z -t . -r .release
```

## Galeri

> Galeri, `docs/ui-mockup-v4.html`'in görünümüyle (Modern tema) çizilen **tasarım önizlemeleridir**; her resmin sol altında "Design preview" / "Tasarım önizlemesi" ve "örnek veri" yazar (ADR-034). Oyundan ekran görüntüleri gelince onlarla değiştirilir.

- Resimler `docs/curseforge/gallery/en/` ve `tr/` altında, 1920 × 1080, iki dilde aynı sıra ve adla **5'er resim** (2026-11-15). Her resim tek bir özelliği anlatır: solda başlık, kısa açıklama ve üç madde, sağda o özelliğin ekranı. Paketlenmez (`.pkgmeta` `docs`'u dışarıda bırakır).
- Seçim: oyuncuyu en çok çeken beş şey, önem sırasıyla. İlk resim proje sayfasının vitrinidir ve addonun ana vaadini taşır (300'e rehber); sonra para (Kâr), alışveriş, toplama ve yol tarifi.
- Yeni sette eski resimler yerine geçer: CurseForge'da önce eski resimleri sil, sonra bu 5'i sırayla yükle. İngilizce set ana settir; Türkçe arayüzü göstermek için Türkçe setten `01-guide.png` eklenebilir.
- CurseForge resim başına en fazla **2 MB** alır. `shoot.js` 2 MB'ı aşan resmi `tools/gallery/shrink.py` ile küçültür (Python 3 ve Pillow gerekir); küçültemezse hata verir.
- Üretim: `node tools/gallery/shoot.js` (hepsi) veya `--only <ad>` (Playwright + Chromium). Resimlerin metni ve ekranları `tools/gallery/promo.js`'te; görünüm (token'lar, bileşenler, ikonlar, Inter) `docs/ui-mockup-v4.html`'den gelir. Ekranlardaki arayüz metinleri addonun kendi metinleridir (`CraftBuddy/Locales`). Kenar çubuğundaki sürüm `CHANGELOG.md`'nin en üstteki sürümüdür.
- Yükleme elle: CurseForge yazar paneli → proje → **Images** → yükle; her resme başlık ve tek satır açıklama girilir (aşağıdaki tablo).

| # | Dosya | Başlık (EN) | Açıklama (EN) | Başlık (TR) |
|---|---|---|---|---|
| 1 | `01-guide.png` | Every profession to 300 | The whole way from your skill now: what to craft, how many, what it costs, and when to visit a trainer. | Her meslek 300'e |
| 2 | `02-profit.png` | Craft what sells | Your recipes ranked by profit, each reagent at its cheapest source. Queue the winner and craft it in one click. | Kazandıranı üret |
| 3 | `03-shopping.png` | One shopping list | Every reagent the way to 300 needs, against your bags, bank and alts. Send what's missing to Auctionator. | Tek alışveriş listesi |
| 4 | `04-gathering.png` | Farm where the gold is | Gathering sessions with gold per hour by zone, and glows on the ore, herb or corpse in front of you. | Altının olduğu yerde topla |
| 5 | `05-directions.png` | Step-by-step directions | Type a town or Shift + right-click the map: the fastest route on foot, by flight, boat, zeppelin or tram. | Adım adım yol tarifi |

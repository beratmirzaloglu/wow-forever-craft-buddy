# CurseForge proje sayfası

> CurseForge'daki proje alanlarına kopyalanacak metinler. Proje açıklaması CurseForge'da tutulur, paketleyici güncellemez; burası tek kaynak. Bir özellik eklenince iki dildeki açıklama da güncellenir.

## Alanlar

| Alan | Değer |
|---|---|
| Proje ID | `1762075` (TOC'ta `X-Curse-Project-ID`). Yönetim: `https://authors.curseforge.com/#/projects/1762075` |
| Oyun | World of Warcraft |
| Proje adı | `CraftBuddy` |
| Özet (summary) | `A lightweight helper for WoW Forever: auto repair and junk selling, quest help, fishing and professions, gear upgrades, missing buffs and tracking, threat and an info bar, in one tidy window.` |
| Ana kategori | Miscellaneous |
| Ek kategoriler | Quests & Leveling, Professions, Bags & Inventory, Combat (CurseForge en fazla 4 ek kategori alıyor; 3.0 ile Map & Minimap ve Auction & Economy çıktı) |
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

**Your nest of handy tools for World of Warcraft: Forever.** A lightweight helper that takes the small daily chores off your hands: repairs and junk, quests, fishing and professions, gear upgrades, missing buffs and tracking, threat and the bars on your screen, all in one tidy window.

> **New in 3.3:** **flight times** beside the flight map (Settings → Waypoint, off by default), and several **skinnable corpses glow** at once (Professions, off by default). **3.1** brought upgrade icons in **Baganator** (CraftBuddy is its upgrade source) and buffs cast in combat leaving the reminder at once. Since 3.0 CraftBuddy is lighter: it leaves to other addons what they already do better: **Questie** for finding trainers and vendors, **Auctionator** for the auction house, **OpenMap** for a seamless map, **What's Training?** for your trainer's spells, and the game's own **Dungeon Journal**. The missing buff reminder also watches **Find Herbs, Find Minerals and Find Treasure**.

## The window

- **Overview:** the first page you see each session: every feature with its switch and the page it lives on.
- **Search:** type in the header to find any setting or page. Arrow keys and Enter take you there. `/craftbuddy search repair` works too.
- **Tidy pages:** a sidebar in two groups (Character, Utility), one card per feature that folds away while it is off, and a yellow band when another addon already does the same job, with a button to turn off CraftBuddy's side.
- **Quick menu:** right-click the minimap button to open CraftBuddy, switch your automations and start the layout mode.
- **Layout mode:** move the Info Bar, threat meter, buff icons, direction pill and the rest at once, even what isn't showing right now, with an optional grid (`/craftbuddy move`).

## Features

- **Conveniences:** auto repair (guild or own gold), sell junk with never-sell and always-sell lists, the best food for your level at vendors, fast loot, decline duels, accept invites from friends or your guild, accept resurrections, confirm bind-on-pickup loot.
- **Quests:** auto accept and turn in (you always pick between rewards yourself), quest marks and counts on nameplates, a coin on the reward that sells for most.
- **Professions:** one-key fishing that also puts the lure on, a sound enhancer for the bobber's splash, a gathering session window (catches, value, skill gain, history), where to fish in every area, a skill-up guide beside the profession window (tabs per recipe colour, and an Upgrades tab that marks what you can craft that Pawn, ForeverGear or CraftBuddy calls an upgrade) and the route to your rank's cap, and a glow on corpses you can skin. Values use Auctionator's prices when it is installed.
- **Gear:** upgrade percentage for every talent spec in item tooltips, green arrows on upgrades in bags, at vendors and on quest rewards (in Baganator its own upgrade icon), Pawn scale import.
- **Buffs:** icons for missing buffs, weapon oils and poisons, and tracking abilities (Find Herbs, Find Minerals, Find Treasure; your class's tracking if you want), each with its own switch. In combat the last list stays and a buff you cast leaves it at once.
- **Your screen:** the **Info Bar** (coordinates, gold, durability, latency, FPS and more, with a live preview to drag elements around), a **threat meter** in the game's damage meter look with an aggro warning, clearer **damage numbers** and hiding the bag bar and micro menu (**game bars**).
- **Directions:** Shift + right-click on the world map for a step-by-step route to any spot, on foot, by flight, boat, zeppelin or airship, with CraftBuddy's own direction pill (or TomTom's arrow), and flight times beside the flight master's map.

## Languages

Fully localized in **English** and **Turkish**. Pick a language at first login, then Simple, Recommended or your own choice of features. Switch any time without a reload (`/craftbuddy lang`).

## Commands

- `/craftbuddy` (or `/cbuddy`): open or close the CraftBuddy window
- `/craftbuddy menu`: the quick menu
- `/craftbuddy search <text>`: search settings and pages
- `/craftbuddy move`: layout mode
- `/craftbuddy help`: every command
- `/craftbuddy safe`: turn every integration and hook off, for troubleshooting

## Compatibility

CraftBuddy works with the plain Blizzard UI and plays nicely with popular addons (Questie, TomTom, OpenMap, Auctionator, ElvUI, minimap and button-bag addons). It never changes another addon's frames, menus or settings, adds nothing to Blizzard's menus, uses its own tooltip, and every integration can be turned off. It needs no libraries; LibDBIcon and LibDataBroker are used when another addon provides them.

## Credits

- Quest targets and zone tables are derived from the [Questie](https://github.com/Questie/Questie) / [QuestieDB](https://github.com/Questie/QuestieDB) database (GPLv3). Thanks to the Questie team and its contributors.
- The fishing waters (what each area and fishing school gives, and where the schools appear) and where recipes are learned come from the [CMaNGOS classic-db](https://github.com/cmangos/classic-db) database (GPLv3). Thanks to the CMaNGOS team.
- Fonts: [Inter](https://rsms.me/inter/); for the damage numbers [Anton](https://github.com/googlefonts/AntonFont), [Russo One](https://fonts.google.com/specimen/Russo+One), [Bangers](https://github.com/googlefonts/bangers) and [Archivo Black](https://github.com/Omnibus-Type/ArchivoBlack). All under the SIL Open Font License 1.1.
- CraftBuddy is released under GPLv3.

## Support

CraftBuddy is free, and every feature is for everyone. If it saves you time, you can support its development:

- [Buy Me a Coffee](https://buymeacoffee.com/nestie)

Crypto (send only on the network shown):

- Tether (USDT), Tron (TRC-20) network: `TXDtCu6dMR9HMVmAGDHBeLcyWXfTVmjGdY`

In game: **Support** at the bottom of the CraftBuddy window (you can hide it in Settings → Data and about).

---

# CraftBuddy (Türkçe)

**World of Warcraft: Forever için yardımcı araçların yuvası.** Her gün yaptığın küçük işleri senin yerine yapan hafif bir yardımcı: tamir ve çöpler, görevler, balık ve meslekler, ekipman yükseltmeleri, eksik bufflar ve takip, tehdit ve ekranındaki çubuklar; hepsi tek ve toplu bir pencerede.

> **3.3'te yeni:** uçuş haritasının yanında **uçuş süreleri** (Ayarlar → Waypoint, varsayılan kapalı) ve aynı anda birden çok **deri yüzülebilir ceset parlar** (Meslekler, varsayılan kapalı). **3.1** ile **Baganator**'da yükseltme ikonları (CraftBuddy onun yükseltme kaynağı) geldi, savaşta attığın buff hatırlatıcıdan hemen düşüyor. 3.0'dan beri CraftBuddy daha hafif: başka addonların zaten daha iyi yaptığı işleri onlara bırakıyor: eğitmen ve satıcı bulmak için **Questie**, müzayede için **Auctionator**, dikişsiz harita için **OpenMap**, eğitmende ne var diye bakmak için **What's Training?** ve oyunun kendi **Dungeon Journal**'ı. Eksik buff hatırlatıcısı **Find Herbs, Find Minerals ve Find Treasure**'ı da izler.

## Pencere

- **Genel bakış:** her oturumda ilk gördüğün sayfa: her özellik anahtarıyla ve bulunduğu sayfayla.
- **Arama:** başlığa yaz; her ayarı veya sayfayı bul. Ok tuşları ve Enter seni oraya götürür. `/craftbuddy ara tamir` de çalışır.
- **Toplu sayfalar:** iki gruplu kenar çubuğu (Karakter, Araçlar), her özellik için kapalıyken katlanan tek bir kart ve başka bir addon aynı işi zaten yapıyorsa CraftBuddy'nin tarafını kapatan düğmeli sarı bir bant.
- **Hızlı menü:** minimap butonuna sağ tıkla; CraftBuddy'yi aç, otomasyonlarını aç/kapat, yerleşim modunu başlat.
- **Yerleşim modu:** bilgi çubuğunu, tehdit sayacını, buff ikonlarını, yön okunu ve diğerlerini, şu an görünmeyenleri de, birden taşı; istersen ızgarayla (`/craftbuddy move`).

## Özellikler

- **Kolaylıklar:** otomatik tamir (lonca veya kendi paran), "asla satma" ve "her zaman sat" listeleriyle çöp satışı, satıcıda seviyene uygun en iyi yiyecek, hızlı yağma, düelloları reddetme, arkadaşlarından veya loncandan gelen davetleri kabul etme, diriltmeyi kabul etme, alınca bağlanan ganimeti onaylama.
- **Görevler:** otomatik kabul ve teslim (ödüller arasında seçimi her zaman sen yaparsın), nameplate'te görev işareti ve kalan sayı, en pahalıya satılan ödülde bir altın.
- **Meslekler:** yemi de takan tek tuşla balık, şamandıranın sesini öne çıkaran ses güçlendirici, toplama oturumu penceresi (toplananlar, değer, beceri artışı, geçmiş), her bölgede nerede balık tutulur, meslek penceresinin yanında beceri rehberi (tarif rengine göre sekmeler ve Pawn, ForeverGear ya da CraftBuddy'nin yükseltme dediği yapılabilir eşyaları gösteren Yükseltmeler sekmesi) ve rütbenin sınırına kadar yol planı, derisini yüzebileceğin cesetlerde ışık. Auctionator kuruluysa değerler onun fiyatıyla.
- **Ekipman:** eşya tooltip'inde her yetenek ağacı için yükseltme yüzdesi; çantada, satıcıda ve görev ödüllerinde yükseltmelere yeşil ok (Baganator'da onun kendi yükseltme ikonu); Pawn ölçeği içe aktarma.
- **Bufflar:** eksik bufflar, silah yağları ve zehirler, takip yetenekleri (Find Herbs, Find Minerals, Find Treasure; istersen sınıfının takipleri) için ikonlar, her birinin kendi anahtarıyla. Savaşta son liste kalır, attığın buff ondan hemen düşer.
- **Ekranın:** **bilgi çubuğu** (koordinat, para, dayanıklılık, gecikme, FPS ve fazlası; öğeleri sürükleyebileceğin canlı önizlemeyle), oyunun hasar sayacı görünümünde aggro uyarılı **tehdit sayacı**, daha okunur **hasar sayıları** ve çanta çubuğunu ve mikro menüyü gizleme (**oyun çubukları**).
- **Yol tarifi:** dünya haritasında Shift + sağ tık ile her yere adım adım rota; yürüyerek, uçuşla, gemiyle, zeplinle veya hava gemisiyle; CraftBuddy'nin kendi yön okuyla (ya da TomTom'un okuyla); uçuş ustasının haritasının yanında uçuş süreleri.

## Diller

Baştan sona **Türkçe** ve **İngilizce**. Dili ilk girişte seç, sonra Sade, Önerilen veya kendi seçtiğin özellikler. İstediğin zaman `/reload` olmadan değiştir (`/craftbuddy lang`). Türkçe arayüzde oyun terimleri Türkçe veya orijinal (İngilizce) gösterilebilir.

## Komutlar

- `/craftbuddy` (veya `/cbuddy`): CraftBuddy penceresini aç veya kapat
- `/craftbuddy menu`: hızlı menü
- `/craftbuddy ara <metin>`: ayarları ve sayfaları ara
- `/craftbuddy move`: yerleşim modu
- `/craftbuddy help`: bütün komutlar
- `/craftbuddy safe`: sorun ararken bütün entegrasyonları ve kancaları kapat

## Uyumluluk

CraftBuddy düz Blizzard arayüzüyle çalışır ve popüler addonlarla (Questie, TomTom, OpenMap, Auctionator, ElvUI, minimap ve buton toplayıcı addonlar) çakışmaz. Başka bir addonun frame'ine, menüsüne veya ayarına dokunmaz, Blizzard'ın menülerine bir şey eklemez, kendi tooltip'ini kullanır ve her entegrasyon kapatılabilir. Kütüphane gerektirmez; başka bir addon LibDBIcon ve LibDataBroker getirirse onları kullanır.

## Atıflar

- Görev hedefleri ve bölge tabloları [Questie](https://github.com/Questie/Questie) / [QuestieDB](https://github.com/Questie/QuestieDB) veritabanından türetilir (GPLv3). Questie ekibine ve katkı verenlere teşekkürler.
- Balık suları (her bölgenin ve balık sürüsünün verdikleri, sürülerin çıktığı yerler) ve tariflerin nerede öğrenildiği [CMaNGOS classic-db](https://github.com/cmangos/classic-db) veritabanından gelir (GPLv3). CMaNGOS ekibine teşekkürler.
- Fontlar: [Inter](https://rsms.me/inter/); hasar sayıları için [Anton](https://github.com/googlefonts/AntonFont), [Russo One](https://fonts.google.com/specimen/Russo+One), [Bangers](https://github.com/googlefonts/bangers) ve [Archivo Black](https://github.com/Omnibus-Type/ArchivoBlack). Hepsi SIL Open Font License 1.1.
- CraftBuddy GPLv3 lisanslıdır.

## Destek

CraftBuddy ücretsiz ve her özelliği herkese açık. Sana zaman kazandırıyorsa geliştirilmesine destek olabilirsin:

- [Buy Me a Coffee](https://buymeacoffee.com/nestie)

Kripto (sadece gösterilen ağdan gönder):

- Tether (USDT), Tron (TRC-20) ağı: `TXDtCu6dMR9HMVmAGDHBeLcyWXfTVmjGdY`

Oyunda: CraftBuddy penceresinin altındaki **Destek** (Ayarlar → Veri ve hakkında'dan gizleyebilirsin).

---

## Destek ve bağış kuralları

Linkler ve adresler üç yerde aynıdır: `CraftBuddy/Data/Support.lua` (oyundaki Destek sayfası), yukarıdaki iki "Support / Destek" bölümü ve `.github/FUNDING.yml`. Biri değişince üçü birlikte güncellenir; `tests/support_spec.lua` farkı yakalar. Ayrıntılar ve gerekçe: ADR-035.

- CurseForge: bağış linkleri açıklamanın **en altında** ve küçük kalır; bağışçılara özel özellik tanıtılmaz.
- Blizzard (UI Add-On Development Policy, kural 5): oyun içinde bağış istemek yasak. Destek sayfası bu yüzden kendiliğinden hiçbir şey göstermez ve kapatılabilir; bağışçılara hiçbir ayrıcalık verilmez (kural 1).
- Kripto: her adresin yanında ağı yazar; yanlış ağdan gönderilen para kaybolur.
- Teşekkür listesi (ADR-040): oyundaki Destek sayfasında, `CraftBuddy/Data/Support.lua` → `thanks`. Sadece listelenmeye **izin veren** destekçinin adı girer (Buy Me a Coffee'de yazdığı ad ya da istediği ad; kripto bağışçısı ancak kendisi söylerse). Tutar ve sıra yazılmaz, sayfa adları alfabetik sıralar. Çıkmak isteyen hemen çıkarılır; değişiklik bir sonraki sürümle oyuna gelir. CurseForge açıklamasında "bağış yap, adın oyunda görünsün" gibi bir şey yazılmaz (ayrıcalık tanıtımı sayılır).

## Yeni sürüm yayınlama

1. `CHANGELOG.md` en üste yeni sürümün bölümü: `## <sürüm>`, İngilizce metin, sonra `**Türkçe**` ve Türkçe metin. Paketleyici dosyanın tamamını CurseForge'daki değişiklik notu yapar.
2. `lua tests/run.lua` geçer.
3. Etiket: `git tag -a 1.0.0 -m "CraftBuddy 1.0.0"` ve `git push origin 1.0.0`. Etiket `v` ile başlamaz: oyun sürümü `v{version}` olarak kendisi yazar.
   - Etikette `beta` geçerse CurseForge'da Beta, `alpha` geçerse Alpha, ikisi de yoksa Release dosyası olur.
   - Git'siz yol: GitHub → Actions → **Release** → **Run workflow**, dal `master`, sürüm `1.1.0` gibi. İş etiketi kendisi atar (`CHANGELOG.md` o sürümle başlamalı, etiket daha önce olmamalı), sonra 4. adım aynen. Bulut oturumları etiket push edemediği için onlar da bu yolu kullanır.
4. `.github/workflows/release.yml` testleri çalıştırır, BigWigs packager `CraftBuddy-<etiket>.zip`'i kurar, GitHub release'e ekler ve `CF_API_TOKEN` secret'ı ile TOC'taki `X-Curse-Project-ID` varsa CurseForge'a yükler (oyun sürümü Interface `16xxx` → Forever).

Yerelde paket denemesi (Git Bash; zip'i PowerShell kurar):

```bash
curl -sSL https://raw.githubusercontent.com/BigWigsMods/packager/master/release.sh -o /tmp/release.sh
bash /tmp/release.sh -d -z -t . -r .release
```

## Galeri

> Oyun 4 Kasım'da çıkana kadar galeri, mockup'tan üretilen **tasarım önizlemeleridir** (her resmin sol alt köşesinde "Design preview" / "Tasarım önizlemesi"). Çıkışta oyundan alınan ekran görüntüleriyle değiştirilir (ADR-034).

- Resimler `docs/curseforge/gallery/en/` ve `tr/` altında, 1920 × 1080, iki dilde aynı sıra ve adla 10'ar resim (2026-11-05, 3.0 ile: kaldırılan özelliklerin resimleri çıktı). Paketlenmez (`.pkgmeta` `docs`'u dışarıda bırakır).
- Yeni sette eski resimler yerine geçer: CurseForge'da önce eski resimleri sil, sonra bu 10'u sırayla yükle (ilk resim proje sayfasının vitrinidir: `01-overview.png`).
- CurseForge resim başına en fazla **2 MB** alır. `shoot.js` 2 MB'ı aşan resmi `tools/gallery/shrink.py` ile küçültür (önce kayıpsız sıkıştırma, yetmezse 256 renk; Python 3 ve Pillow gerekir); küçültemezse hata verir.
- Üretim: `node tools/gallery/shoot.js` (hepsi) veya `--only <ad>` (Playwright + Chromium). Her resim `docs/ui-mockup.html`'in bir bölümünün parçalarını kopyalar; görünüm mockup'la aynı kalır. Kenar çubuğundaki sürüm `CHANGELOG.md`'nin en üstteki sürümüdür.
- Yükleme elle: CurseForge yazar paneli → proje → **Images** → yükle; her resme başlık ve tek satır açıklama girilir (aşağıdaki tablo). Önce İngilizce set; Türkçe arayüzü göstermek için Türkçe setten birkaç resim eklenebilir.

| # | Dosya | Başlık (EN) | Başlık (TR) |
|---|---|---|---|
| 1 | `01-overview.png` | Everything at a glance | Her şey bir bakışta |
| 2 | `02-search.png` | Find anything | Her şeyi bul |
| 3 | `03-routes.png` | Step-by-step routes | Adım adım yol tarifi |
| 4 | `04-quests.png` | Quests | Görevler |
| 5 | `05-screen.png` | Your screen in one place | Ekranın tek yerde |
| 6 | `06-combat-gear.png` | Threat, reminders and gear | Tehdit, hatırlatmalar ve ekipman |
| 7 | `07-conveniences.png` | Conveniences | Kolaylıklar |
| 8 | `08-reminders.png` | Every reminder in one place | Bütün hatırlatıcılar tek yerde |
| 9 | `09-layout.png` | Layout mode | Yerleşim modu |
| 10 | `10-language.png` | English and Turkish, ready in two steps | Türkçe ve İngilizce, iki adımda hazır |

Açıklama alanına resimdeki alt metin yazılır (`tools/gallery/shoot.js` → `SHOTS`).

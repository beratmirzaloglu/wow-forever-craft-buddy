# CurseForge proje sayfası

> CurseForge'daki proje alanlarına kopyalanacak metinler. Proje açıklaması CurseForge'da tutulur, paketleyici güncellemez; burası tek kaynak. Bir özellik eklenince iki dildeki açıklama da güncellenir.

## Alanlar

| Alan | Değer |
|---|---|
| Proje ID | `1801338` (TOC'ta `X-Curse-Project-ID`). Yönetim: `https://authors.curseforge.com/#/projects/1801338`. (`1762075` **Nestie'nin** projesidir; CraftBuddy oraya yüklenmez) |
| Oyun | World of Warcraft |
| Proje adı | `CraftBuddy` |
| Özet (summary) | `Every profession to 300 in WoW Forever: a step-by-step guide, shopping list, profit, craft queue, gathering glows, one-key fishing and directions, in one window that looks like the game.` |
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

**Every profession to 300 in World of Warcraft: Forever, without a browser tab.** CraftBuddy tells you what to craft next, what to buy, what sells, where to gather and fish, and how to get there, in one clean window that looks like part of the game.

- **Ready the moment you log in.** Pick a language and a look (**Classic**, the game's own frames, or **Modern**) and you are done. The welcome window shows what CraftBuddy turned on for you, each with its switch.
- **Light by design.** Every feature can be turned off. With everything off, CraftBuddy does nothing at all: no events, no hooks, no frames, as if it were not installed.
- **Plays nice.** Works with the plain Blizzard UI and with Questie, TomTom, Auctionator, Pawn, ElvUI and more. Where another addon already does a job, CraftBuddy says so and steps aside.

## Today: your next step, one click away

Each session opens on **Today**: one step for each of your professions (craft this recipe, fish at that water, gather in that zone, learn the next rank) and one button that does it or takes you there. No profession yet? It tells you how to get one.

## Crafting: Path · List · Profit

Blacksmithing, Leatherworking, Tailoring, Engineering, Alchemy, Enchanting, Cooking, First Aid: every crafting profession gets the same three tabs.

- **Path to 300.** The step you are on as a big card: recipe × how many, the skill range, your reagents and the real cost after you sell the products back to a vendor. Then the next steps, and a trainer step at every rank's cap. It picks the recipes an experienced crafter would and tells you when another is much cheaper right now. Craft the step from the guide with one click.
- **Specializations.** At Armorsmith, Weaponsmith, Gnomish or Goblin Engineering, Dragonscale, Elemental or Tribal Leatherworking, the guide names each choice's quest and who gives it, with a button that points the arrow there.
- **Recipes to learn.** What you are missing and where to learn or buy it (trainers and recipe vendors, Forever's own too), with Pawn's upgrade percentage on the gear you could make.
- **List.** Your craft queue (drag to reorder; at the profession window one click crafts the next row) and every reagent the whole way needs, counted against your bags, your bank and your other characters. When making a reagent yourself is cheaper, it says "make 93 yourself" and what that saves. **Send to Auctionator** builds a shopping list of just the auction house items.
- **Profit.** Your recipes, or what a trainer teaches you now, ranked by profit, each reagent from its cheapest source: vendor, auction house or your own craft.
- **Enchanting.** An **Enchant and confirm** button that also answers "replace the enchant?", a **Disenchant** tab that asks "disenchant or sell?" and keeps Pawn upgrades safe, a disenchant list beside the profession window, and **Alt + click** to disenchant in your bags.

## Gathering: Mining, Herbalism, Skinning

- **Where to gather** at your skill, with directions to each zone.
- **Glows** on the ore, herb, chest or quest object in front of you: small and dim from afar, bright once your skill and range allow.
- **Skinnable corpses** wear the game's own hide icon, and a skinning key skins the one in front of you.
- **Sessions** with gold per hour by place, a tracking reminder, and node memory with a route on the minimap.

## Fishing: Path · Fish · Sessions

- Opens on **what to do now**: the nearest water where no fish gets away, a Directions button, and what that fish cooks into.
- **One-key fishing** that puts the lure on too, a **louder bobber** splash, and a lure reminder.
- Where each fish is caught, catch alerts (sound or voice), and a fishing outfit that goes on and off with your session.

## Also in the box

- **Directions.** Shift + right-click the world map, or type a town into "Search or go": a step-by-step route on foot, by flight, boat or zeppelin, with CraftBuddy's direction pill (or TomTom's arrow) and flight times.
- **QoL.** Auto-repair (guild funds first), sell junk, the best food at vendors, the best quest reward, fast loot, auto-accept and turn in quests, game bars hidden or shown on mouseover.
- **Info Bar.** Your main profession, the next cooldown, gold, durability, bag space, latency, FPS, clock, XP and more.
- **Characters.** Every character's professions and cooldowns; tooltips say what your guides still need and which of your characters knows a recipe.
- **Minimap.** One button that holds your addons' minimap buttons.
- Profiles, a search that finds every setting, and a layout mode that moves everything at once.

## Languages

Fully localized in **English** and **Turkish**. Pick a language at first login and switch any time without a reload (`/craftbuddy lang`).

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

**World of Warcraft: Forever'da her meslek 300'e, tarayıcı sekmesi açmadan.** CraftBuddy sırada ne yapacağını, ne alacağını, neyin satıldığını, nerede toplayıp balık tutacağını ve oraya nasıl gideceğini söyler; hepsi oyunun parçası gibi duran tek ve sade bir pencerede.

- **Girer girmez hazır.** Bir dil ve bir görünüm seç (**Klasik**, oyunun kendi çerçeveleri, ya da **Modern**), o kadar. Karşılama penceresi CraftBuddy'nin senin için neyi açtığını, her birini anahtarıyla gösterir.
- **Bilerek hafif.** Her özellik kapatılabilir. Hepsi kapalıyken CraftBuddy hiçbir şey yapmaz: olay yok, kanca yok, pencere yok; yüklü değilmiş gibidir.
- **İyi komşu.** Düz Blizzard arayüzüyle, Questie, TomTom, Auctionator, Pawn, ElvUI ve daha fazlasıyla çalışır. Başka bir addon bir işi zaten yapıyorsa CraftBuddy bunu söyler ve kenara çekilir.

## Bugün: sıradaki adımın tek tık uzakta

Her oturum **Bugün** sayfasıyla açılır: her mesleğin için tek adım (şu tarifi yap, şu suda balık tut, şu bölgede topla, sıradaki rütbeyi öğren) ve onu yapan ya da seni oraya götüren tek düğme. Henüz mesleğin yok mu? Nasıl alacağını söyler.

## Üretim: Yol · Liste · Kâr

Blacksmithing, Leatherworking, Tailoring, Engineering, Alchemy, Enchanting, Cooking, First Aid: her üretim mesleğinde aynı üç sekme.

- **300'e yol.** Üzerinde olduğun adım büyük bir kartta: tarif × kaç tane, beceri aralığı, malzemelerin ve ürünleri satıcıya geri satınca kalan gerçek maliyet. Sonra sıradaki adımlar ve her rütbe sınırında eğitmen adımı. Deneyimli bir zanaatkârın seçeceği tarifleri seçer, başka biri şu an çok daha ucuzsa söyler. Adımı rehberden tek tıkla üret.
- **Uzmanlıklar.** Zırh ya da Silah Demirciliği, Gnom ya da Goblin Mühendisliği, Ejderha Pulu, Elemental ya da Kabile Deri İşçiliği: rehber her seçeneğin görevini ve görevi vereni söyler, oku oraya çeviren bir düğmeyle.
- **Öğrenilecek tarifler.** Eksik olanlar ve nereden öğrenilip alınacakları (eğitmenler ve tarif satıcıları, Forever'ın kendi satıcıları da), yapabileceğin ekipmanda Pawn'ın yükseltme yüzdesiyle.
- **Liste.** Üretim kuyruğun (sürükleyip sırala; meslek penceresinde tek tık sıradaki satırı yapar) ve bütün yolun malzemesi; çantan, bankan ve diğer karakterlerininkiyle karşılaştırılır. Bir malzemeyi kendin yapmak daha ucuzsa "93 tanesini kendin yap" der ve ne kazandıracağını yazar. **Auctionator'a gönder** sadece müzayede eşyalarıyla bir alışveriş listesi kurar.
- **Kâr.** Tariflerin (ya da eğitmenin şu an öğretebilecekleri) kâra göre; her malzeme en ucuz kaynağından: satıcı, müzayede ya da kendi yapımın.
- **Enchanting.** "Eskisinin yerine geçsin mi?" sorusunu da geçen **Enchant bas ve onayla** düğmesi, "boz mu sat mı?" diyen ve Pawn yükseltmelerini koruyan **Disenchant** sekmesi, meslek penceresinin yanında disenchant listesi ve çantada **Alt + tık** ile bozma.

## Toplama: Madencilik, Bitki Toplama, Deri Yüzme

- Becerine göre **nerede toplanır**, her bölgeye yol tarifiyle.
- Önündeki maden, bitki, sandık ya da görev nesnesinde **ışıltı**: uzaktan küçük ve soluk, becerin ve mesafen yetince parlak.
- **Deri yüzülebilir cesetlerin** üstünde oyunun kendi post simgesi; deri yüzme tuşu önündekini yüzer.
- Yer başına saatlik kazançla **oturumlar**, takip hatırlatıcısı ve minimapte rota çizen toplama noktası hafızası.

## Balıkçılık: Yol · Balık · Oturumlar

- **Şimdi ne yapacağınla** açılır: hiç balığın kaçmadığı en yakın su, Yol tarifi düğmesi ve o balığın Aşçılıkta ne olacağı.
- Yemi de takan **tek tuşla balık**, **yüksek şamandıra sesi** ve yem hatırlatıcısı.
- Hangi balık nerede tutulur, yakalama uyarıları (ses ya da konuşma) ve oturumla giyilip çıkarılan balık takımı.

## Ayrıca

- **Yol tarifi.** Dünya haritasında Shift + sağ tık ya da "Ara veya git"e bir şehir adı: yürüyerek, uçuşla, gemiyle ya da zeplinle adım adım rota; CraftBuddy'nin yön okuyla (ya da TomTom'un okuyla) ve uçuş süreleriyle.
- **Kolaylıklar.** Otomatik tamir (önce lonca parası), çöp satışı, satıcıda en iyi yiyecek, en iyi görev ödülü, hızlı yağma, görevleri otomatik kabul ve teslim, oyun çubuklarını gizle ya da fare üstünde göster.
- **Bilgi çubuğu.** Ana mesleğin, sıradaki bekleme süresi, altın, dayanıklılık, çantada boş yer, ping, FPS, saat, XP ve daha fazlası.
- **Karakterler.** Her karakterin meslekleri ve bekleme süreleri; tooltip'ler rehberlerinin daha neye ihtiyacı olduğunu ve bir tarifi hangi karakterinin bildiğini söyler.
- **Minimap.** Addonlarının minimap butonlarını tek butonda toplar.
- Profiller, her ayarı bulan arama ve her şeyi birden taşıyan yerleşim modu.

## Diller

Baştan sona **Türkçe** ve **İngilizce**. Dili ilk girişte seç, istediğin zaman `/reload` olmadan değiştir (`/craftbuddy lang`). Türkçe arayüzde oyun terimleri Türkçe veya orijinal (İngilizce) gösterilebilir.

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

> 2026-11-28'den beri galeri **oyundan alınan ekran görüntüleridir**: kullanıcı tam ekran görüntü alır, `tools/gallery/frame.js` keser, büyütür ve başlığını yazar. Eski mockup resimleri (`tools/gallery/shoot.js`, ADR-034) Nestie dönemindendir; CraftBuddy'nin galerisinde kullanılmaz.

- **Ham görüntüler** `docs/curseforge/screens/<ad>.png` (ya da `.jpg`), çözünürlük fark etmez. **Çıktı** `docs/curseforge/gallery/<en|tr>/<nn>-<ad>.jpg`, 1920 × 1080, 2 MB'ın altında (JPEG kalitesi 92'den gerektiği kadar düşer). İkisi de paketlenmez (`.pkgmeta` `docs`'u dışarıda bırakır).
- **Üretim:** `node tools/gallery/frame.js` (hepsi), `--only <ad>`, `--lang en|tr` (Playwright + Chromium). Görüntüsü olmayan kare atlanır ve listelenir.
- **Kareler** `tools/gallery/frames.json`'da: başlık ve tek satır (EN/TR), düzen (`side`: solda yazı, sağda kesilen pencere büyütülmüş; `scene`: görüntü bütün ve net, yazı sol altta) ve kesilecek kutular (`cuts`, ham görüntünün pikselleriyle). Kutular görüntü gelince girilir; açıklama `frame.js`'in başında.
- **Yazı büyük:** başlık 76–84 px, satır 31 px. CurseForge'un küçük önizlemesinde de okunur; başlık 5–6 kelimeyi, satır bir cümleyi geçmez.
- **Yükleme elle:** CurseForge yazar paneli → proje → **Images**: önce eski resimleri sil, sonra İngilizce seti sırayla yükle (ilk resim vitrindir: `01-today.jpg`). Her resme aşağıdaki başlık; açıklamaya `frames.json`'daki satır. Türkçe setten 1–2 resim (Bugün, Karşılama) eklenebilir.

### Çekim listesi

**Hepsinde:** tam ekran, en yüksek çözünürlük (2560 × 1440 ya da 1920 × 1080), grafikler yüksek, gündüz. Görünüm **Klasik** (ilk kurulumun varsayılanı, oyunun kendi çerçeveleri), dil **İngilizce** (`-tr` ile bitenler Türkçe: `/craftbuddy lang tr`). Diğer addonların pencereleri kapalı, sohbet boş ya da sade. Fiyatlar görünsün diye önce Auctionator'la müzayede taraması. Kayıt: Print Screen (`World of Warcraft/_forever_/Screenshots`); kalite için bir kez `/console screenshotQuality 10`.

| # | Dosya | Ne çekilir | Başlık (EN) | Başlık (TR) |
|---|---|---|---|---|
| 1 | `today.png`, `today-tr.png` | `/craftbuddy` ile pencere **Bugün** sayfasında; 2–3 mesleği olan karakter (adımlar dolu görünsün). Arkada güzel bir yer (Stormwind, Elwynn, Orgrimmar). | Your next step, one click away | Sıradaki adımın tek tık uzakta |
| 2 | `path.png` | Bir üretim mesleği (ör. Tailoring 120–180) → **Yol** sekmesi: büyük "şimdi" kartı, sonraki adımlar, eğitmen adımı. | Every profession to 300 | Her meslek 300'e |
| 3 | `craft.png` | Oyunun meslek penceresi açık, yanında CraftBuddy'nin rehber paneli; kuyrukta birkaç satır. | Right beside the profession window | Meslek penceresinin hemen yanında |
| 4 | `list.png` | Aynı meslek → **Liste** sekmesi, "300'e kadar her şey" görünümü: çanta / banka / diğer karakter sayıları, mümkünse "make n yourself" satırı. | Know what to buy | Ne alacağını bil |
| 5 | `profit.png` | Aynı meslek → **Kâr** sekmesi, tarama sonrası (fiyatlar dolu). | What sells for the most | En çok ne kazandırır |
| 6 | `glows.png` | Dünyada, pencereler kapalı: önünde parlayan bir maden ya da bitki (yakında parlak, uzakta soluk bir ikincisi varsa daha iyi). Üçüncü şahıs, kamera biraz yukarıda. | See every node you can gather | Toplayabileceğin her şeyi gör |
| 7 | `fishing.png` | Su kenarında, şamandıra suda; CraftBuddy **Balıkçılık → Yol** açık (en yakın temiz su kartı). | Fishing, made easy | Balıkçılık artık kolay |
| 8 | `directions.png` | Dünya haritası açık, uzak bir yere Shift + sağ tık: rota çizgisi ve adımlar (uçuş + yürüme ya da gemi) görünsün. | Step-by-step directions | Adım adım yol tarifi |
| 9 | `enchanting.png` | Enchanting → **Kâr** → Disenchant görünümü ya da meslek penceresinin yanındaki disenchant listesi; listede bir "upgrade +%" satırı varsa çok iyi. | Disenchant or sell? | Boz mu, sat mı? |
| 10 | `welcome-tr.png` | Karşılama penceresi Türkçe (`/craftbuddy debug welcome`), görünüm adımında ya da açılan özellikler listesinde. İngilizce kare de bu görüntüyü kullanır ("English and Turkish" vurgusu). | Ready in two steps | İki adımda hazır |

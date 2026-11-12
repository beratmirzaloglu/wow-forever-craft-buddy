# Nestie

> Yardımcı araçların yuvası. **World of Warcraft: Forever** için.

Nestie, her gün yaptığın küçük işleri senin yerine yapan **hafif** bir yardımcı addon: tamir, çöp satışı, görevler, meslekler, ekipman, eksik bufflar ve ekranındaki bilgi çubukları; hepsi tek ve toplu bir pencerede.

3.0'dan beri başka addonların daha iyi yaptığı işleri onlara bırakır: NPC bulmak için [Questie](https://www.curseforge.com/wow/addons/questie), müzayede için [Auctionator](https://www.curseforge.com/wow/addons/auctionator), dikişsiz harita için [OpenMap](https://www.curseforge.com/wow/addons/openmap), eğitmende ne var diye bakmak için [What's Training?](https://github.com/fusionpit/WhatsTraining), zindanlar için oyunun kendi Dungeon Journal'ı.

## Özellikler

- **Kolaylıklar:** otomatik tamir (lonca veya kendi paran), "asla satma" ve "her zaman sat" listeleriyle çöp satışı, satıcıda seviyene uygun en iyi yiyecek, hızlı yağma, düelloları reddetme, davetleri ve diriltmeyi kabul etme. İstersen minimap butonunun sağ tık menüsünden aç/kapat.
- **Görevler:** otomatik kabul ve teslim (ödülü her zaman sen seçersin), nameplate'te görev işareti ve kalan sayı, en pahalıya satılan ödülde bir altın.
- **Meslekler:** tek tuşla balık (yemi de takar), ses güçlendirici, toplama oturumu ve geçmişi, nerede balık tutulur, beceri rehberi ve sınıra kadar yol planı, deri yüzülebilir cesetlerde ışık. Değerler Auctionator varsa müzayede fiyatıyla.
- **Ekipman:** eşya tooltip'inde her yetenek ağacı için yükseltme yüzdesi, çantada ve satıcıda yeşil oklar, Pawn ölçeği içe aktarma.
- **Bufflar:** eksik buff hatırlatıcısı; **Find Herbs, Find Minerals, Find Treasure** gibi takip yetenekleri de (her biri ayrı açılıp kapanır). Savaşta atılan buff anında düşer.
- **Ekran:** bilgi çubuğu (koordinat, para, dayanıklılık, ping, FPS…), tehdit sayacı ve aggro uyarısı, okunur hasar sayıları (Savaş Yazısı), çanta çubuğu ve mikro menüyü gizleme.
- **Yön oku ve yol tarifi:** dünya haritasında Shift + sağ tık ile her yere; yürüyerek, uçuşla, gemiyle veya zeplinle en hızlı rota; uçuş ustasında her yerin uçuş süresi. TomTom varsa TomTom.
- **Tam Türkçe ve İngilizce:** ilk girişte dil seçimi, reload'suz dil değişimi, oyun terimlerini Türkçe veya orijinal görme seçeneği.
- **Diğer addonlarla uyumlu:** Questie, TomTom, OpenMap, Auctionator, ElvUI, minimap ve buton toplayıcı addonlarla çakışmadan çalışır; Blizzard'ın menülerine bir şey eklemez; LibDBIcon ve LibDataBroker varsa onları kullanır.

## Geliştirme

Sıradaki işler [docs/08-ROADMAP.md](docs/08-ROADMAP.md) içinde. Başlangıç noktası: [CLAUDE.md](CLAUDE.md).

```powershell
# Addon'u oyuna bağla (junction, admin gerekmez). Varsayılan: _forever_ istemcisi
powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1
powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1 -Addon NestieProbe   # P0-2 için

# Offline testler (Lua 5.1)
lua5.1 tests/run.lua            # hepsi
lua5.1 tests/run.lua locale     # adında "locale" geçen spec dosyaları
```

```
Nestie/            addon klasörü (oyuna junction ile bağlanır)
tools/NestieProbe  Forever istemcisinde API doğrulama addon'u (P0-2)
tools/build-data   görev hedefleri, balık suları, tarifler ve yollar için veri hatları
tests/             offline Lua 5.1 testleri
docs/              plan, spesifikasyon, tasarım sistemi, UI mockup
.claude/skills/    Claude Code proje skill'leri
```

## Destek

Nestie ücretsiz ve her özelliği herkese açık. İşine yarıyorsa [Buy Me a Coffee](https://buymeacoffee.com/nestie) ile destek olabilirsin; oyunda Nestie penceresindeki **Destek** sayfasında kripto adresi de var.

## Lisans ve atıflar

- GPL-3.0. Görev hedefleri ve bölge tabloları [Questie](https://github.com/Questie/Questie) / [QuestieDB](https://github.com/Questie/QuestieDB) veritabanından türetilir (GPLv3); balık suları ve tarif kaynakları [CMaNGOS classic-db](https://github.com/cmangos/classic-db)'den (GPLv3).
- Fontlar: [Inter](https://rsms.me/inter/); Savaş Yazısı için [Anton](https://github.com/googlefonts/AntonFont), [Russo One](https://fonts.google.com/specimen/Russo+One), [Bangers](https://github.com/googlefonts/bangers), [Archivo Black](https://github.com/Omnibus-Type/ArchivoBlack). Hepsi SIL Open Font License 1.1; lisans dosyaları `Nestie/Media/Fonts` içinde.

---

## English

**Nestie** is a **lightweight** helper addon for **World of Warcraft: Forever** that takes the small daily chores off your hands: repairs, selling junk, quests, professions, gear, missing buffs and the bars on your screen, all in one tidy window.

Since 3.0 it leaves to other addons what they do better: [Questie](https://www.curseforge.com/wow/addons/questie) for finding NPCs, [Auctionator](https://www.curseforge.com/wow/addons/auctionator) for the auction house, [OpenMap](https://www.curseforge.com/wow/addons/openmap) for a seamless map, [What's Training?](https://github.com/fusionpit/WhatsTraining) for your trainer's spells, and the game's own Dungeon Journal for dungeons.

- **Conveniences:** auto repair (guild or own gold), sell junk with never-sell and always-sell lists, the best food for your level at vendors, fast loot, decline duels, accept invites and resurrections. Switch them from the minimap button's right-click menu if you like.
- **Quests:** auto accept and turn in (you always pick the reward), quest marks and counts on nameplates, a coin on the reward that sells for most.
- **Professions:** one-key fishing (it puts the lure on too), a sound enhancer, gathering sessions and history, where to fish, a skill-up guide, a route to your rank's cap and a glow on skinnable corpses. Values use Auctionator's prices when it is installed.
- **Gear:** upgrade percentage for every talent spec in item tooltips, green arrows in bags and at vendors, Pawn scale import.
- **Buffs:** a missing buff reminder, now also for tracking abilities like **Find Herbs, Find Minerals and Find Treasure** (each with its own switch). A buff you cast in combat goes away at once.
- **Your screen:** an Info Bar (coordinates, gold, durability, latency, FPS…), a threat meter with an aggro warning, readable damage numbers (Combat Text), hiding the bag bar and micro menu.
- **Direction pill and routes:** Shift + right-click on the world map for directions anywhere; the fastest way on foot, by flight, boat or zeppelin; flight times at the flight master. TomTom if installed.
- Fully localized in **English and Turkish**, switchable without a reload.
- Plays nicely with popular addons (Questie, TomTom, OpenMap, Auctionator, ElvUI, minimap and button-bag addons); adds nothing to Blizzard's menus; uses LibDBIcon and LibDataBroker when another addon provides them.

Nestie is free, and every feature is for everyone. If it helps you, you can support it on [Buy Me a Coffee](https://buymeacoffee.com/nestie); the **Support** page in the Nestie window also has a crypto address.

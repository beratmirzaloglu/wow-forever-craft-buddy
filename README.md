# CraftBuddy

> Your profession companion for **World of Warcraft: Forever**.

**CraftBuddy** helps you level and use your professions: one-key fishing, gathering sessions, a skill-up guide beside the
profession window, where to fish, a glow on skinnable corpses, step-by-step routes to trainers and places, and the
small conveniences around them (auto repair, junk selling, fast loot, the best food at vendors, an Info Bar).
Every feature has its own switch; with all of them off, CraftBuddy does nothing at all.

Fully localized in **English and Turkish**, switchable without a reload.

> Status: first test build (0.1.0-test). Not on CurseForge yet. The plan: [docs/26-V4-PROFESSIONS-PLAN.md](docs/26-V4-PROFESSIONS-PLAN.md).

## Features

- **Fishing:** one-key fishing (it puts the lure on too, and never changes your key bindings), a sound enhancer, a lure
  reminder, where to fish with skill ranges and catch chances.
- **Gathering:** sessions with a timer, what you gathered and its value (Auctionator's prices when installed), history,
  a glow on skinnable corpses, a reminder when Find Herbs or Find Minerals is off.
- **Crafting:** the cheapest skill-ups and the route to your rank's cap beside the profession window, with upgrades
  from Pawn, ForeverGear, Forever Leveling BiS or OneForAll.
- **Routes:** Shift + right-click on the world map for directions anywhere; the fastest way on foot, by flight, boat or
  zeppelin; flight times at the flight master. TomTom if installed.
- **Conveniences:** auto repair, junk selling with never-sell and always-sell lists, fast loot, the best food for your
  level at vendors.
- **Info Bar:** coordinates, gold, durability, latency, FPS and more in one line.

## Support

CraftBuddy is free, and every feature is for everyone. If it helps you, you can support it on
[Buy Me a Coffee](https://buymeacoffee.com/nestie); the **Support** page in the CraftBuddy window also has a crypto address.

## Development

Start at [CLAUDE.md](CLAUDE.md); the next tasks are in [docs/08-ROADMAP.md](docs/08-ROADMAP.md).

```powershell
# Link the addon into the game (a junction, no admin needed). Default: the _forever_ client
powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1
```

```bash
lua5.1 tests/run.lua
```

```
CraftBuddy/            the addon folder (linked into the game)
tools/CraftBuddyProbe  an addon that checks APIs in the Forever client
tools/build-data       data pipelines: fishing waters, recipes, routes
tests/                 offline Lua 5.1 tests
docs/                  plan, specifications, design system, UI mockups
```

## License and credits

- GPL-3.0. Fishing waters and recipe sources come from [CMaNGOS classic-db](https://github.com/cmangos/classic-db)
  (GPLv3); item names for fishing from [QuestieDB](https://github.com/Questie/QuestieDB) (GPLv3).
- Font: [Inter](https://rsms.me/inter/), SIL Open Font License 1.1; the license is in `CraftBuddy/Media/Fonts`.
- CraftBuddy grew out of Nestie (same author).

---

## Türkçe

**CraftBuddy**, **World of Warcraft: Forever** için meslek yol arkadaşın: tek tuşla balık, toplama oturumları, meslek
penceresinin yanında beceri rehberi, nerede balık tutulur, deri yüzülebilir cesetlerde ışık, eğitmenlere ve yerlere adım
adım yol tarifi ve bunların etrafındaki küçük kolaylıklar (otomatik tamir, çöp satışı, hızlı yağma, satıcıda en iyi
yiyecek, bilgi çubuğu). Her özelliğin kendi anahtarı var; hepsi kapalıyken CraftBuddy hiçbir şey yapmaz.

Tam Türkçe ve İngilizce; dil reload'suz değişir.

CraftBuddy ücretsiz. İşine yarıyorsa [Buy Me a Coffee](https://buymeacoffee.com/nestie) ile destek olabilirsin; oyunda
CraftBuddy penceresindeki **Destek** sayfasında kripto adresi de var.

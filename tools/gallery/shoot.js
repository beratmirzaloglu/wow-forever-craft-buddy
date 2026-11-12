// Renders the CurseForge gallery images from docs/ui-mockup.html, in English and Turkish:
//
//   node tools/gallery/shoot.js [--only <name>]
//
// Writes docs/curseforge/gallery/<en|tr>/<nn>-<name>.png (1920 x 1080). These are design previews until
// in-game screenshots replace them (docs/curseforge/PROJECT.md). Each image clones parts of a mockup section
// into one frame with a title, so the mockup stays the single source of the look. Needs Playwright with
// Chromium.

const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const { chromium } = require("playwright");

const repo = path.join(__dirname, "..", "..");
const outRoot = path.join(repo, "docs", "curseforge", "gallery");
const fontDir = path.join(repo, "CraftBuddy", "Media", "Fonts");
const W = 1920, H = 1080;
const LIMIT = 2000000; // CurseForge takes images up to 2 MB; bigger ones go through shrink.py (Pillow)

// The version the sidebars show: the newest CHANGELOG.md entry.
const version = (fs.readFileSync(path.join(repo, "CHANGELOG.md"), "utf8").match(/^## (\S+)/m) || [])[1] || "1.0.0";

// layout "side": text on the left, parts on the right. "top": text above, parts below. dir "column" stacks the parts.
// added: the version that brought the feature (a badge). parts: [section number in the mockup, selector inside the
// section's stage, which match (default 0), style overrides: { [selector inside the clone, "" = the clone]: style }]
const SHOTS = [
  {
    name: "overview", layout: "side", added: "2.0.0",
    parts: [["7a", ":scope > .win"]],
    en: ["Everything at a glance", "Every feature with its switch, and the page it lives on: the first page you see each session."],
    tr: ["Her şey bir bakışta", "Her özellik anahtarıyla ve bulunduğu sayfayla: her oturumda ilk gördüğün sayfa."],
  },
  {
    name: "search", layout: "side", added: "2.0.0",
    parts: [["7b", ":scope > .win"]],
    en: ["Find anything", "Type in the header: every setting and every page. Arrow keys and Enter take you there."],
    tr: ["Her şeyi bul", "Başlığa yaz: her ayar ve her sayfa. Ok tuşları ve Enter seni oraya götürür."],
  },
  {
    name: "routes", layout: "side", added: "1.1.0",
    parts: [["3k", ":scope > .row-flex", 0, { ".wmap .gtip": { left: "30%", top: "62%" } }]],
    en: ["Step-by-step routes", "Walk, flight, boat and zeppelin legs along the fastest route. Shift + right-click the world map for directions to any spot."],
    tr: ["Adım adım yol tarifi", "En hızlı rotada yürüme, uçuş, gemi ve zeplin adımları. Dünya haritasında Shift + sağ tık ile her yere yol tarifi."],
  },
  {
    name: "quests", layout: "side", dir: "column",
    parts: [["3d", ":scope > .row-flex"], ["7g", ":scope > .win", 0, { "": { height: "600px" } }]],
    en: ["Quests", "Auto accept and turn in (you still pick between rewards), quest marks with counts on nameplates, and a coin on the reward that sells for most."],
    tr: ["Görevler", "Otomatik kabul ve teslim (ödülü yine sen seçersin), nameplate'lerde sayılı görev işareti ve en pahalıya satılan ödülde bir altın."],
  },
  {
    name: "screen", layout: "side", added: "2.0.0",
    parts: [["7c", ":scope > .row-flex"]],
    en: ["Your screen in one place", "Info Bar, Threat, Damage numbers and Game bars as tabs. Drag the bar's elements in its live preview; see a sample threat meter before you turn it on."],
    tr: ["Ekranın tek yerde", "Bilgi çubuğu, Tehdit, Hasar sayıları ve Oyun çubukları sekmelerde. Çubuğun öğelerini canlı önizlemede sürükle; tehdit sayacını açmadan örneğini gör."],
  },
  {
    name: "combat-gear", layout: "top",
    parts: [["3h", ".pill-state", 0], ["3h", ".pill-state", 1], ["3i", ":scope > .row-flex > div", 0], ["3i", ".pill-state", 0]],
    en: ["Threat, reminders and gear", "A threat meter in the game's damage meter look, short reminders, and an upgrade percentage for every talent spec."],
    tr: ["Tehdit, hatırlatmalar ve ekipman", "Oyunun hasar sayacı görünümünde tehdit sayacı, kısa hatırlatmalar ve her yetenek ağacı için yükseltme yüzdesi."],
  },
  {
    name: "conveniences", layout: "side",
    parts: [["7f", ":scope > .win", 0, { "": { height: "760px" } }]],
    en: ["Conveniences", "Auto repair, sell junk, the best food at vendors, fast loot and more. Each feature is one card with its switch; what you have off folds away."],
    tr: ["Kolaylıklar", "Otomatik tamir, çöp satışı, satıcıda en iyi yiyecek, hızlı yağma ve fazlası. Her özellik anahtarıyla tek bir kart; kapalı olanlar katlanır."],
  },
  {
    name: "reminders", layout: "side", added: "2.0.0",
    parts: [["7h", ":scope > .win"]],
    en: ["Every reminder in one place", "The best food at vendors, fishing lures and missing buffs, each with its own switch. Right-click a note to turn its reminder off."],
    tr: ["Bütün hatırlatıcılar tek yerde", "Satıcıda en iyi yiyecek, balık yemi ve eksik bufflar, her biri kendi anahtarıyla. Bir bildirime sağ tıkla, hatırlatıcısını kapat."],
  },
  {
    name: "layout", layout: "side", added: "2.0.0",
    parts: [["7e", ":scope > .row-flex > div", 1]],
    en: ["Layout mode", "Move everything CraftBuddy puts on your screen at once, even what isn't showing right now. A grid helps you line things up."],
    tr: ["Yerleşim modu", "CraftBuddy'nin ekrana koyduğu her şeyi, şu an görünmeyenleri de, birden taşı. Izgara hizalamana yardım eder."],
  },
  {
    name: "language", layout: "top",
    parts: [["4", ":scope > .row-flex > .win", 0], ["7e", ":scope > .row-flex > .win", 0], ["7i", ":scope > .row-flex > .win", 0]],
    en: ["English and Turkish, ready in two steps", "Pick a language, then Simple, Recommended or your own choice. Every screen is in both languages; switch any time without a reload."],
    tr: ["Türkçe ve İngilizce, iki adımda hazır", "Dili seç, sonra Sade, Önerilen veya kendi seçimin. Her ekran iki dilde; istediğin zaman /reload olmadan değiştir."],
  },
];

const COPY = {
  en: { added: "New in {v}", preview: "Design preview" },
  tr: { added: "{v} ile geldi", preview: "Tasarım önizlemesi" },
};

const CSS = `
  #shot { position: fixed; left: 0; top: 0; width: ${W}px; height: ${H}px; z-index: 9999; overflow: hidden;
    font-family: Inter, system-ui, sans-serif; color: var(--text-primary);
    background:
      radial-gradient(1500px 760px at 12% 0%, rgba(80, 110, 70, 0.38), transparent 60%),
      radial-gradient(1200px 760px at 95% 100%, rgba(60, 70, 110, 0.38), transparent 60%),
      linear-gradient(160deg, #1b2418, #121519 55%, #15161d); }
  #shot .shot-copy { position: absolute; left: 96px; }
  #shot.side .shot-copy { top: 0; bottom: 0; width: 500px; display: flex; flex-direction: column; justify-content: center; }
  #shot.top .shot-copy { top: 72px; width: 1500px; }
  #shot .shot-brand { display: flex; align-items: center; gap: 10px; font-size: 22px; font-weight: 600; }
  #shot .shot-brand svg { width: 30px; height: 30px; color: var(--accent); }
  #shot .shot-added { display: inline-block; align-self: flex-start; margin-top: 28px; padding: 6px 12px; border-radius: 6px;
    background: var(--accent-soft); color: var(--accent); font-size: 16px; font-weight: 600; }
  #shot .shot-title { font-size: 48px; font-weight: 600; line-height: 1.15; margin-top: 18px; }
  #shot.top .shot-title { margin-top: 22px; }
  #shot .shot-sub { font-size: 21px; line-height: 1.5; color: var(--text-secondary); margin-top: 16px; }
  #shot.top .shot-sub { max-width: 1300px; }
  #shot .shot-preview { position: absolute; left: 96px; bottom: 40px; font-size: 14px; color: var(--text-muted); }
  #shot .shot-area { position: absolute; display: flex; align-items: center; justify-content: center; }
  #shot.side .shot-area { left: 660px; right: 80px; top: 72px; bottom: 72px; }
  #shot.top .shot-area { left: 96px; right: 96px; top: 320px; bottom: 64px; }
  #shot .shot-parts { display: flex; gap: 28px; align-items: flex-start; flex: none; }
  #shot .shot-parts > * { flex: none; margin: 0; }
  #shot .row-flex { flex-wrap: nowrap; width: max-content; }
`;

async function main() {
  const only = process.argv.includes("--only") ? process.argv[process.argv.indexOf("--only") + 1] : null;
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  // Inter comes from the addon's own font files, so no web font is needed.
  await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await page.goto("file://" + path.join(repo, "docs", "ui-mockup.html"));
  const faces = [[400, "Inter-Regular"], [500, "Inter-Medium"], [600, "Inter-SemiBold"]]
    .map(([w, f]) => `@font-face { font-family: Inter; font-weight: ${w}; src: url("file://${path.join(fontDir, f)}.ttf"); }`);
  await page.addStyleTag({ content: faces.join("\n") + CSS });
  await page.evaluate(() => document.fonts.ready);

  for (const lang of ["en", "tr"]) {
    const dir = path.join(outRoot, lang);
    fs.mkdirSync(dir, { recursive: true });
    for (let i = 0; i < SHOTS.length; i++) {
      const shot = SHOTS[i];
      if (only && shot.name !== only) continue;
      const missing = await page.evaluate(build, { shot, lang, copy: COPY[lang], version });
      if (missing) throw new Error(`${shot.name}: no match for ${missing}`);
      await page.evaluate(() => document.fonts.ready);
      const file = path.join(dir, `${String(i + 1).padStart(2, "0")}-${shot.name}.png`);
      await page.screenshot({ path: file });
      if (fs.statSync(file).size > LIMIT) {
        const run = spawnSync("python3", ["-I", path.join(__dirname, "shrink.py"), file], { stdio: "inherit" });
        if (run.status !== 0 || fs.statSync(file).size > LIMIT) {
          throw new Error(`${path.relative(repo, file)} is over 2 MB; run tools/gallery/shrink.py (needs Python 3 with Pillow)`);
        }
      }
      console.log(path.relative(repo, file));
    }
  }
  await browser.close();
}

// Runs in the page: builds #shot for one image and fits the parts into their area.
function build({ shot, lang, copy, version }) {
  document.querySelector(`[data-lang="${lang}"]`).click();
  document.querySelector('[data-terms="tr"]').click();

  let root = document.getElementById("shot");
  if (root) root.remove();
  root = document.createElement("div");
  root.id = "shot";
  root.className = shot.layout;
  const [title, sub] = shot[lang];
  const el = (tag, cls, text) => { const e = document.createElement(tag); e.className = cls; if (text) e.textContent = text; return e; };

  const textBox = el("div", "shot-copy");
  const brand = el("div", "shot-brand");
  brand.innerHTML = '<svg><use href="#i-logo"/></svg><span>CraftBuddy</span>';
  textBox.append(brand);
  if (shot.added) textBox.append(el("div", "shot-added", copy.added.replace("{v}", shot.added)));
  textBox.append(el("div", "shot-title", title), el("div", "shot-sub", sub));
  root.append(textBox, el("div", "shot-preview", copy.preview));

  const area = el("div", "shot-area");
  const parts = el("div", "shot-parts");
  if (shot.dir) parts.style.flexDirection = shot.dir;
  for (const [sec, sel, nth, styles] of shot.parts) {
    const section = [...document.querySelectorAll(".section")]
      .find((s) => s.querySelector("h2").textContent.startsWith(sec + " ·"));
    const stage = section && section.querySelector(":scope > .stage");
    const source = stage && stage.querySelectorAll(sel)[nth || 0];
    if (!source) return sec + " " + sel;
    const clone = source.cloneNode(true);
    clone.querySelectorAll(".note").forEach((n) => n.remove());
    clone.querySelectorAll(".ver").forEach((v) => { v.textContent = "v" + version; });
    for (const [child, style] of Object.entries(styles || {})) {
      const targets = child ? clone.querySelectorAll(child) : [clone];
      targets.forEach((t) => Object.assign(t.style, style));
    }
    parts.append(clone);
  }
  area.append(parts);
  root.append(area);
  document.body.append(root);

  const box = area.getBoundingClientRect();
  const zoom = Math.min(box.width / parts.offsetWidth, box.height / parts.offsetHeight, 1.8);
  parts.style.zoom = zoom.toFixed(3);
  return null;
}

main().catch((e) => { console.error(e); process.exit(1); });

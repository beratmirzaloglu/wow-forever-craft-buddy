// Renders the CurseForge gallery (tools/gallery/promo.js), in English and Turkish:
//
//   node tools/gallery/shoot.js [--only <name>] [--scale 1|2]
//
// Writes docs/curseforge/gallery/<en|tr>/<nn>-<name>.png (1920 x 1080). Each image is drawn over
// docs/ui-mockup-v4.html, so the look (Modern theme tokens, widgets, icons, Inter) comes from the mockup; the
// frames are design previews with sample data until in-game screenshots replace them (ADR-034,
// docs/curseforge/PROJECT.md). Needs Playwright with Chromium.

const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const { chromium } = require("playwright");
const { SHOTS, COPY, CSS, icon } = require("./promo");

const repo = path.join(__dirname, "..", "..");
const outRoot = path.join(repo, "docs", "curseforge", "gallery");
const W = 1920, H = 1080;
const LIMIT = 2000000; // CurseForge takes images up to 2 MB; bigger ones go through shrink.py (Pillow)

// The version the sidebar shows: the newest CHANGELOG.md entry.
const version = (fs.readFileSync(path.join(repo, "CHANGELOG.md"), "utf8").match(/^## (\S+)/m) || [])[1] || "1.0.0";

function frame(shot, lang) {
  const c = shot.copy[lang];
  const points = c.points.map((p) => `<div class="point"><span class="ck">${icon("check", 15)}</span><span>${p}</span></div>`).join("");
  const chips = (c.chips || []).map((p) => `<span class="chip">${p}</span>`).join("");
  return `
    <div class="copy">
      <div class="brand2"><span class="mark">${icon("logo", 26)}</span>CraftBuddy</div>
      <div class="eyebrow">${c.eyebrow}</div>
      <div class="title">${c.title}</div>
      <div class="lede">${c.lede}</div>
      <div class="points">${points}</div>
      ${chips ? `<div class="chips">${chips}</div>` : ""}
    </div>
    <div class="area"><div class="comp">${shot.comp(shot.ui[lang]).replace(/\{version\}/g, version)}</div></div>
    <div class="preview">${COPY[lang].preview}</div>`;
}

async function main() {
  const arg = (name) => (process.argv.includes(name) ? process.argv[process.argv.indexOf(name) + 1] : null);
  const only = arg("--only");
  const scale = Number(arg("--scale") || 1);
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: scale });
  await page.goto("file://" + path.join(repo, "docs", "ui-mockup-v4.html"));
  await page.addStyleTag({ content: CSS });

  for (const lang of ["en", "tr"]) {
    const dir = path.join(outRoot, lang);
    fs.mkdirSync(dir, { recursive: true });
    for (let i = 0; i < SHOTS.length; i++) {
      const shot = SHOTS[i];
      if (only && shot.name !== only) continue;
      await page.evaluate(({ html, hue, lang }) => {
        let root = document.getElementById("shot");
        if (root) root.remove();
        root = document.createElement("div");
        root.id = "shot";
        root.lang = lang;
        root.style.setProperty("--hue", hue);
        root.innerHTML = html;
        document.body.append(root);
      }, { html: frame(shot, lang), hue: shot.hue, lang });
      await page.evaluate(() => document.fonts.ready);
      // Fit the frame into its area: grow it up to 1.6×, shrink it when it is bigger.
      await page.evaluate(() => {
        const area = document.querySelector("#shot .area"), comp = document.querySelector("#shot .comp");
        const box = area.getBoundingClientRect();
        comp.style.zoom = Math.min(box.width / comp.offsetWidth, box.height / comp.offsetHeight, 1.6).toFixed(3);
      });
      const file = path.join(dir, `${String(i + 1).padStart(2, "0")}-${shot.name}.png`);
      await page.screenshot({ path: file });
      if (fs.statSync(file).size > LIMIT) {
        const run = spawnSync("python3", ["-I", path.join(__dirname, "shrink.py"), file], { stdio: "inherit" });
        if (run.status !== 0 || fs.statSync(file).size > LIMIT) {
          throw new Error(`${path.relative(repo, file)} is over 2 MB; run tools/gallery/shrink.py (needs Python 3 with Pillow)`);
        }
      }
      console.log(path.relative(repo, file), (fs.statSync(file).size / 1e6).toFixed(2) + " MB");
    }
  }
  await browser.close();
}

main().catch((e) => { console.error(e); process.exit(1); });
